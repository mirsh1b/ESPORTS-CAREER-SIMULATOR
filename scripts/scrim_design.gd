extends RefCounted

const H=preload("res://scripts/career_home_kit.gd")
const Art=preload("res://scripts/visual_assets.gd")
const D=preload("res://scripts/cyber_design.gd")
const INK=H.INK
const DIM=H.MUTED
const MINT=Color("#62f4c3")
const GOLD=Color("#ffc877")
const RED=Color("#ff8c90")
const DARK=Color("#0c1522")
const TILE=Color("#132234")
const EDGE=Color("#294057")
const ACTIVE=Color("#153939")

static func stack(parent: Control,ratio: float=1.0,gap: int=8) -> VBoxContainer:
	var body:=D.column(parent,ratio)
	body.add_theme_constant_override("separation",gap)
	return body

static func row(parent: Control,gap: int=8,horizontal: bool=true) -> BoxContainer:
	return D.row(parent,horizontal,gap)

static func card(parent: Node,color: Color=TILE,line: Color=EDGE,pad: int=12) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin:=H.skin(color,line,10)
	skin.set_content_margin_all(pad)
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	return stack(panel)

static func label(parent: Control,title: String,px: int=14,tint: Color=INK,strong: bool=false,flex: bool=false) -> Label:
	var l:=H.label(parent,title,px,tint,strong)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if flex:
		l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		l.clip_text=true
		l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text=title
		l.mouse_filter=Control.MOUSE_FILTER_PASS
	else: l.clip_text=false
	return l

static func note(parent: Control,title: String,color: Color=DIM) -> Label:
	var l:=label(parent,title,14,color)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	return l

static func button(parent: Control,title: String,cb: Callable,chosen: bool=false,solid: bool=false,flex: bool=false) -> Button:
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size.y=36
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",H.BOLD)
	b.add_theme_font_size_override("font_size",14)
	var bg:=MINT if solid else (ACTIVE if chosen else Color("#1b2c40"))
	var border:=MINT if chosen or solid else Color("#36506b")
	var fg:=DARK if solid else (MINT if chosen else INK)
	for state in ["normal","hover","pressed","disabled"]:
		var fill:=bg if state=="normal" else (DARK if state=="disabled" else bg.lightened(0.1))
		var skin:=H.skin(fill,border if state=="normal" else (EDGE if state=="disabled" else MINT),7)
		skin.set_content_margin_all(7)
		b.add_theme_stylebox_override(state,skin)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,fg)
	b.add_theme_color_override("font_disabled_color",Color("#8094aa"))
	if flex:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.clip_text=true
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

static func logo(parent: Control,tag: String,extent: int=30) -> void:
	var icon:=TextureRect.new()
	icon.custom_minimum_size=Vector2(extent,extent)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture=Art.logo(tag)
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)

static func cover(parent: Control,map_name: String,height: int=148,selected: bool=false) -> VBoxContainer:
	var frame:=PanelContainer.new()
	frame.custom_minimum_size.y=height
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	var skin:=H.skin(Color.WHITE,MINT if selected else EDGE,10)
	skin.set_content_margin_all(0)
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	var photo:=TextureRect.new()
	photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.texture=Art.map_art(map_name)
	photo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(photo)
	var gradient:=GradientTexture2D.new()
	gradient.gradient=Gradient.new()
	gradient.gradient.colors=PackedColorArray([Color("#071220fa"),Color("#0b172bcb"),Color("#0b142343")])
	gradient.gradient.offsets=PackedFloat32Array([0.0,0.48,1.0])
	gradient.fill_from=Vector2(0,0.9)
	gradient.fill_to=Vector2(1,0.15)
	var shade:=TextureRect.new()
	shade.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	shade.texture=gradient
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(shade)
	var content:=card(frame,Color.TRANSPARENT,MINT if selected else Color("#34526a"),14)
	content.alignment=BoxContainer.ALIGNMENT_CENTER
	return content

static func rule(parent: Control) -> void:
	var line:=ColorRect.new()
	line.custom_minimum_size.y=1
	line.color=EDGE
	parent.add_child(line)

static func metric(parent: Control,title: String,value: String,tint: Color=INK) -> void:
	var cell:=stack(parent,1.0,2)
	label(cell,title,12,DIM,true,true)
	label(cell,value,21,tint,true,true)
