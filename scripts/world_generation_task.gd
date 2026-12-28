extends RefCounted

# The menu reads DAY_OPTIONS before a world is selected. Keep gameplay
# dependencies with the worker that needs them, outside that startup path.
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const Dates = preload("res://scripts/career_dates.gd")
const CreationBirth = preload("res://scripts/career_creation_birth.gd")
const MatchIdentities = preload("res://scripts/save_manager/match_identity_snapshot.gd")
const DAYS := Dates.DEFAULT_WORLD_HISTORY_DAYS
const DAY_OPTIONS := Dates.WORLD_HISTORY_DAYS
const TEST_DAYS := 1
var _mutex := Mutex.new()
var _progress: Dictionary = {"stage": "population", "done": 0, "total": 0, "rounds": 0}
var _thread := Thread.new()
var _cancel_requested := false

func request_cancel() -> void:
	_mutex.lock()
	_cancel_requested = true
	_mutex.unlock()

func cancelled() -> bool:
	_mutex.lock()
	var result := _cancel_requested
	_mutex.unlock()
	return result

func _report(stage: String, done: int = 0, total: int = 0, rounds: int = 0) -> void:
	_mutex.lock()
	_progress = {"stage": stage, "done": done, "total": total, "rounds": rounds}
	_mutex.unlock()

func progress() -> Dictionary:
	_mutex.lock()
	var copy := _progress.duplicate()
	_mutex.unlock()
	return copy

static func _valid_birth_request(fresh: Dictionary, days: int) -> bool:
	return not fresh.has(CreationBirth.PENDING_FIELD) or CreationBirth.valid_day(fresh[CreationBirth.PENDING_FIELD],Dates.career_start_day(days))

# The normal calendar drives both NPC-only modes and ranked rooms. Keep the
# clock moving forwards: absolute days are shared by contracts and seasons.
static func generate_new(world: Script, fresh: Dictionary, report: Callable=Callable(), days: int=DAYS, dedicated_coordinator: bool=false, stop_requested: Callable=Callable()) -> Dictionary:
	if stop_requested.is_valid() and bool(stop_requested.call()): return {}
	if not DAY_OPTIONS.has(days) or not _valid_birth_request(fresh,days): return {}
	if bool(fresh.get("_world_generation_active",false)) or int(fresh.get("day",1))!=1 or not fresh.get("faceit_players",[]).is_empty() or not fresh.get("world_prehistory",{}).is_empty(): return {}
	var clock: Script=load("res://scripts/career_calendar.gd")
	var live_script: Script=load("res://scripts/live_faceit.gd")
	# Check the DM dependency, but calendar owns its only advancement.
	var dm: Script=load("res://scripts/cybershoke.gd")
	var accounts: Script=load("res://scripts/faceit_accounts.gd")
	var staff: Script=load("res://scripts/faceit_world/staff.gd")
	if staff==null or not staff.can_instantiate(): return {}
	if clock==null or live_script==null or dm==null or accounts==null or not clock.can_instantiate() or not live_script.can_instantiate() or not dm.can_instantiate() or not accounts.can_instantiate(): return {}
	var started:=Time.get_ticks_msec()
	var rng:=RandomNumberGenerator.new()
	rng.randomize()
	fresh["world_seed"]=str(rng.seed)
	fresh["_world_generation_active"]=true
	world.ensure_world(fresh,report,false)
	staff.ensure(fresh)
	if stop_requested.is_valid() and bool(stop_requested.call()): return {}
	var people: Variant=fresh.get("faceit_players",[])
	if not people is Array or not world.roster_complete(people,fresh): return {}
	var seed_ratings: Dictionary={}
	for p in fresh["faceit_players"]+accounts.state(fresh)["npc"].values():
		if not bool(p.get("cs2_media_guest_v1",false)): seed_ratings[str(p["id"])]=int(p["elo"])
	var live=live_script.new()
	# Only our dedicated Thread (not a pool job) may coordinate pool work.
	live.dedicated_coordinator=dedicated_coordinator
	var dispatch = clock.DispatchIndex.new() if dedicated_coordinator else null
	if dispatch!=null: dispatch.generation=true
	var calendar: Dictionary=clock.state(fresh)
	var hero_calendar:=calendar.duplicate(true)
	var hero_condition: Dictionary=fresh.get("condition",{}).duplicate(true)
	var before_matches:=int(fresh.get("matches",0))
	var before_elo:=int(fresh.get("elo",650))
	var start_minute:=int(calendar["minute"])
	# The calendar owns DM and supplies its occupied NPCs to this callback.
	var profile: Dictionary={"dm_us":0,"live_us":0,"midnight_us":0}
	var segment:=func(start: int, minutes: int, excluded: Array):
		var live_started := Time.get_ticks_usec()
		live.advance(fresh,start,minutes,excluded,null,dispatch)
		profile["live_us"]=int(profile["live_us"])+Time.get_ticks_usec()-live_started
	# Report only settled calendar segments, including the midnight systems.
	# Observing the private worker state does not split a step, consume RNG,
	# or change the simulated timeline. Keep day-end reports for callers.
	var initial_stamp := (int(fresh["day"])-1)*1440+start_minute
	var total_minutes := days*1440
	var settled := Callable()
	if report.is_valid():
		report.call("live_minutes",0,total_minutes,0)
		settled = func(stamp: int):
			var elapsed := clampi(stamp-initial_stamp,0,total_minutes)
			var completed := int(fresh.get("live_faceit",{}).get("completed_rounds",0))
			report.call("live_minutes",elapsed,total_minutes,completed)
	for i in range(days):
		if stop_requested.is_valid() and bool(stop_requested.call()): return {}
		var day_started := Time.get_ticks_usec()
		profile["dm_us"]=0
		profile["live_us"]=0
		profile["midnight_us"]=0
		clock.advance(fresh,1440,true,["you"],null,segment,profile,settled,stop_requested,Callable(),{},false,dispatch)
		if stop_requested.is_valid() and bool(stop_requested.call()): return {}
		if int(fresh["day"])!=i+2 or int(calendar["minute"])!=start_minute: return {}
		var daily: Dictionary=live.state(fresh)
		print("WORLD HISTORY DAY ",i+1,"/",days," maps=",daily["completed_maps"]," rounds=",daily["completed_rounds"]," ms=",Time.get_ticks_msec()-started)
		var day_us := Time.get_ticks_usec()-day_started
		var other_us := maxi(0,day_us-int(profile["dm_us"])-int(profile["live_us"])-int(profile["midnight_us"]))
		print("WORLD PERF DAY ",i+1," total_ms=",roundi(day_us/1000.0)," dm_ms=",roundi(int(profile["dm_us"])/1000.0)," live_ms=",roundi(int(profile["live_us"])/1000.0)," midnight_ms=",roundi(int(profile["midnight_us"])/1000.0)," other_ms=",roundi(other_us/1000.0))
		if report.is_valid(): report.call("live_history",i+1,days,int(daily["completed_rounds"]))
	var state: Dictionary=live.state(fresh)
	var storage: Dictionary=fresh.get("profile_match_archive",{})
	var cards: Dictionary=storage.get("maps",{})
	var maps: Array=[]
	var rounds:=0
	var count:=int(state["completed_maps"])
	if count<=0 or cards.size()!=count or not state.get("recovery_rooms",[]).is_empty(): return {}
	if report.is_valid(): report.call("archive",0,count,0)
	for i in range(1,count+1):
		if i%64==0 and stop_requested.is_valid() and bool(stop_requested.call()): return {}
		var card: Dictionary=cards.get(str(i),{})
		if card.get("scoreboard",[]).size()!=10: return {}
		var owners: Dictionary={}
		for row in card["scoreboard"]:
			var owner: String=accounts.owner_id(str(row.get("id","")))
			if owner.is_empty() or owner=="you" or owners.has(owner): return {}
			owners[owner]=true
		rounds+=int(card["our_score"])+int(card["enemy_score"])
		maps.append(card)
		if report.is_valid() and (i%64==0 or i==count):
			report.call("archive",i,count,rounds)
	if rounds!=int(state["completed_rounds"]) or int(fresh["matches"])!=before_matches or int(fresh["elo"])!=before_elo or int(fresh.get("pro_career",{}).get("balance",0))!=0: return {}
	# History is immutable after generation, just like the legacy archive.
	# Keep numeric match IDs and the serial: live matches continue from there.
	var arrival_day := Dates.career_start_day(days)
	if not _apply_arrival_birth(fresh,arrival_day): return {}
	fresh["world_prehistory"]={"version":2,"days":days,"start_day":1,"end_day":arrival_day,"start_minute":start_minute,"generation_seed":fresh["world_seed"],"maps":maps,"match_count":count,"rounds":rounds,"seed_ratings":seed_ratings,"elapsed_ms":Time.get_ticks_msec()-started}
	storage["maps"]={}
	MatchIdentities.compact_owned(fresh)
	fresh["calendar"]=hero_calendar
	fresh["condition"]=hero_condition
	fresh.erase("_world_generation_active")
	if report.is_valid(): report.call("validate",days,days,rounds)
	return fresh

static func _apply_arrival_birth(fresh: Dictionary, arrival_day: int) -> bool:
	if int(fresh.get("day",0))!=arrival_day: return false
	if not fresh.has(CreationBirth.PENDING_FIELD): return true
	var birth: Variant = fresh[CreationBirth.PENDING_FIELD]
	if not CreationBirth.valid_day(birth,arrival_day): return false
	var attributes := load("res://scripts/player_attributes.gd") as Script
	if attributes==null or not attributes.can_instantiate() or not bool(attributes.call("apply_initial_player_birth",fresh,int(birth),arrival_day)):
		return false
	fresh.erase(CreationBirth.PENDING_FIELD)
	return true

func _generate(world: Script, fresh: Dictionary, days: int) -> Dictionary:
	var activity: Script=load("res://scripts/npc_activity.gd")
	if activity==null or not activity.can_instantiate():
		_report("failed")
		return {}
	Scheduler.register_coordinator(true)
	activity.begin_generation_memo()
	var generated:=generate_new(world,fresh,Callable(self,"_report"),days,true,Callable(self,"cancelled"))
	activity.end_generation_memo()
	Scheduler.unregister_coordinator()
	if generated.is_empty(): _report("cancelled" if cancelled() else "failed")
	return generated

func start(world: Script, fresh: Dictionary, days: int=DAYS) -> Error:
	if not DAY_OPTIONS.has(days) or not _valid_birth_request(fresh,days): return ERR_INVALID_PARAMETER
	if _thread.is_started(): return ERR_BUSY
	_mutex.lock()
	_cancel_requested = false
	_mutex.unlock()
	return _thread.start(Callable(self, "_generate").bind(world, fresh, days))

# Read-only diagnostics; never read mutable career from the UI.
static func compute_metrics() -> Dictionary:
	return Scheduler.generation_metrics()

func running() -> bool:
	return _thread.is_alive()

func join() -> Dictionary:
	if not _thread.is_started(): return {}
	var result = _thread.wait_to_finish()
	_thread=Thread.new()
	return result if result is Dictionary else {}
