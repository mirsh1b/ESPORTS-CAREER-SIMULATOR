extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	for path in ["res://scripts/clock/idle.gd","res://scripts/clock/advance.gd"]:
		if not load(path).can_instantiate():
			quit(1)
			return
	if not _check_paint():
		push_error("MAX clock consumed an invisible minute or exceeded the committed time")
		quit(1)
		return
	var dm = load("res://scripts/cybershoke.gd")
	var calendar = load("res://scripts/career_calendar.gd")
	var c: Dictionary = load("res://scripts/game_data.gd").fresh_career()
	c.merge({"day":17,"calendar":{"minute":615},"_calendar_checkpoint_inflight":true,"population_schema_v4":true,"catalog_media_removed_v1":true,"npc_generations":{"newcomers":0,"retired":{}},"skin_market":{"npc":{}}},true)
	for i in range(1200):
		var id := "npc_%04d"%i
		c["faceit_players"].append({"id":id,"name":id,"population_slot":i,"elo":1600,"skill":65.0,"matches":10,"preferred_role":"RIFLER","npc_category":"GRINDER","development":{"age":23,"attributes":{"reaction":65.0,"spray":65.0}}})
	var expected: Dictionary={}
	for mode in ["batch","idle","serial","serial_idle"]:
		OS.set_environment("NR_ENABLE_PARALLEL_DM","0" if mode.begins_with("serial") else "1")
		var result: Dictionary=await _measure(dm,calendar,c.duplicate(true),mode)
		if result.is_empty():
			quit(1)
			return
		# The two original routes use slightly different floating point
		# accumulation. Compare the full result within each route.
		if not mode.ends_with("idle"):
			expected=result
		elif expected!=result:
			push_error("DM state differs for "+mode)
			quit(1)
			return
	print("MAX_DM PASS")
	quit()

func _measure(dm,calendar,c: Dictionary,mode: String) -> Dictionary:
	var dispatch = calendar.DispatchIndex.new()
	dispatch.idle_dm=mode.ends_with("idle")
	var start := 16*1440+615
	dm.sync(c,start,[],true,dispatch)
	dm.set_dm_route_measurement(true)
	var elapsed:=0
	var peak:=0
	for i in range(60):
		var at := start+i*3
		var t := Time.get_ticks_usec()
		await dm.advance_cooperative(c,at,3,[],self,dispatch)
		c["calendar"]["minute"]+=3
		var dt:=Time.get_ticks_usec()-t
		elapsed+=dt
		peak=maxi(peak,dt)
	var metrics: Dictionary=dm.dm_route_metrics()
	print("RESULT ",mode," us=",elapsed," peak=",peak," ",metrics," hash=",hash(c))
	dm.set_dm_route_measurement(false)
	if mode=="idle" and load("res://scripts/compute_scheduler.gd").capacity()>=2:
		if metrics.get("idle_waves",0)!=12 or metrics.get("script_pool_worker_jobs",0)!=36:
			push_error("Expected three independent CPU jobs per roster window")
			return {}
	if mode.begins_with("serial") and metrics.get("script_serial_jobs",0)!=36:
		push_error("Unexpected serial fallback job count")
		return {}
	return c

class ClockUI extends Control:
	var startup_complete := true
	var career := {"day":1}
	var closing_career := false
	var _close_save_failed := false
	var clock_speed := 0.0
	var clock_running := true
	var match_busy := false
	var activity_busy := false
	var planner_running := false
	var close_requested := false
	var _player_boundary_pending := false
	var role_choice_window: Control
	var _ordinary_eager_paint_opt_in := false
	var clock_controls = self
	var active_page := ""
	var last := -1

	func refresh_global_time_status(minute: int,_a: bool,_b: bool,_day: int) -> void:
		last=minute

func _check_paint() -> bool:
	var ui:=ClockUI.new()
	root.add_child(ui)
	var clock=load("res://scripts/clock/idle.gd").new(ui)
	var original:=RenderingServer.render_loop_enabled
	clock._minute_shown=660
	clock._minute_committed=663
	RenderingServer.render_loop_enabled=false
	clock.paint(0.0)
	var ok: bool=ui.last==-1 and clock._minute_shown==660
	RenderingServer.render_loop_enabled=true
	for i in range(5): clock.paint(0.0)
	ok=ok and ui.last==663 and clock._minute_shown==663
	RenderingServer.render_loop_enabled=original
	clock.free()
	ui.free()
	return ok
