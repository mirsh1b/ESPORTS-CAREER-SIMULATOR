extends RefCounted

const ClockRates = preload("res://scripts/clock/rates.gd")
const DM = preload("res://scripts/cybershoke.gd")

var ui: Control


func _init(scene: Control) -> void:
	ui = scene


func can_set_morning_speed() -> bool:
	return ui.startup_complete and not ui.match_busy and not ui.planner_running and not ui._morning_stop_requested() and (not ui.activity_busy or ui.activity_name == "END DAY / SLEEP")


func set_morning_speed(speed: float) -> void:
	if not can_set_morning_speed() or not speed in ClockRates.MORNING_SPEEDS:
		ui._refresh_time_controls()
		return
	ui.morning_speed = speed
	clock_control_feedback()


func normalize_ordinary_clock() -> float:
	var speed:=ClockRates.ordinary(ui.clock_speed)
	if speed!=ui.clock_speed:
		ui.clock_speed=speed
		ui.clock_accumulator=0.0
	return speed


func set_clock_speed(speed: float,dm_only: bool = false) -> void:
	# A stale arena input must never change non-DM clock settings.
	if dm_only and not ui.clock_controls.dm_clock_active():
		ui._refresh_time_controls()
		return
	if ui.clock_controls.dm_clock_active():
		if ui._dm_clock_available() and ui.clock_controls.dm_speed_supported(speed):
			ui.dm_session.set_speed(speed)
			clock_control_feedback()
		else:
			ui._refresh_time_controls()
		return
	if not ui.startup_complete or ui.closing_career or ui.close_requested or ui.activity_busy or ui.planner_running:
		ui._refresh_time_controls()
		return
	if ui._playing_room():
		# The top clock historically exposed only 1/2/4/8 here. The
		# room's own half-speed control still goes directly to its setter.
		if speed==0.5: ui._refresh_time_controls()
		else: ui._set_room_speed(speed)
		return
	if ui.match_busy and (not ui.pending_lobby.is_empty() or ui.room_open or ui.queue_cancel_pending):
		ui._refresh_time_controls()
		return
	var current:=normalize_ordinary_clock()
	if speed!=ClockRates.ordinary(speed):
		# A removed/stale button cannot override a valid current choice.
		ui._refresh_time_controls()
		return
	if current!=speed:
		ui.clock_speed = speed
		ui.clock_accumulator = 0.0
	clock_control_feedback()
	if ui.match_busy:
		ui._refresh_search_console()


func clock_input_recent() -> bool:
	return Engine.get_process_frames()<=ui.clock_input_frame


# Input path: only update small controls. No population scans, page rebuild,
# save snapshots or world mutation from a pause/speed click.
func clock_control_feedback() -> void:
	ui.clock_input_frame=Engine.get_process_frames()+1
	ui._refresh_time_controls()
	if ui.clock_controls.dm_clock_active() and ui.active_page=="CYBERSHOKE" and is_instance_valid(ui.page_container):
		var dm_view: Node = ui.page_container.get_node_or_null("DMObservation")
		if is_instance_valid(dm_view) and dm_view.has_method("refresh_roster_speed"):
			dm_view.call("refresh_roster_speed")
	if is_instance_valid(ui.calendar_progress_label):
		var caption: String = ui.clock_controls.time_activity_caption() + "  ·  %d%%" % ui.activity_progress if ui.activity_busy else (ui.clock_controls.faceit_busy_status() if ui.match_busy else ui._t("TIME RUNNING" if ui.clock_running else "TIME PAUSED"))
		if ui.calendar_progress_label.text!=caption: ui.calendar_progress_label.text=caption


func pause_clock(_save: bool = true, user_input: bool = false) -> void:
	if ui.has_meta("party_waiting"): ui.remove_meta("party_waiting")
	ui.clock_running = false
	ui.clock_accumulator = 0.0
	if user_input:
		clock_control_feedback()
	else:
		ui._refresh_clock()


func toggle_clock() -> void:
	if ui.clock_controls.dm_clock_active():
		if ui._dm_clock_available():
			ui.dm_session.capture_elapsed()
			ui.dm_paused = not ui.dm_paused
			clock_control_feedback()
		return
	if ui.planner_running:
		ui._cancel_calendar_simulation()
		return
	if not ui.startup_complete or ui.activity_busy or ui.closing_career or ui.close_requested:
		return
	if ui._playing_room():
		if not ui.room_quick_sim:
			ui._toggle_room_pause()
		return
	if ui.match_busy:
		return
	if ui.clock_running:
		ui._pause_clock(true,true)
		return
	ui.clock_running = true
	ui.clock_accumulator = 0.0
	clock_control_feedback()
