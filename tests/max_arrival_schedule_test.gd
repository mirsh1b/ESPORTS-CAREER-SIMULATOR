extends SceneTree

const Clock = preload("res://scripts/career_calendar.gd")
const Aim = preload("res://scripts/aim_hub.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var people: Array = []
	for i in range(160):
		people.append({"id":"npc_%04d"%i,"skill":55.0,"elo":1300,"npc_category":"GRINDER"})
	var career := {"faceit_players":people,"day":12,"population_schema_v4":true,
		"catalog_media_removed_v1":true,"npc_generations":{"newcomers":0},
		"_calendar_checkpoint_inflight":true,"living_world":{"personal_clock_day":12}}
	var schedule := Clock.AimSchedule.new()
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
		if expected!=actual or entered!=indexed or reference!=career or schedule.hour!=now-posmod(now,60):
			printerr("AIM arrival mismatch at ",minute)
			quit(1)
			return
		arrivals+=actual.size()
		# Carry over real applicants, including slots due in the next poll.
		waiting={}
		for person in actual: waiting[person.id]=true
		if minute%30==0: print("MAX poll ",minute," arrivals=",arrivals)
	var invalid := Clock.DispatchIndex.new()
	people.append(people[0].duplicate(true))
	if arrivals==0 or invalid.prepare(career):
		printerr("Missing arrival coverage or duplicate roster admitted")
		quit(1)
		return
	print("PASS MAX AIM arrival order, carry-over, hour transitions and roster changes")
	quit()
