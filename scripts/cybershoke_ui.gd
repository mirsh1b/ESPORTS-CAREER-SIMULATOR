extends RefCounted

const ViewportFit = preload("res://scripts/ui_viewport_fit.gd")
const Identity = preload("res://scripts/dm_visual_identity.gd")
const LoadoutArt = preload("res://scripts/dm_loadout_art.gd")
const ProfileHover = preload("res://scripts/profile_hover.gd")

const AgeUI = preload("res://scripts/player_age_ui.gd")
const World = preload("res://scripts/faceit_world.gd")
const UISizes = preload("res://scripts/interface_ui.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const DM = preload("res://scripts/cybershoke.gd")
const DMArena = preload("res://scripts/dm_view/arena.gd")
const DMImpacts = preload("res://scripts/dm_view/impact_layer.gd")
const DMScores = preload("res://scripts/dm_view/scoreboard.gd")
enum ScorePatch { FULL, SORT, DONE }
const DuelStats = preload("res://scripts/dm_duel_stats.gd")
const ProgressUI = preload("res://scripts/dm_progress_ui.gd")
const SessionClock = preload("res://scripts/dm_session_clock.gd")
const SessionReport = preload("res://scripts/dm_session_report.gd")
const SessionReportUI = preload("res://scripts/dm_session_report_ui.gd")
const Period = preload("res://scripts/dm_period_view.gd")
const RhythmView = preload("res://scripts/dm_rhythm_view.gd")
const RecordView = preload("res://scripts/dm_record_view.gd")
const Compare = preload("res://scripts/dm_comparison.gd")
const RivalView = preload("res://scripts/dm_rival_view.gd")
const ProfileView = preload("res://scripts/dm_profile_view.gd")
const ContactView = preload("res://scripts/dm_contact_view.gd")
const StandingView = preload("res://scripts/dm_standing_view.gd")
const CareerDM = preload("res://scripts/dm_career.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Dates = preload("res://scripts/career_dates.gd")
const CareerChart = preload("res://scripts/dm_progress_chart.gd")
const SharedSkin = preload("res://scripts/interface_ui.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Contracts = preload("res://scripts/career_contract_data.gd")
const Studio = preload("res://scripts/dm_studio.gd")
const BG := Studio.BG
const PANEL := Studio.SURFACE
const ALT := Studio.TILE
const EDGE := Studio.EDGE
const ICE := Studio.ICE
const WHITE := Studio.INK
const MUTED := Studio.MUTE
const GREEN := Studio.MINT
static var cached_theme: Theme

static func localize(_ui, ru: String, _en: String) -> String:
	return ru

static func style(fill: Color, edge: Color = EDGE, pad: int = 8) -> StyleBoxFlat:
	return Studio.slab(fill,edge,pad)

static func platform_theme() -> Theme:
	if cached_theme!=null:
		return cached_theme
	var t := Theme.new()
	t.default_font_size = UISizes.FONT_BODY
	t.default_font = UISizes.make_theme().default_font
	SharedSkin.apply_control_skin(t,BG,ALT,EDGE,GREEN,WHITE,MUTED)
	for kind in ["Button","OptionButton"]:
		t.set_stylebox("normal",kind,style(ALT))
		t.set_stylebox("hover",kind,style(Color("#20453f"),ICE))
		t.set_stylebox("pressed",kind,style(Color("#20453f"),ICE))
		t.set_stylebox("disabled",kind,style(PANEL))
		t.set_color("font_color",kind,WHITE)
		t.set_color("font_disabled_color",kind,MUTED)
	t.set_color("font_color","Label",WHITE)
	t.set_stylebox("panel","PanelContainer",style(PANEL))
	t.set_stylebox("panel","Tree",style(BG,EDGE,3))
	t.set_constant("v_separation","Tree",2)
	t.set_stylebox("background","ProgressBar",style(ALT,ALT,0))
	t.set_stylebox("fill","ProgressBar",style(GREEN,GREEN,0))
	cached_theme = t
	return t

static func label(value: String, size: int = 14, color: Color = WHITE, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size",maxi(size,14))
	l.add_theme_color_override("font_color",color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.tooltip_text=value
	return l

static func server_strong(value: String, size: int, tint: Color=WHITE, wrap: bool=false) -> Label:
	var l := label(value,size,tint,wrap)
	l.add_theme_font_override("font",UISizes.strong_font(UISizes.make_theme().default_font))
	return l

# Cached existing vector icons, no per-frame drawing or extra asset loads.
static func server_icon(parent: Control,key: String,tint: Color,dimension: int=20) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture=Art.nav_icon(key)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(dimension,dimension)
	icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	icon.modulate=tint
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

static func server_button_skin(b: Button,primary: bool) -> void:
	var fill := Color("#13dfc1") if primary else ALT
	var edge := Color("#39ffe2") if primary else EDGE
	var normal := style(fill,edge,7)
	normal.set_corner_radius_all(9)
	normal.shadow_color=Color(0.06,0.93,0.79,0.24) if primary else Color.TRANSPARENT
	normal.shadow_size=5 if primary else 0
	var hover := style(Color("#60ffe7") if primary else Color("#2a3a50"),edge.lightened(0.12),7)
	hover.set_corner_radius_all(9)
	var pressed := style(Color("#0ab89e") if primary else Color("#25354c"),edge,7)
	pressed.set_corner_radius_all(9)
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",hover)
	b.add_theme_stylebox_override("pressed",pressed)
	b.add_theme_stylebox_override("hover_pressed",pressed)
	b.add_theme_stylebox_override("disabled",style(BG,Color("#2b384d"),7))
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,Color("#06211f") if primary else WHITE)
	b.add_theme_color_override("font_disabled_color",MUTED)
	b.add_theme_font_override("font",UISizes.strong_font(UISizes.make_theme().default_font))
	b.add_theme_font_size_override("font_size",19 if primary else 15)
	b.custom_minimum_size.y=44 if primary else 38
	b.icon=Art.nav_icon("AIM" if primary else "ROSTER")
	b.add_theme_constant_override("icon_max_width",20)
	for state in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
		b.add_theme_color_override(state,Color("#06211f") if primary else Color("#c4d2e7"))

static func stack(parent: Control, gap: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation",gap)
	parent.add_child(v)
	return v

static func row(parent: Control, gap: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	parent.add_child(h)
	return h

static func panel(parent: Control, title: String = "", edge: Color = EDGE) -> VBoxContainer:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card := style(PANEL,edge.lerp(ICE,0.22) if not title.is_empty() else edge,10)
	if not title.is_empty(): card.border_width_left=3
	box.add_theme_stylebox_override("panel",card)
	parent.add_child(box)
	var v := stack(box)
	if not title.is_empty():
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation",7)
		v.add_child(header)
		var marker := ColorRect.new()
		marker.color=edge.lerp(ICE,0.6)
		marker.custom_minimum_size=Vector2(7,7)
		marker.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
		header.add_child(marker)
		var heading := server_strong(title,18,WHITE,true)
		heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		header.add_child(heading)
		v.add_child(HSeparator.new())
	return v

static func action(parent: Control, title: String, callback: Callable, key: String = "", primary: bool = false) -> Button:
	var b := Button.new()
	b.name = key if not key.is_empty() else "Action"
	b.text = title
	b.custom_minimum_size.y = UISizes.BUTTON_HEIGHT
	b.clip_text = true
	b.tooltip_text = title
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary: Studio.primary(b)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

static func style_name(ui, style_id: String) -> String:
	return str({"BALANCED":"Смешанный","TAP":"Тапы / HS","SPRAY":"Контроль спрея","FLICK":"Флики / реакция","MOVEMENT":"Стрейф / стоп"}.get(style_id,style_id))

static func skill_name(ui, key: String) -> String:
	return str({"aim":"Аим","reaction":"Реакция","spray":"Спрей","movement":"Движение","crosshair":"Прицел"}.get(key,key))

static func _why(ui, reason: String) -> String:
	return str({"AIM_CUP":"Забронирован кубок AIM. Заявку можно снять в AIM HUB до старта.","ENERGY":"Нет энергии. Нужен отдых.","FATIGUE":"Слишком высокая усталость.","CLUB":"Скоро матч клуба.","AMATEUR_CUP":"Скоро матч любительского кубка.","INJURED":"Травма. Нужен отдых."}.get(reason,""))

static func membership_color(plan: String) -> Color:
	match plan:
		"PREMIUM": return Color("#bda2ff")
		"ELITE": return Color("#ffcf83")
		"PRO": return Color("#72e4cf")
	return Color("#a4a8ba")

static func membership_fill(plan: String) -> Color:
	match plan:
		"PREMIUM": return Color("#312344")
		"ELITE": return Color("#3d2c19")
		"PRO": return Color("#123b37")
	return Color("#282a34")

static func membership_badge(parent: Control,plan: String) -> Label:
	var badge := server_strong("CYBERSHOKE  "+plan,16,membership_color(plan))
	badge.name="DMBadge_"+plan
	badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_stylebox_override("normal",style(membership_fill(plan),membership_color(plan),5))
	parent.add_child(badge)
	return badge

static func career_status_color(value: String) -> Color:
	if value=="T1 PRO": return Color("#e8b968")
	if value=="T2 PRO": return Color("#8bc8e8")
	if value=="T3 PRO": return Color("#b6a2e8")
	if value=="ACADEMY": return Color("#86cba4")
	return Color("#9aaabd")

static func career_status_fill(value: String) -> Color:
	var ink:=career_status_color(value)
	return Color(ink.r*0.19,ink.g*0.19,ink.b*0.19,1.0)

static func career_status_badge(parent: Control,value: String) -> Label:
	var ink:=career_status_color(value)
	var mark:="◆  " if value.ends_with("PRO") else ("✦  " if value=="ACADEMY" else "○  ")
	var badge:=label(mark+value,16,ink)
	badge.name="DMCareerStatus_"+value.replace(" ","_")
	badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var skin:=style(career_status_fill(value),ink,6)
	skin.border_width_bottom=2
	badge.add_theme_stylebox_override("normal",skin)
	parent.add_child(badge)
	return badge

static func display_status_color(value: String) -> Color:
	var career:=value.split(" · ")[0]
	return career_status_color(career) if career in ["T1 PRO","T2 PRO","T3 PRO","ACADEMY","FREE AGENT"] else membership_color(career)

static func display_status_fill(value: String) -> Color:
	var career:=value.split(" · ")[0]
	return career_status_fill(career) if career in ["T1 PRO","T2 PRO","T3 PRO","ACADEMY","FREE AGENT"] else membership_fill(career)

static func build(ui,sync_roster: bool = true) -> void:
	var c: Dictionary = ui.career
	var s := DM.state(c)
	# The calendar owns roster mutations while it settles a world step.
	# The ordinary post-step refresh reads the committed rows in place.
	if sync_roster and not c.has(Calendar.Checkpoint.CALENDAR_KEY):
		DM.sync(c,DM.stamp(c),ui.party_ids)
	var root: VBoxContainer = ui.page_container
	root.set_meta(&"dm_server_controls", {})
	root.theme = platform_theme()
	# One wrapping platform header, like the reference. All existing routes remain.
	var top := HFlowContainer.new()
	top.name="DMPlatformHeader"
	top.add_theme_constant_override("h_separation",6)
	top.add_theme_constant_override("v_separation",3)
	root.add_child(top)
	var brand := row(top,0)
	brand.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var mark := Studio.new()
	mark.custom_minimum_size=Vector2(38,34)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	brand.add_child(mark)
	Studio.copy(brand,"CYBER",20,WHITE,true)
	Studio.copy(brand,"SHOKE",20,GREEN,true)
	brand.custom_minimum_size.x=178
	var items := [
		["SERVERS","Серверы"],
		["RECORDS","Рекорды"],["SEASON","Рейтинг"],["PROFILES","Профили DM"],
		["PERSONAL","Моя статистика"],["ANALYTICS","Аналитика"],["COACH","COACH"],
		["SUBSCRIPTIONS","Подписки"],
	]
	for info in items:
		var b := _nav_button(ui,top,info)
		b.disabled=ui.activity_busy or ui.match_busy
		if b.disabled: b.tooltip_text="Сначала заверши текущее действие."
	var spacer := Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var development := action(top,"Навыки и форма ↗",Callable(ui,"_open_career_page").bind("TRAINING"),"DMDevelopment")
	development.size_flags_horizontal=Control.SIZE_FILL
	development.custom_minimum_size=Vector2(166,38)
	development.add_theme_font_size_override("font_size",15)
	development.disabled=ui.activity_busy or ui.match_busy
	if development.disabled: development.tooltip_text="Сначала заверши текущее действие."
	var current_plan:=DM.status(c)
	var plan := server_strong("",15,membership_color(current_plan))
	plan.name = "DMPlan"
	plan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plan.custom_minimum_size.x = 234
	plan.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	plan.add_theme_stylebox_override("normal",style(membership_fill(current_plan),membership_color(current_plan),5))
	top.add_child(plan)
	studio_rule(root)
	if ui.dm_tab=="PROFILES":
		_build_platform_profile(ui,root,s)
	elif ui.dm_tab=="SEASON":
		_build_season(ui,root,s)
	elif ui.dm_tab=="COACH":
		_build_coach(ui,root,s)
	elif ui.dm_tab=="RECORDS":
		_build_records(ui,root)
	elif ui.dm_tab=="PERSONAL":
		_build_personal(ui,root,s)
	elif ui.dm_tab=="ANALYTICS":
		_build_duel_analytics(ui,root)
	elif ui.dm_tab=="SUBSCRIPTIONS":
		_build_subscriptions(ui,root)
	else:
		_build_servers(ui,root,s)
	refresh(ui)

static func _nav_button(ui,parent: Control,info: Array) -> Button:
	var selected: bool=ui.dm_tab==info[0]
	var b := action(parent,str(info[1]),Callable(ui,"_dm_tab").bind(str(info[0])),"DMTab_"+str(info[0]))
	b.size_flags_horizontal=Control.SIZE_FILL
	b.custom_minimum_size.y=38
	b.add_theme_font_size_override("font_size",UISizes.TextReadability.CONTROL_TEXT)
	b.add_theme_font_override("font",UISizes.strong_font(UISizes.make_theme().default_font))
	var key: String={"SERVERS":"AIM","RECORDS":"LADDER","PERSONAL":"STATS","ANALYTICS":"STATS","PROFILES":"ROSTER","SEASON":"LADDER","COACH":"TRAINING","SUBSCRIPTIONS":"CAREER"}.get(str(info[0]),"AIM")
	b.icon=Art.nav_icon(key)
	b.add_theme_constant_override("icon_max_width",18)
	b.add_theme_constant_override("h_separation",6)
	var font := b.get_theme_font("font")
	b.custom_minimum_size.x=ceili(font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x+43)
	var skin := style(Color("#12332f") if selected else BG,GREEN,6)
	skin.set_border_width_all(0)
	skin.border_width_bottom=2 if selected else 0
	skin.set_corner_radius_all(4)
	b.add_theme_stylebox_override("normal",skin)
	b.add_theme_stylebox_override("hover",style(ALT,GREEN,6))
	b.add_theme_color_override("font_color",GREEN if selected else MUTED)
	b.add_theme_color_override("icon_normal_color",GREEN if selected else MUTED)
	return b

static func _map_picker_allowed(ui) -> bool:
	return bool(ui._dm_can_browse_servers()) if ui.has_method("_dm_can_browse_servers") else (not ui.activity_busy and not ui.match_busy)

static func _server_tile_style(frame: PanelContainer, button: Button, selected: bool, connected: bool, home_name: String, home: bool) -> void:
	var tile_skin := style(Color("#1b353b") if selected else PANEL,Color("#21e6d3") if selected else EDGE,7)
	tile_skin.set_corner_radius_all(9)
	tile_skin.border_width_left=2 if selected else 1
	frame.add_theme_stylebox_override("panel",tile_skin)
	var tile_button := style(Color("#12372d") if selected else ALT,Color("#21f47b") if selected else EDGE,3)
	tile_button.set_corner_radius_all(5)
	button.add_theme_stylebox_override("normal",tile_button)
	button.add_theme_stylebox_override("disabled",tile_button)
	button.add_theme_color_override("font_disabled_color",Color("#b2ffd0") if selected else MUTED)
	if not connected:
		button.text = "✓ Выбран" if selected else "Открыть ›"
		button.tooltip_text = ""
	elif home:
		button.text = "✓ Мой сервер" if selected else "Мой сервер ›"
		button.tooltip_text = "Состав твоей текущей игры на "+home_name+"."
	else:
		button.text = "✓ Просмотр" if selected else "Смотреть ›"
		button.tooltip_text = "Состав и счёт этой карты. Ты остаёшься на "+home_name+"." if not home_name.is_empty() else "Смотреть состав и счёт, оставаясь на текущем сервере."

static func _sync_map_picker(ui, root: Control, restyle := false) -> void:
	var allowed := _map_picker_allowed(ui)
	var key := Vector2i(int(ui.dm_server),1 if allowed else 0)
	if not restyle and root.get_meta(&"dm_picker_availability",Vector2i(-1,-1))==key: return
	root.set_meta(&"dm_picker_availability",key)
	var home := -1
	var home_name := ""
	if restyle:
		var active: Dictionary = ui.career.get("cybershoke",{}).get("session",{})
		home = int(active.get("server",-1))
		if home>=0 and home<DM.MAPS.size(): home_name = str(DM.Maps.TITLES[home])
	for index in DM.MAPS.size():
		var button := _server_control(root,"DMServer%d"%index) as Button
		if not is_instance_valid(button): continue
		var selected := index==int(ui.dm_server)
		button.disabled = not allowed or selected
		if restyle:
			var frame := _server_control(root,"DMServerCard%d"%index) as PanelContainer
			if is_instance_valid(frame): _server_tile_style(frame,button,selected,true,home_name,index==home)
			var art := _server_control(root,"DMMapPlate_"+str(DM.MAPS[index]).to_upper()) as TextureRect
			if is_instance_valid(art): art.modulate = Color.WHITE if selected else Color(0.82,0.87,0.93)

static func _map_status(ui,active: Dictionary,connected: bool) -> String:
	if not connected: return "● ОЖИДАНИЕ СЛОТА" if ui.dm_waiting else "Без ограничений ELO · FFA"
	var home := int(active.get("server",-1))
	if home>=0 and home<DM.MAPS.size() and home!=int(ui.dm_server):
		return "● В ИГРЕ · "+str(DM.Maps.TITLES[home])
	return "● В ИГРЕ"

static func _preview_header(ui, root: Control, active: Dictionary, selected: Dictionary) -> void:
	var home := int(active.get("server",-1))
	var browsing := int(ui.dm_server)!=home
	var selected_name := str(DM.MAPS[ui.dm_server])
	var title := _server_control(root,"DMRosterTitle") as Label
	if is_instance_valid(title): title.text = selected_name.to_upper()+"  /  LIVE"
	var chip := _server_control(root,"DMViewedClock") as Label
	if is_instance_valid(chip):
		chip.text = _viewed_clock(int(selected.get("last",-1))) if browsing else "● В ИГРЕ"
		chip.custom_minimum_size.x = 152 if browsing else 98
		chip.tooltip_text = ("Срез счёта выбранной карты. Твоя сессия остаётся на "+str(DM.Maps.TITLES[home])+".") if browsing else ""
	var status := _server_control(root,"DMStatus") as Label
	if is_instance_valid(status): status.text = _map_status(ui,active,true)
	var leave := _server_control(root,"DMLeave") as Button
	if is_instance_valid(leave): leave.text = ("Покинуть "+str(DM.Maps.TITLES[home])) if browsing else "Покинуть сервер"
	var standby := _server_control(root,"DMRosterStandby") as PanelContainer
	if is_instance_valid(standby):
		var background := standby.get_node_or_null("Background") as TextureRect
		if is_instance_valid(background): background.texture = Art.map_art(selected_name)

static func preview_server(ui, index: int) -> void:
	if not ui.activity_busy or not _map_picker_allowed(ui) or ui.active_page!="CYBERSHOKE" or ui.dm_tab!="SERVERS": return
	var root: Control = ui.page_container
	if not is_instance_valid(root) or root.is_queued_for_deletion(): return
	var tree := _server_control(root,"DMScoreboard") as Tree
	if not is_instance_valid(tree) or tree.is_queued_for_deletion(): return
	var panel_root := tree.get_parent() as Control
	if not is_instance_valid(panel_root) or not panel_root.is_visible_in_tree(): return
	var state: Dictionary = ui.career.get("cybershoke",{})
	var active: Dictionary = state.get("session",{})
	var servers: Array = state.get("servers",[])
	var home := int(active.get("server",-1))
	if home<0 or home>=DM.MAPS.size() or home>=servers.size(): return
	if index<0 or index>=DM.MAPS.size() or index>=servers.size(): return
	if not servers[index] is Dictionary or not servers[index].get("rows") is Array: return
	# Keep the existing arena/ledger attached to active.server. Only the
	# toolbar and classic table use this separate browse selection.
	ui.dm_server = index
	_sync_map_picker(ui,root,true)
	_preview_header(ui,root,active,servers[index])
	_render_roster(ui,tree,state)

static func _build_servers(ui,root: Control,s: Dictionary) -> void:
	var active: Dictionary = s["session"]
	var connected := not active.is_empty()
	var home := int(active.get("server",-1))
	var browsing := connected and home>=0 and home<DM.MAPS.size() and home!=int(ui.dm_server)
	var home_name := str(DM.Maps.TITLES[home]) if connected and home>=0 and home<DM.MAPS.size() else ""
	var can_select := _map_picker_allowed(ui)
	var available_width := UISizes.workspace_size(ui).x
	var server_row: BoxContainer=HBoxContainer.new() if available_width>=880.0 else VBoxContainer.new()
	server_row.add_theme_constant_override("separation",8)
	root.add_child(server_row)
	for i in range(DM.MAPS.size()):
		var selected: bool = ui.dm_server==i
		var card := studio_panel(server_row,ALT if selected else PANEL,GREEN if selected else EDGE,6)
		card.add_theme_constant_override("separation",3)
		var frame := card.get_parent() as PanelContainer
		frame.name = "DMServerCard%d"%i
		var tile := row(card,8)
		if available_width>=1220.0 or server_row is VBoxContainer:
			# Resolve the same 2D art first. Do not rasterize a second
			# fallback thumbnail that would be replaced before drawing.
			var thumbnail_key := str(DM.MAPS[i])
			var thumbnail := Identity.plate(tile,thumbnail_key,selected,Art.map_art(thumbnail_key))
			thumbnail.custom_minimum_size=Vector2(165 if available_width>1700.0 else 109,96)
		var body := stack(tile,3)
		var headline := row(body,4)
		var map_title := server_strong(DM.Maps.TITLES[i],22,WHITE)
		frame.set_meta("map_id",DM.Maps.IDS[i])
		map_title.tooltip_text = DM.Maps.IDS[i]
		map_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		map_title.custom_minimum_size.x=ceili(map_title.get_theme_font("font").get_string_size(map_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+4.0)
		headline.add_child(map_title)
		var count := server_strong("",16,GREEN)
		count.name = "DMCount%d"%i
		count.custom_minimum_size.x = 156
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		headline.add_child(count)
		var seats := row(body,2)
		seats.name = "DMSeats%d"%i
		seats.tooltip_text = "18 обычных + 2 резервных места"
		for slot in range(DM.CAPACITY):
			var cell := ColorRect.new()
			cell.custom_minimum_size = Vector2(0,5)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seats.add_child(cell)
		var access := label("",14,MUTED,false)
		access.mouse_filter=Control.MOUSE_FILTER_STOP
		access.name = "DMAccess%d"%i
		var metrics := label("",14,MUTED,false)
		metrics.name = "DMMetrics%d"%i
		metrics.mouse_filter=Control.MOUSE_FILTER_STOP
		body.add_child(metrics)
		var footer := row(body,4)
		access.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		footer.add_child(access)
		var b := action(footer,"✓ Выбран" if selected else "Открыть ›",Callable(ui,"_dm_select").bind(i),"DMServer%d"%i,selected)
		b.size_flags_horizontal=Control.SIZE_FILL
		b.custom_minimum_size.x=110
		b.custom_minimum_size.y = 31
		b.add_theme_font_size_override("font_size",14)
		_server_tile_style(frame,b,selected,connected,home_name,i==home)
		b.disabled = not can_select or selected
	root.set_meta(&"dm_picker_availability",Vector2i(int(ui.dm_server),1 if can_select else 0))
	var columns: BoxContainer = HBoxContainer.new() if available_width>=1250.0 else VBoxContainer.new()
	columns.add_theme_constant_override("separation",10)
	columns.name = "DMMainColumns"
	root.add_child(columns)
	if not connected and columns is HBoxContainer:
		ViewportFit.attach(ui,columns)
	var roster := panel(columns)
	(roster.get_parent() as Control).size_flags_stretch_ratio = 1.73
	var roster_skin := style(PANEL,EDGE,10)
	roster_skin.set_corner_radius_all(12)
	(roster.get_parent() as PanelContainer).add_theme_stylebox_override("panel",roster_skin)
	roster.add_theme_constant_override("separation",3)
	var roster_header := row(roster,6)
	var roster_title := server_strong(str(DM.MAPS[ui.dm_server]).to_upper()+"  /  "+("LIVE" if connected else "СОСТАВ"),17,WHITE)
	roster_title.name = "DMRosterTitle"
	roster_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	roster_header.add_child(roster_title)
	if connected:
		var stamp := int(s["servers"][ui.dm_server].get("last",-1))
		var live_chip := label(_viewed_clock(stamp) if browsing else "● В ИГРЕ",11,Color("#4deba6"))
		live_chip.add_theme_stylebox_override("normal",style(Color("#102f2d"),Color("#1c6b59"),3))
		live_chip.custom_minimum_size.x=152 if browsing else 98
		live_chip.name = "DMViewedClock"
		live_chip.mouse_filter = Control.MOUSE_FILTER_PASS
		if browsing:
			live_chip.tooltip_text = "Срез счёта выбранной карты. Твоя сессия остаётся на "+str(DM.Maps.TITLES[home])+"."
		roster_header.add_child(live_chip)
	var roster_spacer := Control.new()
	roster_spacer.custom_minimum_size.x=4
	roster_header.add_child(roster_spacer)
	var sorting := OptionButton.new()
	sorting.name = "DMRosterSort"
	sorting.add_item("Убийства / K")
	sorting.add_item("ELO ↓")
	sorting.add_item("ELO ↑")
	sorting.add_item("K/D ↓")
	sorting.add_item("K/D ↑")
	sorting.set_item_disabled(3,not connected)
	sorting.set_item_disabled(4,not connected)
	sorting.select(clampi(int(ui.get_meta("dm_roster_sort",1)),0,4))
	sorting.add_theme_font_size_override("font_size",15)
	for kind in ["normal","hover","pressed"]:
		sorting.add_theme_stylebox_override(kind,style(ALT,EDGE,3))
	roster_header.add_child(sorting)
	sorting.item_selected.connect(func(index: int):
		ui.set_meta("dm_roster_sort",index)
		refresh(ui))
	# Stable column IDs: rank, player, weapon, ELO, level, live metrics, membership.
	var tree := _table(roster,["#","Игрок","Оружие","ELO","Ур."]+(["K","D","K/D","HS%"] if connected else [])+["Статус"],"DMScoreboard",0)
	tree.add_theme_font_size_override("font_size",UISizes.TextReadability.CONTROL_TEXT)
	tree.add_theme_font_size_override("title_button_font_size",UISizes.FONT_SECONDARY)
	tree.add_theme_font_override("title_button_font",UISizes.strong_font(UISizes.make_theme().default_font))
	tree.add_theme_constant_override("v_separation",5)
	tree.add_theme_constant_override("h_separation",5)
	tree.add_theme_color_override("title_button_color",Color("#cfdef0"))
	var table_skin := style(PANEL,EDGE,2)
	table_skin.set_border_width_all(0)
	tree.add_theme_stylebox_override("panel",table_skin)
	var header_skin := style(Color("#202e36"),Color("#354848"),5)
	header_skin.set_border_width_all(0)
	header_skin.set_corner_radius_all(2)
	for kind in ["title_button_normal","title_button_hover","title_button_pressed"]:
		tree.add_theme_stylebox_override(kind,header_skin)
	tree.add_theme_constant_override("draw_guides",0)
	# Keep all 20 slots in sight at the standard viewport. In a short
	# workspace let the roster scroll internally rather than moving actions.
	var row_height := maxi(24,ceili(tree.get_theme_font("font").get_height(tree.get_theme_font_size("font_size"))))+2*tree.get_theme_constant("v_separation")
	var full_height := DM.CAPACITY*row_height+44
	tree.custom_minimum_size.y = minf(full_height,maxf(230,UISizes.workspace_size(ui).y-322))
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.set_column_title_alignment(1,HORIZONTAL_ALIGNMENT_LEFT)
	tree.set_column_title_alignment(2,HORIZONTAL_ALIGNMENT_LEFT)
	tree.select_mode=Tree.SELECT_ROW
	ProfileHover.attach_tree(tree,1,GREEN,true)
	tree.item_mouse_selected.connect(func(_position: Vector2, mouse_button: int):
		if mouse_button!=MOUSE_BUTTON_LEFT: return
		var selected := tree.get_selected()
		if selected!=null:
			ui.call_deferred("_dm_open_platform_profile",str(selected.get_metadata(0))))
	tree.item_activated.connect(func():
		var selected := tree.get_selected()
		if selected!=null: ui.call_deferred("_dm_open_platform_profile",str(selected.get_metadata(0))))
	tree.column_title_clicked.connect(func(column: int, mouse_button: int):
		if mouse_button!=MOUSE_BUTTON_LEFT: return
		if column==3:
			var mode := 2 if int(ui.get_meta("dm_roster_sort",1))==1 else 1
			ui.set_meta("dm_roster_sort",mode)
			sorting.select(mode)
			refresh(ui)
		elif connected and column==5:
			ui.set_meta("dm_roster_sort",0)
			sorting.select(0)
			refresh(ui)
		elif connected and column==7:
			var mode := 4 if int(ui.get_meta("dm_roster_sort",1))==3 else 3
			ui.set_meta("dm_roster_sort",mode)
			sorting.select(mode)
			refresh(ui))
	for i in tree.columns:
		tree.set_column_expand(i,i==1)
	# The readability pass may enlarge the font after the page is built.
	var fit_columns := _fit_roster_columns.bind(tree)
	tree.resized.connect(fit_columns)
	tree.theme_changed.connect(fit_columns)
	_fit_roster_columns(tree)
	var map_name := str(DM.MAPS[ui.dm_server])
	var standby := Studio.banner(roster,"DMRosterStandby",Art.map_art(map_name),"CYBERSHOKE    /    DM","На сервере пока никого","Состав обновится, когда подключатся игроки. Можно выбрать другую карту.")
	standby.custom_minimum_size.y=tree.custom_minimum_size.y
	standby.visible=false
	var info := label("",14,MUTED,true)
	info.name = "DMRosterInfo"
	roster.add_child(info)
	var control := panel(columns)
	(control.get_parent() as Control).size_flags_stretch_ratio = 1.0
	var training_skin := style(PANEL,Color("#354848"),10)
	training_skin.set_corner_radius_all(12)
	training_skin.border_width_top=2
	(control.get_parent() as PanelContainer).add_theme_stylebox_override("panel",training_skin)
	control.add_theme_constant_override("separation",9)
	var training_header := row(control,8)
	server_icon(training_header,"AIM",GREEN,23)
	var heading := server_strong("Настройка тренировки",21,WHITE,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	training_header.add_child(heading)
	control.add_child(HSeparator.new())
	var status := server_strong("",17,GREEN,true)
	status.name = "DMStatus"
	control.add_child(status)
	var loadout := stack(control,4)
	var showcase := PanelContainer.new()
	showcase.name="DMWeaponShowcase"
	showcase.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var showcase_skin := style(Color("#0a2530"),Color("#1cb7a9"),8)
	showcase_skin.set_corner_radius_all(8)
	showcase.add_theme_stylebox_override("panel",showcase_skin)
	loadout.add_child(showcase)
	var lighting := TextureRect.new()
	lighting.name="DMWeaponGlow"
	lighting.texture=LoadoutArt.glow(ui.dm_weapon)
	lighting.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	lighting.stretch_mode=TextureRect.STRETCH_SCALE
	lighting.mouse_filter=Control.MOUSE_FILTER_IGNORE
	showcase.add_child(lighting)
	var exhibit := row(showcase,6)
	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x=172 if available_width>=1450.0 else 136
	identity.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	identity.add_theme_constant_override("separation",2)
	exhibit.add_child(identity)
	identity.add_child(label("СНАРЯЖЕНИЕ",13,MUTED))
	var category := label("",14,GREEN)
	category.name="DMWeaponCategory"
	identity.add_child(category)
	var display_name := server_strong(ui.dm_weapon,27,WHITE,true)
	display_name.name="DMWeaponName"
	identity.add_child(display_name)
	var preview := TextureRect.new()
	preview.name="DMWeaponPreview"
	preview.texture=LoadoutArt.texture(ui.dm_weapon)
	preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size=Vector2(0,118)
	preview.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	exhibit.add_child(preview)
	var selectors := row(loadout,5)
	var weapon := OptionButton.new()
	weapon.clip_text = true
	weapon.name = "DMWeapon"
	weapon.custom_minimum_size.y=34
	weapon.add_theme_font_size_override("font_size",15)
	weapon.add_theme_constant_override("icon_max_width",38)
	weapon.get_popup().add_theme_constant_override("icon_max_width",56)
	weapon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w in DM.WEAPONS:
		weapon.add_icon_item(LoadoutArt.icon(str(w)),str(w))
	weapon.select(DM.WEAPONS.find(ui.dm_weapon))
	weapon.item_selected.connect(Callable(ui,"_dm_weapon_changed"))
	selectors.add_child(weapon)
	var style_picker := OptionButton.new()
	style_picker.clip_text = true
	style_picker.name = "DMStyle"
	style_picker.custom_minimum_size.y=43
	style_picker.add_theme_font_size_override("font_size",15)
	style_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var choices := DM.styles(ui.dm_weapon)
	for x in choices:
		style_picker.add_item(style_name(ui,str(x)))
	style_picker.select(maxi(0,choices.find(ui.dm_style)))
	style_picker.item_selected.connect(Callable(ui,"_dm_style_changed"))
	selectors.add_child(style_picker)
	weapon.disabled = ui.dm_waiting
	style_picker.disabled = ui.dm_waiting
	ProgressUI.duration(ui,control,connected)
	var condition_row := row(control,10)
	var energy_column := stack(condition_row,3)
	var fatigue_column := stack(condition_row,3)
	var energy_header := row(energy_column,5)
	server_icon(energy_header,"TRAINING",GREEN,16)
	var energy := server_strong("",15,GREEN)
	energy.name = "DMEnergy"
	energy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	energy_header.add_child(energy)
	var fatigue_header := row(fatigue_column,5)
	server_icon(fatigue_header,"STATS",Color("#ffb06c"),16)
	var fatigue := server_strong("",15,Color("#ffb06c"))
	fatigue.name="DMFatigue"
	fatigue.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	fatigue_header.add_child(fatigue)
	var bar := ProgressBar.new()
	bar.name = "DMEnergyBar"
	bar.max_value = 100
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.add_theme_stylebox_override("fill",style(GREEN,GREEN,0))
	energy_column.add_child(bar)
	var fatigue_bar := ProgressBar.new()
	fatigue_bar.name="DMFatigueBar"
	fatigue_bar.max_value=100
	fatigue_bar.step=0.0
	fatigue_bar.show_percentage=false
	fatigue_bar.custom_minimum_size.y=8
	fatigue_bar.add_theme_stylebox_override("fill",style(Color("#e9ad83"),Color("#e9ad83"),0))
	fatigue_column.add_child(fatigue_bar)
	var session_box := studio_panel(control,Color("#101a2d"),Color("#354848"),9)
	var session_skin := (session_box.get_parent() as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	if session_skin!=null: session_skin.set_corner_radius_all(10)
	var stats := label("",15,Color("#c5d5e8"),true)
	stats.name = "DMSessionStats"
	if not connected and not ui.dm_waiting and not s["last_session"].is_empty():
		var session_line := row(session_box,6)
		stats.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		stats.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		session_line.add_child(stats)
		var last_visit: Dictionary=s["last_session"]
		var open_summary := func(): SessionReportUI.open_visit(ui,last_visit)
		var visit_link := studio_button(session_line,"Отчёт  ›",open_summary,"DMLastVisitReport")
		visit_link.size_flags_horizontal=Control.SIZE_FILL
		visit_link.custom_minimum_size=Vector2(88,31)
		visit_link.tooltip_text="Открыть отчёт о последней завершённой тренировке"
	else:
		session_box.add_child(stats)
	var numbers := row(session_box,6)
	var live_fields: Array[Label] = []
	for key in ["K","D","K/D","HS%"]:
		var cell := stack(numbers,1)
		cell.add_child(label(key,14,MUTED))
		var value := server_strong("—",28,GREEN if key=="K/D" else WHITE)
		value.name="DMLiveValue"+key.replace("/","").replace("%","")
		live_fields.append(value)
		cell.add_child(value)
	if not connected:
		var last_event := DMArena.take_summary(ui,s["last_session"])
		if not last_event.is_empty():
			var final_contact := label(last_event,15,ICE,true)
			final_contact.name = "DMLastObservedContact"
			session_box.add_child(final_contact)
	var rhythm_line := row(control,6)
	rhythm_line.name="DMRhythmLine"
	server_icon(rhythm_line,"FACEIT",Color("#ff8b9b"),16)
	var rhythm := server_strong("",14,ICE,true)
	rhythm.name = "DMRhythm"
	rhythm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rhythm_line.add_child(rhythm)
	var warmup_line := row(control,6)
	server_icon(warmup_line,"TRAINING",GREEN,16)
	var readiness := server_strong("",14,GREEN,true)
	readiness.name = "DMWarmup"
	readiness.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	warmup_line.add_child(readiness)
	var skill_row := row(control,5)
	for i in range(3):
		var cell := PanelContainer.new()
		cell.name="DMSkillCell%d"%i
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var skin := style(Color("#0b252a"),Color("#206e68"),7)
		skin.set_corner_radius_all(9)
		cell.add_theme_stylebox_override("panel",skin)
		skill_row.add_child(cell)
		var skill_line := row(cell,6)
		server_icon(skill_line,["AIM","STATS","FACEIT"][i],GREEN,20)
		var inner := stack(skill_line,1)
		var skill := label("",14,MUTED)
		skill.name="DMSkillTitle%d"%i
		inner.add_child(skill)
		var value := server_strong("",21,GREEN)
		value.name="DMSkillValue%d"%i
		inner.add_child(value)
	var gains_line := row(control,6)
	server_icon(gains_line,"STATS",MUTED,16)
	var gains := label("",14,MUTED,true)
	gains.name = "DMGains"
	gains.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	gains_line.add_child(gains)
	var notice := label(str(ui.dm_notice),14,MUTED,true)
	notice.name = "DMNotice"
	control.add_child(notice)
	var space := Control.new()
	space.size_flags_vertical=Control.SIZE_EXPAND_FILL
	space.mouse_filter=Control.MOUSE_FILTER_IGNORE
	control.add_child(space)
	if connected or ui.dm_waiting:
		var leave_title := "Покинуть сервер" if connected else "Отменить очередь"
		if browsing: leave_title = "Покинуть "+str(DM.Maps.TITLES[home])
		var leave_handler := "_dm_leave_pressed" if connected and ui.has_method("_dm_leave_pressed") else "_dm_leave"
		var leave := studio_button(control,leave_title,Callable(ui,leave_handler),"DMLeave",true)
		server_button_skin(leave,true)
	else:
		var play := studio_button(control,"Подключиться",Callable(ui,"_dm_enter").bind(false),"DMJoin",true)
		server_button_skin(play,true)
		var pro := action(control,"К про-игроку · ELITE",Callable(ui,"_dm_enter").bind(true),"DMJoinPro")
		server_button_skin(pro,false)
	# Optional drill details belong below the full roster, never above it.
	_program_card(ui,root,s)
	if connected:
		var pulse: Callable = _training_pulse.bind(ui,tree,stats,live_fields)
		if DisplayServer.get_name()=="headless" or ui.get_viewport().disable_3d:
			# No 3D toggle here, but use the very same confirmed live table.
			tree.set_meta("dm_training_pulse",pulse)
			return
		var normal := root.get_children().slice(server_row.get_index())
		var arena := DMArena.new()
		arena.name = "DMObservation"
		arena.streak_audio_enabled = true
		root.add_child(arena)
		root.move_child(arena,server_row.get_index())
		var index := int(active["server"])
		arena.qualify = _arena_badges.bind(ui.career)
		arena.training_live = pulse
		arena.stage_created.connect(_attach_impacts)
		arena.setup(ui,active,s["servers"][index]["rows"],str(DM.MAPS[index]),normal,UISizes.workspace_size(ui),ui.page_scroll)

# The career overlay needs a real camera, and has no work on the roster.
static func _attach_impacts(arena: DMArena) -> void:
	DMImpacts.new().attach(arena)

# Presentation snapshots only. Missing accounts have no badge, not a
# placeholder rank. A human's actual contract is not in player_profile().
static func _arena_badges(display: Array, career: Dictionary) -> void:
	# Presentation snapshots only: no mutation of the settled roster or PBs.
	var platform: Dictionary = career.get("cybershoke",{})
	var classic: Dictionary = platform.get("legends",{})
	var arena: Dictionary = platform.get("arena_records",{}).get("legends",{})
	for row in display:
		row["dm_legend"] = classic.has(str(row.id)) or arena.has(str(row.id))
		var profile: Dictionary = DM._row_profile(career,row)
		if row.id=="you":
			row.pro = DM.career_status(career,{"id":"you"},0).ends_with(" PRO")
			# Never call a migration/ensure routine from a presentation path.
			var accounts: Variant = career.get("faceit_accounts")
			if not accounts is Dictionary or not accounts.get("own") is Dictionary or not accounts.own.has(str(accounts.get("active",""))):
				row.elo = -1
		if not profile.has("elo") or bool(profile.get("faceit_no_account",false)):
			row.elo = -1

static func _fit_roster_columns(tree: Tree) -> void:
	if not tree.is_inside_tree(): return
	var live := tree.columns==10
	var font := tree.get_theme_font("font")
	var px := tree.get_theme_font_size("font_size")
	var padding := 2*tree.get_theme_constant("h_separation")+6
	var digit := 0.0
	for n in 10:
		digit=maxf(digit,font.get_string_size(str(n),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
	# Keep the counters stable through 9999 kills, including a one-death K/D.
	var score := ceili(4*digit)+padding
	var ratio := ceili(6*digit+font.get_string_size(".",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+padding
	var heads := ceili(font.get_string_size("100%",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+padding
	var stats := 2*score+ratio+heads if live else 0
	# Allow for the scrollbar and panel margins before widening optional text.
	var space := tree.size.x-stats-32
	var wide := space>=739
	var widths := [78,152,184,64,38] if wide else [78,106,130,56,34]
	if live: widths.append_array([score,score,ratio,heads])
	widths.append(223 if wide else 118)
	for col in tree.columns:
		tree.set_column_custom_minimum_width(col,widths[col])

static func _table(parent: Control,headers: Array,key: String,height: int) -> Tree:
	var tree := Tree.new()
	tree.name = key
	tree.columns = headers.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	tree.custom_minimum_size.y = height
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(headers.size()):
		tree.set_column_title(i,str(headers[i]))
		tree.set_column_title_alignment(i,HORIZONTAL_ALIGNMENT_LEFT if i==0 else HORIZONTAL_ALIGNMENT_CENTER)
	parent.add_child(tree)
	return tree

# No kills means no observed headshot percentage; do not imply zero accuracy.
static func _live_hs(stat: Dictionary) -> String:
	return DMScores.hs_percent(int(stat.get("k",-1)),int(stat.get("hs",-1)))

static func _cell(item: TreeItem,col: int,value: String,tint: Color = WHITE) -> void:
	item.set_text(col,value)
	item.set_custom_color(col,tint)
	if col>0:
		item.set_text_alignment(col,HORIZONTAL_ALIGNMENT_CENTER)
	item.set_selectable(col,false)

static func _record_picker(parent: Control,values: Array,key: String,selected: int) -> OptionButton:
	var picker := OptionButton.new()
	picker.name = key
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.clip_text = true
	for value in values:
		picker.add_item(str(value))
	picker.select(clampi(selected,0,values.size()-1))
	parent.add_child(picker)
	return picker

const DM_LEGEND_RULES := "DM LEGEND: топ-3 за всё время в Арене и топ-3 в Классике. В каждом зачёте нужны 20 разных игроков, от 1 фрага в рекорде и 5 отрезков по 15 минут при 6+ участниках у каждого претендента."
const DM_PACE_HINT := "Арена: сервер с твоим участием, в том числе в режиме таблицы. Классика: прежние сессии и фоновые серверы. Форматы не смешиваются."

static func _build_records(ui,root: Control) -> void:
	# The outer ScrollContainer supplies the viewport height. Let only the
	# records card and its native Tree consume the remaining space.
	var box := studio_panel(root)
	var frame := box.get_parent() as PanelContainer
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	box.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var heading := row(box,10)
	Studio.title(heading,"Рекорды DM","Лучшие 15 минут при 6+ игроках. Арена и классика считаются отдельно. При равных убийствах выше тот, кто реже погибал.")
	var navigation := stack(heading,4)
	navigation.size_flags_horizontal=Control.SIZE_FILL
	navigation.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var summary := server_strong("",17,GREEN)
	summary.name="DMRecordsSummary"
	summary.custom_minimum_size=Vector2(312,24)
	summary.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	navigation.add_child(summary)
	var filters := row(box,5)
	var saved: Array = ui.get_meta("dm_record_filters",[0,0,0,0,0])
	if saved.size()<4: saved=[0,0,0,0,0]
	var archived := int(saved[2])==4 # Old period selector stored the v1 archive at 4.
	var pace := _record_picker(filters,["Арена","Классика","Архив до ребаланса"],"DMRecordFormat",int(saved[4]) if saved.size()>4 else (2 if archived else 0))
	pace.tooltip_text=DM_PACE_HINT
	var record_maps := RecordView.record_maps(ui.career.get("cybershoke",{}))
	var map_values := ["Все карты"]+record_maps
	if record_maps.has("ANCIENT"): map_values[record_maps.find("ANCIENT")+1]="ANCIENT · история"
	var chosen_map := int(saved[0]) if int(saved[0])<map_values.size() else 0
	var map_picker := _record_picker(filters,map_values,"DMRecordMap",chosen_map)
	var weapon_picker := _record_picker(filters,["Всё оружие"]+Array(DM.WEAPONS),"DMRecordWeapon",int(saved[1]))
	var period_picker := _record_picker(filters,["Всё время","Сегодня","7 дней","30 дней"],"DMRecordPeriod",0 if archived else int(saved[2]))
	var levels := ["Все уровни"]
	for i in range(1,11):
		levels.append("Уровень %d"%i)
	var level_picker := _record_picker(filters,levels,"DMRecordLevel",int(saved[3]))
	level_picker.tooltip_text="Фильтр по официальным уровням FACEIT 1–10. Уровни 11–20 — расширенные игровые ранги внутри уровня 10."
	var focus := studio_layout(ui,box)
	focus.name="DMRecordsFocus"
	_record_highlight(ui,focus,"Leader","Лучший результат",Studio.GOLD)
	_record_highlight(ui,focus,"Own","Твой рекорд",GREEN)
	var tree := _table(box,["Игрок","FACEIT / ELO","Карта","Оружие","K","D","K/D","HS%","Дата"],"DMRecords",180)
	tree.set_meta("dm_record_maps",record_maps)
	var jump := func(page: int):
		_render_records(ui,tree,summary,ui.get_meta("dm_record_filters",[0,0,0,0,0]),page)
	RecordView.build_pager(navigation,jump)
	tree.size_flags_vertical=Control.SIZE_EXPAND_FILL
	studio_tree(tree)
	tree.select_mode=Tree.SELECT_ROW
	ProfileHover.attach_tree(tree,0,GREEN,false)
	tree.set_column_expand_ratio(0,3)
	for col in range(1,tree.columns): tree.set_column_expand_ratio(col,1)
	# Reserve space for the badge and four-digit ELO without shifting the
	# column indices used by profile clicks, comparison and saved filters.
	tree.set_column_custom_minimum_width(1,108)
	tree.set_column_expand_ratio(1,1)
	# Keep the records viewport stable even if the current filter has no rows.
	var empty_result := Studio.banner(tree,"DMRecordsEmpty",null,"DM    /    15 МИНУТ","Рекордов по этим условиям нет","Нужно 15 минут подряд при 6+ игроках. Прежние результаты доступны в «Классике» и архиве.")
	empty_result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	empty_result.visible=false
	var help := label("Ник открывает профиль. Выбери результат, чтобы сравнить его со своим лучшим за 30 дней.\n"+DM_LEGEND_RULES,14,MUTED,true)
	help.name="DMRecordsHelp"
	box.add_child(help)
	var comparison := label("",15,WHITE,true)
	comparison.name = "DMComparison"
	comparison.custom_minimum_size.y = 0
	comparison.hide()
	box.add_child(comparison)
	var update := func(index: int):
		period_picker.disabled=pace.selected==2
		if period_picker.disabled: period_picker.select(0)
		period_picker.tooltip_text="Архив хранит только лучшие результаты за всё время." if period_picker.disabled else ""
		var indices := [map_picker.selected,weapon_picker.selected,period_picker.selected,level_picker.selected,pace.selected]
		ui.set_meta("dm_record_filters",indices)
		_render_records(ui,tree,summary,indices,RecordView.REFRESH if index<0 else 0)
	for picker in [map_picker,weapon_picker,period_picker,level_picker,pace]:
		picker.item_selected.connect(update)
	var clear := func():
		for picker in [map_picker,weapon_picker,period_picker,level_picker,pace]:
			picker.select(0)
		update.call(0)
	var clear_button := studio_button(filters,"Сбросить",clear,"DMRecordClear")
	clear_button.custom_minimum_size=Vector2(122,40)
	clear_button.size_flags_horizontal=Control.SIZE_FILL
	Studio.banner_action(empty_result,"DMRecordReset","Сбросить фильтры",clear)
	Studio.banner_action(empty_result,"DMRecordServers","Выбрать сервер   ›",Callable(ui,"_dm_tab").bind("SERVERS"),ui.activity_busy or ui.match_busy)
	update.call(-1)

# The top player and your best window use exactly the same filtered rows as
# the table. Both stay visible even when the table changes pages.
static func _record_highlight(ui,parent: Control,key: String,heading: String,tint: Color) -> void:
	var slab := Studio.tile(parent,ALT.lerp(tint,0.04),11,EDGE)
	var group := row(slab,13)
	group.name="DMRecord"+key
	var avatar := studio_portrait(group,ui.career,"you",58)
	avatar.name="Portrait"
	avatar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var identity := stack(group,1)
	Studio.copy(identity,heading,15,tint,true)
	var name := server_strong("",22,WHITE)
	name.name="Nickname"
	identity.add_child(name)
	var block := stack(group,1)
	var score := server_strong("",20,tint)
	score.name="Score"
	block.add_child(score)
	var caption := label("",15,MUTED)
	caption.name="Caption"
	block.add_child(caption)
	var open := studio_button(group,"Профиль  ›",func():
		var id := str(group.get_meta("record_id",""))
		if not id.is_empty(): ui.call_deferred("_dm_open_platform_profile",id)
	,"Open")
	open.custom_minimum_size.x=125
	open.size_flags_horizontal=Control.SIZE_FILL
	open.size_flags_vertical=Control.SIZE_SHRINK_CENTER

static func _fill_highlight(ui,group: HBoxContainer,record: Dictionary,rank: int,listing: StandingView) -> void:
	var missing := record.is_empty()
	var id := str(record.get("id",""))
	var can_open := listing.names.has(id)
	group.set_meta("record_id",id if can_open else "")
	var portrait := group.get_node("Portrait") as TextureRect
	portrait.texture=listing.portrait(ui.career,id)
	var nickname := group.find_child("Nickname",true,false) as Label
	nickname.text="Нет результата" if missing else "#%d   %s"%[rank,listing.caption(id)]
	nickname.tooltip_text=nickname.text
	var score := group.find_child("Score",true,false) as Label
	score.text="—" if missing or not record.has_all(["k","d"]) else "%d K    /    %d D"%[int(record["k"]),int(record["d"])]
	var caption := group.find_child("Caption",true,false) as Label
	caption.text="По выбранным условиям" if missing else "%s   ·   %s"%[record.get("map","—"),record.get("weapon","—")]
	caption.tooltip_text=caption.text
	var open := group.get_node("Open") as Button
	open.disabled=not can_open
	open.tooltip_text="Открыть профиль DM" if can_open else ("Нет результата с этими фильтрами." if missing else "Профиль недоступен.")

static func refresh_records(ui) -> bool:
	var tree := ui.page_container.find_child("DMRecords",true,false) as Tree
	var summary := ui.page_container.find_child("DMRecordsSummary",true,false) as Label
	if not is_instance_valid(tree) or not is_instance_valid(summary): return false
	var indices: Array=ui.get_meta("dm_record_filters",[0,0,0,0,0])
	_render_records(ui,tree,summary,indices)
	return true

static func _render_records(ui,tree: Tree,summary: Label,indices: Array,request: int = RecordView.REFRESH) -> void:
	var record_maps: Array = tree.get_meta("dm_record_maps",DM.MAPS)
	var map_filter := str(record_maps[int(indices[0])-1]) if int(indices[0])>0 and int(indices[0])<=record_maps.size() else ""
	var weapon_filter := str(DM.WEAPONS[int(indices[1])-1]) if int(indices[1])>0 and int(indices[1])<=DM.WEAPONS.size() else ""
	var pace := int(indices[4]) if indices.size()>4 else (2 if int(indices[2])==4 else 0)
	var days := -1 if pace==2 else int([0,1,7,30][clampi(int(indices[2]),0,3)])
	var best := DM.records(ui.career,map_filter,weapon_filter,days,int(indices[3]),pace==0)
	var refreshing := request==RecordView.REFRESH
	var selected_id := ""
	var previous_selection := tree.get_selected()
	if refreshing and previous_selection!=null and previous_selection.get_metadata(0) is Dictionary:
		selected_id=str(previous_selection.get_metadata(0).get("id",""))
	var rank := 0
	var selected_index := -1
	for i in range(best.size()):
		var identity := str(best[i].get("id",""))
		if identity=="you": rank=i+1
		if not selected_id.is_empty() and identity==selected_id: selected_index=i
		if rank>0 and (selected_id.is_empty() or selected_index>=0): break
	var page := int(ui.get_meta("dm_record_page",0)) if request<0 else request
	if request==RecordView.MINE and rank>0: page=RecordView.page_of(rank-1)
	elif refreshing and selected_index>=0: page=RecordView.page_of(selected_index)
	page=clampi(page,0,RecordView.page_of(best.size()-1))
	var offset := page*RecordView.PAGE_SIZE
	var end := mini(offset+RecordView.PAGE_SIZE,best.size())
	var comparison := tree.get_parent().get_node_or_null("DMComparison") as Label
	# Changes outside this page need no rebuild unless they affect the two
	# highlighted records, their ranks, or the number of available pages.
	var displayed := best.slice(offset,end)
	if offset>0 and not best.is_empty(): displayed.append(best[0])
	if rank>0 and (rank<=offset or rank>end): displayed.append(best[rank-1])
	var listing := StandingView.new()
	listing.snapshot(ui.career,displayed)
	var revision := hash([indices,page,best.size(),rank,displayed,listing.names,Compare.viewer(ui.career)])
	if refreshing and tree.has_meta("dm_records_revision") and int(tree.get_meta("dm_records_revision"))==revision:
		# A personal 30-day result can expire without changing an all-time PB.
		if not selected_id.is_empty(): RecordView.sync_selection(ui.career,tree,comparison)
		return
	ui.set_meta("dm_record_page",page)
	tree.set_meta("dm_record_pace",pace)
	tree.set_meta("dm_records_revision",revision)
	RecordView.update_pager(summary.get_parent(),best.size(),page,rank)
	var filtered := indices!=[0,0,0,0,0]
	var clear := tree.get_parent().find_child("DMRecordClear",true,false) as Button
	clear.disabled=not filtered
	SharedSkin.set_button_hint(clear,"Фильтры не заданы.")
	if is_instance_valid(comparison):
		comparison.text=""
		comparison.hide()
	var scroll: VScrollBar
	for child in tree.get_children(true):
		if child is VScrollBar: scroll=child; break
	var old_scroll := scroll.value if refreshing and is_instance_valid(scroll) else 0.0
	tree.clear()
	var head := tree.create_item()
	var focus := tree.get_parent().get_node("DMRecordsFocus") as BoxContainer
	focus.visible=not best.is_empty()
	if not best.is_empty():
		_fill_highlight(ui,focus.find_child("DMRecordLeader",true,false),best[0],1,listing)
		_fill_highlight(ui,focus.find_child("DMRecordOwn",true,false),best[rank-1] if rank>0 else {},rank,listing)
	for i in range(offset,end):
		var p: Dictionary = best[i]
		var item := tree.create_item(head)
		var own: bool = p.get("id","")=="you"
		var kills := int(p.get("k",-1))
		var deaths := int(p.get("d",-1))
		var nickname := listing.caption(str(p.get("id","")))
		var data := ["%02d  %s"%[i+1,nickname+(" · DM LEGEND" if bool(p.get("legend",false)) else "")],str(int(p.get("elo",0))),str(p.get("map","")),str(p.get("weapon","")),str(kills) if kills>=0 else "—",str(deaths) if deaths>=0 else "—",DMScores.ratio(kills,deaths),_live_hs(p),Calendar.date_text(int(p["day"])) if int(p.get("day",0))>0 else "—"]
		for j in range(data.size()):
			_cell(item,j,str(data[j]),ICE if own else WHITE)
	var empty_result := tree.get_node_or_null("DMRecordsEmpty") as Control
	if is_instance_valid(empty_result):
		empty_result.visible=best.is_empty()
		tree.column_titles_visible=not best.is_empty()
		tree.focus_mode=Control.FOCUS_NONE if best.is_empty() else Control.FOCUS_ALL
		if best.is_empty():
			(empty_result.get_node("Background") as TextureRect).texture=Art.map_art(map_filter if not map_filter.is_empty() else str(DM.MAPS[1]))
			empty_result.find_child("DMRecordReset",true,false).visible=filtered
			empty_result.find_child("DMRecordServers",true,false).visible=not filtered
		tree.get_parent().get_node("DMRecordsHelp").visible=not best.is_empty()
	summary.visible=not best.is_empty() or days==-1
	summary.text="Нет результатов для выбранных фильтров." if best.is_empty() else "Места %d–%d из %d"%[offset+1,end,best.size()]
	box_record_note(ui,summary)
	if days==-1:
		summary.text += " · Архив старых правил"
	# Select a public record to compare it with your own matching best.
	for item in head.get_children():
		var rank_index := offset+item.get_index()
		var record: Dictionary = best[rank_index]
		var record_id := str(record.get("id",""))
		var public_row := listing.names.has(record_id)
		for col in range(tree.columns): item.set_selectable(col,public_row)
		if public_row: item.set_icon(0,listing.portrait(ui.career,record_id))
		item.set_icon_max_width(0,24)
		# Display the historical ELO of this record, not the current account ELO.
		var recorded_elo:=int(record.get("elo",0)) if public_row else 0
		if recorded_elo>0:
			item.set_icon(1,LevelBadge.texture(recorded_elo))
			item.set_icon_max_width(1,28)
			item.set_custom_color(1,Color("#dce8f8") if str(record.get("id",""))!="you" else ICE)
			var hint:=LevelBadge.description(recorded_elo,true)
			hint+="\n"+"ELO на момент рекорда"
			item.set_tooltip_text(1,hint)
		else:
			item.set_text(1,"—")
			item.set_custom_color(1,MUTED)
			item.set_tooltip_text(1,"ELO не сохранён" if public_row else StandingView.HIDDEN)
		if rank_index<3 or str(record.get("id",""))=="you":
			var own := str(record.get("id",""))=="you"
			var podium: Color=GREEN if own else [Studio.GOLD,Color("#cddbe6"),Color("#f9a882")][rank_index]
			for col in range(tree.columns): item.set_custom_bg_color(col,BG.lerp(podium,0.11))
			item.set_custom_color(0,podium)
		item.set_custom_color(4,GREEN)
		item.set_custom_color(5,MUTED)
		item.set_metadata(0,record if public_row else {})
		if int(record.get("day",0))>0: item.set_tooltip_text(8,"Игровой день %d"%int(record["day"]))
		item.set_tooltip_text(0,"Профиль DM: "+listing.caption(record_id) if public_row else "Профиль недоступен.")
		if rank_index==selected_index and public_row: item.select(0)
	if request==RecordView.MINE and rank>0:
		tree.scroll_to_item(head.get_child(rank-1-offset),true)
	elif is_instance_valid(scroll):
		scroll.set_deferred("value",old_scroll)
	if not tree.has_meta("dm_compare_connected"):
		tree.set_meta("dm_compare_connected",true)
		# Selection compares the exact displayed PB. Opening a profile keeps
		# the current filter and page for the return to Records.
		var open_record := func(entry: TreeItem):
			if entry==null or not entry.is_selectable(0): return
			var data: Variant=entry.get_metadata(0)
			if not data is Dictionary or not data.get("id") is String: return
			var id := str(data["id"])
			if id.is_empty(): return
			var source_career: Dictionary=ui.career
			var viewer := Compare.viewer(source_career)
			var open_visible := func():
				if not is_instance_valid(tree) or not tree.is_visible_in_tree() or not is_instance_valid(ui): return
				if ui.active_page!="CYBERSHOKE" or ui.dm_tab!="RECORDS": return
				if not is_same(source_career,ui.career) or Compare.viewer(ui.career)!=viewer: return
				ui._dm_open_platform_profile(id)
			open_visible.call_deferred()
		tree.item_mouse_selected.connect(func(position: Vector2,mouse_button: int):
			if mouse_button!=MOUSE_BUTTON_LEFT or tree.get_column_at_position(position)!=0: return
			open_record.call(tree.get_item_at_position(position)))
		tree.item_activated.connect(func(): open_record.call(tree.get_selected()))
		tree.item_selected.connect(func():
			RecordView.sync_selection(ui.career,tree,comparison))
	if selected_index>=0: RecordView.sync_selection(ui.career,tree,comparison)

static func box_record_note(ui,summary: Label) -> void:
	summary.tooltip_text = DM_PACE_HINT

static func _build_subscriptions(ui,root: Control) -> void:
	var c: Dictionary=ui.career
	var current := DM.tier(c)
	var is_verified := DM.player_pro(c)
	var busy: bool=ui.activity_busy or ui.match_busy or ui.planner_running or not DM.state(c)["session"].is_empty()
	var funds_cents := DM.wallet_cents(c)
	var banner := Studio.tile(root)
	var top := row(banner,8)
	Studio.title(top,"Подписки","Тариф действует 30 игровых дней без автопродления. Подписка не увеличивает навыки.")
	Studio.copy(top,"Игровой баланс",16,MUTED)
	Studio.copy(top,"$%.2f"%(float(funds_cents)/100.0),26,GREEN,true)
	var plans := studio_layout(ui,root)
	for plan in DM.TIERS:
		var selected: bool=current==plan
		var tint := membership_color(plan)
		var card := studio_panel(plans,PANEL.lerp(tint,0.06),tint if selected else EDGE,18)
		var row_top := row(card,10)
		var brief := stack(row_top,5)
		var badge := membership_badge(brief,plan)
		badge.size_flags_horizontal=Control.SIZE_FILL
		badge.custom_minimum_size.x=238
		Studio.copy(brief,"$0" if plan=="FREE" else DM.price_label(plan),35,WHITE,true)
		Studio.copy(brief,"Бессрочно" if plan=="FREE" else "За 30 игровых дней",15,MUTED)
		_studio_seal(row_top,tint,124)
		studio_rule(card)
		var features := ["Обычные места и очередь","Базовая статистика"] if plan=="FREE" else ["Доступ к двум резервным местам","Расширенная статистика оружия"]
		if plan=="ELITE": features.append_array(["Шанс получить скин за DM","Уведомления о появлении игроков Tier 1–3"])
		for feature in features:
			var item := row(card,8)
			Studio.copy(item,"✓",17,tint,true)
			Studio.copy(item,str(feature),16,WHITE,false,true)
		var spacer := Control.new()
		spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
		spacer.custom_minimum_size.y=8
		card.add_child(spacer)
		if selected:
			var remaining := ceili(float(int(DM.state(c)["expires"])-DM.stamp(c))/1440.0)
			Studio.copy(card,("Базовый тариф" if is_verified else "Твой тариф")+("   ·   Осталось %d дн."%remaining if plan!="FREE" else ""),16,GREEN,true,true)
		if plan=="FREE":
			if not selected: Studio.copy(card,"Доступен после окончания подписки",15,MUTED,false,true)
		else:
			var cost := DM.purchase_cost(c,plan)
			var upgrading: bool=current=="PREMIUM" and plan=="ELITE"
			var title := "Продлить" if selected else ("Повысить" if upgrading else "Купить")
			if cost>=0: title+="   ·   $%.2f"%(float(cost)/100.0)
			var unavailable := "Сначала заверши текущее действие." if busy else ("Этот тариф ниже текущего." if cost<0 else ("Недостаточно средств." if funds_cents<cost else ""))
			if not unavailable.is_empty():
				Studio.copy(card,unavailable,15,Studio.GOLD,false,true)
			elif upgrading:
				Studio.copy(card,"Доплата за остаток срока. Дата окончания не меняется.",15,MUTED,false,true)
			var buy := studio_button(card,title,Callable(ui,"_dm_buy").bind(plan),"DMPlan_"+plan,selected or (current=="FREE" and plan=="PREMIUM"))
			buy.add_theme_font_size_override("font_size",17)
			buy.custom_minimum_size.y=46
			buy.disabled=not unavailable.is_empty()
			SharedSkin.set_button_hint(buy,unavailable)
	var lower := studio_layout(ui,root)
	var verified := studio_panel(lower,Color("#132d2c"),Color("#23574e"),17)
	var pro_title := row(verified,14)
	var pro := membership_badge(pro_title,"PRO")
	pro.custom_minimum_size.x=211
	Studio.copy(pro_title,"Подтверждён" if is_verified else "По контракту Tier 1",17,GREEN if is_verified else MUTED,true,true)
	Studio.copy(verified,"Бесплатный доступ к двум резервным местам при действующем контракте Tier 1. При уходе из клуба оплаченная подписка сохраняется до конца срока.",16,WHITE,false,true)
	Studio.copy(verified,"Очередь общая. На арене ELITE засчитывает минуты тренировки при 3+ игроках, даже без личных контактов. Ожидание не считается. Дроп не гарантирован.",15,MUTED,false,true)
	var community := studio_panel(lower,PANEL,EDGE,16)
	Studio.copy(community,"Подписки игроков",19,WHITE,true)
	var counts := {"FREE":0,"PREMIUM":0,"ELITE":0}
	var career_counts := {"T1 PRO":0,"T2 PRO":0,"T3 PRO":0,"ACADEMY":0}
	var now := DM.stamp(c)
	for npc in c.get("faceit_players",[]):
		if not npc is Dictionary or npc.has("retired_day"): continue
		var subscription:=DM.subscription_status(c,npc,now)
		counts[subscription]=int(counts.get(subscription,0))+1
		var career_label:=DM.career_status(c,npc,now)
		if career_counts.has(career_label):
			career_counts[career_label]=int(career_counts[career_label])+1
	var total := 0
	for value in counts.values(): total+=int(value)
	var segments := row(community,2)
	var distribution := row(community,6)
	for kind in ["FREE","PREMIUM","ELITE"]:
		var cell := stack(distribution,2)
		cell.add_child(label(kind,12,membership_color(kind)))
		cell.add_child(label(str(counts[kind]),23,WHITE))
		if int(counts[kind])>0:
			var block := ColorRect.new()
			block.color=membership_color(kind)
			block.custom_minimum_size.y=7
			block.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			block.size_flags_stretch_ratio=float(counts[kind])/maxf(1.0,float(total))
			segments.add_child(block)
	community.add_child(label("%d NPC · подписки за собственные деньги"%total,12,MUTED,true))
	var pro_total:=0
	for value in career_counts.values(): pro_total+=int(value)
	var pro_summary := row(community,16)
	Studio.copy(pro_summary,"Профи и академии: %d"%pro_total,15,MUTED,true,true)
	for kind in ["T1 PRO","T2 PRO","T3 PRO","ACADEMY"]:
		Studio.copy(pro_summary,"%s  %d"%[kind,int(career_counts[kind])],15,career_status_color(kind),true)
	if current=="ELITE":
		var alerts := CheckButton.new()
		alerts.name="DMProAlerts"
		alerts.text="Уведомления о профи онлайн"
		alerts.disabled=ui.activity_busy or ui.match_busy
		alerts.button_pressed=bool(DM.state(c).get("pro_alerts",true))
		alerts.toggled.connect(Callable(ui,"_dm_alerts"))
		verified.add_child(alerts)
	var coach := studio_panel(root,Color("#1b353b"),EDGE,9)
	var coach_row := row(coach,10)
	var coach_copy := stack(coach_row,2)
	studio_kicker(coach_copy,"CYBERSHOKE COACH")
	coach_copy.add_child(label("Отдельная лицензия тренера на 30 дней. Три тарифа от $%d."%CareerDM.price(1),15,WHITE))
	var link := studio_button(coach_row,"Открыть COACH  ›",Callable(ui,"_dm_tab").bind("COACH"),"DMCoachLink")
	link.size_flags_horizontal=Control.SIZE_FILL
	link.custom_minimum_size.x=214
	var credit := int(DM.state(c)["credit_cents"])
	if credit>0: root.add_child(label("Включая сдачу CYBERSHOKE: $"+"%.2f"%(float(credit)/100.0),12,MUTED,true))
	if not str(ui.dm_notice).is_empty(): root.add_child(label(str(ui.dm_notice),14,GREEN,true))

# Pulse delivery needs only the already active server. Leave migration,
# server metrics, the roster tree and all page controls to the full refresh.
static func sync_arena(ui, update_training: bool=true, ending_visit: bool=false) -> void:
	if ui.active_page!="CYBERSHOKE" or ui.dm_tab!="SERVERS" or not is_instance_valid(ui.page_container): return
	var arena := ui.page_container.get_node_or_null("DMObservation") as DMArena
	if not is_instance_valid(arena):
		if update_training:
			var tree := _server_control(ui.page_container,"DMScoreboard") as Tree
			if is_instance_valid(tree) and tree.has_meta("dm_training_pulse"):
				var pulse: Callable = tree.get_meta("dm_training_pulse")
				if pulse.is_valid(): pulse.call()
		return
	if arena.is_queued_for_deletion(): return
	var state: Dictionary = ui.career.get("cybershoke",{})
	var active: Dictionary = state.get("session",{})
	var servers: Array = state.get("servers",[])
	var index := int(active.get("server",-1))
	if index<0 or index>=servers.size() or not servers[index] is Dictionary: return
	var rows: Variant = servers[index].get("rows")
	if not rows is Array: return
	arena.sync(active,rows)
	if ending_visit: arena.finish_voice(active)
	if update_training and not arena.display.visible and arena.training_live.is_valid():
		arena.training_live.call()

static func _viewed_clock(stamp: int) -> String:
	if stamp<0: return "● ПРОСМОТР"
	var minute := posmod(stamp,1440)
	return "● ПРОСМОТР  /  %02d:%02d"%[floori(float(minute)/60.0),minute%60]

static func _viewed_changed(tree: Tree,view: int,server: Dictionary,state: Dictionary) -> bool:
	var rows: Array = server.get("rows",[])
	var key := Vector3i(view,int(server.get("last",-1)),rows.size())
	if key!=tree.get_meta(&"dm_viewed_stamp",Vector3i(-1,-1,-1)): return true
	var titles := Vector2i(int(state.get("legend_revision",0)),int(state.get("arena_records",{}).get("legend_revision",0)))
	if titles!=tree.get_meta("dm_title_revisions",Vector2i(-1,-1)): return true
	# A same-minute swap can leave the clock and the row count unchanged.
	# Reuse the existing scalar pulse snapshot; don't sort or build profiles.
	var displayed: Array = tree.get_meta(&"dm_score_snapshot",[])
	if displayed.size()!=rows.size(): return true
	for i in rows.size():
		if displayed[i][0]!=rows[i].id or displayed[i][1]!=rows[i].get("joined_at",-1): return true
	return false

# The separate training pane shows the selected server and our own visit.
# The play loop, not this view, publishes the other servers' snapshots.
static func _training_pulse(ui,tree: Tree,stat: Label,values: Array[Label]) -> void:
	if not is_instance_valid(tree) or tree.is_queued_for_deletion(): return
	var parent := tree.get_parent() as Control
	# An empty table is hidden by a standby message, not by the arena.
	if not is_instance_valid(parent) or not parent.is_visible_in_tree(): return
	var state: Dictionary = ui.career.get("cybershoke",{})
	var active: Dictionary = state.get("session",{})
	var servers: Array = state.get("servers",[])
	var home := int(active.get("server",-1))
	var view := int(ui.dm_server)
	if home<0 or home>=servers.size() or view<0 or view>=servers.size(): return
	if not servers[view] is Dictionary or not servers[view].get("rows") is Array: return
	_sync_map_picker(ui,ui.page_container)
	# _select(false) calls this in the same frame it reveals the roster,
	# even when DM is paused. Consume a hidden full refresh before paint.
	if tree.has_meta(&"dm_roster_full_due") or home==view or _viewed_changed(tree,view,servers[view],state):
		var prior: Vector3i = tree.get_meta(&"dm_viewed_stamp",Vector3i(-1,-1,-1))
		_render_roster(ui,tree,state,prior.x==view)
	_session_numbers(stat,values,active,true)
	_weapon_category(ui.page_container,ui.dm_weapon,active)
	# A selector can change in the middle of a confirmed packet. Clear the
	# one-off hint once, on the ordinary UI pulse, never on a separate timer.
	if stat.has_meta(&"dm_pending_choice") and not active.has("queued_setup"):
		var choice: Array = stat.get_meta(&"dm_pending_choice")
		stat.remove_meta(&"dm_pending_choice")
		var hint := (choice[2] as WeakRef).get_ref() as Label
		if is_instance_valid(hint):
			if active.get("weapon")==choice[0] and active.get("style")==choice[1]:
				hint.text="Применено: %s · %s"%[choice[0],style_name(ui,choice[1])]
			else:
				hint.text="Сейчас: %s · %s"%[active.get("weapon","—"),style_name(ui,str(active.get("style","")))]
			if not str(choice[3]).is_empty(): hint.text=str(choice[3])+" · "+hint.text

static func _numbers(row: Dictionary) -> Array:
	var k := int(row.get("k",0))
	var d := int(row.get("d",0))
	return [str(k),str(d),DMScores.ratio(k,d),_live_hs(row)]

static func _session_numbers(stat: Label,values: Array[Label],summary: Dictionary,connected: bool) -> void:
	var metrics := _numbers(summary)
	var title := "Новая сессия"
	if connected:
		title = "Текущая сессия  ·  "+DMScores.session_time(summary,int(summary.get("target_minutes",0)))
	elif not summary.is_empty():
		title = "Последняя сессия  ·  "+DMScores.session_time(summary,0,true)
		if not summary.has_all(["k","d"]): metrics[2]="—"
	if stat.text!=title: stat.text=title
	for i in values.size():
		var field := values[i]
		if not is_instance_valid(field): continue
		var text: String = "—" if summary.is_empty() else metrics[i]
		if field.text!=text: field.text=text
		if i==2:
			var ink := MUTED if text=="—" else (GREEN if int(summary.get("k",0))>=maxi(1,int(summary.get("d",0))) else Color("#ff8b9b"))
			if field.get_theme_color("font_color")!=ink: field.add_theme_color_override("font_color",ink)
		if i==3: field.tooltip_text="HS за всю сессию, включая смену оружия"

# Stable IDs + visit stamps protect against a leave followed by a rejoin
# under the same name. Preserve selection and hover on live re-ranking.
static func _patch_scores(tree: Tree,rows: Array,active: Dictionary) -> bool:
	var head := tree.get_root()
	if head==null or tree.columns!=10 or head.get_child_count()!=rows.size(): return false
	var by_id := {}
	var cursor := head.get_first_child()
	while cursor!=null:
		by_id[str(cursor.get_metadata(0))] = cursor
		cursor=cursor.get_next()
	if by_id.size()!=rows.size(): return false
	for row in rows:
		var old := by_id.get(str(row.id)) as TreeItem
		if not old or old.get_metadata(5)!=row.get("joined_at",-1) or old.get_metadata(2)!=row.get("weapon","—"): return false
	cursor = head.get_first_child()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var item: TreeItem = by_id[str(row.id)]
		if item!=cursor: item.move_before(cursor)
		cursor=item.get_next()
		var own: bool = row.id=="you"
		if item.get_text(0)!=str(i+1):
			item.set_text(0,str(i+1))
			if not own:
				for col in range(tree.columns-1): item.set_custom_bg_color(col,ALT if i%2==1 else PANEL)
		_patch_metrics(item,row,active)
	return true

static func _patch_metrics(item: TreeItem, row: Dictionary, active: Dictionary) -> void:
	var values := _numbers(row)
	var changed := false
	for j in values.size():
		if item.get_text(5+j)==values[j]: continue
		item.set_text(5+j,values[j])
		changed = true
	if changed: _score_hint(item,row,active)

static func _score_hint(item: TreeItem,row: Dictionary,active: Dictionary) -> void:
	var hint := "HS за всё пребывание: "+_live_hs(row)
	if row.id=="you":
		var weapon := str(row.get("weapon","—"))
		var selected: Dictionary = active.get("weapon_stats",{}).get(weapon,{})
		hint += "\n"+weapon+" · HS "+_live_hs(selected)+" · K "+str(int(selected.get("k",0)))
		item.set_tooltip_text(2,hint)
	item.set_tooltip_text(8,hint)
	item.set_custom_color(8,MUTED if int(row.k)==0 else item.get_custom_color(5))

# The server view rebuilds as a unit. Cache only weak handles to this page's
# controls, never model state. A replaced child or detached tree is re-resolved.
static func _server_control(root: Control, key: String) -> Node:
	if not root.has_meta(&"dm_server_controls"):
		root.set_meta(&"dm_server_controls", {})
	var refs: Dictionary = root.get_meta(&"dm_server_controls")
	var ref := refs.get(key) as WeakRef
	if ref != null:
		var cached := ref.get_ref() as Node
		if cached != null and not cached.is_queued_for_deletion() and str(cached.name) == key and root.is_ancestor_of(cached):
			return cached
	var found := root.find_child(key, true, false)
	if found != null:
		refs[key] = weakref(found)
	return found

static func _stable_ink(label: Label, ink: Color) -> void:
	if not label.has_theme_color_override("font_color") or label.get_theme_color("font_color") != ink:
		label.add_theme_color_override("font_color",ink)

static func refresh(ui) -> void:
	if ui.active_page!="CYBERSHOKE":
		return
	var c: Dictionary = ui.career
	var s := DM.state(c)
	var root: Control = ui.page_container
	var plan := _server_control(root,"DMPlan") as Label
	# One synchronous pass, never retained across a tick, purchase or page change.
	var now := 0
	var reserve_limit := -1
	if is_instance_valid(plan):
		now = DM.stamp(c)
		var paid := DM._tier_at(s,now)
		var member := "PRO" if DM.player_pro(c) else paid
		reserve_limit = DM.PUBLIC_CAPACITY if member=="FREE" else DM.CAPACITY
		var days := ceili(float(int(s["expires"])-now)/1440.0)
		plan.text = "CYBERSHOKE  "+member+(" · %d дн."%days if member in ["PREMIUM","ELITE"] else "")
		# PRO grants verified access. Keep the paid balance and expiry in the
		# tooltip too, because that subscription is independent of the contract.
		var hint := "Контракт Tier 1. " if member=="PRO" else ""
		hint+="Тариф: "+paid+(" · %d дн."%days if paid!="FREE" else "")
		if plan.tooltip_text!=hint: plan.tooltip_text=hint
		plan.mouse_filter=Control.MOUSE_FILTER_STOP
		if str(plan.get_meta("dm_rendered_membership",""))!=member:
			plan.add_theme_color_override("font_color",membership_color(member))
			plan.add_theme_stylebox_override("normal",style(membership_fill(member),membership_color(member),5))
			plan.set_meta("dm_rendered_membership",member)
	if ui.dm_tab=="COACH":
		if root.get_meta("dm_coach_revision",[])!=coach_revision(c) and not ui.activity_busy and not ui.match_busy and not ui.planner_running:
			ui.call_deferred("_dm_refresh_coach")
	if ui.dm_tab!="SERVERS":
		return
	for i in range(DM.MAPS.size()):
		var count := _server_control(root,"DMCount%d"%i) as Label
		if is_instance_valid(count):
			var metrics := DM._summary_at(c,s["servers"][i]["rows"],now,reserve_limit) if reserve_limit>=0 else DM.server_summary(c,i)
			var pros := int(metrics["verified_pros"])
			count.text = "%d/%d  ·  PRO %d"%[s["servers"][i]["rows"].size(),DM.CAPACITY,pros]
			var occupancy: int = s["servers"][i]["rows"].size()
			_stable_ink(count,Studio.GOLD if occupancy>=DM.PUBLIC_CAPACITY else GREEN)
			var seats := _server_control(root,"DMSeats%d"%i) as HBoxContainer
			if is_instance_valid(seats) and int(seats.get_meta(&"dm_occupancy",-1))!=occupancy:
				seats.set_meta(&"dm_occupancy",occupancy)
				for slot in range(seats.get_child_count()):
					var cell := seats.get_child(slot) as ColorRect
					cell.color = (ICE if slot>=DM.PUBLIC_CAPACITY else GREEN) if slot<occupancy else (Color("#3a304c") if slot>=DM.PUBLIC_CAPACITY else EDGE)
			var line := _server_control(root,"DMMetrics%d"%i) as Label
			if is_instance_valid(line):
				var eta := int(metrics["eta"])
				var wait := "Очередь ≈%d мин"%eta if eta>0 else ("Нет прогноза ожидания" if eta<0 else "Без очереди")
				line.text = "Средний ELO  %s     /     %s"%[str(metrics["avg_elo"]) if int(metrics["avg_elo"])>=0 else "—",wait]
				var details := "Средний ELO · механика /100 без формы · среднее время на сервере (мин) · ожидаемая очередь для вашего тарифа. Прогноз по текущим выходам, не гарантия."
				details += "\n"+"Механика: %.0f · Средняя сессия: %d мин"%[float(metrics["mechanics"]),int(metrics["avg_minutes"])] if float(metrics["mechanics"])>=0 and int(metrics["avg_minutes"])>=0 else ""
				if not metrics["groups"].is_empty(): details += "\n"+"Одноклубники онлайн: "+", ".join(metrics["groups"])
				if line.tooltip_text!=details: line.tooltip_text=details
			var access := _server_control(root,"DMAccess%d"%i) as Label
			if is_instance_valid(access):
				var caption := ""
				var access_hint := ""
				if occupancy>=DM.CAPACITY:
					caption = "Очередь"
					access_hint="Сервер заполнен: очередь для всех тарифов."
				elif occupancy>=DM.PUBLIC_CAPACITY:
					caption = "Резерв"
					access_hint="FREE: очередь. Платные тарифы и PRO могут войти через резерв."
				else:
					caption = "Свободно: %d"%(DM.PUBLIC_CAPACITY-occupancy)
					access_hint="Свободные обычные места."
				if not metrics["groups"].is_empty():
					caption += " · "+("Сбор "+str(metrics["camp_groups"][0]) if not metrics["camp_groups"].is_empty() else str(metrics["groups"][0]))
					access_hint += "\n"+"Реально присутствующие одноклубники: "+", ".join(metrics["groups"])
				if access.text!=caption: access.text=caption
				if access.tooltip_text!=access_hint: access.tooltip_text=access_hint
	var active: Dictionary = s["session"]
	var connected := not active.is_empty()
	if connected: sync_arena(ui,false)
	var tree := _server_control(root,"DMScoreboard") as Tree
	if not is_instance_valid(tree): return
	# A visible arena covers the roster, even if its selected server
	# differs from our active one. Leave the first build alone; the live
	# callback refreshes this tree when its entire panel is shown again.
	var arena := root.get_node_or_null("DMObservation") as DMArena
	var roster_panel := tree.get_parent() as Control
	if (connected and is_instance_valid(roster_panel) and not roster_panel.is_visible_in_tree()
			and is_instance_valid(arena) and arena.is_visible_in_tree() and arena.training_live.is_valid()
			and is_instance_valid(arena.display) and arena.display.visible and not arena.is_queued_for_deletion()
			and tree.columns==10 and tree.get_root()!=null):
		tree.set_meta(&"dm_roster_full_due",true)
	else:
		_render_roster(ui,tree,s)
		if not connected or not is_instance_valid(arena) or (is_instance_valid(arena.display) and not arena.display.visible):
			_weapon_category(root,ui.dm_weapon,active)
	_render_training(ui,s,active,connected)

# Source dictionaries mutate in place. Keep only scalar values and the
# displayed index (never an actor, profile, or TreeItem) on this tree.
static func _remember_scores(tree: Tree, source: Array, ordered: Array, mode: int) -> void:
	var positions := {}
	for i in ordered.size():
		positions[str(ordered[i].id)] = i
	if positions.size() != source.size():
		tree.set_meta(&"dm_score_order",-1)
		return
	var previous: Array = []
	for row: Dictionary in source:
		previous.append([row.id, row.get("joined_at",-1), row.get("weapon","—"), row.get("elo"),
			row.get("k"), row.get("d"), row.get("hs"), row.get("name"), row.get("pro"), positions[str(row.id)]])
	tree.set_meta(&"dm_score_snapshot", previous)
	tree.set_meta(&"dm_score_order", mode)

static func _score_ahead(a: Dictionary,b: Dictionary,sort_mode: int) -> bool:
	if sort_mode in [3,4]:
		# An undefined ratio sorts after the known values either way.
		if (int(a.d)==0)!=(int(b.d)==0): return int(a.d)>0
		var ka := int(a.k)*int(b.d)
		var kb := int(b.k)*int(a.d)
		if ka!=kb: return ka>kb if sort_mode==3 else ka<kb
	if int(a["k"])!=int(b["k"]): return int(a["k"])>int(b["k"])
	if int(a["d"])!=int(b["d"]): return int(a["d"])<int(b["d"])
	return str(a["id"])<str(b["id"])

# The snapshot is keyed by source slot, not display order. Reuse the
# current order only when every slot is still present and every adjacent
# pair is strictly ahead by the very same comparator as the full sort.
static func _still_in_score_order(head: TreeItem,source: Array,previous: Array,mode: int) -> bool:
	if source.size()>DM.CAPACITY or (mode!=0 and mode!=3 and mode!=4): return false
	var ordered := []
	ordered.resize(source.size())
	for i in source.size():
		var row: Dictionary = source[i]
		var old: Array = previous[i]
		if not old[9] is int or not row.id is String or row.id.is_empty(): return false
		var rank := int(old[9])
		if rank<0 or rank>=source.size() or ordered[rank]!=null: return false
		# Non-negative 31-bit counts keep both ratio products exact. Other
		# inputs (including old JSON floats) retain the original sort path.
		var k: Variant = row.get("k")
		var d: Variant = row.get("d")
		if not k is int or not d is int or k<0 or d<0 or k>2147483647 or d>2147483647: return false
		ordered[rank] = row
	var item := head.get_first_child()
	for i in ordered.size():
		var row: Dictionary = ordered[i]
		if i>0 and not _score_ahead(ordered[i-1],row,mode): return false
		if not item or item.get_metadata(0)!=row.id or item.get_text(0)!=str(i+1): return false
		if item.get_metadata(2)!=row.get("weapon","—") or item.get_metadata(5)!=row.get("joined_at",-1): return false
		item = item.get_next()
	return item==null

static func _pulse_scores(tree: Tree, source: Array, mode: int, active: Dictionary) -> int:
	if tree.columns != 10 or int(tree.get_meta(&"dm_score_order",-1)) != mode:
		return ScorePatch.FULL
	var head := tree.get_root()
	if head == null or head.get_child_count() != source.size():
		return ScorePatch.FULL
	var previous: Array = tree.get_meta(&"dm_score_snapshot", [])
	if previous.size() != source.size():
		return ScorePatch.FULL
	var dirty: Array[int] = []
	var rank_changed := false
	for i in source.size():
		if not previous[i] is Array or previous[i].size()!=10: return ScorePatch.FULL
		var old: Array = previous[i]
		var row: Dictionary = source[i]
		if old[0] != row.id or old[1] != row.get("joined_at",-1) or old[2] != row.get("weapon","—") or old[3] != row.get("elo"):
			return ScorePatch.FULL
		if old[7] != row.get("name") or old[8] != row.get("pro"):
			return ScorePatch.FULL
		var totals_changed: bool = old[4] != row.get("k") or old[5] != row.get("d")
		if totals_changed and mode!=1 and mode!=2: rank_changed = true
		if totals_changed or old[6] != row.get("hs"): dirty.append(i)
	# Scores cannot change ELO order; HS alone never ranks.
	if rank_changed and not _still_in_score_order(head,source,previous,mode): return ScorePatch.SORT
	for i in dirty:
		var old: Array = previous[i]
		var row: Dictionary = source[i]
		var index := int(old[9])
		if index<0 or index>=source.size(): return ScorePatch.FULL
		var item := head.get_child(index)
		if not item or item.get_metadata(0)!=str(row.id) or item.get_metadata(5)!=old[1] or item.get_metadata(2)!=old[2]:
			return ScorePatch.FULL
		_patch_metrics(item,row,active)
		old[4] = row.get("k")
		old[5] = row.get("d")
		old[6] = row.get("hs")
	return ScorePatch.DONE

static func _render_roster(ui,tree: Tree,s: Dictionary,pulse: bool=false) -> void:
	var c: Dictionary = ui.career
	var root: Control = ui.page_container
	var active: Dictionary = s["session"]
	var connected := not active.is_empty()
	var view := int(ui.dm_server)
	var server: Dictionary = s["servers"][view]
	var source: Array = server["rows"]
	var stamp := int(server.get("last",-1))
	var home := int(active.get("server",-1))
	var browsing := connected and home>=0 and home<DM.MAPS.size() and home!=view
	var seen := Vector3i(view,stamp,source.size())
	if tree.get_meta(&"dm_viewed_stamp",Vector3i(-1,-1,-1))!=seen:
		tree.set_meta(&"dm_viewed_stamp",seen)
		if browsing:
			var chip := _server_control(root,"DMViewedClock") as Label
			if is_instance_valid(chip):
				var caption := _viewed_clock(stamp)
				if chip.text!=caption: chip.text=caption
	var sort_mode := clampi(int(ui.get_meta("dm_roster_sort",1)),0,4)
	# Live K/D is intentionally unavailable before joining a server.
	if not connected and sort_mode in [3,4]:
		sort_mode = 1
		ui.set_meta("dm_roster_sort",sort_mode)
	# A competitor on another server can take a podium without changing
	# any local scores. Skip the fast patch once when that happens.
	var titles := Vector2i(int(s.get("legend_revision",0)),int(s.get("arena_records",{}).get("legend_revision",0)))
	if tree.get_meta("dm_title_revisions",Vector2i(-1,-1))!=titles:
		tree.set_meta("dm_title_revisions",titles)
		pulse = false
	if tree.has_meta(&"dm_roster_full_due"):
		tree.remove_meta(&"dm_roster_full_due")
		pulse = false
	if pulse and connected:
		var patch := _pulse_scores(tree,source,sort_mode,active)
		if patch == ScorePatch.DONE: return
		pulse = patch == ScorePatch.SORT
	var rows := source.duplicate()
	if sort_mode in [1,2]:
		rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			var ea := int(a["elo"])
			var eb := int(b["elo"])
			if ea==eb: return str(a["id"])<str(b["id"])
			return ea>eb if sort_mode==1 else ea<eb)
	elif connected:
		rows.sort_custom(_score_ahead.bind(sort_mode))
	if pulse and _patch_scores(tree,rows,active):
		_remember_scores(tree,source,rows,sort_mode)
		return
	var standby := tree.get_parent().get_node_or_null("DMRosterStandby") as Control
	if is_instance_valid(standby):
		standby.visible=rows.is_empty()
		tree.visible=not rows.is_empty()
	var scrollbar: VScrollBar
	for child in tree.get_children(true):
		if child is VScrollBar:
			scrollbar = child
			break
	var scroll := scrollbar.value if is_instance_valid(scrollbar) else 0.0
	var sorting := _server_control(root,"DMRosterSort") as OptionButton
	if is_instance_valid(sorting):
		sorting.set_item_disabled(3,not connected)
		sorting.set_item_disabled(4,not connected)
		sorting.select(sort_mode)
	# Keep existing TreeItems when the visible identity order is unchanged.
	# Every live cell and tooltip is still updated below, even within a minute.
	var head := tree.get_root()
	var existing: Array[TreeItem] = []
	if head!=null:
		var child := head.get_first_child()
		while child!=null:
			existing.append(child)
			child=child.get_next()
	var reuse := head!=null and existing.size()==rows.size() and int(tree.get_meta("dm_rendered_columns",-1))==tree.columns
	if reuse:
		for i in range(rows.size()):
			if str(existing[i].get_metadata(0))!=str(rows[i]["id"]):
				reuse=false
				break
	if not reuse:
		tree.clear()
		existing.clear()
		head=tree.create_item()
		tree.set_meta("dm_rendered_columns",tree.columns)
	var stripe := 0
	var strong := UISizes.strong_font(tree.get_theme_font("font"))
	var icon_width := LoadoutArt.scoreboard_width(false)
	var classic: Dictionary = s.get("legends",{})
	var arena: Dictionary = s.get("arena_records",{}).get("legends",{})
	var now := DM.stamp(c) if not rows.is_empty() else 0
	var time_at := stamp if browsing and stamp>=0 else now
	for p in rows:
		var item: TreeItem = existing[stripe] if reuse else tree.create_item(head)
		for col in range(tree.columns-1):
			item.set_custom_bg_color(col,ALT if stripe%2==1 else PANEL)
		stripe+=1
		var own: bool = p["id"]=="you"
		var legend := classic.has(str(p["id"])) or arena.has(str(p["id"]))
		var tint := ICE if own else (GREEN if bool(p.get("pro",false)) or legend else WHITE)
		var tag := " · DM LEGEND" if legend else ""
		var person: Dictionary = c if own else World.profile(c,str(p["id"]))
		var nickname := str(p["name"])+(" (вы)" if own else "")+tag
		var weapon := str(p.get("weapon","—"))
		var data := [str(stripe),AgeUI.append_caption(nickname,person,int(c.get("day",1)),ui.ui_language),"Deagle" if weapon=="Desert Eagle" else weapon,str(int(p["elo"])),str(LevelBadge.level(int(p["elo"])))]
		if connected:
			data.append_array(_numbers(p))
		var member := DM.display_status(c,person,now)
		data.append(member)
		for j in range(data.size()):
			var value := str(data[j])
			var ink := display_status_color(member) if j==data.size()-1 else tint
			if not reuse:
				_cell(item,j,value,ink)
			else:
				if item.get_text(j)!=value: item.set_text(j,value)
				# Reset base colors: weapon and HS exceptions are applied below.
				item.set_custom_color(j,ink)
		item.set_custom_bg_color(data.size()-1,display_status_fill(member))
		if not reuse:
			for col in [1,3,data.size()-1]: item.set_custom_font(col,strong)
		item.set_tooltip_text(data.size()-1,"CYBERSHOKE "+member)
		var weapon_col := 2
		if weapon in DM.WEAPONS:
			item.set_icon(weapon_col,LoadoutArt.scoreboard_icon(weapon))
			item.set_icon_max_width(weapon_col,icon_width)
			item.set_custom_color(weapon_col,LoadoutArt.scoreboard_tint(weapon))
		elif reuse:
			item.set_icon(weapon_col,null)
		item.set_text_alignment(weapon_col,HORIZONTAL_ALIGNMENT_LEFT)
		item.set_tooltip_text(weapon_col,weapon+" · "+"Текущее оружие")
		if connected:
			item.set_metadata(2,weapon)
			item.set_metadata(5,p.get("joined_at",-1))
			_score_hint(item,p,active)
		item.set_icon(0,LevelBadge.texture(int(p["elo"])))
		item.set_icon_max_width(0,24)
		item.set_text_alignment(0,HORIZONTAL_ALIGNMENT_LEFT)
		item.set_text_alignment(1,HORIZONTAL_ALIGNMENT_LEFT)
		item.set_icon(1,Art.account_avatar(c,str(p["id"])))
		item.set_icon_max_width(1,24)
		item.set_metadata(0,str(p["id"]))
		if not reuse:
			for col in range(tree.columns): item.set_selectable(col,true)
		if own:
			for col in range(tree.columns): item.set_custom_bg_color(col,Color("#20453f"))
		var hint := "Открыть профиль: "+str(p["name"])
		if legend: hint+="\nDM LEGEND · "+_legend_note(s,str(p["id"]))
		var age_hint := AgeUI.hint(person,int(c.get("day",1)),ui.ui_language)
		if not age_hint.is_empty(): hint+="\n"+age_hint
		if connected and not own and p.has("joined_at"):
			hint+="\n"+"На сервере: %d мин"%maxi(0,time_at-int(p["joined_at"]))
		if connected and not own and p.get("rhythm") is Dictionary:
			if not hint.is_empty(): hint+="\n"
			hint+=_rhythm_text(ui,p["rhythm"])
		if not own and not str(p.get("habit","")).is_empty():
			hint+="\n"+"Привычка: "+_habit_name(ui,str(p["habit"]))
		if not own and str(p.get("training_focus","")) in ["OPENING","MECHANICS"]:
			if not hint.is_empty(): hint+="\n"
			hint+="План: первые дуэли" if p["training_focus"]=="OPENING" else "План: слабая механика"
		if not own and not str(p.get("club","")).is_empty():
			if not hint.is_empty(): hint+="\n"
			hint+="Команда: "+str(p["club"])
		if bool(p.get("pro",false)) and not own:
			var profile := Rules.contact_profile(c,str(p["id"]))
			if not profile.is_empty():
				var window := DM.pro_window(c,profile,int(c.get("day",1)))
				if not hint.is_empty(): hint+="\n"
				hint+="Обычное игровое время DM: "+Calendar.clock_text(window.x)+"–"+Calendar.clock_text(window.y)
		if not hint.is_empty():
			item.set_tooltip_text(0,hint)
			item.set_tooltip_text(1,hint)
	if not reuse and is_instance_valid(scrollbar):
		scrollbar.set_deferred("value",scroll)
	if connected:
		_remember_scores(tree,source,rows,sort_mode)
	else:
		tree.set_meta(&"dm_score_order",-1)
	var info := _server_control(root,"DMRosterInfo") as Label
	var table_hint := "K/D и HS% после входа" if not connected else ("Состав выбранного сервера" if browsing else "В игре · текущая сессия")
	info.text = ("%d/%d · " % [rows.size(),DM.CAPACITY])+table_hint

static func _weapon_category(root: Control, weapon: String, active: Dictionary) -> void:
	# The selector can be one packet ahead of the equipped item. A packet
	# belongs only to the weapon under which it settled, even while browsing
	# another server. Never use total HS or the old row for this card.
	var category := _server_control(root,"DMWeaponCategory") as Label
	if not is_instance_valid(category) or category.is_queued_for_deletion(): return
	var connected := not active.is_empty()
	var splits: Variant = active.get("weapon_stats")
	var selected: Variant = splits.get(weapon) if splits is Dictionary else null
	var kills := int(selected.get("k",-1)) if selected is Dictionary else -1
	var heads := int(selected.get("hs",-1)) if selected is Dictionary else -1
	var prior: Variant = category.get_meta(&"dm_weapon_sample",false)
	if (prior is Array and prior.size()==4 and prior[0]==weapon and prior[1]==kills
			and prior[2]==heads and prior[3]==connected): return
	var kind := LoadoutArt.category(weapon)
	var caption := "ВИНТОВКА" if kind=="RIFLE" else ("СНАЙПЕР" if kind=="SNIPER" else "ПИСТОЛЕТ")
	var hint := ""
	if connected:
		caption += " · HS "+DMScores.hs_percent(kills,heads)
		hint = "HS только с этим оружием за текущую сессию"
	_stable_ink(category,LoadoutArt.tint(weapon))
	if category.text!=caption: category.text=caption
	if category.tooltip_text!=hint: category.tooltip_text=hint
	category.set_meta(&"dm_weapon_sample",[weapon,kills,heads,connected])

static func _render_training(ui,s: Dictionary,active: Dictionary,connected: bool) -> void:
	var c: Dictionary = ui.career
	var root: Control = ui.page_container
	var status := _server_control(root,"DMStatus") as Label
	var caption := _map_status(ui,active,connected)
	if status.text!=caption: status.text=caption
	var preview := _server_control(root,"DMWeaponPreview") as TextureRect
	if is_instance_valid(preview): preview.texture=LoadoutArt.texture(ui.dm_weapon)
	var lighting := _server_control(root,"DMWeaponGlow") as TextureRect
	if is_instance_valid(lighting): lighting.texture=LoadoutArt.glow(ui.dm_weapon)
	var weapon_name := _server_control(root,"DMWeaponName") as Label
	if is_instance_valid(weapon_name): weapon_name.text=ui.dm_weapon
	var energy := _server_control(root,"DMEnergy") as Label
	energy.text = "Энергия %d / 100"%int(Calendar.state(c)["energy"])
	var fatigue_label := _server_control(root,"DMFatigue") as Label
	if is_instance_valid(fatigue_label):
		var fatigue_value := float(Form.ensure(c)["fatigue"])
		fatigue_label.text="Усталость %.0f/100"%fatigue_value
		var fatigue_bar := _server_control(root,"DMFatigueBar") as ProgressBar
		if is_instance_valid(fatigue_bar): fatigue_bar.value=fatigue_value
		_stable_ink(fatigue_label,Color("#ffad6e") if fatigue_value>=35.0 else Color("#e6bc92"))
	(_server_control(root,"DMEnergyBar") as ProgressBar).value = float(Calendar.state(c)["energy"])
	var stat := _server_control(root,"DMSessionStats") as Label
	var summary: Dictionary = active if connected else s["last_session"]
	var values: Array[Label] = []
	for key in ["K","D","KD","HS"]:
		values.append(_server_control(root,"DMLiveValue"+key) as Label)
	_session_numbers(stat,values,summary,connected)
	var rhythm_label := _server_control(root,"DMRhythm") as Label
	if is_instance_valid(rhythm_label):
		var rhythm: Dictionary = summary.get("rhythm",{}) if summary.get("rhythm",{}) is Dictionary else {}
		rhythm_label.visible = connected or not rhythm.is_empty()
		var rhythm_line := _server_control(root,"DMRhythmLine") as Control
		if is_instance_valid(rhythm_line): rhythm_line.visible=rhythm_label.visible
		rhythm_label.text = "Форма: ожидание первой перестрелки" if rhythm.is_empty() else _rhythm_text(ui,rhythm)
		if not rhythm.is_empty():
			rhythm_label.modulate=Color.WHITE
		_stable_ink(rhythm_label,Color("#ff8b9b") if rhythm.get("phase")=="FADING" else ICE)
	var warmup := _server_control(root,"DMWarmup") as Label
	if is_instance_valid(warmup):
		var status_now := preload("res://scripts/dm_warmup_view.gd").describe(c)
		if warmup.text!=status_now["line"]: warmup.text=status_now["line"]
		if warmup.tooltip_text!=status_now["tip"]: warmup.tooltip_text=status_now["tip"]
		warmup.mouse_filter=Control.MOUSE_FILTER_PASS
		_stable_ink(warmup,GREEN if status_now["active"] else MUTED)
	var program: Dictionary = s.get("program",{})
	if program.get("status","")=="TRAINING":
		var info := _server_control(root,"DMOpeningStatus") as Label
		if is_instance_valid(info): _opening_status(ui,info,program,active)
	var gains := _server_control(root,"DMGains") as Label
	var keys := DM.focus(ui.dm_weapon,ui.dm_style)
	var lines: Array[String] = []
	for key in keys:
		var value := float(active.get("gain",{}).get(key,0.0)) if connected else 0.0
		lines.append(skill_name(ui,str(key))+(" +%.3f"%value if connected else ""))
	gains.text = "Лимит обучения: %.2f ед. осталось"%Attributes.remaining_practice(c)
	gains.tooltip_text="Развиваем: "+" · ".join(lines)
	var attributes: Dictionary=Attributes.ensure(c)["attributes"]
	for i in range(3):
		var cell := _server_control(root,"DMSkillCell%d"%i) as PanelContainer
		if not is_instance_valid(cell): continue
		cell.visible=i<keys.size()
		if i>=keys.size(): continue
		var key := str(keys[i])
		var skill := cell.find_child("DMSkillTitle%d"%i,true,false) as Label
		var value := cell.find_child("DMSkillValue%d"%i,true,false) as Label
		skill.text=skill_name(ui,key)
		value.text="+%.3f"%float(active.get("gain",{}).get(key,0.0)) if connected else "%.1f"%float(attributes.get(key,0.0))
		cell.tooltip_text="Прирост за текущую сессию" if connected else "Текущий уровень навыка"
	var notice := _server_control(root,"DMNotice") as Label
	var reason := DM._training_reason(c,1) if connected else DM.reason(c)
	var blocked := _why(ui,reason)
	if ui.match_busy:
		blocked="Сначала заверши текущий матч."
	elif ui.planner_running or (ui.activity_busy and not connected and not ui.dm_waiting):
		blocked="Сначала заверши текущее действие."
	var message := str(ui.dm_notice).strip_edges()
	if not blocked.is_empty() and not message.contains(blocked):
		message = blocked if message.is_empty() else message+" · "+blocked
	if stat.has_meta(&"dm_pending_choice"): stat.remove_meta(&"dm_pending_choice")
	if connected and active.get("queued_setup") is Dictionary:
		var pending: Dictionary=active["queued_setup"]
		var next_weapon := str(pending.get("weapon",""))
		var next_style := str(pending.get("style",""))
		stat.set_meta(&"dm_pending_choice",[next_weapon,next_style,weakref(notice),message])
		var setup_note := "После текущего эпизода: %s · %s"%[next_weapon,style_name(ui,next_style)]
		message=setup_note if message.is_empty() else message+" · "+setup_note
	notice.text=message if not message.is_empty() else "1 ед. энергии за 3 мин. Для роста навыков нужна полная минута хотя бы с двумя соперниками."
	var join := _server_control(root,"DMJoin") as Button
	if is_instance_valid(join):
		_stable_ink(notice,Studio.GOLD if not blocked.is_empty() else MUTED)
		join.text="Подключиться" if DM.can_join(c,ui.dm_server) else "Встать в очередь"
		var allow_choice: bool=reason=="AIM_CUP" and not ui.match_busy and not ui.planner_running and not ui.activity_busy
		join.disabled=not allow_choice and (not reason.is_empty() or not blocked.is_empty())
		SharedSkin.set_button_hint(join,"Сначала откроется выбор по заявке на кубок AIM." if allow_choice else blocked)
		var pro := _server_control(root,"DMJoinPro") as Button
		if is_instance_valid(pro):
			var elite := DM.tier(c)=="ELITE"
			pro.disabled=join.disabled or not elite
			var pro_hint := blocked
			if not elite: pro_hint = "Требуется тариф ELITE." if blocked.is_empty() else "Требуется тариф ELITE. "+blocked
			SharedSkin.set_button_hint(pro,pro_hint)

static func _habit_name(ui,key: String) -> String:
	var ru: String = {"REGULAR":"Обычная тренировка","HARDWORKER":"Хардворкер","SNIPER":"Снайпер","PERFECTIONIST":"Перфекционист","TILT":"Эмоциональный","RECORD_HUNTER":"Охотник за рекордами","PRO_WARMUP":"Короткая разминка PRO"}.get(key,key)
	var en: String = {"REGULAR":"Regular","HARDWORKER":"Hardworker","SNIPER":"Sniper","PERFECTIONIST":"Perfectionist","TILT":"Emotional","RECORD_HUNTER":"Record hunter","PRO_WARMUP":"Pro warm-up"}.get(key,key)
	return localize(ui,ru,en)

static func _group_name(ui,key: String) -> String:
	var ru: String = {"AGGRESSIVE":"Агрессивные","SNIPER":"Снайперы (AWP)","PASSIVE":"Позиционные / пассивные","PRO":"Профессионалы","PEER":"Близкий ELO (±200)"}.get(key,key)
	var en: String = {"AGGRESSIVE":"Aggressive","SNIPER":"Snipers (AWP)","PASSIVE":"Positional / passive","PRO":"Professionals","PEER":"Similar Elo (±200)"}.get(key,key)
	return localize(ui,ru,en)

static func _analysis_month_title(key: String) -> String:
	var parts: PackedStringArray = key.split("-")
	if parts.size()!=2: return key
	var names := ["Январь","Февраль","Март","Апрель","Май","Июнь","Июль","Август","Сентябрь","Октябрь","Ноябрь","Декабрь"]
	var month := clampi(int(parts[1]),1,12)
	return "%s %s" % [names[month-1],parts[0]]

static func _analysis_period_picker(ui,parent: Control,selected: String,months: Array) -> OptionButton:
	var picker := OptionButton.new()
	picker.name="DMMatchupPeriod"
	studio_picker(picker,238)
	picker.size_flags_horizontal=Control.SIZE_FILL
	picker.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	picker.add_theme_font_size_override("font_size",16)
	picker.add_item("Все время")
	picker.set_item_metadata(0,"ALL")
	var selected_index := 0
	for raw_key in months:
		var key := str(raw_key)
		picker.add_item(_analysis_month_title(key))
		var index := picker.item_count-1
		picker.set_item_metadata(index,key)
		if key==selected: selected_index=index
	if months.is_empty():
		picker.add_item("Месяцы появятся позже")
		picker.set_item_metadata(1,"")
		picker.set_item_disabled(1,true)
		picker.tooltip_text="В старых сохранениях общий итог сохранён без дат отдельных дуэлей. Точная помесячная разбивка начнётся с новых матчей."
	else:
		picker.tooltip_text="Выбери всю историю или отдельный календарный месяц."
	picker.select(selected_index)
	picker.item_selected.connect(func(index: int) -> void:
		var next_period := str(picker.get_item_metadata(index))
		if next_period.is_empty(): return
		ui.set_meta("dm_matchup_period",next_period)
		ui.call("_dm_tab","ANALYTICS")
	)
	parent.add_child(picker)
	return picker

static func _build_duel_analytics(ui,root: Control) -> void:
	var width: float = UISizes.workspace_size(ui).x
	var ledger := DM.state(ui.career)
	var months := DuelStats.month_keys(ledger)
	var period_key := str(ui.get_meta("dm_matchup_period","ALL"))
	if period_key!="ALL" and not months.has(period_key):
		period_key="ALL"
		ui.set_meta("dm_matchup_period","ALL")
	var totals := RivalView.analysis(DuelStats.period(ledger,period_key))
	var lifetime := RivalView.analysis(DuelStats.period(ledger,"ALL"))
	var all: Array = totals.get("ALL",[0,0])
	var duel_count := int(all[0])+int(all[1])
	var lifetime_pair: Array = lifetime.get("ALL",[0,0])
	var lifetime_count := int(lifetime_pair[0])+int(lifetime_pair[1])
	var monthly_pair := [0,0]
	for month_key_value in months:
		var month_all := RivalView.pair(DuelStats.period(ledger,str(month_key_value)).get("ALL"))
		if month_all.is_empty(): continue
		monthly_pair[0]+=int(month_all[0])
		monthly_pair[1]+=int(month_all[1])
	var monthly_count := int(monthly_pair[0])+int(monthly_pair[1])
	var legacy_duels := maxi(0,lifetime_count-monthly_count)
	var win_rate := 100.0*float(all[0])/maxi(1,duel_count)
	var win_rate_text := "—"
	if duel_count>0:
		win_rate_text="%.1f%%"%win_rate
	var kd_text := DMScores.ratio(int(all[0]),int(all[1]))
	var period_caption := "Вся сохранённая история" if period_key=="ALL" else _analysis_month_title(period_key)

	var hero := studio_panel(root)
	var overview := studio_layout(ui,hero)
	var intro := stack(overview,5)
	Studio.title(intro,"Разбор дуэлей","Эффективность против разных соперников")
	if overview is HBoxContainer: intro.size_flags_stretch_ratio=1.45
	Studio.metric(overview,"Дуэли",DuelStats.format_count(duel_count) if totals.has("ALL") else "—",WHITE,24)
	Studio.metric(overview,"Победы / поражения","%d / %d"%[int(all[0]),int(all[1])] if totals.has("ALL") else "—",WHITE,24)
	Studio.metric(overview,"Доля побед",win_rate_text,GREEN,24)
	Studio.metric(overview,"K/D",kd_text,ICE,24)
	_analysis_period_picker(ui,overview,period_key,months)

	var layout := studio_layout(ui,root)
	var box := studio_panel(layout)
	box.name="DMOpponentAnalysis"
	if layout is HBoxContainer: box.get_parent().size_flags_stretch_ratio=0.8
	Studio.title(box,"Группы соперников",period_caption+" · ELO и стиль на момент дуэли")
	if legacy_duels>0:
		var note := "%s дуэлей без дат входят в общий итог."%DuelStats.format_count(legacy_duels) if period_key=="ALL" else "Дуэли без дат доступны только в общем итоге."
		box.add_child(label(note,15,Studio.GOLD,true))
	if months.is_empty() and lifetime_count>0:
		box.add_child(label("Месячная статистика появится после новых DM-сессий.",15,MUTED,true))
	var rec := DuelStats.recommendation(totals) if duel_count>0 else ""
	if duel_count<=0:
		Studio.empty(box,ui,"DMDuelsEmpty","Дуэлей пока нет","Заверши тренировку или выбери другой период.")
		Studio.copy(box,"Как появится разбор",18,WHITE,true)
		Studio.copy(box,"После тренировки увидишь долю побед и K/D против каждой группы. Для рекомендации нужно не меньше 60 дуэлей в группе.",16,MUTED,false,true)
	else:
		for key in DuelStats.GROUPS:
			var pair: Array=totals.get(key,[0,0])
			var n := int(pair[0])+int(pair[1])
			var category_rate := 100.0*float(pair[0])/maxi(1,n)
			var tint := MUTED if n<60 else (GREEN if int(pair[0])>=int(pair[1]) else Studio.GOLD)
			var category := Studio.tile(box,ALT,11,Studio.GOLD if key==rec else EDGE)
			var heading := row(category)
			var group := server_strong(_group_name(ui,key),18,WHITE,true)
			group.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			heading.add_child(group)
			Studio.copy(heading,"%.1f%%"%category_rate if n>0 else "—",22,tint,true)
			var line := row(category)
			var message := "%d побед   ·   %d поражений   ·   K/D %s"%[int(pair[0]),int(pair[1]),DMScores.ratio(int(pair[0]),int(pair[1]))] if n>0 else "Нет записанных дуэлей"
			Studio.copy(line,message,15,MUTED,false,true)
			Studio.copy(line,"%d из 60 дуэлей"%n if n<60 else "%s дуэлей"%DuelStats.format_count(n),15,tint,true)
			var progress := studio_bar(category,category_rate/100.0,tint)
			progress.tooltip_text="Доля выигранных дуэлей: %.1f%%"%category_rate if n>0 else "Нет измерений"
		box.add_child(label("Группы пересекаются. Для сравнения нужно хотя бы 60 дуэлей в группе.",15,MUTED,true))
		if rec.is_empty():
			var observed := false
			for key in DuelStats.GROUPS:
				var recorded: Array=totals.get(key,[0,0])
				if int(recorded[0])+int(recorded[1])>=60: observed=true
			var message := "В группах с достаточной выборкой нет доли побед ниже 45%." if observed else "Данных для рекомендации пока недостаточно."
			box.add_child(label(message,16,MUTED,true))
		else:
			var hint := Studio.tile(box,Color("#302719"),11,Color("#584326"))
			Studio.copy(hint,"Обрати внимание: "+_group_name(ui,rec),18,Studio.GOLD,true,true)
			Studio.copy(hint,"Сравни следующую тренировку с этим периодом: отличаются ли доля побед и K/D?",15,WHITE,false,true)

	var rivals := RivalView.prepare(ui.career,ledger.get("rivalries"))
	var ids := rivals.keys()
	var saved: Dictionary=ui.get_meta("dm_rival_filters",{})
	var viewer := Compare.viewer(ui.career)
	if saved.get("viewer",[])!=viewer: saved={"viewer":viewer}
	ui.set_meta("dm_rival_filters",saved)
	var sorted := {}
	var rival_box := studio_panel(layout)
	rival_box.name="DMRivalries"
	var rival_heading := row(rival_box,8)
	Studio.title(rival_heading,"Личные противостояния","За всё сохранённое время. Выбранный месяц на этот раздел не влияет.")
	rival_heading.tooltip_text="Показаны доступные соперники. История без совпадающего публичного ника не привязывается к новому профилю."
	var amount := Studio.copy(rival_heading,"Соперников: %d"%ids.size(),16,ICE,true)
	Studio.copy(rival_box,"От двух встреч. Встреча — от %d дуэлей с одним игроком за тренировку. В личный счёт входят и более короткие сессии."%DuelStats.MIN_DUELS,14,MUTED,false,true)
	var search := studio_field(LineEdit.new())
	search.name="DMRivalSearch"
	search.text=str(saved.get("query",""))
	search.placeholder_text="Найти соперника по нику"
	search.clear_button_enabled=true
	search.custom_minimum_size.y=43
	search.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	search.add_theme_font_size_override("font_size",16)
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.add_theme_stylebox_override("normal",style(BG,EDGE,8))
	var filters: BoxContainer = HBoxContainer.new() if width>=640 else VBoxContainer.new()
	filters.add_theme_constant_override("separation",7)
	rival_box.add_child(filters)
	filters.add_child(search)
	var picker := studio_picker(OptionButton.new())
	picker.name="DMRivalPicker"
	picker.clip_text=true
	picker.custom_minimum_size.y=43
	picker.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	picker.add_theme_font_size_override("font_size",16)
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	picker.add_theme_stylebox_override("normal",style(BG,EDGE,8))
	picker.add_theme_stylebox_override("hover",style(Color("#1b353b"),STUDIO_ICE,8))
	filters.add_child(picker)
	picker.size_flags_stretch_ratio=1.5
	var sort_picker := studio_picker(OptionButton.new(),190)
	sort_picker.name="DMRivalSort"
	sort_picker.add_item("Больше дуэлей")
	sort_picker.add_item("Больше встреч")
	sort_picker.add_item("Недавно встречались")
	sort_picker.add_item("По нику")
	sort_picker.select(clampi(int(saved.get("sort",0)),0,sort_picker.item_count-1))
	sort_picker.custom_minimum_size=Vector2(232,43) if width>=640 else Vector2(0,43)
	sort_picker.add_theme_font_size_override("font_size",16)
	sort_picker.size_flags_horizontal=Control.SIZE_FILL
	sort_picker.tooltip_text="Порядок списка соперников. По умолчанию — общее число дуэлей."
	filters.add_child(sort_picker)
	var pages := studio_picker(OptionButton.new(),154)
	pages.name="DMRivalPage"
	pages.clip_text=true
	pages.size_flags_horizontal=Control.SIZE_SHRINK_END
	pages.tooltip_text="Страницы сохранённых противостояний"
	pages.hide()
	rival_box.add_child(pages)
	var empty := Studio.empty(rival_box,ui,"DMRivalEmpty","Нет повторных встреч" if ids.is_empty() else "Соперник не найден","Здесь увидишь счёт личных встреч и последние результаты против одного игрока." if ids.is_empty() else "Проверь ник или очисти строку поиска.",false)
	if ids.is_empty():
		Studio.copy(rival_box,"Где найти игроков",18,WHITE,true)
		var entry := row(rival_box)
		Studio.copy(entry,"Уже знаешь ник? В профилях DM можно посмотреть историю игрока до следующей встречи.",16,MUTED,false,true)
		var directory := studio_button(entry,"Профили DM  ›",Callable(ui,"_dm_tab").bind("PROFILES"),"DMRivalDirectory")
		directory.size_flags_horizontal=Control.SIZE_FILL
		directory.custom_minimum_size.x=168
		directory.disabled=ui.activity_busy or ui.match_busy
	var results := stack(rival_box,8)
	var duel_card := studio_panel(results,ALT,EDGE,14)
	var matchup := row(duel_card,10)
	matchup.alignment=BoxContainer.ALIGNMENT_CENTER
	var compact_matchup: bool = width<520
	var avatar_dimension := 54 if compact_matchup else 112
	var own_profile: Dictionary=World.player_profile(ui.career)
	var own_elo := int(own_profile.get("elo",0))
	var own_side := stack(matchup,4)
	own_side.alignment=BoxContainer.ALIGNMENT_CENTER
	own_side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var own_avatar := studio_portrait(own_side,ui.career,"you",avatar_dimension)
	own_avatar.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var own_caption := server_strong(str(ui.career.get("player_name","Ты")),18,GREEN)
	own_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	own_side.add_child(own_caption)
	var own_rating := row(own_side,3)
	own_rating.alignment=BoxContainer.ALIGNMENT_CENTER
	if own_elo>0:
		var own_badge: TextureRect=LevelBadge.make(own_elo,true,24,0,24)
		own_badge.name="DMRivalOwnFaceitBadge"
		own_rating.add_child(own_badge)
	var own_elo_label := label("%d ELO"%own_elo if own_elo>0 else "ELO —",15,STUDIO_MINT,true)
	own_elo_label.name="DMRivalOwnElo"
	own_rating.add_child(own_elo_label)
	var center := stack(matchup,4)
	center.alignment=BoxContainer.ALIGNMENT_CENTER
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.custom_minimum_size.x=0 if compact_matchup else 150
	var center_tag := server_strong("ЛИЧНЫЕ ВСТРЕЧИ",14,STUDIO_MUTE)
	center_tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(center_tag)
	var score := server_strong("— : —",28 if compact_matchup else 41,WHITE,true)
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(score)
	var kd_label := server_strong("",20,GREEN)
	kd_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(kd_label)
	var enemy_side := stack(matchup,4)
	enemy_side.alignment=BoxContainer.ALIGNMENT_CENTER
	enemy_side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var enemy := TextureRect.new()
	enemy.name="DMRivalAvatar"
	enemy.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	enemy.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	enemy.custom_minimum_size=Vector2(avatar_dimension,avatar_dimension)
	enemy.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	enemy_side.add_child(enemy)
	var enemy_caption := server_strong("Соперник",18,ICE)
	enemy_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	enemy_side.add_child(enemy_caption)
	var enemy_rating := row(enemy_side,3)
	enemy_rating.alignment=BoxContainer.ALIGNMENT_CENTER
	# This ledger records no historical FACEIT score or account identity.
	# Do not replace it with the current owner's ELO or account avatar.
	var enemy_elo_label := label("ELO —",15,ICE,true)
	enemy_elo_label.name="DMRivalElo"
	enemy_elo_label.tooltip_text="Рейтинг ELO на момент встречи не сохранился."
	enemy_rating.add_child(enemy_elo_label)
	var trend := label("",16,WHITE,true)
	trend.name="DMRivalTrend"
	duel_card.add_child(trend)
	var detail := server_strong("",17,STUDIO_MUTE,true)
	detail.name="DMRivalDelta"
	duel_card.add_child(detail)
	var share := ProgressBar.new()
	share.name="DMRivalWinShare"
	share.max_value=100
	share.step=0.0
	share.show_percentage=false
	share.custom_minimum_size.y=10
	share.add_theme_stylebox_override("background",style(Color("#202e36"),Color("#202e36"),0))
	share.add_theme_stylebox_override("fill",style(STUDIO_MINT,STUDIO_MINT,0))
	duel_card.add_child(share)
	var recent_heading := Studio.copy(results,"Последние зачётные встречи",18,WHITE,true,true)
	var recent_table := _table(results,["Дата","K","D","K/D"],"DMRivalRecent",230)
	studio_tree(recent_table)
	recent_table.add_theme_constant_override("v_separation",4)
	var same_viewer := func() -> bool:
		return is_same(ui.career.get("cybershoke"),ledger) and Compare.viewer(ui.career)==viewer
	var stale := func():
		results.hide()
		picker.clear()
		picker.disabled=true
		pages.hide()
		empty.show()
		amount.text="Обнови поиск"
		enemy.texture=null
		enemy_caption.text="—"
		enemy_caption.tooltip_text=""
		saved.erase("id")
	var open_profile := func():
		if picker.selected<0 or not same_viewer.call():
			stale.call()
			return
		var id := str(picker.get_item_metadata(picker.selected))
		var record: Dictionary=rivals.get(id,{})
		if not record.get("available",false): return
		var person := ContactView.profile(ui.career,id)
		if person.is_empty() or str(person["name"]).strip_edges()!=record["name"]:
			stale.call()
			return
		ui._dm_open_platform_profile(id)
	var profile_button := studio_button(results,"Профиль соперника  ›",open_profile,"DMRivalProfile",true)
	profile_button.custom_minimum_size.y=44
	profile_button.add_theme_font_size_override("font_size",17)
	var render := func(i: int):
		if i<0 or i>=picker.item_count: return
		var id := str(picker.get_item_metadata(i))
		var r: Dictionary = rivals[id]
		saved["id"]=id
		var available := bool(r["available"])
		own_avatar.show()
		enemy.visible=available
		enemy.texture=Art.portrait(id) if available else null
		enemy_caption.text=str(r["name"])
		enemy_caption.tooltip_text=enemy_caption.text
		score.text="%d : %d"%[int(r["k"]),int(r["d"])]
		kd_label.text=DMScores.ratio(int(r["k"]),int(r["d"]))+" K/D"
		kd_label.tooltip_text="Без смертей K/D не считается." if int(r["d"])==0 else ""
		_stable_ink(kd_label,MUTED if int(r["d"])==0 else (STUDIO_MINT if int(r["k"])>=int(r["d"]) else Color("#f0a77f")))
		var encounters := int(r["k"])+int(r["d"])
		share.value=100.0*float(r["k"])/maxi(1,encounters)
		var last_date := Calendar.date_text(int(r["last_day"])) if int(r["last_day"])>0 else "—"
		trend.text="Встреч: %d · Дуэлей: %d · Победы: %.1f%% · Последняя сессия: %s"%[int(r["meetings"]),encounters,share.value,last_date]
		profile_button.disabled=not available
		SharedSkin.set_button_hint(profile_button,"Публичный ник в этой записи не подтверждён. Сохранился только результат." if not available else "")
		recent_table.clear()
		var recent_root := recent_table.create_item()
		var recent_rows: Array=r.get("recent",[])
		recent_heading.text="Последние зачётные встречи" if not recent_rows.is_empty() else "Детали встреч не сохранились"
		recent_table.visible=not recent_rows.is_empty()
		for j in range(recent_rows.size()-1,maxi(-1,recent_rows.size()-6),-1):
			var sample: Array=recent_rows[j]
			var item := recent_table.create_item(recent_root)
			var cells := [Calendar.date_text(int(sample[2])),str(int(sample[0])),str(int(sample[1])),DMScores.ratio(int(sample[0]),int(sample[1]))]
			for col in range(cells.size()): _cell(item,col,cells[col])
		detail.add_theme_color_override("font_color",MUTED)
		if int(r["meetings"])>=10 and r["early"].size()==5 and recent_rows.size()==5:
			var first := DuelStats.sample_sum(r["early"])
			var recent := DuelStats.sample_sum(r["recent"])
			var before := float(first[0])/maxi(1,int(first[0])+int(first[1]))
			var after := float(recent[0])/maxi(1,int(recent[0])+int(recent[1]))
			detail.text="Первые 5 / последние 5: K/D %s → %s   ·   Победы %.1f%% → %.1f%%"%[DMScores.ratio(int(first[0]),int(first[1])),DMScores.ratio(int(recent[0]),int(recent[1])),before*100.0,after*100.0]
			if not is_equal_approx(before,after):
				detail.add_theme_color_override("font_color",Color("#74e3cf") if after>before else Color("#e8a579"))
		else:
			detail.text="Динамика: после 10 встреч" if int(r["meetings"])<10 else "Для сравнения не хватает данных о первых или последних пяти встречах."
	var fill := func(query: String,requested: int):
		var sort_mode := sort_picker.selected
		if not sorted.has(sort_mode): sorted[sort_mode]=RivalView.sorted_ids(rivals,sort_mode)
		if not same_viewer.call():
			stale.call()
			return
		var visible := RivalView.visible_ids(ui.career,rivals,sorted[sort_mode])
		var matches := RivalView.search(visible,rivals,query)
		saved["query"]=query
		saved["sort"]=sort_mode
		var count := matches.size()
		var page_count := ceili(float(count)/RivalView.PAGE)
		var page := clampi(requested,0,maxi(0,page_count-1))
		var selected_index := 0
		if requested<0:
			var position := matches.find(str(saved.get("id","")))
			if position>=0:
				page=floori(float(position)/RivalView.PAGE)
				selected_index=position%RivalView.PAGE
		pages.clear()
		pages.visible=page_count>1
		if pages.visible:
			for n in range(page_count):
				pages.add_item("%d–%d / %d"%[n*RivalView.PAGE+1,mini(count,(n+1)*RivalView.PAGE),count])
			pages.select(page)
		amount.text="Соперников: %d"%count if count==visible.size() else "Найдено: %d / %d"%[count,visible.size()]
		picker.clear()
		var first_index := page*RivalView.PAGE
		for i in range(first_index,mini(count,first_index+RivalView.PAGE)):
			var id := str(matches[i])
			var r: Dictionary=rivals[id]
			picker.add_item(str(r["caption"]))
			var item_index := picker.item_count-1
			picker.set_item_metadata(item_index,id)
			picker.set_item_tooltip(item_index,str(r["caption"]))
		picker.disabled=picker.item_count==0
		sort_picker.disabled=visible.is_empty()
		filters.visible=not visible.is_empty()
		empty.visible=picker.item_count==0
		results.visible=picker.item_count>0
		if picker.item_count>0:
			picker.select(selected_index if selected_index>=0 else 0)
			render.call(picker.selected)
		else:
			enemy_caption.text="—"
			score.text="—"
			kd_label.text=""
			enemy.texture=null
			enemy_caption.tooltip_text=""
			own_avatar.hide()
			enemy.hide()
			trend.text="Тренируйтесь с одними и теми же игроками." if ids.is_empty() else "Попробуйте другой никнейм."
			detail.text=""
			share.value=0
			recent_table.clear()
			profile_button.disabled=true
	search.text_changed.connect(func(query: String): fill.call(query,-1))
	sort_picker.item_selected.connect(func(_index: int): fill.call(search.text,-1))
	pages.item_selected.connect(func(index: int): fill.call(search.text,index))
	picker.item_selected.connect(func(i: int):
		if i<0 or i>=picker.item_count: return
		var chosen := str(picker.get_item_metadata(i))
		if not same_viewer.call() or RivalView.visible_ids(ui.career,rivals,[chosen]).is_empty():
			stale.call()
			return
		render.call(i))
	fill.call(search.text,-1)

static func _rhythm_text(ui,rhythm: Dictionary) -> String:
	var phase := str(rhythm.get("phase","IDLE"))
	var ru: String = {"COLD":"Холодный старт","WARMING":"Разогрев","PEAK":"Пик","FADING":"Спад концентрации","IDLE":"Нет соперников"}.get(phase,"—")
	var en: String = {"COLD":"Cold start","WARMING":"Warming up","PEAK":"Peak","FADING":"Focus fading","IDLE":"No opponents"}.get(phase,"—")
	return localize(ui,ru,en)+" · "+"Фокус %.0f%%"%float(rhythm.get("focus",0.0))+" · %+.1f"%float(rhythm.get("modifier",0.0))

static func _session_rhythm(_ui,root: Control,s: Dictionary) -> void:
	var last: Dictionary = s["last_session"]
	var review := RhythmView.render(root,last,SessionReportUI.visit_clock(last))
	if review.is_empty(): return
	studio_tree(review["table"])
	var box: Control=review["box"]
	var timeline: Array=review["rows"]
	Studio.title(box,"Фраги в минуту","Последние 12 сохранённых отрезков. Под столбцом указана минута окончания.")
	# Wrap at the actual width rather than stretching a narrow statistics tab.
	var bars := HFlowContainer.new()
	bars.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bars.add_theme_constant_override("h_separation",7)
	bars.add_theme_constant_override("v_separation",6)
	box.add_child(bars)
	var start := maxi(0,timeline.size()-12)
	var max_rate := 1.0
	for i in range(start,timeline.size()):
		max_rate=maxf(max_rate,float(timeline[i]["pace"]))
	for i in range(start,timeline.size()):
		var part: Dictionary=timeline[i]
		var rate := float(part["pace"])
		var col := Studio.tile(bars,ALT,8)
		var card := col.get_parent() as Control
		card.size_flags_horizontal=Control.SIZE_FILL
		card.custom_minimum_size.x=77
		var tint := GREEN if part["peak"] else ICE
		Studio.copy(col,str(part["cells"][7]),19,tint,true)
		var bar := studio_bar(col,maxf(0.0,rate)/max_rate,tint)
		if rate<0: bar.modulate.a=0.0
		Studio.copy(col,"%d мин"%int(part["end"]),14,MUTED)

static func _personal_tabs(tabs: TabContainer) -> void:
	tabs.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	tabs.add_theme_font_override("font",UISizes.strong_font(UISizes.make_theme().default_font))
	tabs.add_theme_font_size_override("font_size",16)
	tabs.add_theme_color_override("font_selected_color",GREEN)
	tabs.add_theme_color_override("font_unselected_color",MUTED)
	tabs.add_theme_color_override("font_hovered_color",WHITE)
	tabs.add_theme_constant_override("h_separation",10)
	for state in ["tab_selected","tab_unselected","tab_hovered"]:
		var ink := GREEN if state=="tab_selected" else EDGE
		var bg := Color("#16352f") if state=="tab_selected" else (ALT if state=="tab_hovered" else PANEL)
		var cap := style(bg,ink,7)
		cap.content_margin_left=16
		cap.content_margin_right=16
		cap.set_border_width_all(0)
		cap.border_width_bottom=2
		cap.set_corner_radius_all(3)
		tabs.add_theme_stylebox_override(state,cap)

static func _build_personal(ui,root: Control,s: Dictionary) -> void:
	# The personal page was more than two screens tall. Keep every statistic
	# but place it in an explicit viewport-sized section with local scrolling.
	var views := ViewportFit.tabs(ui,root,"DMPersonalView",[
		"Динамика","История",
		"Подготовка","Сравнение",
		"Игроки DM"])
	var tabs := root.get_node("DMPersonalViewViews") as TabContainer
	_personal_tabs(tabs)
	var focus := SessionReportUI.refresh_focus(ui,tabs)
	ProgressUI.build(ui,views[0],s,focus)
	var box := studio_panel(views[1])
	var header := row(box,8)
	var total := SessionReportUI.personal_view(s)
	var source := "Итоги за карьеру и до 20 последних тренировок."
	if total["archive"]: source="Только по сохранённым тренировкам (до 20). Общего итога нет."
	elif total["incomplete"]: source="Итог за карьеру сохранился не полностью. В списке до 20 тренировок."
	elif total["sessions"]<0: source="Здесь появятся итоги тренировок и до 20 последних отчётов."
	Studio.title(header,"История тренировок",source+" Двойной щелчок по строке открывает отчёт.")
	var profile_link := studio_button(header,"Мой профиль DM  ›",Callable(ui,"_dm_open_platform_profile").bind("you"),"DMOwnProfileLink")
	profile_link.size_flags_horizontal=Control.SIZE_FILL
	profile_link.custom_minimum_size.x=206
	var metrics := row(box)
	for value in [["Сессии",Period.label(int(total["sessions"]))],["Время",total["elapsed"]],["K / D",Period.score(total)],["K/D",Period.ratio(total)],["HS%",Period.heads(total)]]:
		var measure := Studio.metric(metrics,str(value[0]),str(value[1]),GREEN if value[0]=="K/D" else WHITE)
		measure.mouse_filter=Control.MOUSE_FILTER_STOP
		measure.tooltip_text="%s: %s"%[value[0],value[1]]
	if total["partial_time"]:
		Studio.copy(box,SessionClock.PARTIAL_HINT,14,MUTED,false,true)
	var gains: Dictionary=total["gain"]
	var gain_line := row(box,8)
	for key in Attributes.MECHANICS:
		var chip := server_strong("%s    %s"%[skill_name(ui,key),SessionReportUI.gain_label(gains,key)],16,GREEN)
		chip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		chip.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		chip.add_theme_stylebox_override("normal",style(Color("#10332e"),Color("#23574e"),9))
		gain_line.add_child(chip)
	var history := _table(box,["Начало","Карта","Оружие","Время","K","D","K/D","HS%"],"DMHistory",410 if DM.tier(ui.career)!="FREE" else 590)
	studio_tree(history)
	history.select_mode=Tree.SELECT_ROW
	history.set_column_expand_ratio(0,3)
	for col in [1,2,3]: history.set_column_expand_ratio(col,2)
	for col in history.columns: history.set_column_custom_minimum_width(col,[165,92,110,93,42,42,67,61][col])
	var head := history.create_item()
	for session in s["history"]:
		if not session is Dictionary or session.is_empty(): continue
		var item := history.create_item(head)
		item.set_metadata(0,session)
		var k := Period.count(session,"k")
		var d := Period.count(session,"d")
		var data := [SessionReportUI.visit_stamp(session),DM.Maps.history_label(session),SessionReport.loadout_title(session),
			SessionReportUI.visit_clock(session)["elapsed"],Period.label(k),Period.label(d),DMScores.ratio(k,d),Period.heads(session)]
		var hint := "Открыть отчёт  ·  "+SessionReport.end_text(session)
		for j in range(data.size()):
			_cell(item,j,str(data[j]),GREEN if j==6 and d>0 and k>d else WHITE)
			item.set_selectable(j,true)
			item.set_tooltip_text(j,hint)
	var expired := SessionReportUI.restore_history(history,head,focus)
	if head.get_child_count()==0:
		history.hide()
		Studio.empty(box,ui,"DMHistoryEmpty","Сессий пока нет","Заверши первую тренировку. Здесь появятся карта, время и результаты сессии.")
	else:
		var show_visit := func(): SessionReportUI.selected_visit(ui,history)
		history.item_activated.connect(show_visit)
		if expired:
			Studio.copy(box,"Не удалось найти выбранную тренировку среди последних 20. Показана самая новая.",14,Studio.GOLD,false,true)
		var open_visit := studio_button(header,"Отчёт  ›",show_visit,"DMHistoryReport",true)
		open_visit.size_flags_horizontal=Control.SIZE_FILL
		open_visit.custom_minimum_size.x=105
		open_visit.tooltip_text="Открыть отчёт по выделенной строке"
	_session_rhythm(ui,views[2],s)
	if DM.tier(ui.career)!="FREE":
		var totals := DM.weapon_history(ui.career)
		if not totals.is_empty():
			var breakdown := studio_panel(views[1])
			Studio.copy(breakdown,"Оружие за последние 20 сессий",19,WHITE,true)
			var stats := _table(breakdown,["Оружие","Время","K / D","K/D","K/min","HS%"],"DMEquipmentHistory",mini(212,52+totals.size()*34))
			studio_tree(stats)
			var root_item := stats.create_item()
			for w in totals:
				var stat: Dictionary=totals[w]
				var ticks := -1 if bool(stat.get("missing_time",false)) else int(stat.get("observed_ticks",0))
				var values := [str(w),SessionClock.split_time(stat),"%d / %d"%[int(stat["k"]),int(stat["d"])],DMScores.ratio(int(stat["k"]),int(stat["d"])),SessionClock.per_minute(int(stat["k"]),ticks),_live_hs(stat)]
				var item := stats.create_item(root_item)
				for i in range(values.size()): _cell(item,i,str(values[i]),ICE if i==3 else WHITE)
			Studio.copy(breakdown,"Только сессии с сохранённой разбивкой. «≥» означает неполное время, темп по нему не считаем.",14,MUTED,false,true)
		elif not s["history"].is_empty():
			box.add_child(label("Разбивка по оружию появится после новых тренировок.",15,MUTED))
	if views[2].get_child_count()==0:
		Studio.empty(views[2],ui,"DMPrepEmpty","Пока нет разбора сессии","После тренировки появится разбор по отрезкам: фокус, темп и число соперников.",s.get("program",{}).is_empty())
	_program_card(ui,views[2],s)
	_comparison_card(ui,views[3],s)
	var directory := studio_layout(ui,views[4])
	_legends_card(ui,directory,s)
	var contacts := stack(directory,0)
	var show_contacts := func(index: int):
		if index!=4: return
		for child in contacts.get_children():
			contacts.remove_child(child)
			child.queue_free()
		_personal_contacts(ui,contacts,focus)
	tabs.tab_changed.connect(show_contacts)
	show_contacts.call(tabs.current_tab)

static func _personal_contacts(ui,root: Control,focus: Dictionary) -> void:
	var prefs: Dictionary=focus.get("contacts",{})
	focus["contacts"]=prefs
	var people := ContactView.directory(ui.career,prefs)
	if people.is_empty():
		var note := ContactView.RULES if ContactView.Accounts.signed_in(ui.career) else "Войди в FACEIT, чтобы увидеть знакомых этого аккаунта."
		var empty := studio_panel(root,ALT)
		empty.name="DMPeopleEmpty"
		Studio.title(empty,"Знакомые по DM",note)
		if ContactView.Accounts.signed_in(ui.career):
			var servers := studio_button(empty,"Выбрать сервер  ›",Callable(ui,"_dm_tab").bind("SERVERS"),"DMPeopleEmptyServers",true)
			servers.disabled=ui.activity_busy or ui.match_busy
			if servers.disabled: servers.tooltip_text="Сначала заверши текущее действие."
		return
	var viewer: Array=prefs["viewer"]
	var panel_box := studio_panel(root)
	Studio.title(panel_box,"Знакомые по DM",ContactView.RULES)
	var tools: Control=stack(panel_box) if UISizes.workspace_size(ui).x<530 else row(panel_box)
	var search := studio_field(LineEdit.new())
	search.name="DMContactSearch"
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.placeholder_text="Ник в DM"
	search.clear_button_enabled=true
	search.text=str(prefs.get("query",""))
	tools.add_child(search)
	var order := studio_picker(OptionButton.new(),194)
	order.name="DMContactOrder"
	for caption in ContactView.HEADINGS: order.add_item(caption)
	order.select(clampi(int(prefs.get("order",0)),0,order.item_count-1))
	tools.add_child(order)
	ContactView.ordered(people,order.selected)
	var nav := row(panel_box,6)
	var counts := Studio.copy(nav,"",14,STUDIO_MUTE,true,true)
	var pages := studio_picker(OptionButton.new(),116)
	pages.name="DMContactPages"
	var previous := studio_button(nav,"‹",func(): pages.item_selected.emit(pages.selected-1),"DMContactPrevious")
	nav.add_child(pages)
	var following := studio_button(nav,"›",func(): pages.item_selected.emit(pages.selected+1),"DMContactNext")
	for arrow in [previous,following]:
		arrow.size_flags_horizontal=Control.SIZE_FILL
		arrow.custom_minimum_size.x=38
	previous.tooltip_text="Предыдущая страница"
	following.tooltip_text="Следующая страница"
	var body := stack(panel_box,5)
	var draw := func(target: int):
		for child in body.get_children():
			body.remove_child(child)
			child.queue_free()
		if Compare.viewer(ui.career)!=viewer or not ContactView.Accounts.signed_in(ui.career):
			nav.hide()
			tools.hide()
			Studio.copy(body,"Войди в FACEIT и заново открой список знакомых.",16,STUDIO_MUTE,false,true)
			return
		var results := ContactView.matches(ui.career,people,search.text)
		var total := results.size()
		var count := maxi(1,ceili(float(total)/ContactView.PAGE))
		if target<0:
			target=0
			for i in total:
				if results[i]["id"]==prefs.get("anchor",""):
					target=floori(float(i)/ContactView.PAGE)
					break
		var page := clampi(target,0,count-1)
		var first := page*ContactView.PAGE
		var last := mini(first+ContactView.PAGE,total)
		prefs["anchor"]=results[first]["id"] if total>0 else ""
		pages.clear()
		for i in count: pages.add_item("%d из %d"%[i+1,count])
		pages.select(page)
		for control in [previous,pages,following]: control.visible=count>1
		previous.disabled=page==0
		following.disabled=page+1>=count
		counts.text="%d–%d из %d"%[first+1,last,total] if total>0 else "Нет совпадений"
		if total==0:
			Studio.copy(body,"Проверь ник в DM или очисти поиск.",16,STUDIO_MUTE,false,true)
			return
		Studio.copy(body,"Личный счёт: ты : соперник. Только зачтённые заходы.",14,STUDIO_MUTE,false,true)
		for i in range(first,last):
			_contact_row(ui,body,viewer,results[i],i-first)
	pages.item_selected.connect(draw)
	search.text_changed.connect(func(value: String):
		prefs["query"]=value
		draw.call(0))
	order.item_selected.connect(func(index: int):
		prefs["order"]=index
		ContactView.ordered(people,index)
		draw.call(0))
	draw.call(-1)

static func _contact_row(ui,parent: Control,viewer: Array,item: Dictionary,index: int) -> void:
	var person := ContactView.current(ui.career,viewer,item)
	if person.is_empty(): return
	var id := str(item["id"])
	var line := row(Studio.tile(parent,ALT,7),8)
	line.add_child(Art.view(Art.portrait(id),Vector2(48,48)))
	var info := stack(line,2)
	var open := func():
		if ContactView.current(ui.career,viewer,item).is_empty(): return
		ui._dm_open_platform_profile(id)
	var link := studio_button(info,str(item["name"])+"  ›",open,"DMContact%d"%index)
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.tooltip_text="Профиль DM  ·  "+str(item["name"])
	if ui.activity_busy or ui.match_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting:
		link.tooltip_text+="\nКраткая карточка без выхода из занятия."
	var life: Variant=person.get("career_life")
	if not item["retired"] and life is Dictionary and not str(life.get("club","")).is_empty():
		var habit := DM.pro_window(ui.career,person,int(ui.career.get("day",1)))
		link.tooltip_text+="\nОбычное окно DM: "+Calendar.clock_text(habit.x)+"–"+Calendar.clock_text(habit.y)
		if habit.y<habit.x: link.tooltip_text+=" (+1 день)"
	var stamp := Calendar.date_text(int(item["last"])) if int(item["last"])>0 else "—"
	var detail := "%d дн.  ·  Последний зачёт: %s"%[int(item["days"]),stamp]
	if item["retired"]: detail+="  ·  Архив"
	Studio.copy(info,detail,14,STUDIO_MUTE,false,true)
	var score := Studio.copy(line,str(item["score"]),17,GREEN if int(item["total"])>=0 else STUDIO_MUTE,true)
	score.clip_text=true
	score.custom_minimum_size.x=112
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	score.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	score.tooltip_text="Ты : соперник  ·  %s\nДуэлей за зачтённые заходы: %d"%[str(item["score"]),int(item["total"])] if int(item["total"])>=0 else "Полный счёт не сохранился"
	score.mouse_filter=Control.MOUSE_FILTER_PASS

static func _opening_status(ui,info: Label,p: Dictionary,active: Dictionary) -> void:
	var target := int(active.get("target_minutes",ui.get_meta("dm_target_minutes",0)))
	var total := int(active.get("minutes",0))
	var counted := int(active.get("opening_drill_minutes",0))
	var left := maxi(0,DM.OPENING_REQUIRED-counted)
	var limit := mini(target,DM.OPENING_MAX) if target>0 else DM.OPENING_MAX
	var hint := ""
	var ink := Studio.ICE
	if int(p.get("last_session_day",-1))==int(ui.career.get("day",1)):
		hint = "Сегодня уже есть зачёт. Следующий возможен завтра."
	elif total>DM.OPENING_MAX:
		hint = "Лимит превышен. Для зачёта нужен новый заход."
		ink = Studio.GOLD
	elif left==0:
		hint = "Можно выходить. Для зачёта не превышай %d полных минут за заход."%DM.OPENING_MAX
		ink = GREEN
	elif limit-total<left:
		hint = "До конца лимита не набрать ещё %d мин. Нужен новый заход."%left
		ink = Studio.GOLD
	elif ui.dm_weapon!="AK-47" or ui.dm_style!="TAP":
		hint = "Для зачёта выбери AK-47 и режим «%s»."%style_name(ui,"TAP")
		ink = Studio.GOLD
	elif target>DM.OPENING_MAX or target<=0:
		hint = "Выйди вручную, пока полных минут не больше %d."%DM.OPENING_MAX
		ink = Studio.GOLD
	elif not active.is_empty():
		hint = "Нужно ещё %d мин. по программе."%left
	else:
		hint = "Лимит: %d мин. Меняется до входа на сервер."%target
	if not active.is_empty():
		hint = "По программе: %d мин. (нужно %d) · Всего: %d мин.\n"%[counted,DM.OPENING_REQUIRED,total]+hint
	if info.text!=hint: info.text=hint
	_stable_ink(info,ink)

static func _program_card(ui,root: Control,s: Dictionary) -> void:
	var p: Dictionary = s.get("program",{})
	if p.is_empty():
		return
	var card := studio_panel(root,PANEL,EDGE,12)
	var layout := studio_layout(ui,card)
	var box := stack(layout,4)
	box.name="DMProgram"
	Studio.copy(box,"Программа первых дуэлей",19,WHITE,true)
	var before := int(p.get("baseline_w",0))+int(p.get("baseline_l",0))
	var after := int(p.get("review_w",0))+int(p.get("review_l",0))
	var baseline := 100.0*float(p.get("baseline_w",0))/maxf(1.0,float(before))
	var follow := 100.0*float(p.get("review_w",0))/maxf(1.0,float(after))
	box.add_child(label("Исходный матч: %d / %d первых дуэлей (%.0f%%)"%[int(p.get("baseline_w",0)),before,baseline],13,MUTED,true))
	if p.get("status","")=="TRAINING":
		var track := stack(layout,7)
		track.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		track.add_child(server_strong("Дней с зачётом: %d / %d"%[int(p.get("sessions",0)),DM.OPENING_DAYS],16,GREEN,true))
		studio_bar(track,float(p.get("sessions",0))/float(DM.OPENING_DAYS))
		box.add_child(label("За один заход: от %d мин. с AK-47 в режиме «%s» при двух и более соперниках. Весь заход до %d полных минут. Один зачёт в день."%[DM.OPENING_REQUIRED,style_name(ui,"TAP"),DM.OPENING_MAX],14,MUTED,true))
		var info := label("",14,Studio.ICE,true)
		info.name="DMOpeningStatus"
		track.add_child(info)
		_opening_status(ui,info,p,s["session"])
		if ui.dm_tab=="SERVERS" and s["session"].is_empty():
			var duration := root.find_child("DMDuration",true,false) as OptionButton
			if is_instance_valid(duration):
				duration.item_selected.connect(func(_index: int):
					if is_instance_valid(info): _opening_status(ui,info,p,{}))
		var prepare := studio_button(layout,"Выбрать тренировку",Callable(ui,"_open_analysis_dm").bind({}),"DMPrepareProgram")
		prepare.custom_minimum_size.x=240
		prepare.size_flags_horizontal=Control.SIZE_FILL
		prepare.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		prepare.disabled = ui.activity_busy or ui.match_busy or ui.planner_running
		prepare.tooltip_text="Сначала заверши текущее действие." if prepare.disabled else "Настроить профиль и лимит времени без подключения к серверу."
	else:
		var completed := str(p.get("status",""))=="COMPLETE"
		box.add_child(label("Повторная проверка: %d матчей, %d / %d дуэлей (%.0f%%)"%[int(p.get("review_matches",0)),int(p.get("review_w",0)),after,follow] if after>0 else "Сыграй следующие матчи FACEIT для сравнения.",14,GREEN,true))
		box.add_child(label("Наблюдаемая разница: %+.1f п.п. Это не доказательство эффекта тренировки."%(follow-baseline) if completed else "Нужно ≥3 матчей и ≥12 первых дуэлей после программы.",12,MUTED,true))

static func _comparison_number(stats: Dictionary,key: String) -> String:
	var value: Variant = stats.get(key)
	if value==null: return "—"
	return "%.1f%%"%float(value) if key=="hs_pct" else "%.2f"%float(value)

static func _comparison_period(stats: Dictionary) -> String:
	var start := int(stats["first"])
	var end := int(stats["last"])
	var period := Calendar.date_text(start)
	if end!=start: period+=" → "+Calendar.date_text(end)
	return "%s   ·   %d мин."%[period,int(stats["minutes"])]

static func _comparison_blank(index: Dictionary,query: String) -> String:
	if int(index["mine"])==0:
		return "В этом формате у тебя нет отрезков за последние 90 дней. Нужны полные 15 минут на сервере от 6 игроков."
	if int(index["pairs"])==0:
		return "Твоих отрезков: %d. Нужны хотя бы два с одинаковыми условиями."%int(index["mine"])
	if not index["people"].is_empty() and not query.strip_edges().is_empty():
		return "Среди игроков с подходящими отрезками этот ник не найден. Попробуй другую часть ника."
	return "У тебя уже есть пара отрезков. У других доступных игроков пока нет двух совпадений."

static func _comparison_card(ui,root: Control,s: Dictionary) -> void:
	var box := studio_panel(root)
	box.name="DMCompare"
	Studio.title(box,"Сравнение с игроком","За последние 90 дней у каждого должно быть хотя бы два отрезка по 15 минут. Берём все подходящие отрезки для твоего последнего совпадения.")
	var prefs: Dictionary = ui.get_meta("dm_compare_prefs",{})
	var cache := {}
	# Keep only public labels through a clock-driven rebuild of this same view.
	# Opening a career or visiting the page normally always builds a fresh index.
	if ui.get("live_page_refreshing")==true and ui.has_meta("dm_compare_continuation"):
		var previous: Dictionary=ui.get_meta("dm_compare_continuation")
		cache=previous.duplicate()
	if ui.has_meta("dm_compare_continuation"): ui.remove_meta("dm_compare_continuation")
	var viewer := Compare.viewer(ui.career)
	if prefs.get("viewer",[])!=viewer: prefs={"viewer":viewer,"query":"","chosen":{}}
	ui.set_meta("dm_compare_prefs",prefs)
	var controls := row(box,5)
	var pace := studio_picker(_record_picker(controls,["Арена","Классика"],"DMCompareFormat",int(ui.get_meta("dm_compare_pace",0))))
	pace.tooltip_text=DM_PACE_HINT
	var search := studio_field(LineEdit.new())
	search.name = "DMCompareSearch"
	search.placeholder_text = "Ник соперника"
	search.clear_button_enabled=true
	search.text=str(prefs.get("query",""))
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(search)
	var picker := studio_picker(OptionButton.new())
	picker.name = "DMComparePlayer"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.clip_text = true
	controls.add_child(picker)
	var pages := studio_picker(OptionButton.new(),128)
	pages.name="DMComparePage"
	pages.clip_text=true
	pages.tooltip_text="Показаны только игроки с сопоставимыми отрезками"
	pages.hide()
	controls.add_child(pages)
	var output := server_strong("",17,GREEN,true)
	output.name="DMCompareResult"
	box.add_child(output)
	var empty := Studio.empty(box,ui,"DMCompareEmpty","Сравниваем только похожие условия","В одном формате должны совпасть карта, оружие, диапазоны числа игроков и силы соперников. Арена и Классика считаются отдельно.",false)
	var display := stack(box,10)
	display.hide()
	var camps := studio_layout(ui,display)
	var spans: Array[Label]=[]
	var facts: Array[Label]=[]
	var names: Array[Label]=[]
	var portraits: Array[TextureRect]=[]
	var metrics := []
	for side in range(2):
		var tint := GREEN if side==0 else ICE
		var half := studio_panel(camps,BG,EDGE,14)
		var banner := row(half,12)
		portraits.append(studio_portrait(banner,ui.career,"you",72))
		var player := server_strong("",22,tint)
		player.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		names.append(player)
		banner.add_child(player)
		spans.append(Studio.copy(half,"",14,STUDIO_MUTE,false,true))
		facts.append(Studio.copy(half,"",15,WHITE,true,true))
		var strips := row(half)
		var fields := []
		for stat in ["Отрезки","K/D","HS%","Фраги/мин"]: fields.append(Studio.metric(strips,stat,"—",tint,23))
		metrics.append(fields)
	Studio.title(display,"Твоя динамика","Ранние и поздние отрезки в тех же условиях. Без смертей нет K/D, без фрагов нет HS%.")
	var parts := Studio.copy(display,"",14,STUDIO_MUTE,false,true)
	var change := row(display)
	var deltas: Array[Label]=[]
	for stat in ["K/D","HS%","Фраги/мин"]: deltas.append(Studio.metric(change,stat,"—",WHITE,22))
	var book_for_view := func() -> Dictionary:
		if not is_same(ui.career.get("cybershoke"),s): return {}
		if pace.selected!=0: return s
		return s["arena_records"] if s.get("arena_records") is Dictionary else {}
	var render := func(i: int):
		var options: Array = cache.get("page",[])
		if i<0 or i>=options.size(): return
		var option: Dictionary = options[i]
		var id := str(option["id"])
		var nickname := Compare.current_name(ui.career,option)
		var allowed: bool=is_same(ui.career.get("cybershoke"),s) and Compare.viewer(ui.career)==prefs["viewer"] and ContactView.permitted(ContactView.visibility(ui.career),id)
		if not allowed or nickname.is_empty() or nickname!=str(option["name"]):
			prefs["chosen"].erase(pace.selected)
			portraits[1].texture=null
			names[1].text=""
			names[1].tooltip_text=""
			display.hide()
			empty.show()
			output.text="Список игроков изменился. Обнови поиск."
			cache.clear()
			if ui.has_meta("dm_compare_continuation"): ui.remove_meta("dm_compare_continuation")
			picker.clear()
			picker.disabled=true
			pages.hide()
			return
		prefs["chosen"][pace.selected]=id
		if cache.get("rendered","")==id and display.visible: return
		var book: Dictionary = book_for_view.call()
		var samples: Dictionary=book["comparison_samples"] if book.get("comparison_samples") is Dictionary else {}
		var r := Compare.compare(samples,id,int(ui.career.get("day",1)),DM.WEAPONS,DM.WINDOW)
		if r.is_empty():
			display.hide()
			empty.show()
			output.text="Недостаточно сопоставимых отрезков: "+nickname
			return
		cache["rendered"]=id
		var a: Dictionary = r["own"]
		var b: Dictionary = r["npc"]
		var e: Dictionary = r["early"]
		var l: Dictionary = r["late"]
		var density := str(Compare.DENSITY[int(r["density"])])
		display.show()
		empty.hide()
		output.text="%s   /   %s   /   %s игроков   /   Сила соперников %d–%d"%[r["map"],r["weapon"],density,int(r["opposition"])*15,mini(100,int(r["opposition"])*15+14)]
		names[0].text=str(ui.career.get("player_name","Игрок"))+" (ты)"
		names[1].text=nickname
		portraits[1].texture=Art.portrait(id)
		for side in range(2):
			var source: Dictionary=a if side==0 else b
			names[side].tooltip_text=names[side].text
			spans[side].text=_comparison_period(source)
			facts[side].text="Фраги: %d    ·    Смерти: %d    ·    В голову: %d"%[source["k"],source["d"],source["hs"]]
			metrics[side][0].text=str(source["windows"])
			for j in range(3):
				var key: String=["kd","hs_pct","kpm"][j]
				metrics[side][j+1].text=_comparison_number(source,key)
		parts.text=_comparison_period(e)+"     /     "+_comparison_period(l)
		for j in range(3):
			var stat: String=["kd","hs_pct","kpm"][j]
			deltas[j].text=_comparison_number(e,stat)+"  →  "+_comparison_number(l,stat)
			var ink := WHITE
			if e[stat]!=null and l[stat]!=null:
				ink=GREEN if l[stat]>e[stat] else (Studio.GOLD if l[stat]<e[stat] else WHITE)
			_stable_ink(deltas[j],ink)
	var fill := func(requested: int):
		var book: Dictionary = book_for_view.call()
		var signature := Compare.stamp(ui.career,book,pace.selected==0)
		if prefs["viewer"]!=signature[0]:
			prefs["viewer"]=signature[0]
			prefs["chosen"]={}
			search.text=""
		if cache.get("stamp",[])!=signature:
			cache.clear()
			cache["stamp"]=signature
			cache["index"]=Compare.directory(ui.career,book,DM.WEAPONS)
		# Restrict the selector before counting and paging. Restrictions can
		# change without any new match or change to the comparison revision.
		var index: Dictionary=cache["index"].duplicate(false)
		var eligible := []
		for candidate in ContactView.visible_options(ui.career,index["people"]):
			if Compare.current_name(ui.career,candidate)==candidate["name"]: eligible.append(candidate)
		index["people"]=eligible
		ui.set_meta("dm_compare_continuation",{"stamp":signature,"index":index})
		prefs["query"]=search.text
		var matching := Compare.filter_people(index["people"],search.text)
		var count := matching.size()
		var page_count := ceili(float(count)/Compare.PAGE)
		var current := clampi(requested,0,maxi(0,page_count-1))
		var choice := 0
		if requested<0:
			var preferred := str(prefs["chosen"].get(pace.selected,""))
			if not preferred.is_empty():
				for j in matching.size():
					if matching[j]["id"]==preferred:
						current=floori(float(j)/Compare.PAGE)
						choice=j%Compare.PAGE
						break
		pages.clear()
		pages.visible=page_count>1
		if pages.visible:
			for page in range(page_count):
				pages.add_item("%d–%d / %d"%[page*Compare.PAGE+1,mini(count,(page+1)*Compare.PAGE),count])
			pages.select(current)
		picker.clear()
		picker.disabled=count==0
		picker.tooltip_text="Подходящих игроков: %d"%count
		if count==0:
			display.hide()
			empty.show()
			output.text=_comparison_blank(index,search.text)
			portraits[1].texture=null
			names[1].text=""
			names[1].tooltip_text=""
			cache["page"]=[]
			cache.erase("rendered")
			return
		var first := current*Compare.PAGE
		var options := matching.slice(first,mini(count,first+Compare.PAGE))
		cache["page"]=options
		for option in options:
			if Compare.current_name(ui.career,option)!=str(option["name"]):
				picker.clear()
				picker.disabled=true
				display.hide()
				empty.show()
				output.text="Список игроков изменился. Обнови поиск."
				cache.clear()
				pages.hide()
				ui.remove_meta("dm_compare_continuation")
				return
			picker.add_item(str(option["name"]))
			picker.set_item_metadata(picker.item_count-1,option["id"])
		picker.select(choice)
		render.call(choice)
	search.text_changed.connect(func(_value: String): fill.call(0))
	pages.item_selected.connect(fill)
	picker.item_selected.connect(func(selected: int):
		var signature := Compare.stamp(ui.career,book_for_view.call(),pace.selected==0)
		if signature!=cache.get("stamp",[]): fill.call(-1)
		else: render.call(selected))
	pace.item_selected.connect(func(selected: int):
		ui.set_meta("dm_compare_pace",selected)
		fill.call(-1))
	# Personal has five subviews. Do no cohort work in the other four.
	box.visibility_changed.connect(func():
		if box.is_visible_in_tree(): fill.call(-1)
		else: cache.clear())
	if box.is_visible_in_tree(): fill.call(-1)

static func _legend_note(s: Dictionary,id: String) -> String:
	var titles := PackedStringArray()
	for arena in [true,false]:
		var book: Dictionary = s.get("arena_records",{}) if arena else s
		var title: Dictionary = book.get("legends",{}).get(id,{})
		if title.is_empty(): continue
		titles.append("%s · №%d · %d / %d за 15 мин" % ["Арена" if arena else "Классика",int(title["rank"]),int(title["k"]),int(title["d"])])
	return "\n".join(titles)

static func _legends_card(ui,root: Control,s: Dictionary) -> void:
	var box := studio_panel(root)
	box.name="DMLegends"
	Studio.title(box,"Легенды DM",DM_LEGEND_RULES)
	Studio.copy(box,"Выше тот, у кого больше фрагов, при равенстве — меньше смертей. Выпал из тройки — потерял значок. При нехватке отрезков место не переходит четвёртому.",14,MUTED,false,true)
	var count := 0
	var listing := StandingView.new()
	var titles: Array=s.get("arena_records",{}).get("legends",{}).values()
	titles.append_array(s.get("legends",{}).values())
	listing.snapshot(ui.career,titles)
	for arena in [true,false]:
		var book: Dictionary = s.get("arena_records",{}) if arena else s
		var legends: Dictionary = book.get("legends",{})
		var field: int = book.get("record_podium",{}).get("proof",{}).size()
		var format_name := "Арена" if arena else "Классика"
		Studio.copy(box,"%s  ·  %d из %d  ·  В таблице: %d" % [format_name,legends.size(),DM.RecordPodium.PLACES,field],16,WHITE,true,true)
		if legends.is_empty():
			Studio.copy(box,"До открытия зачёта: ещё %d разных игроков." % (DM.RecordPodium.FIELD-field) if field<DM.RecordPodium.FIELD else "Пока никто из тройки не выполнил условия.",14,MUTED,false,true)
			continue
		var ids := legends.keys()
		ids.sort_custom(func(a,b): return int(legends[a]["rank"])<int(legends[b]["rank"]))
		for key in ids:
			var id := str(key)
			var r: Dictionary = legends[id]
			var line := row(Studio.tile(box,ALT,9),9)
			Studio.copy(line,"№%d"%int(r["rank"]),18,Studio.GOLD,true)
			line.add_child(Art.view(listing.portrait(ui.career,id),Vector2(48,48)))
			if listing.names.has(id):
				var nickname := studio_button(line,listing.caption(id),Callable(ui,"_dm_open_platform_profile").bind(id),"NicknameLink")
				nickname.alignment=HORIZONTAL_ALIGNMENT_LEFT
				nickname.add_theme_font_size_override("font_size",17)
				nickname.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			else:
				Studio.copy(line,StandingView.HIDDEN,15,MUTED,false,true)
			var result := Studio.copy(line,"%d / %d"%[int(r["k"]),int(r["d"])],17,GREEN,true)
			result.tooltip_text = "%s · %s · Фраги / смерти за 15 мин" % [str(r["map"]),Calendar.date_text(int(r["day"]))]
			result.mouse_filter = Control.MOUSE_FILTER_PASS
			if listing.names.has(id):
				var link := studio_button(line,"Профиль  ›",Callable(ui,"_dm_open_platform_profile").bind(id),"DMLegend%d"%count)
				link.size_flags_horizontal=Control.SIZE_FILL
				link.custom_minimum_size.x=125
			count+=1

# Platform profiles and seasonal rankings share exact recorded combat totals.
# Career workspace: handcrafted, native Godot controls, not raster mockups.
const STUDIO_SURFACE := PANEL
const STUDIO_EDGE := EDGE
const STUDIO_INK := WHITE
const STUDIO_MUTE := MUTED
const STUDIO_ICE := ICE
const STUDIO_MINT := GREEN

static func studio_panel(parent: Control, fill: Color = STUDIO_SURFACE, accent: Color = STUDIO_EDGE, pad: int = 13) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := style(fill,accent,pad)
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	return stack(frame,6)

static func studio_side(parent: Control, width: int = 335) -> VBoxContainer:
	var body := studio_panel(parent,ALT)
	var frame := body.get_parent() as PanelContainer
	frame.custom_minimum_size.x=width if parent is HBoxContainer else 0
	frame.size_flags_horizontal=Control.SIZE_FILL if parent is HBoxContainer else Control.SIZE_EXPAND_FILL
	return body

static func studio_layout(ui,parent: Control) -> BoxContainer:
	var layout: BoxContainer=HBoxContainer.new() if UISizes.workspace_size(ui).x>=1150 else VBoxContainer.new()
	layout.add_theme_constant_override("separation",9)
	parent.add_child(layout)
	return layout

static func studio_kicker(parent: Control, value: String, tint: Color = STUDIO_MINT) -> void:
	var heading := server_strong(value,14,tint,true)
	heading.add_theme_color_override("font_color",tint)
	parent.add_child(heading)

static func studio_field(field: LineEdit) -> LineEdit:
	field.custom_minimum_size.y=maxf(field.custom_minimum_size.y,40.0)
	field.add_theme_stylebox_override("normal",style(BG,EDGE,8))
	field.add_theme_stylebox_override("focus",style(Color("#1b353b"),STUDIO_MINT,8))
	field.add_theme_stylebox_override("read_only",style(PANEL,STUDIO_EDGE,8))
	field.add_theme_color_override("font_color",STUDIO_INK)
	field.add_theme_color_override("font_placeholder_color",STUDIO_MUTE)
	return field

static func studio_picker(picker: OptionButton, min_width: int = 0) -> OptionButton:
	picker.custom_minimum_size.y=maxf(picker.custom_minimum_size.y,40.0)
	if min_width>0: picker.custom_minimum_size.x=min_width
	picker.clip_text=true
	picker.add_theme_font_size_override("font_size",14)
	picker.add_theme_stylebox_override("normal",style(BG,EDGE,8))
	picker.add_theme_stylebox_override("hover",style(Color("#1b353b"),STUDIO_ICE,8))
	picker.add_theme_stylebox_override("pressed",style(Color("#20453f"),STUDIO_MINT,8))
	picker.add_theme_color_override("font_color",STUDIO_INK)
	picker.add_theme_color_override("font_hover_color",WHITE)
	return picker

static func studio_rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color=STUDIO_EDGE
	line.custom_minimum_size.y=1
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

static func studio_button(parent: Control, value: String, cb: Callable, key: String, primary: bool = false) -> Button:
	var button := action(parent,value,cb,key)
	button.custom_minimum_size.y=40
	button.add_theme_font_size_override("font_size",14)
	button.add_theme_stylebox_override("normal",style(ALT,EDGE,9))
	button.add_theme_stylebox_override("hover",style(Color("#1b353b"),STUDIO_ICE,9))
	button.add_theme_stylebox_override("pressed",style(ALT,STUDIO_MINT,9))
	button.add_theme_stylebox_override("disabled",style(ALT,EDGE,9))
	button.add_theme_color_override("font_color",STUDIO_INK)
	button.add_theme_color_override("font_hover_color",WHITE)
	button.add_theme_color_override("font_pressed_color",WHITE)
	button.add_theme_color_override("font_disabled_color",STUDIO_MUTE)
	if primary: Studio.primary(button)
	return button

static func studio_portrait(parent: Control, c: Dictionary, id: String, dimension: int) -> TextureRect:
	var avatar := TextureRect.new()
	avatar.texture=Art.account_avatar(c,id)
	avatar.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.custom_minimum_size=Vector2(dimension,dimension)
	parent.add_child(avatar)
	return avatar

static func studio_bar(parent: Control, fraction: float, tint: Color = STUDIO_MINT) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value=1.0
	bar.step=0.0
	bar.value=clampf(fraction,0.0,1.0)
	bar.show_percentage=false
	bar.custom_minimum_size.y=7
	bar.add_theme_stylebox_override("background",style(ALT,ALT,0))
	bar.add_theme_stylebox_override("fill",style(tint,tint,0))
	parent.add_child(bar)
	return bar

static func _studio_seal(parent: Control,tint: Color,height: int) -> void:
	var seal := Studio.new()
	seal.ink=tint
	seal.seal=true
	seal.custom_minimum_size=Vector2(height*1.6,height)
	seal.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	seal.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(seal)

static func studio_tree(tree: Tree) -> void:
	tree.add_theme_font_size_override("font_size",UISizes.TextReadability.CONTROL_TEXT)
	tree.add_theme_font_size_override("title_button_font_size",UISizes.FONT_SECONDARY)
	tree.add_theme_constant_override("v_separation",4)
	tree.add_theme_constant_override("h_separation",8)
	tree.add_theme_stylebox_override("panel",style(BG,EDGE,6))
	tree.add_theme_stylebox_override("selected",style(Color("#20453f"),STUDIO_MINT,4))
	tree.add_theme_stylebox_override("selected_focus",style(Color("#20453f"),STUDIO_MINT,4))
	tree.add_theme_stylebox_override("cursor",style(Color("#1b353b"),STUDIO_ICE,4))
	tree.add_theme_stylebox_override("cursor_unfocused",style(Color("#1b2637"),STUDIO_EDGE,4))
	tree.add_theme_color_override("font_color",STUDIO_INK)
	tree.add_theme_color_override("font_selected_color",WHITE)
	tree.add_theme_color_override("title_button_color",STUDIO_MUTE)
	tree.add_theme_color_override("title_button_pressed_color",STUDIO_MINT)
	for key in ["title_button_normal","title_button_hover","title_button_pressed"]:
		var cap := style(ALT,EDGE,8)
		cap.set_border_width_all(0)
		cap.set_corner_radius_all(0)
		tree.add_theme_stylebox_override(key,cap)
	tree.add_theme_font_override("title_button_font",UISizes.strong_font(UISizes.make_theme().default_font))

static func _summary_values(parent: Control,ui,a: Array,session_total: Dictionary = {}) -> void:
	var metrics: Control
	if UISizes.workspace_size(ui).x<680.0:
		var grid := GridContainer.new()
		grid.columns=2
		grid.add_theme_constant_override("h_separation",6)
		grid.add_theme_constant_override("v_separation",6)
		parent.add_child(grid)
		metrics=grid
	else:
		metrics=row(parent,6)
	var k := int(a[1])
	var d := int(a[2])
	var ticks := int(a[0])*SessionClock.MINUTE
	var elapsed := "%d мин"%int(a[0]) if ticks>0 else "—"
	if not session_total.is_empty():
		ticks = int(session_total["exact_ticks"])
		elapsed = str(session_total["elapsed"])
	for entry in [["K/D",DMScores.ratio(k,d)],["HS%",DMScores.hs_percent(k,int(a[3]))],["K/min",SessionClock.per_minute(k,ticks)],["Время",elapsed]]:
		var amount := Studio.metric(metrics,str(entry[0]),str(entry[1]),GREEN if entry[0]=="K/D" else WHITE,25)
		amount.mouse_filter=Control.MOUSE_FILTER_STOP
		amount.tooltip_text="%s: %s"%[entry[0],entry[1]]
		if not session_total.is_empty() and session_total["partial_time"] and entry[0] in ["K/min","Время"]:
			amount.tooltip_text+="\n"+SessionClock.PARTIAL_HINT

# Use the same recorded career ledger as the profile's weapon bars, not
# session counts or the bounded recent history. No estimated legacy minutes.
static func profile_weapon_share(minutes: int,total_minutes: int) -> float:
	return clampf(100.0*float(minutes)/float(total_minutes),0.0,100.0) if total_minutes>0 else 0.0

# Stable colors by weapon: distribution and row accents agree on every profile.
static func weapon_share_color(weapon: String) -> Color:
	match weapon:
		"AWP": return Color("#8be9a6")
		"AK-47": return Color("#ffc079")
		"M4A1-S": return Color("#6fe1df")
		"M4A4": return Color("#81afff")
		"Desert Eagle": return Color("#f0d47a")
		"USP-S": return Color("#ee9bbf")
		"Glock-18": return Color("#bca4ff")
		_: return Color("#9eb6d0")

static func _weapon_distribution(ui,parent: Control,group: Dictionary,keys: Array,total: int) -> void:
	if total<=0 or keys.is_empty(): return
	var tracked := 0
	for key in keys: tracked+=maxi(0,int(group[key][0]))
	# Do not draw a misleading 100% stack if an inconsistent old ledger
	# contains more weapon minutes than its recorded total.
	if tracked<=0 or tracked>total: return
	var top := row(parent,5)
	var caption := label("Время с оружием",12,STUDIO_MUTE)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(caption)
	var duration := label("%d мин."%total,13,STUDIO_INK)
	duration.custom_minimum_size.x=65
	duration.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(duration)
	var track := PanelContainer.new()
	track.name="DMWeaponDistribution"
	track.custom_minimum_size.y=12
	track.clip_contents=true
	var skin := style(ALT,EDGE,2)
	skin.set_corner_radius_all(4)
	track.add_theme_stylebox_override("panel",skin)
	parent.add_child(track)
	var segments := row(track,0)
	for key in keys:
		var minutes := maxi(0,int(group[key][0]))
		if minutes==0: continue
		var segment := ColorRect.new()
		segment.color=weapon_share_color(str(key))
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.size_flags_stretch_ratio=float(minutes)
		segment.mouse_filter=Control.MOUSE_FILTER_STOP
		segment.tooltip_text="%s · %.1f%% · %d мин"%[str(key),profile_weapon_share(minutes,total),minutes]
		segments.add_child(segment)
	if tracked<total:
		var rest := ColorRect.new()
		rest.color=Color("#354848")
		rest.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rest.size_flags_stretch_ratio=float(total-tracked)
		rest.tooltip_text="Без разбивки: %d мин."%(total-tracked)
		segments.add_child(rest)

static func _weapon_profile_row(ui,parent: Control,weapon: String,a: Array,total: int,leading: bool) -> void:
	var tint := weapon_share_color(weapon)
	var frame := PanelContainer.new()
	var skin := style(ALT.lerp(tint,0.07 if leading else 0.025),tint.darkened(0.52) if leading else EDGE,5)
	skin.border_width_left=3 if leading else 1
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	var body := stack(frame,3)
	var line := row(body,4)
	var art := LoadoutArt.scoreboard_icon(weapon)
	if art!=null:
		var icon := Art.view(art,Vector2(42,19))
		line.add_child(icon)
	var title := label(weapon,15,WHITE)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.tooltip_text=weapon
	line.add_child(title)
	var percentage := profile_weapon_share(int(a[0]),total)
	var share := label("%.1f%%"%percentage if total>0 else "—",17,tint)
	share.name="DMProfileWeaponShare"
	share.set_meta("weapon",weapon)
	share.set_meta("percentage",percentage)
	share.custom_minimum_size.x=64
	share.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	share.tooltip_text="Доля записанного времени DM"
	line.add_child(share)
	var details := row(body,4)
	var performance := label("%s K/D · %s HS"%[DMScores.ratio(int(a[1]),int(a[2])),DMScores.hs_percent(int(a[1]),int(a[3]))],12,STUDIO_INK)
	performance.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	performance.tooltip_text=performance.text
	details.add_child(performance)
	var duration := label("%d мин."%int(a[0]) if int(a[0])>0 else "—",12,STUDIO_MUTE)
	duration.tooltip_text="Только полные минуты. При смене оружия минута засчитывается основному выбору этого отрезка."
	duration.mouse_filter=Control.MOUSE_FILTER_STOP
	duration.custom_minimum_size.x=65
	duration.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	details.add_child(duration)
	studio_bar(body,percentage/100.0,tint)
	if leading:
		frame.tooltip_text="Самое используемое оружие по времени DM"

# Keep the DM profile's chart and history responsive without changing other tabs.
static func _fill_profile_history(tree: Tree,days: Dictionary,dates: Array,compact: bool,note: Label) -> void:
	tree.clear()
	var head := tree.create_item()
	var totals := CareerDM.blank()
	for stamp in dates:
		var daily: Dictionary=days[stamp]
		var weapons: Dictionary=daily["weapons"]
		var date := Calendar.date_text(int(stamp))
		for j in 4: totals[j]+=int(daily["total"][j])
		for weapon in ProfileView.ordered_keys(weapons):
			var a: Array=weapons[weapon]
			var item := tree.create_item(head)
			var kd := DMScores.ratio(int(a[1]),int(a[2]))
			var hs := DMScores.hs_percent(int(a[1]),int(a[3]))
			var minutes_text := str(int(a[0])) if int(a[0])>0 else "—"
			var values: Array
			if compact:
				values=[date,weapon,minutes_text,"%d / %d"%[int(a[1]),int(a[2])]]
			else:
				values=[date,weapon,minutes_text,str(int(a[1])),str(int(a[2])),kd,hs]
			item.set_metadata(0,int(stamp))
			var caption := "%s · %s\n%d K / %d D · %s K/D · %d HS (%s)\nНажми, чтобы посмотреть график к этой дате."%[date,weapon,a[1],a[2],kd,a[3],hs]
			for column in range(values.size()):
				_cell(item,column,str(values[column]),STUDIO_ICE if column==1 else WHITE)
				item.set_tooltip_text(column,caption)
	tree.visible=not dates.is_empty()
	if dates.is_empty():
		note.text="Нет сохранённых дней с подробной статистикой."
	else:
		note.text="На странице: %d дн. · полных мин.: %d · %d K / %d D · %s K/D · %s HS"%[dates.size(),totals[0],totals[1],totals[2],DMScores.ratio(totals[1],totals[2]),DMScores.hs_percent(totals[1],totals[3])]
	note.tooltip_text="Одна строка на оружие за день. Прочерк в минутах: фраги или смерти есть, но этому оружию не зачли целую минуту. Доли посчитаны по сумме на странице."
	note.mouse_filter=Control.MOUSE_FILTER_STOP

static func _build_platform_profile(ui,root: Control,s: Dictionary) -> void:
	# The outer scroll view still handles small windows and tall weapon lists.
	# Only this page opts into filling the available height.
	root.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var host := root.get_parent() as Control
	if is_instance_valid(host): host.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var c: Dictionary=ui.career
	var directory := studio_panel(root,PANEL,STUDIO_EDGE,7)
	var compact_toolbar: bool = UISizes.workspace_size(ui).x < 760.0
	var search := studio_field(LineEdit.new())
	search.name="DMProfileSearch"
	search.placeholder_text="Поиск по никнейму"
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.clear_button_enabled=true
	search.tooltip_text="Введите никнейм. Enter открывает первое совпадение."
	var controls: Control
	var back: Button
	var directory_title: Label
	var mine: Button
	if compact_toolbar:
		# Keep navigation usable on phone/narrow windows. A single horizontal
		# row used to squeeze the back button between fixed-width controls.
		controls=stack(directory,8)
		var heading := row(controls,8)
		back=studio_button(heading,"‹ Назад",Callable(ui,"_dm_back_from_platform_profile"),"DMProfileBack")
		back.size_flags_horizontal=Control.SIZE_FILL
		back.custom_minimum_size=Vector2(96,39)
		directory_title=server_strong("Профили DM",18,WHITE)
		directory_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		directory_title.clip_text=true
		heading.add_child(directory_title)
		var search_controls := row(controls,8)
		search.custom_minimum_size.x=80
		search_controls.add_child(search)
		mine=studio_button(search_controls,"Мой профиль",Callable(ui,"_dm_open_platform_profile").bind("you"),"DMProfileMine")
		mine.size_flags_horizontal=Control.SIZE_FILL
		mine.custom_minimum_size=Vector2(112,39)
	else:
		controls=row(directory,12)
		back=studio_button(controls,"‹ Назад",Callable(ui,"_dm_back_from_platform_profile"),"DMProfileBack")
		back.size_flags_horizontal=Control.SIZE_FILL
		back.custom_minimum_size.x=125
		directory_title=server_strong("Профили DM",20,WHITE)
		directory_title.custom_minimum_size.x=158
		controls.add_child(directory_title)
		controls.add_child(search)
		mine=studio_button(controls,"Мой профиль",Callable(ui,"_dm_open_platform_profile").bind("you"),"DMProfileMine")
		mine.size_flags_horizontal=Control.SIZE_FILL
		mine.custom_minimum_size.x=172
	# Inline suggestions exist only during a search; no full-directory popup.
	var results_note := label("",12,STUDIO_MUTE,true)
	results_note.name="DMProfileSearchHint"
	results_note.hide()
	directory.add_child(results_note)
	var results := ItemList.new()
	results.name="DMProfileSearchResults"
	results.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	results.fixed_icon_size=Vector2i(30,30)
	results.add_theme_font_size_override("font_size",16)
	results.add_theme_constant_override("v_separation",5)
	results.add_theme_stylebox_override("panel",style(PANEL,STUDIO_EDGE,5))
	results.hide()
	directory.add_child(results)
	var selected := str(ui.get_meta("dm_platform_profile","you"))
	var content := stack(root,9)
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var render := func(id: String):
		for child in content.get_children():
			content.remove_child(child)
			child.queue_free()
		# Restored routes go through the same visibility gate as a live click.
		var person := ContactView.profile(c,id)
		if person.is_empty():
			ui.set_meta("dm_platform_profile","")
			Studio.empty(content,ui,"DMUnavailable","Этот профиль недоступен","Выбери другого игрока или открой свой профиль.",false)
			return
		ui.set_meta("dm_platform_profile",id)
		var today := int(c.get("day",1))
		var ledger := ProfileView.entry(s,"career_profiles",id)
		var detail := ProfileView.detail(s,id,today)
		var layout := studio_layout(ui,content)
		layout.size_flags_vertical=Control.SIZE_EXPAND_FILL
		layout.size_flags_stretch_ratio=1.0
		var width: float=UISizes.workspace_size(ui).x
		var identity := studio_side(layout,446 if width>=1700 else 315)
		var header := row(identity,14)
		var dimension := 110 if width>=1700 else 87
		if id=="you": studio_portrait(header,c,id,dimension)
		else: header.add_child(Art.view(Art.portrait(id),Vector2(dimension,dimension)))
		var name_block := stack(header,4)
		var name := str(World.player_profile(c).get("name","Ты")) if id=="you" else str(person.get("name","")).strip_edges()
		if name.is_empty() or (id!="you" and (name==id or not person.get("name") is String)): name="Ник не сохранился"
		name_block.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		name_block.add_child(server_strong(name,27,WHITE))
		var club := str(c.get("pro_career",{}).get("contract",{}).get("tag","")) if id=="you" else str(person.get("career_life",{}).get("club",""))
		name_block.add_child(label("Игрок Deathmatch" if club.is_empty() else club,14,STUDIO_MUTE,true))
		var at:=DM.stamp(c)
		var status_name:=DM.career_status(c,person,at)
		var badge:=career_status_badge(identity,status_name)
		badge.add_theme_font_size_override("font_size",16)
		var titles := _legend_note(s,id)
		if not titles.is_empty():
			identity.add_child(label("DM LEGEND\n"+titles,14,Studio.GOLD,true))
		var old_title: Dictionary = s.get("legacy_legends",{}).get(id,{})
		if not old_title.is_empty():
			var earned := int(old_title.get("day",0))
			identity.add_child(label("Архив · прежнее звание DM LEGEND"+(" · "+Calendar.date_text(earned) if earned>0 else ""),13,MUTED,true))
		var subscription:=DM.subscription_status(c,person,at)
		if subscription!="FREE":
			var subscription_badge:=membership_badge(identity,subscription)
			subscription_badge.add_theme_font_size_override("font_size",14)
		studio_rule(identity)
		var hero := studio_panel(layout)
		var summary := row(hero)
		var legacy := SessionReportUI.personal_view(s) if id=="you" else ProfileView.entry(s,"npc_totals",id)
		var archived: bool=id=="you" and bool(legacy["archive"])
		Studio.copy(summary,"Статистика по архиву" if archived else "Статистика за карьеру",19,WHITE,true,true)
		if archived: Studio.copy(hero,"Только сохранённые тренировки (до 20). Общего итога за карьеру нет.",14,Studio.GOLD,false,true)
		var all_time := []
		for field in ["minutes","k","d","hs"]: all_time.append(CareerDM._whole(legacy.get(field)))
		if all_time[3]>all_time[1]: all_time[3]=-1
		_summary_values(hero,ui,all_time,legacy if id=="you" else {})
		var k_text := str(all_time[1]) if int(all_time[1])>=0 else "—"
		var d_text := str(all_time[2]) if int(all_time[2])>=0 else "—"
		Studio.copy(summary,"Убийства / смерти    %s / %s"%[k_text,d_text],16,MUTED,true)
		var session_count := CareerDM._whole(legacy.get("sessions") if id=="you" else ledger.get("sessions"))
		if id!="you" and session_count==0 and int(detail["minutes"])>0: session_count=-1
		var session_note := str(session_count) if session_count>=0 else "—"
		var minute_note := str(detail["minutes"]) if int(detail["minutes"])>=0 else "—"
		identity.add_child(label("Сессии: %s · полных минут в разбивке: %s"%[session_note,minute_note],13,STUDIO_MUTE,true))
		if bool(detail["incomplete"]) or (bool(legacy["incomplete"]) if id=="you" else not legacy.is_empty() and all_time.has(-1)):
			identity.add_child(label("Сохранилась только часть данных. Показываем подтверждённые записи.",12,Studio.GOLD,true))
		var history_days: Dictionary=detail["days"]
		var has_detail: bool=not detail["maps"].is_empty() or not detail["weapons"].is_empty() or not history_days.is_empty()
		if not has_detail:
			var first_profile := Studio.banner(hero,"DMFirstProfile",Art.map_art(str(DM.MAPS[ui.dm_server])),"DM    /    ПРОФИЛЬ","Пока нет подробной истории","После новых тренировок здесь появятся любимые карты, распределение времени и динамика игрока.")
			if id=="you": Studio.banner_action(first_profile,"DMFirstTraining","Выбрать сервер   ›",Callable(ui,"_dm_tab").bind("SERVERS"),ui.activity_busy or ui.match_busy)
		var first := Dates.month_bounds(today).x
		var season := ProfileView.season(c,s,id,first,today)
		var rank := int(season["rank"])
		studio_kicker(identity,"ПОЗИЦИЯ СЕЗОНА")
		var rank_line := row(identity,9)
		var rank_label := server_strong("#%d"%rank if rank>0 else "—",34,STUDIO_MINT)
		# Three- and four-digit places must remain fully visible in the compact
		# dossier row; the old fixed 65 px width clipped #276 to #27.
		rank_label.clip_text=false
		rank_label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		rank_label.custom_minimum_size.x=65 if rank<100 else (88 if rank<1000 else 106)
		rank_line.add_child(rank_label)
		var go_to_season := func():
			if ui.activity_busy or ui.match_busy or not is_same(c,ui.career): return
			if str(ui.get_meta("dm_platform_profile","you"))!=id: return
			var focus := {"month":first,"id":id}
			ui.set_meta("dm_profile_season_focus",focus)
			ui._dm_tab("SEASON")
			# _dm_tab builds synchronously. A blocked transition must not
			# leak its request into an unrelated later visit.
			if ui.has_meta("dm_profile_season_focus"): ui.remove_meta("dm_profile_season_focus")
		var season_link := studio_button(rank_line,Dates.month_title(today,ui.ui_language)+" ›",go_to_season,"DMProfileSeason")
		season_link.disabled=ui.activity_busy or ui.match_busy
		season_link.tooltip_text="Показать игрока в сезонной таблице" if rank>0 else "Открыть сезонный рейтинг"
		var season_note := label(str(season["note"]),13,STUDIO_MUTE,true)
		season_note.name="DMProfileQualification"
		season_note.tooltip_text=ProfileView.season_rules()
		season_note.mouse_filter=Control.MOUSE_FILTER_STOP
		identity.add_child(season_note)
		var global := studio_button(identity,"Профиль LINK  ›",Callable(ui,"_open_link_identity").bind(id),"DMGlobalProfile")
		global.disabled=ui.activity_busy
		var lower := studio_layout(ui,content)
		lower.visible=has_detail
		lower.size_flags_vertical=Control.SIZE_EXPAND_FILL
		lower.size_flags_stretch_ratio=1.8
		for pair in [["maps","Карты"],["weapons","Оружие"]]:
			var is_weapon: bool=pair[0]=="weapons"
			var card := studio_side(lower,(685 if width>=1740 else 307) if is_weapon else (446 if width>=1740 else 275))
			Studio.copy(card,str(pair[1]),18,WHITE,true)
			var tracked_minutes := int(detail[str(pair[0])+"_base"])
			var group: Dictionary=detail[pair[0]]
			var keys := ProfileView.ordered_keys(group)
			if is_weapon:
				_weapon_distribution(ui,card,group,keys,tracked_minutes)
				var ranked: bool=bool(detail["weapons_covered"]) and not keys.is_empty() and int(group[keys[0]][0])>0
				if ranked:
					var favorite := label("Основное: "+str(keys[0]),13,weapon_share_color(str(keys[0])))
					favorite.name="DMFavoriteWeapon"
					favorite.tooltip_text="По записанным минутам DM, не по выбранной роли."
					card.add_child(favorite)
				var grid := GridContainer.new()
				grid.columns=2 if width>=1740 else 1
				grid.add_theme_constant_override("h_separation",7)
				grid.add_theme_constant_override("v_separation",7)
				card.add_child(grid)
				for key in keys:
					_weapon_profile_row(ui,grid,str(key),group[key],tracked_minutes,ranked and key==keys[0])
				if tracked_minutes>0:
					var caption := label("По полным минутам DM",12,STUDIO_MUTE)
					caption.tooltip_text="Минуты с оружием / все минуты подробной истории DM. Старые тренировки без разбивки не учитываются."
					card.add_child(caption)
			else:
				for key in keys:
					var a: Array=group[key]
					var strip := Studio.tile(card,PANEL,11)
					var place := row(strip,9)
					if width>=1740:
						var texture := Art.map_art(str(key))
						if texture!=null:
							var photo := Art.view(texture,Vector2(116,73))
							photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
							place.add_child(photo)
					var details := stack(place,5)
					Studio.copy(details,str(key).capitalize(),18,WHITE,true)
					var credited := "%d мин"%int(a[0]) if int(a[0])>0 else "Нет полных минут"
					Studio.copy(details,"%s   /   %s K/D   /   %s HS"%[credited,DMScores.ratio(int(a[1]),int(a[2])),DMScores.hs_percent(int(a[1]),int(a[3]))],15,MUTED,false,true)
					studio_bar(details,profile_weapon_share(int(a[0]),tracked_minutes)/100.0,ICE)
			if keys.is_empty(): card.add_child(label("—",14,MUTED))
		studio_rule(hero)
		var chart_card := stack(hero,6)
		chart_card.visible=has_detail
		chart_card.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var chart_header := row(chart_card,8)
		var chart_title := server_strong("Динамика",18,WHITE)
		chart_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		chart_header.add_child(chart_title)
		var metric := studio_picker(OptionButton.new(),105)
		metric.name="DMProfileMetric"
		for value in ["K/min","HS%","Минуты"]: metric.add_item(value)
		metric.custom_minimum_size.x=105
		chart_header.add_child(metric)
		var period := studio_picker(OptionButton.new(),105)
		period.name="DMProfilePeriod"
		for value in [7,30,90]: period.add_item("%d дн."%value)
		period.custom_minimum_size.x=105
		chart_header.add_child(period)
		var window := {"end":today}
		var chart := CareerChart.new()
		chart.name="DMProfileChart"
		chart_card.add_child(chart)
		chart.studio_mode=true
		chart.size_flags_vertical=Control.SIZE_EXPAND_FILL
		chart.empty_message="Для этого показателя нет данных"
		chart.resized.connect(chart.queue_redraw)
		var chart_caption := label("",12,MUTED,true)
		chart_caption.name="DMProfileChartRange"
		var chart_footer := row(chart_card,5)
		chart_caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		chart_footer.add_child(chart_caption)
		var redraw := func():
			var points := []
			var length: int=[7,30,90][period.selected]
			var last_day := int(window["end"])
			var first_day := maxi(1,last_day-length+1)
			for d in range(first_day,last_day+1):
				var v: Array=history_days[d]["total"] if history_days.has(d) else CareerDM.blank()
				var known: bool=int(v[1])>0 if metric.selected==1 else int(v[0])>0
				points.append({"day":d,"label":Calendar.date_text(d).substr(0,5),"known":known,"minutes":v[0],"k":v[1],"hs":v[3]})
			var unit: String=["Фраги на зачтённую минуту","Доля фрагов в голову","Зачтённые минуты"][metric.selected]
			chart_caption.text="%s – %s · %s. Пропуски: нет данных."%[Calendar.date_text(first_day),Calendar.date_text(last_day),unit]
			chart.configure(points,[1,2,0][metric.selected],"%" if metric.selected==1 else "")
			chart.custom_minimum_size.y=148 if UISizes.workspace_size(ui).y<820.0 else 188
		metric.select(clampi(int(ui.get_meta("dm_profile_metric",0)),0,2))
		period.select(clampi(int(ui.get_meta("dm_profile_period",1)),0,2))
		metric.item_selected.connect(func(i: int):
			ui.set_meta("dm_profile_metric",i)
			redraw.call())
		period.item_selected.connect(func(i: int):
			ui.set_meta("dm_profile_period",i)
			redraw.call())
		# Initial chart render follows the restored history page below.
		var recent := studio_panel(lower)
		var recent_frame := recent.get_parent() as PanelContainer
		recent_frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
		recent.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var history_top: Control=stack(recent,5) if width<490.0 else row(recent,8)
		var history_title := server_strong("История тренировок",18,WHITE,true)
		history_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		history_top.add_child(history_title)
		var history_limit := studio_picker(OptionButton.new(),180)
		history_limit.name="DMProfileHistoryPeriod"
		for count in [7,14,30]: history_limit.add_item("%d активных дн."%count)
		history_limit.select(clampi(int(ui.get_meta("dm_profile_history_period",1)),0,2))
		history_limit.tooltip_text="Активных дней на странице. Архив отсортирован от новых тренировок к старым."
		history_top.add_child(history_limit)
		var pager := row(recent,6)
		var pages := studio_picker(OptionButton.new(),154)
		pages.name="DMProfileHistoryPage"
		pages.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		pages.fit_to_longest_item=false
		pages.tooltip_text="Даты активных тренировок. На старых страницах график заканчивается последним днём страницы."
		var page_state := {"index":0}
		var newer := studio_button(pager,"‹",func(): pages.item_selected.emit(int(page_state["index"])-1),"DMProfileNewer")
		pager.add_child(pages)
		var older := studio_button(pager,"›",func(): pages.item_selected.emit(int(page_state["index"])+1),"DMProfileOlder")
		for button in [newer,older]:
			button.custom_minimum_size.x=43
			button.size_flags_horizontal=Control.SIZE_FILL
		newer.tooltip_text="Более новые дни"
		older.tooltip_text="Более ранние дни"
		var compact_history: bool = UISizes.workspace_size(ui).x<760.0
		var history_headers := ["Дата","Оружие","Мин.","K / D"] if compact_history else ["Дата","Оружие","Мин.","K","D","K/D","HS%"]
		var tree := _table(recent,history_headers,"DMProfileHistory",232 if compact_history else 260)
		tree.size_flags_vertical=Control.SIZE_EXPAND_FILL
		studio_tree(tree)
		tree.select_mode=Tree.SELECT_ROW
		tree.set_column_expand_ratio(0,2)
		tree.set_column_expand_ratio(1,2)
		tree.set_column_custom_minimum_width(0,88 if compact_history else 94)
		tree.set_column_custom_minimum_width(1,90 if compact_history else 88)
		if compact_history:
			tree.set_column_custom_minimum_width(2,52)
			tree.set_column_custom_minimum_width(3,62)
		var note := label("",12,STUDIO_MUTE,true)
		recent.add_child(note)
		var history_choices := [7,14,30]
		var dates: Array=detail["dates"]
		var scope := [Compare.viewer(c),id]
		var show_page := func(index: int):
			var limit := int(history_choices[history_limit.selected])
			var current := clampi(index,0,maxi(0,pages.item_count-1))
			page_state["index"]=current
			newer.disabled=current==0
			older.disabled=current+1>=pages.item_count
			if pages.item_count>0: pages.select(current)
			var start := current*limit
			var visible := dates.slice(start,mini(start+limit,dates.size()))
			var anchor := int(visible[0]) if current>0 and not visible.is_empty() else 0
			ui.set_meta("dm_profile_history_anchor",[scope,anchor])
			window["end"]=anchor if anchor>0 else today
			_fill_profile_history(tree,history_days,visible,compact_history,note)
			redraw.call()
		var paginate := func(restore: bool):
			pages.clear()
			var limit := int(history_choices[history_limit.selected])
			var selected_page := 0
			var previous: Variant=ui.get_meta("dm_profile_history_anchor",[])
			if restore and previous is Array and previous.size()==2 and previous[0]==scope and int(previous[1])>0:
				selected_page=maxi(0,floori(float(dates.find(int(previous[1])))/limit))
			for offset in range(0,dates.size(),limit):
				var end_index := mini(offset+limit,dates.size())-1
				pages.add_item("%s – %s"%[Calendar.date_text(int(dates[end_index])),Calendar.date_text(int(dates[offset]))])
			pager.visible=pages.item_count>1
			show_page.call(selected_page)
		pages.item_selected.connect(show_page)
		var today_button := studio_button(chart_footer,"Сегодня",func(): show_page.call(0),"DMProfileToday")
		today_button.custom_minimum_size.x=96
		today_button.size_flags_horizontal=Control.SIZE_FILL
		today_button.tooltip_text="Вернуться к текущей дате и последним тренировкам."
		tree.item_selected.connect(func():
			var item := tree.get_selected()
			if item==null or not item.get_metadata(0) is int: return
			window["end"]=int(item.get_metadata(0))
			redraw.call())
		history_limit.item_selected.connect(func(index: int):
			ui.set_meta("dm_profile_history_period",index)
			paginate.call(false))
		paginate.call(true)
	var cache := {}
	var search_state := {"page":0,"visible":[]}
	var result_pager := row(directory,6)
	result_pager.hide()
	var render_results := func(query: String,requested: int):
		results.clear()
		results.hide()
		results_note.hide()
		result_pager.hide()
		search_state["visible"]=[]
		if query.strip_edges().is_empty(): return
		if not is_same(c,ui.career): return
		var matches := ContactView.visible_options(ui.career,ProfileView.search(ui.career,cache,query))
		results_note.show()
		if matches.is_empty():
			results_note.text="Никнейм не найден. Уточни запрос."
			return
		var per_page := ProfileView.SUGGESTIONS
		var last := floori(float(matches.size()-1)/per_page)
		var current := clampi(requested,0,last)
		var first := current*per_page
		var options := matches.slice(first,mini(matches.size(),first+per_page))
		# A generation or nickname can change without changing roster size.
		# Rebuild only on an actual mismatch, before showing stale suggestions.
		for candidate in options:
			if Compare.current_name(ui.career,candidate)==str(candidate["name"]): continue
			cache.clear()
			matches=ContactView.visible_options(ui.career,ProfileView.search(ui.career,cache,query))
			if matches.is_empty():
				results_note.text="Состав обновился. Уточни запрос."
				return
			last=floori(float(matches.size()-1)/per_page)
			current=clampi(requested,0,last)
			first=current*per_page
			options=matches.slice(first,mini(matches.size(),first+per_page))
			break
		search_state["viewer"]=Compare.viewer(ui.career)
		search_state["visible"]=options
		search_state["page"]=current
		var visible_count := options.size()
		results_note.text="Найдено: %d · показано: %d–%d"%[matches.size(),first+1,first+visible_count]
		result_pager.visible=last>0
		var prev := result_pager.get_node("DMProfilePrevResults") as Button
		var next := result_pager.get_node("DMProfileNextResults") as Button
		prev.disabled=current==0
		next.disabled=current==last
		# Six lightweight suggestions in two rows on a wide workspace. Keep
		# the real ItemList so arrows, Enter and the existing search route work.
		var available: float=maxf(180.0,UISizes.workspace_size(ui).x-50.0)
		results.max_columns=mini(visible_count,clampi(floori(available/425.0),1,3))
		results.fixed_column_width=floori(available/results.max_columns)-16
		for i in range(visible_count):
			results.add_item(str(options[i]["name"]),Art.portrait(str(options[i]["id"])))
			results.set_item_metadata(i,str(options[i]["id"]))
			results.set_item_tooltip(i,"Профиль DM: "+str(options[i]["name"]))
		results.custom_minimum_size.y=ceili(float(visible_count)/results.max_columns)*40+16
		results.show()
	studio_button(result_pager,"‹ Назад",func(): render_results.call(search.text,int(search_state["page"])-1),"DMProfilePrevResults")
	studio_button(result_pager,"Дальше ›",func(): render_results.call(search.text,int(search_state["page"])+1),"DMProfileNextResults")
	var fill := func(query: String): render_results.call(query,0)
	var open_result := func(index: int):
		if index<0 or index>=results.item_count or index>=search_state["visible"].size(): return
		var id := str(results.get_item_metadata(index))
		var option: Dictionary=search_state["visible"][index]
		if not is_same(c,ui.career) or search_state.get("viewer")!=Compare.viewer(ui.career) or id!=str(option["id"]) or Compare.current_name(ui.career,option)!=str(option["name"]) or ContactView.profile(ui.career,id).is_empty():
			cache.clear()
			fill.call(search.text)
			return
		search.clear()
		fill.call("")
		# Use the same route as nickname links; records browser history and
		# plays the platform animation. Defer so the result widget can finish.
		ui.call_deferred("_dm_open_platform_profile",id)
	search.text_changed.connect(fill)
	search.text_submitted.connect(func(_query: String):
		if results.item_count>0: open_result.call(0))
	results.item_selected.connect(open_result)
	# An obsolete saved route must not silently change the target to "you".
	render.call(selected)


const SeasonIdentity = preload("res://scripts/dm_season_identity.gd")
const SeasonReceipt = preload("res://scripts/dm_season_receipt.gd")

# Tree paints a cell style above the podium/own-row background and below the
# club logo. Keep the native status string for accessibility and tooltips.
class SeasonStatus extends StyleBox:
	var prefix := TextLine.new()
	var plan := TextLine.new()
	var career_ink: Color
	var plan_ink: Color
	var inset: float
	var prefix_width: float
	var plan_width: float

	func _draw(canvas: RID,rect: Rect2) -> void:
		var available := rect.size.x-inset
		if available<=0: return
		# Keep the plan visible when the status column is narrow.
		plan.width=minf(available,plan_width)
		prefix.width=minf(maxf(0,available-plan.width),prefix_width)
		var padding := Vector2(available-prefix.width-plan.width,rect.size.y-plan.get_size().y)*0.5
		var pos := rect.position+Vector2(inset,0)+padding.floor()
		if prefix.width>0: prefix.draw(canvas,pos,career_ink)
		plan.draw(canvas,pos+Vector2(prefix.width,0),plan_ink)

static func _season_status(item: TreeItem,col: int) -> void:
	var status := item.get_text(col).split(" · ",true,1)
	if status.size()!=2:
		item.set_custom_color(col,display_status_color(status[0]))
		return
	var tree := item.get_tree()
	var font := tree.get_theme_font("font")
	var size := tree.get_theme_font_size("font_size")
	var skin := SeasonStatus.new()
	skin.prefix.add_string(status[0]+" · ",font,size)
	skin.prefix.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	skin.plan.add_string(status[1],font,size)
	skin.prefix_width=skin.prefix.get_line_width()
	skin.plan_width=skin.plan.get_line_width()
	skin.career_ink=career_status_color(status[0])
	skin.plan_ink=membership_color(status[1])
	skin.inset=tree.get_theme_constant("h_separation")
	var logo := item.get_icon(col)
	if logo!=null:
		skin.inset+=mini(logo.get_width(),item.get_icon_max_width(col))+tree.get_theme_constant("icon_h_separation")
	item.set_custom_stylebox(col,skin)
	item.set_custom_color(col,Color.TRANSPARENT)

static func _build_season(ui,root: Control,s: Dictionary) -> void:
	var day := int(ui.career.get("day",1))
	var first := Dates.month_bounds(day).x
	var width: float = UISizes.workspace_size(ui).x
	var banner := studio_panel(root,PANEL,EDGE,11)
	var banner_row := studio_layout(ui,banner)
	Studio.title(banner_row,"Сезонная лига","Рейтинг обновляется по ходу месяца. Выбери сезон, чтобы посмотреть архив и выплаты.")
	var banner_period := stack(banner_row,1)
	banner_period.size_flags_horizontal=Control.SIZE_FILL
	banner_period.custom_minimum_size.x=220
	var banner_period_caption := Studio.copy(banner_period,"ТЕКУЩИЙ СЕЗОН",14,MUTED,true)
	var banner_period_title := Studio.copy(banner_period,Dates.month_title(day,ui.ui_language),21,GREEN,true)
	var layout := studio_layout(ui,root)
	var side_width := 396 if width>=1640 else 310
	var side := studio_side(layout,side_width)
	var table_width := width-30.0-(side_width+9.0 if layout is HBoxContainer else 0.0)
	Studio.copy(side,"Мой сезон",22,WHITE,true)
	var filters := stack(side,8)
	var card := studio_panel(layout)
	var catalogue := row(card,9)
	Studio.copy(catalogue,"Рейтинг игроков",20,WHITE,true)
	var picker := studio_picker(OptionButton.new())
	picker.name="DMSeasonPicker"
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(picker)
	var award_book := CareerDM.award_state(s,day)
	var archive: Dictionary=award_book["archive"]
	var months: Array = s.get("career_seasons",{}).keys()
	for key in archive:
		if not key in months: months.append(key)
	if not str(first) in months: months.append(str(first))
	months.sort_custom(func(a,b): return int(a)>int(b))
	for key in months:
		picker.add_item(Dates.month_title(int(key),ui.ui_language))
		picker.set_item_metadata(picker.item_count-1,int(key))
	var legacy_months: Array=s.get("legacy_career_seasons",{}).keys()
	legacy_months.sort_custom(func(a,b): return int(a)>int(b))
	for key in legacy_months:
		picker.add_item(Dates.month_title(int(key),ui.ui_language)+" · "+"старые правила")
		picker.set_item_metadata(picker.item_count-1,-int(key))
	var search := studio_field(LineEdit.new())
	search.name="DMSeasonSearch"
	search.placeholder_text="Ник в DM"
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.clear_button_enabled=true
	catalogue.add_child(search)
	var rules := label("",15,STUDIO_MUTE,true)
	rules.tooltip_text="Очки: результат относительно ожидаемой эффективности оружия против реальных соперников, с поправкой на стабильность. За день нужны 15 мин. и 20 контактов. Активный бан исключает из призового рейтинга."
	rules.mouse_filter=Control.MOUSE_FILTER_STOP
	side.add_child(rules)
	var fund_card := studio_panel(side,Color("#362f24"),Color("#746244"),10)
	studio_kicker(fund_card,"ПРИЗОВОЙ ФОНД",Color("#ffcf83"))
	var fund_value := server_strong("",36,Studio.GOLD)
	fund_card.add_child(fund_value)
	var fund_note := label("",12,STUDIO_MUTE,true)
	fund_card.add_child(fund_note)
	var prize_strip: Control
	var prize_grid := GridContainer.new()
	prize_grid.columns=5 if width>=1640 else 3
	prize_grid.add_theme_constant_override("h_separation",5)
	prize_grid.add_theme_constant_override("v_separation",5)
	prize_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	fund_card.add_child(prize_grid)
	prize_strip=prize_grid
	var pool_labels: Array[Label]=[]
	for i in range(CareerDM.PRIZES.size()):
		var slot := studio_panel(prize_strip,PANEL,Color("#594d3b") if i==0 else STUDIO_EDGE,4)
		var prize_label := server_strong("#%d\n$%d"%[i+1,CareerDM.prize(i+1)],16,Color("#ffcf83") if i==0 else STUDIO_INK)
		prize_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(prize_label)
		pool_labels.append(prize_label)
	var earned := label("",13,STUDIO_MINT,true)
	fund_card.add_child(earned)
	var podium: Control
	if table_width>=760.0:
		podium=row(card,8)
	else:
		podium=stack(card,7)
	var leaders: Array[Button]=[]
	var leader_scores: Array[Label]=[]
	var leader_prizes: Array[Label]=[]
	var faces: Array[TextureRect]=[]
	var positions: Array[Control]=[]
	var leader_logos: Array[TextureRect]=[]
	var leader_levels: Array[TextureRect]=[]
	var leader_ratings: Array[Label]=[]
	for i in range(3):
		var accent: Color=SeasonIdentity.INKS[i]
		var place := Studio.tile(podium,BG.lerp(accent,0.11),9,accent.darkened(0.55))
		positions.append(place.get_parent())
		var group := row(place,8)
		var portrait := TextureRect.new()
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(84,84) if table_width>=1100 else Vector2(48,48)
		portrait.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
		group.add_child(portrait)
		faces.append(portrait)
		var caption := stack(group,2)
		var medal := row(caption,4)
		var icon := Art.view(SeasonIdentity.MEDALS[i],Vector2(32,32))
		icon.name="DMSeasonMedal%d"%(i+1)
		medal.add_child(icon)
		var place_text := "#%d"%[i+1]
		if table_width>=1220: place_text+="  "+str(SeasonIdentity.NAMES[i])
		Studio.copy(medal,place_text,16,accent,true)
		var club_mark := Art.view(null,Vector2(23,23))
		club_mark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		club_mark.mouse_filter=Control.MOUSE_FILTER_PASS
		medal.add_child(club_mark)
		leader_logos.append(club_mark)
		var reward := server_strong("—",18,accent)
		reward.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		reward.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		medal.add_child(reward)
		leader_prizes.append(reward)
		var leader := studio_button(caption,"—",func(): pass,"DMSeasonLeader%d"%i)
		var normal := style(Color.TRANSPARENT,Color.TRANSPARENT,0)
		leader.add_theme_stylebox_override("normal",normal)
		leader.add_theme_font_size_override("font_size",17 if width<1200.0 else 24)
		leader.alignment=HORIZONTAL_ALIGNMENT_LEFT
		ProfileHover.button(leader,STUDIO_MINT)
		leader.pressed.connect(func():
			var id := str(leader.get_meta("profile_id",""))
			if not id.is_empty(): ui.call_deferred("_dm_open_platform_profile",id))
		leaders.append(leader)
		var stats := row(caption,5)
		var score := server_strong("—",16,GREEN)
		score.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		stats.add_child(score)
		leader_scores.append(score)
		var level := Art.view(null,Vector2(23,23))
		level.mouse_filter=Control.MOUSE_FILTER_PASS
		level.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		stats.add_child(level)
		leader_levels.append(level)
		var rating := Studio.copy(stats,"—",15,WHITE,true)
		rating.mouse_filter=Control.MOUSE_FILTER_PASS
		leader_ratings.append(rating)
	studio_rule(side)
	studio_kicker(side,"МОЯ ПОЗИЦИЯ")
	var note := server_strong("",22,GREEN,true)
	note.name="DMSeasonSummary"
	side.add_child(note)
	var qualifying := label("",16,STUDIO_MUTE,true)
	side.add_child(qualifying)
	var qualify_bar := studio_bar(side,0.0)
	studio_rule(side)
	var season_dates := label("",15,STUDIO_MUTE,true)
	side.add_child(season_dates)
	var month_bar := studio_bar(side,0.0,STUDIO_ICE)
	var compact_board := table_width<875.0
	var board_headers := ["#","Игрок","Клуб","FACEIT","K","D","Очки DM","Приз"] if compact_board else ["#","Игрок","Статус","FACEIT ELO","Мин.","K","D","K/D","HS%","Очки DM","Призовые"]
	var widths := [56,125,49,89,55,55,81,73] if compact_board else [56,120,112,98,53,55,55,55,55,76,86]
	var kills_column := 4 if compact_board else 5
	var points_column := board_headers.size()-2
	var prize_column := board_headers.size()-1
	var empty_board := Studio.banner(card,"DMSeasonEmpty",Art.map_art(str(DM.MAPS[2])),"РЕЙТИНГ    /    DM","Пока нет участников","Место в таблице получают прошедшие квалификацию игроки. Прогресс и условия указаны в карточке сезона.")
	var season_servers := Studio.banner_action(empty_board,"DMSeasonServers","Выбрать сервер   ›",Callable(ui,"_dm_tab").bind("SERVERS"),ui.activity_busy or ui.match_busy)
	var empty_search := Studio.empty(card,ui,"DMSeasonNoMatches","Игрок не найден","Проверь ник или очисти поиск. Фильтр не меняет позиции в рейтинге.",false)
	var tree := _table(card,board_headers,"DMSeasonBoard",508)
	tree.size_flags_vertical=Control.SIZE_EXPAND_FILL
	studio_tree(tree)
	tree.select_mode=Tree.SELECT_ROW
	ProfileHover.attach_tree(tree,1,STUDIO_MINT,true)
	if table_width<1000:
		tree.add_theme_constant_override("h_separation",4)
	for col in range(widths.size()):
		tree.set_column_expand(col,col!=0)
		tree.set_column_custom_minimum_width(col,int(widths[col]))
		tree.set_column_expand_ratio(col,3 if col==1 else (2 if col==2 and not compact_board else 1))
		tree.set_column_clip_content(col,true)
	tree.set_column_title_alignment(1,HORIZONTAL_ALIGNMENT_LEFT)
	var explanation := "Клуб, статус и FACEIT показаны на сегодня. K и D — убийства и смерти за выбранный сезон."
	if compact_board: explanation+=" Минуты, K/D и HS% — в подсказке игрока."
	card.add_child(label(explanation,14,STUDIO_MUTE,true))
	var footer := row(card,7)
	var page_info := label("",13,STUDIO_MUTE)
	page_info.name="DMSeasonPage"
	page_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(page_info)
	var prev := studio_button(footer,"‹  Назад",func(): pass,"DMSeasonPrev")
	var next := studio_button(footer,"Далее  ›",func(): pass,"DMSeasonNext")
	for button in [prev,next]:
		button.custom_minimum_size.x=113
		button.size_flags_horizontal=Control.SIZE_FILL
	var mine := studio_button(side,"Найти себя",func(): pass,"DMSeasonMine",true)
	var pager := {"page":int(ui.get_meta("dm_season_page",0)),"pages":1,"rank":0}
	var page_size := 30
	# Local to this view: compare the full source, not a hash or a clock stamp.
	# Rebuild after any real scoring change, month change, or archive transition.
	var ranking_cache := {"month":-1,"source":{},"bans":{},"rows":[]}
	var render := func():
		var selected_key := int(picker.get_item_metadata(picker.selected))
		var legacy := selected_key<0
		var key := absi(selected_key)
		ui.set_meta("dm_season_month",selected_key)
		ui.set_meta("dm_season_query",search.text)
		var snapshot: Dictionary=CareerDM.legacy_snapshot(s,key) if legacy else archive.get(str(key),{})
		var closed := not snapshot.is_empty()
		banner_period_caption.text="АРХИВ СЕЗОНА" if closed or legacy else "ТЕКУЩИЙ СЕЗОН"
		banner_period_title.text=Dates.month_title(key,ui.ui_language)
		var version := int(snapshot.get("ranking_version",1)) if closed else CareerDM.RANK_VERSION
		var ladder: Array
		if closed:
			ladder=snapshot["rows"] if snapshot.get("rows") is Array else []
			ranking_cache["month"]=-1
		else:
			var source: Dictionary=s.get("career_seasons",{}).get(str(key),{})
			var bans: Dictionary=ui.career.get("faceit_moderation",{}).get("bans",{})
			if int(ranking_cache["month"])!=key or ranking_cache["source"]!=source or ranking_cache["bans"]!=bans:
				ranking_cache["month"]=key
				ranking_cache["source"]=source.duplicate(true)
				ranking_cache["bans"]=bans.duplicate(true)
				ranking_cache["rows"]=CareerDM.ladder(s,key,ui.career)
			ladder=ranking_cache["rows"]
		rules.text=("%d мин. · %d контактов · %d дней · 6+ игроков"%[CareerDM.MIN_RANK_MINUTES,CareerDM.MIN_RANK_ENCOUNTERS,CareerDM.MIN_RANK_DAYS]) if version>=2 else "Старые правила · 120 мин. · 100 контактов"
		var prize_season := not legacy and (closed or (key==first and key>=int(award_book["first"])))
		var receipts := SeasonReceipt.prizes(award_book,snapshot,key,day,ladder,prize_season)
		fund_value.text=receipts["fund"]
		prize_strip.visible=prize_season
		if prize_season:
			for i in range(pool_labels.size()):
				pool_labels[i].text="#%d\n%s"%[i+1,receipts["pool"][i]]
		fund_note.text="Архив до ребаланса · без новых выплат" if legacy else str(receipts["hint"])
		var paid_book: Variant=award_book.get("earned")
		var paid_to_you := CareerDM._whole(paid_book.get("you")) if paid_book is Dictionary else -1
		earned.text="За карьеру получено: "+SeasonReceipt.cash(paid_to_you)
		podium.visible=not ladder.is_empty()
		empty_board.visible=ladder.is_empty()
		season_servers.visible=not closed and not legacy
		var identities := SeasonIdentity.new()
		var listing := StandingView.new()
		var needle := search.text.strip_edges().to_lower()
		var focus_id := str(pager.get("profile_focus",""))
		# Search may inspect all public names. Otherwise resolve only the
		# podium and the requested page, never the entire ladder per row.
		if needle.is_empty() and focus_id.is_empty() and ladder.size()>page_size:
			var page_max := ceili(float(ladder.size())/page_size)-1
			var start := clampi(int(pager["page"]),0,page_max)*page_size
			var visible_rows := ladder.slice(start,mini(start+page_size,ladder.size()))
			if start>0: visible_rows.append_array(ladder.slice(0,3))
			listing.snapshot(ui.career,visible_rows)
		else:
			listing.snapshot(ui.career,ladder)
		for i in range(3):
			var occupant := str(ladder[i]["id"]) if i<ladder.size() else ""
			var visible_player := listing.names.has(occupant)
			faces[i].texture=listing.portrait(ui.career,occupant)
			positions[i].visible=i<ladder.size()
			leaders[i].text=listing.caption(occupant) if i<ladder.size() else "—"
			leaders[i].set_meta("profile_id",occupant if visible_player else "")
			leaders[i].disabled=not visible_player
			leaders[i].tooltip_text=""
			if i<ladder.size():
				var identity := identities.entry(ui,occupant,listing.people)
				leader_logos[i].texture=identity["logo"]
				leader_logos[i].visible=leader_logos[i].texture!=null
				leader_logos[i].tooltip_text=str(identity["club"])
				leader_levels[i].texture=identity["badge"]
				leader_levels[i].visible=leader_levels[i].texture!=null
				leader_levels[i].tooltip_text=str(identity["hint"])
				leader_ratings[i].text=str(identity["elo"])+" ELO"
				leader_ratings[i].tooltip_text=str(identity["hint"])
				var kills := SeasonIdentity.counter(ladder[i],1)
				var deaths := SeasonIdentity.counter(ladder[i],2)
				leaders[i].tooltip_text=listing.caption(occupant)+" · Открыть профиль DM" if visible_player else StandingView.HIDDEN
				if kills>=0 and deaths>=0: leaders[i].tooltip_text+="\nУбийства: %d · Смерти: %d"%[kills,deaths]
				var points := CareerDM._whole(ladder[i].get("points"))
				leader_scores[i].text=("%d очков DM" if table_width>=1050 else "%d DM")%points if points>=0 else "—"
				leader_scores[i].tooltip_text=leader_scores[i].text
			var leader_receipt: Dictionary=receipts["entries"].get(occupant,receipts["empty"])
			leader_prizes[i].text=leader_receipt["text"]
			leader_prizes[i].tooltip_text=leader_receipt["hint"]
		tree.clear()
		var head := tree.create_item()
		var rank := 0
		var matched := []
		var focus_item: TreeItem=null
		pager.erase("profile_focus")
		for i in range(ladder.size()):
			var r: Dictionary=ladder[i]
			var id := str(r["id"])
			if id=="you": rank=i+1
			if not listing.matches(id,needle): continue
			if not focus_id.is_empty() and id==focus_id and listing.names.has(id): pager["page"]=floori(float(matched.size())/page_size)
			matched.append(i)
		tree.visible=not matched.is_empty()
		empty_search.visible=matched.is_empty() and not ladder.is_empty()
		pager["pages"]=maxi(1,ceili(float(matched.size())/page_size))
		pager["page"]=clampi(int(pager["page"]),0,int(pager["pages"])-1)
		ui.set_meta("dm_season_page",pager["page"])
		var offset := int(pager["page"])*page_size
		for i in matched.slice(offset,offset+page_size):
			var r: Dictionary=ladder[i]
			var id := str(r["id"])
			var accessible := listing.names.has(id)
			var nickname := listing.caption(id)
			var identity := identities.entry(ui,id,listing.people)
			var member := str(identity["status"])
			var kills := SeasonIdentity.counter(r,1)
			var deaths := SeasonIdentity.counter(r,2)
			var k := str(kills) if kills>=0 else "—"
			var d := str(deaths) if deaths>=0 else "—"
			var played := SeasonIdentity.counter(r,0)
			var minutes := str(played) if played>=0 else "—"
			var kd := DMScores.ratio(kills,deaths)
			var hs := DMScores.hs_percent(kills,SeasonIdentity.counter(r,3))
			var item := tree.create_item(head)
			var receipt: Dictionary=receipts["entries"].get(id,receipts["empty"])
			var amount := int(receipt["amount"])
			var reward_text := str(receipt["text"])
			var points := CareerDM._whole(r.get("points"))
			var score := str(points) if points>=0 else "—"
			var values: Array
			if compact_board:
				values=[i+1,nickname,"" if identity["logo"]!=null else "—",identity["elo"],k,d,score,reward_text]
			else:
				values=[i+1,nickname,member,identity["elo"],minutes,k,d,kd,hs,score,reward_text]
			var tint := ICE if id=="you" else WHITE
			for j in range(values.size()):
				_cell(item,j,str(values[j]),tint)
			item.set_metadata(0,id if accessible else "")
			for col in range(tree.columns): item.set_selectable(col,accessible)
			var profile_hint := nickname+" · Открыть профиль DM" if accessible else StandingView.HIDDEN
			item.set_tooltip_text(1,"%s\n%s мин. · K/D %s · HS %s"%[profile_hint,minutes,kd,hs])
			item.set_tooltip_text(2,(str(identity["club"])+" · " if not str(identity["club"]).is_empty() else "")+member)
			if identity["logo"]!=null:
				item.set_icon(2,identity["logo"])
				item.set_icon_max_width(2,22)
			if not compact_board: _season_status(item,2)
			if identity["badge"]!=null:
				item.set_icon(3,identity["badge"])
				item.set_icon_max_width(3,LevelBadge.DM_SIZE)
			item.set_tooltip_text(3,str(identity["hint"]))
			item.set_tooltip_text(kills_column,"Убийства за сезон: "+k)
			item.set_tooltip_text(kills_column+1,"Смерти за сезон: "+d)
			item.set_text_alignment(1,HORIZONTAL_ALIGNMENT_LEFT)
			item.set_icon(1,listing.portrait(ui.career,id))
			item.set_icon_max_width(1,25)
			item.set_custom_color(points_column,STUDIO_MINT)
			item.set_custom_color(prize_column,STUDIO_MINT if receipt["paid"] else (Color("#ffcf83") if amount>0 else STUDIO_MUTE))
			item.set_tooltip_text(prize_column,str(receipt["hint"]))
			if amount>0 or i<3 or id=="you":
				for col in range(tree.columns): item.set_custom_bg_color(col,Color("#20453f") if id=="you" else (Color("#362f24") if i==0 and amount>0 else Color("#1b353b")))
			if i<3:
				# Use absolute position in the unfiltered ladder, not the visible row.
				item.set_icon(0,SeasonIdentity.MEDALS[i])
				item.set_icon_max_width(0,25)
				item.set_custom_color(0,SeasonIdentity.INKS[i])
				item.set_custom_font(0,UISizes.strong_font(UISizes.make_theme().default_font))
				item.set_tooltip_text(0,"%d место · %s"%[i+1,SeasonIdentity.NAMES[i]])
			if accessible and not focus_id.is_empty() and id==focus_id: focus_item=item
		if focus_item!=null:
			focus_item.select(0)
			tree.scroll_to_item(focus_item,true)
		footer.visible=not matched.is_empty()
		page_info.text="%d–%d из %d · клик: профиль DM"%[offset+1 if not matched.is_empty() else 0,mini(offset+page_size,matched.size()),matched.size()]
		prev.disabled=int(pager["page"])==0
		next.disabled=int(pager["page"])>=int(pager["pages"])-1
		pager["rank"]=rank
		mine.disabled=rank==0
		mine.tooltip_text="Позиция появится после квалификации." if rank==0 else "Показать моё место в таблице"
		note.text=("#%d"%rank if rank>0 else "—")+"\n"+"Участников: %d"%ladder.size()
		var own_receipt: Dictionary=receipts["entries"].get("you",receipts["empty"])
		if not str(own_receipt["note"]).is_empty(): note.text+="\n"+str(own_receipt["note"])
		var ranking_row: Dictionary=ladder[rank-1] if rank>0 else {}
		var active_month := not closed and not legacy and key==first
		var qualification := SeasonReceipt.qualification(s,key,day,snapshot,legacy,version,ranking_row,active_month,active_month and Moderation.banned(ui.career,"you"))
		qualifying.text=qualification["text"]
		qualify_bar.visible=float(qualification["progress"])>=0.0
		qualify_bar.value=clampf(float(qualification["progress"]),0.0,1.0)
		var bounds := Dates.month_bounds(key)
		season_dates.text=Calendar.date_text(bounds.x)+" — "+Calendar.date_text(bounds.y)+"\n"+("Дней до конца: %d"%maxi(0,bounds.y-day+1) if day<=bounds.y else "Сезон завершён")
		month_bar.value=clampf(float(day-bounds.x+1)/float(bounds.y-bounds.x+1),0.0,1.0)
		if legacy:
			season_dates.text+="\n"+"Архив до ребаланса"
		elif version>=2:
			var tracked := int(snapshot.get("tracked_from",key)) if closed else maxi(key,int(s.get("ranking_started_day",key)))
			if tracked>key: season_dates.text+="\n"+"Новые правила с %s"%Calendar.date_text(tracked)
		if ladder.is_empty() and str(own_receipt["note"]).is_empty(): note.text="Без места"
	picker.select(0)
	for i in range(picker.item_count):
		if int(picker.get_item_metadata(i))==int(ui.get_meta("dm_season_month",first)):
			picker.select(i)
			break
	search.text=str(ui.get_meta("dm_season_query",""))
	# Explicit profile button only. Re-evaluate the exact player on the
	# selected month's actual rows rather than a stale rank or nickname.
	var focus: Variant=ui.get_meta("dm_profile_season_focus",{})
	if ui.has_meta("dm_profile_season_focus"): ui.remove_meta("dm_profile_season_focus")
	if focus is Dictionary and not focus.is_empty() and focus.get("id")==ui.get_meta("dm_platform_profile","you"):
		for i in picker.item_count:
			if int(picker.get_item_metadata(i))!=int(focus.get("month",0)): continue
			picker.select(i)
			search.text=""
			pager["page"]=0
			pager["profile_focus"]=str(focus["id"])
			break
	picker.item_selected.connect(func(_i):
		pager["page"]=0
		render.call())
	search.text_changed.connect(func(_q):
		pager["page"]=0
		render.call())
	prev.pressed.connect(func():
		pager["page"]=int(pager["page"])-1
		render.call())
	next.pressed.connect(func():
		pager["page"]=int(pager["page"])+1
		render.call())
	mine.pressed.connect(func():
		search.text=""
		pager["page"]=floori(float(int(pager["rank"])-1)/page_size)
		render.call()
		var item := tree.get_root().get_first_child()
		while item!=null:
			if str(item.get_metadata(0))=="you":
				item.select(0)
				tree.scroll_to_item(item,true)
				break
			item=item.get_next())
	var open_selected := func():
		var item := tree.get_selected()
		if item!=null: ui.call_deferred("_dm_open_platform_profile",str(item.get_metadata(0)))
	tree.item_mouse_selected.connect(func(_position: Vector2,mouse_button: int):
		if mouse_button==MOUSE_BUTTON_LEFT: open_selected.call())
	tree.item_activated.connect(open_selected)
	render.call()

# Only redraw on an observable change: a new day, payment, licence or
# pro-rated price. The ordinary running clock can cross any of those.
static func coach_revision(c: Dictionary) -> Array:
	var wallet := Contracts.state(c)
	var now := DM.stamp(c)
	var expiry := CareerDM.expires_at(wallet)
	return [int(c.get("day",1)),CareerDM.tier(wallet,now),expiry,ceili(float(maxi(0,expiry-now))/1440.0),wallet.get("balance"),wallet.get("dm_coach_spent",0),CareerDM.quote(wallet,now,2),CareerDM.quote(wallet,now,3)]

static func _build_coach(ui,root: Control,s: Dictionary) -> void:
	var c: Dictionary=ui.career
	var wallet := Contracts.state(c)
	var now := DM.stamp(c)
	var enabled := CareerDM.active(wallet,now)
	root.set_meta("dm_coach_rendered",enabled)
	root.set_meta("dm_coach_revision",coach_revision(c))
	var plan := CareerDM.tier(wallet,now)
	var layout := studio_layout(ui,root)
	var lab := studio_panel(layout,PANEL,EDGE,17)
	var side := studio_side(layout,478 if UISizes.workspace_size(ui).x>=1450 else 346)
	if not enabled:
		var banner := row(lab,18)
		var copy := stack(banner,9)
		copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		Studio.copy(copy,"CYBERSHOKE   /   COACH",17,GREEN,true)
		Studio.copy(copy,"План тренировок по твоим матчам",35,WHITE,true,true)
		Studio.copy(copy,"Сравни последние матчи FACEIT с результатами в DM и выбери, над чем поработать на следующей тренировке.",18,MUTED,false,true)
		_studio_seal(banner,GREEN,181)
		var steps := row(lab,9)
		for feature in [["01   /   FACEIT","До 20 последних матчей, рейтинг и первые дуэли."],["02   /   DM","Динамика и результаты тренировок."],["03   /   План","Рекомендации по следующей сессии."]]:
			var entry := Studio.tile(steps,ALT,13)
			Studio.copy(entry,str(feature[0]),16,ICE,true)
			Studio.copy(entry,str(feature[1]),16,WHITE,false,true)
		Studio.copy(side,"Игровой баланс",16,MUTED,true)
		Studio.copy(side,"$%d"%int(wallet["balance"]),38,GREEN,true)
		studio_rule(side)
		Studio.copy(side,"30 игровых дней",20,WHITE,true)
		Studio.copy(side,"Все тарифы COACH открывают авторасписание в календаре. Лицензия не продлевается автоматически.",16,WHITE,false,true)
		Studio.copy(side,"Это отдельная услуга без скрытых бонусов к навыкам и гарантий побед.",16,MUTED,false,true)
		if not str(ui.dm_notice).is_empty(): side.add_child(label(str(ui.dm_notice),15,Studio.GOLD,true))
		_coach_plans(ui,root,wallet,now)
		return
	var title := row(lab,10)
	Studio.title(title,str(CareerDM.PLAN_NAMES[plan])+"   /   Диагностика формы","30 дней   ·   до %d последних матчей FACEIT"%CareerDM.FACEIT_SAMPLE)
	var days := ceili(float(int(wallet["dm_coach_until"])-now)/1440.0)
	var license := label("АКТИВЕН · %d ДН."%days,14,STUDIO_MINT)
	license.add_theme_stylebox_override("normal",style(Color("#1c3c39"),Color("#396c63"),8))
	license.custom_minimum_size.x=180
	license.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	license.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	title.add_child(license)
	var r := CareerDM.player_report(c,s,now,DM.WEAPONS)
	var a: Array=r["dm"]
	var reason := str(r["reason"])
	var face := row(lab,10)
	var total := int(r["ow"])+int(r["ol"])
	var rate := float(r["ow"])/maxf(1.0,float(total))
	var focus := Studio.GOLD if reason=="OPENING" else GREEN
	Studio.metric(face,"Матчи FACEIT",str(int(r["matches"])),WHITE,24)
	Studio.metric(face,"Средний рейтинг","%.2f"%float(r["rating"]) if int(r["matches"])>0 else "—",ICE,24)
	Studio.metric(face,"Первые дуэли, победы","%d / %d"%[r["ow"],total] if total>0 else "—",WHITE,24)
	Studio.metric(face,"Доля побед","%.0f%%"%(rate*100.0) if total>0 else "—",focus,24)
	if total>0: studio_bar(lab,rate,focus)
	if int(r["opening_samples"])<int(r["matches"]):
		Studio.copy(lab,"Первые дуэли записаны в %d из %d матчей."%[r["opening_samples"],r["matches"]],14,MUTED,false,true)
	if int(r["matches"])<5 or total<8:
		Studio.copy(lab,"Для оценки этой серии нужны 5 матчей FACEIT и 8 первых дуэлей.",14,MUTED,false,true)
	if int(a[0])>0 or int(a[1])+int(a[2])>0:
		Studio.copy(lab,"Deathmatch   /   %d K   /   %d D"%[a[1],a[2]],17,WHITE,true,true)
		_summary_values(lab,ui,a)
		if int(a[0])==0:
			Studio.copy(lab,"Фраги и смерти записаны. Для темпа нужна полная зачтённая минута.",14,MUTED,false,true)
	else:
		Studio.copy(lab,"Deathmatch   /   За этот период записей нет.",17,MUTED,true,true)
	studio_kicker(side,"СЛЕДУЮЩАЯ ТРЕНИРОВКА")
	studio_bar(side,float(int(wallet["dm_coach_until"])-now)/float(CareerDM.TERM),STUDIO_MINT)
	var expiry := CareerDM.expires_at(wallet)
	var today := int(c.get("day",1))
	side.add_child(label("До %s, %s   ·   баланс $%d"%[Calendar.date_text(1+floori(float(expiry)/1440.0)),Calendar.clock_text(expiry%1440),int(wallet["balance"])],14,STUDIO_MUTE,true))
	var schedule := studio_button(side,"Календарь   /   план дня  ›",Callable(ui,"_select_planner_day").bind(today),"DMCoachCalendar")
	schedule.disabled=ui.activity_busy or ui.match_busy or ui.planner_running
	if schedule.disabled: schedule.tooltip_text="Сначала заверши текущее действие."
	var messages := {"INSUFFICIENT":"Недостаточно данных","OPENING":"Первые перестрелки","WEAPON":"Контроль оружия","MAINTAIN":"Поддержание формы"}
	side.add_child(label(str(messages[reason]),26,WHITE,true))
	if reason=="INSUFFICIENT":
		side.add_child(label("Достаточно одного условия за 30 дней: 5 матчей FACEIT или 60 минут DM.",16,STUDIO_MUTE,true))
		side.add_child(label("FACEIT  %d / 5   ·   DM  %d / 60 мин"%[r["matches"],a[0]],16,ICE,true))
	else:
		studio_rule(side)
		side.add_child(label(str(r["weapon"]),31,STUDIO_ICE))
		side.add_child(label(style_name(ui,str(r["style"]))+"  /  %d мин"%int(r["duration"]),17,STUDIO_INK,true))
		var prepare := studio_button(side,"Подготовить тренировку  ›",Callable(ui,"_dm_coach_prepare"),"DMCoachPrepare",true)
		prepare.disabled=ui.activity_busy or ui.match_busy or ui.planner_running
		if prepare.disabled: prepare.tooltip_text="Сначала заверши текущее действие."
		var draft := studio_button(side,"В черновик на сегодня  ›",Callable(ui,"_dm_coach_draft").bind(today),"DMCoachDraft")
		draft.disabled=prepare.disabled or ui.planner_drafts.has(str(today))
		if draft.disabled:
			draft.tooltip_text="Сначала заверши текущее действие." if prepare.disabled else "Сохрани или сбрось текущий черновик в календаре."
		else:
			draft.tooltip_text="Перенести оружие, стиль и дневную цель DM. Сохрани план в календаре, чтобы включить его в авторасписание."
		side.add_child(label("Тренировка не стартует сама. В календаре минуты DM задаются на весь день.",14,STUDIO_MUTE,true))
	if not str(ui.dm_notice).is_empty(): side.add_child(label(str(ui.dm_notice),13,STUDIO_MUTE,true))
	if plan==1:
		_coach_plans(ui,root,wallet,now)
	else:
		var details := studio_layout(ui,root)
		_coach_diagnostics(ui,details,r)
		if plan>=3:
			_coach_programme(ui,details,r)
		else:
			_coach_plans(ui,details,wallet,now)


# Shared storefront for new licences and pro-rated upgrades.
static func _coach_plans(ui,root: Control,wallet: Dictionary,now: int) -> void:
	var current := CareerDM.tier(wallet,now)
	var panel := studio_panel(root)
	Studio.copy(panel,"Тарифы COACH   /   30 игровых дней",19,WHITE,true)
	var cards := studio_layout(ui,panel)
	var descriptions := [
		["Диагностика и следующий шаг","Авторасписание и симуляция в календаре","До 20 последних матчей FACEIT","Первые дуэли и общая статистика DM","Оружие, стиль и план тренировки"],
		["Разбор слабых сторон","Всё из BASIC","Таблица эффективности каждого оружия","Последние 7 дней против предыдущих 7","Выбор слабой пушки по свежей выборке"],
		["Персональная программа","Всё из PRO","План на 7 дней с восстановлением","Длительность с учётом нагрузки","FACEIT с разминкой и без неё"]
	]
	for level in range(1,4):
		# PRO shares this column with diagnostics; only ELITE can be bought.
		if current==2 and level<3: continue
		var accent: Color=[STUDIO_MINT,STUDIO_ICE,Color("#efc27d")][level-1]
		var card := studio_panel(cards,PANEL.lerp(accent,0.055),accent if level==current else accent.darkened(0.55),15)
		Studio.copy(card,str(CareerDM.PLAN_NAMES[level]),19,accent,true,true)
		Studio.copy(card,"$%d"%CareerDM.price(level),31,WHITE,true)
		studio_rule(card)
		Studio.copy(card,str(descriptions[level-1][0]),17,accent,true,true)
		for feature in descriptions[level-1].slice(1):
			Studio.copy(card,"•  "+str(feature),15,WHITE,false,true)
		var gap := Control.new()
		gap.size_flags_vertical=Control.SIZE_EXPAND_FILL
		card.add_child(gap)
		var cost := CareerDM.quote(wallet,now,level)
		if current==level:
			card.add_child(label("ТЕКУЩИЙ ТАРИФ",15,accent,true))
		elif cost>=0:
			var key := "DMCoachBuy" if level==1 else "DMCoachBuy%d"%level
			var action := "Активировать · $%d"%cost if current==0 else "Повысить · $%d"%cost
			var button := studio_button(card,action,Callable(ui,"_dm_coach_buy").bind(level,cost,current),key,level==current+1)
			button.custom_minimum_size.y=46
			button.add_theme_font_size_override("font_size",16)
			var busy: bool=ui.activity_busy or ui.match_busy or ui.planner_running
			button.disabled=not CareerDM.can_pay(wallet,cost) or busy
			var missing := cost-int(wallet.get("balance",0))
			var stop := "Не хватает $%d"%missing if missing>0 else "Проверь данные игрового баланса."
			if busy: stop="Сначала заверши текущее действие."
			SharedSkin.set_button_hint(button,stop)
			Studio.copy(card,stop if button.disabled else "После покупки: $%d"%(int(wallet["balance"])-cost),15,Studio.GOLD if button.disabled else MUTED,false,true)
		else:
			card.add_child(label("Доступен после окончания лицензии" if current>0 else "Не удалось проверить срок лицензии",13,STUDIO_MUTE,true))
	if current>0: panel.add_child(label("Доплата за повышение рассчитывается по оставшимся дням. Дата окончания не меняется.",13,STUDIO_MUTE,true))

static func _coach_diagnostics(ui,root: Control,r: Dictionary) -> void:
	var section := studio_panel(root)
	Studio.copy(section,"Динамика за две недели",20,WHITE,true)
	var today := int(ui.career.get("day",1))
	for key in ["recent","previous"]:
		var window: Dictionary=r[key]
		var a: Array=window["total"]
		var lab := Studio.tile(section,ALT,10)
		var last := today if key=="recent" else today-7
		if last<1:
			Studio.copy(lab,"Предыдущая неделя была до начала карьеры.",14,MUTED,false,true)
			continue
		var first := maxi(1,last-6)
		var heading := row(lab)
		var dates := Calendar.date_text(first)+" – "+Calendar.date_text(last)
		Studio.copy(heading,dates,16,GREEN if key=="recent" else ICE,true,true)
		if int(a[0])<=0 and int(a[1])+int(a[2])<=0:
			Studio.copy(lab,"Нет подтверждённых записей DM.",14,MUTED,false,true)
			continue
		var clock := "%d мин"%int(a[0]) if int(a[0])>0 else "Нет полных минут"
		if int(a[0])>=60: clock="%d ч %02d мин"%[floori(float(a[0])/60.0),int(a[0])%60]
		Studio.copy(heading,"%s · дней с полной минутой: %d"%[clock,window["active_days"]],14,MUTED,false,true)
		var fields := row(lab)
		var pace := SessionClock.per_minute(int(a[1]),int(a[0])*SessionClock.MINUTE)
		for item in [["Счёт","%d / %d"%[a[1],a[2]]],["K/D",DMScores.ratio(int(a[1]),int(a[2]))],["HS",DMScores.hs_percent(int(a[1]),int(a[3]))],["K/min",pace]]:
			Studio.copy(fields,str(item[0])+"\n"+str(item[1]),16,WHITE,true,true)
		if int(a[0])<30: lab.add_child(label("Малая выборка: сравнение ненадёжно.",14,Studio.GOLD,true))
	var recent: Array=r["recent"]["total"]
	var previous: Array=r["previous"]["total"]
	if int(recent[0])>=30 and int(previous[0])>=30:
		var change := float(recent[1])/float(recent[0])-float(previous[1])/float(previous[0])
		var delta := "К предыдущему периоду    K/min  %+.2f"%change
		if int(recent[2])>0 and int(previous[2])>0: delta+="    ·    K/D  %+.2f"%(float(recent[1])/float(recent[2])-float(previous[1])/float(previous[2]))
		if int(recent[1])>0 and int(previous[1])>0: delta+="    ·    HS  %+.1f п.п."%(100.0*(float(recent[3])/float(recent[1])-float(previous[3])/float(previous[1])))
		Studio.copy(section,delta,15,ICE,true,true)
	elif today>7:
		Studio.copy(section,"Для сравнения нужно по 30 полных минут в каждом периоде.",14,MUTED,false,true)
	var fresh := str(r.get("recent_focus",""))
	if not fresh.is_empty():
		var sample: Array=r["recent"]["weapons"][fresh]
		Studio.copy(section,"Фокус за 7 дней: %s   ·   %d мин   ·   %d K / %d D"%[fresh,sample[0],sample[1],sample[2]],16,Studio.GOLD,true,true)
	Studio.copy(section,"Статистика: %s – %s"%[Calendar.date_text(maxi(1,today-29)),Calendar.date_text(today)],17,WHITE,true,true)
	var table := _table(section,["Оружие","Мин.","Счёт","K/D","K/min","HS%","Выборка"],"DMCoachWeapons",237)
	studio_tree(table)
	for col in table.columns: table.set_column_custom_minimum_width(col,[106,48,88,58,66,56,112][col])
	table.set_column_expand_ratio(0,2)
	table.set_column_expand_ratio(6,2)
	var head := table.create_item()
	var weapons: Dictionary=r["weapons"]
	for w in ProfileView.ordered_keys(weapons):
		var a: Array=weapons[w]
		var minutes := int(a[0])
		var contacts := int(a[1])+int(a[2])
		if minutes<=0 and contacts<=0: continue
		var sufficient := minutes>=30 and contacts>=50
		var focus: bool=str(r["weapon"])==str(w) and str(r["reason"])=="WEAPON"
		var item := table.create_item(head)
		var pace := SessionClock.per_minute(int(a[1]),minutes*SessionClock.MINUTE)
		var sample_text := "Мало данных" if not sufficient else ("Приоритет" if focus else "Достаточно")
		var values := [str(w),str(minutes) if minutes>0 else "—","%d / %d"%[a[1],a[2]],
			DMScores.ratio(int(a[1]),int(a[2])),pace,DMScores.hs_percent(int(a[1]),int(a[3])),sample_text]
		for j in range(values.size()): _cell(item,j,str(values[j]),STUDIO_ICE if focus else WHITE)
		item.set_tooltip_text(2,"%d фрагов · %d смертей · в голову: %d"%[a[1],a[2],a[3]])
		item.set_tooltip_text(3,"Отношение фрагов к смертям. При нуле смертей не определено.")
		item.set_tooltip_text(4,"Фраги на полную зачтённую минуту. Пока нет целой минуты, темп не рассчитывается.")
		item.set_tooltip_text(6,"Объём достаточен для оценки." if sufficient else "Ещё нужно минут: %d · контактов: %d."%[maxi(0,30-minutes),maxi(0,50-contacts)])
	if head.get_child_count()==0:
		table.hide()
		Studio.copy(section,"Таблица появится после первых тренировок.",16,MUTED,false,true)
	section.add_child(label("Для оценки нужны 30 мин. и 50 контактов (фраги + смерти). K/min использует полные минуты. При нуле смертей K/D не определено. Условия на серверах могут отличаться.",13,STUDIO_MUTE,true))

static func _coach_programme(ui,root: Control,r: Dictionary) -> void:
	var panel := studio_panel(root,PANEL,Color("#806848"),12)
	Studio.copy(panel,"План на неделю и восстановление",20,Studio.GOLD,true,true)
	if r["reason"]=="INSUFFICIENT":
		panel.add_child(label("Сначала накопи данные для персонального плана.",15,STUDIO_MUTE,true))
	else:
		var today := int(ui.career.get("day",1))
		var load_minutes := int(r["recent"]["total"][0])
		var load_caption := "Высокая нагрузка: сегодня 15 мин" if load_minutes>=CareerDM.HEAVY_MINUTES else "Сегодня %d мин"%int(r["duration"])
		Studio.copy(panel,"DM за 7 дней: %d мин   ·   %s"%[load_minutes,load_caption],15,ICE,true,true)
		var week := _table(panel,["День","Задача","Оружие","Мин."],"DMCoachWeek",258)
		studio_tree(week)
		week.set_column_expand_ratio(1,3)
		var head := week.create_item()
		var programme: Array=r["programme"]
		for i in range(programme.size()):
			var duration := int(programme[i])
			var item := week.create_item(head)
			var values := ["Сегодня" if i==0 else Calendar.date_text(today+i),"Восстановление" if duration==0 else style_name(ui,str(r["style"])),str(r["weapon"]) if duration>0 else "—",str(duration) if duration>0 else "—"]
			for j in range(values.size()): _cell(item,j,str(values[j]),STUDIO_MINT if duration>0 and i==0 else WHITE)
		var confirm := ConfirmationDialog.new()
		confirm.name="DMCoachWeekConfirm"
		confirm.title="Сохранить семь дней DM?"
		confirm.ok_button_text="Сохранить"
		confirm.cancel_button_text="Отмена"
		confirm.dialog_text="С %s по %s заменятся только задания DM.\nВ дни восстановления DM не запланирован. Остальные\nзанятия и недельный шаблон сохранятся.\nАвторежим запускается отдельно и требует активный COACH."%[Calendar.date_text(today),Calendar.date_text(today+6)]
		confirm.confirmed.connect(Callable(ui,"_dm_coach_week").bind(today,programme.duplicate(),str(r["weapon"]),str(r["style"])))
		panel.add_child(confirm)
		var apply := studio_button(panel,"Записать неделю DM в календарь  ›",Callable(confirm,"popup_centered"),"DMCoachApplyWeek",true)
		apply.disabled=ui.activity_busy or ui.match_busy or ui.planner_running
		var note := "Восстановление: день без DM. Авторежим запускается отдельно."
		if CareerDM.expires_at(Contracts.state(ui.career))<(today+6)*1440:
			note+=" Лицензия истечёт до конца плана. Расписание сохранится, авторежим остановится."
		for i in range(7):
			if ui.planner_drafts.has(str(today+i)):
				apply.disabled=true
				note="Сначала сохрани или сбрось черновик за "+Calendar.date_text(today+i)+"."
				break
		apply.tooltip_text=note
		panel.add_child(label(note,14,Studio.GOLD if apply.disabled else STUDIO_MUTE,true))
	var warmup: Dictionary=r.get("warmup",{})
	if not warmup.is_empty() and ui.career.get("cybershoke") is Dictionary:
		warmup=ProgressUI.View.faceit(ui.career["cybershoke"],int(ui.career.get("day",1)),30)
	studio_rule(panel)
	Studio.copy(panel,"FACEIT и разминка",17,WHITE,true)
	var cards := studio_layout(ui,panel)
	for key in ["warm","none"]:
		var data: Dictionary=warmup.get(key,{})
		var n := int(data.get("matches",0))
		var card := studio_panel(cards,ALT,EDGE,9)
		studio_kicker(card,"С БОНУСОМ DM" if key=="warm" else "БЕЗ БОНУСА DM")
		var rated := n>0 and ProgressUI.View.known(data,"rating")
		var results := n>0 and ProgressUI.View.known(data,"wins")
		card.add_child(label("%.2f"%(float(data["rating"])/float(n)) if rated else "—",25,WHITE))
		card.add_child(label("Средний рейтинг · %s матчей"%ProgressUI.View.count_text(data,"matches"),13,STUDIO_MUTE,true))
		card.add_child(label("Победы: %.0f%%"%(100.0*float(data["wins"])/float(n)) if results else "Победы: —",16,STUDIO_INK,true))
		if n<5: card.add_child(label("Недостаточно матчей для вывода",13,Color("#efc27d"),true))
	if warmup.get("incomplete",false): panel.add_child(label("Не все показатели сохранились. Прочерк не означает ноль.",13,STUDIO_MUTE,true))
	panel.add_child(label("За 30 дней, по бонусу разминки в матче. Без бонуса не значит без тренировки. Разница рейтинга не доказывает эффект разминки.",13,STUDIO_MUTE,true))
