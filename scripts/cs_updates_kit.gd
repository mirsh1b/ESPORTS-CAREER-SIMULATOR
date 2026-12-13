extends RefCounted

## Native controls for the in-game patch ledger. Graphite is specific to this
## service; do not mutate a shared Theme or another page's background.
const REG = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const DISPLAY = preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
const Art = preload("res://scripts/visual_assets.gd")
const BG:=Color("#171915")
const PANEL:=Color("#232521")
const RAISED:=Color("#30332d")
const LINE:=Color("#41453d")
const LIGHT:=Color("#f5f5ee")
const MUTED:=Color("#b7bbb1")
const GOLD:=Color("#ffb852")
const OLIVE:=Color("#cedc95")
const UP:=Color("#ace59a")
const DOWN:=Color("#ff9782")
const CLEAR:=Color.TRANSPARENT
const FILL:=Control.SIZE_EXPAND_FILL
const CENTER:=Control.SIZE_SHRINK_CENTER
const MID:=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT:=HORIZONTAL_ALIGNMENT_RIGHT

static func tone(value:float)->Color:
	return UP if value>0 else (DOWN if value<0 else MUTED)

static func skin(fill:Color,edge:Color=CLEAR,radius:int=7,x:int=0,y:int=0)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_border_width_all(0 if edge.a==0 else 1)
	s.set_corner_radius_all(radius)
	s.content_margin_left=x
	s.content_margin_right=x
	s.content_margin_top=y
	s.content_margin_bottom=y
	return s

static func plate(parent:Control,fill:Color=PANEL,edge:Color=LINE,x:int=0,y:int=0,radius:int=9)->PanelContainer:
	var p:=PanelContainer.new()
	p.size_flags_horizontal=FILL
	p.add_theme_stylebox_override("panel",skin(fill,edge,radius,x,y))
	parent.add_child(p)
	return p

static func box(parent:Control,gap:int=8,horizontal:bool=false)->BoxContainer:
	var b:BoxContainer=HBoxContainer.new() if horizontal else VBoxContainer.new()
	b.add_theme_constant_override("separation",gap)
	b.size_flags_horizontal=FILL
	parent.add_child(b)
	return b

static func row(parent:Control,gap:int=8)->BoxContainer:
	return box(parent,gap,true)

static func line(parent:Control,vertical:bool=false,ink:Color=LINE)->void:
	var bar:=ColorRect.new()
	bar.color=ink
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size=Vector2(2,2)
	parent.add_child(bar)
	if vertical:bar.size_flags_vertical=FILL

static func space(parent:Control)->void:
	var pad:=Control.new()
	pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pad.size_flags_horizontal=FILL
	pad.size_flags_vertical=FILL
	parent.add_child(pad)

static func text(parent:Control,value:String,px:int,ink:Color=LIGHT,strong:bool=false,width:int=0,align:int=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var t:=Label.new()
	t.text=value
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_override("font",BOLD if strong else REG)
	t.add_theme_font_size_override("font_size",px)
	t.add_theme_color_override("font_color",ink)
	t.horizontal_alignment=align
	t.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if width<0:
		t.size_flags_horizontal=FILL
		t.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	elif width>0:t.custom_minimum_size.x=width
	parent.add_child(t)
	return t

static func badge(parent:Control,value:String,ink:Color,px:int=14,width:int=0)->Label:
	var tag:=plate(parent,Color(ink,0.10),CLEAR,10,5,5)
	tag.size_flags_horizontal=Control.SIZE_FILL
	tag.size_flags_vertical=CENTER
	tag.custom_minimum_size.x=width
	tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return text(tag,value,px,ink,true,0,MID)

static func decorate(b:Button,px:int,primary:bool=false)->void:
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",BOLD)
	b.add_theme_font_size_override("font_size",px)
	b.custom_minimum_size.y=34 if px<17 else 46
	b.add_theme_stylebox_override("normal",skin(GOLD if primary else RAISED,CLEAR,6,16,5))
	b.add_theme_stylebox_override("hover",skin(Color("#ffcd84") if primary else LINE,GOLD,6,16,5))
	b.add_theme_stylebox_override("pressed",skin(Color("#ec9a31") if primary else BG,GOLD,6,16,5))
	b.add_theme_stylebox_override("disabled",skin(BG,CLEAR,6,16,5))
	b.add_theme_stylebox_override("focus",skin(CLEAR,LIGHT,6))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		b.add_theme_color_override(state,BG if primary else LIGHT)
	b.add_theme_color_override("font_disabled_color",Color("#868979"))

static func action(parent:Control,caption:String,id:String,call:Callable,px:int=17,primary:bool=false)->Button:
	var b:=Button.new()
	b.name=id
	b.text=caption
	b.pressed.connect(call)
	b.size_flags_vertical=CENTER
	decorate(b,px,primary)
	parent.add_child(b)
	return b

# A small editorial mark and folded index tabs, drawn only when resized.
class Mark extends Control:
	var glyph:String
	var ink:Color
	func _init(key:String,tint:Color,extent:int)->void:
		glyph=key
		ink=tint
		custom_minimum_size=Vector2(extent,extent)
		if key=="brand":custom_minimum_size.x=extent*2.35
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		size_flags_vertical=Control.SIZE_SHRINK_CENTER
	func _draw()->void:
		if glyph=="brand":
			var h:=size.y
			for i in 3:
				var start:=i*h*0.19
				var end:=start+h*0.10 if i<2 else size.x-h*0.29
				draw_colored_polygon(PackedVector2Array([Vector2(start,h),Vector2(start+h*0.29,0),Vector2(end+h*0.29,0),Vector2(end,h)]),ink)
			draw_string(DISPLAY,Vector2(h*0.40,h*0.81),"CS2",HORIZONTAL_ALIGNMENT_CENTER,size.x-h*0.4,int(h*0.95),BG)
			return
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*size.x/32.0)
		match glyph:
			"weapon":
				for i in 3:
					var x:=4.0+8*i
					draw_rect(Rect2(x,15-i*5,5,12+i*5),ink)
			"map_ct":
				draw_polyline(PackedVector2Array([Vector2(3,8),Vector2(11,4),Vector2(21,8),Vector2(29,4),Vector2(29,24),Vector2(21,28),Vector2(11,24),Vector2(3,28),Vector2(3,8)]),ink,2.4,true)
				draw_line(Vector2(11,5),Vector2(11,24),ink,2,true)
				draw_line(Vector2(21,9),Vector2(21,27),ink,2,true)
			"tactic":
				draw_circle(Vector2(7,24),4,ink,false,2.4,true)
				draw_line(Vector2(4,5),Vector2(11,12),ink,2.4,true)
				draw_line(Vector2(11,5),Vector2(4,12),ink,2.4,true)
				draw_polyline(PackedVector2Array([Vector2(12,24),Vector2(20,24),Vector2(25,19),Vector2(25,5)]),ink,2.5,true)
				draw_polyline(PackedVector2Array([Vector2(19,11),Vector2(25,5),Vector2(31,11)]),ink,2.5,true)

static func mark(parent:Control,key:String,ink:Color,extent:int)->void:
	parent.add_child(Mark.new(key,ink,extent))

static func photo(parent:Control,key:String,wide:bool=false,thumbnail:bool=false)->void:
	var art:=TextureRect.new()
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture=Art.map_art(key)
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	if thumbnail: return
	var texture:=GradientTexture2D.new()
	texture.gradient=Gradient.new()
	if wide:
		texture.gradient.offsets=PackedFloat32Array([0.0,0.32,0.80,1.0])
		texture.gradient.colors=PackedColorArray([Color("#22251eff"),Color("#23251ff5"),Color("#20231752"),Color("#171915b0")])
	else:
		texture.gradient.offsets=PackedFloat32Array([0.0,0.42,1.0])
		texture.gradient.colors=PackedColorArray([Color("#1316110c"),Color("#13161130"),Color("#10120ffc")])
		texture.fill_to=Vector2(0,1)
	var shade:=TextureRect.new()
	shade.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	shade.texture=texture
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)

# Absolute offset around the middle. A hollow pin tracks the comparison value;
# it does not change the cap, fill length or sign of the current coefficient.
class Band extends Control:
	var value:float
	var previous:float
	var cap:float
	func _init(now:float,before:float,limit:float)->void:
		size_flags_horizontal=Control.SIZE_EXPAND_FILL
		custom_minimum_size.y=16
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		value=now
		previous=before
		cap=limit
	func _draw()->void:
		var half:=floorf(size.x*0.5)-5
		var zero:=Vector2(half+5,8)
		var pos:=zero+Vector2.RIGHT*roundf(value/cap*half)
		draw_line(zero-Vector2.RIGHT*half,zero+Vector2.RIGHT*half,LINE,6)
		for i in range(-int(cap),int(cap)+1):
			var point:=zero+Vector2.RIGHT*roundf(float(i)/cap*half)
			draw_line(point-Vector2(0,4),point+Vector2(0,4),Color("#767969"),1)
		var ink:=UP if value>0 else DOWN
		if value!=0:
			draw_line(zero,pos,ink,6)
			draw_circle(pos,4.0,ink,true,-1,true)
		draw_line(zero-Vector2(0,7),zero+Vector2(0,7),LIGHT,2.0)
		if previous!=value:
			var old:=zero+Vector2.RIGHT*roundf(previous/cap*half)
			draw_circle(old,4.0,BG)
			draw_circle(old,4.0,GOLD,false,2.0,true)
