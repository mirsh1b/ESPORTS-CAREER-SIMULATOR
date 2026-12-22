extends "res://scripts/living_world/common.gd"

const Social = preload("res://scripts/living_world/social.gd")

static func _training_working_copy(before: Dictionary) -> Dictionary:
	return TrainingDelta.working_copy(before)

# A single packed native call for several independent owned profiles.
# Original per-NPC seed, role selection and post-growth effects are retained.
static func _native_training_batch(jobs: Array,day: int,results: Array) -> void:
	var profiles: Array=[]
	var roles: Array=[]
	var intensities: Array=[]
	var academy_flags: Array[bool]=[]
	for item in jobs:
		var owned: Dictionary=_training_working_copy(item["before"])
		var plan:=Social._prepare_person_training(owned,day,_rng("individual-practice/%d/%s"%[day,item["id"]]))
		profiles.append(owned)
		roles.append(plan["role"])
		intensities.append(plan["intensity"])
		academy_flags.append(bool(plan["academy"]))
	var credits:=Attributes.train_npc_batch(profiles,roles,intensities,day)
	if credits.size()!=jobs.size(): return
	for i in range(jobs.size()):
		Social._finish_person_training(profiles[i],str(roles[i]),float(intensities[i]),day,credits[i],academy_flags[i])
		results[i]=_build_training_delta(jobs[i]["before"],profiles[i])

static func _record_person_training(p: Dictionary,day: int) -> void:
	if Activity.category(p) in Activity.PRO_KINDS:
		Activity.record_calendar(p,day,"pro_individual_sessions")
		Activity.record_calendar(p,day,"pro_individual_minutes",30)

static func _train_person(p: Dictionary,day: int,rng: RandomNumberGenerator) -> void:
	Social._train_person_private(p,day,rng)
	_record_person_training(p,day)

static func _training_due(p: Dictionary,day: int,minute: int) -> bool:
	if p.is_empty(): return false
	var ledger:=Activity.ledger(p)
	return int(ledger.get("training_started_day",Activity.LifeTime.NONE))==day and int(ledger.get("training_completed_day",Activity.LifeTime.NONE))!=day and Activity.LifeTime.status(p,day,minute-1)=="TRAINING"

# Preserve root and nested dictionary identity; apply only computed changes.
static func _apply_training_patch(live: Dictionary,before: Dictionary,after: Dictionary) -> void:
	for key in before:
		if not after.has(key): live.erase(key)
	for key in after:
		if before.has(key) and before[key]==after[key]: continue
		var previous: Variant=live.get(key)
		var next: Variant=after[key]
		if previous is Dictionary and next is Dictionary and before.get(key) is Dictionary:
			_apply_training_patch(previous,before[key],next)
		else:
			live[key]=next

# Compatibility wrappers for the individual-training path.
static func _build_training_delta(before: Dictionary,after: Dictionary) -> Array:
	return TrainingDelta.build(before,after)

static func _commit_training_delta(live: Dictionary,ops: Array) -> void:
	TrainingDelta.commit(live,ops)

static func _settle_person_training(p: Dictionary,day: int,id: String,job: Dictionary={}) -> void:
	if not job.is_empty() and job.get("delta") is Array and p==job.get("before"):
		_commit_training_delta(p,job["delta"])
		_record_person_training(p,day)
	elif not job.is_empty() and job.get("after") is Dictionary and p==job.get("before"):
		_apply_training_patch(p,job["before"],job["after"])
		_record_person_training(p,day)
	else:
		_train_person(p,day,_rng("individual-practice/%d/%s"%[day,id]))
	var ledger:=Activity.ledger(p)
	ledger["training_completed_day"]=day
	ledger.erase("training_started_day")
	Attributes.ensure(p) # also publishes the current skill

# Only wake-ups and training slots need these lookups. Walk from the back:
# the full index(c) overwrites duplicate legacy IDs with their final row.
# Never retain a profile across a worker handoff instead of re-resolving it.
static func _appointment_index(c: Dictionary,owners: Array, dispatch: Variant = null) -> Dictionary:
	var players: Array=c.get("faceit_players",[])
	if dispatch!=null and dispatch.prepare(c):
		# Resolve every requested identity again, also after worker joins.
		# Fall back to the full live lookup on a missing/replaced profile.
		for raw in owners:
			var uid:=str(raw)
			var slot:=int(dispatch.slot_of.get(uid,-1))
			if slot<0 or slot>=players.size() or not is_same(players[slot],dispatch.by_id.get(uid)) or players[slot].get("id")!=uid:
				return _appointment_index(c,owners)
		return dispatch.by_id
	if owners.size()>=players.size(): return index(c)
	var needed := {}
	for raw in owners: needed[str(raw)]=true
	var out := {}
	if needed.is_empty(): return out
	for i in range(players.size()-1,-1,-1):
		var person: Dictionary=players[i]
		var raw_id: Variant=person["id"]
		var id: String=raw_id if raw_id is String else str(raw_id)
		if not needed.has(id): continue
		out[id]=person
		needed.erase(id)
		if needed.is_empty(): break
	return out

# Training jobs operate on detached physical NPC rows. Keep the due list
# intact while calculating, then validate and credit in original order.
static func _complete_person_training(c: Dictionary,finished: Array,day: int,minute: int,tree: SceneTree, dispatch: Variant = null) -> void:
	if finished.is_empty(): return
	var started:=Time.get_ticks_usec()
	var by_id:=_appointment_index(c,finished,dispatch)
	var generation := tree==null and Scheduler.generation_coordinator()
	var budget := Scheduler.capacity(generation)
	# Scale cooperative training to the full gameplay pool as well.
	# Native growth retains its direct fast path; snapshots stay bounded.
	var batch_size := maxi(8,budget*2) if generation else maxi(8,budget)
	var minimum := 2 if generation or tree!=null else 4
	var native_batch:=Attributes.native_growth_enabled and OS.get_environment("NR_ENABLE_NATIVE_BATCH_TRAINING")=="1"
	while not finished.is_empty():
		var count:=mini(batch_size,finished.size())
		var jobs: Array=[]
		var job_by_id: Dictionary={}
		if (tree!=null or generation) and count>=minimum and budget>=2 and (not Attributes.native_growth_enabled or native_batch):
			for i in range(count):
				var id:=str(finished[finished.size()-1-i])
				var person: Dictionary=by_id.get(id,{})
				if job_by_id.has(id) or not _training_due(person,day,minute): continue
				if str(person.get("id",""))!=id or not id.begins_with("npc_") or id.begins_with("npc_alt_"): continue
				var job:={"id":id}
				job_by_id[id]=job
				jobs.append(job)
		if jobs.size()>=minimum:
			# Do not deep-copy NPC histories for a batch that will run serially.
			# No yield between selection and capture; workers see only snapshots.
			for job in jobs:
				var person: Dictionary=by_id[job["id"]]
				job["before"]=HistorySnapshot.profile(person)
			var results: Array=[]
			results.resize(jobs.size())
			var lock:=Mutex.new()
			var execute:=func(i: int):
				var item: Dictionary=jobs[i]
				var owned: Dictionary=_training_working_copy(item["before"])
				Social._train_person_private(owned,day,_rng("individual-practice/%d/%s"%[day,item["id"]]))
				var delta:=_build_training_delta(item["before"],owned)
				lock.lock()
				results[i]=delta
				lock.unlock()
			if native_batch:
				# Four independent profiles per packed call; separate chunks
				# can use multiple CPU slots without sharing profile data.
				var chunks:=ceili(float(jobs.size())/4.0)
				var batch:=func(chunk: int):
					var offset:=chunk*4
					var group:=jobs.slice(offset,mini(jobs.size(),offset+4))
					var local_results: Array=[]
					local_results.resize(group.size())
					_native_training_batch(group,day,local_results)
					lock.lock()
					for k in range(local_results.size()): results[offset+k]=local_results[k]
					lock.unlock()
				if generation: Scheduler.run_sync(batch,chunks,budget,Scheduler.GENERATION,"Native NPC training batch")
				else: await Scheduler.run_cooperative(batch,chunks,budget,tree,Scheduler.WORLD,"Native NPC training batch")
			elif generation:
				Scheduler.run_sync(execute,jobs.size(),budget,Scheduler.GENERATION,"Independent NPC training")
			else:
				await Scheduler.run_cooperative(execute,jobs.size(),Scheduler.capacity(),tree,Scheduler.WORLD,"Independent NPC training")
			for i in range(jobs.size()):
				if results[i] is Array: jobs[i]["delta"]=results[i]
			by_id=_appointment_index(c,finished,dispatch)
		else:
			job_by_id.clear()
		for i in range(count):
			if finished.is_empty(): break
			var id:=str(finished.pop_back())
			var person: Dictionary=by_id.get(id,{})
			if _training_due(person,day,minute):
				_settle_person_training(person,day,id,job_by_id.get(id,{}))
		# A worker may have completed on a later frame. Charge its settlement,
		# not the wait that has already returned control to the UI.
		if dispatch!=null: started=maxi(started,int(dispatch.frame.started_us))
		if tree!=null and Time.get_ticks_usec()-started>=4000:
			await tree.process_frame
			if not finished.is_empty(): by_id=_appointment_index(c,finished,dispatch)
			started=Time.get_ticks_usec()
