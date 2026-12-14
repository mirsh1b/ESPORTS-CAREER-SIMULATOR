extends RefCounted

# Compact HLTV fixture primitives. Measurements are native UI units; no viewport
# scaling. A long name can yield space, a role, score or date can't wrap.
const INK := Color("#f0f6ff")
const DIM := Color("#b0c5d9")
const SKY := Color("#89caff")
const TEAL := Color("#73e6c1")
const GOLD := Color("#ffc477")
const ROSE := Color("#ff939d")
const VIOLET := Color("#c1abff")
const PAPER := Color("#162534")
const DEEP := Color("#101d2a")
const EDGE := Color("#30465a")

static func skin(fill: Color,edge: Color,x: int,y: int) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_top=y
	style.content_margin_bottom=y
	style.content_margin_left=x
	style.content_margin_right=x
	return style

static func column(parent: Control,gap: int=4) -> VBoxContainer:
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",gap)
	parent.add_child(body)
	return body

static func row(parent: Control,gap: int=6) -> HBoxContainer:
	var line:=HBoxContainer.new()
	line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_theme_constant_override("separation",gap)
	parent.add_child(line)
	return line

static func flow(parent: Control,gap: int=6) -> HFlowContainer:
	var line:=HFlowContainer.new()
	line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_theme_constant_override("h_separation",gap)
	line.add_theme_constant_override("v_separation",3)
	parent.add_child(line)
	return line

static func block(parent: Control,tint: Color=EDGE,fill: Color=PAPER,pad: int=7) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var style:=skin(fill,EDGE.lerp(tint,0.42),pad+2,pad)
	style.border_width_left=3 if tint!=EDGE else 1
	panel.add_theme_stylebox_override("panel",style)
	parent.add_child(panel)
	return column(panel)

static func band(parent: Control,fill: Color=DEEP,height: int=28) -> HBoxContainer:
	var panel:=PanelContainer.new()
	panel.custom_minimum_size.y=height
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",skin(fill,fill,5,1))
	parent.add_child(panel)
	return row(panel,5)

# The viewport is independent of the children's combined minimum. Using the
# window width would keep two columns inside the much narrower club sidebar.
static func viewport(parent: Control) -> ScrollContainer:
	var box:=ScrollContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	box.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	box.mouse_filter=Control.MOUSE_FILTER_PASS
	box.follow_focus=true
	box.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	parent.add_child(box)
	return box

static func _fit(box: ScrollContainer,grid_view: GridContainer,minimum: int,limit: int,gap: int) -> void:
	var count:=clampi(floori((box.size.x+gap)/float(minimum+gap)),1,limit)
	# Keep whole pairs together, without a lone fourth card or a broken bracket.
	if limit==4 and count==3: count=2
	if limit==3 and count==2: count=1
	if grid_view.columns!=count: grid_view.columns=count

static func grid(parent: Control,minimum: int,limit: int,gap: int=6) -> GridContainer:
	var box:=viewport(parent)
	var cards:=GridContainer.new()
	cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation",gap)
	cards.add_theme_constant_override("v_separation",gap)
	box.add_child(cards)
	box.resized.connect(_fit.bind(box,cards,minimum,limit,gap))
	_fit(box,cards,minimum,limit,gap)
	return cards

# Width: 0 = measured (short fixed text), -1 = elastic with full tooltip,
# positive = an aligned table column. Text is already localised or user data.
static func cell(ui,parent: Control,value: String,width: int=-1,tint: Color=INK,heavy: bool=false,align: HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT,px: int=14) -> Label:
	var item: Label=ui._label("",px,tint,heavy)
	item.text=value
	item.autowrap_mode=TextServer.AUTOWRAP_OFF
	item.max_lines_visible=1
	item.horizontal_alignment=align
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	item.add_theme_color_override("font_color",tint)
	item.add_theme_font_size_override("font_size",px)
	item.size_flags_horizontal=Control.SIZE_EXPAND_FILL if width<0 else Control.SIZE_FILL
	item.custom_minimum_size.x=maxi(0,width)
	if width!=0:
		item.clip_text=true
		item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		item.tooltip_text=value
		item.mouse_filter=Control.MOUSE_FILTER_PASS
	parent.add_child(item)
	return item

static func note(ui,parent: Control,value: String,tint: Color=DIM) -> Label:
	var item: Label=ui._label("",14,tint,false)
	item.text=value
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_color_override("font_color",tint)
	item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(item)
	return item

static func chip(ui,parent: Control,value: String,tint: Color,width: int=0) -> Label:
	var badge:=cell(ui,parent,value,width,tint,true,HORIZONTAL_ALIGNMENT_CENTER,13)
	badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("normal",skin(DEEP.lerp(tint,0.10),EDGE.lerp(tint,0.38),6,2))
	return badge

static func dress(button: Button,tint: Color=SKY,width: int=0,selected: bool=false) -> Button:
	button.autowrap_mode=TextServer.AUTOWRAP_OFF
	button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL if width<0 else Control.SIZE_FILL
	button.custom_minimum_size=Vector2(maxi(0,width),28)
	button.clip_text=width!=0
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS if width!=0 else TextServer.OVERRUN_NO_TRIMMING
	button.add_theme_font_size_override("font_size",14)
	button.add_theme_color_override("font_color",tint if selected else INK)
	button.add_theme_color_override("font_hover_color",INK)
	button.add_theme_color_override("font_pressed_color",tint)
	button.add_theme_color_override("font_hover_pressed_color",INK)
	button.add_theme_color_override("font_disabled_color",DIM)
	button.add_theme_stylebox_override("normal",skin(DEEP.lerp(tint,0.13) if selected else DEEP,tint if selected else EDGE,7,3))
	button.add_theme_stylebox_override("hover",skin(PAPER.lerp(tint,0.19),tint,7,3))
	button.add_theme_stylebox_override("pressed",skin(DEEP,tint,7,3))
	button.add_theme_stylebox_override("hover_pressed",skin(DEEP.lerp(tint,0.12),tint,7,3))
	button.add_theme_stylebox_override("disabled",skin(DEEP,EDGE,7,3))
	return button

static func action(ui,parent: Control,title: String,cb: Callable,tint: Color=SKY,width: int=0,selected: bool=false) -> Button:
	var button: Button=ui._button(title,cb,false)
	dress(button,tint,width,selected)
	parent.add_child(button)
	return button

static func locked(ui) -> bool:
	return ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting

static func stats_titles(ui,line: Control) -> void:
	cell(ui,line,"K / D / A",90,INK,true,HORIZONTAL_ALIGNMENT_CENTER)
	cell(ui,line,"HS",34,DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)
	cell(ui,line,"ADR",46,DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)
	cell(ui,line,"RTG",50,INK,true,HORIZONTAL_ALIGNMENT_RIGHT)

static func recorded(value: Variant) -> bool:
	return (value is int or value is float or (value is String and value.is_valid_float())) and is_finite(float(value))

static func stats_values(ui,line: Control,data: Dictionary,precise: bool=false) -> void:
	var kda:=PackedStringArray()
	for stat in ["kills","deaths","assists"]:
		kda.append(str(int(data[stat])) if recorded(data.get(stat)) else "—")
	var hs:=str(int(data["headshots"])) if recorded(data.get("headshots")) else "—"
	var rounds:=int(data["rounds"]) if recorded(data.get("rounds")) else 0
	var adr:="—"
	if recorded(data.get("damage")) and rounds>0:
		var value:=float(data["damage"])/float(rounds)
		adr="%.1f"%value if precise else str(roundi(value))
	var ranked:=recorded(data.get("rating"))
	var rating:=float(data["rating"]) if ranked else 0.0
	var ink:=TEAL if rating>=1.15 else (GOLD if rating>=0.95 else ROSE)
	cell(ui,line," / ".join(kda),90,INK,true,HORIZONTAL_ALIGNMENT_CENTER)
	cell(ui,line,hs,34,DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	var damage:=cell(ui,line,adr,46,DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	if adr!="—": damage.tooltip_text="Урон: %d  ·  Раундов: %d"%[int(data["damage"]),rounds]
	cell(ui,line,"%.2f"%rating if ranked else "—",50,ink if ranked else DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)
