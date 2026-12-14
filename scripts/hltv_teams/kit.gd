extends RefCounted

const REG = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const DISPLAY = preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
const BG := Color("#090f19")
const CARD := Color("#111c2a")
const HIGH := Color("#19293c")
const DARK := Color("#0d1724")
const LINE := Color("#26374a")
const WHITE := Color("#f1f6fc")
const INK := Color("#d1dce9")
const MUTED := Color("#9cabc0")
const DIM := Color("#788ea8")
const SKY := Color("#78c4ff")
const BLUE := Color("#429ef9")
const SELECTED := Color("#173654")
const GREEN := Color("#62e2b3")
const RED := Color("#ff8c92")
const GOLD := Color("#f8c46e")
const CLEAR := Color(0,0,0,0)
const MID := HORIZONTAL_ALIGNMENT_CENTER
const END := HORIZONTAL_ALIGNMENT_RIGHT
const START := HORIZONTAL_ALIGNMENT_LEFT
const PATHS := {
	"search":"<circle cx='10.6' cy='10.6' r='7.4'/><path d='M16 16l5.5 5.5'/>",
	"open":"<path d='M5 19 19 5M6.5 5H19v12.5'/>",
	"chev":"<path d='m9 5 7 7-7 7'/>",
	"prev":"<path d='m15 5-7 7 7 7'/>",
	"arrow":"<path d='M3 12h17M13 5l7 7-7 7'/>",
	"down":"<path d='m5 9 7 7 7-7'/>",
	"lock":"<rect x='4' y='10' width='16' height='11' rx='2.5'/><path d='M7 10V7a5 5 0 0 1 10 0v3M12 14v3'/>",
	"crown":"<path d='m2 6 5 4 5-7 5 7 5-4-3 11H5z M6 21h12'/>",
	"cup":"<path d='M7 3h10v6c0 3-2 6-5 6s-5-3-5-6ZM7 5H3v2c0 3 2 5 5 5M17 5h4v2c0 3-2 5-5 5M12 15v6m-5 0h10'/>",
	"sort":"<path d='M6 4v16m-3-3 3 3 3-3M11 6h10M11 11h7M11 16h4'/>",
	"list":"<path d='M3 5h1M3 12h1M3 19h1M9 5h12M9 12h12M9 19h12' stroke-width='2.2'/>",
	"grid":"<rect x='3' y='3' width='7' height='7' rx='1.5'/><rect x='14' y='3' width='7' height='7' rx='1.5'/><rect x='3' y='14' width='7' height='7' rx='1.5'/><rect x='14' y='14' width='7' height='7' rx='1.5'/>",
	"team":"<circle cx='9' cy='8' r='4'/><path d='M2 20v-1a7 5 0 0 1 14 0v1M16 4a4 4 0 0 1 0 8M18 15a5 5 0 0 1 4 5'/>",
	"paper":"<path d='M14 3H5v18h14V8z M14 3v6h5 M9 13h6m-6 4h4'/>",
	"market":"<path d='M3 7h17m-4-4 4 4-4 4 M21 17H4m4-4-4 4 4 4'/>",
	"info":"<circle cx='12' cy='12' r='9'/><path d='M12 11v5m0-9v.4' stroke-width='2.2'/>",
	"calendar":"<rect x='3' y='5' width='18' height='16' rx='2'/><path d='M8 3v4m8-4v4M3 10h18m-14 4h2m3 0h2m3 0h1m-11 3h2m3 0h2'/>",
	"note":"<path d='M9 18V5l11-2v13M9 9l11-2'/><ellipse cx='6' cy='18' rx='3' ry='2.5'/><ellipse cx='17' cy='16' rx='3' ry='2.5'/>",
	"refresh":"<path d='M20.5 10a8.6 8.6 0 1 0-.8 6M21 4v6h-6'/>",
	"cross":"<path d='m6 6 12 12M6 18 18 6'/>",
	"shield":"<path d='M12 2 3 5v6c0 5 4 9 9 11 5-2 9-6 9-11V5z M8 12l3 3 5-6'/>",
	"brand":"<path fill='currentColor' stroke='none' d='M2 2H10L3 22H-5ZM13 2h6l-7 20H6ZM22 2h4l-7 20h-4Z' transform='translate(4 0) scale(.8 1)'/>",
}
static var _icons := {}
static func place(c: Control,x: float,y: float,w: float,h: float) -> void:
	c.position = Vector2(roundf(x),roundf(y))
	c.size = Vector2(maxf(0,roundf(w)),maxf(0,roundf(h)))

static func skin(bg: Color,stroke: Color=CLEAR,r: int=0,st: int=1) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=stroke
	s.set_border_width_all(st if stroke.a>0 else 0)
	s.set_corner_radius_all(r)
	s.corner_detail=10
	s.anti_aliasing=r>0
	return s

static func block(p: Control,x: float,y: float,w: float,h: float,bg: Color,stroke: Color=CLEAR,r: int=0) -> Panel:
	var c:=Panel.new()
	p.add_child(c)
	place(c,x,y,w,h)
	c.add_theme_stylebox_override("panel",skin(bg,stroke,r))
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return c

static func txt(p: Control,value: String,x: float,y: float,w: float,h: float,px: int=18,color: Color=INK,strong: bool=false,align: int=START) -> Label:
	var c:=Label.new()
	c.text=value
	c.clip_text=true
	c.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	c.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	c.horizontal_alignment=align as HorizontalAlignment
	c.add_theme_font_override("font",BOLD if strong else REG)
	c.add_theme_font_size_override("font_size",px)
	c.add_theme_color_override("font_color",color)
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(c)
	place(c,x,y,w,h)
	return c

static func pic(p: Control,texture: Texture2D,x: float,y: float,w: float,h: float) -> TextureRect:
	var c:=TextureRect.new()
	c.texture=texture
	c.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	c.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(c)
	place(c,x,y,w,h)
	return c

static func icon(p: Control,key: String,x: float,y: float,extent: float,color: Color=INK) -> TextureRect:
	if not _icons.has(key):
		var svg: String="<svg xmlns='http://www.w3.org/2000/svg' width='72' height='72' viewBox='0 0 24 24'><g stroke='white' stroke-width='1.85' stroke-linecap='round' stroke-linejoin='round' fill='none'>"+str(PATHS[key]).replace("currentColor","white")+"</g></svg>"
		var image:=Image.new()
		image.load_svg_from_string(svg)
		_icons[key]=ImageTexture.create_from_image(image)
	var c:=pic(p,_icons[key],x,y,extent,extent)
	c.modulate=color
	return c

static func btn(p: Control,tip: String,x: float,y: float,w: float,h: float,cb: Callable,bg: Color=CLEAR,stroke: Color=CLEAR,r: int=8,hover: Color=HIGH) -> Button:
	var c:=Button.new()
	p.add_child(c)
	c.tooltip_text=tip
	c.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	c.clip_text=true
	c.add_theme_stylebox_override("normal",skin(bg,stroke,r))
	c.add_theme_stylebox_override("hover",skin(hover,stroke,r))
	c.add_theme_stylebox_override("pressed",skin(SELECTED,SKY,r))
	c.add_theme_stylebox_override("focus",skin(CLEAR,SKY,r,2))
	c.add_theme_stylebox_override("disabled",skin(bg,stroke,r))
	if cb.is_valid(): c.pressed.connect(cb)
	place(c,x,y,w,h)
	return c

static func hit(p: Control,tip: String,x: float,y: float,w: float,h: float,cb: Callable) -> Button:
	return btn(p,tip,x,y,w,h,cb,CLEAR,CLEAR,6,Color(0.56,0.8,1,0.08))

static func wipe(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

static func number(d: Dictionary,key: String) -> String:
	if d.get(key)==null or (key=="rank" and int(d[key])<1): return "—"
	return str(int(d[key]))

static func role(elo: int) -> String:
	return "%d ELO"%elo if elo>=100 else "Нет рейтинга FACEIT"

