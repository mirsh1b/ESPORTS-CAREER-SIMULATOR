extends SceneTree
const Report = preload("res://tests/daily_test_report.gd")
# Real calendar, LIVE ranked matches, CYBERSHOKE, tournaments and daily NPC life.
# User args: optional binary career fixture, number of days (default 365),
# optional wall-time limit in seconds (0 = unlimited), optional "identity". Never skip a game day.
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Clock = preload("res://scripts/career_calendar.gd")
const Live = preload("res://scripts/live_faceit.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Market = preload("res://scripts/club_market.gd")
const Save = preload("res://scripts/save_manager.gd")
const IdentityProfile = preload("res://tests/identity_profile_checkpoint.gd")

func _initialize() -> void:
	call_deferred("_run")

# Opt-in diagnostics never advance the calendar or repair evidence.
func _identity_checkpoint(c: Dictionary, restored: Dictionary, elapsed: int) -> bool:
	var report:=IdentityProfile.inspect(c,restored)
	print("IDENTITY_CHECKPOINT day=%d uids=%d issues=%d stamps=%d receipts=%d recovery=%d knowledge_observers=%d suspicion_observers=%d inbox_people=%d audit_us=%d reserve_us=%d memory_bytes=%d verified=%s"%[
		elapsed,report["uids"],report["issues"],report["stamps"],report["receipts"],report["recovery"],
		report["knowledge_observers"],report["suspicion_observers"],report["inbox_people"],
		report["audit_us"],report["reserve_us"],OS.get_static_memory_usage(),str(report["verified"])])
	return bool(report["verified"])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var c: Dictionary
	if args.is_empty() or args[0].is_empty():
		var generation_start:=Time.get_ticks_usec()
		c = Data.fresh_career()
		World.ensure_world(c)
		print("GENERATION_DONE us=",Time.get_ticks_usec()-generation_start," population=",c.faceit_players.size()," memory_bytes=",OS.get_static_memory_usage()," world_batches=",preload("res://scripts/simulation_batches.gd").world)
	else:
		c = FileAccess.open(args[0],FileAccess.READ).get_var()
	var days := maxi(1,int(args[1])) if args.size()>1 else 365
	var budget := maxi(0,int(args[2])) if args.size()>2 else 0
	var identity_checks := args.size()>3 and args[3]=="identity"
	c["injury_seed"] = 123456
	seed(123456)
	var live := Live.new()
	var clock := Clock.state(c)
	clock["minute"] = 480
	var started := Time.get_ticks_usec()
	var profile := {"dm_us":0,"live_us":0,"midnight_us":0}
	var progress := func(start: int, minutes: int, excluded: Array):
		var dm_start := Time.get_ticks_usec()
		var dm_occupied := DM.advance(c,start,minutes,excluded)
		profile["dm_us"] += Time.get_ticks_usec()-dm_start
		var live_start := Time.get_ticks_usec()
		await live.advance(c,start,minutes,excluded+dm_occupied,self)
		profile["live_us"] += Time.get_ticks_usec()-live_start
	var samples: Array[int] = []
	var memory_start:=OS.get_static_memory_usage()
	var memory_high:=memory_start
	var save := Save.new()
	save.save_path = "user://core_year_probe_%d.json"%started
	print("PROFILE_START target_days=%d population=%d" % [days,c["faceit_players"].size()])
	var initial_day := int(c["day"])
	for i in range(days):
		var t := Time.get_ticks_usec()
		var before: Dictionary = profile.duplicate()
		await Clock.advance(c,1440,true,[],self,progress,profile)
		Clock.complete_sleep(c,480)
		assert(int(c["day"])==initial_day+i+1 and int(clock["minute"])==480,"Calendar did not advance one full day")
		assert(int(c["living_world"]["last_day"])==int(c["day"]))
		assert(int(Market.state(c)["last_day"])==int(c["day"]))
		var elapsed := Time.get_ticks_usec()-t
		samples.append(elapsed)
		memory_high=maxi(memory_high,OS.get_static_memory_usage())
		var maps := int(live.state(c)["completed_maps"])
		print("DAY %d elapsed_us=%d dm_us=%d live_us=%d midnight_us=%d population=%d completed_live_maps=%d completed_live_rounds=%d memory_bytes=%d" % [i+1,elapsed,int(profile["dm_us"])-int(before["dm_us"]),int(profile["live_us"])-int(before["live_us"]),int(profile["midnight_us"])-int(before["midnight_us"]),c["faceit_players"].size(),maps,int(live.state(c)["completed_rounds"]),OS.get_static_memory_usage()])
		Report.day(i+1,days,{"elapsed_us":elapsed,"total_us":Time.get_ticks_usec()-started,"population":c["faceit_players"].size(),"maps":maps,"rounds":live.state(c)["completed_rounds"],"dm_us":int(profile["dm_us"])-int(before["dm_us"]),"live_us":int(profile["live_us"])-int(before["live_us"]),"midnight_us":int(profile["midnight_us"])-int(before["midnight_us"]),"memory_bytes":OS.get_static_memory_usage()})
		var budget_reached := budget>0 and Time.get_ticks_usec()-started>=budget*1000000
		if (i+1)%7==0 or i+1==days or budget_reached:
			var saved := Time.get_ticks_usec()
			assert(save.queue_autosave(c))
			var snapshot_us := Time.get_ticks_usec()-saved
			assert(save._finish_autosave(true))
			var save_us := Time.get_ticks_usec()-saved
			var file := FileAccess.open(save.save_path,FileAccess.READ)
			assert(file!=null)
			var bytes := file.get_length()
			file.close()
			var reload_start := Time.get_ticks_usec()
			var restored: Dictionary = save._read(save.save_path)
			assert(int(restored.get("day",-1))==int(c["day"]),"Checkpoint day mismatch")
			assert(restored.get("faceit_players",[]).size()==c["faceit_players"].size(),"Checkpoint population mismatch")
			print("SAVE day=%d snapshot_us=%d total_us=%d bytes=%d reload_us=%d" % [i+1,snapshot_us,save_us,bytes,Time.get_ticks_usec()-reload_start])
			if identity_checks and not _identity_checkpoint(c,restored,i+1):
				push_error("Identity evidence checkpoint mismatch at day %d"%(i+1))
				save.free()
				quit(1)
				return
		if budget>0 and Time.get_ticks_usec()-started>=budget*1000000: break
	var total := 0
	for us in samples: total+=us
	samples.sort()
	print("PROFILE_RESULT completed_days=%d target_days=%d total_us=%d mean_us=%d p50_us=%d p95_us=%d max_us=%d memory_start_bytes=%d memory_last_bytes=%d memory_day_high_bytes=%d" % [samples.size(),days,Time.get_ticks_usec()-started,roundi(float(total)/samples.size()),samples[maxi(0,ceili(float(samples.size())*0.50)-1)],samples[maxi(0,ceili(float(samples.size())*0.95)-1)],samples[-1],memory_start,OS.get_static_memory_usage(),memory_high])
	print("PROFILE_BREAKDOWN dm_us=%d live_us=%d midnight_us=%d" % [profile["dm_us"],profile["live_us"],profile["midnight_us"]])
	for suffix in ["",".bak",".tmp"]:
		var path: String = save.save_path+suffix
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	save.free()
	if samples.size()!=days:
		print("PARTIAL: wall-time budget reached; full-year result not established")
		quit(2)
	else:
		print("PASS full continuous calendar profile")
		quit(0)
