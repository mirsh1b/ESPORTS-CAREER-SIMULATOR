extends Node

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _timed_activity(kind: String, minutes: int, pacing_speed: int = 1, rest: State.Calendar.ManualRest = null) -> void:
	scene.activity_return_page = scene.active_page
	scene.clock_running = false
	scene.clock_accumulator = 0.0
	scene.activity_busy = true
	scene.activity_name = kind
	scene.activity_progress = 0
	# Only a brief ordinary rest can coexist with a party. Each NPC still
	# has their own patience and may leave before the player finishes.
	if kind!="REST" or minutes>30: scene._leave_party_for_activity()
	if not (kind=="AIM_DUEL" and scene.active_page=="AIM" and scene.aim_tab=="CUPS" and State.Views.AimUI.refresh_cups(scene)):
		scene._show_page(scene.active_page if scene.faceit_workspace else ("AIM" if kind == "AIM_DUEL" and scene.active_page == "AIM" else "CALENDAR"))
	var remaining := minutes
	while remaining > 0:
		if pacing_speed > 0:
			await scene.get_tree().create_timer(0.35 * maxf(0.05, scene.match_pacing_scale) / float(pacing_speed)).timeout
		else:
			await scene.get_tree().process_frame
		var step := mini(30, remaining)
		# MAX rest can use the same transaction-local roster and frame clock
		# as the morning skip. Keep every 30-minute social settlement.
		await scene._advance_clock(step,true,[],true,true,Callable(),Callable(),pacing_speed==0,rest)
		if rest!=null and rest.done: break
		remaining -= step
		scene.activity_progress = roundi(100.0 * float(minutes - remaining) / maxf(1.0, minutes))
		scene._refresh_clock()

func _finish_activity() -> void:
	var had_aim_live := not scene.aim_live_session.is_empty()
	scene.activity_busy = false
	scene.activity_name = ""
	scene.activity_progress = 0
	if had_aim_live:
		scene.aim_live_session.clear()
	var valid := SaveManager.stage_career(scene.career)
	var destination := scene.activity_return_page if scene.active_page == "CALENDAR" and not scene.activity_return_page.is_empty() else scene.active_page
	scene.activity_return_page = ""
	if had_aim_live or destination!="AIM" or not is_instance_valid(State.Views.AimUI.cup_host(scene)):
		scene._show_page(destination)
	else:
		# The existing host is refreshed by _refresh_clock below. Do not
		# compute the same cup projection twice at the settled timestamp.
		scene._refresh_clock()
	if not valid:
		scene.page_container.add_child(scene._label("Не удалось подтвердить состояние карьеры после активности.", 13, State.RED, true))

func _can_start_rest() -> bool:
	return scene.startup_complete and not scene.career.is_empty() and not scene.match_busy and not scene.activity_busy and not scene.planner_running and not scene.room_open and not scene.close_requested and not scene.closing_career and not is_instance_valid(scene.role_choice_window) and not State.RoleChoice.needs_choice(scene.career)

func _calendar_rest() -> void:
	State.RestDialog.open(scene)

func _calendar_rest_for(minutes: int, speed: int = 0, nap: bool = false) -> void:
	if not await scene._await_player_boundary(): return
	if scene.clock_step_active:
		if not await scene.clock_idle.await_idle_clock_boundary(): return
	if not _can_start_rest() or not speed in State.REST_SPEEDS or minutes<15 or minutes>240 or not State.Calendar.begin(scene.career, "REST"):
		return
	var start := State.Calendar.stamp(scene.career)
	scene.rest_speed = speed
	var rest:=State.Calendar.ManualRest.new(scene.career,_credit_rest.bind(start,nap))
	await _timed_activity("SLEEP" if nap else "REST", minutes, scene.rest_speed,rest)
	rest.finish(scene.career)
	_finish_activity()
	# AIM owns its own clock. Start only after the calendar writer has exited.
	if rest.play_aim:
		scene.aim_tab="CUPS"
		scene._show_page("AIM")
		await scene._aim_play(true)

func _credit_rest(minutes: int,start: String,nap: bool) -> void:
	if nap:
		State.Calendar.complete_sleep(scene.career,minutes,true)
		State.DynamicCareer.activity(scene.career,"SLEEP")
		State.Calendar.record(scene.career,"SLEEP",start,"%d мин"%minutes)
		return
	for hour in range(floori(float(minutes)/60.0)):
		State.Calendar.complete_rest(scene.career)
		State.DynamicCareer.activity(scene.career, "REST")
	var remainder := minutes%60
	if remainder>0: State.Calendar.complete_rest(scene.career,remainder)
	State.Calendar.record(scene.career, "REST", start)

func _morning_segment_committed(stamp: int) -> void:
	scene.clock_morning.morning_segment_committed(stamp)

func _morning_stop_requested() -> bool:
	return scene.clock_morning.morning_stop_requested()

# Forced sleep keeps the apartment mounted. No planner, morning cutoff or nap dialog.
func blackout_sleep() -> void:
	const Orders=preload("res://scripts/delivery/orders.gd")
	scene.activity_busy=true
	scene.activity_name="SLEEP"
	scene._leave_party_for_sleep()
	var start:=State.Calendar.stamp(scene.career)
	await scene._advance_clock(Orders.BLACKOUT_MINUTES,true,[],true,false,Callable(),Callable(),true)
	State.Calendar.complete_sleep(scene.career,Orders.BLACKOUT_MINUTES)
	State.DynamicCareer.activity(scene.career,"SLEEP")
	State.Calendar.record(scene.career,"SLEEP",start,"Потеря сознания · 8 ч")
	scene.activity_busy=false
	scene.activity_name=""
	scene._refresh_clock()
	SaveManager.stage_career(scene.career)

func _calendar_sleep() -> void:
	await scene.clock_morning.sleep_until_morning()
