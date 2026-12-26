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
	var l:=Label.new();l.text=v;l.tooltip_text=v;l.horizontal_alignment=align;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;l.clip_text=true;l.mouse_filter=Control.MOUSE_FILTER_IGNORE;l.custom_minimum_size.x=w
	if expand:l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	elif w==0 and p is HBoxContainer:l.custom_minimum_size.x=ceilf((FontBold if b else FontBody).get_string_size(v,HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(px,19)).x)+4
	l.add_theme_font_override("font",FontBold if b else FontBody);l.add_theme_font_size_override("font_size",px);l.add_theme_color_override("font_color",clr);p.add_child(l);return l
static func btn(p:Control,v:String,tip:String,cb:Callable,id:String,t:Color=FG,fill:Color=PANEL,px:int=19,w:int=0,stretch:bool=false)->Button:
	var b:=Button.new();b.name=id;b.text=v;b.tooltip_text=tip;b.accessibility_name=tip;b.clip_text=true;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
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
