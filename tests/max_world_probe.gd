extends "res://scripts/main.gd"
# Synthetic, isolated MAX workload. Optional checkpoints only after settlement.
const ProbeLife=preload("res://scripts/living_world.gd")
const Report=preload("res://tests/daily_test_report.gd")
const WorldDigest=preload("res://tests/world_json_digest.gd")

# Optional correctness run. Account for engines evicted from recent before
# the end of the interval. Hashing during eviction excludes this run from timing.
class AuditLive extends "res://scripts/live_faceit.gd":
	var evicted: Dictionary={}

	func _forget_engine(id: String) -> void:
		if simulators.has(id) and simulators[id].finished:
			var sim: Variant=simulators[id]
			evicted[id]=[str(sim.rng.state),JSON.stringify(sim.result,"",true,true).sha256_text()]
		super._forget_engine(id)

var sample_last := 0
var gaps: Array[int]=[] # process_frame intervals in microseconds, not rendered frames.
var big: Array=[]
func sample_gap() -> void:
	var now:=Time.get_ticks_usec()
	if sample_last>0:
		var gap:=now-sample_last
		gaps.append(gap)
		if gap>=25000: big.append([_live_page_stamp(),gap])
	sample_last=now

var target_stamp := -1
var midnight_stamp := -1
var sleep_started_us := 0
var midnight_reported := false

func _morning_segment_committed(stamp: int) -> void:
	super._morning_segment_committed(stamp)
	_report_midnight(stamp,"sleep")

func _planner_show_committed_step(stamp: int,epoch: int) -> void:
	super._planner_show_committed_step(stamp,epoch)
	_report_midnight(stamp,"planner_sleep")

func _report_midnight(stamp: int,phase: String) -> void:
	if stamp!=midnight_stamp or midnight_reported: return
	midnight_reported=true
	var live: Dictionary=career.get("live_faceit",{})
	Report.day(1,1,{"phase":phase,"day_finished":int(career.day)-1,"stamp":stamp,
		"players":career.faceit_players.size(),"elo":career.get("elo"),
		"maps_total":live.get("completed_maps",0),"rounds_total":live.get("completed_rounds",0),
		"elapsed_us":Time.get_ticks_usec()-sleep_started_us,"memory_bytes":OS.get_static_memory_usage()})

func _npc_party_tick() -> void:
	super._npc_party_tick()
	if target_stamp>=0 and _live_page_stamp()>=target_stamp:
		clock_running=false

# Release the temporary diagnostic rows and their text before hashing the
# full career. Keep the existing WORLD_CHECK hash and field order.
func _player_check() -> int:
	var players: Array=[]
	for person in career.faceit_players:
		players.append([person.id,person.get("elo"),person.get("matches"),person.get("wins"),person.get("npc_activity"),person.get("skill")])
	return hash(JSON.stringify(players,"",true,true))

func _ready() -> void:
	if DisplayServer.get_name()!="headless":
		get_tree().quit(2)
		return
	var folder:="user://max_probe_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		push_error("Cannot isolate MAX probe")
		get_tree().quit(2)
		return
	SaveManager.slot_directory=folder
	SaveManager.legacy_path=folder.path_join("never_import.json")
	SaveManager.save_path=folder.path_join("career.json")
	preferences_path=folder.path_join("settings.cfg")
	await get_tree().process_frame
	var audit:="--audit-rooms" in OS.get_cmdline_user_args()
	if audit: live_world=AuditLive.new()
	seed(123456)
	ComputeScheduler.start_dispatcher()
	career=GameData.fresh_career()
	career["injury_seed"]=123456
	# Newcomers use a separate random seed in careers without prehistory.
	career["npc_generations"]={"birth_seed_v2":"max-probe-v1"}
	FaceitWorld.ensure_world(career,Callable(),false)
	# Optional synthetic calendar date. No skipped days are counted as played.
	var date:=1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture-day="):
			date=clampi(int(arg.get_slice("=",1)),1,3650)
	career["day"]=date
	var evening:="--evening" in OS.get_cmdline_user_args()
	var sleep_probe:="--sleep" in OS.get_cmdline_user_args()
	var plan_probe:="--planner" in OS.get_cmdline_user_args()
	Calendar.state(career)["minute"]=Calendar.NIGHT if sleep_probe else (1020 if evening else 660)
	var life:=ProbeLife.ensure(career)
	life.merge({"personal_clock_day":date,"sleep_slots":{},"training_slots":{},"training_finish_slots":{}},true)
	for person in career.faceit_players:
		if date>1:
			var club:=str(person.get("career_life",{}).get("club",""))
			ProbeLife.Activity.LifePhase.update(person,date,club,false,not club.is_empty())
		ProbeLife._plan_personal_training(life,person,date)
	FaceitRules.social(career)
	FaceitRules.sync_season(career)
	ContractData.state(career)
	Moderation.state(career)
	if not await startup_controller.prepare_daily_modules():
		get_tree().quit(5)
		return
	theme=InterfaceUI.make_theme()
	_build_shell()
	_show_page("OVERVIEW")
	next_autosave_ms=Time.get_ticks_msec()+3600000
	startup_complete=true
	clock_speed=ClockRates.CLOCK_MAX_SPEED
	var start:=_live_page_stamp()
	var duration:=Calendar.minutes_to_morning(career) if sleep_probe else 180
	target_stamp=start+duration
	if plan_probe:
		ContractData.state(career)["dm_coach_until"]=target_stamp+1440
		planner_running=true
		planner_start_day=date
		planner_start_minute=start%1440
		planner_target_day=date+1
		planner_committed_stamp=start
		planner_profile={"calendar_us":0,"midnight_us":0,"dm_us":0,"live_us":0,"social_us":0,"checkpoint_submit_us":0}
		activity_busy=true
		activity_name="SIMULATE DAYS"
		_show_page("CALENDAR")
		await get_tree().process_frame
	print("WORLD_BEGIN players=",career.faceit_players.size()," start=",start)
	var timings:="--timings" in OS.get_cmdline_user_args()
	if timings:
		get_tree().process_frame.connect(sample_gap)
		sample_gap()
	var t:=Time.get_ticks_usec()
	if sleep_probe:
		midnight_stamp=date*1440
		sleep_started_us=t
		if plan_probe:
			await Planner.step(career,_advance_planner_clock,_planner_stop_requested,_advance_planner_clock.bind(true))
		else:
			morning_speed=1.0 if "--x1" in OS.get_cmdline_user_args() else (3.0 if "--x3" in OS.get_cmdline_user_args() else MorningSkipSpeed.MAXIMUM)
			await _calendar_sleep()
		if not midnight_reported or (not plan_probe and activity_busy) or int(career.calendar.last_sleep_minutes)!=duration:
			push_error("Unexpected sleep settlement")
			get_tree().quit(1)
			return
	elif plan_probe:
		await Planner._wait(career,_advance_planner_clock,duration)
	elif "--occupied" in OS.get_cmdline_user_args():
		# Six actions share the evening workload with the idle probe. Use
		# the real occupied clock so exclusions, polls and yields still run.
		for i in range(0,duration,30):
			await _advance_clock(mini(30,duration-i),true,[],true)
	else:
		clock_running=true
		while _live_page_stamp()<start+duration or clock_step_active:
			await get_tree().process_frame
			if (not clock_running and not clock_step_active and _live_page_stamp()<target_stamp) or Time.get_ticks_usec()-t>90000000:
				push_error("MAX interrupted")
				get_tree().quit(1)
				return
	clock_running=false
	var elapsed:=Time.get_ticks_usec()-t
	if timings:
		get_tree().process_frame.disconnect(sample_gap)
		sample_gap()
		print("ITER ",JSON.stringify(gaps))
		print("BIG ",JSON.stringify(big))
	var live:=live_world.state(career)
	print("WORLD_CHECK players=",_player_check()," aim=",hash(career.aim_hub)," live=",hash(live)," queue=",hash(career.shared_faceit_queue)," life=",hash(career.living_world)," dm=",hash(career.cybershoke))
	print("WORLD_MEMORY current=",OS.get_static_memory_usage()," peak=",OS.get_static_memory_peak_usage())
	print("WORLD_END us=",elapsed," minutes=",_live_page_stamp()-start," maps=",live.completed_maps," rounds=",live.completed_rounds," active=",live.active.size()," queue=",SharedQueue.count(career))
	# Keep the fixture portable to the pre-HUD baseline for comparisons.
	var pending: bool="_hud_pending" in clock_advance and clock_advance.get("_hud_pending")
	if _live_page_stamp()!=target_stamp or live.completed_rounds<=0 or not live.get("recovery_rooms",[]).is_empty() or pending or not live_world._round_views.is_empty():
		push_error("Unexpected MAX settlement")
		get_tree().quit(1)
		return
	if audit or "--digest" in OS.get_cmdline_user_args():
		# Outside elapsed time. Include every retained engine, even finished maps.
		var engines: Dictionary=live_world.get("evicted") if audit else {}
		for key in live_world.simulators:
			var sim: Variant=live_world.simulators[key]
			# Hash a complete settled map at a time without permanently
			# expanding every cached match. Older engines expose result only.
			var full: Dictionary=sim.detached_result() if sim.finished and sim.has_method("detached_result") else sim.result
			engines[key]=[str(sim.rng.state),JSON.stringify(full,"",true,true).sha256_text()]
		if audit:
			# Rooms admitted at the final poll have a seed and frozen inputs
			# but no engine yet. Never start or replay them for a comparison.
			var pending_boot:=0
			for room in live.active:
				var key:=str(room.id)
				if engines.has(key): continue
				if int(room.rounds)!=0 or room.finished or int(room.started_at)!=target_stamp:
					push_error("Missing engine before the last poll")
					get_tree().quit(1)
					return
				engines[key]=["pending",JSON.stringify(room,"",true,true).sha256_text()]
				pending_boot+=1
			print("WORLD_AUDIT rooms=",engines.size()," pending_boot=",pending_boot)
			if engines.size()!=int(live.completed_maps)+live.active.size():
				push_error("Missing engine in full LIVE audit")
				get_tree().quit(1)
				return
		var career_digest:=WorldDigest.calculate(career)
		if career_digest.is_empty():
			push_error("MAX career digest failed")
			get_tree().quit(1)
			return
		print("WORLD_DIGEST career=",career_digest," engines=",JSON.stringify(engines,"",true,true).sha256_text())
		print("WORLD_DIGEST_MEMORY current=",OS.get_static_memory_usage()," peak=",OS.get_static_memory_peak_usage())
	if "--checkpoint-test" in OS.get_cmdline_user_args():
		# Isolated test directory. Both the cold and repeated snapshot use the same world.
		for i in range(2):
			var ts:=Time.get_ticks_usec()
			var sent:=SaveManager.queue_autosave(career)
			var capture_us:=Time.get_ticks_usec()-ts
			var success:=await SaveManager.flush_queued_saves()
			print("SAVE_TIMES ",i," ",capture_us," ",Time.get_ticks_usec()-ts," ",sent," ",success)
			if not sent or not success:
				get_tree().quit(4)
				return
		# Decode the actual checkpoint after the timers. JSON decoding can
		# normalize number types. Compare the restored digests across builds.
		var restored:=SaveManager._read(SaveManager.save_path)
		var digest:=WorldDigest.calculate(restored) if not restored.is_empty() else ""
		if digest.is_empty() or restored.get("faceit_players",[]).size()!=career.faceit_players.size() \
				or restored.get("live_faceit",{}).get("completed_rounds")!=live.completed_rounds:
			push_error("Checkpoint readback failed")
			get_tree().quit(6)
			return
		var total:=0
		for i in career.faceit_players.size():
			var events: Array=career.faceit_players[i].get("community_reputation_history",[])
			var decoded: Array=restored.faceit_players[i].get("community_reputation_history",[])
			if JSON.stringify(JSON.parse_string(JSON.stringify(events)))!=JSON.stringify(decoded):
				push_error("Checkpoint reputation mismatch at slot %d"%i)
				get_tree().quit(7)
				return
			total+=events.size()
		print("SAVE_REPUTATION checked=",total)
		print("SAVE_DISK_DIGEST ",digest)
	print("WORLD_PASS")
	get_tree().quit()
