extends RefCounted

const CareerColors = preload("res://scripts/career_ui/colors.gd")
const Form = preload("res://scripts/player_form.gd")
const RecoveryMeter = preload("res://scripts/recovery_meter.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const FaceitPortal = preload("res://scripts/faceit_portal.gd")
const MatchmakingDesign = preload("res://scripts/faceit_matchmaking_design.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const VisualAssets = preload("res://scripts/visual_assets.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const TEXT := InterfaceUI.TEXT
const MUTED := InterfaceUI.MUTED
const RED := CareerColors.RED
const FACEIT_ORANGE := CareerColors.FACEIT_ORANGE


static func build(ui: Control, parent: Control) -> void:
	var spacious := MatchmakingDesign.roomy(ui)
	var map_row:=HBoxContainer.new()
	parent.add_child(map_row)
	var mode: Label = ui._label("ЦЕНТРАЛЬНАЯ ЕВРОПА  ·  "+MatchFormat.label()+"  ·  5V5",17 if spacious else 12,MUTED,true)
	mode.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	map_row.add_child(mode)
	var preferred: Label = ui._label(ui.selected_map,17 if spacious else 13,FACEIT_ORANGE,true)
	preferred.name="FaceitPreferredMap"
	preferred.tooltip_text=FaceitPortal.words(ui,"Preferred map; final vote is after match acceptance.","Предпочтительная карта; окончательное голосование после поиска.")
	preferred.mouse_filter=Control.MOUSE_FILTER_PASS
	map_row.add_child(preferred)
	var searching: bool = ui.match_busy and ui.pending_lobby.is_empty()
	ui.find_match_button = FaceitPortal.orange_button(ui,"CANCEL SEARCH" if searching else ("AWAITING ACCEPTANCE" if ui.match_busy else "FIND MATCH   →"),Callable(ui,"_player_cancel_search") if searching else Callable(ui,"_run_match"),not searching)
	ui.find_match_button.name = "FindMatch"
	ui.find_match_button.custom_minimum_size.y = 58
	ui.find_match_button.add_theme_font_size_override("font_size",19)
	MatchmakingDesign.cta(ui.find_match_button,searching)
	var reason := Calendar.reason(ui.career,"FACEIT",false,-1,true)
	var condition := Form.ensure(ui.career)
	var day_state := Calendar.state(ui.career)
	var readiness:=PanelContainer.new()
	readiness.name="FaceitReadiness"
	readiness.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	parent.add_child(readiness)
	var gauges:=HBoxContainer.new()
	gauges.add_theme_constant_override("separation",10)
	readiness.add_child(gauges)
	var fatigue: float=clampf(float(condition["fatigue"]),0.0,100.0)
	var fatigue_tint:=RED if fatigue>=40.0 else Color("#91e6ad")
	var energy:=VBoxContainer.new()
	energy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	energy.add_theme_constant_override("separation",3)
	gauges.add_child(energy)
	var fatigue_line: Label = ui._label("%s %.0f/100"%[ui._t("FATIGUE"),fatigue],17 if spacious else 12,fatigue_tint,true)
	fatigue_line.name="FaceitFatigue"
	fatigue_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	energy.add_child(fatigue_line)
	var meter: ProgressBar = ui._progress(fatigue,fatigue_tint)
	meter.custom_minimum_size.y=5
	energy.add_child(meter)
	fatigue_line.tooltip_text=ui._t(Calendar.fatigue_label(ui.career))
	fatigue_line.mouse_filter=Control.MOUSE_FILTER_PASS
	ui.faceit_strain_meter=RecoveryMeter.build(ui,energy,condition,true)
	ui.faceit_strain_meter.name="FaceitStrain"
	var streak:=VBoxContainer.new()
	streak.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	streak.add_theme_constant_override("separation",3)
	gauges.add_child(streak)
	var used:=int(day_state["matches_since_break"])
	var games_label: Label = ui._label(FaceitPortal.words(ui,"MATCHES WITHOUT BREAK","МАТЧИ БЕЗ ПЕРЕРЫВА"),16 if spacious else 10,MUTED,true)
	games_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	games_label.text += "  %d"%used
	streak.add_child(games_label)
	if not ui.match_busy and (not reason.is_empty() or Form.strain(condition)>=30.0):
		var recovery := HFlowContainer.new()
		parent.add_child(recovery)
		var rest: Button = ui._button("REST",Callable(ui,"_calendar_rest"),false)
		rest.disabled = ui.activity_busy or not Calendar.reason(ui.career,"REST").is_empty()
		InterfaceUI.set_button_hint(rest,ui._t("Finish the current activity first.") if ui.activity_busy else ui._t(Calendar.reason(ui.career,"REST")))
		recovery.add_child(rest)
		var sleep: Button = ui._button("END DAY / SLEEP",Callable(ui,"_calendar_sleep"),false)
		sleep.disabled = ui.activity_busy
		InterfaceUI.set_button_hint(sleep,ui._t("Finish the current activity first."))
		recovery.add_child(sleep)
	ui.match_status_label = ui._label("",13,TEXT,true)
	ui.match_status_label.name = "FaceitQueueStatus"
	ui.match_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(ui.match_status_label)
	ui.queue_count_label = ui._label("",12,FACEIT_ORANGE,true)
	ui.queue_count_label.name = "FaceitSharedQueueCount"
	parent.add_child(ui.queue_count_label)
	parent.add_child(ui.find_match_button)
	ui._refresh_queue_action(true)
	# Activity summary has already been initialized in the new lobby layout.
	ui._refresh_queue_count(false)


static func build_map_cards(ui: Control, parent: Control = null) -> void:
	var target: Control=ui.page_container if parent==null else parent
	var card:=FaceitPortal.panel(ui,target,FaceitPortal.words(ui,"MAP PREFERENCE","ПРЕДПОЧТИТЕЛЬНАЯ КАРТА"),0)
	card.name="FaceitMapPool"
	var spacious := MatchmakingDesign.roomy(ui)
	MatchmakingDesign.lobby_surface(card,spacious)
	var heading:=card.get_child(0) as Label
	if is_instance_valid(heading):
		heading.text="Предпочтительная карта"
		heading.add_theme_color_override("font_color",FaceitPortal.WHITE)
		heading.add_theme_font_size_override("font_size",26 if spacious else 16)
		heading.tooltip_text=FaceitPortal.words(ui,"Choose your preference. The final map is decided by the match vote.","Выбери предпочтение. Итоговая карта определяется голосованием участников.")
		heading.mouse_filter=Control.MOUSE_FILTER_PASS
	var row:=HFlowContainer.new()
	row.add_theme_constant_override("h_separation",12 if spacious else 5)
	row.add_theme_constant_override("v_separation",5)
	card.add_child(row)
	for i in range(VisualAssets.MAPS.size()):
		var map_name: String=VisualAssets.MAPS[i]
		var button:=MatchmakingDesign.map_card(row,map_name,VisualAssets.map_art(map_name),Callable(ui,"_on_map_selected").bind(i),ui.ui_language=="ru",true)
		if spacious: button.custom_minimum_size.y=112 if ui.match_busy else 184
		ui.map_cards.append(button)
	refresh_map_cards(ui)


static func refresh_map_cards(ui: Control) -> void:
	for i in range(ui.map_cards.size()):
		var button: Button = ui.map_cards[i]
		var chosen: bool=VisualAssets.MAPS[i]==ui.selected_map
		button.set_pressed_no_signal(chosen)
		button.disabled=ui.match_busy or ui.activity_busy
		MatchmakingDesign.paint_map(button,chosen)
