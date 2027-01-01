extends RefCounted

const Attributes = preload("res://scripts/player_attributes.gd")
const TrainingBoardData = preload("res://scripts/training/board_data.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const AimUI = preload("res://scripts/aim_hub_ui.gd")
const AimDevelopmentUI = preload("res://scripts/aim_development_ui.gd")
const ViewportFit = preload("res://scripts/ui_viewport_fit.gd")
const AimTrainingBoard = preload("res://scripts/aim_training_board.gd")
const AimSkillsBoard = preload("res://scripts/aim_skills_board.gd")
const Roles = preload("res://scripts/role_system.gd")
const FULL_HEIGHT := 928.0


static func skill_details(ui: Control, details: VBoxContainer) -> void:
	if not is_instance_valid(details): return
	var summary:=details.get_parent().get_node("AimSkillsAnalytics") as Control
	var toggle:=details.get_parent().get_node("TrainingDetailsToggle") as Button
	var opening:=not details.visible
	if opening and details.get_child_count()==0:
		AimSkillsBoard.details(ui,details,Attributes.ensure(ui.career))
	summary.visible=not opening
	details.visible=opening
	toggle.text="←  К динамике навыков" if opening else "Расширенные характеристики  →"
	toggle.tooltip_text=toggle.text
	ui.page_scroll.set_deferred("scroll_vertical",0)


static func build_training_analytics(ui: Control, skills: Control,development: Dictionary,rows: Array,reason: String) -> void:
	var analytics:=AimSkillsBoard.new()
	analytics.name="AimSkillsAnalytics"
	analytics.compact=InterfaceUI.workspace_size(ui).y<FULL_HEIGHT
	skills.add_child(analytics)
	analytics.view_changed.connect(Callable(ui, "_training_skill_view_changed"))
	analytics.configure(development,int(ui.career.get("day",1)),rows,reason,Callable(ui,"_open_analysis_training"),int(ui.get_meta("training_skill_period",7)),str(ui.get_meta("training_skill_metric","ovr")))
	var details:=VBoxContainer.new()
	details.name="TrainingLegacyDetails"
	details.add_theme_constant_override("separation",12)
	var toggle:=AimUI.action(skills,"Расширенные характеристики  →",Callable(ui,"_training_skill_details").bind(details),false,false,39)
	toggle.name="TrainingDetailsToggle"
	skills.add_child(details)
	details.hide()


static func build(ui: Control) -> void:
	ui.section_key="TRAINING"
	AimTrainingBoard.build_header(ui.page_container,Callable(ui,"_training_board_navigate"))
	var tabs:=AimTrainingBoard.build_tabs(ui.page_container,Callable(ui,"_training_board_navigate"),str(ui.section_preferences.get("TRAINING","SESSIONS")))
	for key in tabs:
		ui.page_section_buttons[key]=tabs[key]
		(tabs[key] as Button).toggle_mode=true
	for key in ["SESSIONS","CONDITION","SKILLS","ROLES"]:
		ui._section_content(key)
	ui.page_sections["SESSIONS"].set_meta("training_scope",ui._training_scope())
	ui._finish_sections("SESSIONS")
	ui.set_meta("training_clock_revision",ui._training_clock_revision())


static func build_section(ui: Control, id: String,section: Control) -> void:
	var development := Attributes.ensure(ui.career)
	if id=="ROLES":
		AimDevelopmentUI.roles(ui,section,Roles.player_data(ui.career))
		return
	if id=="CONDITION":
		AimDevelopmentUI.condition(ui,section,development,Attributes.progress_state(development),Calendar.reason(ui.career,"TRAINING",false,-1,true))
		# Compare readiness with the actual base skills without opening history.
		if InterfaceUI.workspace_size(ui).y>=FULL_HEIGHT:
			AimSkillsBoard.skill_groups(ui,section,development,true,true)
		return
	# The two consumers share one projection for this page only. Neither
	# Roles nor Condition needs the six detached training previews or art.
	var sessions:=ui.page_sections["SESSIONS"] as Control
	var forecast: Dictionary=sessions.get_meta("training_forecast",{})
	if forecast.is_empty():
		forecast = TrainingBoardData.build(ui.career, development, ui.match_busy or ui.activity_busy or ui.planner_running,
			str(ui.get_meta("training_selected_kind", "AIM")))
		sessions.set_meta("training_forecast",forecast)
	if id=="SKILLS":
		build_training_analytics(ui, section,development,forecast["drills"],"" if forecast["ready"] else str(forecast["reason"]))
		return
	var board:=AimTrainingBoard.new()
	board.name="AimTrainingBoard"
	board.compact=InterfaceUI.workspace_size(ui).y<FULL_HEIGHT
	board.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sessions.add_child(board)
	board.drill_selected.connect(Callable(ui, "_training_board_selected"))
	board.configure(forecast,Callable(ui,"_train"),Callable(ui,"_training_board_navigate"))
	# The two panels share a flow line. Grow the weekly graph and forecast
	# together, reserving the footer and leaving narrow layouts free to wrap.
	if not board.compact and InterfaceUI.workspace_size(ui).x>=1200:
		ViewportFit.attach(ui,board.list.get_parent(),52.0)


static func toggle_training_history(ui: Control, bar: Control,current_roots: Array,historical_roots: Array,historical_day: int) -> void:
	if not is_instance_valid(bar) or historical_roots.is_empty():
		return
	var showing_history := not bool(bar.get_meta("showing_history",false))
	bar.set_meta("showing_history",showing_history)
	for root in current_roots:
		if is_instance_valid(root):
			root.visible=not showing_history
	for root in historical_roots:
		if is_instance_valid(root):
			root.visible=showing_history
	var button := bar.get_node_or_null("TrainingHistoryToggle") as Button
	var hint := bar.get_node_or_null("TrainingHistoryHint") as Label
	if is_instance_valid(button):
		button.text=("ПОКАЗАТЬ СЕЙЧАС" if ui.ui_language=="ru" else "SHOW CURRENT") if showing_history else ("30 ДНЕЙ НАЗАД" if ui.ui_language=="ru" else "30 DAYS AGO")
		button.tooltip_text=("Вернуться к текущим характеристикам." if ui.ui_language=="ru" else "Return to current player attributes.") if showing_history else ("Показать точные характеристики на 30 игровых дней раньше." if ui.ui_language=="ru" else "Show the exact player attributes from 30 in-game days earlier.")
	if is_instance_valid(hint):
		if showing_history:
			hint.text=("Исторический срез · игровой день %d · 30 дней назад" if ui.ui_language=="ru" else "Historical snapshot · game day %d · 30 days ago")%historical_day
		else:
			hint.text=("Текущие значения · игровой день %d" if ui.ui_language=="ru" else "Current values · game day %d")%int(ui.career.get("day",1))
