extends "res://scripts/main.gd"
# Synthetic, isolated MAX workload. No loading, saves or calendar shortcuts.
const ProbeLife=preload("res://scripts/living_world.gd")

# Optional correctness run. Account for engines evicted from recent before
# the end of the interval. Hashing during eviction excludes this run from timing.
class AuditLive extends "res://scripts/live_faceit.gd":
	var evicted: Dictionary={}

	func _forget_engine(id: String) -> void:
		if simulators.has(id) and simulators[id].finished:
			var sim: Variant=simulators[id]
			evicted[id]=[str(sim.rng.state),JSON.stringify(sim.result,"",true,true).sha256_text()]
		super._forget_engine(id)

var target_stamp := -1

func _npc_party_tick() -> void:
	super._npc_party_tick()
	if target_stamp>=0 and _live_page_stamp()>=target_stamp:
		clock_running=false

func _ready() -> void:
	if DisplayServer.get_name()!="headless":
		get_tree().quit(2)
		return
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
	Calendar.state(career)["minute"]=1020 if evening else 660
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
	theme=InterfaceUI.make_theme()
	_build_shell()
	_show_page("OVERVIEW")
	next_autosave_ms=Time.get_ticks_msec()+3600000
	startup_complete=true
	clock_speed=ClockRates.CLOCK_MAX_SPEED
	var start:=_live_page_stamp()
	var duration:=180
	target_stamp=start+duration
	var t:=Time.get_ticks_usec()
	print("WORLD_BEGIN players=",career.faceit_players.size()," start=",start)
	clock_running=true
	while _live_page_stamp()<start+duration or clock_step_active:
		await get_tree().process_frame
		if (not clock_running and not clock_step_active and _live_page_stamp()<target_stamp) or Time.get_ticks_usec()-t>90000000:
			push_error("MAX interrupted")
			get_tree().quit(1)
			return
	clock_running=false
	var elapsed:=Time.get_ticks_usec()-t
	var live:=live_world.state(career)
	var players: Array=[]
	for person in career.faceit_players:
		players.append([person.id,person.get("elo"),person.get("matches"),person.get("wins"),person.get("npc_activity"),person.get("skill")])
	var details:=JSON.stringify(players,"",true,true)
	print("WORLD_CHECK players=",hash(details)," aim=",hash(career.aim_hub)," live=",hash(live)," queue=",hash(career.shared_faceit_queue)," life=",hash(career.living_world)," dm=",hash(career.cybershoke))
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
			engines[key]=[str(sim.rng.state),JSON.stringify(sim.result,"",true,true).sha256_text()]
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
		print("WORLD_DIGEST career=",JSON.stringify(career,"",true,true).sha256_text()," engines=",JSON.stringify(engines,"",true,true).sha256_text())
	print("WORLD_PASS")
	get_tree().quit()
