extends Node

const MorningSkipSpeed = preload("res://scripts/morning_skip_speed.gd")
const DynamicCareer = preload("res://scripts/dynamic_career.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const MORNING_CANCEL_WINDOW_MS := 250

var ui: Control


func _init(scene: Control) -> void:
	ui = scene


func morning_wait_seconds(speed: float, elapsed_usec: int) -> float:
	return MorningSkipSpeed.wait_seconds(speed,ui.match_pacing_scale,elapsed_usec)


func morning_trace_mark() -> int:
	return Time.get_ticks_usec() if not ui._morning_ui_trace.is_empty() else 0


func morning_trace_phase(phase: String, started: int) -> void:
	if started==0: return
	var parts: Dictionary = ui._morning_ui_trace["phase_us"]
	parts[phase]=int(parts.get(phase,0))+Time.get_ticks_usec()-started


func morning_trace_finish(outcome: String) -> void:
	if ui._morning_ui_trace.is_empty(): return
	ui._morning_ui_trace["outcome"]=outcome
	# The existing "speed" field is the entry selection; controls can change
	# it in flight. Record the terminal selection without mislabeling a run.
	ui._morning_ui_trace["end_speed"]=MorningSkipSpeed.caption(ui.morning_speed)
	ui._morning_ui_trace["elapsed_us"]=Time.get_ticks_usec()-int(ui._morning_ui_trace["started_us"])
	ui._morning_ui_trace["ready"]=not ui._morning_requested and not ui.activity_busy
	if ui._morning_ui_trace.has("from_stamp"):
		ui._morning_ui_trace["end_stamp"]=ui._live_page_stamp()
	ui._morning_ui_trace.erase("started_us")
	print("MORNING_UI_TRACE "+JSON.stringify(ui._morning_ui_trace))
	ui._morning_ui_trace.clear()


func morning_segment_committed(stamp: int) -> void:
	# Called after a settled segment; the enclosing slice can return the
	# same absolute stamp again. Keep the final clock strictly monotonic.
	if ui.morning_start_stamp<0 or stamp<=ui.morning_committed_stamp: return
	ui.morning_committed_stamp=stamp
	ui.morning_motion.observe(stamp,Time.get_ticks_usec())
	if not ui._morning_ui_trace.is_empty():
		ui._morning_ui_trace["commits"]=int(ui._morning_ui_trace["commits"])+1


func animate_morning_clock(delta: float) -> void:
	if ui.morning_start_stamp<0 or morning_stop_requested(): return
	ui.morning_display_stamp=ui.morning_motion.toward_arrival(ui.morning_display_stamp,ui.morning_committed_stamp,delta,ui.morning_speed,ui.morning_target_stamp)
	draw_morning_clock()


func morning_visible_stamp() -> int:
	return clampi(floori(ui.morning_display_stamp),ui.morning_start_stamp,ui.morning_committed_stamp)


func draw_morning_clock(force: bool = false, terminal: bool = false) -> void:
	if ui.morning_start_stamp<0: return
	var shown := morning_visible_stamp()
	if not force and shown==ui.morning_last_drawn: return
	if not ui._morning_ui_trace.is_empty() and shown!=ui.morning_last_drawn:
		var jump: int = shown-maxi(ui.morning_start_stamp,ui.morning_last_drawn)
		ui._morning_ui_trace["paints"]=int(ui._morning_ui_trace["paints"])+1
		var field := "terminal_snap_minutes" if terminal else "max_running_jump"
		ui._morning_ui_trace[field]=maxi(int(ui._morning_ui_trace[field]),jump)
		if not terminal and jump>MorningSkipSpeed.MAX_VISIBLE_STEP:
			ui._morning_ui_trace["saturated_paints"]=int(ui._morning_ui_trace["saturated_paints"])+1
		if posmod(shown,1440)==0:
			ui._morning_ui_trace["midnights_drawn"]=int(ui._morning_ui_trace["midnights_drawn"])+1
		if is_instance_valid(ui.calendar_status_label) and not ui.calendar_status_label.is_visible_in_tree():
			ui._morning_ui_trace["hidden_today_draws_avoided"]=int(ui._morning_ui_trace["hidden_today_draws_avoided"])+1
		if shown==ui.morning_target_stamp and int(ui._morning_ui_trace["exact_target_us"])<0:
			ui._morning_ui_trace["exact_target_us"]=Time.get_ticks_usec()-int(ui._morning_ui_trace["started_us"])
	ui.morning_last_drawn=shown
	# A committed clock reading is not yet a ready UI: social settlement,
	# sleep credit and profile validation still have to complete. Keep the
	# percentage below 100 until the existing ready path clears the status.
	ui.activity_progress=clampi(roundi(100.0*(shown-ui.morning_start_stamp)/maxi(1,ui.morning_target_stamp-ui.morning_start_stamp)),0,99)
	var day := floori(float(shown)/1440.0)+1
	var minute := posmod(shown,1440)
	ui.clock_controls.refresh_global_time_status(minute,false,minute>=Calendar.NIGHT or minute<Calendar.MORNING,day)
	draw_morning_today_clock(shown)


func draw_morning_today_clock(shown: int) -> void:
	if not is_instance_valid(ui.calendar_status_label) or not ui.calendar_status_label.is_visible_in_tree():
		return
	var day := floori(float(shown)/1440.0)+1
	var minute := posmod(shown,1440)
	var caption: String = ui.clock_controls.clock_display_date(day)+"  ·  "+Calendar.clock_text(minute)
	if ui.calendar_status_label.text!=caption: ui.calendar_status_label.text=caption
	ui._calendar_dashboard_time_rail(minute)
	if is_instance_valid(ui.calendar_progress_label):
		var progress: String = ui.clock_controls.time_activity_caption()+"  ·  %d%%"%ui.activity_progress
		if ui.calendar_progress_label.text!=progress: ui.calendar_progress_label.text=progress


func morning_stop_requested() -> bool:
	return ui._morning_cancel or ui.close_requested or ui.closing_career


func cancel_morning_skip() -> void:
	if not ui._morning_requested or morning_stop_requested(): return
	ui._morning_cancel=true
	# Freeze the current visible minute while the real step safely finishes.
	# The existing terminal write presents the final actually settled time.
	ui.clock_playback.clock_control_feedback()


func release_morning_skip() -> void:
	ui._morning_requested=false
	ui._morning_cancel=false
	ui.morning_start_stamp=-1
	# Ignore a queued double click as the original button reappears.
	ui._morning_rearm_at=Time.get_ticks_msec()+350


func sleep_until_morning() -> void:
	if ui._morning_requested or ui._player_boundary_pending or Time.get_ticks_msec()<ui._morning_rearm_at: return
	if not ui.startup_complete or ui.match_busy or ui.activity_busy or ui.planner_running or morning_stop_requested() or ui._close_save_failed or ui.career.is_empty(): return
	if OS.get_environment("NR_MORNING_UI_TRACE")=="1":
		ui._morning_ui_trace={"started_us":Time.get_ticks_usec(),"phase_us":{},"speed":MorningSkipSpeed.caption(ui.morning_speed),
			"commits":0,"paints":0,"max_running_jump":0,"saturated_paints":0,"terminal_snap_minutes":0,"midnights_drawn":0,
			"hidden_today_draws_avoided":0,"deferred_month_mounts":0,"exact_target_us":-1}
	var trace_at := morning_trace_mark()
	ui._morning_requested=true
	ui.clock_running=false
	ui.clock_accumulator=0.0
	ui._refresh_time_controls()
	if not await ui._await_player_boundary() or morning_stop_requested():
		release_morning_skip()
		ui._refresh_time_controls()
		morning_trace_finish("before_arm")
		return
	if ui.aim_cups.booking_prompt(Calendar.minutes_to_morning(ui.career),Callable(ui,"_calendar_sleep")):
		release_morning_skip()
		ui._refresh_time_controls()
		morning_trace_finish("booking_prompt")
		return
	morning_trace_phase("admission",trace_at)
	ui.activity_return_page = ui.active_page
	var minutes := Calendar.minutes_to_morning(ui.career)
	ui.activity_busy = true
	ui.activity_name = "END DAY / SLEEP"
	ui.activity_progress = 0
	ui.morning_start_stamp=ui._live_page_stamp()
	ui.morning_target_stamp=ui.morning_start_stamp+minutes
	if not ui._morning_ui_trace.is_empty():
		ui._morning_ui_trace["from_stamp"]=ui.morning_start_stamp
		ui._morning_ui_trace["target_stamp"]=ui.morning_target_stamp
	ui.morning_committed_stamp=ui.morning_start_stamp
	ui.morning_display_stamp=float(ui.morning_start_stamp)
	ui.morning_motion=MorningSkipSpeed.new()
	ui.morning_last_drawn=-1
	ui._refresh_time_controls()
	# A brief, cancellable window before leaving the party or changing pages.
	# MAX still adds no per-step pacing delay.
	var arm_at := Time.get_ticks_msec()+MORNING_CANCEL_WINDOW_MS
	trace_at=morning_trace_mark()
	while not morning_stop_requested() and Time.get_ticks_msec()<arm_at:
		await ui.get_tree().process_frame
	morning_trace_phase("cancel_window",trace_at)
	if morning_stop_requested():
		release_morning_skip()
		ui.activity_busy=false
		ui.activity_name=""
		ui.activity_return_page=""
		ui._refresh_clock(false)
		morning_trace_finish("cancel_before_advance")
		return
	trace_at=morning_trace_mark()
	ui._leave_party_for_sleep()
	ui._show_page(ui.active_page if ui.faceit_workspace else "CALENDAR")
	morning_trace_phase("open_view",trace_at)
	var remaining := minutes
	var sleep_start := ""
	var slept_minutes := 0
	var stop := Callable(ui,"_morning_stop_requested")
	while remaining > 0 and not morning_stop_requested():
		var step_started := Time.get_ticks_usec()
		var frame_started := Engine.get_process_frames()
		var minute := int(Calendar.state(ui.career)["minute"])
		var sleeping := minute >= Calendar.NIGHT or minute < Calendar.MORNING
		if sleeping and sleep_start.is_empty():
			sleep_start = Calendar.stamp(ui.career)
		var step := mini(60, remaining)
		if not sleeping:
			step = mini(step, Calendar.NIGHT - minute)
		var before: int = ui._live_page_stamp()
		# Keep every NPC, match, training and event tick; only avoid rebuilding
		# unrelated UI panels while the player is waiting for the next morning.
		# At MAX, share the live frame budget with nested calendar jobs. A
		# round that already yielded must not pay for the previous frame again.
		var skip_max: bool = ui.morning_speed==MorningSkipSpeed.MAXIMUM
		trace_at=morning_trace_mark()
		await ui._advance_clock(step,sleeping,[],true,false,Callable(ui,"_morning_segment_committed"),stop,skip_max)
		morning_trace_phase("calendar_and_social_wait",trace_at)
		var after: int = ui._live_page_stamp()
		var elapsed := after - before
		if elapsed<=0: break
		if sleeping:
			slept_minutes += elapsed
		remaining -= elapsed
		morning_segment_committed(after)
		# Refresh other panels after settlement, not another clock frame
		# that repeats the same visible minute.
		trace_at=morning_trace_mark()
		ui._refresh_sleep_progress_ui()
		morning_trace_phase("refresh_view",trace_at)
		if remaining > 0 and not morning_stop_requested():
			# Simulation work counts toward pacing instead of paying a fixed
			# delay on top of it. Never skip or enlarge a simulation step.
			trace_at=morning_trace_mark()
			var wait_seconds := morning_wait_seconds(ui.morning_speed,Time.get_ticks_usec()-step_started)
			if wait_seconds > 0.0:
				await ui.get_tree().create_timer(wait_seconds).timeout
			elif Engine.get_process_frames()==frame_started:
				# Fast slices still yield once; expensive slices already yielded.
				await ui.get_tree().process_frame
			morning_trace_phase("pacing_wait",trace_at)
	trace_at=morning_trace_mark()
	var outcome := "cancel_after_advance" if morning_stop_requested() else ("complete" if remaining<=0 else "no_progress")
	# Snap only the presentation to the final, actually committed timestamp.
	ui.morning_display_stamp=float(ui.morning_committed_stamp)
	draw_morning_clock(true,true)
	release_morning_skip()
	# A daytime stop is not a nap. Award only the fully settled night minutes.
	if slept_minutes > 0:
		Calendar.complete_sleep(ui.career, slept_minutes)
		if slept_minutes >= Calendar.MIN_SLEEP_MINUTES:
			DynamicCareer.activity(ui.career, "SLEEP")
		Calendar.record(ui.career, "SLEEP", sleep_start, "%d min" % slept_minutes)
	ui._finish_activity()
	morning_trace_phase("finalize_and_restore_view",trace_at)
	morning_trace_finish(outcome)
