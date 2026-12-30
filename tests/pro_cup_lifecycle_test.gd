extends SceneTree
# Isolated synthetic new career. This uses the production world, official
# lineups, match engine, timed settlement, receipt index and archived payouts.
# It never loads an installed profile or writes a save.
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Cups = preload("res://scripts/tournaments.gd")
const S = preload("res://scripts/pro_cup_schedule.gd")
const T = preload("res://scripts/life_activity_time.gd")
const Report=preload("res://tests/daily_test_report.gd")
const FIRST := 45

func _initialize() -> void:
	call_deferred("_exercise")

func _exercise() -> void:
	var started := Time.get_ticks_msec()
	var c := Data.fresh_career()
	c["player_name"] = "Synthetic QA"
	c["world_seed"] = 11072
	c["day"] = FIRST-2
	World.ensure_world(c,Callable(),false)
	var state := Cups.state(c)
	state.next_start = FIRST
	S.activate(state,int(c["day"]))
	# Exercise an already issued PLAYOFF_8 draw through the migration.
	S.create(state,FIRST,Cups.Activity.regular_fixtures(c,FIRST-1))
	var serials := {}
	for day in range(FIRST-1,FIRST+S.LAST_DAY+1):
		c["day"] = day
		var before := int(c.get("pro_stats",{}).get("serial",0))
		await Cups.advance(c,false,self,true)
		var cursor := T.stamp(day,T.FIXTURE_TIME)
		var iterations := 0
		while not state.pending_series.is_empty():
			var boundary := Cups.next_finish(c,cursor)
			if boundary==T.NONE or iterations>=30:
				printerr("OFFICIAL_TEST stuck official queue day=",day," jobs=",state.pending_series.size())
				quit(1)
				return
			await Cups.finish_due(c,boundary,self)
			cursor = boundary
			iterations += 1
		var after := int(c.get("pro_stats",{}).get("serial",0))
		serials[day] = after-before
		await Cups.advance(c,false,self,true)
		if int(c.get("pro_stats",{}).get("serial",0))!=after:
			printerr("OFFICIAL_TEST replay on same day ",day)
			quit(1)
			return
		Report.day(day-FIRST+2,S.LAST_DAY+2,{"phase":"legacy","day_finished":day,"maps_daily":after-before,"maps_total":after,"elapsed_ms":Time.get_ticks_msec()-started})
		if day==FIRST+1:
			var model := str(JSON.stringify(c.get("tournaments",{})))
			c["tournaments"] = JSON.parse_string(model)
			state = Cups.state(c)
	var complete := 0
	var qualified := 0
	var receipts := {}
	for e in state.events:
		print("OFFICIAL_EVENT ",e.tier," ",e.status," receipts=",e.qualifiers.size()," seeds=",e.teams.size()," series=",e.matches.size(),
			" champion=",e.champion," reason=",e.get("reason",""))
		if e.status=="COMPLETE" and e.teams.size()==8 and e.matches.size()==7 and not str(e.champion).is_empty():
			complete += 1
		for q in e.qualifiers:
			if q.status=="PLAYED" and int(q.map_id)>0 and not receipts.has(int(q.map_id)):
				receipts[int(q.map_id)] = true
				qualified += 1
	if complete!=3 or qualified!=24 or int(serials[FIRST-1])!=24 or state.archive.size()!=3 or not state.get("recovery_series",[]).is_empty():
		printerr("PRO_CUP_LIFECYCLE FAIL complete=",complete," played_qualifiers=",qualified," archive=",state.archive.size(),
			" recovery=",state.get("recovery_series",[]).size())
		quit(1)
		return
	print("PRO_CUP_LIFECYCLE PASS complete=",complete," played_qualifiers=",qualified," official_maps=",c.pro_stats.serial,
		" elapsed_ms=",Time.get_ticks_msec()-started)
	quit(0)
