extends RefCounted

const OverlayText=preload("res://scripts/ui_text_readability.gd")
const H=preload("res://scripts/career_home_kit.gd")
const Art=preload("res://scripts/visual_assets.gd")
const D=preload("res://scripts/cyber_design.gd")
const INK=Color("#e2ecee")
const DIM=Color("#a5b8c1")
const MINT=Color("#79e0c8")
const GOLD=Color("#eac281")
const RED=Color("#e69a8b")
const DARK=Color("#0c151e")
const TILE=Color("#12202c")
const EDGE=Color("#2c414f")
const ACTIVE=Color("#1c3c39")

# Accessibility floors for this page's content, not a viewport or theme
# multiplier. Keep the approved desktop scale; switch density on small displays.
static func draw_scale(parent: Control)->float:
	var vp:=parent.get_viewport() if parent.is_inside_tree() else null
	return maxf(.2,vp.get_stretch_transform().get_scale().x) if vp!=null else 1.0

static func physical(parent: Control,extent: float)->float:
	return extent*draw_scale(parent)

static func floor_size(parent: Control,logical: int,minimum_pixels: int)->int:
	return maxi(logical,ceili(float(minimum_pixels)/draw_scale(parent)))

static func readable(parent: Control,pt: int)->int:
	var floor_px:=11 if pt<14 else (13 if pt<17 else (15 if pt<20 else (18 if pt<27 else 24)))
	var minimum:=ceili(float(floor_px)/draw_scale(parent))
	var size:=maxi(pt,minimum)
	# Respect the shared readability system's type steps (18–21 => 17,
	# 22–25 => 20, 26–31 => 24) without changing the project's global scale.
	if size>=18 and size<=21 and minimum>17: size=22
	if size>=22 and size<=25 and minimum>20: size=26
	if size>=26 and size<=31 and minimum>24: size=32
	return size

static func stack(parent: Control,ratio: float=1.0,gap: int=8) -> VBoxContainer:
	var body:=D.column(parent,ratio)
	body.add_theme_constant_override("separation",gap)
	return body

static func row(parent: Control,gap: int=8,horizontal: bool=true) -> BoxContainer:
	return D.row(parent,horizontal,gap)

static func card(parent: Node,color: Color=TILE,line: Color=EDGE,pad: int=12) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin:=H.skin(color,line,5)
	skin.set_content_margin_all(pad)
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	return stack(panel)

static func label(parent: Control,title: String,px: int=14,tint: Color=INK,strong: bool=false,flex: bool=false) -> Label:
	px=readable(parent,px)
	var l:=H.label(parent,title,px,tint,strong)
	l.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	l.add_theme_font_override("font",OverlayText.overlay_font(strong))
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if flex:
		l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		l.clip_text=true
		l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text=title
		l.mouse_filter=Control.MOUSE_FILTER_PASS
	else:
		l.clip_text=false
		l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		# The global readability pass may ellipsize fixed labels. Preserve
		# a natural-width column for scores, times and legends in HBox rows.
		if parent is BoxContainer and not (parent as BoxContainer).vertical:
			var width:=l.get_theme_font("font").get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			l.custom_minimum_size.x=ceilf(width)+2.0
	return l

static func note(parent: Control,title: String,color: Color=DIM) -> Label:
	var l:=label(parent,title,14,color)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	return l

static func button(parent: Control,title: String,cb: Callable,chosen: bool=false,solid: bool=false,flex: bool=false) -> Button:
	var b:=Button.new()
	b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	b.text=title
	b.custom_minimum_size.y=floor_size(parent,36,29)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",OverlayText.overlay_font(true))
	b.add_theme_font_size_override("font_size",readable(parent,14))
	var bg:=MINT if solid else (ACTIVE if chosen else Color("#1c303e"))
	var border:=MINT if chosen or solid else Color("#425b67")
	var fg:=DARK if solid else (MINT if chosen else INK)
	for state in ["normal","hover","pressed","disabled"]:
		var fill:=bg if state=="normal" else (DARK if state=="disabled" else bg.lightened(0.1))
		var skin:=H.skin(fill,border if state=="normal" else (EDGE if state=="disabled" else MINT),4)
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
	icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)

static func cover(parent: Control,map_name: String,height: int=148,selected: bool=false) -> VBoxContainer:
	var frame:=PanelContainer.new()
	frame.custom_minimum_size.y=floor_size(parent,height,mini(height,155))
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.clip_contents=true
	var skin:=H.skin(DARK,MINT if selected else EDGE,5)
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
	gradient.gradient.colors=PackedColorArray([Color("#071220fc"),Color("#0b172be5"),Color("#0b142366")])
	gradient.gradient.offsets=PackedFloat32Array([0.0,0.55,1.0])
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


static func tab(parent: Control,title: String,cb: Callable,chosen: bool)->Button:
	var b:=button(parent,title,cb,chosen)
	for state in ["normal","hover","pressed"]:
		var ink:=H.skin(Color.TRANSPARENT if state=="normal" else ACTIVE,MINT,0)
		ink.set_border_width_all(0)
		ink.border_width_bottom=3 if chosen else 0
		ink.content_margin_left=12;ink.content_margin_right=12
		ink.content_margin_bottom=6;ink.content_margin_top=5
		b.add_theme_stylebox_override(state,ink)
	b.custom_minimum_size.y=floor_size(parent,34,29)
	return b

static func kicker(parent: Control,text: String)->Label:
	return label(parent,text.to_upper(),12,MINT,true)

static func map_pick(parent: Control,title: String,cb: Callable,chosen: bool)->Button:
	var b:=button(parent,"",cb,chosen,false,true)
	b.tooltip_text=title
	b.accessibility_name="Карта "+title
	b.custom_minimum_size.y=floor_size(parent,84,66)
	b.clip_contents=true
	var image:=TextureRect.new()
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	image.texture=Art.map_art(title)
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.offset_left=2;image.offset_right=-2;image.offset_top=2;image.offset_bottom=-2
	var veil:=ColorRect.new()
	veil.color=Color("#0c182b30")
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	image.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade:=ColorRect.new();shade.color=Color("#101b25c4")
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	image.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top=-floor_size(parent,29,25)
	var name:=label(shade,title,13,MINT if chosen else INK,true,true)
	name.mouse_filter=Control.MOUSE_FILTER_IGNORE
	name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name.offset_left=6;name.offset_right=-4
	return b
