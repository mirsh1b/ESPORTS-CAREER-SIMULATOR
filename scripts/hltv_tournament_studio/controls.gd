extends VBoxContainer
## Native tournament overview, backed by an immutable projection of career records.
const A=preload("res://scripts/hltv_overview.gd")
const Sheet = preload("res://scripts/hltv_fixture_view.gd")
const F = preload("res://scripts/hltv_tournament_studio_model.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Dates = preload("res://scripts/career_calendar.gd")
const Interface = preload("res://scripts/interface_ui.gd")
const Kit = preload("res://scripts/hltv_teams/kit.gd")
const REG = Kit.REG
const BOLD = Kit.BOLD
const TROPHY_PATH := "res://assets/aim/monthly_trophy.svg"
const BG := Kit.BG
const BAR := Kit.DARK
const SURFACE := Kit.CARD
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
const MODES := ["Каталог","Главное","Календарь","Сетка","Дивизионы"]
const PAGES := ["Обзор","Расписание","Итоги"]
var events: Array[Dictionary]
var variant := 1
var today := 1
var route: Callable
var mode_changed: Callable
var ui: Control
var current_id := ""
var current_match := ""
var selected_day := 1
var status_filter := "all"
var selected_tier := "all"
var query := ""
var body: VBoxContainer
var restore_focus := ""

func _color(s: String) -> Color:
	return Color.html(s)

func _tier(e: Dictionary) -> Color:
	return _color(F.TIER_INFO[e.tier][2])

func _n_team(e: Dictionary) -> String:
	var n: int = e.teams.filter(func(tag: String) -> bool: return not tag.is_empty()).size()
	if n==0: return "Мест в сетке · %d"%int(e.get("slots",8))
	return "%d команд%s"%[n,"а" if n==1 else ("ы" if n in [2,3,4] else "")]

func money(e: Dictionary) -> String:
	return "$"+Kit.grouped(int(e.amount)) if int(e.get("amount",0))>0 else "—"

func split(p: Control,cutoff: int,gap: int=14) -> BoxContainer:
	var node:=BoxContainer.new()
	node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	node.add_theme_constant_override("separation",gap)
	node.vertical=Interface.workspace_size(ui).x<cutoff
	p.add_child(node)
	node.resized.connect(func():
		if node.size.x>0: node.vertical=node.size.x<cutoff)
	return node

func pass_clicks(node: Control) -> void:
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control: pass_clicks(child)

func primary(b: Button) -> void:
	b.add_theme_stylebox_override("normal",_style(Kit.SKY,Kit.SKY,7,14))
	b.add_theme_stylebox_override("hover",_style(Color("#b6deff"),Kit.SKY,7,14))
	b.add_theme_stylebox_override("pressed",_style(Kit.BLUE,Kit.SKY,7,14))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,BG)
	b.add_theme_stylebox_override("focus",Kit.skin(Kit.CLEAR,Kit.WHITE,7,2))

const MONTH_NAMES := ["января","февраля","марта","апреля","мая","июня","июля","августа","сентября","октября","ноября","декабря"]

func event_date(day: int) -> String:
	if day <= 0: return "—"
	var parts := A.Dates.date(day)
	return "%d %s" % [parts.day, MONTH_NAMES[parts.month-1]]

func event_dates(e: Dictionary) -> String:
	if e.start <= 0: return "Даты уточняются"
	if e.end <= e.start: return event_date(e.start)
	var start := event_date(e.start)
	var finish := event_date(e.end)
	if start.get_slice(" ",1) == finish.get_slice(" ",1): start=start.get_slice(" ",0)
	return start+"–"+finish

func event_banner(p: Control,e: Dictionary,height: int) -> VBoxContainer:
	var frame:=_panel(p,SURFACE,EDGE,13)
	frame.custom_minimum_size.y=height
	frame.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image:=_icon(frame,A.photo(e),0)
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var shade:=GradientTexture2D.new()
	shade.gradient=Gradient.new()
	shade.gradient.colors=PackedColorArray([Color("#101e30fa"),Color("#111d2fcb"),Color("#16203538")])
	shade.gradient.offsets=PackedFloat32Array([0.0,0.42,1.0])
	shade.fill_to=Vector2.RIGHT
	_icon(frame,shade,0).stretch_mode=TextureRect.STRETCH_SCALE
	var body_copy:=_v(_m(frame,35,18),17)
	body_copy.alignment=BoxContainer.ALIGNMENT_CENTER
	return body_copy

func poster(p: Control,e: Dictionary) -> VBoxContainer:
	var frame:=_panel(p,SURFACE,EDGE,10)
	frame.clip_contents=true
	var art:=Control.new()
	frame.add_child(art)
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	A.picture(art,A.photo(e))
	var box:=_v(_m(frame,24,16),10)
	box.custom_minimum_size.y=158
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	return box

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
	s.set_corner_radius_all(mini(radius,13))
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
		n.mouse_filter=Control.MOUSE_FILTER_PASS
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
	var edge := base
	var pn := _panel(p,base,edge,9)
	var label := _lbl(_m(pn,9,3),s,pixel,color,true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return pn

func _status(p: Node, state: String) -> void:
	var d: Array = F.STATUS[state]
	_chip(p,("●  " if state == "live" else "") + str(d[0]),_color(str(d[1])),15,state == "live")

func _tier_pill(p: Node,e: Dictionary) -> void:
	_chip(p,str(F.TIER_INFO[e.tier][0]),_tier(e),15,true)

func _btn(p: Node, caption: String, action: Callable, key: String = "", on: bool = false, accent: Color = BLUE, height: int = 48, px: int = 20) -> Button:
	var n := Button.new()
	if not key.is_empty():
		n.name = key.validate_node_name()
	n.text = caption
	n.tooltip_text=caption
	n.accessibility_name=caption
	n.custom_minimum_size = Vector2(clampf(BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+34.0,45.0,418.0),height)
	n.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.add_theme_font_override("font",BOLD)
	n.add_theme_font_size_override("font_size",px)
	n.add_theme_color_override("font_color",accent if on else SECOND)
	n.add_theme_color_override("font_hover_color",INK)
	n.add_theme_color_override("font_pressed_color",accent)
	n.add_theme_color_override("font_focus_color",INK)
	n.add_theme_color_override("font_disabled_color",MUTED)
	n.add_theme_stylebox_override("normal",_style(Kit.SELECTED if on else Kit.HIGH,EDGE,10,12))
	n.add_theme_stylebox_override("hover",_style(accent.lerp(BAR,0.75),accent,8,10))
	n.add_theme_stylebox_override("pressed",_style(accent.lerp(INSET,0.69),accent,8,10))
	n.add_theme_stylebox_override("disabled",_style(INSET,EDGE,8,10))
	var foc := _style(Color(0,0,0,0),accent,8,10)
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
	var badge := _panel(row,Kit.CLEAR,Kit.CLEAR,0)
	badge.custom_minimum_size = Vector2(28,28) if not large else Vector2(44,44)
	if id.is_empty() or id.begins_with("~"):
		var marker := _lbl(badge,_team_label(id).left(2) if not id.is_empty() else "?",16,SKY,true)
		marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		var i := _icon(_m(badge,0,0),Kit.crest(id,Art.logo(id)),22 if not large else 34)
		i.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var label := _lbl(row,id if shortcut and not id.is_empty() else _team_label(id),21 if large else 17,INK,true,true)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wide(label)
	return row

func _strip_title(p: Node, tag: String, heading: String, note: String = "", accent: Color = BLUE) -> void:
	var r := Sheet.flow(p,10)
	_chip(r,tag,accent,14)
	_lbl(r,heading,23,INK,true)
	if not note.is_empty():
		_lbl(r,note,19,MUTED)
