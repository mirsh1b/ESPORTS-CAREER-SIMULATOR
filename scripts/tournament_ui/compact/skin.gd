extends RefCounted
## Local tournament page styles. All metrics are logical; the game owns global scaling.
const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const Kit=preload("res://scripts/hltv_teams/kit.gd")
const BG:=Color("#0b1320")
const SURFACE:=Color("#131f30")
const DEEP:=Color("#101a29")
const RAISED:=Color("#19283d")
const EDGE:=Color("#2c3c53")
const INK:=Color("#f2f6fc")
const BODY:=Color("#c7d3e3")
const MUTED:=Color("#a4b5ca")
const BLUE:=Color("#85bbff")
const GREEN:=Color("#71ddbd")
const GOLD:=Color("#f3c985")
const LILAC:=Color("#bcb3ef")

# Local portrait layout only. In a tall/narrow canvas the game preserves its large
# logical width. Use a distinct stacked type hierarchy, not a global scale override.
class SectionLabel extends Label:
	var requested:=17
	func _ready()->void:
		get_viewport().size_changed.connect(_fit_type)
		_fit_type()
	func _fit_type()->void:
		if not is_inside_tree():return
		var v:=get_viewport_rect().size
		if v.y<=0:return
		var tall:=v.aspect()<1.45
		var target:=maxi(requested,23 if requested<=16 else (26 if requested<=21 else 30)) if tall else requested
		if tall:
			set_meta(&"nr_exact_design",true)
		elif has_meta(&"nr_exact_design"):
			remove_meta(&"nr_exact_design")
		if get_theme_font_size("font_size")!=target:add_theme_font_size_override("font_size",target)

static func skin(fill:Color,border:Color,x:int,y:int,r:int=6)->StyleBoxFlat:
	var box:=Sheet.skin(fill,border,x,y)
	box.set_corner_radius_all(r)
	box.corner_detail=6
	return box

static func panel(parent:Control,fill:Color=SURFACE,inset_x:int=14,inset_y:int=9,gap:int=6,edge:Color=EDGE)->VBoxContainer:
	var frame:=PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",skin(fill,edge,inset_x,inset_y))
	parent.add_child(frame)
	return Sheet.column(frame,gap)

static func label(parent:Control,value:String,px:int=17,tint:Color=BODY,bold:bool=false,flex:float=0.0)->Label:
	var l:=SectionLabel.new()
	l.requested=px
	l.text=value
	l.add_theme_font_override("font",Kit.BOLD if bold else Kit.REG)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tint)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if flex>0:
		l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		l.size_flags_stretch_ratio=flex
		l.clip_text=true
		l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter=Control.MOUSE_FILTER_PASS
		l.tooltip_text=value
	parent.add_child(l)
	return l

static func badge(parent:Control,value:String,tint:Color=BLUE)->Label:
	var l:=label(parent,value,15,tint,true)
	l.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal",skin(DEEP.lerp(tint,.08),EDGE.lerp(tint,.22),7,2,4))
	return l

static func icon(parent:Control,key:String,tint:Color=BLUE,px:int=18)->TextureRect:
	var image:=TextureRect.new()
	image.texture=Kit.symbol(key)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.modulate=tint
	image.custom_minimum_size=Vector2(px,px)
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

static func action(ui,parent:Control,title:String,callback:Callable,tint:Color=BLUE,active:bool=false)->Button:
	var b:Button=ui._button(title,callback,false)
	b.add_theme_font_override("font",Kit.BOLD)
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_color_override("font_color",tint if active else BODY)
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",INK)
	b.add_theme_stylebox_override("normal",skin(DEEP.lerp(tint,.13) if active else DEEP,EDGE.lerp(tint,.48) if active else EDGE,10,4,5))
	b.add_theme_stylebox_override("hover",skin(RAISED,tint,10,4,5))
	b.add_theme_stylebox_override("pressed",skin(RAISED.lerp(tint,.1),tint,10,4,5))
	b.add_theme_stylebox_override("disabled",skin(DEEP,EDGE,10,4,5))
	b.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,tint,10,4,5))
	b.custom_minimum_size.y=33
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.tooltip_text=title
	b.accessibility_name=title
	parent.add_child(b)
	return b

static func toolbar(parent:Control,caption:String)->HFlowContainer:
	var bar:=Sheet.flow(panel(parent,DEEP,12,5,0),7)
	label(bar,caption,15,MUTED,true)
	return bar

static func heading(parent:Control,category:String,title:String,meta:String,tint:Color)->VBoxContainer:
	var box:=panel(parent,SURFACE,18,12,5)
	var head:=Sheet.row(box,9)
	icon(head,"cup",tint,20)
	label(head,category,15,tint,true,1)
	label(box,title,28,INK,true,1)
	if not meta.is_empty():label(box,meta,17,MUTED,false,1)
	return box

static func round_title(parent:Control,title:String,detail:String,tint:Color)->Control:
	var band:=Sheet.row(parent,9)
	label(band,title,20,INK,true,1)
	if not detail.is_empty():badge(band,detail,tint)
	return band

static func tier(value:String)->Color:
	match value:
		"OPEN":return GREEN
		"T1":return GOLD
		"T2":return LILAC
	return BLUE
