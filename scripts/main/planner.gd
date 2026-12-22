extends Node

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

# Old button callbacks must not edit a date that has elapsed or a date
# outside the current month, even if a scene was rebuilt during a click.
func _planner_date_editable(day: int) -> bool:
	if scene.career.is_empty() or scene.match_busy or scene.activity_busy or scene.planner_running or not State.Planner.has_coach(scene.career):
		return false
	var today := int(scene.career["day"])
	return day>=today and day<=State.Calendar.Dates.month_bounds(today).y

func _remember_planner_draft(day: int, plan: Dictionary) -> void:
	if _planner_date_editable(day):
		var cleaned := State.Planner.clean_plan(plan)
		if cleaned == State.Planner.clean_plan(State.Planner.plan(scene.career,day)):
			scene.planner_drafts.erase(str(day))
		else:
			scene.planner_drafts[str(day)] = cleaned
		scene.set_meta("calendar_month_dirty",true)
		scene._pause_clock(false)

func _select_planner_day(day: int) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running:
		return
	scene.section_preferences["CALENDAR"]="PLAN"
	scene.planner_day = clampi(day,int(scene.career["day"]),State.Calendar.Dates.month_bounds(int(scene.career["day"])).y)
	scene.calendar_week_offset = 0
	var focused := scene.get_viewport().gui_get_focus_owner()
	var focus_key := str(focused.name) if is_instance_valid(focused) else ""
	scene._show_page("CALENDAR")
	scene.page_scroll.scroll_vertical=0
	if not focus_key.is_empty():
		var target: Button
		if focus_key in ["PlannerPreviousDay","PlannerNextDay","PlannerToday"]:
			target=scene.page_container.find_child(focus_key,true,false) as Button
		if not is_instance_valid(target) or target.disabled:
			target=scene.page_container.find_child("PlannerDay%d"%scene.planner_day,true,false) as Button
		if is_instance_valid(target): target.grab_focus.call_deferred()

func _save_planner_plan(day: int, plan: Dictionary, weekly: bool) -> void:
	if not _planner_date_editable(day):
		return
	scene._pause_clock(false)
	State.Planner.set_plan(scene.career,day,plan,weekly)
	scene.planner_drafts.erase(str(day))
	var saved := SaveManager.stage_career(scene.career)
	scene._show_page("CALENDAR")
	if not saved:
		scene.page_container.add_child(scene._label("Не удалось сохранить прогресс. Он пока только в памяти.",13,State.RED,true))

func _clear_planner_day(day: int) -> void:
	if not _planner_date_editable(day):
		return
	scene._pause_clock(false)
	State.Planner.clear_date(scene.career,day)
	scene.planner_drafts.erase(str(day))
	var saved := SaveManager.stage_career(scene.career)
	scene._show_page("CALENDAR")
	if not saved:
		scene.page_container.add_child(scene._label("Не удалось сохранить прогресс. Он пока только в памяти.",13,State.RED,true))

# Open the actual shop, not the last restored DM tab. No charge or renewal.
func _open_planner_coach() -> void:
	if scene.active_page!="CALENDAR" or scene.career.is_empty() or scene.activity_busy or scene.match_busy or scene.planner_running or scene.room_open: return
	if is_instance_valid(scene.browser_shell): scene.browser_shell.remember_faceit_view()
	scene._dm_tab("COACH")

func _set_planner_days(value: int) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running or not State.Planner.has_coach(scene.career):
		return
	scene.planner_days = clampi(value,0,State.Planner.MAX_DAYS)
	scene.clock_running = false
	scene.clock_accumulator = 0.0
	scene._refresh_clock()

func _planner_duration(seconds: float) -> String:
	var total := maxi(0, ceili(seconds))
	if total >= 3600:
		return "%d:%02d:%02d" % [floori(float(total)/3600.0), floori(float(total%3600)/60.0), total%60]
	return "%d:%02d" % [floori(float(total)/60.0), total%60]

func _planner_settled_observer() -> Callable:
	return Callable(scene,"_planner_show_committed_step").bind(scene.planner_display_epoch) if scene.planner_running else Callable()

func _planner_elapsed_minutes() -> int:
	var start := (scene.planner_start_day-1)*1440+scene.planner_start_minute
	return maxi(0,scene.planner_committed_stamp-start)

func _planner_goal_minutes() -> int:
	return maxi(1,(scene.planner_target_day-scene.planner_start_day)*1440-scene.planner_start_minute)

func _planner_show_committed_step(stamp: int, epoch: int) -> void:
	# Presentation only. Calendar owns commits and saving; a cancelled or
	# replaced run's callbacks must never repaint the next plan.
	if not scene.planner_running or epoch!=scene.planner_display_epoch or stamp<=scene.planner_committed_stamp: return
	scene.planner_committed_stamp=stamp
	scene.activity_progress=mini(99,floori(100.0*float(_planner_elapsed_minutes())/float(_planner_goal_minutes())))
	if scene.active_page!="CALENDAR" or not is_instance_valid(scene.page_container) or scene.page_container.is_queued_for_deletion(): return
	var now := Time.get_ticks_msec()
	if scene.planner_display_last_ms>=0 and now-scene.planner_display_last_ms<State.PLANNER_DISPLAY_INTERVAL_MS: return
	scene.planner_display_last_ms=now
	_refresh_planner_estimate()
	_refresh_planner_running_status(scene.page_container.find_child("CalendarSimulationStatus",true,false) as Label)
	if is_instance_valid(scene.calendar_status_label) and not scene.calendar_status_label.is_queued_for_deletion():
		scene.clock_idle.display_calendar_minute(stamp)
	if is_instance_valid(scene.calendar_progress_label) and not scene.calendar_progress_label.is_queued_for_deletion():
		scene.calendar_progress_label.text=scene.clock_controls.time_activity_caption()+"  ·  %d%%"%scene.activity_progress
	if is_instance_valid(scene.global_clock_status) and not scene.global_clock_status.is_queued_for_deletion():
		var minute := posmod(stamp,1440)
		scene.clock_controls.refresh_global_time_status(minute,false,minute>=State.Calendar.NIGHT or minute<State.Calendar.MORNING,floori(float(stamp)/1440.0)+1)

func _refresh_planner_running_status(status: Label) -> void:
	if not is_instance_valid(status) or status.is_queued_for_deletion() or scene.planner_committed_stamp<0: return
	var day := floori(float(scene.planner_committed_stamp)/1440.0)+1
	var target := scene.planner_target_day-scene.planner_start_day
	var done := clampi(day-scene.planner_start_day,0,target)
	var stamp := State.Calendar.date_text(day)+"  "+State.Calendar.clock_text(posmod(scene.planner_committed_stamp,1440))
	var ru := scene.ui_language=="ru"
	var message := ("%d / %d дней · %s" if ru else "%d / %d days · %s") % [done,target,stamp]
	var wallet: Variant = scene.career.get("pro_career")
	if wallet is Dictionary and State.Planner.Coach.tier(wallet,scene.planner_committed_stamp)==0:
		message += " · " + ("Срок тренера истёк. Завершаем шаг." if ru else "Coach access expired. Finishing the step.")
	elif scene.planner_cancel:
		message += " · " + ("Остановка…" if ru else "Stopping…")
	elif not scene.planner_step_name.is_empty():
		message += " · " + scene._t(scene.planner_step_name)
	if status.text!=message: status.text=message

func _refresh_planner_estimate() -> void:
	if not is_instance_valid(scene.page_container) or scene.page_container.is_queued_for_deletion(): return
	var panel := scene.page_container.find_child("CalendarSimulationMetrics",true,false) as Control
	if not is_instance_valid(panel) or panel.is_queued_for_deletion(): return
	panel.visible = scene.planner_running or scene.planner_days>0
	var ru := scene.ui_language=="ru"
	var remaining := float(scene.planner_days)
	var rate := scene.planner_seconds_per_day
	var fraction := 0.0
	var completed := 0
	var target := scene.planner_days
	if scene.planner_running:
		var advanced := _planner_elapsed_minutes()
		var total := _planner_goal_minutes()
		remaining = float(maxi(0,total-advanced))/1440.0
		fraction = minf(float(advanced)/float(total),0.99)
		target = scene.planner_target_day-scene.planner_start_day
		completed = clampi(floori(float(scene.planner_committed_stamp)/1440.0)+1-scene.planner_start_day,0,target)
		if advanced>=60 and scene.planner_started_usec>0 and scene.planner_step_name!="SAVE" and not scene.planner_cancel:
			rate = float(Time.get_ticks_usec()-scene.planner_started_usec)*1440.0/(1000000.0*float(advanced))
			scene.planner_seconds_per_day = rate
	var eta := panel.find_child("CalendarETAValue",true,false) as Label
	var pace := panel.find_child("CalendarPaceValue",true,false) as Label
	var count := panel.find_child("CalendarDaysValue",true,false) as Label
	var detail := panel.find_child("CalendarETADetail",true,false) as Label
	var progress := panel.find_child("CalendarSimulationProgress",true,false) as ProgressBar
	if is_instance_valid(count): count.text = "%d / %d" % [completed,target]
	if is_instance_valid(eta): eta.text = _planner_duration(rate*remaining) if rate>0.0 and remaining>0.0 and not (scene.planner_running and scene.planner_cancel) else "—"
	if is_instance_valid(pace): pace.text = _planner_duration(rate) if rate>0.0 else "—"
	if is_instance_valid(progress): progress.value = fraction*100.0
	if is_instance_valid(detail):
		if scene.planner_running and scene.planner_cancel:
			detail.text = "Остановка запрошена · завершаем безопасный шаг…" if ru else "Stop requested · settling the current step…"
		elif scene.planner_running and remaining<=0.0:
			detail.text = "Завершаем текущий шаг…" if ru else "Settling the current step…"
		elif rate<=0.0:
			detail.text = "Оценка появится после первого игрового часа." if ru else "Estimate available after the first simulated hour."
		else:
			detail.text = "По фактической скорости · нагрузка NPC может менять прогноз" if ru else "Measured speed · NPC workload may change the estimate"

func _refresh_planner_controls() -> void:
	if scene.active_page != "CALENDAR" or not is_instance_valid(scene.page_container) or scene.page_container.is_queued_for_deletion():
		return
	var status := scene.page_container.find_child("CalendarSimulationStatus",true,false) as Label
	var licensed := State.Planner.has_coach(scene.career)
	if not licensed and not scene.planner_running and not is_instance_valid(status): return
	var pending := State.PlannerUI.pending_day(scene)
	_refresh_planner_estimate()
	var start := scene.page_container.find_child("CalendarStartSimulation",true,false) as Button
	var stop := scene.page_container.find_child("CalendarStopSimulation",true,false) as Button
	var day := int(scene.career.get("day",1))
	var ru := scene.ui_language == "ru"
	if is_instance_valid(status):
		if scene.planner_running:
			_refresh_planner_running_status(status)
		elif not licensed:
			status.text="Необходим тренер CYBERSHOKE."
		elif pending>0:
			status.text="Сохрани или сбрось изменения за %s."%State.Calendar.date_text(pending)
		elif scene.planner_days*1440-int(State.Calendar.state(scene.career)["minute"])>State.Planner.coach_minutes(scene.career):
			status.text="Когда доступ истечёт, новые занятия не начнутся."
		elif scene.planner_days > 0:
			status.text = ("%s → %s · Ожидание запуска" if ru else "%s → %s · Waiting to start") % [State.Calendar.display_date(day,scene.ui_language),State.Calendar.display_date(day+scene.planner_days,scene.ui_language)]
		else:
			status.text = "Выбери количество дней. Время на паузе." if ru and not scene.clock_running else ("Choose days. Time is paused." if not ru and not scene.clock_running else ("Выбери дни или поставь часы на паузу." if ru else "Choose days or pause the clock."))
	if is_instance_valid(start):
		start.disabled = not licensed or not scene.startup_complete or scene.activity_busy or scene.match_busy or scene.planner_running or scene.planner_days<=0 or pending>0
		var start_reason: String = scene._t("Career is still loading.") if not scene.startup_complete else scene._t("Finish the current activity first.") if scene.activity_busy or scene.match_busy else scene._t("Simulation is already running.") if scene.planner_running else scene._t("Choose the number of days to simulate.")
		if pending>0: start_reason="Есть несохранённый план за %s."%State.Calendar.date_text(pending)
		State.InterfaceUI.set_button_hint(start,start_reason if licensed else "Необходим тренер CYBERSHOKE.")
	if is_instance_valid(stop):
		stop.disabled = not scene.planner_running or scene.planner_cancel
		State.InterfaceUI.set_button_hint(stop,("Остановка запрошена." if ru else "Stop requested.") if scene.planner_cancel else scene._t("No simulation is running."))

func _request_planner_site(site: String) -> void:
	if scene.planner_running:
		scene.planner_pending_site = site
		scene.planner_pending_page = ""
		_cancel_calendar_simulation()

func _cancel_calendar_simulation() -> void:
	if scene.planner_running:
		scene.planner_cancel = true
		_refresh_planner_controls()
		scene._refresh_time_controls()

func _simulate_calendar_days() -> void:
	if not State.Planner.has_coach(scene.career): return
	if not await scene._await_player_boundary(): return
	if scene.clock_step_active:
		if not await scene.clock_idle.await_idle_clock_boundary(): return
	if scene.active_page != "CALENDAR" or not scene.startup_complete or scene.match_busy or scene.activity_busy or scene.room_open or scene.planner_running or scene.planner_days<=0 or not State.Planner.has_coach(scene.career):
		return
	scene._pause_clock(false)
	for key in scene.planner_drafts.keys():
		if int(key)<int(scene.career["day"]):
			scene.planner_drafts.erase(key)
	if not scene.planner_drafts.is_empty():
		State.CareerModal.notice(scene,"Расписание изменено","Сначала сохрани или сбрось изменения расписания.")
		return
	if scene.aim_cups.booking_prompt(1440,Callable(scene,"_simulate_calendar_days")): return
	# The planner runs its own matchmaking/activities, never a hidden manual lobby.
	scene._leave_party_for_activity()
	scene.planner_running = true
	scene.planner_cancel = false
	scene.planner_profile = {"calendar_us":0,"midnight_us":0,"dm_us":0,"live_us":0,"social_us":0,"checkpoint_submit_us":0}
	scene.planner_pending_page = ""
	scene.planner_pending_site = ""
	var run_started := Time.get_ticks_usec()
	scene.activity_busy = true
	scene.activity_return_page = "CALENDAR"
	scene.activity_name = "SIMULATE DAYS"
	scene.activity_progress = 0
	var days := clampi(scene.planner_days,1,State.Planner.MAX_DAYS)
	var before := State.Planner.snapshot(scene.career)
	var target := int(scene.career["day"])+days
	scene.planner_start_day = int(scene.career["day"])
	scene.planner_start_minute = int(State.Calendar.state(scene.career)["minute"])
	scene.planner_started_usec = Time.get_ticks_usec()
	scene.planner_target_day = target
	scene.planner_committed_stamp = (scene.planner_start_day-1)*1440+scene.planner_start_minute
	scene.planner_display_epoch += 1
	scene.planner_display_last_ms = -1
	scene.planner_step_name = ""
	scene._show_page("CALENDAR")
	await scene.get_tree().process_frame
	while int(scene.career["day"])<target and not scene._planner_stop_requested():
		var old_stamp := State.Calendar.stamp(scene.career)
		scene.planner_step_name = await State.Planner.step(scene.career,Callable(scene,"_advance_planner_clock"),Callable(scene,"_planner_stop_requested"),Callable(scene,"_advance_planner_clock").bind(true))
		if State.Calendar.stamp(scene.career)==old_stamp:
			scene.planner_cancel = true
			break
		scene._sample_runtime_memory()
		# A planner step is fully settled: checkpoint only if the wall-clock timer is due.
		if not scene.planner_cancel and not scene.close_requested and Time.get_ticks_msec() >= scene.next_autosave_ms:
			var checkpoint_started := Time.get_ticks_usec()
			scene._periodic_checkpoint(func(): State.Planner.report(scene.career,before,days,true))
			scene.planner_profile["checkpoint_submit_us"] = int(scene.planner_profile["checkpoint_submit_us"])+Time.get_ticks_usec()-checkpoint_started
		scene._refresh_clock()
		await scene.get_tree().process_frame
	var incomplete := int(scene.career["day"])<target
	var final_report := State.Planner.report(scene.career,before,days,scene.planner_cancel or incomplete)
	if incomplete and not State.Planner.has_coach(scene.career):
		final_report["coach_expired"]=true
	# Plan completion settles live state; it does not start a save.
	scene.planner_profile["total_us"] = Time.get_ticks_usec()-run_started
	scene.planner_profile["days"] = int(scene.career["day"])-int(before["day"])
	print("PLANNER_PROFILE ",JSON.stringify(scene.planner_profile))
	scene.planner_running = false
	scene.planner_committed_stamp = -1
	scene.planner_days = 0
	scene.planner_step_name = ""
	scene.planner_day = int(scene.career["day"])
	for key in scene.planner_drafts.keys():
		if int(key)<scene.planner_day:
			scene.planner_drafts.erase(key)
	scene.calendar_week_offset = 0
	var pending_page := scene.planner_pending_page
	var pending_site := scene.planner_pending_site
	scene.planner_pending_page = ""
	scene.planner_pending_site = ""
	scene._finish_activity()
	if not scene.close_requested:
		if not pending_site.is_empty() and is_instance_valid(scene.browser_shell):
			scene.browser_shell.open_site(pending_site)
		elif not pending_page.is_empty():
			scene._open_career_page(pending_page)
