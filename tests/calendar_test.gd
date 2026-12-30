extends SceneTree

const Report = preload("res://tests/daily_test_report.gd")
const Data = preload("res://scripts/game_data.gd")
const Clock = preload("res://scripts/career_calendar.gd")
const World = preload("res://scripts/faceit_world.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Save = preload("res://scripts/save_manager.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Rules = preload("res://scripts/faceit_rules.gd")

func _initialize() -> void:
	var c := Data.fresh_career()
	World.ensure_world(c)
	Cups.state(c)
	var s := Clock.state(c)
	assert(Clock.stamp(c) == "01.12.2026  08:00")
	assert(Clock.begin(c, "TRAINING"))
	Clock.advance(c, 90, true)
	assert(c["day"] == 1 and s["minute"] == 570 and s["energy"] == 72)
	assert(Clock.begin(c, "FACEIT"))
	Clock.advance(c, 60, true)
	assert(c["day"] == 1 and s["minute"] == 630 and s["energy"] == 52)
	var npc: Dictionary = c["faceit_players"][0]
	var before := int(npc["matches"])
	var prior_steps:=int(npc.condition.steps)
	var prior_history: int=npc.condition.history.size()
	Clock.advance(c, 60)
	assert(int(npc["matches"]) == before)
	s["energy"] = 0
	assert(not Clock.begin(c, "FACEIT"))
	assert(not Clock.begin(c, "TRAINING"))
	assert(Clock.begin(c, "REST"))
	Clock.add_energy(c, 18)
	assert(s["energy"] == 18)
	Clock.advance(c, 680)
	assert(not Clock.begin(c, "FACEIT"))
	Clock.advance(c, 1440-int(s.minute))
	assert(c.day==2 and s.minute==0)
	Report.day(1,2,{"phase":"calendar","npc_matches":int(npc.matches)-before,"npc_condition_steps":int(npc.condition.steps)-prior_steps})
	Clock.advance(c, Clock.minutes_to_morning(c))
	assert(c["day"] == 2 and s["minute"] == 480)
	assert(s["training"] == 0 and s["matches"] == 0)
	assert(int(npc["matches"]) in [before,before+1], "NPC may play or recover on a new day.")
	# AIM, practice and recovery also update condition before the next morning.
	# Require one real overnight sleep and an exact step per recorded action.
	var transitions: Array=npc.condition.history.slice(prior_history)
	assert(transitions.filter(func(e):return e.action=="SLEEP" and e.day==2).size()==1)
	assert(int(npc.condition.last_npc_sleep_day)==2)
	assert(int(npc.condition.steps)-prior_steps==transitions.size())
	var after_sleep:=int(npc.condition.steps)
	Clock.Form.npc_sleep(npc,2)
	assert(int(npc.condition.steps)==after_sleep,"A second wake-up must not grant recovery")
	Clock.add_energy(c, 100)
	assert(s["energy"] == 100)
	s["training"] = Clock.MAX_TRAINING
	assert(not Clock.begin(c, "TRAINING"))
	Clock.advance(c,1440-int(s.minute))
	assert(c.day==3 and s.minute==0)
	Report.day(2,2,{"phase":"calendar","npc_matches_total":int(npc.matches)-before,"npc_condition_steps_total":int(npc.condition.steps)-prior_steps})
	Clock.advance(c,Clock.MORNING)
	# The Wednesday qualifier issues the draw one day before the first
	# group stage. Verify all eight opening matches in T1.
	var events: Array=Cups.state(c).events
	assert(c.day==3 and events.size()==3)
	var event: Dictionary=events.filter(func(e):return e.tier=="T1")[0]
	assert(event.start==c.day and event.matches.is_empty() and event.teams.size()==16)
	var kickoff:=Cups.Schedule.club_time(c,c.day)
	Clock.advance(c,kickoff-Clock.TRAIN_MINUTES-int(s.minute))
	assert(event.matches.is_empty())
	var club_player:=c.duplicate(true)
	var tag:=str(event.teams[0])
	var ps := Pro.state(club_player)
	ps["contract"] = {"tag":tag,"tier":event.tier,"start":1,"end":100,"daily":20}
	ps["confidence"] = 100
	var club_clock := Clock.state(club_player)
	assert(Cups.player_reserve(club_player,3)==1)
	assert(Clock.TeamLife.pro_schedule(club_player,tag,3).target==0)
	assert(Clock.reason(club_player,"TRAINING").contains("матч клуба"))
	assert(not Clock.begin(club_player,"TRAINING"))
	var occupied_player: Dictionary = club_player.duplicate(true)
	Clock.advance(occupied_player,Clock.TRAIN_MINUTES,true)
	assert(int(Pro.state(occupied_player)["matches"]) == 0)
	assert(Clock.state(occupied_player)["history"][0]["activity"] == "MISSED CLUB MATCH")
	occupied_player.clear()
	Clock.advance(club_player,Clock.TRAIN_MINUTES,false)
	var played: Array=club_player.tournaments.events.filter(func(e):return e.tier=="T1")[0].matches.filter(func(m):return m.player_tag==tag)
	assert(played.size()==1 and int(ps.matches)==1 and club_clock.energy==80)
	assert(club_clock.minute==kickoff+Clock.LifeTime.map_minutes(played[0].maps[0].round_count))
	club_player.clear()
	Clock.advance(c,Clock.TRAIN_MINUTES)
	assert(c.tournaments.last_day==3 and event.matches.size()==8)
	Clock.advance(c,60)
	assert(event.matches.size()==8 and c.tournaments.events.size()==3)
	print("PASS group stage reservations, actual duration and no duplicate maps")
	var seasonal := Data.fresh_career()
	seasonal["day"] = Rules.SEASON_DAYS
	World.ensure_world(seasonal)
	seasonal["elo"] = 3150
	seasonal["peak_elo"] = 3200
	Rules.sync_season(seasonal)
	Clock.state(seasonal)["minute"] = 1439
	Clock.advance(seasonal, 1)
	Report.day(1,1,{"phase":"season","day":seasonal.day,"elo":seasonal.elo})
	assert(int(seasonal["day"]) == Rules.SEASON_DAYS + 1)
	assert(int(seasonal["elo"]) == 3000 and int(seasonal["peak_elo"]) == 3200)
	assert(int(seasonal["faceit_season_clock"]["resets"]) == 1)
	assert(int(seasonal["faceit_season"]["own_start"]) == 3000)
	var legacy := {"day": 7}
	assert(Clock.state(legacy)["minute"] == Clock.MORNING and legacy["day"] == 7)
	var save := Save.new()
	save.save_path = "user://calendar_test_%d.json" % Time.get_ticks_usec()
	Clock.record(c, "TEST", Clock.stamp(c))
	assert(save.save_career(c))
	var loaded := save.load_career()
	assert(Clock.state(loaded)["minute"] == s["minute"])
	assert(Clock.state(loaded)["history"].size() == 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path))
	save.free()
	await _check_frame_budget()
	await _check_midnight_sleep()
	print("PASS: elapsed minutes, activity limits, NPC daily rollover, scheduled cups and save round trip.")
	quit()


# A sequence of individually cheap LIVE segments must still yield collectively.
func _check_frame_budget() -> void:
	var c := Data.fresh_career()
	var counters := {"frames":0,"minutes":0,"segments":0}
	var count_frame := func(): counters["frames"] += 1
	process_frame.connect(count_frame)
	var simulate := func(_start: int, minutes: int, _excluded: Array) -> void:
		OS.delay_usec(2000)
		counters["minutes"] += minutes
		counters["segments"] += 1
	await Clock.advance(c,180,false,[],self,simulate)
	process_frame.disconnect(count_frame)
	assert(int(counters["frames"])>0,"Small LIVE steps starved rendering")
	assert(int(counters["minutes"])==180 and int(counters["segments"])==12)
	assert(int(c["day"])==1 and int(Clock.state(c)["minute"])==660)
	print("PASS: cumulative frame budget preserves all twelve LIVE segments.")


# The sleep-debt calculation used to normalize 1440 to 1439, losing midnight.
func _check_midnight_sleep() -> void:
	var c := Data.fresh_career()
	c["day"] = 3
	World.ensure_world(c)
	c["living_world"]["last_day"] = 3
	Cups.state(c)["last_day"] = 3
	var s := Clock.state(c)
	s["minute"] = 1439
	s["energy"] = 35
	s["training"] = 2
	s["matches"] = 1
	var cursor := {"next": 2*1440+1439}
	var simulate := func(start: int, minutes: int, _excluded: Array) -> void:
		assert(start == int(cursor["next"]), "LIVE time repeated or skipped at midnight")
		cursor["next"] += minutes
	var duration := Clock.minutes_to_morning(c)
	var remaining := duration
	while remaining > 0:
		var step := mini(60,mini(remaining,1440-int(s.minute)))
		var before := int(c["day"])*1440+int(Clock.state(c)["minute"])
		await Clock.advance(c,step,true,[],self,simulate)
		var after := int(c["day"])*1440+int(Clock.state(c)["minute"])
		assert(after-before == step, "Sleep must advance actual calendar time")
		if remaining == duration:
			Report.day(1,1,{"phase":"sleep","day":c.day,"energy":s.energy})
			assert(c["day"] == 4 and s["training"] == 0 and s["matches"] == 0)
		remaining -= step
	assert(c["day"] == 4 and s["minute"] == Clock.MORNING)
	assert(int(c["living_world"]["last_day"]) == 4)
	assert(int(s["energy"]) == 35, "Midnight alone must not restore energy")
	Clock.complete_sleep(c,duration)
	assert(s["energy"] == 100 and s["last_sleep_minutes"] == duration and s["awake_minutes"] == 0)
	print("PASS: midnight, uninterrupted LIVE timeline, full sleep to 08:00, daily counters and recovery.")
