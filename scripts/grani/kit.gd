extends Control

const Art=preload("res://scripts/grani/art.gd")
const Fonts=preload("res://scripts/career_home_kit.gd")
const WHITE:="#f9f8ff"
const MUTED:="#bdb6d9"
const LILAC:="#c5aaff"
const LINE:="#39334e"
const CENTER:=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT:=HORIZONTAL_ALIGNMENT_RIGHT
var stage:=Control.new()
var art:=Art.new()
var glow_texture: GradientTexture2D
var grey:=ShaderMaterial.new()

func _init() -> void:
	name="Grani"
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_filter=MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.mouse_filter=MOUSE_FILTER_IGNORE
	stage.size=Vector2(1920,970)
	resized.connect(fit)
	glow_texture=GradientTexture2D.new()
	glow_texture.width=256
	glow_texture.height=256
	glow_texture.fill=GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from=Vector2(0.5,0.5)
	glow_texture.fill_to=Vector2(1,0.5)
	glow_texture.gradient=Gradient.new()
	glow_texture.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	grey.shader=Shader.new()
	grey.shader.code="shader_type canvas_item;
	void fragment(){
		vec4 t = texture(TEXTURE, UV);
		float v = dot(t.rgb,vec3(0.30,0.59,0.11));
		COLOR=vec4(vec3(v*0.52), t.a);
	}"

func fit() -> void:
	var zoom:=size.x/1920.0
	if zoom<=0: return
	var scroll:=get_parent().get_parent().get_parent() if is_inside_tree() else null
	if scroll is ScrollContainer and scroll.size.y>300:
		zoom=minf(zoom,maxf(scroll.size.y/970.0,zoom*0.8))
	stage.scale=Vector2.ONE*zoom
	stage.position.x=roundf((size.x-zoom*1920)/2)
	custom_minimum_size.y=floorf(970*zoom)

func place(node: Control,x: float,y: float,w: float,h: float) -> void:
	node.mouse_filter=MOUSE_FILTER_IGNORE
	stage.add_child(node)
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)

func style(fill: String,edge: String,r: int,b: int=1) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=Color(fill)
	s.set_corner_radius_all(r)
	if not edge.is_empty():
		s.border_color=Color(edge)
		s.set_border_width_all(b)
	return s

func box(x: float,y: float,w: float,h: float,fill: String,r: int=0,edge: String="",b: int=1) -> Panel:
	var panel:=Panel.new()
	panel.add_theme_stylebox_override("panel",style(fill,edge,r,b))
	place(panel,x,y,w,h)
	return panel

func label(value: String,x: float,y: float,w: float,h: float,px: int,color: String=WHITE,bold:=false,align:=HORIZONTAL_ALIGNMENT_LEFT,wrap:=false) -> Label:
	var l:=Label.new()
	l.text=value
	l.clip_text=true
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment=align
	l.add_theme_font_override("font",Fonts.BOLD if bold else Fonts.FONT)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",Color(color))
	l.add_theme_constant_override("outline_size",0)
	l.add_theme_constant_override("shadow_outline_size",0)
	if wrap: l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	place(l,x,y,w,h)
	return l

func image(tex: Texture2D,x: float,y: float,w: float,h: float,tint:=Color.WHITE) -> TextureRect:
	var rect:=TextureRect.new()
	rect.texture=tex
	rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.self_modulate=tint
	place(rect,x,y,w,h)
	return rect

func icon(key: String,x: float,y: float,d: float,color:=LILAC) -> void:
	image(art.icon(key),x,y,d,d,Color(color))

func action(id: String,hint: String,x: float,y: float,w: float,h: float,fn: Callable,r:=12) -> Button:
	var btn:=Button.new()
	btn.name=id
	btn.tooltip_text=hint
	btn.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover",style("#d3beff13","#c4a8ff77",r))
	btn.add_theme_stylebox_override("pressed",style("#c6a9ff30",LILAC,r))
	btn.add_theme_stylebox_override("focus",style("#00000000",LILAC,r,2))
	btn.pressed.connect(fn)
	place(btn,x,y,w,h)
	btn.mouse_filter=MOUSE_FILTER_STOP
	btn.focus_mode=FOCUS_ALL
	return btn

func bar(x: int,y: int,w: int,h: int,ratio: float) -> void:
	box(x,y,w,h,"#3d3654",4)
	if ratio>0: box(x,y,maxf(2,w*ratio),h,LILAC,4)

func gem(a: Dictionary,cx: int,cy: int,d: int) -> void:
	var glow:=Color(Art.PALETTE[a.h][2])
	glow.a=0.28 if d>200 else 0.21
	if a.done: image(glow_texture,cx-d*0.8,cy-d*0.72,d*1.6,d*1.44,glow)
	image(glow_texture,cx-d*0.62,cy-d*0.48,d*1.24,d*1.17,Color("#03020ad0"))
	var medal:=image(art.badge(a.icon,a.h),cx-d*0.5,cy-d*0.5,d,d)
	if not a.done: medal.material=grey
