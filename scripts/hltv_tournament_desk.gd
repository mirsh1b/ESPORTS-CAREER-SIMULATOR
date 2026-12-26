extends RefCounted

# Editorial palette for the HLTV event desk, independent of global UI scale.
const Sheet = preload("res://scripts/hltv_fixture_view.gd")
const Dates = preload("res://scripts/career_calendar.gd")
const Kit = preload("res://scripts/hltv_teams/kit.gd")
const BOARD := Kit.BG
const PANEL := Kit.CARD
const DARK := Kit.DARK
const LINE := Kit.LINE
const BLUE := Kit.SKY
const SILVER := Kit.MUTED
const GOLD := Kit.GOLD
const INK := Kit.WHITE
const LIVE := Kit.GREEN
const AMBER := Color("#f4b783")

static func stack(parent: Control, gap: int=9) -> VBoxContainer:
	return Sheet.column(parent,gap)

static func card(parent: Control, tint: Color=LINE, fill: Color=PANEL, pad: int=12, ruler: bool=false) -> VBoxContainer:
	var node:=PanelContainer.new()
	node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var style:=Sheet.skin(fill,LINE.lerp(tint,0.42),pad,pad)
	style.set_corner_radius_all(12)
	if ruler:
		style.border_width_left=3
		style.border_color=LINE.lerp(tint,0.75)
	node.add_theme_stylebox_override("panel",style)
	parent.add_child(node)
	return stack(node,7)

static func rule(parent: Control, tint: Color=LINE) -> void:
	var line:=ColorRect.new()
	line.color=tint
	line.custom_minimum_size.y=1
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

static func copy(ui,parent: Control,title: String,px: int=15,tint: Color=INK,heavy: bool=false) -> Label:
	var item: Label=ui._label(title,px,tint,heavy)
	item.add_theme_font_override("font",Kit.BOLD if heavy else Kit.REG)
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",tint)
	item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

static func title(ui,parent: Control,mark: String,value: String,detail: String="",tint: Color=BLUE) -> VBoxContainer:
	var body:=stack(parent,2)
	copy(ui,body,mark,13,tint,true)
	copy(ui,body,value,24,INK,true)
	if not detail.is_empty(): copy(ui,body,detail,15,SILVER)
	return body

static func section(ui,parent: Control,mark: String,value: String,detail: String="",tint: Color=BLUE) -> void:
	var area:=stack(parent,4)
	var line:=Sheet.flow(area,8)
	Sheet.chip(ui,line,mark,tint)
	Sheet.cell(ui,line,value,0,INK,true,HORIZONTAL_ALIGNMENT_LEFT,19)
	if not detail.is_empty(): copy(ui,area,detail,15,SILVER)
	rule(area,LINE.lerp(tint,0.40))

static func action(ui,parent: Control,caption: String,go: Callable,tint: Color=BLUE,main: bool=false) -> Button:
	var b:=Sheet.action(ui,parent,caption,go,tint,0,main)
	b.add_theme_font_override("font",Kit.BOLD)
	b.custom_minimum_size.y=44
	b.add_theme_font_size_override("font_size",17)
	b.add_theme_color_override("font_color",Kit.BG if main else Kit.INK)
	b.add_theme_color_override("font_focus_color",Kit.WHITE)
	b.add_theme_color_override("font_hover_color",Kit.WHITE)
	b.add_theme_color_override("font_pressed_color",Kit.WHITE)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal",Sheet.skin(Kit.SKY if main else Kit.HIGH,Kit.SKY if main else LINE,15,7))
	b.add_theme_stylebox_override("hover",Sheet.skin(Kit.HIGH,tint,12,6))
	for state in ["normal","hover","pressed"]:
		var shape:=b.get_theme_stylebox(state) as StyleBoxFlat
		if shape:shape.set_corner_radius_all(9)
	b.tooltip_text=caption
	return b

static func date(day: int) -> String:
	return Dates.date_text(day) if day>0 else "—"

static func span(first: int,last: int) -> String:
	if first<=0: return "Даты не сохранены"
	if first==last: return date(first)
	var begin:=date(first)
	var end:=date(last)
	return (begin.left(5) if begin.right(4)==end.right(4) else begin)+" – "+end

static func date_chip(ui,parent: Control,day: int,caption: String,tint: Color=BLUE) -> void:
	if day>0: Sheet.chip(ui,parent,date(day)+"  ·  "+caption,tint)

static func pairs(ui,parent: Control,items: Array) -> void:
	# A strip, not a min-width table: headings wrap with their numbers.
	var flow:=Sheet.flow(parent,9)
	for spec in items:
		var col:=card(flow,LINE,DARK,7)
		col.custom_minimum_size.x=125
		Sheet.cell(ui,col,str(spec[0]),0,SILVER,true,HORIZONTAL_ALIGNMENT_LEFT,13)
		Sheet.cell(ui,col,str(spec[1]),0,spec[2],true,HORIZONTAL_ALIGNMENT_LEFT,17)
