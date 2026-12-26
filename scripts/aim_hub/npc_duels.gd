extends "res://scripts/aim_hub/common.gd"

const Duel = preload("res://scripts/aim_hub/duel.gd")
const Money = preload("res://scripts/aim_hub/money.gd")
const Motivation = preload("res://scripts/aim_hub/motivation.gd")
const Ranked = preload("res://scripts/aim_hub/ranked.gd")

static func advance_npc_duels(c: Dictionary, day: int, excluded: Array = [], at_minute: int = -1, archive: Dictionary = {}, search: Dictionary = {}, dispatch: Variant = null) -> int:
	var result: Dictionary={}
	# With no tree there is no suspension point (including prehistory).
	_begin_npc_duels(c,day,excluded,at_minute,archive,null,search,result,dispatch)
	return int(result.get("completed",0))

static func _ordinary_pool(c: Dictionary,s: Dictionary,day: int,minute: int,excluded: Array) -> Array:
	var pool: Array=[]
	Ranked._scan_arrivals(c,s,day,minute,Ranked._last_dispatch(s),excluded,pool,{},true)
	return pool

static func _archive_pool(c: Dictionary,s: Dictionary,day: int,minute: int,excluded: Array,rng: RandomNumberGenerator) -> Array:
	var players: Array=c.get("faceit_players",[])
	# Filter before random picks, not after: the old ordered pool, draw
	# range and RNG consumption must not change when tagged guests append.
	players=players.filter(Ranked._present_in_prehistory)
	if players.is_empty(): return []
	var unavailable: Dictionary={}
	for id in World.live_ids(c)+excluded: unavailable[str(id)]=true
	var pool: Array=[]
	var busy:=Activity.faceit_busy_index(c)
	var target:=mini(archive_duel_limit(day)-int(s.get("npc_duel_day_count",0)),rng.randi_range(4,8))
	for attempt in range(mini(players.size()*2,240)):
		var p: Dictionary=players[rng.randi_range(0,players.size()-1)]
		var id:=str(p["id"])
		if Special.is_identity(id) or (p.has("debut_day") and int(p["debut_day"])>day): continue
		if unavailable.has(id) or p.has("retired_day") or Moderation.banned(c,id,day) or not Activity.can_train_aim(c,p,day,minute,busy): continue
		unavailable[id]=true
		if rng.randf()>=Motivation.activity_weight(c,p,false,day): continue
		pool.append(p)
		if pool.size()>=target*2: break
	return pool

static func _claim_dispatch(s: Dictionary,day: int,minute: int,historical: bool) -> bool:
	var previous:=int(s["npc_last_day"])
	if day<previous or minute<0 or minute>=1440: return false
	if day>previous:
		s["npc_duel_day_count"]=0
		s["npc_last_day"]=day
	if historical:
		if day>previous or not s.get("npc_duel_windows") is Array: s["npc_duel_windows"]=[]
		if minute in s["npc_duel_windows"] or int(s.get("npc_duel_day_count",0))>=archive_duel_limit(day): return false
		s["npc_duel_windows"].append(minute)
		return true
	# Persist a single absolute cursor rather than accumulating poll records.
	# Do not replay old batches on migration, or catch up on elapsed hours.
	var at := (day-1)*1440+minute
	if Schema.compatible(s.get("npc_duel_stamp"),0):
		if at<=int(s["npc_duel_stamp"]): return false
	elif day==previous:
		var old: Variant=s.get("npc_duel_windows")
		if not old is Array or minute in old:
			s["npc_duel_stamp"]=at
			s["npc_waiting"]={}
			s.erase("npc_duel_windows")
			return false
	s["npc_duel_stamp"]=at
	s.erase("npc_duel_windows")
	return true

static func _begin_npc_duels(c: Dictionary,day: int,excluded: Array,at_minute: int,archive: Dictionary,tree: SceneTree,search: Dictionary,out: Dictionary, dispatch: Variant = null) -> void:
	var historical := not archive.is_empty()
	var s := state(c)
	var duel_minute := int(c.get("calendar",{}).get("minute",480)) if at_minute<0 else at_minute
	var previous:=Ranked._last_dispatch(s)
	if (day<1)!=historical or not _claim_dispatch(s,day,duel_minute,historical):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day*9137+127+duel_minute*193+int(str(archive.get("seed","0")))
	var pool: Array=[]
	var denied: Dictionary={}
	var waiting: Dictionary={}
	var seeking:=false
	if historical:
		pool=_archive_pool(c,s,day,duel_minute,excluded,rng)
	else:
		var entered: Dictionary={}
		var ticket:=Ranked.ranked_offer(c) if s.has("ranked_offer") else {}
		if not ticket.is_empty():
			excluded=excluded+[ticket.id]
			waiting[ticket.id]=true
		if tree!=null: await Ranked._scan_arrivals(c,s,day,duel_minute,previous,excluded,pool,entered,true,tree,null,dispatch)
		else: Ranked._scan_arrivals(c,s,day,duel_minute,previous,excluded,pool,entered,true,null,null,dispatch)
		var now:=(day-1)*1440+duel_minute
		# A live search is ephemeral. Only the resulting offer is persistent.
		# A personal block affects the human pair, never two other people's game.
		if not search.is_empty() and ticket.is_empty():
			var age:=now-int(search.since)
			seeking=age>=0 and age<=30 and Ranked._restricted_until(s,"you")<=now and not Injuries.blocked(c,day) and bool(search.active.call())
		if seeking:
			entered["you"]=int(search.since)
			pool.append({"id":"you"})
			for id in Rules.social(c)["blocked"]: denied[Accounts.owner_id(str(id))]=true
			# A live player session can take longer. If only a short gap is
			# free, keep the NPC in the pool for a compatible NPC peer.
			for p in pool:
				if p.id!="you" and Activity.cup_overlaps(p,day,duel_minute,Activity.AIM_RESERVE): denied[p.id]=true
		for p in pool:
			if p.id!="you": waiting[p.id]=true
		s["npc_waiting"]=waiting
		# Oldest initiates. Ties rotate deterministically; nearest Elo wins.
		if pool.size()>=2:
			var priority: Dictionary={}
			var order_salt:="ranked-order/%d"%duel_minute
			for p in pool: priority[p.id]=Activity.life_roll(p,day,order_salt,2147483647)
			pool.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
				if entered[a.id]!=entered[b.id]: return entered[a.id]>entered[b.id]
				return priority[a.id]>priority[b.id])
	var completed := 0
	# Only the calendar owner can suspend settlement. Historical generation
	# and callers without that checkpoint keep the original synchronous route.
	var cooperative:=tree!=null and pool.size()>=4 and Scheduler.capacity()>=2
	# A regular NPC poll admits each physical ID once. Until publication
	# v2 ratings are read-only. Keep them aligned with the sorted pool.
	var ratings: Array[int]=[]
	if cooperative and not historical and not seeking and pool.size()>=8 and int(s["rating_version"])>=RATING_VERSION:
		for peer in pool: ratings.append(_rating_from_state(s,peer))
	var jobs: Array[Dictionary]=[]
	var frame:=Time.get_ticks_usec()
	while pool.size()>=2:
		if tree!=null and Time.get_ticks_usec()-frame>=4000:
			await tree.process_frame
			frame=Time.get_ticks_usec()
			ratings.clear()
		var a: Dictionary = pool.pop_back()
		if seeking and not bool(search.active.call()):
			seeking=false
			if a.id=="you": continue
			for i in range(pool.size()):
				if pool[i].id=="you":
					pool.remove_at(i)
					break
		var best:=-1
		var cached_rating:=-1
		if ratings.is_empty():
			best=Ranked._ranked_partner(s,a,pool,0,denied)
		else:
			cached_rating=ratings.pop_back()
			var distance:=4001
			for i in range(ratings.size()):
				var gap:=absi(ratings[i]-cached_rating)
				if gap<distance:
					best=i
					distance=gap
					if gap==0: break
			ratings.remove_at(best)
		if best<0: continue
		var b: Dictionary = pool.pop_at(best)
		if a.id=="you" or b.id=="you":
			seeking=false
			Ranked._issue_ranked(c,s,b if a.id=="you" else a,int(search.seed))
			continue
		var a_rating:=cached_rating if cached_rating>=0 else _rating_from_state(s,a)
		waiting.erase(a.id)
		waiting.erase(b.id)
		var mode := Ranked.draw_ranked_mode(rng)
		Activity.reserve_aim(a,day,duel_minute,NPC_DUEL_MINUTES)
		Activity.reserve_aim(b,day,duel_minute,NPC_DUEL_MINUTES)
		var duel_seed := rng.randi()
		if cooperative:
			# The pairing pool contains distinct physical NPCs. Session creation
			# normalizes their attributes on the coordinator before workers run.
			# The private RNG, rounds and scores are the only worker-owned data.
			jobs.append({"a":a,"b":b,"a_rating":a_rating,"mode":mode,"seed":duel_seed,"task":Duel._prepare_duel(a,b,mode,duel_seed)})
			continue
		var result := Duel.simulate(a,b,mode,duel_seed)
		_settle_npc_duel(c,s,a,b,a_rating,mode,duel_seed,result,day,duel_minute,historical,archive)
		completed += 1
	s["npc_duel_day_count"] = int(s.get("npc_duel_day_count",0))+completed
	out["completed"]=completed
	out["jobs"]=jobs

static func advance_npc_duels_cooperative(c: Dictionary,day: int,excluded: Array,duel_minute: int,tree: SceneTree,search: Dictionary={}, dispatch: Variant = null) -> int:
	if tree==null or not c.has("_calendar_checkpoint_inflight") or OS.get_thread_caller_id()!=OS.get_main_thread_id():
		return advance_npc_duels(c,day,excluded,duel_minute,{},search)
	var prepared: Dictionary={}
	await _begin_npc_duels(c,day,excluded,duel_minute,{},tree,search,prepared,dispatch)
	var completed:=int(prepared.get("completed",0))
	var jobs: Array=prepared.get("jobs",[])
	if jobs.is_empty(): return completed
	var s:=state(c)
	var parallel_completed:=0
	if jobs.size()==1 and dispatch!=null and Time.get_ticks_usec()+1000<dispatch.frame.scan_deadline():
		var only: Dictionary=jobs[0]
		var task: Duel.DuelTask=only["task"]
		Duel._run_duel_task(task)
		var single:=task.result if task!=null else {}
		if single.is_empty(): single=Duel.simulate(only["a"],only["b"],only["mode"],only["seed"])
		_settle_npc_duel(c,s,only["a"],only["b"],only["a_rating"],only["mode"],only["seed"],single,day,duel_minute,false,{})
		parallel_completed=1
	else:
		var tasks: Array[Duel.DuelTask]=[]
		for job in jobs: tasks.append(job["task"])
		var execute:=func(index: int):
			Duel._run_duel_task(tasks[index])
		# A small MAX poll often completes within the current frame. Run its
		# tail in spare time, checking the same deadline before each duel
		# (at most 25 rounds). Submit only the untouched prefix to the pool.
		var capacity:=Scheduler.capacity()
		var pending:=tasks.size()
		if dispatch!=null and dispatch.idle_dm and pending<=8:
			while pending>0 and Time.get_ticks_usec()+1000<dispatch.frame.scan_deadline():
				pending-=1
				execute.call(pending)
		if pending>1 and dispatch!=null and capacity>=2 and Time.get_ticks_usec()+1000<dispatch.frame.scan_deadline():
			var last:=pending-1
			var handle:=Scheduler.begin_cooperative(execute,last,capacity-1,Scheduler.WORLD,"Independent NPC AIM duels")
			execute.call(last)
			await Scheduler.finish_cooperative(handle,tree)
		elif pending>0:
			await Scheduler.run_cooperative(execute,pending,capacity,tree,Scheduler.WORLD,"Independent NPC AIM duels")
		# Publish each duel exactly once, in the original pairing order.
		var frame:=Time.get_ticks_usec()
		for index in range(jobs.size()):
			if Time.get_ticks_usec()-frame>=4000:
				await tree.process_frame
				frame=Time.get_ticks_usec()
			var job: Dictionary=jobs[index]
			var result: Dictionary=tasks[index].result if tasks[index]!=null else {}
			if result.is_empty(): result=Duel.simulate(job["a"],job["b"],job["mode"],job["seed"])
			_settle_npc_duel(c,s,job["a"],job["b"],job["a_rating"],job["mode"],job["seed"],result,day,duel_minute,false,{})
			parallel_completed+=1
	s["npc_duel_day_count"] = int(s.get("npc_duel_day_count",0))+parallel_completed
	return completed+parallel_completed

static func _settle_npc_duel(c: Dictionary,s: Dictionary,a: Dictionary,b: Dictionary,a_rating: int,mode: String,duel_seed: int,result: Dictionary,day: int,duel_minute: int,historical: bool,archive: Dictionary) -> void:
	var won := bool(result["won"])
	result["ranked"] = true
	# The initial archive is ranked only; it must not create cash transactions.
	if not historical and Money.money_wants(a,day,floori(float(duel_minute)/60.0)) and Money.money_wants(b,day,floori(float(duel_minute)/60.0)) and Money._money_settle(c,str(a["id"]),str(b["id"]),5,won):
		result["money_stake"] = 5
		result["ranked"] = false
	# One normalized ledger per uninterrupted settlement, including after
	# a cooperative yield. Keep the legacy rating reads in their old order.
	var ledger:=state(c)
	var b_rating := _rating_from_state(ledger,b)
	var expected := 1.0/(1.0+pow(10.0,float(b_rating-a_rating)/400.0))
	var delta := roundi(32.0*(float(int(won))-expected)) if bool(result["ranked"]) else 0
	# The current rating lookup is read-only after normalizing the ledger.
	# No receipt or Elo depends on a second normalization before either
	# profile is settled. Preserve the legacy Attributes.ensure path.
	if int(s.get("rating_version",0))<RATING_VERSION: b_rating=_rating_from_state(ledger,b)
	result["day"] = day
	result["a_name"] = str(a["name"])
	_record_npc_in_state(c,ledger,a,won,delta,result,true)
	_record_npc_in_state(c,ledger,b,not won,-delta,result,false)
	Monthly.record(c,result,str(a["id"]),str(a["name"]),str(b["id"]),str(b["name"]))
	Attributes.practice_aim(a,mode,day)
	Form.update(a,"AIM_DUEL",day,1.0+float(int(result["our_score"])-int(result["enemy_score"]))/26.0,won,result["rounds"].size(),true)
	Attributes.practice_aim(b,mode,day)
	Form.update(b,"AIM_DUEL",day,1.0+float(int(result["enemy_score"])-int(result["our_score"]))/26.0,not won,result["rounds"].size(),true)
	result["day"] = day
	result["minute"] = duel_minute
	result["a_group"] = Motivation.activity_group(c,a)
	result["b_group"] = Motivation.activity_group(c,b)
	result["a_name"] = str(a["name"])
	result["a_delta"] = _rating_from_state(ledger,a)-a_rating
	result["b_delta"] = _rating_from_state(ledger,b)-b_rating
	if historical:
		result["seed"] = duel_seed
		result["a_before"] = a_rating
		result["b_before"] = b_rating
		result["a_after"] = _rating_from_state(ledger,a)
		result["b_after"] = _rating_from_state(ledger,b)
		archive["maps"].append(result.duplicate(true))
		archive["rounds"] = int(archive["rounds"])+result["rounds"].size()
	s["npc_history"].push_front(result)
	while s["npc_history"].size()>NPC_HISTORY_LIMIT:
		s["npc_history"].pop_back()

static func begin_prehistory(c: Dictionary, seed_value: int) -> Dictionary:
	var s := state(c)
	if int(s["rating_version"])<RATING_VERSION or s.has("prehistory") or int(s["played"])!=0 or not s["npc_stats"].is_empty(): return {}
	s["npc_last_day"] = -PREHISTORY_DAYS
	return {"version":RATING_VERSION,"seed":str(seed_value),"first_day":1-PREHISTORY_DAYS,"last_day":0,"maps":[],"rounds":0}

static func prehistory_day(c: Dictionary, day: int, archive: Dictionary) -> void:
	if archive.is_empty(): return
	for minute in _archive_duel_windows(day):
		advance_npc_duels(c,day,[],int(minute),archive)

static func finish_prehistory(c: Dictionary, archive: Dictionary) -> void:
	if archive.is_empty(): return
	var s := state(c)
	archive["match_count"] = archive["maps"].size()
	# The full map archive belongs to the immutable world history, not every autosave snapshot.
	var summary := archive.duplicate()
	summary.erase("maps")
	s["prehistory"] = summary
	s["npc_last_day"] = 0
	s["npc_duel_windows"] = []
	s["npc_duel_day_count"] = 0
	print("AIM PREHISTORY: ",archive["match_count"]," real maps / ",archive["rounds"]," rounds; ",s["npc_stats"].size()," participating NPCs")
