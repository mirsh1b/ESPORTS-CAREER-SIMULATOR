extends RefCounted
# Small, local visual primitives. Public game math and badges are not reimplemented.
const Regular = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const Bold = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const Brand = preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const Drawing = preload("res://scripts/darknet/drawing.gd")
const BG:=Color("#0e0e14")
const RAIL:=Color("#13131b")
const CARD:=Color("#191922")
const WELL:=Color("#111119")
const RISE:=Color("#22222e")
const HOV:=Color("#2a2936")
const LINE:=Color("#30303d")
const HAIR:=Color("#2a2a36")
const HOT:=Color("#ff779c")
const HOT2:=Color("#ff92ae")
const PINK:=Color("#392230")
const PINKEDGE:=Color("#7f405c")
const ICE:=Color("#bdadff")
const TEAL:=Color("#75e0bd")
const GOLD:=Color("#f9c58a")
const WHITE:=Color("#f8f6fc")
const INK:=Color("#dfdeea")
const MUTED:=Color("#aaaaba")
const DIM:=Color("#8f8fa6")
const BLACK:=Color("#220e18")
const CLEAR:=Color.TRANSPARENT
const MID:=HORIZONTAL_ALIGNMENT_CENTER
const END:=HORIZONTAL_ALIGNMENT_RIGHT
const START:=HORIZONTAL_ALIGNMENT_LEFT
const PATHS:={
	"market":"<path d='M4 11v9h16v-9M3 9l2-6h14l2 6c0 4-6 4-6 0 0 4-6 4-6 0 0 4-6 4-6 0zM9 20v-5h6v5'/>",
	"tag":"<path d='M3 4v8l9 9 9-9-9-9H4a1 1 0 0 0-1 1z'/><circle cx='8' cy='8' r='1.5'/>",
	"order":"<path d='M4 15l8-8 8 8M4 9l8-7 8 7M7 20l5-5 5 5'/>",
	"jobs":"<rect x='2' y='7' width='20' height='14' rx='2'/><path d='M8 7V4h8v3M2 12q10 3 20 0M12 12v4'/>",
	"crew":"<circle cx='9' cy='8' r='4'/><path d='M2 20v-1a6 6 0 0 1 6-5h2a6 6 0 0 1 6 5v1M16 5a4 4 0 0 1 0 7m2 3a5 5 0 0 1 4 5'/>",
	"duo":"<path d='M9 14l6-6m-2-2 2-2a4 4 0 1 1 6 6l-4 4a4 4 0 0 1-5.8 0M11 18l-2 2a4 4 0 1 1-6-6l4-4a4 4 0 0 1 5.8 0'/>",
	"ledger":"<path d='M5 2h14v20l-4-3-3 3-3-3-4 3zM9 7h6M9 11h6M9 15h3'/>",
	"chat":"<path d='M21 15a3 3 0 0 1-3 3h-8l-6 4v-4a3 3 0 0 1-2-3V6a3 3 0 0 1 3-3h13a3 3 0 0 1 3 3zM7 9h10M7 13h7'/>",
	"rules":"<path d='M12 2l9 4v5c0 5-4 9-9 11-5-2-9-6-9-11V6zM12 7v5M12 16v.2'/>",
	"arrow":"<path d='M3 12h17M13 5l7 7-7 7'/>",
	"open":"<path d='M5 19 19 5M6 5h13v13'/>",
	"next":"<path d='M9 5l7 7-7 7'/>","prev":"<path d='M15 5l-7 7 7 7'/>","down":"<path d='M5 9l7 7 7-7'/>",
	"plus":"<path d='M4 12h16M12 4v16'/>","minus":"<path d='M4 12h16'/>",
	"close":"<path d='M5 5l14 14M19 5 5 19'/>",
	"lock":"<rect x='5' y='10' width='14' height='11' rx='2'/><path d='M8 10V7a4 4 0 0 1 8 0v3M12 15v2'/>",
	"wallet":"<path d='M4 4h14v4M5 4c-4 0-4 4 0 4h16v13H5a3 3 0 0 1-3-3V6'/><path d='M21 12h-5a2.5 2.5 0 0 0 0 5h5'/>",
	"search":"<circle cx='10.5' cy='10.5' r='7.5'/><path d='M16 16l5 5'/>",
	"filter":"<path d='M3 7h4m4 0h10M3 17h10m4 0h4'/><circle cx='9' cy='7' r='2.3'/><circle cx='15' cy='17' r='2.3'/>",
	"sort":"<path d='M6 3v18m-4-4 4 4 4-4M12 5h9M12 10h7M12 15h5'/>",
	"check":"<path d='M4 12l5 5L20 6'/>",
	"ok":"<circle cx='12' cy='12' r='9'/><path d='M8 12l3 3 5-6'/>",
	"info":"<circle cx='12' cy='12' r='9'/><path d='M12 11v5M12 7.5v.1'/>",
	"clock":"<circle cx='12' cy='12' r='9'/><path d='M12 6v6l4 2'/>",
	"person":"<circle cx='12' cy='7' r='4'/><path d='M4 21v-2a6 6 0 0 1 6-5h4a6 6 0 0 1 6 5v2'/>",
	"chart":"<path d='M3 3v17h18M7 15l5-6 4 3 5-7'/>",
	"mail":"<rect x='2' y='5' width='20' height='14' rx='2'/><path d='M3 7l9 7 9-7'/>",
	"send":"<path d='M2 10l20-8-8 20-3-9-9-3zM11 13 22 2'/>",
	"reset":"<path d='M4 11a8 8 0 1 1 2 7M4 5v6h6'/>",
	"coin":"<circle cx='12' cy='12' r='9'/><path d='M12 5v14m3-10h-4a2 2 0 0 0 0 4h2a2 2 0 0 1 0 4H9'/>",
	"history":"<path d='M3 12a9 9 0 1 1 2 6M3 5v7h6M12 7v5l4 2'/>",
	"edit":"<path d='M14 5l4 4M4 16 17 3l4 4L8 20l-5 1z'/>",
	"flag":"<path d='M5 21V4c6-4 8 4 15 0v10c-6 4-9-4-15 0'/>",
	"star":"<path d='M12 2l3 6 7 1-5 5 1 7-6-3-6 3 1-7-5-5 7-1z'/>",
	"eye":"<path d='M2 12q10-14 20 0-10 14-20 0z'/><circle cx='12' cy='12' r='3'/>",
	"basket":"<path d='M3 4h3l3 12h10l3-9H8M10 20v.2M18 20v.2'/>",
	"pin":"<path d='M19 10c0 5-7 11-7 11S5 15 5 10a7 7 0 1 1 14 0z'/><circle cx='12' cy='10' r='2'/>",
	"calendar":"<rect x='3' y='5' width='18' height='16' rx='2'/><path d='M7 3v4M17 3v4M3 10h18M8 15h3'/>",
	"grid":"<path d='M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z'/>"
}
static var svgs:Dictionary={}

static func rect(p:Control,c:Control,x:float,y:float,w:float,h:float)->void:
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(c)
	c.position=Vector2(roundf(x),roundf(y))
	c.size=Vector2(maxf(1,roundf(w)),maxf(1,roundf(h)))

static func style(bg:Color,edge:Color=CLEAR,r:int=12,thickness:int=1)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=edge
	s.set_border_width_all(thickness if edge.a>0.0 else 0)
	s.set_corner_radius_all(r)
	s.corner_detail=10
	s.set_content_margin_all(0)
	return s

static func block(p:Control,x:float,y:float,w:float,h:float,bg:Color=CARD,edge:Color=CLEAR,r:int=12)->Panel:
	var c:=Panel.new()
	c.add_theme_stylebox_override("panel",style(bg,edge,r))
	rect(p,c,x,y,w,h)
	return c

static func txt(p:Control,s:String,x:float,y:float,w:float,h:float,px:int=20,col:Color=INK,strong:bool=false,al:int=START)->Label:
	var c:=Label.new()
	c.text=s
	c.clip_text=true
	c.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	c.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	c.horizontal_alignment=al as HorizontalAlignment
	c.add_theme_font_override("font",Bold if strong else Regular)
	c.add_theme_font_size_override("font_size",px)
	c.add_theme_color_override("font_color",col)
	rect(p,c,x,y,w,h)
	return c

static func prose(p:Control,s:String,x:float,y:float,w:float,h:float,px:int=19,col:Color=MUTED,strong:bool=false)->Label:
	var c:=txt(p,s,x,y,w,h,px,col,strong)
	c.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	c.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	c.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	c.add_theme_constant_override("line_spacing",5)
	return c

static func pic(p:Control,t:Texture2D,x:float,y:float,w:float,h:float)->TextureRect:
	var c:=TextureRect.new()
	c.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	c.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	c.texture=t
	rect(p,c,x,y,w,h)
	return c

static func badge(p:Control,elo:int,x:float,y:float,d:float)->TextureRect:
	return pic(p,Badge.texture(elo),x,y,d,d)

static func ico(p:Control,name:String,x:float,y:float,d:float,col:Color=MUTED)->TextureRect:
	var key:=name
	if not svgs.has(key):
		var raw:String="<svg xmlns='http://www.w3.org/2000/svg' width='96' height='96' viewBox='0 0 24 24' stroke='#ffffff' fill='none' stroke-linecap='round' stroke-linejoin='round' stroke-width='1.75'>"+str(PATHS.get(name,PATHS.info))+"</svg>"
		var image:=Image.new()
		if image.load_svg_from_string(raw)==OK: svgs[key]=ImageTexture.create_from_image(image)
	var node:=pic(p,svgs.get(key),x,y,d,d)
	node.modulate=col
	return node

static func art(p:Control,kind:String,x:float,y:float,w:float,h:float,color:Color=HOT,data:Array=[])->Control:
	var c:=Drawing.new()
	c.mode=kind
	c.col=color
	c.data=data
	rect(p,c,x,y,w,h)
	return c

static func line(p:Control,x:float,y:float,w:float,col:Color=LINE)->void:
	block(p,x,y,w,1,col,CLEAR,0)

static func hit(p:Control,x:float,y:float,w:float,h:float,tip:String,cb:Callable,bg:Color=CLEAR,edge:Color=CLEAR,hover:Color=HOV,r:int=10)->Button:
	var b:=Button.new()
	b.tooltip_text=tip
	b.accessibility_name=tip
	b.flat=false
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal",style(bg,edge,r))
	b.add_theme_stylebox_override("hover",style(hover,edge,r))
	b.add_theme_stylebox_override("pressed",style(hover.darkened(0.13),edge,r))
	b.add_theme_stylebox_override("disabled",style(RISE,CLEAR,r))
	b.add_theme_stylebox_override("focus",style(CLEAR,ICE,r,2))
	rect(p,b,x,y,w,h)
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	if cb.is_valid(): b.pressed.connect(cb)
	else:
		b.disabled=true
		b.mouse_default_cursor_shape=Control.CURSOR_ARROW
	return b

static func btn(p:Control,title:String,x:float,y:float,w:float,h:float,cb:Callable,kind:String="line",ic:String="",px:int=20)->Button:
	var active:=cb.is_valid()
	var colors:Array={"line":[RISE,LINE,HOV,WHITE],"hot":[HOT,CLEAR,HOT2,BLACK],"soft":[PINK,PINKEDGE,Color("#4c2a3c"),HOT2],"plain":[CLEAR,CLEAR,HOV,MUTED],"sub":[WELL,LINE,RISE,INK],"warn":[CLEAR,PINKEDGE,PINK,HOT2],"mint":[TEAL,CLEAR,TEAL.lightened(.10),BLACK]}[kind]
	var b:=hit(p,x,y,w,h,title,cb,colors[0],colors[1],colors[2])
	var ink:Color=colors[3] if active else DIM
	var off:=0.0
	if not ic.is_empty():
		var length:=Bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var ix:=maxf(12.,(w-length-34)*.5)
		ico(b,ic,ix,(h-23)/2,23,ink)
		off=30
	txt(b,title,6+off,0,w-12-off,h,px,ink,true,MID)
	return b

static func small(p:Control,ic:String,tip:String,x:float,y:float,d:float,cb:Callable,plain:bool=false)->Button:
	var b:=hit(p,x,y,d,d,tip,cb,CLEAR if plain else RISE,CLEAR if plain else LINE)
	ico(b,ic,(d-22)/2,(d-22)/2,22,INK if cb.is_valid() else DIM)
	return b

static func chip(p:Control,label:String,x:float,y:float,w:float,col:Color,px:int=17,h:int=34)->Control:
	var c:=block(p,x,y,w,h,Color(col,.105),CLEAR,8)
	txt(c,label,4,0,w-8,h,px,col,true,MID)
	return c

static func field(p:Control,value:String,placeholder:String,x:float,y:float,w:float,h:float,cb:Callable,ic:String="",px:int=20)->LineEdit:
	var f:=LineEdit.new()
	f.placeholder_text=placeholder
	f.accessibility_name=placeholder
	f.text=value
	f.clear_button_enabled=true
	var left:=52 if ic!="" else 18
	for key in ["normal","focus","read_only"]:
		var s:=style(WELL,HOT if key=="focus" else LINE,10)
		s.content_margin_left=left
		s.content_margin_right=14
		f.add_theme_stylebox_override(key,s)
	f.add_theme_font_override("font",Regular)
	f.add_theme_font_size_override("font_size",px)
	f.add_theme_color_override("font_color",WHITE)
	f.add_theme_color_override("caret_color",HOT)
	f.add_theme_color_override("font_placeholder_color",DIM)
	rect(p,f,x,y,w,h)
	f.mouse_filter=Control.MOUSE_FILTER_STOP
	if not ic.is_empty(): ico(p,ic,x+16,y+(h-23)*.5,23,DIM)
	if cb.is_valid(): f.text_submitted.connect(cb)
	return f

static func option(p:Control,items:Array,selected:int,x:float,y:float,w:float,h:float,cb:Callable,px:int=19)->OptionButton:
	var o:=OptionButton.new()
	o.fit_to_longest_item=false
	for i in items: o.add_item(str(i))
	o.select(selected)
	o.clip_text=true
	for key in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		var s:=style(WELL if key=="normal" else RISE,ICE if key=="focus" else LINE,10)
		s.content_margin_left=17
		s.content_margin_right=36
		o.add_theme_stylebox_override(key,s)
	o.add_theme_icon_override("arrow",ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8)))
	o.add_theme_font_override("font",Bold)
	o.add_theme_font_size_override("font_size",px)
	o.add_theme_color_override("font_color",INK)
	var popup:=o.get_popup()
	popup.add_theme_font_override("font",Regular)
	popup.add_theme_font_size_override("font_size",20)
	popup.add_theme_color_override("font_color",INK)
	popup.add_theme_stylebox_override("panel",style(RISE,LINE,10,1))
	popup.add_theme_constant_override("v_separation",15)
	rect(p,o,x,y,w,h)
	o.mouse_filter=Control.MOUSE_FILTER_STOP
	ico(p,"down",x+w-34,y+(h-18)/2,18,MUTED)
	o.item_selected.connect(cb)
	return o

static func fmt(n:int)->String:
	var s:=str(absi(n))
	var i:=s.length()-3
	while i>0:
		s=s.insert(i," ")
		i-=3
	return ("−" if n<0 else "")+s

static func usd(n:int)->String:
	return ("−" if n<0 else "")+"$"+fmt(absi(n))

static func pair(p:Control,key:String,val:String,x:float,y:float,w:float,ink:Color=WHITE,px:int=20)->void:
	txt(p,key,x,y,w*.67,36,px,MUTED)
	txt(p,val,x+w*.4,y,w*.6,36,px,ink,true,END)

static func stat(p:Control,key:String,val:String,x:float,y:float,w:float,ink:Color=WHITE,px:int=28)->void:
	txt(p,key,x,y,w,30,18,MUTED)
	txt(p,val,x,y+32,w,42,px,ink,true)

static func pager(p:Control,x:float,y:float,w:float,page:int,per:int,total:int,cb:Callable)->void:
	var pages:=maxi(1,ceili(float(total)/per))
	txt(p,("%d–%d из %d"%[page*per+1,mini(total,(page+1)*per),total]) if total else "Нет записей",x,y,w*.6,42,18,MUTED)
	txt(p,"%d / %d"%[page+1,pages],x+w-224,y,110,42,18,INK,true,END)
	small(p,"prev","Назад",x+w-95,y,42,cb.bind(page-1) if page>0 else Callable())
	small(p,"next","Далее",x+w-42,y,42,cb.bind(page+1) if page+1<pages else Callable())

static func bar(p:Control,x:float,y:float,w:float,ratio:float,col:Color=TEAL,h:int=9)->void:
	block(p,x,y,w,h,LINE,CLEAR,h/2)
	if ratio>0: block(p,x,y,maxf(h,w*clampf(ratio,0.,1.)),h,col,CLEAR,h/2)


static func message(p:Control,title:String,detail:String,button:String,cb:Callable)->void:
	var surface:=block(p,0,0,p.size.x,900,CARD,LINE,17)
	var m:=p.size.x*.5
	ico(surface,"info",m-32,250,64,ICE)
	txt(surface,title,34,350,p.size.x-68,66,33,WHITE,true,MID)
	var desc:=prose(surface,detail,m-460,441,920,146,21)
	desc.horizontal_alignment=MID
	if cb.is_valid():btn(surface,button,m-213,610,426,65,cb,"hot","arrow")

static func enable_hot(b:Button,enabled:bool)->void:
	b.disabled=not enabled
	for child in b.get_children():
		if child is Label:child.add_theme_color_override("font_color",BLACK if enabled else MUTED)
		elif child is TextureRect: child.modulate=BLACK if enabled else MUTED
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
