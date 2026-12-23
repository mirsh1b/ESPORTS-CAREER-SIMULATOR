extends RefCounted

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _calendar_change_week(direction: int) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running:
		return
	var earliest := -floori(float(int(scene.career["day"])-1)/7.0)
	scene.section_preferences["CALENDAR"]="WEEK"
	scene.calendar_week_offset = 0 if direction==0 else clampi(scene.calendar_week_offset+direction,earliest,522)
	scene._show_page("CALENDAR")

func _calendar_clock_revision() -> int:
	# The persistent clock/condition/planner labels refresh in _refresh_clock.
	# Rebuild only when a schedule, fixture, activity or action eligibility changes.
	return hash([scene.career.get("day"),State.Calendar.state(scene.career).get("history",[]),State.Planner.state(scene.career),scene.planner_drafts,scene.planner_day,scene.calendar_week_offset,State.Planner.coach_tier(scene.career),State.ContractData.state(scene.career),State.Tournaments.state(scene.career),State.Attributes.ensure(scene.career).get("age"),State.Calendar.reason(scene.career,"REST")])

func _mount_calendar_month_view(week_page: Control, view: Dictionary) -> void:
	State.MonthUI.build(week_page,view["title"],view["ru"],view["today"],view["preview_day"],view["rows"],view["busy"],view["width"],Callable(scene,"_select_planner_day"))

func _calendar_dashboard_value(key: String, caption: String) -> void:
	var label := scene.calendar_dashboard.get(key) as Label
	if is_instance_valid(label) and label.text!=caption: label.text=caption

func _refresh_calendar_dashboard(s: Dictionary, settled_date: bool = true) -> void:
	if scene.active_page!="CALENDAR" or not is_instance_valid(scene.calendar_dashboard.get("root")): return
	var root := scene.calendar_dashboard.get("root") as Control
	if not is_instance_valid(root) or root.is_queued_for_deletion(): return
	var shown_stamp := (scene.planner_committed_stamp if scene.planner_running else scene.clock_idle.visible_idle_stamp()) if settled_date else -1
	var shown_minute := posmod(shown_stamp,1440) if shown_stamp>=0 else int(s["minute"])
	if settled_date and is_instance_valid(scene.calendar_status_label):
		var stamp := scene.clock_controls.clock_display_date(floori(float(shown_stamp)/1440.0)+1)+"  "+State.Calendar.clock_text(shown_minute) if shown_stamp>=0 else State.Calendar.display_stamp(scene.career,scene.ui_language)
		if scene.calendar_status_label.text!=stamp: scene.calendar_status_label.text=stamp
	if is_instance_valid(scene.calendar_progress_label):
		var caption: String = scene.clock_controls.time_activity_caption()+"  ·  %d%%"%scene.activity_progress if scene.activity_busy else (scene.clock_controls.faceit_busy_status() if scene.match_busy else scene._t("TIME RUNNING" if scene.clock_running else "TIME PAUSED"))
		if scene.calendar_progress_label.text!=caption: scene.calendar_progress_label.text=caption
	_calendar_dashboard_value("energy",str(int(s["energy"])))
	if settled_date: _calendar_dashboard_time_rail(shown_minute)
	if is_instance_valid(scene.calendar_energy_bar) and scene.calendar_energy_bar.value!=float(s["energy"]):
		scene.calendar_energy_bar.value=float(s["energy"])
	var condition := State.Form.ensure(scene.career)
	for key in ["form","fatigue","confidence"]:
		var value := float(condition.get(key,0.0))
		_calendar_dashboard_value(key,"%.0f"%value)
		var bar := scene.calendar_dashboard.get(key+"_bar") as ProgressBar
		if is_instance_valid(bar) and bar.value!=value: bar.value=value
	var strain := State.Form.strain(condition)
	_calendar_dashboard_value("readiness_note","Форма, усталость и уверенность меняются в ходе игрового дня.")
	_calendar_dashboard_value("recovery_note","Нагрузка: 1 ч отдыха −1,6 · 8 ч сна −12." if strain>=15.0 else "Нагрузка остаётся низкой.")
	_calendar_dashboard_value("penalty","−%.1f"%(strain*0.10) if strain>=0.5 else "0")
	_calendar_dashboard_value("floor","%.1f%%"%State.Form.minimum_fatigue(strain))
	_calendar_dashboard_value("state",State.CalendarUI.caption(scene._t(State.Calendar.fatigue_label(scene.career))))
	_calendar_dashboard_value("streak",str(int(s["matches_since_break"])))
	_calendar_dashboard_value("sleep",State.CalendarJournal.duration(int(s["last_sleep_minutes"])) if int(s["last_sleep_minutes"])>0 else "—")
	_calendar_dashboard_value("training","%d / %d"%[int(s["training"]),State.Calendar.MAX_TRAINING])
	_calendar_dashboard_value("matches",str(int(s["matches"])))
	var panel := scene.calendar_dashboard.get("strain_panel") as PanelContainer
	if is_instance_valid(panel):
		var ink := State.RecoveryMeter.tint(strain)
		if panel.get_meta("calendar_strain_tint",Color.TRANSPARENT)!=ink:
			panel.set_meta("calendar_strain_tint",ink)
			var skin := State.CalendarUI.skin(State.CalendarUI.PAPER.lerp(ink,0.035),State.CalendarUI.EDGE.lerp(ink,0.30),16,26,26)
			skin.border_width_left=3
			panel.add_theme_stylebox_override("panel",skin)

func _calendar_dashboard_time_rail(minute: int) -> void:
	if not is_instance_valid(scene.calendar_dashboard.get("root")): return
	var bar := scene.calendar_dashboard.get("day_bar") as ProgressBar
	if is_instance_valid(bar) and bar.value!=float(minute): bar.value=float(minute)

func _build_calendar() -> void:
	scene.planner_day = clampi(scene.planner_day,int(scene.career["day"]),State.Calendar.Dates.month_bounds(int(scene.career["day"])).y)
	var tabs: HFlowContainer = scene._section_bar("CALENDAR",[["PLAN","План дня","Day planner"],["WEEK","Месяц","Month"],["TODAY","Сегодня","Today"],["HISTORY","История","History"]],"PLAN")
	var width := State.CyberDesign.width(scene)
	State.CalendarUI.mount(scene,tabs,width)
	var plan_page: VBoxContainer = scene._section_content("PLAN")
	var today_page: VBoxContainer = scene._section_content("TODAY")
	var week_page: VBoxContainer = scene._section_content("WEEK")
	var history_page: VBoxContainer = scene._section_content("HISTORY")
	State.PlannerUI.build(scene,plan_page,width)
	var s := State.Calendar.state(scene.career)
	# Seed the mounted Today clock on reveal during a transition, or from
	# the regular topbar refresh afterward. Never paint a hidden minute.
	State.CalendarToday.build(scene,today_page,width)
	# _show_page always calls _refresh_topbar after this synchronous build.
	# Avoid updating the same toolbar, recovery and planner controls twice.
	var month_visible := str(scene.section_preferences.get("CALENDAR","PLAN"))=="WEEK"
	State.MonthView.build(scene, week_page,scene.morning_start_stamp>=0 and not month_visible)
	var journal := State.CalendarJournal.new()
	history_page.add_child(journal)
	journal.setup(scene,s["history"],width)
	scene._finish_sections("PLAN")
	scene.set_meta("calendar_clock_revision",_calendar_clock_revision())
