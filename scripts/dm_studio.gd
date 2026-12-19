extends Control
# The DM workspace has its own palette, rhythm and mark. No global Theme
# mutations, background animation, imported fonts or generated image files.
const Fonts = preload("res://scripts/interface_ui.gd")
const BG := Color("#090e19")
const SURFACE := Color("#111b2b")
const TILE := Color("#1b2a40")
const EDGE := Color("#30435e")
const INK := Color("#f3f8ff")
const MUTE := Color("#b1c2db")
const MINT := Color("#56f5c5")
const ICE := Color("#69cdf5")
const GOLD := Color("#f4c27d")

var ink := MINT
var seal := false

func _draw() -> void:
	var center := size*0.5
	var scale_mark := minf(size.x/2.2 if seal else size.x,size.y)
	if seal:
		var r := scale_mark*0.435
		for i in range(-5,6):
			var x := center.x+i*r*0.42
			draw_line(Vector2(x-r*0.38,center.y+r*0.93),Vector2(x+r*0.38,center.y-r*0.93), Color(ink,0.07),1.0,true)
		draw_circle(center,r*0.90,BG)
		draw_arc(center,r*0.87,0,TAU,92,Color(ink,0.35),1.5,true)
		draw_arc(center,r*0.99,-2.16,-0.6,32,ink,3.0,true)
		draw_arc(center,r*0.99,0.98,2.54,32,ink,3.0,true)
		for j in range(24):
			var a := Vector2.RIGHT.rotated(j*TAU/24.0)
			draw_line(center+a*r*0.7,center+a*r*(0.78 if j%3==0 else 0.74),Color(ink,0.6),1.5,true)
		scale_mark*=0.52
	draw_set_transform(center,0,Vector2.ONE*scale_mark/40.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-2,-18),Vector2(12,-18),Vector2(0,-3),Vector2(-16,1)]),ink)
	draw_colored_polygon(PackedVector2Array([Vector2(1,-2),Vector2(15,-3),Vector2(-9,19),Vector2(-2,4),Vector2(-14,4)]),INK)
	draw_line(Vector2(-17,-8),Vector2(-11,-15),ink,2.4,true)
	draw_line(Vector2(8,10),Vector2(14,3),ink,2.4,true)
	draw_set_transform(Vector2.ZERO)

static func slab(fill: Color,border: Color=EDGE,pad: int=10) -> StyleBoxFlat:
	var bg := StyleBoxFlat.new()
	bg.bg_color=fill
	bg.border_color=border
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	if border!=EDGE and border!=fill: bg.border_width_left=3
	bg.set_content_margin_all(pad)
	return bg

static func tile(parent: Control,fill: Color=SURFACE,pad: int=12,side: Color=EDGE) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",slab(fill,side,pad))
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",7)
	panel.add_child(col)
	return col

static func line(parent: Control,spacing: int=9) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation",spacing)
	parent.add_child(box)
	return box

static func copy(parent: Control,value: String,points: int,tint: Color=INK,strong: bool=false,wrap: bool=false) -> Label:
	var l := Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",points)
	l.add_theme_color_override("font_color",tint)
	if strong: l.add_theme_font_override("font",Fonts.strong_font(Fonts.make_theme().default_font))
	if wrap:
		l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

static func title(parent: Control,heading: String,subheading: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",1)
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(col)
	copy(col,heading,23,INK,true,true)
	if not subheading.is_empty(): copy(col,subheading,15,MUTE,false,true)
	return col

static func metric(parent: Control,name_text: String,value: String,tint: Color=INK,points: int=27) -> Label:
	var col := tile(parent,TILE,11,ICE if tint==INK else tint)
	col.add_theme_constant_override("separation",3)
	copy(col,name_text,15,MUTE,false,true)
	var stat := copy(col,value,points,tint,true)
	stat.clip_text=true
	stat.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return stat

static func primary(b: Button) -> void:
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var tone : Color = {"normal":MINT,"hover":Color("#89f4e3"),"pressed":Color("#25c1a8"),"hover_pressed":Color("#25c1a8"),"disabled":TILE}[state]
		b.add_theme_stylebox_override(state,slab(tone,EDGE if state=="disabled" else tone,8))
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,BG)
	b.add_theme_color_override("font_disabled_color",MUTE)
	b.add_theme_font_override("font",Fonts.strong_font(Fonts.make_theme().default_font))

static func empty(parent: Control,ui,key: String,heading: String,note: String,link: bool=true) -> Control:
	var box := tile(parent,TILE,16)
	var frame := box.get_parent() as PanelContainer
	frame.name=key
	var body := line(box,22)
	var mark := new()
	mark.seal=true
	mark.custom_minimum_size=Vector2(228,132)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.add_child(mark)
	title(body,heading,note)
	if link:
		var find := Button.new()
		find.name=key+"Servers"
		find.text="Выбрать сервер   ›"
		find.disabled=ui.activity_busy or ui.match_busy
		if find.disabled: find.tooltip_text="Сначала заверши текущее действие."
		find.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		find.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		find.custom_minimum_size=Vector2(212,46)
		find.pressed.connect(Callable(ui,"_dm_tab").bind("SERVERS"))
		primary(find)
		body.add_child(find)
	return frame

# Give an unused roster or table area a concrete route forward instead of
# empty rows. The photo is decorative; headings and actions remain native.
static func banner(parent: Control,key: String,photo: Texture2D,kicker: String,heading: String,note: String) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.name=key
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size.y=258
	frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	frame.clip_contents=true
	parent.add_child(frame)
	var background := TextureRect.new()
	background.name="Background"
	background.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.texture=photo
	background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(background)
	var fade := GradientTexture2D.new()
	fade.width=256
	fade.height=2
	fade.fill_to=Vector2.RIGHT
	fade.gradient=Gradient.new()
	fade.gradient.offsets=PackedFloat32Array([0.0,0.44,1.0])
	fade.gradient.colors=PackedColorArray([Color(BG,0.98),Color(BG,0.88),Color(BG,0.34)])
	var veil := TextureRect.new()
	veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	veil.texture=fade
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(veil)
	var outer := MarginContainer.new()
	for edge in ["left","right"]: outer.add_theme_constant_override("margin_"+edge,34)
	frame.add_child(outer)
	var body := line(outer,0)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation",10)
	info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.size_flags_stretch_ratio=1.6
	body.add_child(info)
	var blank := Control.new()
	blank.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	blank.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.add_child(blank)
	copy(info,kicker,17,MINT,true,true)
	copy(info,heading,34,INK,true,true)
	copy(info,note,19,Color("#d3e2e8"),false,true)
	var actions := line(info,12)
	actions.name="Actions"
	return frame

static func banner_action(frame: Control,key: String,caption: String,callback: Callable,disabled: bool=false) -> Button:
	var button := Button.new()
	button.name=key
	button.text=caption
	button.custom_minimum_size=Vector2(212,46)
	button.pressed.connect(callback)
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.disabled=disabled
	if disabled: button.tooltip_text="Сначала заверши текущее действие."
	primary(button)
	frame.find_child("Actions",true,false).add_child(button)
	return button
