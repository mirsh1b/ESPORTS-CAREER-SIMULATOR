extends "res://scripts/live_faceit/rounds.gd"

const FeedOrder=preload("res://scripts/live_feed_order.gd")
var _feed_order:=FeedOrder.new()
var indexed_poll:=OS.get_environment("NR_LEGACY_FACEIT")!="1"

# The common single-owner case uses the anchor key that was just resolved
# by ranked_anchors. Groups still check every member, including aliases.
static func _reserved_anchor(search: Dictionary,busy: Dictionary) -> bool:
	if search.fixed.size()==1: return busy.has(search.key)
	for member in search.fixed:
		if busy.has(Accounts.owner_id(str(member.id))): return true
	return false

static func _unclaimed(pool: Array,owners: Dictionary) -> Array:
	if pool.is_empty(): return pool
	var survivors: Array=[]
	for person in pool:
		if not owners.has(Accounts.owner_id(str(person.id))): survivors.append(person)
	return survivors

# Already-admitted LIVE rooms have frozen rosters, private engines and RNG.
# Start only their next due round while the calendar resolves DM. Do not
# publish a result, modify a reservation, or advance the persisted room.
func begin_segment_round(career: Dictionary,start: int,minutes: int) -> void:
	if not parallel_rounds or dedicated_coordinator or OS.get_thread_caller_id()!=OS.get_main_thread_id(): return
	if not career.has("_calendar_checkpoint_inflight") or not _early_round.is_empty() or not _round_views.is_empty() or not _restoring_ids.is_empty(): return
	if OS.get_environment("NR_DISABLE_OVERLAP")=="1": return
	var s:=state(career)
	if minutes<=0 or int(s["carry"])+minutes<ROUND_MINUTES: return
	var rooms: Array=s["active"]
	var seen: Dictionary={}
	for room in rooms:
		var id:=str(room["id"])
		if seen.has(id): return
		seen[id]=true
	var selected: Dictionary={}
	var cold: Array=[]
	var engines: Array=[]
	var selected_rooms: Array=[]
	var views: Array[RoundView]=[]
	var capture_started:=Time.get_ticks_usec()
	for room in rooms:
		var id:=str(room["id"])
		if not simulators.has(id):
			if early_boot and fuse_zero_round_boot and int(room.get("rounds",-1))==0 and not room.get("finished",false):
				cold.append(room)
			continue
		var sim: Simulator=simulators[id]
		var before:=int(room.get("rounds",0))
		if sim.finished or sim.result["rounds"].size()!=before: continue
		views.append(_stage_view(id,sim))
		selected[id]={"room":room,"engine":sim,"rounds":before}
		engines.append(sim)
		selected_rooms.append(room)
		# Do not move an unbounded UI snapshot allocation to the beginning
		# of the frame. Remaining rooms follow ordinary cooperative dispatch.
		if Time.get_ticks_usec()-capture_started>=4000: break
	# Only new, autonomous CPU rooms with disjoint physical reservations.
	# Workers receive private copies. A save, UI query or cancellation cannot
	# observe the simulated first round until the coordinator accepts it.
	var tickets: Array=[]
	var limit:=int(ProjectSettings.get_setting("threading/worker_pool/max_threads",-1))
	var workers:=Scheduler.worker_budget(OS.get_processor_count(),engines.size()+cold.size(),limit,round_worker_limit)
	# A successful cold reservation check covered every warm room too.
	# Until submission there is no yield or edit to any reserved roster.
	# Still check engine identity and scoreboard alignment independently.
	var owners_checked:=not cold.is_empty() and workers>1 and (Cuda.mode==0 or not Cuda.available(Cuda.FACEIT)) and _unique_cold_boot_reservations(rooms)
	if owners_checked:
		Simulator.RoleSystem.warm_cache()
		for room in cold:
			# As with warm rooms, allow one bounded capture before applying
			# the slice limit. A slow reservation scan alone must not leave
			# every worker idle on a cold-only segment.
			if (not tickets.is_empty() or not engines.is_empty()) and Time.get_ticks_usec()-capture_started>=4000: break
			var lobby: Dictionary=room["lobby"]
			if int(lobby.get("round_balance_model",-1))!=Simulator.ROUND_BALANCE_VERSION or int(lobby.get("rating_model_version",-1))!=Simulator.RatingV2.CURRENT or int(lobby.get("overtime_rules_version",-1))!=Simulator.ScoreRules.CURRENT: continue
			var id:=str(room["id"])
			var ticket:=_restore_ticket(room)
			tickets.append(ticket)
			selected[id]={"room":room,"ticket":ticket,"rounds":0,"seed":room["seed"],"lobby":lobby,"input":room.get("career_input")}
			_restoring_ids[id]=true
	if engines.is_empty() and tickets.is_empty(): return
	# A validated CPU wave can start the slowest rooms first. Apply the
	# permutation only to worker reads, never to settlement or validation.
	var order: Array=[]
	var measure:=balance_cpu_jobs and workers>1 and (Cuda.mode==0 or not Cuda.available(Cuda.FACEIT))
	var play:=func(slot: int):
		var index:=slot if order.is_empty() else int(order[slot])
		var started:=Time.get_ticks_usec() if measure else 0
		views[index].seal()
		var sim: Simulator=engines[index]
		sim.cuda_batch_scope=2
		if not sim.finished: sim.play_round()
		sim.cuda_batch_scope=0
		if measure: views[index].elapsed_us=Time.get_ticks_usec()-started
	var jobs:=_round_jobs(selected_rooms,engines,workers,play,owners_checked)
	if measure and int(jobs.count)<engines.size() and not _round_cost_us.is_empty():
		order.assign(_heavy_first(selected_rooms,_round_cost_us))
	if not tickets.is_empty():
		var warm: Callable=jobs["play"]
		var warm_count:=int(jobs["count"])
		# Do not wrap a rejected/legacy shard layout into larger jobs.
		var slots:=maxi(warm_count,mini(workers,warm_count+tickets.size()))
		var combined: Callable
		if balance_cpu_jobs and warm_count<=workers and tickets.size()+warm_count>slots:
			# One cursor for both kinds of CPU work. Flatten validated shards
			# so a long boot cannot strand its share of the remaining rounds.
			var cursor:=JobCursor.new()
			var boots:=tickets.size()
			var total:=boots+engines.size()
			combined=func(_slot: int):
				var i:=cursor.take()
				while i<total:
					if i<boots: _play_ticket(tickets[i])
					else: play.call(i-boots)
					i=cursor.take()
		else:
			var spare:=slots-warm_count if balance_cpu_jobs else 0
			combined=func(slot: int):
				var first: int=posmod(slot+spare,slots)
				for i in range(first,tickets.size(),slots): _play_ticket(tickets[i])
				for i in range(slot,warm_count,slots): warm.call(i)
		jobs={"play":combined,"count":slots}
	var clocks: Array[SlotClock]=[]
	if _trace_slots:
		for i in int(jobs["count"]): clocks.append(SlotClock.new())
		var work: Callable=jobs["play"]
		jobs["play"]=func(slot: int):
			work.call(slot)
			clocks[slot].finished_us=Time.get_ticks_usec()
	var handle:=Scheduler.begin_cooperative(jobs["play"],jobs["count"],workers,Scheduler.WORLD,"LIVE precompute / DM overlap",measure and int(jobs["count"])<=workers)
	_early_round={"handle":handle,"rooms":selected,"start":start,"carry":int(s["carry"]),"clocks":clocks}

# The cache is disposable; a rejected early result is replayed from the
# unchanged persisted round count, never applied twice.
func _validate_early_round(early: Dictionary,s: Dictionary,start: int,minutes: int,reuse: bool) -> Dictionary:
	if early.is_empty(): return {}
	var selected: Dictionary=early["rooms"]
	var valid: Dictionary={}
	var active_by_id: Dictionary={}
	var duplicate:=false
	for room in s["active"]:
		var id:=str(room["id"])
		if active_by_id.has(id): duplicate=true
		active_by_id[id]=room
	var boundary_ok:=reuse and not duplicate and int(early["start"])==start and int(early["carry"])==int(s["carry"]) and int(s["carry"])+minutes>=ROUND_MINUTES
	for id in selected:
		var row: Dictionary=selected[id]
		var room: Dictionary=active_by_id.get(id,{})
		if row.has("ticket"):
			_restoring_ids.erase(id)
			var ticket: Dictionary=row["ticket"]
			var boot: Simulator=ticket.get("completed")
			if not boundary_ok or not is_same(room,row["room"]) or simulators.has(id) or boot==null: continue
			if room.get("rounds")!=0 or room.get("finished",false) or room.get("seed")!=row["seed"] or boot.result["rounds"].size()!=1: continue
			if not is_same(room.get("lobby"),row["lobby"]) or not is_same(room.get("career_input"),row["input"]): continue
			CombatSnapshot.finish_lobby_history(ticket["history_source"],boot.result["lobby"])
			simulators[id]=boot
			_round_views[id]=ticket["view"]
			_fused_boot_rounds+=1
			valid[id]=true
			continue
		var sim: Simulator=row["engine"]
		if boundary_ok and not room.is_empty() and is_same(room,row["room"]) and int(room.get("rounds",0))==int(row["rounds"]) and is_same(simulators.get(id),sim) and sim.result["rounds"].size()==int(row["rounds"])+1:
			valid[id]=true
			var view: RoundView=_round_views.get(id)
			if view!=null and view.elapsed_us>0:
				var previous:=int(_round_cost_us.get(id,view.elapsed_us))
				_round_cost_us[id]=(previous+view.elapsed_us)>>1
		else:
			if is_same(simulators.get(id),sim): _forget_engine(str(id))
			_round_views.erase(id)
	return valid


func state(career: Dictionary) -> Dictionary:
	var raw_state: Variant=career.get("live_faceit")
	var s: Dictionary=raw_state if raw_state is Dictionary else {}
	Schema.fill_template(s,_STATE_TEMPLATE)
	# Legacy entries named people, not the account originally selected.
	# Preserve the original primary account UID only; never guess aliases
	# or subscribe to whichever replacement account that person now uses.
	if not bool(s.get("following_uid_v1",false)):
		var migrated: Array=[]
		var legacy: Array=s["following"] if s["following"] is Array else []
		for raw in legacy:
			if not raw is String or not raw.begins_with("npc_") or raw.begins_with("npc_alt_"): continue
			var uid := "faceit_primary_"+str(raw)
			if not uid in migrated: migrated.append(uid)
		s["following_legacy_people"]=legacy.duplicate()
		s["following"]=migrated
		s["following_uid_v1"]=true
	if not s["following"] is Array: s["following"]=[]
	s["carry"] = clampi(int(s["carry"]),0,ROUND_MINUTES-1)
	career["live_faceit"] = s
	return s


# After population migration, abandon only unfinished rooms whose participants
# no longer exist. Keep their snapshots for diagnostics; never award partial Elo.
func reconcile_restored_rooms(career: Dictionary) -> void:
	var s := state(career)
	var ids := {}
	for p in career.get("faceit_players",[]):
		ids[str(p["id"])] = true
	var valid: Array = []
	var abandoned: Array = Schema.dictionary_rows(s.get("recovery_rooms",[]))
	var claimed_people: Dictionary={}
	var claimed_rooms: Dictionary={}
	for game in Schema.dictionary_rows(s["active"]):
		var room_id:=str(game.get("id",""))
		var complete := Schema.valid_live_game(game) and not claimed_rooms.has(room_id)
		var owners: Dictionary={}
		if complete:
			for p in game["lobby"]["ours"]+game["lobby"]["theirs"]:
				var identity := str(p["id"])
				var owner := Accounts.owner_id(identity)
				if not ids.has(owner) or owners.has(owner) or claimed_people.has(owner) or (identity.begins_with("npc_alt_") and Accounts.alias_record(career,identity).is_empty()):
					complete = false
					break
				owners[owner]=true
		if complete and not World.matches_npc_sessions(career,game["lobby"]):
			complete=false
			game["recovery_reason"]="RESTORED_ACCOUNT_MISMATCH"
		if complete:
			valid.append(game)
			claimed_rooms[room_id]=true
			for owner in owners: claimed_people[owner]=true
		else:
			# Retain the conflicting room for recovery; do not settle it twice.
			abandoned.append(game)
			if not claimed_rooms.has(room_id): _forget_engine(room_id)
	s["active"] = valid
	# Recovery evidence is not a recent-match UI list. Never discard it.
	s["recovery_rooms"] = abandoned
	var daily: Dictionary = s["daily_completed"]
	for key in daily.keys():
		if not daily[key] is Dictionary:
			daily.erase(key)
			continue
		var row: Dictionary = daily[key]
		Schema.fill(row,{"maps":0,"rounds":0})
		row["maps"] = maxi(0,int(row["maps"]))
		row["rounds"] = maxi(0,int(row["rounds"]))

func _ensure_runtime_population(career: Dictionary) -> bool:
	var people: Variant=career.get("faceit_players",[])
	if people is Array and people.size()==World.POPULATION:
		_validated_extended_roster=[]
		_validated_extended_size=-1
		return true
	if people is Array and people.size()>World.POPULATION and bool(career.get("population_schema_v4",false)):
		if _validated_extended_size==people.size() and is_same(_validated_extended_roster,people):
			return true
		if World.roster_complete(people,career):
			_validated_extended_roster=people
			_validated_extended_size=people.size()
			return true
	# Only genuinely incomplete/legacy rosters need repair. Never run normal
	# queue work on an unrepairable extended roster.
	World.ensure_world(career)
	people=career.get("faceit_players",[])
	if not people is Array or not World.roster_complete(people,career):
		_validated_extended_roster=[]
		_validated_extended_size=-1
		return false
	_validated_extended_roster=people if people.size()>World.POPULATION else []
	_validated_extended_size=people.size() if people.size()>World.POPULATION else -1
	return true

# Called only with two newly constructed World.live_snapshot teams. Most
# fields already pass through CombatSnapshot.field. The three scalar career
# labels and motivation are the only projected values read by reference;
# malformed container-valued legacy data keeps the old conservative copy.
static func _take_owned_offer(lobby: Dictionary) -> Dictionary:
	for side in ["ours","theirs"]:
		for p in lobby[side]:
			var motivation: Variant=p["dynamic_career"]["motivation"]
			if motivation is Array or motivation is Dictionary: return lobby.duplicate(true)
			var life: Dictionary=p["career_life"]
			for key in ["club","mix","club_tier"]:
				var value: Variant=life.get(key)
				if value is Array or value is Dictionary: return lobby.duplicate(true)
	# Party groups come from ranked assembly. The queue reads their members
	# during invitation/claim, but the persisted lobby owns its own marks.
	lobby["party_groups"]=lobby["party_groups"].duplicate(true)
	return lobby

func ensure(career: Dictionary, day: int, hour: int, excluded: Array = [], minute: int = -1, tree: SceneTree = null, dispatch: Variant = null, audit: Dictionary = {}) -> void:
	var s := state(career)
	var active: Array = s["active"]
	var at := hour*60 if minute < 0 else minute
	var absolute := (day-1)*1440+at
	# Refresh real arrivals before each matchmaking poll. Returned public
	# identities are legitimate extra slots, not a missing catalog. A full
	# startup migration here used to run twice per round for such careers.
	if not _ensure_runtime_population(career): return
	var metrics: Dictionary=dispatch.max_profile if dispatch!=null and "max_profile" in dispatch else audit
	var trace:=not metrics.is_empty()
	var busy_started:=Time.get_ticks_usec() if trace else 0
	var shared: Dictionary=dispatch.room_snapshot(career) if dispatch is Object and dispatch.has_method("room_snapshot") else {}
	var live_owners: Dictionary=shared.owners if not shared.is_empty() else {}
	# The queue only reads owners. Match assembly marks newly claimed slots.
	# Most polls do not admit a room. Borrow the validated view up to the
	# first successful claim, then extend only our private copy.
	var borrowed:=indexed_poll and not shared.is_empty()
	var busy: Dictionary=shared.busy if borrowed else (shared.busy.duplicate() if not shared.is_empty() else World.live_busy_ids(career,live_owners))
	if trace: metrics["mm_busy_us"]=int(metrics.get("mm_busy_us",0))+Time.get_ticks_usec()-busy_started
	# Reuse same-poll availability only until a yield. Pending offers,
	# replacement owners and retries always need a live check.
	var checked: Dictionary={}
	# A second poll at the same timestamp still cleans the queue. It won't
	# use a roster of prechecked candidates unless a new spawn is due.
	var last_spawn:=int(s["last_spawn"])
	var spawning:=last_spawn==-1 or last_spawn>absolute or absolute-last_spawn>=SPAWN_INTERVAL
	var published: Variant=career.get("shared_faceit_queue") if trace else null
	var arrival:=trace and (not published is Dictionary or int(published.get("tick",-1))!=floori(float(absolute)/Queue.STEP))
	var queue_start:=Time.get_ticks_usec() if trace else 0
	if tree != null:
		await Queue.refresh(career,day,at,[],excluded,tree,{},dispatch,live_owners,checked if dispatch!=null and spawning else null)
	else:
		Queue.refresh(career,day,at,[],excluded,null,{},dispatch,live_owners,checked if dispatch!=null and spawning else null)
	if trace:
		var duration:=Time.get_ticks_usec()-queue_start
		var stage:="queue_arrivals_us" if arrival else "queue_cleanup_us"
		metrics[stage]=int(metrics.get(stage,0))+duration
		metrics["queue_us"]=int(metrics.get("queue_us",0))+duration
		metrics["queue_polls"]=int(metrics.get("queue_polls",0))+1
	var clock_driven := bool(career.get("clock_faceit_v2",false))
	# A poll has one immutable game timestamp. There is no room/start budget;
	# legacy spawn_window counters may be present in saves but are not gates.
	if int(s["last_spawn"])>absolute:
		s["last_spawn"] = -1
	if int(s["last_spawn"])!=-1 and absolute-int(s["last_spawn"])<SPAWN_INTERVAL:
		return
	s["last_spawn"] = absolute
	var slice_started := Time.get_ticks_usec()
	var excluded_owners := {}
	for id in excluded+Queue.reserved(career):
		excluded_owners[Accounts.owner_id(str(id))] = true
	var candidates: Array = []
	var mm_start:=Time.get_ticks_usec() if trace else 0
	var rare: Array = []
	var contracts: Dictionary=career.get("darknet_service",{}).get("npc_active",{})
	var contract_helpers: Dictionary=career.get("darknet_service",{}).get("npc_helpers",{})
	var aliases := Accounts.aliases_by_owner(career) if clock_driven or not contracts.is_empty() else {}
	var by_id := {}
	var duo_loans: Array=[]
	# Only the stable physical layout is shared between polls. Resolve
	# helpers, aliases, bans, availability and registered groups live below.
	if dispatch!=null and dispatch.prepare(career):
		by_id=dispatch.by_id
	else:
		for p in career["faceit_players"]: by_id[str(p["id"])] = p
	# After a queue yield an earlier check is stale. Use the same guarded
	# availability path as cleanup, only for this uninterrupted slice.
	var availability: Queue._ScanInputs=null
	var recheck:=PackedFloat64Array()
	var recheck_start:=0
	var owners_in_queue:=Queue.entries_of(career).keys()
	var direct:=PackedFloat64Array()
	var direct_start:=0
	var plain:=SimBatch.enabled and SimBatch.clock_batches and owners_in_queue.size()>=16
	for pos in owners_in_queue.size():
		var owner: Variant=owners_in_queue[pos]
		if tree!=null and Time.get_ticks_usec()-slice_started>=DISPATCH_SLICE_US:
			direct.clear()
			recheck.clear()
			checked.clear()
			availability=null
			await tree.process_frame
			slice_started=Time.get_ticks_usec()
		if busy.has(owner) or excluded_owners.has(owner): continue
		var p: Dictionary = by_id.get(owner,{})
		if p.is_empty(): continue
		if not is_same(checked.get(owner),p):
			if availability==null: availability=Queue._scan_inputs(career,day,at,false)
			if Queue._scan_banned(career,str(owner),day,availability): continue
			# A yielded scan can leave only its final slice verified. Batch the
			# unchecked prefix too. Live receipts always win over the packet.
			if plain and (checked.is_empty() or owners_in_queue.size()-checked.size()>=16) and not availability.guards.is_empty() and pos>=recheck_start+recheck.size():
				recheck_start=pos
				recheck=Queue._online_batch(owners_in_queue,pos,day,at,availability,by_id)
				if recheck.is_empty(): availability.guards.clear()
			var answer:=recheck[pos-recheck_start] if pos-recheck_start<recheck.size() else -1.0
			if not Queue._online(career,p,day,at,availability,answer): continue
		if plain:
			if pos>=direct_start+direct.size():
				direct_start=pos
				var stop:=mini(pos+128,owners_in_queue.size())
				direct=SimBatch.run(owners_in_queue,[SimBatch.PROFILES,by_id,aliases,contracts,contract_helpers,pos,stop])
				plain=direct.size()==stop-pos
			if plain and direct[pos-direct_start]==1:
				candidates.append(p)
				continue
		var profile := Accounts.background_profile(career,p,day,aliases,at) if clock_driven or contracts.has(owner) or contract_helpers.has(owner) else Accounts.primary_profile(p)
		# Only another account needs its own ban lookup.
		if profile.is_empty() or (profile["id"]!=owner and Moderation.banned(career,str(profile["id"]),day)): continue
		if DarknetDuo.loan(profile):
			duo_loans.append(profile)
			continue
		var lead:=str(contract_helpers.get(owner,""))
		if not lead.is_empty():
			var contract: Dictionary=contracts.get(lead,{})
			var lead_person: Dictionary=by_id.get(lead,{})
			if not lead_person.is_empty() and not busy.has(lead) and not excluded_owners.has(lead) and not Moderation.banned(career,lead,day) and Activity.can_play(career,lead_person,day,at):
				if DarknetDuo.wait_for_partner(contract.get("work_shift",{}),day,at,Queue.waiting(career,str(owner),absolute),Queue.queued(career,lead)):
					DarknetWork.observe(contract,str(owner),absolute,"WAIT_FOR_PARTNER","duo")
					continue
		if World.potential_account_buyer(profile) and not contract_helpers.has(owner):
			rare.append(profile)
		else:
			candidates.append(profile)
	# Explicit controller intent is projected into the same group/owner view.
	# Its members are neither held for a later poll nor admitted twice.
	availability=null
	if trace:
		metrics["mm_profiles_us"]=int(metrics.get("mm_profiles_us",0))+Time.get_ticks_usec()-mm_start
		metrics["mm_candidates"]=int(metrics.get("mm_candidates",0))+candidates.size()
	var registered := World.registered_ranked_group(career,day,at,by_id,busy)
	var explicit_groups: Array=[]
	if not registered.is_empty():
		explicit_groups.append(registered)
		for person in registered:
			var owner := Accounts.owner_id(str(person["id"]))
			excluded_owners.erase(owner)
			candidates=candidates.filter(func(row): return Accounts.owner_id(str(row["id"]))!=owner)
			rare=rare.filter(func(row): return Accounts.owner_id(str(row["id"]))!=owner)
			duo_loans=duo_loans.filter(func(row): return Accounts.owner_id(str(row["id"]))!=owner)
			candidates.append(person)
	var entry_view := Queue.scheduling_entries(career,registered)
	if not registered.is_empty():
		var human: Dictionary=Queue.state(career)["human"]
		var center := World.average(registered)
		var radius := RankedPolicy.radius_at(center,int(human["since"]),absolute)
		var paid_groups: Array=[]
		var compatible := World.ranked_candidate_pool(career,candidates,duo_loans,registered,center,radius,absolute,paid_groups,explicit_groups,entry_view)
		compatible=compatible.filter(func(row):
			var id := str(row["id"])
			return not Rules.is_blocked(career,id) and not Rules.is_blocked(career,Accounts.owner_id(id)))
		human["diagnostics"]={"stamp":absolute,"radius":radius,"queued":Queue.count(career),"compatible":compatible.size()}
	# Rare substitutions are optional, not a way to fill a missing tenth
	# seat. A fresh entry cannot participate until its first real poll.
	if candidates.size()+duo_loans.size()<10: return
	var ready := {}
	for pool in [candidates,duo_loans]:
		for row in pool:
			var owner:=Accounts.owner_id(str(row.id))
			var entry: Dictionary=entry_view.get(owner,{})
			var age:=absolute-int(entry.get("since",absolute))
			if age>=SPAWN_INTERVAL and age<Queue.MAX_WAIT_MINUTES and int(entry.get("until",0))>absolute:
				ready[owner]=true
	if ready.size()<10: return
	var attempts := 0
	var attempted: Dictionary = {}
	var anchor_start:=Time.get_ticks_usec() if trace else 0
	var anchors := World.ranked_anchors(career,candidates,duo_loans,absolute,explicit_groups,entry_view)
	if trace: metrics["mm_anchors_us"]=int(metrics.get("mm_anchors_us",0))+Time.get_ticks_usec()-anchor_start
	var cursor := 0
	var failed_reads:=0
	var band: LiveBand.AnchorIndex=null
	# A successful invitation only removes complete groups. Unaffected
	# anchors retain their exact age and tie order for this poll. Rebuild
	# only after a refusal, when LFG.prune can dissolve a queued party.
	while ready.size()>=10 and cursor<anchors.size():
		if tree!=null and Time.get_ticks_usec()-slice_started>=DISPATCH_SLICE_US:
			band=null
			failed_reads=0
			# Calendar.advance awaits this entire continuation before committing
			# its next minute. No yield between invitation and publication.
			await tree.process_frame
			slice_started=Time.get_ticks_usec()
			entry_view=Queue.scheduling_entries(career,registered)
		var search: Dictionary = anchors[cursor]
		cursor+=1
		if attempted.has(search["key"]): continue
		if indexed_poll:
			if _reserved_anchor(search,busy): continue
		elif search["fixed"].any(func(p): return busy.has(Accounts.owner_id(str(p["id"])))): continue
		attempted[search["key"]]=true
		attempts+=1
		# Large queues amortize the index over several accepted offers.
		# Small queues still pay for it only after an unsuccessful attempt.
		if index_ordinary_anchors and band==null and (failed_reads==1 or (failed_reads==0 and candidates.size()>=80)) and explicit_groups.is_empty() and duo_loans.is_empty():
			var index_start:=Time.get_ticks_usec() if trace else 0
			band=LiveBand.prepare(candidates,entry_view,absolute,Accounts.owner_id)
			if trace: metrics["mm_index_us"]=int(metrics.get("mm_index_us",0))+Time.get_ticks_usec()-index_start
		var attempt_started:=Time.get_ticks_usec() if trace else 0
		# Failed solo searches still consume their exact attempt number. The
		# local RNG is first used after the ten-player viability gate.
		var assembled: Dictionary={}
		if band==null or not band.too_few(search,candidates,entry_view,absolute):
			var rng := RandomNumberGenerator.new()
			rng.seed = ("%d/%d/%d/%s" % [absolute,int(s["serial"]),attempts,str(search["key"])]).hash()
			assembled=World.ranked_attempt(career,search,candidates,duo_loans,rare,day,at,rng,explicit_groups,entry_view,true,{},band)
		if trace:
			metrics["mm_attempts"]=int(metrics.get("mm_attempts",0))+1
			metrics["mm_attempt_us"]=int(metrics.get("mm_attempt_us",0))+Time.get_ticks_usec()-attempt_started
			if band!=null: metrics["mm_indexed"]=int(metrics.get("mm_indexed",0))+1
		if assembled.is_empty():
			failed_reads+=1
			continue
		failed_reads=0
		var selected: Array=assembled["ours"]+assembled["theirs"]
		var controller_match := selected.any(func(person): return str(person["id"])=="you")
		var owners: Dictionary={}
		for person in selected:
			var owner := Accounts.owner_id(str(person["id"]))
			if owner.is_empty() or owners.has(owner) or busy.has(owner) or excluded_owners.has(owner) or (owner!="you" and not by_id.has(owner)): break
			owners[owner]=true
		if owners.size()!=10: continue
		if tree!=null and Time.get_ticks_usec()-slice_started>=DISPATCH_SLICE_US:
			band=null
			await tree.process_frame
			slice_started=Time.get_ticks_usec()
			entry_view=Queue.scheduling_entries(career,registered)
		var offer_start:=Time.get_ticks_usec() if trace else 0
		var player_lobby: Dictionary={}
		if controller_match:
			player_lobby=World.dispatched_player_lobby(career,assembled,day,absolute)
			if player_lobby.is_empty(): continue
		# invite only reads IDs, ratings, fatigue and party membership. Freeze
		# combat inputs only after all ten accept, still before recover_break.
		var invitation := {"ours":assembled["ours"],"theirs":assembled["theirs"],"party_groups":assembled["party_groups"]}
		var rejected := Queue.invite(career,invitation,day,at,true,entry_view)
		if controller_match: Queue.state(career)["last_player_declines"]=rejected.size()
		if not rejected.is_empty():
			band=null
			var rejected_owners := {}
			for rejected_id in rejected:
				var rejected_owner := Accounts.owner_id(str(rejected_id))
				rejected_owners[rejected_owner]=true
				ready.erase(rejected_owner)
			if registered.any(func(person): return rejected_owners.has(Accounts.owner_id(str(person["id"])))):
				var group_owners := {}
				for person in registered:
					var dropped_owner := Accounts.owner_id(str(person["id"]))
					group_owners[dropped_owner]=true
					ready.erase(dropped_owner)
				candidates=candidates.filter(func(person): return not group_owners.has(Accounts.owner_id(str(person["id"]))))
				registered=[]
				explicit_groups=[]
			entry_view=Queue.scheduling_entries(career,registered)
			candidates=candidates.filter(func(person): return entry_view.has(Accounts.owner_id(str(person["id"]))))
			duo_loans=duo_loans.filter(func(person): return Queue.queued(career,str(person["id"])))
			rare=rare.filter(func(person): return Queue.queued(career,str(person["id"])))
			anchors=World.ranked_anchors(career,candidates,duo_loans,absolute,explicit_groups,entry_view)
			cursor=0
			continue
		# Identity evidence must come from the authoritative selected profiles,
		# not reduced combat snapshots (which intentionally omit private UIDs).
		var ours: Array=[]
		var theirs: Array=[]
		var npc_identity_lobby := {}
		if not controller_match:
			ours=_freeze_team(assembled["ours"],by_id,absolute)
			theirs=_freeze_team(assembled["theirs"],by_id,absolute)
			invitation["ours"]=ours
			invitation["theirs"]=theirs
			npc_identity_lobby={"ours":ours,"theirs":theirs}
			MatchIdentity.freeze(career,npc_identity_lobby,assembled["ours"],assembled["theirs"])
			if not World.matches_npc_sessions(career,npc_identity_lobby):
				push_warning("LIVE offer has stale or incomplete account evidence; not consuming queue.")
				continue
			npc_identity_lobby.erase("ours")
			npc_identity_lobby.erase("theirs")
		if controller_match:
			Queue.publish_offer(career,player_lobby)
			registered=[]
			explicit_groups=[]
		else:
			Queue.consume(career,invitation,absolute)
		if borrowed:
			busy=busy.duplicate()
			borrowed=false
		for person in selected:
			var owner := Accounts.owner_id(str(person["id"]))
			busy[owner]=true
			ready.erase(owner)
			if not controller_match: Activity.recover_break(by_id[owner],day,at)
		if indexed_poll:
			var survivors: Variant=band.survivors(selected,candidates) if band!=null and not controller_match else null
			if survivors is Array:
				candidates=survivors
				if trace: metrics["mm_index_deletions"]=int(metrics.get("mm_index_deletions",0))+1
			else:
				candidates=_unclaimed(candidates,owners)
				# A rare substitution or alias may not have a canonical slot.
				if band!=null: band.physical=false
			duo_loans=_unclaimed(duo_loans,owners)
			rare=_unclaimed(rare,owners)
		else:
			candidates = candidates.filter(func(person: Dictionary) -> bool: return not owners.has(Accounts.owner_id(str(person["id"]))))
			duo_loans = duo_loans.filter(func(person: Dictionary) -> bool: return not owners.has(Accounts.owner_id(str(person["id"]))))
			rare = rare.filter(func(person: Dictionary) -> bool: return not owners.has(Accounts.owner_id(str(person["id"]))))
		entry_view=Queue.scheduling_entries(career,registered)
		if band!=null:
			if controller_match or not band.consume(selected,candidates,entry_view):
				band=null
			elif trace:
				metrics["mm_index_consumed"]=int(metrics.get("mm_index_consumed",0))+1
		s["serial"] = int(s["serial"]) + 1
		if controller_match: continue
		var radius := int(assembled["radius"])
		var center := float(assembled["center"])
		var id := str(int(s["serial"]))
		var map_name: String = Rules.MAPS[(int(s["serial"]) - 1) % Rules.MAPS.size()]
		var lobby := {"ours": ours, "theirs": theirs, "our_avg": World.average(ours), "enemy_avg": World.average(theirs), "map": map_name, "party_groups": assembled["party_groups"], "search_range": radius, "search_center": center, "search_wait_minutes":absolute-int(search["since"]), "wide": radius>=400}
		var seed_value := absi(("%s:%s" % [career.get("world_seed",career.get("player_name", "")), id]).hash()) % 2147483647
		# These arrays were built above from detached combat snapshots, not
		# from assembled career profiles. There is no yield after the offer.
		var frozen_lobby: Dictionary = _take_owned_offer(lobby) if transfer_owned_offers else lobby.duplicate(true)
		if clock_driven:
			frozen_lobby["auto_role_seed"] = seed_value
		frozen_lobby["match_start"] = absolute
		frozen_lobby["warmup_policy"] = Simulator.RoundV4.WARMUP_POLICY
		frozen_lobby["round_balance_model"] = Simulator.ROUND_BALANCE_VERSION
		frozen_lobby["rating_model_version"] = Simulator.RatingV2.CURRENT
		frozen_lobby["overtime_rules_version"] = Simulator.ScoreRules.CURRENT
		frozen_lobby["ranked_grief_v1"] = true
		frozen_lobby["grief_day"] = day
		frozen_lobby.merge(npc_identity_lobby,true)
		Accounts.freeze_alt_motives(career,frozen_lobby,day,[frozen_lobby["ours"],frozen_lobby["theirs"]])
		Chemistry.freeze(career,frozen_lobby,day)
		CSMeta.freeze(frozen_lobby,day)
		active.append({
			"id": id,
			"seed": seed_value,
			"rounds": 0,
			"lobby": frozen_lobby,
			# start_match consumes career inputs that are not fully represented by the
			# frozen lobby (condition, development, role history and controller state).
			# Persist a minimal immutable snapshot so a JSON-restored LIVE match replays
			# with the exact same inputs instead of silently falling back to {}.
			"career_input": _career_input_snapshot(career, day),
			"finished": false
		})
		active.back()["started_at"] = absolute
		if trace: metrics["mm_offer_us"]=int(metrics.get("mm_offer_us",0))+Time.get_ticks_usec()-offer_start
		var followed_accounts: Array = s["following"]
		if indexed_poll and followed_accounts.is_empty(): continue
		var followed := PackedStringArray()
		for member in ours+theirs:
			var uid := match_follow_uid(frozen_lobby,str(member["id"]))
			if not uid.is_empty() and uid in followed_accounts:
				followed.append(str(member["name"]))
		if not followed.is_empty():
			s["follow_news"].push_front({"id":id,"day":day,"name":", ".join(followed),"map":map_name})
			while s["follow_news"].size()>30:
				s["follow_news"].pop_back()


static func _freeze_team(team: Array,by_id: Dictionary,absolute: int) -> Array:
	var frozen: Array=[]
	for person in team:
		var snapshot := World.live_snapshot(person)
		var owner: Dictionary=by_id.get(Accounts.owner_id(str(person["id"])),{})
		var live_condition: Dictionary=owner.get("condition",{})
		if live_condition.has("last_npc_wake_at"):
			var condition: Dictionary=snapshot.get("condition",{})
			condition["sleep_debt"]=clampf((float(live_condition.get("sleep_debt_minutes",0.0))+float(maxi(0,absolute-int(live_condition["last_npc_wake_at"])-960)))/60.0,0.0,12.0)
			snapshot["condition"]=condition
		snapshot["potential_account_buyer"]=World.potential_account_buyer(person)
		frozen.append(snapshot)
	return frozen

# Includes existing and newly admitted reservations, not just the missing
# subset. Never fuse if a repeated ID or physical operator could share work.
static func _unique_cold_boot_reservations(games: Array) -> bool:
	if _verified_rosters(games,[],false): return true
	var ids: Dictionary={}
	var owners: Dictionary={}
	for game in games:
		var id:=str(game.get("id",""))
		if id.is_empty() or ids.has(id): return false
		ids[id]=true
		var lobby: Variant=game.get("lobby")
		if not lobby is Dictionary: return false
		for side in ["ours","theirs"]:
			var team: Variant=lobby.get(side)
			if not team is Array or team.size()!=5: return false
			for member in team:
				if not member is Dictionary or not member.get("id") is String: return false
				var owner:=Accounts.owner_id(member["id"])
				if owner.is_empty() or owner=="you" or owners.has(owner): return false
				owners[owner]=true
	return true

func fused_boot_round_count() -> int:
	return _fused_boot_rounds

# Restore private engines without publishing or replaying the same room from UI.
func _prepare_round_group_cooperative(games: Array,offset: int,last: int,workers: int,tree: SceneTree,ready: Variant=null) -> Array:
	var missing: Array=[]
	var zero_rounds: Array[bool]=[]
	var seen: Dictionary={}
	for i in range(offset,last):
		var game: Dictionary=games[i]
		var id:=str(game["id"])
		if seen.has(id): return []
		seen[id]=true
		if not simulators.has(id):
			missing.append(_restore_ticket(game))
			zero_rounds.append(int(game["rounds"])==0 and not bool(game.get("finished",false)) and (not ready is Dictionary or not ready.has(id)))
	if not missing.is_empty():
		# advance has reserved the ordinary next round for this exact boundary.
		# Only first-ever rounds may ride the restore worker; legacy or nonzero
		# replay and CUDA queue/packet discovery retain the existing transport.
		var may_fuse:=fuse_zero_round_boot and ready is Dictionary and workers>1 and (true in zero_rounds) and (Cuda.mode==0 or not Cuda.available(Cuda.FACEIT)) and _unique_cold_boot_reservations(games)
		Simulator.RoleSystem.warm_cache()
		var restored: Array=[]
		restored.resize(missing.size())
		var views: Array[RoundView]=[]
		if may_fuse: views.resize(missing.size())
		for game in missing: _restoring_ids[str(game["id"])]=true
		var starts: Array[Simulator]=[]
		var started:=Time.get_ticks_usec()
		for room in missing:
			if Time.get_ticks_usec()-started>=4000:
				await tree.process_frame
				started=Time.get_ticks_usec()
			starts.append(_legacy_start(room,true))
		var lock:=Mutex.new()
		var replay:=func(i: int):
			var sim:=_restore_engine(missing[i],starts[i],true)
			var view: RoundView
			if may_fuse and zero_rounds[i] and sim.owned_live_context and sim.rating_model_version==Simulator.RatingV2.CURRENT and sim.overtime_rules_version==Simulator.ScoreRules.CURRENT and not sim.finished and sim.result["rounds"].is_empty():
				# Keep the zero-round screen readable until the usual group join.
				# Playing does not mutate the frozen lobby or start-time diary.
				view=_capture_view(sim)
				view.seal()
				sim.cuda_batch_scope=2
				sim.play_round()
				sim.cuda_batch_scope=0
				if sim.result["rounds"].size()!=1:
					# An incomplete worker result is never reusable. The normal
					# coordinator fallback below rebuilds from the actual room.
					view=null
					sim=null
			lock.lock()
			restored[i]=sim
			if may_fuse: views[i]=view
			lock.unlock()
		await Scheduler.run_cooperative(replay,missing.size(),workers,tree,Scheduler.WORLD,"Restore independent LIVE matches")
		for i in range(missing.size()):
			var id:=str(missing[i]["id"])
			if restored[i] is Simulator:
				CombatSnapshot.finish_lobby_history(missing[i]["history_source"],restored[i].result["lobby"])
				if may_fuse and views[i]!=null:
					_round_views[id]=views[i]
					ready[id]=true
					_fused_boot_rounds+=1
				simulators[id]=restored[i]
			_restoring_ids.erase(id)
	var engines: Array=[]
	for i in range(offset,last): engines.append(engine(games[i]))
	return engines


# Borrow the clock's read-only physical ID index only after the workers
# joined. Validate all ten owners against current roster slots. Account
# ownership, loans and session stamps are still checked by World.settle_live.
static func _confirmed_owner_index(career: Dictionary, result: Dictionary, dispatch: Variant) -> Dictionary:
	if not dispatch.prepare(career): return {}
	var board: Variant=result.get("scoreboard")
	if not board is Array or board.size()!=10: return {}
	var players: Array=career["faceit_players"]
	for row in board:
		if not row is Dictionary: return {}
		var owner:=Accounts.owner_id(str(row.get("id","")))
		var slot:=int(dispatch.slot_of.get(owner,-1))
		if slot<0 or slot>=players.size() or not is_same(players[slot],dispatch.by_id.get(owner)) or players[slot].get("id")!=owner:
			return {}
	return dispatch.by_id

func advance(career: Dictionary, start: int, minutes: int, excluded: Array = [], tree: SceneTree = null, dispatch: Variant = null, audit: Dictionary = {}) -> void:
	# Elapsed wall times include cooperative waits. Queue is nested in ensure.
	var metrics: Dictionary=dispatch.max_profile if dispatch!=null and "max_profile" in dispatch else audit
	var trace:=not metrics.is_empty()
	var phase_us:=Time.get_ticks_usec() if trace else 0
	var early:=_early_round
	# Matchmaking at the start boundary uses only persisted rooms and
	# career data. It never consults a running engine. Let the independent
	# precomputed round overlap this pass; its detached view stays active.
	var s := state(career)
	var elapsed := 0
	if tree != null:
		await ensure(career, floori(float(start) / 1440.0) + 1, floori(float(start % 1440) / 60.0), excluded,start%1440,tree,dispatch)
	else:
		ensure(career, floori(float(start) / 1440.0) + 1, floori(float(start % 1440) / 60.0), excluded,start%1440,null,dispatch,metrics)
	if trace:
		metrics["ensure_us"]=int(metrics.get("ensure_us",0))+Time.get_ticks_usec()-phase_us
		phase_us=Time.get_ticks_usec()
	# Always join (also on pause or close) before validation, engine
	# access or publication. Preserve the original order of settlements.
	if not early.is_empty():
		var first_frame:=Engine.get_process_frames() if trace else 0
		await Scheduler.finish_cooperative(early["handle"],tree)
		if trace:
			var joined:=Time.get_ticks_usec()
			metrics["wait_frames"]=int(metrics.get("wait_frames",0))+Engine.get_process_frames()-first_frame
			var last_done:=phase_us
			for clock in early.get("clocks",[]): last_done=maxi(last_done,clock.finished_us)
			metrics["wait_early_us"]=int(metrics.get("wait_early_us",0))+joined-phase_us
			if not early.get("clocks",[]).is_empty():
				metrics["wait_delivery_us"]=int(metrics.get("wait_delivery_us",0))+joined-last_done
		_early_round={}
	var boots_before:=_fused_boot_rounds
	var already_played:=_validate_early_round(early,s,start,minutes,tree!=null and parallel_rounds)
	var slice_started := Time.get_ticks_usec()
	if trace:
		metrics["join_validate_us"]=int(metrics.get("join_validate_us",0))+slice_started-phase_us
		metrics["early_boots"]=int(metrics.get("early_boots",0))+_fused_boot_rounds-boots_before
		metrics["early_rooms"]=int(metrics.get("early_rooms",0))+already_played.size()
	# Short clock steps need no roster DispatchIndex, but worker waits
	# still pump actual frames. Observe them without changing any budget.
	var fallback_frame_us: Array[int] = [0]
	var mark_frame := Callable()
	if tree!=null and dispatch==null and OS.get_thread_caller_id()==OS.get_main_thread_id():
		mark_frame=func() -> void: fallback_frame_us[0]=Time.get_ticks_usec()
		if tree.process_frame.connect(mark_frame)!=OK: mark_frame=Callable()
	while elapsed < maxi(0, minutes):
		var step := mini(minutes - elapsed, ROUND_MINUTES - int(s["carry"]))
		s["carry"] = int(s["carry"]) + step
		elapsed += step
		if int(s["carry"]) < ROUND_MINUTES:
			break
		s["carry"] = 0
		var active: Array = s["active"]
		var recent: Array = s["recent"]
		if trace:
			phase_us=Time.get_ticks_usec()
			metrics["room_rounds"]=int(metrics.get("room_rounds",0))+active.size()
		var round_games := active.duplicate()
		var generation := dedicated_coordinator and Scheduler.generation_coordinator()
		var workers := Scheduler.worker_budget(OS.get_processor_count(),round_games.size(),int(ProjectSettings.get_setting("threading/worker_pool/max_threads",-1)),round_worker_limit,generation) if parallel_rounds and (dedicated_coordinator or OS.get_thread_caller_id()==OS.get_main_thread_id()) else 1
		# Cooperative gameplay already yields until independent work joins.
		# Use its available workers even for small groups; synchronous callers
		# retain the established threshold and the duplicate-room guard.
		var minimum := GENERATION_PARALLEL_ROOMS if generation else (COOPERATIVE_PARALLEL_ROOMS if tree!=null else MIN_PARALLEL_ROOMS)
		# Use the common scheduler capacity; no subsystem owns a fixed CPU set.
		var group_plan := _round_group_plan(round_games,workers,minimum,generation)
		# This fallback alone is local and cleared on yields. Never clear or
		# edit a borrowed roster; revalidate each result independently.
		var settlement_index: Dictionary = {}
		var cursor:=0
		for group_size in group_plan:
			var offset:=cursor
			cursor+=group_size
			# Worker joins and queue refreshes can already have yielded to the UI.
			if dispatch!=null:
				slice_started=maxi(slice_started,int(dispatch.frame.started_us))
			elif mark_frame.is_valid() and fallback_frame_us[0]>slice_started:
				# Only a newer observed frame can reset the 4 ms gate.
				# Do not reuse the previous frame's physical roster lookup.
				slice_started=fallback_frame_us[0]
				settlement_index.clear()
			if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
				settlement_index.clear()
				await tree.process_frame
				slice_started = Time.get_ticks_usec()
			var last := cursor
			var engines: Array = []
			var sliced: bool=tree!=null and dispatch!=null and dispatch.frame.busy
			var joined: bool=tree!=null and _release_joined_group(round_games,offset,last,already_played,sliced)
			if joined:
				# Publication below still visits every engine in the original order.
				settlement_index.clear()
			elif tree!=null and (parallel_rounds or last-offset==1):
				# Small groups retain their original ordering but replay may still
				# be expensive. Join worker completion cooperatively.
				var prepare_start:=Time.get_ticks_usec() if trace else 0
				engines=await _prepare_round_group_cooperative(round_games,offset,last,workers,tree,already_played)
				if trace: metrics["cpu_restore_us"]=int(metrics.get("cpu_restore_us",0))+Time.get_ticks_usec()-prepare_start
				if not engines.is_empty():
					# Even a single private round must not block rendering. The
					# same detached view protects UI reads while it computes.
					var play_start:=Time.get_ticks_usec() if trace else 0
					await _play_round_group_cooperative(round_games,offset,engines,workers,tree,already_played)
					if trace: metrics["cpu_play_us"]=int(metrics.get("cpu_play_us",0))+Time.get_ticks_usec()-play_start
				settlement_index.clear()
			elif workers>1 and last-offset>=minimum:
				engines=_prepare_round_group(round_games,offset,last,workers)
				if not engines.is_empty(): _play_round_group(engines,workers)
			# No room slice or populated engine array is needed on the serial path.
			for index in range(offset,last):
				# Only yield inside fully joined waves with retained pre-round
				# views. Never expose a later room's score before its publication.
				if sliced and joined:
					if dispatch.frame.needs_frame():
						settlement_index.clear()
						await tree.process_frame
					_release_view(str(round_games[index]["id"]))
				var game: Dictionary = round_games[index]
				var match_engine: Simulator = engine(game) if engines.is_empty() else engines[index-offset]
				if engines.is_empty() and not already_played.has(str(game["id"])) and not match_engine.finished: match_engine.play_round()
				game["rounds"] = match_engine.result["rounds"].size()
				if match_engine.finished:
					var settlement_start:=Time.get_ticks_usec() if trace else 0
					var ended := start+elapsed
					var began := int(game.get("started_at",ended-1))
					var played_day := floori(float(began)/1440.0)+1
					var end_minute := ended-(played_day-1)*1440
					var owners := _confirmed_owner_index(career,match_engine.result,dispatch) if dispatch!=null else settlement_index
					if owners.is_empty():
						if settlement_index.is_empty():
							for person in career["faceit_players"]:
								settlement_index[person["id"]]=person
						owners=settlement_index
					var accepted:=World.settle_live(career,match_engine.result,played_day,end_minute,owners,int(game.get("started_at",Activity.LifeTime.NONE)),metrics)
					if trace: metrics["settle_us"]=int(metrics.get("settle_us",0))+Time.get_ticks_usec()-settlement_start
					if not accepted:
						# Preserve the room for diagnosis rather than count an unapplied result.
						var recovery: Array = Schema.dictionary_rows(s.get("recovery_rooms",[]))
						var rejected:=game.duplicate(true)
						rejected["recovery_result"]=match_engine.result.duplicate(true)
						rejected["recovery_reason"]="LIVE_SETTLEMENT_REJECTED"
						recovery.append(rejected)
						s["recovery_rooms"] = recovery
						active.erase(game)
						_forget_engine(str(game["id"]))
						continue
					_record_completion(s,floori(float(ended)/1440.0)+1,int(game["rounds"]))
					game["ended_at"] = ended
					game["finished"] = true
					active.erase(game)
					match_engine.pack_settled_rounds(_score_summary(match_engine.result,match_engine.starts_ct))
					recent.push_front(game)
					while recent.size() > RECENT_LIMIT:
						var old: Dictionary = recent.pop_back()
						_forget_engine(str(old["id"]))
		if trace:
			metrics["rounds_us"]=int(metrics.get("rounds_us",0))+Time.get_ticks_usec()-phase_us
			phase_us=Time.get_ticks_usec()
		already_played.clear()
		if tree!=null and dispatch!=null and dispatch.frame.needs_frame(): await tree.process_frame
		var now := start + elapsed
		if tree != null:
			await ensure(career, floori(float(now) / 1440.0) + 1, floori(float(now % 1440) / 60.0), excluded,now%1440,tree,dispatch)
		else:
			ensure(career, floori(float(now) / 1440.0) + 1, floori(float(now % 1440) / 60.0), excluded,now%1440,null,dispatch,metrics)
		if trace: metrics["ensure_us"]=int(metrics.get("ensure_us",0))+Time.get_ticks_usec()-phase_us
	if mark_frame.is_valid() and is_instance_valid(tree) and tree.process_frame.is_connected(mark_frame):
		tree.process_frame.disconnect(mark_frame)


# Count only actually completed maps, never queued or replayed matches.
func _record_completion(s: Dictionary, day: int, rounds: int) -> void:
	var days: Dictionary = s["daily_completed"]
	var key := str(day)
	var entry: Dictionary = days.get(key,{"maps":0,"rounds":0}) if days.get(key,{}) is Dictionary else {"maps":0,"rounds":0}
	entry["maps"] = int(entry.get("maps",0))+1
	entry["rounds"] = int(entry.get("rounds",0))+rounds
	days[key] = entry
	s["completed_maps"] = int(s["completed_maps"])+1
	s["completed_rounds"] = int(s["completed_rounds"])+rounds
	for old_day in days.keys():
		if str(old_day).is_valid_int() and int(old_day)<day-30:
			days.erase(old_day)

func daily_counts(career: Dictionary, day: int) -> Dictionary:
	var s := state(career)
	var entry = s["daily_completed"].get(str(day),{})
	return entry if entry is Dictionary else {}

func all_games(career: Dictionary) -> Array:
	var games: Array=state(career)["active"]
	if OS.get_thread_caller_id()!=OS.get_main_thread_id(): return FeedOrder.uncached(games)
	return _feed_order.sorted(games)

func top_games(career: Dictionary) -> Array:
	return all_games(career).slice(0,FEED_PAGE_SIZE)


# Frozen account UID, never the operator or current slot owner. Old
# rooms without an authenticated snapshot remain watchable but cannot
# manufacture a cross-account subscription.
static func match_follow_uid(lobby: Dictionary,id: String) -> String:
	if id=="you" or id.is_empty(): return ""
	var stamps: Variant=lobby.get("_identity_at_start")
	if not stamps is Dictionary: return ""
	var row: Variant=stamps.get(id)
	if not row is Dictionary or row.get("slot")!=id or not row.get("account_uid") is String: return ""
	var uid: String=row["account_uid"]
	if uid.is_empty() or uid!=uid.strip_edges(): return ""
	return uid

static func current_follow_uid(career: Dictionary,id: String) -> String:
	if id=="you" or id.is_empty(): return ""
	var profile := World.profile(career,id)
	if profile.is_empty() or profile.has("retired_day"): return ""
	var stamp := MatchIdentity.capture(career,profile)
	return str(stamp.get("account_uid",""))

func is_following(career: Dictionary,id: String,lobby: Dictionary={}) -> bool:
	var uid := current_follow_uid(career,id) if lobby.is_empty() else match_follow_uid(lobby,id)
	return not uid.is_empty() and uid in state(career)["following"]

func toggle_follow(career: Dictionary,id: String,lobby: Dictionary={}) -> void:
	var uid := current_follow_uid(career,id) if lobby.is_empty() else match_follow_uid(lobby,id)
	if uid.is_empty(): return
	var followed: Array=state(career)["following"]
	if uid in followed:
		followed.erase(uid)
	elif followed.size()<40:
		followed.append(uid)

func feed(career: Dictionary, filter: String) -> Array:
	if filter=="RECENT":
		return state(career)["recent"].duplicate()
	var games := all_games(career)
	if filter=="ALL":
		return games.slice(0,FEED_PAGE_SIZE)
	var rows: Array = []
	var followed: Array = state(career)["following"] if filter=="FOLLOWING" else []
	# Preserve the order produced by all_games(). For read-only filters,
	# nothing past the last visible match can affect the feed.
	for game in games:
		var lobby: Dictionary = game["lobby"]
		var include := false
		match filter:
			"TOP ELO":
				include = (float(lobby["our_avg"])+float(lobby["enemy_avg"]))/2.0>=2500.0
			"PROFESSIONALS","FOLLOWING":
				for side in ["ours","theirs"]:
					for p in lobby[side]:
						var id := str(p["id"])
						var uid := match_follow_uid(lobby,id)
						if uid.is_empty(): continue
						if filter=="FOLLOWING":
							include=uid in followed
						else:
							# Frozen public recognition, not the operator's private club.
							var chat: Variant=lobby.get("_faceit_chat_v1",{}).get(id,{})
							include=chat is Dictionary and bool(chat.get("pro",false)) and bool(chat.get("public_pro",false))
						if include: break
					if include: break
			"FRIENDS":
				# is_friend resolves due social requests as well as reading them.
				# Retain its complete original traversal and side effects.
				for p in lobby["ours"]+lobby["theirs"]:
					var id := str(p["id"])
					var friend := Rules.is_friend(career,id)
					var uid := match_follow_uid(lobby,id)
					if friend and not uid.is_empty() and current_follow_uid(career,id)==uid: include=true
		if include and rows.size()<FEED_PAGE_SIZE: rows.append(game)
		if filter!="FRIENDS" and rows.size()>=FEED_PAGE_SIZE: break
	return rows


func find_game(career: Dictionary, id: String) -> Dictionary:
	var s := state(career)
	for game in s["active"] + s["recent"]:
		if str(game["id"]) == id:
			return game
	return {}
