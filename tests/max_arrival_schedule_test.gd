extends SceneTree

const Clock = preload("res://scripts/career_calendar.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Rolls = preload("res://scripts/calendar/arrival_rolls.gd")

func _initialize() -> void:
	call_deferred("_run")

func _same_poll(career: Dictionary,day: int,minute: int,previous: int,schedule: Clock.AimSchedule,waiting: Dictionary) -> bool:
	var baseline:=career.duplicate(true)
	var pending: Dictionary={"npc_waiting":waiting}
	var serial: Array=[]
	var expected: Dictionary={}
	Aim._scan_arrivals(baseline,pending,day,minute,previous,[],serial,expected,true)
	var parallel: Array=[]
	var actual: Dictionary={}
	var dispatch:=Clock.DispatchIndex.new()
	dispatch.aim=schedule
	await Aim._scan_arrivals(career,pending,day,minute,previous,[],parallel,actual,true,self,null,dispatch)
	return serial==parallel and expected==actual and baseline==career

func _roll_keys(schedule: Clock.AimSchedule,career: Dictionary,day: int,minute: int) -> bool:
	var salt:="aim-minute/%d"%floori(float(minute)/60.0)
	if schedule.roll_day!=day or schedule.roll_salt!=salt or schedule.roll_seed!=str(career.get("world_seed","")): return false
	if schedule.minute_rolls.size()!=career["faceit_players"].size(): return false
	for p in career["faceit_players"]:
		if int(schedule.minute_rolls.get(p["id"],-1))!=Aim.Activity.life_roll(p,day,salt,60): return false
	return true

func _clock_edges(career: Dictionary,schedule: Clock.AimSchedule,waiting: Dictionary) -> bool:
	var day:=int(career["day"])
	var stamp:=(day-1)*1440
	var correct:=schedule.minute_rolls
	var poisoned: Dictionary={}
	for key in correct: poisoned[key]=(int(correct[key])+19)%60
	schedule.minute_rolls=poisoned
	# Detect accidental reuse with an intentionally impossible cached minute.
	# The real source only writes the immutable formula result above.
	var separate:=career.duplicate(true)
	separate["world_seed"]="other-seed"
	separate["faceit_players"][1]["npc_activity"]={"until":stamp+1200}
	if not await _same_poll(separate,day,1155,stamp+1152,schedule,waiting): return false
	if not await _same_poll(career,day,1146,stamp+1143,schedule,waiting): return false
	if not await _same_poll(career,day,1149,stamp+1122,schedule,waiting): return false
	schedule.minute_rolls=correct
	# Rejoin an adjacent sequence, then cross the absolute date boundary.
	if not await _same_poll(career,day,1149,stamp+1146,schedule,waiting): return false
	schedule.rolls._ready=Rolls._build(day*24-1,day*24+1,schedule.ids.duplicate())
	if not await _same_poll(career,day,1437,stamp+1434,schedule,waiting): return false
	if not _roll_keys(schedule,career,day,1437): return false
	career["day"]=day+1
	career["living_world"]["personal_clock_day"]=day+1
	if not await _same_poll(career,day+1,0,stamp+1437,schedule,waiting): return false
	if not _roll_keys(schedule,career,day+1,0): return false
	if not await _same_poll(career,day+1,3,stamp+1440,schedule,waiting): return false
	return _roll_keys(schedule,career,day+1,3)

func _run() -> void:
	var people: Array = []
	for i in range(160):
		people.append({"id":"npc_%04d"%i,"skill":55.0,"elo":1300,"npc_category":"GRINDER"})
	var career := {"faceit_players":people,"day":12,"world_seed":"seed-A","population_schema_v4":true,
		"catalog_media_removed_v1":true,"npc_generations":{"newcomers":0},
		"_calendar_checkpoint_inflight":true,"living_world":{"personal_clock_day":12}}
	var schedule := Clock.AimSchedule.new()
	schedule.rolls=Rolls.new()
	var waiting := {}
	var arrivals := 0
	for minute in range(1044,1153,Aim.RANKED_POLL_MINUTES):
		# A fresh transaction for each manual MAX step. A load may reorder
		# all slots, replace one identity, or replace a row under the same ID.
		match minute:
			1050: people.reverse()
			1056: people[4]={"id":"npc_7000","skill":41.0,"elo":1200}
			1065: people[5]=people[5].duplicate(true)
			1071: people.append({"id":"npc_7100","skill":62.0,"elo":1800})
			1092: people.pop_back()
		# Supply a fresh hourly index, then intentionally leave it stale
		# over in-place identity changes to exercise the broad fallback.
		if minute in [1044,1080,1140]:
			var hour: int=11*24+minute/60
			schedule.rolls._ready=Rolls._build(hour,hour+1,people.map(func(p):return p.id))
		var reference := career.duplicate(true)
		var pending := {"npc_waiting":waiting}
		var now := (int(career.day)-1)*1440+minute
		var excluded := [people[minute%people.size()].id]
		var expected: Array = []
		var entered := {}
		Aim._scan_arrivals(reference,pending,12,minute,now-3,excluded,expected,entered,true)
		var actual: Array = []
		var indexed := {}
		var dispatch := Clock.DispatchIndex.new()
		dispatch.aim=schedule
		await Aim._scan_arrivals(career,pending,12,minute,now-3,excluded,actual,indexed,true,self,null,dispatch)
		if minute in [1044,1080,1140] and not is_same(schedule.due,schedule.rolls.at(12,minute).due):
			printerr("Prepared event index was not consumed at ",minute)
			quit(1)
			return
		if expected!=actual or entered!=indexed or reference!=career or schedule.hour!=now-posmod(now,60):
			printerr("AIM arrival mismatch at ",minute)
			quit(1)
			return
		arrivals+=actual.size()
		# Carry over real applicants, including slots due in the next poll.
		waiting={}
		for person in actual: waiting[person.id]=true
		if minute%30==0: print("MAX poll ",minute," arrivals=",arrivals)
	if not _roll_keys(schedule,career,12,1152) or not await _clock_edges(career,schedule,waiting):
		printerr("AIM arrival roll cache did not match a clock/reset control")
		quit(1)
		return
	var invalid := Clock.DispatchIndex.new()
	people.append(people[0].duplicate(true))
	if arrivals==0 or invalid.prepare(career):
		printerr("Missing arrival coverage or duplicate roster admitted")
		quit(1)
		return
	print("PASS MAX AIM arrival order, carry-over, midnight, resets and independent career seed")
	quit()
