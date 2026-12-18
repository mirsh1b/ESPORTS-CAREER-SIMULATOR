extends VBoxContainer
## Native tournament overview, backed by an immutable projection of career records.
const F = preload("res://scripts/hltv_tournament_studio_model.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Dates = preload("res://scripts/career_calendar.gd")
const Interface = preload("res://scripts/interface_ui.gd")
const Kit = preload("res://scripts/hltv_teams/kit.gd")
const Portal = preload("res://scripts/hltv_design.gd")
const REG = Kit.REG
const BOLD = Kit.BOLD
const TROPHY_PATH := "res://assets/aim/monthly_trophy.svg"
const CUP_PATH := "res://assets/ui/workspaces/tournaments.svg"
const BG := Kit.BG
const BAR := Kit.DARK
const SURFACE := Kit.CARD
const SURFACE2 := Kit.HIGH
const INSET := Kit.DARK
const EDGE := Kit.LINE
const INK := Kit.WHITE
const SECOND := Kit.INK
const MUTED := Kit.MUTED
const BLUE := Kit.SKY
const MINT := Kit.GREEN
const GOLD := Kit.GOLD
const LILAC := Color("#c6abfc")
const SKY := Kit.SKY
const MODES := ["Каталог","Витрина","Календарь","Сетка","Дивизионы"]
const PAGES := ["Обзор","Расписание и сетка","Результаты"]
const FILTER_KEYS := ["all","live","next","done"]
const FILTER_LABELS := ["Все","Сейчас","Дальше","Архив"]

var events: Array[Dictionary]
var variant := 1
var today := 1
var route: Callable
var mode_changed: Callable
var ui: Control
var week_offset := 0
var current_id := ""
var current_match := ""
var selected_day := 1
var status_filter := "all"
var selected_tier := "all"
var query := ""
var catalog_limit := 12
var body: VBoxContainer
var catalog_results: VBoxContainer
var restore_focus := ""

func setup(owner_ui: Control, data: Array[Dictionary], day: int, mode: int, navigation: Callable, change_mode: Callable) -> void:
	ui = owner_ui
	events = data
	today = maxi(1,day)
	variant = clampi(mode,1,5)
	route = navigation
	mode_changed = change_mode
	selected_day = clampi(int(ui.get_meta("hltv_tours_calendar_day",today)),maxi(1,today-91),today+91)
	week_offset = floori(float(selected_day-today)/7.0)
	current_id = str(ui.get_meta("hltv_tours_entry",""))
	current_match = str(ui.get_meta("hltv_tours_match",""))
	if not events.is_empty():
		var selected:=_event(current_id)
		current_id=str(selected.id)
		current_match=str(_match(selected).get("id",""))
	status_filter = str(ui.get_meta("hltv_tours_filter","all"))
	selected_tier = str(ui.get_meta("hltv_tours_tier","all"))
	query = str(ui.get_meta("hltv_tours_query",""))
	var th := Theme.new()
	th.default_font = REG
	th.default_font_size = 23
	theme = th
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",0)
	name = "TournamentStudio"
	_render()

func _remember() -> void:
	ui.set_meta("hltv_tours_entry",current_id)
	ui.set_meta("hltv_tours_match",current_match)
	ui.set_meta("hltv_tours_calendar_day",selected_day)
	ui.set_meta("hltv_tours_filter",status_filter)
	ui.set_meta("hltv_tours_tier",selected_tier)
	ui.set_meta("hltv_tours_query",query)

func _event(id: String) -> Dictionary:
	for e in events:
		if e.id == id:
			return e
	for e in events:
		if e.state == "live":
			return e
	return events[0] if not events.is_empty() else {}

func _all_series(e: Dictionary) -> Array:
	return e.get("qualifiers",[]) + e.series

func _match(e: Dictionary) -> Dictionary:
	for m in _all_series(e):
		if m.id == current_match:
			return m
	return _preferred_match(e)

func _preferred_match(e: Dictionary) -> Dictionary:
	for m in _all_series(e):
		if m.status == "live":
			return m
	if not e.series.is_empty():
		return e.series.back() if e.state == "done" else e.series.front()
	if not e.qualifiers.is_empty():
		return e.qualifiers.back() if e.state == "done" else e.qualifiers.front()
	return {}

func _color(s: String) -> Color:
	return Color.html(s)

func _tier(e: Dictionary) -> Color:
	return _color(F.TIER_INFO[e.tier][2])

func _n_team(e: Dictionary) -> String:
	var n: int = e.teams.filter(func(tag: String) -> bool: return not tag.is_empty()).size()
	if n==0: n=int(e.get("slots",8))
	if n == 4:
		return "4 состава"
	return "%d команд" % n

func _h(p: Node, gap: int = 12) -> HBoxContainer:
	var n := HBoxContainer.new()
	n.add_theme_constant_override("separation",gap)
	p.add_child(n)
	return n

func _v(p: Node, gap: int = 12) -> VBoxContainer:
	var n := VBoxContainer.new()
	n.add_theme_constant_override("separation",gap)
	p.add_child(n)
	return n

func _wide(n: Control, weight: float = 1.0) -> void:
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.size_flags_stretch_ratio = weight

func _fill(p: Node) -> Control:
	var n := Control.new()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(n)
	return n

func _spacer(p: Node, height: int = 10) -> void:
	var n := Control.new()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.custom_minimum_size.y = height
	p.add_child(n)

func _m(p: Node, x: int = 28, y: int = 20) -> MarginContainer:
	var n := MarginContainer.new()
	for side in ["left","right"]:
		n.add_theme_constant_override("margin_" + side,x)
	for side in ["top","bottom"]:
		n.add_theme_constant_override("margin_" + side,y)
	p.add_child(n)
	return n

func _style(fill: Color, edge: Color = EDGE, radius: int = 14, inset: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.corner_detail = 8
	for side in [SIDE_LEFT,SIDE_RIGHT]:
		s.set_content_margin(side,inset)
	for side in [SIDE_TOP,SIDE_BOTTOM]:
		s.set_content_margin(side,maxi(0,inset/2))
	return s

func _panel(p: Node, fill: Color = SURFACE, edge: Color = EDGE, radius: int = 14) -> PanelContainer:
	var n := PanelContainer.new()
	n.add_theme_stylebox_override("panel",_style(fill,edge,radius,0))
	p.add_child(n)
	return n

func _block(p: Node, fill: Color = SURFACE, edge: Color = EDGE, x: int = 22, y: int = 18, gap: int = 10) -> VBoxContainer:
	var pn := _panel(p,fill,edge)
	return _v(_m(pn,x,y),gap)

func _lbl(p: Node, text: String, px: int = 23, color: Color = INK, is_bold: bool = false, clip: bool = false) -> Label:
	var n := Label.new()
	n.text = text
	n.add_theme_font_override("font", BOLD if is_bold else REG)
	n.add_theme_font_size_override("font_size",px)
	n.add_theme_color_override("font_color",color)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if clip:
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		n.tooltip_text = text
	p.add_child(n)
	return n

func _para(p: Node, s: String, px: int = 22, color: Color = SECOND) -> Label:
	var n := _lbl(p,s,px,color)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return n

func _line(p: Node, shade: Color = EDGE) -> void:
	var r := ColorRect.new()
	r.custom_minimum_size.y = 1
	r.color = shade
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(r)

func _chip(p: Node, s: String, color: Color, pixel: int = 18, filled: bool = false) -> PanelContainer:
	var base := color.lerp(INSET,0.78 if filled else 0.9)
	var edge := color.lerp(EDGE,0.38 if filled else 0.67)
	var pn := _panel(p,base,edge,9)
	var label := _lbl(_m(pn,11,3),s,pixel,color,true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return pn

func _status(p: Node, state: String) -> void:
	var d: Array = F.STATUS[state]
	_chip(p,("●  " if state == "live" else "") + str(d[0]),_color(str(d[1])),18,state == "live")

func _tier_pill(p: Node,e: Dictionary) -> void:
	_chip(p,str(F.TIER_INFO[e.tier][0]),_tier(e),18,true)

func _btn(p: Node, caption: String, action: Callable, key: String = "", on: bool = false, accent: Color = BLUE, height: int = 48, px: int = 20) -> Button:
	var n := Button.new()
	if not key.is_empty():
		n.name = key.validate_node_name()
	n.text = caption
	n.custom_minimum_size = Vector2(clampf(BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(20,px)).x+46.0,45.0,418.0),height)
	n.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.add_theme_font_override("font",BOLD)
	n.add_theme_font_size_override("font_size",px)
	n.add_theme_color_override("font_color",accent if on else SECOND)
	n.add_theme_color_override("font_hover_color",INK)
	n.add_theme_color_override("font_pressed_color",accent)
	n.add_theme_color_override("font_focus_color",INK)
	n.add_theme_color_override("font_disabled_color",MUTED)
	n.add_theme_stylebox_override("normal",_style(accent.lerp(BAR,0.84) if on else BAR,accent.lerp(EDGE,0.35) if on else EDGE,10,14))
	n.add_theme_stylebox_override("hover",_style(accent.lerp(BAR,0.75),accent,10,14))
	n.add_theme_stylebox_override("pressed",_style(accent.lerp(INSET,0.69),accent,10,14))
	n.add_theme_stylebox_override("disabled",_style(INSET,EDGE,10,14))
	var foc := _style(Color(0,0,0,0),accent,10,14)
	foc.set_border_width_all(2)
	n.add_theme_stylebox_override("focus",foc)
	n.pressed.connect(action)
	p.add_child(n)
	return n

func _icon(p: Node, texture: Texture2D, extent: int = 28) -> TextureRect:
	var n := TextureRect.new()
	n.texture = texture
	n.custom_minimum_size = Vector2(extent,extent)
	n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(n)
	return n

func _optional_icon(path: String) -> Texture2D:
	if ResourceLoader.exists(path,"Texture2D"):
		var texture := ResourceLoader.load(path,"Texture2D") as Texture2D
		if texture != null: return texture
	return Art.nav_icon("TOURNAMENTS")

func _team_label(id: String) -> String:
	return F.team_name(id)

func _team_row(p: Node, id: String, large: bool = false, shortcut: bool = false) -> HBoxContainer:
	var row := _h(p,11)
	var badge := _panel(row,Color("#1b2b3c"),Color("#3b526e"),8)
	badge.custom_minimum_size = Vector2(33,33) if not large else Vector2(44,44)
	if id.is_empty() or id.begins_with("~"):
		var marker := _lbl(badge,_team_label(id).left(2) if not id.is_empty() else "?",16,SKY,true)
		marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		var i := _icon(_m(badge,4,4),Art.logo(id),24 if not large else 34)
		i.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var label := _lbl(row,id if shortcut and not id.is_empty() else _team_label(id),25 if large else 20,INK,true,true)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wide(label)
	return row

func _strip_title(p: Node, tag: String, heading: String, note: String = "", accent: Color = BLUE) -> void:
	var r := _h(p,13)
	_chip(r,tag,accent,16)
	_lbl(r,heading,29,INK,true)
	_fill(r)
	if not note.is_empty():
		_lbl(r,note,19,MUTED)

func change_view(i: int) -> void:
	if variant==i: return
	variant=i
	_render()

func _set_mode(i: int) -> void:
	mode_changed.call(i)

func _set_page(i: int) -> void:
	route.call("schedule" if i==1 else "results",_event(current_id),{}, "")

func _select_event(id: String, go: int = -1) -> void:
	current_id = id
	current_match = str(_preferred_match(_event(id)).get("id",""))
	_remember()
	if go >= 0:
		_set_page(go)
	else:
		restore_focus = "StudioBracketEdition_"+id if variant==4 else ("TournamentDivision_"+str(_event(id).tier) if variant==5 else "Select_"+id)
		_render()

func _select_match(id: String, go: int = -1) -> void:
	current_match = id
	_remember()
	if go >= 0:
		route.call("series",_event(current_id),_match(_event(current_id)),"Game_"+id)
	else:
		restore_focus = "Game_"+id
		_render()

func _surface() -> VBoxContainer:
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel",Kit.skin(BG))
	add_child(stage)
	return _v(_m(stage,44,12),21)

func _render() -> void:
	for n in get_children():
		remove_child(n)
		n.queue_free()
	catalog_results = null
	body = _surface()
	if events.is_empty():
		_page_title(body,"Турниры","Выпуски пока не опубликованы.")
		return
	match variant:
		1: _catalog()
		2: _feature()
		3: _calendar()
		4: _bracket_home()
		5: _tiers()
	_footer()
	if not restore_focus.is_empty():
		var control_name:=restore_focus.validate_node_name()
		restore_focus = ""
		_focus_control.call_deferred(control_name)

func _focus_control(control_name: String) -> void:
	if not is_inside_tree(): return
	var node := find_child(control_name,true,false) as Control
	if is_instance_valid(node) and node.is_inside_tree() and node.is_visible_in_tree(): node.grab_focus()

func build_navigation(parent: Control, index: int, switch_page: Callable) -> void:
	var nav := _panel(parent,BG,BG,0)
	var item := HFlowContainer.new()
	item.add_theme_constant_override("h_separation",10)
	item.add_theme_constant_override("v_separation",8)
	_m(nav,28,10).add_child(item)
	_lbl(_m(item,0,0),"Турниры",47,INK,true)
	for j in range(5):
		_btn(item,MODES[j],_set_mode.bind(j+1),"TournamentMode%d"%(j+1),variant==j+1,BLUE,59,23)
	_fill(item)
	for j in range(PAGES.size()):
		_btn(item,PAGES[j],switch_page.bind(j),"TournamentPage%d"%j,index==j,BLUE,59,22)

func _footer() -> void:
	var strip := _panel(self,Color("#111d2a"),Color("#27394d"),0)
	var r := _h(_m(strip,44,10),13)
	_lbl(r,"HLTV  /  CS2",17,SKY,true)
	_lbl(r,"·  "+Dates.display_date(today),18,MUTED)
	_fill(r)
	_lbl(r,"%02d / 05  ·  %s" % [variant,MODES[variant-1]],18,SECOND,true)

func _page_title(p: Node, label: String, summary: String, eyebrow: String = "HLTV  /  CS2  /  КАРЬЕРА", accent: Color = BLUE) -> void:
	var r := _h(p,14)
	_lbl(r,eyebrow,17,accent,true)
	_fill(r)
	_icon(r,_optional_icon(CUP_PATH),29)
	_lbl(p,label,51,INK,true)
	_para(p,summary,22,MUTED)

func _prize(p: Node,e: Dictionary, compact: bool = false) -> VBoxContainer:
	var col := _v(p,2)
	_lbl(col,"ПРИЗОВЫЕ",16,MUTED,true)
	_lbl(col,str(e.prize),30 if compact else 40,_tier(e),true)
	return col

func _datum(p: Node,key: String,value: String,accent: Color = INK) -> VBoxContainer:
	var col := _v(p,2)
	_lbl(col,key,16,MUTED,true)
	_lbl(col,value,27,accent,true)
	return col

func _event_strip(p: Node) -> void:
	var r := _h(p,9)
	r.name="TournamentBracketEditions"
	var editable: Array[Dictionary]=events
	if events.size()>6: editable=events.slice(0,5)
	var selected:=_event(current_id)
	for entry in editable:
		var key:=str(entry.id)
		var b:=_btn(r,"%s · %s %s"%[F.TIER_INFO[entry.tier][0],entry.name,str(entry.edition).replace("Выпуск ","#").replace("Открытый кубок","")],_select_event.bind(key),"StudioBracketEdition_"+key,key==selected.id,_tier(entry),48,16)
		b.custom_minimum_size.x=96.0
		b.tooltip_text="%s · %s · %s"%[entry.name,entry.edition,entry.dates]
		_wide(b)
	if editable.size()==events.size(): return
	var menu:=OptionButton.new()
	menu.name="TournamentBracketArchivePicker"
	menu.add_theme_font_override("font",BOLD)
	menu.add_theme_font_size_override("font_size",19)
	menu.custom_minimum_size=Vector2(185,48)
	r.add_child(menu)
	menu.add_item("Все выпуски")
	for i in range(events.size()):
		var entry:=events[i]
		menu.add_item("%s · %s · %s"%[F.TIER_INFO[entry.tier][0],entry.name,entry.edition])
		if entry.id==selected.id and not entry in editable: menu.select(i+1)
	menu.item_selected.connect(func(i: int):
		if i>0: _select_event(str(events[i-1].id))
	)

func _participants(p: Node,e: Dictionary,columns: int = 2) -> void:
	if e.teams.is_empty():
		_para(p,"Составы ещё не объявлены. Дата и слот турнира показаны отдельно.",20,MUTED)
		return
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation",15)
	grid.add_theme_constant_override("v_separation",7)
	p.add_child(grid)
	for key in e.teams:
		if str(key).is_empty(): continue
		var box := _panel(grid,INSET,Color("#2b4059"),9)
		_wide(box)
		_team_row(_m(box,8,5),str(key))

func _compact_event(p: Node,e: Dictionary, active: bool = false) -> void:
	var cc := _tier(e)
	var pn := _panel(p,cc.lerp(SURFACE,0.935) if active else SURFACE,cc.lerp(EDGE,0.37) if active else EDGE,11)
	var r := _h(_m(pn,17,11),15)
	var column := _v(r,1)
	_wide(column,1.5)
	var t := _h(column,7)
	_tier_pill(t,e)
	_wide(_lbl(t,str(e.edition),16,MUTED,true,true))
	_lbl(column,str(e.name),26,INK,true,true)
	var schedule := _v(r,4)
	_wide(schedule,0.82)
	_lbl(schedule,str(e.dates),19,SECOND,true,true)
	_lbl(schedule,_n_team(e),18,MUTED)
	var right := _v(r,4)
	_wide(right,0.72)
	_lbl(right,str(e.prize),21,cc,true,true)
	if e.state == "done":
		_lbl(right,"Чемпион · "+_team_label(str(e.champion)),17,MUTED,true,true)
	else:
		_lbl(right,str(F.STATUS[e.state][0]),17,_color(str(F.STATUS[e.state][1])),true,true)
	_btn(r,"Выбрано" if active else "Открыть  ›",_select_event.bind(str(e.id)),"Select_"+str(e.id),active,cc,48,18)

func _cover(p: Node,map_name: String, height: int = 230, opacity: float = 1.0) -> TextureRect:
	var tex := TextureRect.new()
	tex.texture = Art.map_art(map_name)
	tex.custom_minimum_size.y = height
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.modulate = Color(1,1,1,opacity)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(tex)
	return tex

func _catalog() -> void:
	_page_title(body,"Турниры","Календарь, сетки и результаты официальных кубков и Open Circuit.")
	var row := _h(body,18)
	var main := _block(row,Color("#142132"),EDGE,20,19,13)
	_wide(main.get_parent().get_parent(),1.46)
	var panel := _block(row,Color("#172638"),Color("#3a536f"),22,20,13)
	_wide(panel.get_parent().get_parent(),1.0)
	_strip_title(main,"01","Все выпуски","%d в карьере"%events.size(),BLUE)
	var filters := _h(main,8)
	for i in range(FILTER_KEYS.size()):
		_btn(filters,FILTER_LABELS[i],_filter_status.bind(FILTER_KEYS[i]),"Filter_"+FILTER_KEYS[i],status_filter==FILTER_KEYS[i],BLUE,43,17)
	_fill(filters)
	var tiers := OptionButton.new()
	tiers.name = "TierFilter"
	tiers.add_theme_font_size_override("font_size",19)
	for item in ["Все уровни","Любители","T3","T2","T1"]:
		tiers.add_item(item)
	var tier_keys := ["all","AM","T3","T2","T1"]
	tiers.select(tier_keys.find(selected_tier))
	tiers.item_selected.connect(func(i: int):
		selected_tier = tier_keys[i]
		_remember()
		_fill_catalog_rows()
	)
	filters.add_child(tiers)
	tiers.custom_minimum_size = Vector2(157,43)
	var search := LineEdit.new()
	search.name = "TournamentSearch"
	search.placeholder_text = "Поиск турнира, команды или выпуска"
	search.text = query
	search.clear_button_enabled = true
	search.custom_minimum_size.y = 49
	search.add_theme_font_size_override("font_size",21)
	search.add_theme_color_override("font_color",INK)
	search.add_theme_color_override("font_placeholder_color",MUTED)
	search.add_theme_stylebox_override("normal",_style(INSET,EDGE,10,14))
	search.add_theme_stylebox_override("focus",_style(INSET,BLUE,10,14))
	search.text_changed.connect(func(q: String):
		query = q
		_remember()
		_fill_catalog_rows()
	)
	main.add_child(search)
	catalog_results = _v(main,10)
	_fill_catalog_rows()
	var e := _event(current_id)
	_strip_title(panel,"ДЕТАЛИ","Выбранный выпуск","",_tier(e))
	var top := _h(panel,9)
	_tier_pill(top,e)
	_status(top,e.state)
	_fill(top)
	_lbl(top,str(e.edition),18,MUTED)
	_lbl(panel,str(e.name),49,INK,true,true)
	_para(panel,str(e.format),21,MUTED)
	_line(panel)
	var stats := _h(panel,23)
	var prize := _prize(stats,e,true)
	_wide(prize)
	var dates := _datum(stats,"КОГДА",str(e.dates))
	_wide(dates)
	_datum(stats,"СОСТАВ",_n_team(e))
	_strip_title(panel,"СОСТАВ","Участники","",_tier(e))
	_participants(panel,e)
	var m := _preferred_match(e)
	var next := _block(panel,INSET,_tier(e).lerp(EDGE,0.65),15,12,8)
	if m.is_empty():
		_para(next,"Серии ещё не опубликованы.",20,MUTED)
	else:
		_strip_title(next,str(m.format),str(m.stage),str(m.date)+" · "+str(m.time),_tier(e))
		_series_score(next,m,false)
	var actions := _h(panel,10)
	var b := _btn(actions,"Расписание и сетка  ›",_set_page.bind(1),"OpenSchedule",true,_tier(e))
	_wide(b,1.35)
	_wide(_btn(actions,"Результаты",_set_page.bind(2),"OpenResults"))

func _filter_status(f: String) -> void:
	status_filter = f
	_remember()
	restore_focus = "Filter_"+f
	_render()

func _match_query(e: Dictionary) -> bool:
	var q := query.strip_edges().to_lower()
	if q.is_empty():
		return true
	var bag: String = "%s %s %s" % [e.name,e.edition,e.tier]
	for id in e.teams:
		bag += " "+_team_label(str(id))
	return q in bag.to_lower()

func _fill_catalog_rows() -> void:
	if not is_instance_valid(catalog_results):
		return
	for n in catalog_results.get_children():
		catalog_results.remove_child(n)
		n.queue_free()
	var shown := 0
	var matched := 0
	for state in ["live","next","done"]:
		var group: Array[Dictionary] = []
		for e in events:
			var own_state: String = "done" if e.origin=="archive" else ("live" if e.state in ["live","playing"] else "next")
			if own_state == state and status_filter in ["all",state] and (selected_tier == "all" or e.tier == selected_tier) and _match_query(e):
				group.append(e)
		if group.is_empty():
			continue
		matched+=group.size()
		var title: String = {"live":"Сейчас","next":"Дальше","done":"Архив"}[state]
		var band := _h(catalog_results,8)
		_lbl(band,title,21,MINT if state == "live" else MUTED,true)
		_fill(band)
		_lbl(band,str(group.size()),18,MUTED)
		if state=="next":
			group.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.start)>0 and (int(b.start)<=0 or int(a.start)<int(b.start)))
		for e in group:
			if shown>=catalog_limit: break
			_compact_event(catalog_results,e,e.id == current_id)
			shown += 1
	if shown<matched:
		_btn(catalog_results,"Показать ещё · %d"%[matched-shown],func():
			catalog_limit+=12
			_fill_catalog_rows()
		,"TournamentCatalogMore",false,BLUE,43,17)
	if shown == 0:
		var b := _block(catalog_results,INSET,EDGE,22,25)
		_lbl(b,"Ничего не найдено",25,INK,true)
		_para(b,"Попробуйте убрать фильтр, ввести другой клуб или короткое название кубка.",20,MUTED)
		_btn(b,"Сбросить фильтры",func():
			query = ""
			status_filter = "all"
			selected_tier = "all"
			_remember()
			_render()
		,"ResetFilters")

func _feature() -> void:
	_page_title(body,"Главное на сцене","Один главный сюжет, затем ближайшие турниры и последний итог.","HLTV  /  ТУРНИРЫ  /  ВИТРИНА")
	var lead := _lead_event()
	var m := _preferred_match(lead)
	var hero := _h(body,16)
	var big := _panel(hero,Color("#182a40"),Color("#536793"))
	_wide(big,2.4)
	var stack := Control.new()
	stack.custom_minimum_size.y = 420
	big.add_child(stack)
	var maps: Array = m.get("maps",[])
	var has_map := not maps.is_empty()
	var image := _cover(stack,str(maps.back().name) if has_map else "Nuke",0,0.49)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := TextureRect.new()
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#101a30"),Color("#17263be6"),Color("#18233730")])
	gradient.offsets = PackedFloat32Array([0.0,0.47,1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0,0.5)
	texture.fill_to = Vector2(1,0.5)
	layer.texture = texture
	stack.add_child(layer)
	var margins := _m(stack,33,24)
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var h := _v(margins,7)
	var tags := _h(h,11)
	_chip(tags,"ГЛАВНЫЙ МАТЧ" if not m.is_empty() else "НА СЦЕНЕ",LILAC,18,true)
	_status(tags,str(m.get("status",lead.state)))
	_fill(tags)
	if not m.is_empty(): _chip(tags,(str(m.stage)+"  •  "+str(m.format)).to_upper(),SECOND,16)
	_lbl(h,str(lead.name),65,INK,true,true)
	_lbl(h,str(m.get("stage",lead.phase))+" · "+str(lead.edition),26,SECOND,true,true)
	if not m.is_empty():
		_series_score(h,m,true)
	if has_map:
		var back: Dictionary=maps.back()
		_lbl(h,"%s  •  %s:%s"%[str(back.name).to_upper(),back.a,back.b],21,MINT,true)
	else:
		_lbl(h,str(lead.dates),21,MINT,true)
	_spacer(h,5)
	var action := _h(h,12)
	_btn(action,"Открыть серию  ›" if not m.is_empty() else "Открыть выпуск  ›",_open_series.bind(lead,m,"FeatureLive"),"FeatureLive",true,MINT,53,21)
	_btn(action,"Вся сетка",_select_event.bind(str(lead.id),1),"FeatureBracket",false,LILAC,53,21)
	_fill(action)
	var side := _block(hero,Color("#1b2b3f"),Color("#3c5774"),24,20,11)
	_wide(side.get_parent().get_parent(),1.0)
	_archive_card(side,_latest_archive(),"FeatureArchive",false)
	_strip_title(body,"ЛЕНТА","Следующие события",F.month(today)+" · игровая карьера")
	var next := _h(body,14)
	for upcoming in _upcoming(str(lead.id),3):
		var card := _block(next,SURFACE,EDGE,22,17,7)
		_wide(card.get_parent().get_parent())
		var hp := _h(card,9)
		_tier_pill(hp,upcoming)
		_fill(hp)
		_lbl(hp,str(upcoming.dates),17,MUTED,true,true)
		_lbl(card,str(upcoming.name),31,INK,true,true)
		_lbl(card,str(upcoming.prize)+"   ·   "+_n_team(upcoming),19,_tier(upcoming),true,true)
		_btn(card,"Расписание  ›",_select_event.bind(str(upcoming.id),1),"FeatureNext_"+str(upcoming.id),false,_tier(upcoming),42,18)
	if next.get_child_count()==0: _para(next,"Новые даты ещё не объявлены.",21,MUTED)

func _lead_event() -> Dictionary:
	for state in ["live","playing","next","done"]:
		for e in events:
			if e.state==state and not _all_series(e).is_empty(): return e
	return _event(current_id)

func _latest_archive() -> Dictionary:
	var archived: Dictionary={}
	for e in events:
		if e.origin=="archive" and (archived.is_empty() or int(e.end)>int(archived.end)):
			archived=e
	return archived

func _upcoming(exclude: String="", limit: int=3) -> Array[Dictionary]:
	var selected: Array[Dictionary]=[]
	var seen: Dictionary={}
	for e in events:
		if e.id==exclude or e.state not in ["next","tbd"] or seen.has(e.tier): continue
		seen[e.tier]=true
		selected.append(e)
	selected.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var aa:=int(a.start)
		var bb:=int(b.start)
		return aa>0 and (bb<=0 or aa<bb)
	)
	return selected.slice(0,limit)

func _archive_card(p: Node, e: Dictionary, key: String, compact: bool) -> void:
	_strip_title(p,"АРХИВ","Последний чемпион" if compact else "Последний итог","",GOLD)
	if e.is_empty():
		_para(p,"Завершённых выпусков пока нет.",20,MUTED)
		return
	if compact:
		_team_row(p,str(e.champion),true)
	else:
		_icon(p,_optional_icon(TROPHY_PATH),51)
		_lbl(p,_team_label(str(e.champion)) if not str(e.champion).is_empty() else "Чемпион не сохранён",41,INK,true,true)
	_lbl(p,str(e.name)+" · "+str(e.edition),22,SECOND,true,true)
	var mvp:=str(e.get("mvp","")).strip_edges()
	if not mvp.is_empty():
		_line(p)
		_datum(p,"MVP ВЫПУСКА",mvp,GOLD)
	_btn(p,"Финал и карты  ›" if not compact else "Открыть архив  ›",_select_event.bind(str(e.id),2),key,false,GOLD,46,19)

func _for_date(day: int) -> Array:
	var result := []
	for e in events:
		for m in _all_series(e):
			if int(m.day)==day: result.append({"event":e,"match":m})
	return result

func _set_day(day: int) -> void:
	selected_day = day
	_remember()
	restore_focus = "TournamentDate_%d"%day
	_render()

func _move_week(offset: int) -> void:
	var target:=clampi(week_offset+offset,-13,13)
	week_offset=target
	_set_day(maxi(1,today+target*7))

func _calendar() -> void:
	_page_title(body,"Календарь турниров","По дням карьеры: ближайшие матчи, время старта и этап.","HLTV  /  ТУРНИРЫ  /  "+F.month(selected_day).to_upper(),MINT)
	var days := _block(body,Color("#172b3b"),Color("#385967"),20,16,10)
	var cap := _h(days,10)
	var first:=maxi(1,today+week_offset*7)
	_lbl(cap,F.month(selected_day),30,INK,true)
	_fill(cap)
	_btn(cap,"‹",_move_week.bind(-1),"TournamentWeekPrevious",false,MINT,40,20).disabled=first<=1 or week_offset<=-13
	_chip(cap,"НЕДЕЛЯ  "+Dates.date_text(first).left(5)+" – "+Dates.date_text(first+6).left(5),MINT,17)
	_btn(cap,"›",_move_week.bind(1),"TournamentWeekNext",false,MINT,40,20).disabled=week_offset>=13
	var rail := _h(days,9)
	for i in range(7):
		var key:=first+i
		var rows := _for_date(key)
		var card := _block(rail,Color("#203749") if key == selected_day else INSET,MINT.lerp(EDGE,0.43) if key == selected_day else EDGE,12,9,3)
		_wide(card.get_parent().get_parent())
		var top := _h(card,8)
		_lbl(top,Dates.weekday_text(key).to_upper(),17,MINT if key == selected_day else MUTED,true)
		_fill(top)
		if key==today: _chip(top,"СЕГОДНЯ",MINT,13,true)
		_wide(_btn(card,Dates.date_text(key).left(2),_set_day.bind(key),"TournamentDate_%d"%key,key==selected_day,MINT,47,26))
		_lbl(card,"Без серий" if rows.is_empty() else ("%d в сетке" % rows.size()),17,MUTED,true,true)
	var lane := _h(body,16)
	var stream := _block(lane,SURFACE,EDGE,20,16,11)
	_wide(stream.get_parent().get_parent(),1.72)
	var rows := _for_date(selected_day)
	_strip_title(stream,"ДАТА",Dates.date_text(selected_day).left(5)+" · Расписание",str(rows.size())+" серий",MINT)
	if rows.is_empty():
		var plac := _block(stream,INSET,EDGE,22,30,9)
		_lbl(plac,"На этот день серий нет",29,INK,true)
		_para(plac,"Здесь появятся встречи, когда откроется очередной выпуск. Предстоящие кубки видны справа.",21,MUTED)
	for wrapper in rows:
		var e: Dictionary = wrapper.event
		var m: Dictionary = wrapper.match
		var card := _block(stream,Color("#1c3041") if m.status=="live" else INSET, MINT.lerp(EDGE,0.35) if m.status=="live" else EDGE,14,12,8)
		var top := _h(card,10)
		_tier_pill(top,e)
		_wide(_lbl(top,str(e.name),23,INK,true,true))
		_lbl(top,str(m.stage)+"  ·  "+str(m.format),17,MUTED,true,true)
		_status(top,str(m.status))
		var line := _h(card,15)
		_datum(line,"ВРЕМЯ",str(m.time))
		var center := _v(line,3)
		_wide(center)
		_series_score(center,m,false)
		var focus:= "DateMatch_"+str(m.id)
		_btn(line,"Серия  ›",_open_series.bind(e,m,focus),focus,m.status=="live",MINT,49,18)
	var aside := _block(lane,Color("#192b3a"),EDGE,20,16,12)
	_wide(aside.get_parent().get_parent(),1.0)
	_strip_title(aside,"ДАЛЬШЕ","Скоро на сцене","",MINT)
	for e in _upcoming():
		var card := _block(aside,INSET,EDGE,14,11,5)
		var top := _h(card,8)
		_tier_pill(top,e)
		_wide(_lbl(top,str(e.dates),19,SECOND,true,true))
		_lbl(top,str(e.prize),18,_tier(e),true,true)
		_lbl(card,str(e.name),27,INK,true,true)
		_btn(card,"Матчи и составы",_select_event.bind(str(e.id),1),"Calendar_"+str(e.id),false,_tier(e),39,17)
	if _upcoming().is_empty(): _para(aside,"Новые даты ещё не объявлены.",20,MUTED)
	_line(aside)
	var archive := _latest_archive()
	if not archive.is_empty(): _btn(aside,"Архив прошедших серий  ›",_select_event.bind(str(archive.id),2),"CalendarArchive",false,GOLD,40,18)

func _open_series(e: Dictionary, m: Dictionary, focus: String) -> void:
	current_id=str(e.id)
	current_match=str(m.get("id",""))
	_remember()
	route.call("series",e,m,focus)

func _bracket_home() -> void:
	_event_strip(body)
	var e := _event(current_id)
	var chosen:=_match(e)
	var maps:Array=chosen.get("maps",[])
	var banner:=Portal.hero_body(body,str(maps.front().name) if not maps.is_empty() else "Nuke",24)
	var top:=_h(banner,28)
	var cup:=Kit.icon(top,"cup",0,0,84,GOLD)
	cup.custom_minimum_size=Vector2(84,84)
	cup.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var info:=_v(top,8)
	_wide(info,1.8)
	var summary:=_h(info,14)
	_tier_pill(summary,e)
	_lbl(summary,str(e.edition)+"    ·    "+str(e.dates),21,SECOND,true)
	_lbl(info,str(e.name),46,INK,true,true)
	_datum(top,"Призовой фонд",str(e.prize),GOLD)
	_datum(top,"Участники",_n_team(e),INK)
	_fill(top)
	var final:=_filtered_stage(e,"Финал")
	if not final.is_empty():
		var jump:=_btn(top,"Открыть финал  ↗",_open_series.bind(e,final[0],"BracketFinal"),"BracketFinal",false,BLUE,68,24)
		jump.custom_minimum_size.x=293
		jump.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		jump.add_theme_stylebox_override("normal",_style(INK,INK,10,16))
		jump.add_theme_color_override("font_color",BG)
	var b := _v(body,14)
	_bracket(b,e)
	var a := _h(b,10)
	_btn(a,"Матчи и квалификация  ›",func():
		_set_page(1)
	,"BracketSchedule",false,BLUE,44,19)
	_btn(a,"Итоги выпуска",_set_page.bind(2),"BracketResults",false,GOLD,44,19)
	_fill(a)
	_lbl(a,"Выберите серию, чтобы увидеть карты и счёт.",19,MUTED)

func _tiers() -> void:
	_page_title(body,"Дивизионы","Четыре уровня на одном экране. Выберите выпуск и откройте его серию.","HLTV  /  ТУРНИРЫ  /  ЛИГА",GOLD)
	var region:=GridContainer.new()
	region.columns=4 if Interface.workspace_size(ui).x>=1420.0 else 2
	region.add_theme_constant_override("h_separation",14)
	region.add_theme_constant_override("v_separation",14)
	body.add_child(region)
	var rank := 0
	var current := _event(current_id)
	for tier in ["AM","T3","T2","T1"]:
		var shortlist:=events.filter(func(e: Dictionary) -> bool: return e.tier==tier and e.origin!="archive")
		if shortlist.is_empty(): continue
		var e: Dictionary=shortlist[0]
		var id:=str(e.id)
		rank += 1
		var cc := _tier(e)
		var col := _block(region,cc.lerp(SURFACE,0.92),cc.lerp(EDGE,0.4) if id==current.id else EDGE,19,16,9)
		_wide(col.get_parent().get_parent())
		var top := _h(col,9)
		_tier_pill(top,e)
		_fill(top)
		_lbl(top,"0%d / 04"%rank,17,MUTED,true)
		_lbl(col,str(F.TIER_INFO[e.tier][1]),26,INK,true,true)
		_line(col,cc.lerp(EDGE,0.58))
		var state := _h(col,7)
		_status(state,e.state)
		_lbl(col,str(e.name),32,INK,true,true)
		_lbl(col,str(e.dates),20,SECOND,true,true)
		_lbl(col,str(e.prize),33,cc,true,true)
		_lbl(col,_n_team(e)+"  ·  "+str(e.edition),17,MUTED,true,true)
		var strip := _h(col,7)
		if e.teams.is_empty():
			_lbl(strip,"Участники уточняются",19,MUTED)
		else:
			var shown:=mini(4,e.teams.size())
			for i in range(shown):
				var tag:=str(e.teams[i])
				var box := _panel(strip,INSET,EDGE,8)
				if tag.begins_with("~"): _lbl(_m(box,5,5),_team_label(tag).left(2),17,SKY,true)
				else: _icon(_m(box,5,5),Art.logo(tag),27)
				box.tooltip_text=_team_label(tag)
			if e.teams.size()>shown: _lbl(strip,"+%d"%(e.teams.size()-shown),17,MUTED,true)
		_btn(col,"Выбранный выпуск" if id==current.id else "Выбрать выпуск  ›",_select_event.bind(id),"TournamentDivision_"+tier,id==current.id,cc,44,18)
	var dock := _h(body,16)
	var focus := _block(dock,Color("#1a293b"),_tier(current).lerp(EDGE,0.55),22,16,9)
	_wide(focus.get_parent().get_parent(),1.68)
	_strip_title(focus,"ВЫБРАНО",str(current.name),str(current.edition),_tier(current))
	_para(focus,str(current.format)+"  ·  "+str(current.notes),20,SECOND)
	var m:=_preferred_match(current)
	if not m.is_empty(): _series_score(focus,m,false)
	var a := _h(focus,10)
	_btn(a,"К сетке и расписанию  ›",_set_page.bind(1),"TierSchedule",true,_tier(current),43,19)
	_btn(a,"Итоги",_set_page.bind(2),"TierResults",false,GOLD,43,19)
	var recent := _block(dock,Color("#1c2a3c"),EDGE,18,16,8)
	_wide(recent.get_parent().get_parent())
	_archive_card(recent,_latest_archive(),"TierArchive",true)

func _series_score(p: Node,m: Dictionary,large: bool = false) -> HBoxContainer:
	var r := _h(p,11)
	_wide(_team_row(r,str(m.a),large),1.0)
	var score := _chip(r,"%s : %s"%[m.sa,m.sb],MINT if m.status=="live" else INK,24 if large else 20,m.status=="live")
	score.custom_minimum_size.x = 94 if large else 71
	_wide(_team_row(r,str(m.b),large),1.0)
	return r

func _match_tile(p: Node,_e: Dictionary,m: Dictionary) -> Control:
	var active:bool=str(m.id)==current_match
	var id:=str(m.id)
	var title:="%s — %s   ·   %s   ·   %s %s   ·   %s"%[_team_label(m.a),_team_label(m.b),m.format,m.date,m.time,F.STATUS[m.status][0]]
	var tile:=Kit.btn(p,title,0,0,0,0,_select_match.bind(id),Kit.SELECTED if active else SURFACE,BLUE if active else EDGE,14)
	tile.name=("Game_"+id).validate_node_name()
	tile.custom_minimum_size.y=163
	var single:bool=m.status=="done" and m.format=="BO1" and m.maps.size()==1
	for i in 2:
		var team:=str(m.a if i==0 else m.b)
		var points:=str(m.sa if i==0 else m.sb)
		if single: points=str(m.maps[0].a if i==0 else m.maps[0].b)
		var won:bool=m.status=="done" and str(m.sa).is_valid_int() and str(m.sb).is_valid_int() and (int(m.sa)>int(m.sb) if i==0 else int(m.sb)>int(m.sa))
		var y:=81*i
		if won:
			var band:=Kit.block(tile,2,y+2,1,79,Color(MINT,0.055))
			band.anchor_right=1
			band.offset_right=-2
			Kit.block(tile,2,y+4,5,74,MINT)
		if team.is_empty() or team.begins_with("~"):
			Kit.txt(tile,_team_label(team).left(2),22,y,48,81,21,SKY,true,Kit.MID)
		else:
			Kit.pic(tile,Kit.crest(team,Art.logo(team)),22,y+17,47,47)
		var label:=Kit.txt(tile,_team_label(team),87,y,1,81,25,INK,true)
		label.anchor_right=1
		label.offset_right=-99
		var number:=Kit.txt(tile,points,0,y,72,81,30,MINT if won else INK,true,Kit.END)
		number.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT,Control.PRESET_MODE_KEEP_SIZE)
		number.position=Vector2(tile.size.x-98,y)
	var rule:=Kit.block(tile,1,81,1,1,EDGE)
	rule.anchor_right=1
	rule.offset_right=-1
	if m.status in ["live","technical","unconfirmed"]:
		var status:=Kit.txt(tile,F.STATUS[m.status][0],0,62,178,38,16,MINT if m.status=="live" else GOLD,true,Kit.MID)
		status.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	return tile

class BracketLinks:
	extends Control
	var pairings: int = 2
	var shade: Color = Color("#6284a9")
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.x = 71
		resized.connect(queue_redraw)
	func _draw() -> void:
		var sc := size.y / float(maxi(1,pairings*2))
		var mid := size.x * 0.52
		for i in range(pairings):
			var top := (2.0*i+0.50)*sc
			var bottom := (2.0*i+1.50)*sc
			var center := (top+bottom)*0.5
			draw_line(Vector2(0,top),Vector2(mid,top),shade,2.0,true)
			draw_line(Vector2(0,bottom),Vector2(mid,bottom),shade,2.0,true)
			draw_line(Vector2(mid,top),Vector2(mid,bottom),shade,2.0,true)
			draw_line(Vector2(mid,center),Vector2(size.x,center),shade,2.0,true)
			draw_circle(Vector2(mid,center),3.0,shade,true,-1.0,true)

func _filtered_stage(e: Dictionary,stage: String) -> Array:
	var result := []
	for m in e.series:
		if m.stage == stage:
			result.append(m)
	return result

func _vertical_stretch(parent: Node, weight: float = 1.0) -> void:
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.size_flags_stretch_ratio = weight
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fill)

func _round_header(p: Node,label: String,sub: String,case_color: Color) -> void:
	var r := _h(p,9)
	_lbl(r,label,29,INK,true)
	_fill(r)
	_chip(r,sub,case_color,16)

func _bracket(p: Node,e: Dictionary) -> void:
	var qf := _filtered_stage(e,"1/4 финала")
	var sf := _filtered_stage(e,"Полуфинал")
	var fin := _filtered_stage(e,"Финал")
	var table := _v(p,26)
	var heads := _h(table,0)
	var body_row := _h(table,0)
	if not qf.is_empty():
		var hh := _h(heads,0)
		_wide(hh)
		_round_header(hh,"1/4 финала",str(qf[0].date)+"   ·   "+str(qf[0].format),SKY)
		var head_gap := Control.new()
		head_gap.custom_minimum_size.x = 71
		heads.add_child(head_gap)
		var qc := _v(body_row,32)
		_wide(qc)
		for m in qf:
			_match_tile(qc,e,m)
		var qlinks := BracketLinks.new()
		qlinks.shade = BLUE.lerp(EDGE,0.60)
		body_row.add_child(qlinks)
	if not sf.is_empty():
		var hh := _h(heads,0)
		_wide(hh)
		_round_header(hh,"Полуфиналы",str(sf[0].date)+"   ·   "+str(sf[0].format),SKY)
		var head_gap := Control.new()
		head_gap.custom_minimum_size.x = 71
		heads.add_child(head_gap)
		var semi := _v(body_row,12)
		_wide(semi)
		if not qf.is_empty():
			_vertical_stretch(semi)
		for i in range(sf.size()):
			if i > 0 and not qf.is_empty():
				_vertical_stretch(semi,2.0)
			_match_tile(semi,e,sf[i])
		if not qf.is_empty():
			_vertical_stretch(semi)
		var slinks := BracketLinks.new()
		slinks.pairings = 1
		slinks.shade = BLUE.lerp(EDGE,0.60)
		body_row.add_child(slinks)
	var fh := _h(heads,0)
	_wide(fh,1.75)
	_round_header(fh,"Финал",str(fin[0].date)+"   ·   "+str(fin[0].format) if not fin.is_empty() else "—",GOLD)
	var finals := _v(body_row,8)
	_wide(finals,1.75)
	var selected:=_match(e)
	for m in fin:
		if m.id!=selected.get("id",""): _match_tile(finals,e,m)
	if fin.is_empty():
		_para(finals,"Финальная серия не опубликована.",20,MUTED)
	if qf.is_empty() and sf.is_empty() and not e.qualifiers.is_empty():
		var groups := _block(p,SURFACE,EDGE,13,9,7)
		_strip_title(groups,"ДО ФИНАЛА","Групповой этап","",_tier(e))
		for game in e.qualifiers: _match_tile(groups,e,game)
	var detail:=_v(finals if not sf.is_empty() else p,10)
	detail.name="BracketDetail"
	_selected_series(detail,e,selected)

func _selected_series(p: Node,e: Dictionary,m: Dictionary) -> void:
	if m.is_empty():
		_para(p,"Серии ещё не опубликованы.",20,MUTED)
		return
	var maps:Array=m.maps
	var banner:=Portal.hero_body(p,str(maps.back().name) if not maps.is_empty() else "Ancient",24)
	var line:=_h(banner,15)
	line.custom_minimum_size.y=298 if m.stage=="Финал" else 156
	for i in 3:
		var side:=_v(line,12)
		_wide(side)
		side.alignment=BoxContainer.ALIGNMENT_CENTER
		if i==1:
			var score:=_lbl(side,"%s : %s"%[m.sa,m.sb],76,INK,true)
			score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			_lbl(side,str(m.format)+"   ·   "+str(m.stage),20,SECOND,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			_lbl(side,F.STATUS[m.status][0],17,MINT if m.status=="done" else SKY,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			continue
		var tag:=str(m.a if i==0 else m.b)
		if not tag.is_empty() and not tag.begins_with("~"):
			var crest:=_icon(side,Kit.crest(tag,Art.logo(tag)),128 if m.stage=="Финал" else 86)
			crest.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		_lbl(side,_team_label(tag),28,INK,true,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for i in maps.size():
		var map:Dictionary=maps[i]
		var key:="StudioMap_"+str(m.id)+"_"+str(i)
		var b:=_btn(p,"",route.bind("map",e,{"series":m,"map":map},key),key,false,BLUE,102,26)
		b.accessibility_name="Карта %d   %s   %s : %s"%[i+1,map.name,map.a,map.b]
		Kit.txt(b,"Карта %d"%(i+1),148,10,205,36,20,MUTED)
		Kit.txt(b,str(map.name),148,44,261,40,28,INK,true)
		var scores:=[str(map.a),":",str(map.b),"›"]
		var winner:=0 if int(map.a)>int(map.b) else 2
		for j in 4:
			var number:=Kit.txt(b,scores[j],0,0,55,102,31,MINT if j==winner else (INK if j in [0,2] else MUTED),true,Kit.MID)
			number.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT,Control.PRESET_MODE_KEEP_SIZE)
			number.position=Vector2(b.size.x-237+55*j,0)
		b.icon=Art.map_art(str(map.name))
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",112)
		b.add_theme_constant_override("h_separation",24)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.disabled=m.status!="done" or e.tier=="AM"
		b.tooltip_text="Открыть протокол карты" if not b.disabled else "Подтверждённый протокол пока недоступен."
	if maps.is_empty():
		_para(p,"Карты и счёт появятся после завершения карты." if m.status!="done" else "Карты этой серии не сохранены.",20,MUTED)
	var series:=_btn(p,"Отчёт серии  ›",_open_series.bind(e,m,"StudioSeries"),"StudioSeries",false,BLUE,55,21)
	series.tooltip_text="%s · %s %s"%[m.stage,m.date,m.time]
	if str(m.stage)=="Финал" and not str(e.champion).is_empty():
		_lbl(p,"Победитель   ·   "+_team_label(e.champion),21,GOLD,true)
