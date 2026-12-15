extends SceneTree

const HostPath := "res://tests/qa_midnight_probe_host.gd"
const World = preload("res://scripts/faceit_world.gd")
const Data = preload("res://scripts/game_data.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Planner = preload("res://scripts/career_planner.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const Checkpoint = preload("res://scripts/identity_checkpoint.gd")
const Meter = preload("res://tests/qa_midnight_probe_meter.gd")
const Source := "0e1d16b6390b1877d7692d39e3a68a4cf27a19b1"
const PINNED_GIT_TREE := "bc7e184b8f8aa18a87c7aea8bfcde3640fc73a54"
const Seed := 714735201
const StartMinute := 1422
const FinishMinute := 24

func _initialize() -> void:
	call_deferred("_run")

static func stamp(c: Dictionary) -> int:
	return ((int(c["day"])-1)*1440)+int(c["calendar"]["minute"])

static func checksum(data: Variant) -> String:
	return JSON.stringify(data,"",true,true).sha256_text()

static func _event_counts(active: Dictionary) -> Dictionary:
	var counts: Dictionary={}
	for k in active:
		counts[str(k)]=active[k].get("events",[]).size()
	return counts

static func find_percentile(samples: Array[int],p: float) -> float:
	var a:=samples.duplicate()
	a.sort()
	return 0.0 if a.is_empty() else float(a[clampi(ceili(float(a.size())*p)-1,0,a.size()-1)])/1000.0

func initial_world() -> Dictionary:
	seed(Seed)
	var c:=Data.fresh_career()
	c["player_name"]="Synthetic Midnight QA"
	c["injury_seed"]=Seed
	World.ensure_world(c,Callable(),false)
	assert(c.get("faceit_players",[]).size()>=World.POPULATION)
	return c

func prepare(base: Dictionary,day: int,label: String,folder: String) -> Dictionary:
	var c:=base.duplicate(true)
	c["day"]=day
	Calendar.state(c)["minute"]=0
	var life:=World.Life.ensure(c)
	life["last_day"]=day-1
	# Advance the real planning routine just once. Do not generate any historical results.
	await World.advance_world(c,[],day,self,true)
	var boundaries:=World.Life.personal_boundaries(c,day)
	boundaries.sort()
	for t in boundaries:
		if int(t)>StartMinute: break
		Calendar.state(c)["minute"]=int(t)
		await World.Life.advance_personal(c,day,int(t),[],self)
	Calendar.state(c)["minute"]=StartMinute
	var wallet:=Planner.Contract.state(c)
	wallet["dm_coach_tier"]=1
	wallet["dm_coach_until"]=day*1440+FinishMinute
	Planner.set_plan(c,day,{},false)
	Cups.state(c)
	assert(int(life["last_day"])==day and Planner.has_coach(c))
	assert(c.get("faceit_players",[]).size()>=World.POPULATION)
	var file_name:=folder.path_join(label+".input")
	var file:=FileAccess.open(file_name,FileAccess.WRITE)
	assert(file!=null)
	file.store_var(c,false)
	file.close()
	var back:=FileAccess.open(file_name,FileAccess.READ)
	assert(back!=null)
	var restored: Dictionary=back.get_var(false)
	back.close()
	return restored

func run_phase(host_script: Script, manager: Node, c: Dictionary, day: int,label: String,artifacts: String) -> bool:
	seed(Seed)
	Activity.clear_runtime_memos()
	Chronicle.clear_index()
	var save_path:=artifacts.path_join(label+".slot")
	manager.set("slot_directory",artifacts)
	manager.set("save_path",save_path)
	manager.set("legacy_path",artifacts.path_join("unused-legacy.slot"))
	assert(not FileAccess.file_exists(save_path))
	var host: Variant=host_script.new()
	assert(is_instance_valid(host))
	host.career=c
	host.startup_complete=true
	host.active_page="CALENDAR"
	host.clock_running=false
	host.next_autosave_ms=Time.get_ticks_msec()+600000
	host.planner_days=1
	host.phase_name=label
	host.first_day=day
	host.expected_end=day*1440+FinishMinute
	host.page_container=VBoxContainer.new()
	host.add_child(host.page_container)
	root.add_child(host)
	var input_sha:=FileAccess.get_sha256(artifacts.path_join(label+".input"))
	var input_state:=checksum(c)
	var wallet_in:=int(c["pro_career"].get("balance",0))
	print("MIDNIGHT_BEGIN ",JSON.stringify({"phase":label,"source":Source,"day":day,"from":stamp(c),"target":host.expected_end,
		"population":c["faceit_players"].size(),"input_sha256":input_sha}))
	Meter.sums.clear()
	Meter.life_detail.clear()
	Meter.enabled=true
	var start:=Time.get_ticks_usec()
	host.frame_start_us=start
	host.stop_limit_us=start+40000000
	var on_frame := Callable(host,"bench_frame")
	process_frame.connect(on_frame)
	await host._simulate_calendar_days()
	process_frame.disconnect(on_frame)
	var end:=Time.get_ticks_usec()
	Meter.enabled=false
	var flush: bool=await manager.call("flush_queued_saves")
	var saved: Dictionary=manager.call("_read",save_path) if flush else {}
	var checked_at:=Time.get_ticks_usec()
	var observed: Array=host.series
	var final_state := checksum(c)
	var key_hashes := {}
	for key in c: key_hashes[str(key)]=checksum(c[key])
	var save_play: Dictionary=saved.get("career_planner",{}).get("last_run",{})
	var report: Dictionary=c.get("career_planner",{}).get("last_run",{})
	var coach_after:=Planner.coach_tier(c)
	var steps: Array=[]
	for s in observed: steps.append(s[0])
	var start_stamp: int=(day-1)*1440+StartMinute
	var final_stamp: int=day*1440+FinishMinute
	var since := start_stamp
	var steps_in_bounds := true
	for item in steps:
		var step := int(item)-since
		steps_in_bounds=steps_in_bounds and step>=1 and step<=3
		since=int(item)
	# Exact real appointments may make an additional one- or two-minute boundary.
	var regular_poll_covered := true
	for tick in range(start_stamp+3,final_stamp+1,3):
		regular_poll_covered=regular_poll_covered and tick in steps
	var valid: bool=not bool(host.wall_stop) and not bool(host.bad_order) and bool(host.really_blocked)
	var save_roundtrip:=flush and not saved.is_empty() and stamp(saved)==final_stamp and not Checkpoint.blocked(saved)
	valid=valid and steps_in_bounds and regular_poll_covered and stamp(c)==final_stamp and not Checkpoint.blocked(c) and save_roundtrip
	valid=valid and int(c["living_world"]["last_day"])==day+1
	valid=valid and bool(host.planner_profile.get("save_queued",false)) and int(report.get("days",0))==1 and not bool(report.get("stopped",true))
	valid=valid and not report.has("coach_expired") and not save_play.has("coach_expired") and coach_after==0
	valid=valid and int(c["calendar"].get("last_sleep_minutes",0))==42
	var samples: Array[int]=host.frame_samples
	var elapsed_sec:=float(end-start)/1000000.0
	var metrics: Dictionary={"runtime_s":elapsed_sec,"sample_n":samples.size(),"p95_gap_ms":find_percentile(samples,0.95),
		"max_gap_ms":find_percentile(samples,1.0),"over_33_ms":samples.filter(func(x):return x>33000).size(),
		"save_drain_decode_ms":float(checked_at-end)/1000.0}
	var result: Dictionary={"source":Source,"source_tree":PINNED_GIT_TREE,"phase":label,"seed":Seed,"population":c["faceit_players"].size(),
		"input_sha256":input_sha,"input_state_sha256":input_state,"start":start_stamp,"end":stamp(c),"valid":valid,
		"steps":steps,"event_fingerprint_sha256":checksum(observed),"after_state_sha256":final_state,"after_roots":key_hashes,
		"save_sha256":FileAccess.get_sha256(save_path) if flush else "","decoded_sha256":checksum(saved),"save_roundtrip":save_roundtrip,
		"next_rng":[randi(),randi(),randi()],"checkpoint_refused_during_pending":host.really_blocked,
		"wallet_before":wallet_in,"wallet_after":int(c["pro_career"].get("balance",0)),
		"coach_tier_after":coach_after,"monthly_aim_archives":c.get("aim_monthly",{}).get("archives",[]).size(),
		"monthly_faceit_archives":c.get("monthly_faceit_ladder",{}).get("archive",{}).size(),
		"monthly_faceit_global_archives":c.get("monthly_faceit_ladder",{}).get("global_archive",{}).size(),
		"annual_archives":c.get("annual_awards",{}).get("years",{}).size(),
		"annual_open_event_counts":_event_counts(c.get("annual_awards",{}).get("active",{})),
		"annual_state_sha256":checksum(c.get("annual_awards",{})),
		"metrics":metrics,"phase_us_frames_count_max":Meter.sums.duplicate(true),"production_profile":host.planner_profile}
	result["life_loop_detail"]=Meter.life_detail.duplicate(true)
	var baseline_path:=OS.get_environment("FTL_WORLD_BASELINE").path_join(label+".json")
	var baseline: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(baseline_path))
	var changed: Array=[]
	for key in ["input_sha256","input_state_sha256","event_fingerprint_sha256","after_state_sha256","save_sha256","decoded_sha256"]:
		if str(result.get(key,""))!=str(baseline.get(key,"~")): changed.append(key)
	for key in ["population","start","end","monthly_aim_archives","monthly_faceit_archives","monthly_faceit_global_archives","annual_archives","coach_tier_after"]:
		if int(result.get(key,-1))!=int(baseline.get(key,-2)): changed.append(key)
	var old_next: Array=baseline.get("next_rng",[])
	if old_next.map(func(x):return int(x))!=result["next_rng"]: changed.append("next_rng")
	result["baseline_differences"]=changed
	result["parity"]=changed.is_empty()
	valid=valid and changed.is_empty() and int(result["life_loop_detail"].get("people",0))==int(result["population"])
	result["valid"]=valid
	var output:=FileAccess.open(artifacts.path_join(label+".json"),FileAccess.WRITE)
	assert(output!=null)
	output.store_string(JSON.stringify(result,"\t",true,true))
	output.close()
	result.erase("after_roots")
	print("MIDNIGHT_RESULT ",JSON.stringify(result))
	host.startup_complete=false
	host.queue_free()
	await process_frame
	await process_frame
	return valid

func _run() -> void:
	await process_frame
	if DisplayServer.get_name()!="headless":
		push_error("Expected isolated headless QA")
		quit(2)
		return
	var host_script: Script=load(HostPath)
	if host_script==null or not host_script.can_instantiate():
		push_error("Missing or invalid production planner host")
		quit(3)
		return
	var manager:=root.get_node_or_null("SaveManager")
	if manager==null:
		push_error("Missing SaveManager autoload")
		quit(4)
		return
	Engine.max_fps=60
	var folder := OS.get_environment("FTL_WORLD_OUT")
	assert(not folder.is_empty())
	Scheduler.start_dispatcher()
	print("MIDNIGHT_SETUP ",JSON.stringify({"source":Source,"base_seed":Seed,"native_disabled":OS.get_environment("NR_DISABLE_NATIVE")}))
	for scenario in [["weekly_boundary",24],["annual_boundary",31]]:
		var label:=str(scenario[0])
		var day:=int(scenario[1])
		var input:=FileAccess.open(folder.path_join(label+".input"),FileAccess.READ)
		if input==null:
			Scheduler.stop_dispatcher()
			push_error("Pinned synthetic receipt is missing: "+label)
			quit(6)
			return
		var c: Dictionary=input.get_var(false)
		input.close()
		var okay:=await run_phase(host_script,manager,c,day,label,folder)
		if not okay:
			Scheduler.stop_dispatcher()
			push_error("MIDNIGHT bounded phase failed: "+label)
			quit(5)
			return
	Scheduler.stop_dispatcher()
	print("MIDNIGHT_DETAIL_PASS 2/2, exact baseline parity")
	quit()

