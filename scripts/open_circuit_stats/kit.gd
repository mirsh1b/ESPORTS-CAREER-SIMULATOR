extends RefCounted
## Native broadcast primitives: same warm/cool team identities as the FACEIT matchroom.
const Broadcast=preload("res://scripts/matchroom_broadcast.gd")
const FontBody=preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const FontBold=preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const BG:=Color("#0b111b")
const PANEL:=Color("#142030")
const ROW:=Color("#142131")
const ROW_ALT:=Color("#182638")
const EDGE:=Color("#324257")
const FG:=Color("#f3f6fa")
const MID:=Color("#becbda")
const MUTED:=Color("#9aaabd")
const LIME:=Color("#a4e6ba")
const GOLD:=Color("#f1c795")
static func tint(side:int)->Color:return Broadcast.HOME if side==0 else Broadcast.AWAY
static func skin(bg:Color,edge:Color=Color.TRANSPARENT,pad:int=0)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=bg;s.border_color=edge;s.set_border_width_all(1 if edge.a>0 else 0);s.set_corner_radius_all(3);s.set_content_margin_all(pad);return s
static func panel(parent:Control,fill:Color,edge:Color=Color.TRANSPARENT,pad:int=0)->PanelContainer:
	var p:=PanelContainer.new();p.size_flags_horizontal=Control.SIZE_EXPAND_FILL;p.add_theme_stylebox_override("panel",skin(fill,edge,pad));parent.add_child(p);return p
static func column(parent:Control,gap:int=6)->VBoxContainer:
	var n:=VBoxContainer.new();n.size_flags_horizontal=Control.SIZE_EXPAND_FILL;n.add_theme_constant_override("separation",gap);parent.add_child(n);return n
static func row(parent:Control,gap:int=6)->HBoxContainer:
	var n:=HBoxContainer.new();n.size_flags_horizontal=Control.SIZE_EXPAND_FILL;n.add_theme_constant_override("separation",gap);parent.add_child(n);return n
static func margin(parent:Control,x:int,y:int)->MarginContainer:
	var c:=MarginContainer.new();c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for k in ["left","right"]:c.add_theme_constant_override("margin_"+k,x)
	for k in ["top","bottom"]:c.add_theme_constant_override("margin_"+k,y)
	parent.add_child(c);return c
static func txt(p:Control,v:String,px:int,clr:Color=FG,b:bool=false,expand:bool=false,w:int=0,align:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var l:=Label.new()
	l.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	px=maxi(px,18)
	l.text=v;l.tooltip_text=v;l.horizontal_alignment=align;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;l.clip_text=true;l.mouse_filter=Control.MOUSE_FILTER_IGNORE;l.custom_minimum_size.x=w
	if expand:l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	elif w==0 and p is HBoxContainer:
		l.clip_text=false
		l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	l.add_theme_font_override("font",FontBold if b else FontBody);l.add_theme_font_size_override("font_size",px);l.add_theme_color_override("font_color",clr);p.add_child(l);return l
static func btn(p:Control,v:String,tip:String,cb:Callable,id:String,t:Color=FG,fill:Color=PANEL,px:int=19,w:int=0,stretch:bool=false)->Button:
	var b:=Button.new()
	b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	px=maxi(px,18)
	b.name=id;b.text=v;b.tooltip_text=tip;b.accessibility_name=tip;b.clip_text=true;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;b.custom_minimum_size=Vector2(w,39);b.add_theme_font_override("font",FontBold);b.add_theme_font_size_override("font_size",px)
	if stretch:b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for st in ["normal","hover","pressed","focus","disabled"]:
		var s:=skin(fill if st in ["normal","disabled"] else fill.lightened(.12),EDGE if st=="normal" else t,6)
		if st=="focus":s.draw_center=false;s.set_border_width_all(2)
		b.add_theme_stylebox_override(st,s)
	for st in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:b.add_theme_color_override(st,t)
	if cb.is_valid():b.pressed.connect(cb)
	else:b.disabled=true
	p.add_child(b);return b
static func rule(p:Control,col:Color=EDGE,h:int=1)->void:
	var c:=ColorRect.new();c.color=col;c.custom_minimum_size.y=h;c.mouse_filter=Control.MOUSE_FILTER_IGNORE;p.add_child(c)


# Small monochrome pictograms. Side letters identify the table, never a club logo.
const GLYPHS := {
	"brand": "M3 20 9 4h4L7 20zm7 0 6-16h4l-6 16z",
	"clock": "M12 2a10 10 0 1 0 0 20 10 10 0 1 0 0-20m0 2a8 8 0 1 1 0 16 8 8 0 1 1 0-16m-1 2h2v5.5l4 2.4-1 1.7-5-3z",
	"calendar": "M3 4h4V2h2v2h6V2h2v2h4v17H3zm2 6v9h14v-9zM7 12h4v4H7z",
	"star": "M12 1 15.3 8l7.7 1-5.6 5.4 1.4 7.6-6.8-3.6L5.2 22l1.4-7.6L1 9l7.7-1z",
	"trophy": "M5 2h14v2h4v3q0 6-7 7l-3 2v3h4v3H7v-3h4v-3l-3-2Q1 13 1 7V4h4zm0 4H3q0 4 3.5 5L5 6zm14 0-1.5 5Q21 10 21 6z",
	"next": "M8 5l7 7-7 7 1.6 1.6 8.6-8.6-8.6-8.6z",
	"check": "M2 12l2-2 5 5L20 4l2 2L9 19z",
	"team": "M9 3a4 4 0 1 0 0 8 4 4 0 1 0 0-8M1 21v-3q0-5 8-5t8 5v3zm14-17a6 6 0 0 1 0 7 3.5 3.5 0 0 0 0-7m1 9q4 2 3 8h4v-3q0-4-7-5",
	"stats": "M2 12h5v9H2zm8-9h5v18h-5zm8 5h5v13h-5z",
	"A": "M12 1 23 5l-2 12-9 6-9-6L1 5zm0 1.6L2.7 6l1.7 10.1 7.6 5.1 7.6-5.1L21.3 6zM5 16 11 6h4l2 10h-3l-.2-2H9.4l-1.1 2zm5.8-4.5h2.7L13 8z",
	"B": "M12 1 23 5l-2 12-9 6-9-6L1 5zm0 1.6L2.7 6l1.7 10.1 7.6 5.1 7.6-5.1L21.3 6zM6 16 8 6h8q4 0 1 5 2 4-2 5zm4.4-6h4l.4-1.7h-4zm-.8 3.8h4.5l.4-1.7H10z"
}
static var glyphs:Dictionary={}

static func icon(parent:Control,key:String,px:int,ink:Color)->TextureRect:
	if not glyphs.has(key):
		var image:=Image.new()
		var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120" viewBox="0 0 24 24"><path fill="white" fill-rule="evenodd" d="%s"/></svg>'
		image.load_svg_from_string(svg%GLYPHS[key])
		image.generate_mipmaps()
		glyphs[key]=ImageTexture.create_from_image(image)
	var view:=TextureRect.new()
	view.texture=glyphs[key]
	view.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.custom_minimum_size=Vector2(px,px)
	view.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	view.modulate=ink
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(view)
	return view

static func bare(b:Button,fill:Color=Color.TRANSPARENT,accent:Color=MID)->void:
	for state in ["normal","hover","pressed","focus"]:
		var style:=skin(fill)
		if state=="focus":
			style.draw_center=false
			style.set_border_width_all(2)
			style.border_color=accent
		elif state!="normal":
			style.bg_color=fill.blend(Color(accent,.15 if state=="hover" else .25))
		b.add_theme_stylebox_override(state,style)

static func gradient(parent:Control,colors:PackedColorArray,stops:PackedFloat32Array)->void:
	var g:=Gradient.new()
	g.colors=colors
	g.offsets=stops
	var tex:=GradientTexture1D.new()
	tex.gradient=g
	var layer:=TextureRect.new()
	layer.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	layer.texture=tex
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(layer)
