extends RefCounted

const ClubNames = preload("res://scripts/game_data.gd")

const Stats = preload("res://scripts/pro_stats.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Assets = preload("res://scripts/visual_assets.gd")
const Modes = preload("res://scripts/profile_mode_stats.gd")
const FACEIT_ACCENT := Color("#ff9d59")
const DM_ACCENT := Color("#55e6bd")
const AIM_ACCENT := Color("#c0a3ff")
const WHITE := Color("#e2eaf3")
const MUTED := Color("#9aa9bb")
const CYAN := Color("#44d4de")

static func loc(ui, en: String, ru: String) -> String:
	return ru if ui.ui_language == "ru" else en

static func blocked(ui) -> bool:
	return ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting

# All three shortcuts are real buttons. Their contents are paint-only;
# hover never moves the hit rectangle or changes the surrounding layout.
static func _skin(accent: Color, fill: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_border_width_all(1)
	s.border_width_left=3
	s.set_corner_radius_all(8)
	s.content_margin_left=8
	s.content_margin_right=8
	s.content_margin_top=6
	s.content_margin_bottom=6
	return s

static func _label(text: String, size_value: int, tint: Color) -> Label:
	var l := Label.new()
	l.text=text
	l.add_theme_font_size_override("font_size",size_value)
	l.add_theme_color_override("font_color",tint)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text=true
	return l

static func _pulse(button: Button, skin: StyleBoxFlat, arrow: Label, accent: Color, on: bool, animate: bool, tween_slot: Array[Tween]) -> void:
	if not is_instance_valid(button) or not is_instance_valid(arrow) or button.disabled or not button.is_inside_tree() or button.is_queued_for_deletion(): return
	# Each button owns an initialized animation slot, without dynamic metadata.
	if not tween_slot.is_empty():
		var old: Tween=tween_slot[0]
		if old!=null and old.is_valid(): old.kill()
		tween_slot.clear()
	var bg := Color("#142233").lerp(accent,0.18 if on else 0.075)
	var edge := accent if on else accent.darkened(0.48)
	if not animate:
		skin.bg_color=bg
		skin.border_color=edge
		arrow.modulate=Color.WHITE if on else Color(1,1,1,0.72)
		return
	var t := button.create_tween().set_parallel(true)
	t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(skin,"bg_color",bg,0.19)
	t.tween_property(skin,"border_color",edge,0.19)
	t.tween_property(arrow,"modulate",Color.WHITE if on else Color(1,1,1,0.72),0.19)
	tween_slot.append(t)

static func _platform_button(ui, parent: Control, id: String, key: String, title: String, subtitle: String, accent: Color, unavailable: bool) -> void:
	var button := Button.new()
	button.name={"FACEIT":"CharacterOpenFaceit","CYBERSHOKE":"CharacterOpenCybershoke","AIM":"CharacterOpenAim","LINK":"CharacterOpenLink"}[key]
	button.custom_minimum_size=Vector2(190,60)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.disabled=blocked(ui) or unavailable
	button.mouse_default_cursor_shape=Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	button.tooltip_text=title+" · "+subtitle
	button.set_meta("profile_id",id)
	button.set_meta("platform",key)
	var normal := _skin(accent,Color("#142233").lerp(accent,0.075),accent.darkened(0.48))
	for state in ["normal","hover"]:
		button.add_theme_stylebox_override(state,normal)
	var down := _skin(accent,Color("#142233").lerp(accent,0.28),accent.lightened(0.12))
	button.add_theme_stylebox_override("pressed",down)
	button.add_theme_stylebox_override("hover_pressed",down)
	button.add_theme_stylebox_override("disabled",_skin(accent,Color("#111b28"),Color("#344351")))
	var focus := _skin(accent,Color.TRANSPARENT,accent.lightened(0.25))
	focus.draw_center=false
	button.add_theme_stylebox_override("focus",focus)
	parent.add_child(button)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,8)
	button.add_child(margin)
	var row := HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",7)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	var icon := Assets.view(Assets.nav_icon("FACEIT" if key=="FACEIT" else ("TRAINING" if key=="CYBERSHOKE" else ("LINK" if key=="LINK" else "AIM"))),Vector2(22,22))
	icon.modulate=accent if not button.disabled else MUTED
	icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.mouse_filter=Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation",1)
	row.add_child(words)
	words.add_child(_label(title,14,accent if not button.disabled else MUTED))
	words.add_child(_label(subtitle,11,WHITE if not button.disabled else MUTED))
	var arrow := _label("↗",17,accent if not button.disabled else MUTED)
	arrow.custom_minimum_size.x=18
	arrow.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	arrow.modulate=Color(1,1,1,0.72)
	row.add_child(arrow)
	var tween_slot: Array[Tween]=[]
	button.mouse_entered.connect(func(): _pulse(button,normal,arrow,accent,true,bool(ui.animate_pages),tween_slot))
	button.mouse_exited.connect(func(): _pulse(button,normal,arrow,accent,button.has_focus(),bool(ui.animate_pages),tween_slot))
	button.focus_entered.connect(func(): _pulse(button,normal,arrow,accent,true,bool(ui.animate_pages),tween_slot))
	button.focus_exited.connect(func(): _pulse(button,normal,arrow,accent,button.is_hovered(),bool(ui.animate_pages),tween_slot))
	button.pressed.connect(open_platform.bind(ui,id,key,unavailable))

static func faceit_button(ui, parent: Control, p: Dictionary) -> void:
	var id := str(p["id"])
	var signed := Accounts.signed_in(ui.career)
	var unavailable := id!="you" and bool(p.get("faceit_no_account",false))
	var visible_modes: bool=Modes.accessible(p) and (not ui.faceit_workspace or load("res://scripts/link_faceit_connections.gd").person_fields_visible(ui.career,p))
	var strip := VBoxContainer.new()
	strip.name="CharacterPlatformLinks"
	strip.add_theme_constant_override("separation",5)
	parent.add_child(strip)
	strip.add_child(_label(loc(ui,"PLAYER PLATFORMS","ПЛАТФОРМЫ ИГРОКА"),11,MUTED))
	var grid := HFlowContainer.new()
	grid.name="CharacterPlatformGrid"
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",6)
	strip.add_child(grid)
	var faceit_note := loc(ui,"Ranked profile","Рейтинг и матчи") if signed else loc(ui,"Sign in first","Сначала войти")
	if unavailable: faceit_note=loc(ui,"No account","Нет аккаунта")
	if ui.faceit_workspace: faceit_note=loc(ui,"Current platform","Текущая платформа")
	var link_visible: bool=visible_modes and (not ui.faceit_workspace or load("res://scripts/link_sections.gd").faceit_connection(ui.career,p))
	_platform_button(ui,grid,id,"LINK","LINK",loc(ui,"Identity & accounts","Личность и аккаунты") if link_visible else loc(ui,"Not publicly linked","Связь не раскрыта"),Color("#a890ff"),not link_visible)
	_platform_button(ui,grid,id,"FACEIT","FACEIT",faceit_note,FACEIT_ACCENT,unavailable or ui.faceit_workspace)
	_platform_button(ui,grid,id,"CYBERSHOKE","CYBERSHOKE",loc(ui,"DM profile","Профиль DM") if visible_modes else loc(ui,"Not public","Не раскрыт"),DM_ACCENT,not visible_modes)
	_platform_button(ui,grid,id,"AIM","AIM HUB",loc(ui,"Duels & cups","Дуэли и кубки") if visible_modes else loc(ui,"Not public","Не раскрыт"),AIM_ACCENT,not visible_modes)

static func open_platform(ui, id: String, key: String, unavailable: bool = false) -> void:
	if unavailable or blocked(ui) or ui.active_page!="PROFILE" or ui.profile_id!=id: return
	if key=="LINK":
		ui._open_link_identity(id)
		return
	if key=="FACEIT":
		open_faceit(ui,id)
		return
	var person: Dictionary=ui.career if id=="you" else load("res://scripts/faceit_world.gd").profile(ui.career,id)
	if id!="you" and (not Modes.accessible(person) or (ui.faceit_workspace and not load("res://scripts/link_faceit_connections.gd").person_fields_visible(ui.career,person))): return
	# The destination records the source before switching workspaces.
	ui.clock_running=false
	ui.clock_accumulator=0.0
	ui.set_meta("platform_transition",key)
	if key=="CYBERSHOKE":
		ui._dm_open_platform_profile(id)
	elif key=="AIM":
		ui._aim_open_platform_profile(id)

static func open_faceit(ui, id: String, unavailable: bool = false) -> void:
	if unavailable or blocked(ui) or ui.active_page != "PROFILE" or ui.profile_id != id or ui.faceit_workspace:
		return
	if not Accounts.signed_in(ui.career):
		ui._faceit_enter_site()
		return
	ui._remember_character_platform("FACEIT",id)
	ui.faceit_workspace = true
	ui.faceit_login_required = false
	ui.faceit_tab = "PLAY"
	ui.profile_tab = "FACEIT"
	ui.set_meta("ProfileFACEITView",0)
	ui.profile_return = "LADDER"
	ui.profile_return_scroll = 0
	ui.clock_running = false
	ui.clock_accumulator = 0.0
	ui.social_notice = ""
	ui.set_meta("platform_transition","FACEIT")
	ui._show_page("PROFILE")
	if is_instance_valid(ui.page_scroll): ui.page_scroll.set_deferred("scroll_vertical",0)

# A compact pre-debut state, not fake zero-valued match metrics.
static func empty_pro(ui,parent: Control,current_team: String="",archive_only: bool=false) -> void:
	var frame := PanelContainer.new()
	frame.name="ProfileProEmptyState"
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",_skin(CYAN,Color("#112b35"),Color("#315361")))
	parent.add_child(frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	frame.add_child(row)
	var badge := VBoxContainer.new()
	badge.custom_minimum_size.x=48
	badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	badge.add_theme_constant_override("separation",1)
	row.add_child(badge)
	var count := _label("00",24,CYAN)
	count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(count)
	var unit := _label(loc(ui,"MAPS","КАРТ"),10,MUTED)
	unit.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(unit)
	var words := VBoxContainer.new()
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation",3)
	row.add_child(words)
	var known_archive_only := archive_only or not current_team.is_empty()
	var title := _label(loc(ui,"NO OFFICIAL MAPS IN ARCHIVE","НЕТ ОФИЦИАЛЬНЫХ КАРТ В АРХИВЕ") if known_archive_only else loc(ui,"AWAITING FIRST OFFICIAL MAP","ДО ПЕРВОЙ ОФИЦИАЛЬНОЙ КАРТЫ"),13,WHITE)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title.clip_text=false
	words.add_child(title)
	var detail := _label(loc(ui,"Rating and match history will appear after the first official result.","Рейтинг и история появятся после первой официальной карты.") if not known_archive_only else loc(ui,"Only recorded official results are shown.","Здесь отображаются только записанные официальные результаты."),12,MUTED)
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail.clip_text=false
	words.add_child(detail)

static func pro_card(ui, parent: Control, p: Dictionary, current_team: String, recorded_maps: Variant=null) -> void:
	var id := str(p["id"])
	# A public smurf must not reveal the owner's professional identity.
	if bool(p.get("is_alias",false)) or id.begins_with("npc_alt_"):
		return
	var card: VBoxContainer = ui._card(parent,loc(ui,"PRO STATS · TEAM MATCHES","ПРО-СТАТИСТИКА · КОМАНДНЫЕ МАТЧИ"),"",0)
	card.name = "CharacterProStats"
	var played: Array = recorded_maps if recorded_maps is Array else Stats.player_maps(Stats.filtered(ui.career),id)
	if played.is_empty():
		var empty_metrics := VBoxContainer.new()
		empty_metrics.name="CharacterProMetrics"
		card.add_child(empty_metrics)
		empty_metrics.set_meta("pro_maps",0)
		empty_metrics.set_meta("pro_team","")
		empty_pro(ui,empty_metrics,current_team,p.has("retired_day"))
		return
	var hint: Label = ui._label(loc(ui,"Official competitive maps only · available archive","Только официальные карты · доступный архив"),12,MUTED,false)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(hint)
	var tags: Array[String] = [""]
	for entry in played:
		var tag := _team(entry)
		if not tag.is_empty() and not tags.has(tag):
			tags.append(tag)
	if not current_team.is_empty() and not tags.has(current_team):
		tags.append(current_team)
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation",10)
	card.add_child(filter_row)
	filter_row.add_child(ui._label(loc(ui,"TEAM","КОМАНДА"),13,MUTED,true))
	var choice := OptionButton.new()
	choice.name = "CharacterProTeamFilter"
	choice.custom_minimum_size.y = 30
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.add_item(loc(ui,"All recorded teams","Все команды"))
	for tag in tags.slice(1):
		choice.add_item(ClubNames.club_display_name(tag) + (loc(ui," · current"," · текущая") if tag == current_team else ""))
		Assets.club_option(choice,choice.item_count-1,str(tag))
	choice.disabled = tags.size() == 1
	filter_row.add_child(choice)
	var metrics := VBoxContainer.new()
	metrics.name = "CharacterProMetrics"
	card.add_child(metrics)
	choice.item_selected.connect(func(index: int): _render(ui,metrics,played,tags[index]))
	# Keep all career records visible by default; filter any actual historical club.
	_render(ui,metrics,played,"")

static func _team(entry: Dictionary) -> String:
	var m: Dictionary = entry["match"]
	return str(m["a"] if int(entry["row"][Stats.SIDE]) == 0 else m["b"])

# Semantic colors are presentation only; never alter recorded statistics.
static func _stat_ink(value: float, thresholds: Array) -> Color:
	var colors := [Color("#ef7885"),Color("#e9ad72"),Color("#aabed1"),Color("#62d5a5"),Color("#91f5bd")]
	var band := 0
	for boundary in thresholds:
		if value>=float(boundary): band+=1
	return colors[band]

static func _render(ui, parent: Control, played: Array, tag: String) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	var subset: Array = []
	for entry in played:
		if tag.is_empty() or _team(entry) == tag:
			subset.append(entry)
	parent.set_meta("pro_maps",subset.size())
	parent.set_meta("pro_team",tag)
	var s := Stats.player_summary(subset)
	if s.is_empty():
		var empty: Label = ui._label(loc(ui,"No official team maps recorded yet.","Официальных командных карт пока нет."),13,MUTED,false)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(empty)
		return
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	parent.add_child(grid)
	var wr := 100.0 * float(s["wins"]) / float(s["maps"])
	for spec in [[loc(ui,"MAPS","КАРТЫ"),str(s["maps"]),CYAN],["RATING","%.2f"%float(s["rating"]),_stat_ink(float(s["rating"]),[0.85,1.0,1.15,1.35])],["K/D","%.2f"%float(s["kd"]),_stat_ink(float(s["kd"]),[0.75,0.95,1.15,1.5])],["ADR","%.1f"%float(s["adr"]),_stat_ink(float(s["adr"]),[55.0,70.0,85.0,105.0])],["KAST","%.1f%%"%float(s["kast"]),_stat_ink(float(s["kast"]),[55.0,65.0,75.0,85.0])],["WR","%.1f%%"%wr,_stat_ink(wr,[35.0,45.0,55.0,65.0])]]:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size.x = 104
		var ink: Color=spec[2]
		var skin: StyleBoxFlat=ui._make_style(Color("#102131").lerp(ink,0.07),Color("#274154").lerp(ink,0.35),7)
		skin.border_width_left=3
		tile.add_theme_stylebox_override("panel",skin)
		grid.add_child(tile)
		var inset := MarginContainer.new()
		for side in ["top","bottom","left","right"]:
			inset.add_theme_constant_override("margin_"+side,8)
		tile.add_child(inset)
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation",3)
		inset.add_child(cell)
		cell.add_child(ui._label(str(spec[0]),13,MUTED,true))
		cell.add_child(ui._label(str(spec[1]),25,ink,true))
	parent.add_child(ui._label(("K / D / A: %d / %d / %d") % [s["kills"],s["deaths"],s["assists"]],12,MUTED,false))
