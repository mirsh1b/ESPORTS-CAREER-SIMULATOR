extends SceneTree
const Report = preload("res://tests/daily_test_report.gd")
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Live = preload("res://scripts/live_faceit.gd")
const Form = preload("res://scripts/player_form.gd")
const Calendar = preload("res://scripts/career_calendar.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var c := Data.fresh_career()
	World.ensure_world(c)
	var totals := []
	var daily_sets := {}
	var aim_arrivals := {}
	var off_days := 0
	var different := 0
	var previous := {}
	for day in range(2,32):
		c["day"] = day
		for p in c["faceit_players"]:
			Form.npc_sleep(p,day)
			off_days += int(Activity.personal_day_off(p,day))
		var minute := 19*60
		Calendar.state(c)["minute"] = minute
		var ready := {}
		for p in c["faceit_players"]:
			var id := str(p["id"])
			if Activity.can_play(c,p,day,minute):
				ready[id] = true
			if Activity.personal_day_off(p,day):
				assert(not Activity.can_play(c,p,day,minute) and not DM.dm_available(c,p,day,minute) and not Activity.can_train_aim(c,p,day,minute))
		for id in ready:
			different += int(not previous.has(id))
		previous = ready
		daily_sets[ready.size()] = true
		var now := (day-1)*1440+minute
		DM.sync(c,now)
		var dms := DM.state(c)
		var real_dm := {}
		for server in dms["servers"]:
			assert(server["rows"].size()<=20)
			for row in server["rows"]:
				assert(not real_dm.has(row["id"]))
				real_dm[row["id"]] = true
				var p := World.profile(c,str(row["id"]))
				assert(not Activity.can_play(c,p,day,minute) and not Activity.can_train_aim(c,p,day,minute))
		var live := Live.new()
		live.ensure(c,day,19,[],minute)
		for id in World.live_ids(c):
			assert(not real_dm.has(id))
		var aim_counts := {}
		for mode in Aim.MODES:
			var queue := Aim.queue_pool(c,mode)
			aim_counts[mode] = queue.size()
			for p in queue:
				var id := str(p["id"])
				assert(not real_dm.has(id) and not id in World.live_ids(c))
		var ranked:=Aim.ranked_pool(c)
		for p in ranked:
			var window:=Aim._arrival(c,p,now)
			assert(window.x<=now and now<window.y)
			assert(not real_dm.has(p.id) and not p.id in World.live_ids(c))
			aim_arrivals[window.x%60]=true
		var restored: Dictionary = JSON.parse_string(JSON.stringify(c["faceit_players"][0]))
		var original: Dictionary = c["faceit_players"][0]
		assert(Activity.schedule(restored,day)==Activity.schedule(original,day))
		assert(Activity.personal_busy(restored,day,minute)==Activity.personal_busy(original,day,minute))
		assert(Activity.wants_ranked(restored,day,minute)==Activity.wants_ranked(original,day,minute))
		totals.append({"day":day,"ranked_ready":ready.size(),"dm":real_dm.size(),"live_rooms":live.top_games(c).size(),"aim_ready":aim_counts,"aim_ranked":ranked.size()})
		c.erase("live_faceit")
		Report.day(day-1,30,totals[-1])
	assert(daily_sets.size()>=8 and aim_arrivals.size()>=5 and off_days>0 and different>0)
	print("DAILY_ACTIVITY ",JSON.stringify(totals))
	print("PASS: thirty-day cross-mode daily life, unique physical players and deterministic plans")
	quit()
