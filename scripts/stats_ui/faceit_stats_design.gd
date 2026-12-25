extends RefCounted

# Approved FACEIT 1920x1080 reference, expressed in project logical pixels.
const K := 10.0 / 9.0
const BG := Color("#111113")
const SIDE := Color("#151517")
const PANEL := Color("#181a1e")
const INNER := Color("#202227")
const LINE := Color("#2d3036")
const ORANGE := Color("#ff5900")
const TEXT := Color("#f3f4f6")
const MUTED := Color("#92959f")
const SECOND := Color("#aeb1ba")
const GREEN := Color("#30c97b")
const RED := Color("#e05a5e")
const REG = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")

static func px(v: float) -> int:
	return roundi(v*K)

static func exact(control: Control) -> void:
	control.set_meta("nr_exact_design",true)

static func skin(fill: Color=PANEL,border: Color=LINE,radius: int=8) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=border
	s.set_corner_radius_all(px(radius))
	s.set_border_width_all(0 if border==Color.TRANSPARENT else 1)
	s.set_content_margin_all(0)
	s.set_meta("lobby_surface",true)
	return s

# Width-relative horizontal positions; fixed vertical density, with a vertical
# card stack in narrow workspaces. Native controls still receive focus/input.
static func place(parent: Control,n: Control,x: float,y: float,w: float,h: float,ref: float) -> void:
	parent.add_child(n)
	exact(n)
	n.anchor_left=x/ref
	n.anchor_right=(x+w)/ref
	n.offset_left=0.0
	n.offset_right=0.0
	n.offset_top=px(y)
	n.offset_bottom=px(y+h)

static func panel(parent: Control,height: float,weight: float=1.0,fill: Color=PANEL) -> Panel:
	var n:=Panel.new()
	n.custom_minimum_size.y=px(height)
	n.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	n.size_flags_stretch_ratio=weight
	n.add_theme_stylebox_override("panel",skin(fill))
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(n); exact(n)
	return n

static func box(parent: Control,x: float,y: float,w: float,h: float,ref: float,fill: Color=INNER,border: Color=LINE,radius: int=5) -> Panel:
	var p:=Panel.new()
	p.add_theme_stylebox_override("panel",skin(fill,border,radius))
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	place(parent,p,x,y,w,h,ref)
	return p

static func label(parent: Control,value: String,x: float,y: float,w: float,h: float,ref: float,font_size: int=13,ink: Color=TEXT,strong: bool=false,align: int=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var n:=Label.new()
	n.text=value
	n.add_theme_font_override("font",BOLD if strong else REG)
	n.add_theme_font_size_override("font_size",px(font_size))
	n.add_theme_color_override("font_color",ink)
	n.horizontal_alignment=align
	n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	n.tooltip_text=value
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	place(parent,n,x,y,w,h,ref)
	return n

static func rule(parent: Control,x: float,y: float,w: float,h: float,ref: float,ink: Color=LINE) -> void:
	box(parent,x,y,w,h,ref,ink,Color.TRANSPARENT,0)

static func button(parent: Control,value: String,x: float,y: float,w: float,h: float,ref: float,callback: Callable,ink: Color=ORANGE,fill: Color=INNER,border: Color=LINE,font_size: int=13) -> Button:
	var n:=Button.new()
	n.text=value
	n.clip_text=true
	n.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	n.add_theme_font_override("font",BOLD)
	n.add_theme_font_size_override("font_size",px(font_size))
	n.add_theme_color_override("font_color",ink)
	n.add_theme_color_override("font_hover_color",TEXT)
	n.add_theme_color_override("font_pressed_color",TEXT)
	n.add_theme_stylebox_override("normal",skin(fill,border,5))
	n.add_theme_stylebox_override("hover",skin(fill,ORANGE,5))
	n.add_theme_stylebox_override("pressed",skin(fill,ORANGE,5))
	n.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,5))
	n.pressed.connect(callback)
	place(parent,n,x,y,w,h,ref)
	return n

static func badge(parent: Control,value: String,x: float,y: float,w: float,ref: float) -> void:
	box(parent,x,y,w,25,ref,INNER,Color("#393b42"),4)
	label(parent,value,x,y,w,25,ref,12,SECOND,false,HORIZONTAL_ALIGNMENT_CENTER)

static func metric(parent: Control,x: float,y: float,w: float,ref: float,caption: String,value: String,sub: String,ink: Color=TEXT,n: int=29) -> void:
	label(parent,caption,x,y,w,18,ref,12,SECOND,true)
	label(parent,value,x,y+20,w,n+7,ref,n,ink,true)
	if not sub.is_empty(): label(parent,sub,x,y+29+n,w,18,ref,12,MUTED)

static func title(parent: Control,value: String,ref: float) -> void:
	label(parent,value,18,12,ref-36,28,ref,18,TEXT,true)

static func track(parent: Control,x: float,y: float,w: float,h: float,ref: float,pct: float,ink: Color=ORANGE) -> void:
	box(parent,x,y,w,h,ref,Color("#303238"),Color.TRANSPARENT,roundi(h/2))
	if pct>0.0: box(parent,x,y,w*clampf(pct,0,100)/100.0,h,ref,ink,Color.TRANSPARENT,roundi(h/2))

static func split(parent: Control,x: float,y: float,w: float,h: float,ref: float,pct: float,known: bool) -> void:
	if not known: track(parent,x,y,w,h,ref,0); return
	var first:=w*clampf(pct,0,100)/100.0
	if first>0: box(parent,x,y,maxf(0,first-1),h,ref,GREEN,Color.TRANSPARENT,3)
	if first<w: box(parent,x+first+1,y,maxf(0,w-first-1),h,ref,RED,Color.TRANSPARENT,3)

static func image(parent: Control,texture: Texture2D,x: float,y: float,w: float,h: float,ref: float,cover: bool=false) -> void:
	var n:=TextureRect.new()
	n.texture=texture
	n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	place(parent,n,x,y,w,h,ref)

static func note(parent: Control,value: String,y: float,ref: float) -> void:
	box(parent,18,y,ref-36,31,ref,Color("#1f2227"),Color.TRANSPARENT,3)
	rule(parent,18,y,2,31,ref,Color("#454a52"))
	label(parent,value,28,y,ref-56,31,ref,12,MUTED)

static func band(parent: Control,wide: bool) -> BoxContainer:
	var row: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	row.add_theme_constant_override("separation",px(16))
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(row); exact(row)
	return row
