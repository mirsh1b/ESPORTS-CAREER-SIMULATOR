extends RefCounted
## Local, native HLTV surfaces. No scaling, styling, or input changes outside My lineup.
const K = preload("res://scripts/hltv_teams/kit.gd")
const BG := Color("#0d1624")
const SURFACE := Color("#121f31")
const RAISED := Color("#192a40")
const RULE := Color("#2b3f57")
const INK := Color("#f0f5fb")
const SUB := Color("#b3c2d3")
const DIM := Color("#94a8bf")
const ICE := Color("#8dcbff")
const TEAL := Color("#78dfbf")
const GOLD := Color("#f1c47e")

static func style(fill:Color,border:Color=Color.TRANSPARENT,pad:int=0,r:int=5)->StyleBoxFlat:
	var s:=K.skin(fill,border,r)
	s.set_content_margin_all(pad)
	return s

static func box(p:Control,horizontal:bool=false,gap:int=0)->BoxContainer:
	var b:BoxContainer=HBoxContainer.new() if horizontal else VBoxContainer.new()
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_theme_constant_override("separation",gap)
	p.add_child(b)
	return b

static func panel(p:Control,fill:Color,border:Color=RULE,pad:int=0)->PanelContainer:
	var b:=PanelContainer.new()
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("panel",style(fill,border,pad))
	p.add_child(b)
	return b

static func font_px(p:Control,design:int)->int:
	# Read the actual canvas raster, never change global UI scale. The narrow
	# layout gives the larger labels space rather than shrinking the whole page.
	if not p.is_inside_tree():return design
	var raster:=p.get_viewport().get_stretch_transform().get_scale().abs().x
	if raster>=.74 or raster<=0:return design
	var floor_px:=10.0 if design<=16 else (11.5 if design<=20 else 13.0)
	return maxi(design,ceili(floor_px/raster))

static func text(p:Control,value:String,sz:int,tint:Color=INK,bold:bool=false,wrap:bool=false)->Label:
	var l:=Label.new()
	l.text=value
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font",K.BOLD if bold else K.REG)
	l.add_theme_font_size_override("font_size",font_px(p,sz))
	l.add_theme_color_override("font_color",tint)
	if wrap:l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	else:
		l.clip_text=true
		l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	p.add_child(l)
	return l

static func image(p:Control,tex:Texture2D,w:float,h:float,cover:bool=false)->TextureRect:
	var img:=TextureRect.new()
	img.texture=tex
	img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.custom_minimum_size=Vector2(w,h)
	img.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	img.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(img)
	return img

static func tag(p:Control,value:String,tint:Color)->void:
	var b:=panel(p,Color(tint,.1),Color(tint,.22))
	b.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var skin:=style(Color(tint,.1),Color(tint,.22),0,3)
	skin.content_margin_left=9;skin.content_margin_right=9
	skin.content_margin_top=3;skin.content_margin_bottom=3
	b.add_theme_stylebox_override("panel",skin)
	var l:=text(b,value,15,tint,true)
	l.clip_text=false
	l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	l.custom_minimum_size.x=ceilf(K.BOLD.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px(b,15)).x)+2

static func action(ui,p:Control,id:String,caption:String,cb:Callable,primary:bool=false,icon_key:String="")->Button:
	var b:Button=ui._button("",cb,false)
	b.name=id;b.text=caption;b.accessibility_name=caption;b.tooltip_text=caption
	b.clip_text=true;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size=Vector2(0,40)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font",K.BOLD)
	b.add_theme_font_size_override("font_size",font_px(p,17))
	var fg:=Color("#101e2c") if primary else INK
	for key in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:b.add_theme_color_override(key,fg)
	for state in ["normal","hover","pressed","focus"]:
		var sk:=style(ICE if primary else RAISED,Color.TRANSPARENT if primary else RULE,9,4)
		if state=="hover":sk.bg_color=Color("#b4dfff") if primary else Color("#243952")
		if state=="pressed":sk.bg_color=Color("#71ade0") if primary else Color("#2e4159")
		if state=="focus":sk=style(Color.TRANSPARENT,ICE,9,4);sk.set_border_width_all(2)
		sk.content_margin_left=14;sk.content_margin_right=14
		b.add_theme_stylebox_override(state,sk)
	if not icon_key.is_empty():
		b.icon=K.symbol(icon_key);b.expand_icon=true;b.add_theme_constant_override("icon_max_width",19)
		b.add_theme_constant_override("h_separation",9)
		b.add_theme_color_override("icon_normal_color",fg)
		b.add_theme_color_override("icon_focus_color",fg)
		b.add_theme_color_override("icon_hover_color",fg)
		b.add_theme_color_override("icon_pressed_color",fg)
	b.disabled=not cb.is_valid()
	p.add_child(b)
	return b

static func heading(p:Control,cap:String,icon_key:String="")->void:
	var row:=box(p,true,9)
	if not icon_key.is_empty():image(row,K.symbol(icon_key),20,20).modulate=ICE
	var l:=text(row,cap,23,INK,true)
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL

static func rule(p:Control)->void:
	var l:=ColorRect.new();l.color=RULE;l.custom_minimum_size.y=1
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE;p.add_child(l)

static func spacer(p:Control)->void:
	var s:=Control.new();s.mouse_filter=Control.MOUSE_FILTER_IGNORE
	s.size_flags_horizontal=Control.SIZE_EXPAND_FILL;p.add_child(s)

static func margins(p:Control,left:int,top:int,right:int,bottom:int)->MarginContainer:
	var m:=MarginContainer.new()
	for pair in [["left",left],["top",top],["right",right],["bottom",bottom]]:m.add_theme_constant_override("margin_"+str(pair[0]),pair[1])
	m.size_flags_horizontal=Control.SIZE_EXPAND_FILL;m.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(m);return m

static func cell(p:Control,caption:String,w:int,sz:int,tint:Color=INK,bold:bool=false,end:bool=false)->Label:
	var l:=text(p,caption,sz,tint,bold)
	if w>0:l.custom_minimum_size.x=w
	else:l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT if end else HORIZONTAL_ALIGNMENT_LEFT
	return l

# Roster typography and panels are kept local to this page.
const TITLE=preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
const BLUE:=Color("#84c5ff")
const PAPER:=Color("#131f30")
const MUTED:=Color("#9dafc5")
const EDGE:=Color("#293a50")

static func surface(parent:Control,padding:int=0,fill:Color=PAPER,line:Color=EDGE,rounding:int=15)->PanelContainer:
	var base:=panel(parent,fill,line,padding)
	var skin:=base.get_theme_stylebox("panel") as StyleBoxFlat
	skin.set_corner_radius_all(rounding)
	return base

static func title(parent:Control,caption:String,px:int,ink:Color=INK)->Label:
	var label:=text(parent,caption,px,ink,true)
	label.add_theme_font_override("font",TITLE)
	return label

static func eyebrow(parent:Control,caption:String)->Label:
	var label:=text(parent,caption,18,BLUE,true)
	var font:=FontVariation.new()
	font.base_font=K.BOLD
	font.spacing_glyph=2
	label.add_theme_font_override("font",font)
	return label

static func link_style(button:Button,px:int,ink:Color=BLUE,font:Font=K.REG)->void:
	button.add_theme_font_override("font",font)
	button.add_theme_font_size_override("font_size",font_px(button,px))
	for key in ["font_color","font_pressed_color","font_focus_color"]:button.add_theme_color_override(key,ink)
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover",style(Color("#84c5ff13"),Color.TRANSPARENT,0,6))
	button.add_theme_stylebox_override("pressed",style(Color("#84c5ff26"),Color.TRANSPARENT,0,6))
	button.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,BLUE,0,6))

static func tabs(parent:Control)->BoxContainer:
	var shell:=surface(parent,6,Color("#00000033"),EDGE,11)
	shell.size_flags_horizontal=Control.SIZE_SHRINK_END
	shell.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return box(shell,true,8)

static func tab(ui,parent:Control,id:String,caption:String,cb:Callable,active:bool,icon_key:String="")->void:
	var button:=action(ui,parent,id,caption,cb,active,icon_key)
	button.alignment=HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size=Vector2(92 if icon_key.is_empty() else 53,42)
	button.add_theme_font_size_override("font_size",font_px(parent,21))
	button.add_theme_constant_override("icon_max_width",22)
	if not icon_key.is_empty():
		button.text=""
		button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if not active:
		button.add_theme_font_override("font",K.REG)
		button.add_theme_color_override("font_color",MUTED)
	button.add_theme_stylebox_override("normal",style(BLUE if active else Color.TRANSPARENT,Color.TRANSPARENT,0,6))
	button.add_theme_stylebox_override("hover",style(Color("#afdcff") if active else RAISED,Color.TRANSPARENT,0,6))
	button.add_theme_stylebox_override("pressed",style(Color("#6db8ff") if active else EDGE,Color.TRANSPARENT,0,6))
	button.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,BLUE,0,6))
