extends SceneTree

const Report = preload("res://tests/daily_test_report.gd")
const Data = preload("res://scripts/game_data.gd")
const Planner = preload("res://scripts/career_planner.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const World = preload("res://scripts/faceit_world.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Live = preload("res://scripts/live_faceit.gd")

var live := Live.new()

func _advance(c: Dictionary, minutes: int, occupied: bool, excluded: Array) -> void:
	# Only the shared LIVE queue can offer the planner a match. Calendar
	# already includes the current DM participants in each segment.
	var progress := func(start: int, duration: int, reserved: Array):
		live.advance(c,start,duration,reserved)
	Calendar.advance(c,minutes,occupied,excluded,null,progress)

func _initialize() -> void:
	var c := Data.fresh_career()
	World.ensure_world(c)
	var advance := func(minutes: int, occupied: bool, excluded: Array): _advance(c,minutes,occupied,excluded)
	var wallet := Planner.Contract.state(c)
	var now := Planner.DM.stamp(c)
	var saved := Planner.state(c).duplicate(true)
	assert(not Planner.has_coach(c))
	Planner.set_plan(c,1,{"matches":4},true)
	Planner.set_plan(c,1,{"matches":3},false)
	assert(Planner.state(c)==saved)
	assert((await Planner.step(c,advance))=="STOPPED" and Planner.DM.stamp(c)==now)
	# A legacy licence has only an absolute expiry, not a tier field.
	wallet["dm_coach_until"]=now+Planner.Coach.TERM
	assert(Planner.coach_tier(c)==1)
	for level in [2,3]:
		wallet["dm_coach_tier"]=level
		assert(Planner.coach_tier(c)==level)
	wallet.erase("dm_coach_tier")
	Planner.set_plan(c,1,{"training":["AIM","UTILITY"],"matches":1,"map":"MIRAGE"},true)
	assert(Planner.plan(c,8)["training"]==["AIM","UTILITY"])
	Planner.set_plan(c,8,{"training":["MOVEMENT"],"matches":0,"map":"AUTO"},false)
	assert(Planner.plan(c,8)["training"]==["MOVEMENT"])
	assert(Planner.plan(c,15)["training"]==["AIM","UTILITY"])
	saved=Planner.state(c).duplicate(true)
	wallet["dm_coach_until"]=now
	Planner.clear_date(c,8)
	Planner.set_plan(c,8,{"matches":3},true)
	assert(Planner.state(c)==saved and not Planner.has_coach(c))
	assert((await Planner.step(c,advance))=="STOPPED" and Planner.DM.stamp(c)==now)
	wallet["dm_coach_until"]=now+Planner.Coach.TERM
	Planner.clear_date(c,8)
	assert(Planner.plan(c,8)["matches"]==1)
	assert(Planner.clean_plan({"training":["BAD","AIM","UTILITY","MOVEMENT","AIM"],"matches":999})["training"].size()==3)
	assert(Planner.clean_plan({"training":["CLUTCH","TEAM PLAY"],"matches":0})["training"]==["CLUTCH","TEAM PLAY"])
	assert(Planner.clean_plan({"matches":INF})["matches"]==0)
	assert(Planner.clean_plan({"matches":1e30})["matches"]==Planner.MAX_PLANNED_MATCHES)
	assert(Planner.clean_plan({"matches":12})["matches"]==12)
	var legacy_plan := Planner.clean_plan({"training":["AIM"],"matches":1})
	assert(legacy_plan["dm_minutes"]==0 and legacy_plan["aim_duels"]==0)
	var expanded := Planner.clean_plan({"dm_minutes":10000,"dm_weapon":"BAD","aim_duels":100,"aim_mode":"BAD"})
	assert(expanded["dm_minutes"]==90 and expanded["aim_duels"]==Calendar.MAX_AIM)
	assert(expanded["dm_weapon"]=="AK-47" and expanded["aim_mode"]=="RIFLE")
	assert(Planner.clean_plan({"dm_minutes":INF,"aim_duels":-3})["dm_minutes"]==0)
	Planner.set_plan(c,9,{"training":[],"matches":0,"dm_minutes":30,"aim_duels":2,"aim_mode":"AWP"},false)
	assert(Planner.plan(c,9)["dm_minutes"]==30 and Planner.plan(c,9)["aim_duels"]==2)
	var before := Planner.snapshot(c)
	var previous_hour := int(Rules.social(c)["queue_hour"])
	var old_aim := float(Attributes.ensure(c)["attributes"]["aim"])
	assert((await Planner.step(c,advance))=="TRAINING")
	assert((await Planner.step(c,advance))=="TRAINING")
	assert(float(c["development"]["attributes"]["aim"])>old_aim)
	var loops := 0
	while int(c["day"])==1 and loops<50:
		var old := Calendar.stamp(c)
		await Planner.step(c,advance)
		assert(Calendar.stamp(c)!=old)
		loops+=1
	assert(c["day"]==2 and Calendar.state(c)["minute"]==Calendar.MORNING)
	Report.day(1,2,{"phase":"plan","elo":c["elo"],"matches":c["matches"],"energy":Calendar.state(c)["energy"]})
	assert(c["matches"]==1 and c["last_match"]["rounds"].size()>0)
	assert(int(Rules.social(c)["queue_hour"])==previous_hour)
	assert(c["last_match"]["scoreboard"].size()==10)
	assert(Calendar.state(c)["energy"]==100)
	var result := Planner.report(c,before,1,false)
	assert(result["training"]==2 and result["matches"]==1 and result["days"]==1)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(c))
	live = Live.new()
	live.reconcile_restored_rooms(restored)
	assert(Planner.plan(restored,8)==Planner.plan(c,8))
	for key in result:
		if result[key] is int or result[key] is float:
			assert(is_equal_approx(float(Planner.state(restored)["last_run"][key]),float(result[key])))
		else:
			assert(Planner.state(restored)["last_run"][key]==result[key])
	Planner.set_plan(restored,2,{"training":[],"matches":0},false)
	var idle_advance := func(minutes: int, occupied: bool, excluded: Array): _advance(restored,minutes,occupied,excluded)
	assert((await Planner.step(restored,idle_advance))=="WAIT")
	assert(Calendar.state(restored)["minute"]==Calendar.NIGHT)
	assert((await Planner.step(restored,idle_advance))=="SLEEP")
	assert(int(restored["day"])==3 and Calendar.state(restored)["minute"]==Calendar.MORNING)
	Report.day(2,2,{"phase":"restored","elo":restored["elo"],"matches":restored["matches"],"energy":Calendar.state(restored)["energy"]})
	# Even when an external caller omits stop_requested, idle time may only
	# reach the exact expiry minute. No subsequent step may consume time.
	var until := Planner.DM.stamp(restored)+7
	Planner.Contract.state(restored)["dm_coach_until"]=until
	Planner.set_plan(restored,3,{"training":[],"matches":0},false)
	assert((await Planner.step(restored,idle_advance))=="WAIT")
	assert(Planner.DM.stamp(restored)==until and not Planner.has_coach(restored))
	assert((await Planner.step(restored,idle_advance))=="STOPPED" and Planner.DM.stamp(restored)==until)
	print("PASS: recurring plans, overrides, bounds, real match settlement, training, daily rollover and save persistence.")
	quit()
