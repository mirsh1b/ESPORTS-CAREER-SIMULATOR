extends RefCounted
## UI-only primitives for the approved FACEIT statistics sheets.
## Reference positions are physical pixels in the 1920×1080 concept, mapped
## once to the game's native logical 2133×1200 canvas; no scale preference writes.
const FONT = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const UI = preload("res://scripts/interface_ui.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const REF_WIDTH := 1667.0
const BG := Color("#111113")
const PANEL := Color("#181a1e")
const INNER := Color("#202227")
const EDGE := Color("#2d3036")
const LINE := Color("#25282e")
const TEXT := Color("#f3f4f6")
const MUTED := Color("#92959f")
const FAINT := Color("#6f747e")
const ORANGE := Color("#ff5900")
const WIN := Color("#30c97b")
const LOSS := Color("#e05a5e")

static func lp(px: float) -> float:
	return px * (1200.0/1080.0)

static func mark(control: Control) -> void:
	control.set_meta(&"nr_exact_design",true)

static func prepare(parent: VBoxContainer) -> void:
	mark(parent)
	parent.add_theme_constant_override("separation",roundi(lp(16)))

static func skin(fill: Color, edge: Color=EDGE, radius: float=8, border: int=1) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=fill
	box.border_color=edge
	box.set_corner_radius_all(roundi(lp(radius)))
	box.set_border_width_all(border)
	box.set_content_margin_all(0)
	box.set_meta("lobby_surface",true)
	return box

static func band(parent: Control, height: float, surface: bool=true) -> Control:
	var node: Control = Panel.new() if surface else Control.new()
	if node is Panel:
		node.add_theme_stylebox_override("panel",skin(PANEL))
	mark(node)
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	node.custom_minimum_size.y=lp(height)
	parent.add_child(node)
	return node

# A row/card uses real native nodes; x coordinates are proportional inside
# that component so window changes do not truncate the page. y and the font
# remain in native logical units, not an extra local UI multiplier.
static func place(parent: Control, node: Control, r: Rect2, reference: float=REF_WIDTH) -> Control:
	mark(node)
	parent.add_child(node)
	node.set_anchor(SIDE_LEFT,r.position.x/reference)
	node.set_anchor(SIDE_RIGHT,r.end.x/reference)
	node.set_anchor(SIDE_TOP,0.0)
	node.set_anchor(SIDE_BOTTOM,0.0)
	node.offset_left=0.0
	node.offset_right=0.0
	node.offset_top=lp(r.position.y)
	node.offset_bottom=lp(r.end.y)
	return node

static func rect(parent: Control,r: Rect2,fill: Color,reference: float=REF_WIDTH,radius: float=0,edge: Color=Color.TRANSPARENT,border: int=0) -> Panel:
	var node:=Panel.new()
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel",skin(fill,edge,radius,border))
	place(parent,node,r,reference)
	return node

static func label(parent: Control,r: Rect2,value: String,px: int=14,tint: Color=TEXT,strong: bool=false,align: HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT,reference: float=REF_WIDTH) -> Label:
	var text:=Label.new()
	text.text=value
	text.clip_text=true
	text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	text.horizontal_alignment=align
	text.add_theme_font_override("font",BOLD if strong else FONT)
	text.add_theme_font_size_override("font_size",roundi(lp(px)))
	text.add_theme_color_override("font_color",tint)
	text.mouse_filter=Control.MOUSE_FILTER_PASS
	text.tooltip_text=value
	place(parent,text,r,reference)
	return text

static func button_skin(button: Button,px: int=12,flat: bool=false) -> void:
	mark(button)
	button.add_theme_font_override("font",BOLD)
	button.add_theme_font_size_override("font_size",roundi(lp(px)))
	button.add_theme_color_override("font_color",TEXT)
	button.add_theme_color_override("font_hover_color",TEXT)
	button.add_theme_color_override("font_pressed_color",TEXT)
	button.add_theme_color_override("font_focus_color",TEXT)
	button.add_theme_color_override("font_disabled_color",MUTED)
	button.add_theme_stylebox_override("normal",skin(Color.TRANSPARENT if flat else INNER,Color.TRANSPARENT if flat else EDGE,5,0 if flat else 1))
	button.add_theme_stylebox_override("hover",skin(Color("#2e2925"),Color("#865137"),5))
	button.add_theme_stylebox_override("pressed",skin(Color("#38281f"),ORANGE,5))
	button.add_theme_stylebox_override("hover_pressed",skin(Color("#38281f"),ORANGE,5))
	button.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,5,2))
	button.add_theme_stylebox_override("disabled",skin(Color.TRANSPARENT if flat else PANEL,Color.TRANSPARENT if flat else EDGE,5,0 if flat else 1))
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.clip_text=true
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

static func action(parent: Control,r: Rect2,caption: String,callback: Callable,reference: float=REF_WIDTH,flat: bool=false) -> Button:
	var b:=Button.new()
	b.text=caption
	b.tooltip_text=caption
	button_skin(b,12,flat)
	if callback.is_valid(): b.pressed.connect(callback)
	else: b.disabled=true
	place(parent,b,r,reference)
	return b

static func photo(parent: Control,r: Rect2,texture: Texture2D,reference: float=REF_WIDTH,radius: float=5,cover: bool=true) -> Control:
	var frame:=rect(parent,r,INNER,reference,radius,EDGE,1)
	frame.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	var t:=TextureRect.new()
	t.texture=texture
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mark(t)
	frame.add_child(t)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return frame

static func map_photo(parent: Control,r: Rect2,map_name: String,reference: float=REF_WIDTH) -> Control:
	return photo(parent,r,Art.map_art(map_name) if not map_name.is_empty() and map_name!="—" else null,reference)

static func title_case(name: String) -> String:
	return name.capitalize() if name!="—" else name

static func finite(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func count(value: Variant) -> bool:
	return finite(value) and float(value)>=0.0 and float(value)==floorf(float(value))

static func number(value: Variant, precision: int=0) -> String:
	if not finite(value) or float(value)<0.0: return "—"
	if precision==0: return str(int(value))
	return (("%.1f" if precision==1 else "%.2f") % float(value)).replace(".",",")

static func ratio(n: Variant,d: Variant,precision: int=2) -> String:
	return number(float(n)/float(d),precision) if finite(n) and float(n)>=0.0 and finite(d) and float(d)>0.0 else "—"

static func percent(n: Variant,d: Variant) -> String:
	var v:=ratio(float(n)*100.0 if finite(n) else null,d,1)
	return v+"%" if v!="—" else v

static func signed(value: Variant,precision: int=0) -> String:
	if not finite(value): return "—"
	var amount:=float(value)
	return ("+" if amount>0.0 else "−" if amount<0.0 else "")+number(absf(amount),precision)

static func outcome_color(value: Variant) -> Color:
	if not finite(value) or float(value)==0.0: return MUTED
	return WIN if float(value)>0.0 else LOSS

static func history_button(ui,parent: Control,r: Rect2,reference: float=REF_WIDTH) -> Button:
	var b:=action(parent,r,"История матчей ›",Callable(ui,"_set_faceit_tab").bind("MATCHES"),reference)
	b.name="StatsOpenMatchHistory"
	return b

static func heading(ui,parent: Control,title: String,subtitle: String,history: bool=false,scope: String="") -> void:
	var row:=band(parent,43,false)
	label(row,Rect2(0,0,REF_WIDTH-220,27),title,21,TEXT,true)
	label(row,Rect2(0,27,REF_WIDTH-220,16),subtitle,12,MUTED)
	if history:
		history_button(ui,row,Rect2(REF_WIDTH-170,7,170,35))
	elif not scope.is_empty():
		var box:=rect(row,Rect2(REF_WIDTH-199,7,199,35),PANEL,REF_WIDTH,5,EDGE,1)
		rect(box,Rect2(14,14,7,7),ORANGE,199,4)
		label(box,Rect2(29,0,160,35),scope,12,TEXT,true,HORIZONTAL_ALIGNMENT_LEFT,199)

static func footer(parent: Control,caption: String) -> void:
	var row:=band(parent,18,false)
	label(row,Rect2(0,0,REF_WIDTH-130,18),caption,12,MUTED)
	label(row,Rect2(REF_WIDTH-125,0,125,18),"FACEIT / CS2",11,FAINT,true,HORIZONTAL_ALIGNMENT_RIGHT)

static func available(ui) -> float:
	return UI.workspace_size(ui).x/lp(1.0)
