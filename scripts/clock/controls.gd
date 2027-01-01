extends RefCounted

const ClockRates = preload("res://scripts/clock/rates.gd")
const MorningSkipSpeed = preload("res://scripts/morning_skip_speed.gd")
const CyberDesign = preload("res://scripts/cyber_design.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const DM = preload("res://scripts/cybershoke.gd")
const DMScores = preload("res://scripts/dm_view/scoreboard.gd")
const TEXT := InterfaceUI.TEXT
const MorningStopButton = preload("res://scripts/morning_stop_button.gd")
const PracticeMeter = preload("res://scripts/clock/practice_meter.gd")
enum ClockSpeedScope { ORDINARY, DM, ROOM }

var ui: Control
var _rest: Button
var _practice: PracticeMeter
# A localized date only changes when the displayed day or language changes;
# the digit path and both real clock labels share this presentation cache.
var _clock_date_day := -1
var _clock_date_language := ""
var _clock_date_caption := ""


func _init(scene: Control) -> void:
	ui = scene


func build_clock_controls(parent: Control, global: bool = false) -> void:
	var toggle: Button = ui._button("CONTINUE TIME", Callable(ui, "_clock_toggle_pressed"), true)
	toggle.name = "GlobalTimeToggle" if global else "LocalTimeToggle"
	# Reserve the longer resume caption even when the clock starts running.
	toggle.custom_minimum_size = Vector2(208 if global else 108, 32)
	if global:
		CyberDesign.action(toggle,true,Color("#8cb3d7"))
		toggle.add_theme_font_size_override("font_size",16)
	toggle.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	toggle.clip_text = false
	ui.clock_toggle_buttons.append(toggle)
	parent.add_child(toggle)
	toggle.set_meta("clock_speed_global",global)
	mount_clock_speed_scope(toggle,clock_speed_scope())
	if global:
		# Keep the independent skip controls together when the top bar wraps.
		var morning_controls := HBoxContainer.new()
		morning_controls.name = "MorningSpeedControls"
		morning_controls.add_theme_constant_override("separation", 3)
		parent.add_child(morning_controls)
		var sleep: Button = ui._button("NEXT MORNING", Callable(ui, "_calendar_sleep"), false)
		sleep.name = "GlobalNextMorning"
		sleep.custom_minimum_size = Vector2(126, 32)
		CyberDesign.action(sleep,false,Color("#8cb3d7"))
		sleep.add_theme_font_size_override("font_size",16)
		sleep.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		sleep.clip_text = false
		ui.clock_sleep_buttons.append(sleep)
		morning_controls.add_child(sleep)
		ui.morning_stop_button = MorningStopButton.new()
		ui.morning_stop_button.pressed.connect(ui.clock_morning.cancel_morning_skip)
		morning_controls.add_child(ui.morning_stop_button)
		for speed in ClockRates.MORNING_SPEEDS:
			var maximum: bool = speed==MorningSkipSpeed.MAXIMUM
			var speed_caption := MorningSkipSpeed.caption(float(speed))
			var button: Button = ui._button(speed_caption, Callable(ui, "_set_morning_speed").bind(float(speed)), false)
			button.name = "GlobalMorningSpeed" + ("Max" if maximum else str(int(speed)))
			button.toggle_mode = true
			button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			button.clip_text = false
			button.custom_minimum_size = Vector2(52 if maximum else 32, 32)
			button.tooltip_text = ("Без искусственных задержек и пропуска событий. При смене дня часы могут ненадолго остановиться.") if maximum else (("Скорость перехода к утру ")+speed_caption)
			button.set_meta("morning_speed", speed)
			ui.morning_speed_buttons.append(button)
			morning_controls.add_child(button)
		_rest = ui._button("ОТДЫХ", Callable(ui,"_calendar_rest"), false)
		_rest.name = "GlobalRest"
		_rest.custom_minimum_size = Vector2(84,32)
		_rest.tooltip_text = "Выбрать длительность и скорость отдыха"
		_rest.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		parent.add_child(_rest)
		ui.global_calendar_button = ui._button("OPEN CALENDAR", Callable(ui, "_open_career_page").bind("CALENDAR"), false)
		ui.global_calendar_button.name = "GlobalCalendar"
		ui.global_calendar_button.custom_minimum_size = Vector2(126, 32)
		ui.global_calendar_button.add_theme_font_size_override("font_size",16)
		ui.global_calendar_button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		ui.global_calendar_button.clip_text = false
		parent.add_child(ui.global_calendar_button)
		_practice = PracticeMeter.new()
		parent.add_child(_practice)
	refresh_time_controls()


func clock_speed_scope() -> int:
	if dm_clock_active(): return ClockSpeedScope.DM
	if playing_room(): return ClockSpeedScope.ROOM
	return ClockSpeedScope.ORDINARY


func clock_speed_rates(scope: int) -> Array:
	# The existing room-only 0.5 choice stays in RoomTimeSpeed.
	if scope==ClockSpeedScope.ROOM: return ClockRates.ROOM_CLOCK_SPEEDS.filter(func(rate): return rate>=1.0)
	var rates := dm_watch_speeds() if scope==ClockSpeedScope.DM else ClockRates.CLOCK_SPEEDS.duplicate()
	rates.append(ClockRates.CLOCK_MAX_SPEED)
	return rates


func mount_clock_speed_scope(toggle: Button, scope: int) -> void:
	if int(toggle.get_meta("clock_speed_scope",-1))==scope: return
	var parent := toggle.get_parent() as Control
	if not is_instance_valid(parent): return
	var global := bool(toggle.get_meta("clock_speed_global",false))
	var generation := int(toggle.get_meta("clock_speed_generation",0))+1
	toggle.set_meta("clock_speed_generation",generation)
	toggle.set_meta("clock_speed_scope",scope)
	# Only the active clock family has controls in the tree. Revoke any
	# delayed click before detaching its Button or changing keyboard focus.
	var viewport := toggle.get_viewport() if toggle.is_inside_tree() else null
	var previous_focus := viewport.gui_get_focus_owner() if viewport!=null else null
	var restore_focus := false
	for old in toggle.get_meta("clock_speed_nodes",[]):
		if not is_instance_valid(old): continue
		if old==previous_focus: restore_focus=true
		ui.clock_speed_buttons.erase(old)
		if old.get_parent()==parent: parent.remove_child(old)
		old.queue_free()
	var rows: Array[Button]=[]
	var at := toggle.get_index()+1
	for rate in clock_speed_rates(scope):
		var speed: float=float(rate)
		var maximum := speed==ClockRates.CLOCK_MAX_SPEED
		var suffix := "Max" if maximum else str(int(speed))
		var caption := "MAX" if maximum else "×%d"%int(speed)
		var button: Button = ui._button(caption,Callable(ui,"_scoped_clock_speed_pressed").bind(speed,scope,toggle,generation),false)
		button.name=("GlobalTimeSpeed" if global else "LocalTimeSpeed")+suffix
		button.toggle_mode=true
		button.focus_mode=Control.FOCUS_ALL
		button.custom_minimum_size=Vector2(54 if maximum else 42,32)
		button.clip_text=false
		button.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		if global:
			CyberDesign.action(button,false,Color("#8cb3d7"))
			button.add_theme_font_size_override("font_size",16)
		button.accessibility_name=ui._t("TIME SPEED")+" "+caption
		button.tooltip_text=button.accessibility_name+(" · без дополнительного ожидания" if maximum else "")
		button.set_meta("clock_speed",speed)
		button.set_meta("clock_speed_top_scope",scope)
		parent.add_child(button)
		parent.move_child(button,at)
		at+=1
		rows.append(button)
		if scope==ClockSpeedScope.DM: ui.clock_speed_buttons.append(button)
	toggle.set_meta("clock_speed_nodes",rows)
	toggle.set_meta("clock_speed_restore_focus",restore_focus)
	if global and is_instance_valid(ui.browser_shell): ui.browser_shell.call("repaint_clock_controls")


func scoped_clock_speed_pressed(speed: float, scope: int, owner: Button, generation: int) -> void:
	if not is_instance_valid(owner) or not owner.is_inside_tree() or owner.is_queued_for_deletion(): return
	if scope!=clock_speed_scope() or int(owner.get_meta("clock_speed_generation",-1))!=generation: return
	clock_speed_pressed(speed,scope==ClockSpeedScope.DM)


func sync_clock_speed_row(toggle: Button, scope: int, selected_speed: float, unavailable: bool) -> void:
	mount_clock_speed_scope(toggle,scope)
	var first: Button
	var selected: Button
	for button: Button in toggle.get_meta("clock_speed_nodes",[]):
		if not is_instance_valid(button) or button.is_queued_for_deletion(): continue
		var speed := float(button.get_meta("clock_speed"))
		var disabled := unavailable or (scope==ClockSpeedScope.DM and not dm_speed_supported(speed))
		if button.disabled!=disabled: button.disabled=disabled
		var pressed := speed==selected_speed
		if button.button_pressed!=pressed: button.set_pressed_no_signal(pressed)
		if not disabled:
			if first==null: first=button
			if pressed: selected=button
	if not bool(toggle.get_meta("clock_speed_restore_focus",false)): return
	toggle.set_meta("clock_speed_restore_focus",false)
	var focus := selected if selected!=null else first
	if is_instance_valid(focus) and focus.is_visible_in_tree(): focus.grab_focus()
	elif toggle.is_visible_in_tree() and not toggle.disabled: toggle.grab_focus()


func playing_room() -> bool:
	return ui.match_busy and ui.room_open and ui.room_simulator != null and not ui.room_simulator.finished


func set_room_speed(speed: float) -> void:
	if not playing_room() or ui.room_quick_sim or not speed in ClockRates.ROOM_CLOCK_SPEEDS:
		refresh_time_controls()
		return
	ui.room_speed = speed
	ui.clock_playback.clock_control_feedback()
	var option := ui.page_container.find_child("RoomTimeSpeed",true,false) as OptionButton
	if is_instance_valid(option) and option.selected!=ClockRates.ROOM_CLOCK_SPEEDS.find(speed):
		option.select(ClockRates.ROOM_CLOCK_SPEEDS.find(speed))


func faceit_busy_status() -> String:
	if ui.room_open:
		if ui.room_simulator != null and ui.room_simulator.finished:
			return "ПОДВЕДЕНИЕ ИТОГОВ"
		return ui._t("MATCH IN PROGRESS")
	if not ui.pending_lobby.is_empty():
		return "ПОДТВЕРЖДЕНИЕ МАТЧА"
	if ui.queue_cancel_pending:
		return "ОТМЕНА ПОИСКА"
	return "ПОИСК МАТЧА · ВРЕМЯ ИДЁТ"


func dm_clock_active() -> bool:
	return ui.activity_busy and ui.activity_name=="DEATHMATCH"


func dm_clock_available() -> bool:
	return ui.startup_complete and dm_clock_active() and not ui.dm_stop and not ui.close_requested and not ui.closing_career and not ui.planner_running


func dm_clock_button_defocused() -> bool:
	# Windows focus loss gives a captured native Button a cleanup mouse-up
	# after the root loses focus. It must not click a live match's clock.
	if not dm_clock_active() or ui.dm_waiting or DisplayServer.get_name()!="Windows": return false
	var window := ui.get_window()
	if not is_instance_valid(window) or window.has_focus(): return false
	var active: Dictionary = ui.career.get("cybershoke",{}).get("session",{})
	return active.has("live_ticks")


func clock_toggle_pressed() -> void:
	if not dm_clock_button_defocused(): ui._toggle_clock()


func clock_speed_pressed(speed: float,dm_only: bool = false) -> void:
	if dm_clock_button_defocused():
		# Toggle buttons already changed their visual mark in BaseButton.
		refresh_time_controls()
		return
	ui._set_clock_speed(speed,dm_only)


# The arena and top bar share these rates. MAX is separate and roster-only.
func dm_watch_speeds() -> Array:
	return ClockRates.DM_WATCH_SPEEDS.duplicate()


func dm_speed_supported(speed: float) -> bool:
	if speed==ClockRates.CLOCK_MAX_SPEED: return not ui.dm_waiting and ui.dm_session.roster_mode
	return speed in ClockRates.DM_WATCH_SPEEDS


func time_activity_caption() -> String:
	if ui._morning_requested:
		if ui._morning_stop_requested(): return "ЗАВЕРШЕНИЕ ШАГА"
		if ui.morning_target_stamp>=0 and ui.morning_committed_stamp>=ui.morning_target_stamp:
			return "ПОДВОДИМ ИТОГИ"
		return "ПЕРЕМОТКА ДО 08:00"
	return ui._t(ui.activity_name)


func clock_display_date(day: int) -> String:
	if day!=_clock_date_day or ui.ui_language!=_clock_date_language:
		_clock_date_day=day
		_clock_date_language=ui.ui_language
		_clock_date_caption=Calendar.display_date(day,ui.ui_language)
	return _clock_date_caption


func refresh_global_time_status(minute: int, room_clock: bool, night: bool, display_day: int = -1) -> void:
	if not ui.career.has("day"): return
	# Ordinary repaints and save notifications must not flash the raw time
	# during a minute transition. Pause always shows the actual calendar.
	var idle_stamp: int = ui.clock_idle.visible_idle_stamp() if display_day<1 else -1
	if idle_stamp>=0:
		display_day=floori(float(idle_stamp)/1440.0)+1
		minute=posmod(idle_stamp,1440)
		night=minute>=Calendar.NIGHT or minute<Calendar.MORNING
	# A save notification or a Stop click may occur while the next planner step is staged.
	if display_day<1 and ui.planner_running and ui.planner_committed_stamp>=0:
		display_day=floori(float(ui.planner_committed_stamp)/1440.0)+1
		minute=posmod(ui.planner_committed_stamp,1440)
		night=minute>=Calendar.NIGHT or minute<Calendar.MORNING
	# A speed change or save notification must not jump the visual clock ahead.
	if display_day<1 and ui.activity_busy and ui.activity_name=="END DAY / SLEEP" and ui.morning_start_stamp>=0:
		var shown: int = ui.clock_morning.morning_visible_stamp()
		display_day=floori(float(shown)/1440.0)+1
		minute=posmod(shown,1440)
		night=minute>=Calendar.NIGHT or minute<Calendar.MORNING
	if is_instance_valid(ui.global_clock_status):
		var status: String = faceit_busy_status() if ui.match_busy else (time_activity_caption() if ui.activity_busy else ui._t("TIME RUNNING" if ui.clock_running else "TIME PAUSED"))
		if night and not ui.match_busy and not ui.activity_busy:
			status = ("НОЧЬ")+" · "+status
		if room_clock:
			status += " · " + ui._t("TIME PAUSED" if ui.room_paused else "TIME RUNNING")
		elif not ui.match_busy and not ui.activity_busy and not ui.planner_running and not ui.clock_running and ui.clock_step_active:
			status += " · ЗАВЕРШЕНИЕ ШАГА"
		if ui.activity_busy and ui.activity_name=="DEATHMATCH":
			if ui.dm_waiting:
				status += " · В очереди"
			else:
				# Same visit and paid ticks as the arena and roster, never the
				# last result or the minute-only training credit.
				var active: Dictionary = ui.career.get("cybershoke",{}).get("session",{})
				if not active.is_empty():
					var seconds := DMScores.session_seconds(active)
					status += (" · %d с"%seconds) if seconds<60 else (" · %d мин %02d с"%[floori(seconds/60.0),seconds%60])
			if ui.dm_session.roster_mode: status += " · Тренировка"
			var dm_rate := "MAX" if ui.dm_speed==ClockRates.CLOCK_MAX_SPEED else "%dx"%int(ui.dm_speed)
			status += " · " + (ui._t("TIME PAUSED") if ui.dm_paused else dm_rate)
		elif ui.activity_busy:
			status += " · %d%%" % ui.activity_progress
			if ui.activity_name == "END DAY / SLEEP":
				status += " · " + MorningSkipSpeed.caption(ui.morning_speed)
		var failed := SaveManager.has_save_failure()
		if failed:
			status += " · " + ("СБОЙ СОХР.")
		var paused: bool = (room_clock and ui.room_paused) or (dm_clock_active() and ui.dm_paused) or (not ui.match_busy and not ui.activity_busy and not ui.clock_running)
		var status_color := Color("#ff646c") if failed else (Color("#ffda92") if paused else TEXT)
		if not ui.global_clock_status.has_theme_color_override("font_color") or ui.global_clock_status.get_theme_color("font_color")!=status_color:
			ui.global_clock_status.add_theme_color_override("font_color",status_color)
		var save_hint := ("Не удалось сохранить карьеру. Следующая попытка по расписанию или при обычном выходе.") if failed else ""
		if ui.global_clock_status.tooltip_text!=save_hint: ui.global_clock_status.tooltip_text=save_hint
		# Use the same one-based day as the visible date, including an interpolated midnight.
		var day := maxi(1,int(ui.career["day"]) if display_day<1 else display_day)
		if is_instance_valid(_practice): _practice.sync(ui.career,day)
		# Keep the DM timer on its own line so minutes and pause never push the buttons.
		var separator := "\n" if dm_clock_active() else "  ·  "
		var caption := "%s  %s · День карьеры %d%s%s" % [clock_display_date(day), Calendar.clock_text(minute), day, separator, status]
		if ui.global_clock_status.text!=caption: ui.global_clock_status.text=caption


func refresh_time_controls() -> void:
	# An incompletely initialized career is not a running clock.
	if ui.career.is_empty() or not ui.career.has("day"):
		return
	if ui.active_page=="CAREER" and is_instance_valid(ui.page_container):
		var contracts: Node = ui.page_container.get_node_or_null("CareerContractsDesk")
		if is_instance_valid(contracts): contracts.call("clock_controls")
	var minute := int(Calendar.state(ui.career)["minute"])
	var room_clock := playing_room()
	var searching: bool = ui.match_busy and ui.pending_lobby.is_empty() and not ui.room_open and not ui.queue_cancel_pending
	var busy: bool = not ui.startup_complete or ui.activity_busy or ui._morning_requested or ui.planner_running or (ui.match_busy and not room_clock) or (room_clock and ui.room_quick_sim)
	var dm_clock := dm_clock_active()
	var dm_control := dm_clock_available()
	var running: bool = not ui.dm_paused if dm_clock else (not ui.room_paused if room_clock else ui.clock_running)
	var shown_speed: float = ui.dm_speed if dm_clock else (ui.room_speed if room_clock else ClockRates.ordinary(ui.clock_speed))
	var speed_scope := ClockSpeedScope.DM if dm_clock else (ClockSpeedScope.ROOM if room_clock else ClockSpeedScope.ORDINARY)
	var night := minute >= Calendar.NIGHT or minute < Calendar.MORNING
	ui.clock_idle.finish_display_if_idle()
	refresh_global_time_status(minute,room_clock,night)
	# Derive common state once; unchanged setters can invalidate layout or
	# redraw controls even though the game state has not changed.
	var search_clock: bool = ui.match_busy and ui.pending_lobby.is_empty() and not ui.room_open
	var toggle_caption: String = (("ОСТАНОВКА" if ui.planner_cancel else "СТОП") if ui.ui_language=="ru" else ("STOPPING" if ui.planner_cancel else "STOP")) if ui.planner_running else (("ВРЕМЯ ИДЁТ") if search_clock else ui._t("PAUSE TIME" if running else "CONTINUE TIME"))
	var toggle_hint: String = ("Остановить на безопасном шаге; сохранение в фоне") if ui.planner_running else (("Во время поиска мир продолжает жить. Отменить поиск можно в FACEIT.") if search_clock else toggle_caption)
	var toggle_disabled: bool = ui.planner_cancel if ui.planner_running else (not dm_control if dm_clock else busy)
	var speed_disabled: bool = not dm_control if dm_clock else (busy and not (searching and ui.startup_complete and not ui.activity_busy and not ui.planner_running and not ui.close_requested))
	var sleep_disabled: bool = busy or ui.match_busy
	var morning_disabled: bool = not ui.clock_playback.can_set_morning_speed()
	for index in range(ui.clock_toggle_buttons.size()-1,-1,-1):
		var entry: Variant = ui.clock_toggle_buttons[index]
		if not is_instance_valid(entry) or not entry is Button or entry.is_queued_for_deletion():
			ui.clock_toggle_buttons.remove_at(index)
			continue
		var button: Button = entry
		if button.text!=toggle_caption: button.text=toggle_caption
		if button.tooltip_text!=toggle_hint: button.tooltip_text=toggle_hint
		if button.disabled!=toggle_disabled: button.disabled=toggle_disabled
		sync_clock_speed_row(button,speed_scope,shown_speed,speed_disabled)
	for index in range(ui.clock_speed_buttons.size()-1,-1,-1):
		var entry: Variant = ui.clock_speed_buttons[index]
		if not is_instance_valid(entry) or not entry is Button or entry.is_queued_for_deletion():
			ui.clock_speed_buttons.remove_at(index)
			continue
		var button: Button = entry
		# Top DM controls are already updated as a family above. Keep the
		# embedded arena's own rate and focus behavior on its existing list.
		if button.has_meta("clock_speed_top_scope"): continue
		var rate := float(button.get_meta("clock_speed"))
		var disabled := not dm_clock or not dm_control or not dm_speed_supported(rate)
		if button.disabled!=disabled: button.disabled=disabled
		var selected: bool = dm_clock and rate==ui.dm_speed
		if button.button_pressed!=selected: button.set_pressed_no_signal(selected)
	for index in range(ui.clock_sleep_buttons.size()-1,-1,-1):
		var entry: Variant = ui.clock_sleep_buttons[index]
		if not is_instance_valid(entry) or not entry is Button or entry.is_queued_for_deletion():
			ui.clock_sleep_buttons.remove_at(index)
			continue
		var button: Button = entry
		if button.disabled!=sleep_disabled: button.disabled=sleep_disabled
		if button.visible != (not ui._morning_requested): button.visible=not ui._morning_requested
	if is_instance_valid(ui.morning_stop_button):
		ui.morning_stop_button.sync(ui._morning_requested,ui._morning_stop_requested())
	for index in range(ui.morning_speed_buttons.size()-1,-1,-1):
		var entry: Variant = ui.morning_speed_buttons[index]
		if not is_instance_valid(entry) or not entry is Button or entry.is_queued_for_deletion():
			ui.morning_speed_buttons.remove_at(index)
			continue
		var button: Button = entry
		if button.disabled!=morning_disabled: button.disabled=morning_disabled
		var selected: bool = is_equal_approx(float(button.get_meta("morning_speed")),ui.morning_speed)
		if button.button_pressed!=selected: button.set_pressed_no_signal(selected)
	if is_instance_valid(ui.global_calendar_button) and ui.global_calendar_button.disabled!=sleep_disabled:
		ui.global_calendar_button.disabled=sleep_disabled
	if is_instance_valid(_rest):
		var unavailable: bool = sleep_disabled or not ui._can_start_rest() or not Calendar.reason(ui.career,"REST").is_empty()
		if _rest.disabled!=unavailable: _rest.disabled=unavailable
