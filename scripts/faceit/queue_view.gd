extends RefCounted

const Lobby = preload("res://scripts/faceit_ui/lobby.gd")
const CareerColors = preload("res://scripts/career_ui/colors.gd")
const Form = preload("res://scripts/player_form.gd")
const RecoveryMeter = preload("res://scripts/recovery_meter.gd")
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
	var preferred: Label = ui._label(ui.selected_map,17 if spacious else 13,FACEIT_ORANGE,true)
	preferred.name="FaceitPreferredMap"
	preferred.tooltip_text=FaceitPortal.words(ui,"Preferred map; final vote is after match acceptance.","Предпочтительная карта; окончательное голосование после поиска.")
	preferred.mouse_filter=Control.MOUSE_FILTER_PASS
	parent.add_child(preferred)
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
	gauges.add_theme_constant_override("separation",25)
	readiness.add_child(gauges)
	var fatigue: float=clampf(float(condition["fatigue"]),0.0,100.0)
	var fatigue_tint:=RED if fatigue>=40.0 else Color("#91e6ad")
	var energy:=VBoxContainer.new()
	energy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	energy.add_theme_constant_override("separation",9)
	gauges.add_child(energy)
	var fatigue_row := HBoxContainer.new()
	energy.add_child(fatigue_row)
	var fatigue_caption: Label=ui._label("Усталость",17 if spacious else 12,MUTED,false)
	fatigue_caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	fatigue_caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	fatigue_row.add_child(fatigue_caption)
	var fatigue_line: Label = ui._label("%.0f / 100"%fatigue,17 if spacious else 12,fatigue_tint,true)
	fatigue_line.name="FaceitFatigue"
	fatigue_row.add_child(fatigue_line)
	var meter: ProgressBar = ui._progress(fatigue,fatigue_tint)
	meter.custom_minimum_size.y=6
	meter.add_theme_stylebox_override("background",RecoveryMeter._skin(Color("#35363c"),Color("#35363c")))
	energy.add_child(meter)
	fatigue_line.tooltip_text=ui._t(Calendar.fatigue_label(ui.career))
	fatigue_line.mouse_filter=Control.MOUSE_FILTER_PASS
	ui.faceit_strain_meter=RecoveryMeter.build(ui,gauges,condition,true,true)
	ui.faceit_strain_meter.name="FaceitStrain"
	var streak:=HBoxContainer.new()
	streak.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	streak.add_theme_constant_override("separation",3)
	parent.add_child(streak)
	var strain: VBoxContainer=ui.faceit_strain_meter
	strain.add_theme_constant_override("separation",9)
	var reading := strain.get_node("Brief/StrainReading") as Label
	var caption := strain.get_node("Brief/StrainCaption") as Label
	for item in [caption,reading]: item.add_theme_font_size_override("font_size",17 if spacious else 12)
	var strain_bar := strain.get_node("StrainBar") as ProgressBar
	strain_bar.custom_minimum_size.y=6
	strain_bar.add_theme_stylebox_override("background",RecoveryMeter._skin(Color("#35363c"),Color("#35363c")))

	var used:=int(day_state["matches_since_break"])
	var games_label: Label = ui._label("Матчей без перерыва",17 if spacious else 12,MUTED,false)
	games_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	games_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	streak.add_child(games_label)
	streak.add_child(ui._label(str(used),17 if spacious else 12,FaceitPortal.WHITE,true))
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
	var card:=FaceitPortal.panel(ui,target)
	card.name="FaceitMapPool"
	var spacious := MatchmakingDesign.roomy(ui)
	MatchmakingDesign.lobby_surface(card,spacious)
	var header:=HBoxContainer.new()
	header.name="MapHeader"
	card.add_child(header)
	var heading:=FaceitPortal.line(ui,header,"Предпочтительная карта",24 if spacious else 16,FaceitPortal.WHITE,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	MatchmakingDesign.heading(heading,"map")
	heading.tooltip_text="Итоговая карта определяется голосованием участников."
	heading.mouse_filter=Control.MOUSE_FILTER_PASS
	var row:=HFlowContainer.new()
	row.add_theme_constant_override("h_separation",12 if spacious else 5)
	row.add_theme_constant_override("v_separation",5)
	card.add_child(row)
	var samples: Dictionary={}
	for sample in preload("res://scripts/faceit_profile_insights.gd").maps({"history":ui.career.get("faceit_history",[])}):
		samples[sample.map]=sample.stats
	for i in range(VisualAssets.MAPS.size()):
		var map_name: String=VisualAssets.MAPS[i]
		var button:=MatchmakingDesign.map_card(row,map_name,VisualAssets.map_art(map_name),Callable(ui,"_on_map_selected").bind(i),ui.ui_language=="ru",true)
		if spacious: button.custom_minimum_size.y=112 if ui.match_busy else 196
		if samples.has(map_name):
			var sample: Dictionary=samples[map_name]
			var tag:=button.get_meta("tag") as Label
			tag.visible=true
			tag.offset_left=17
			tag.offset_right=-4
			var map_heading:=button.get_meta("map_caption") as Label
			map_heading.offset_top=-59
			map_heading.offset_bottom=-28
			button.set_meta("map_record","%s · %.0f%% побед"%[Lobby._games(int(sample.count)),sample.winrate])
			button.tooltip_text+="\nЗа последние 20 матчей · "+str(button.get_meta("map_record"))
		ui.map_cards.append(button)
	refresh_map_cards(ui)


static func refresh_map_cards(ui: Control) -> void:
	for i in range(ui.map_cards.size()):
		var button: Button = ui.map_cards[i]
		var chosen: bool=VisualAssets.MAPS[i]==ui.selected_map
		button.set_pressed_no_signal(chosen)
		button.disabled=ui.match_busy or ui.activity_busy
		MatchmakingDesign.paint_map(button,chosen)
