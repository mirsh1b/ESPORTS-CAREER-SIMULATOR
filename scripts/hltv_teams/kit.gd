extends RefCounted

const REG = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const DISPLAY = preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
const BG := Color("#0b111a")
const CARD := Color("#131e2c")
const HIGH := Color("#1b2a3c")
const DARK := Color("#101a27")
const LINE := Color("#293a50")
const WHITE := Color("#f4f8ff")
const INK := Color("#d5e0ee")
const MUTED := Color("#9eafc5")
const DIM := Color("#7e94af")
const SKY := Color("#6dbbff")
const BLUE := Color("#399fff")
const SELECTED := Color("#1a3959")
const GREEN := Color("#62deb0")
const RED := Color("#fa8b90")
const GOLD := Color("#ffce76")
const CLEAR := Color(0,0,0,0)
const MID := HORIZONTAL_ALIGNMENT_CENTER
const END := HORIZONTAL_ALIGNMENT_RIGHT
const START := HORIZONTAL_ALIGNMENT_LEFT
const PATHS := {
	"clock":"<circle cx='12' cy='12' r='9'/><path d='M12 6v6l4 2'/>",
	"coach":"<rect x='2' y='3' width='20' height='14' rx='2'/><path d='m8 21 4-4 4 4M6 13l4-4 3 2 5-5m-4 0h4v4'/>",
	"stats":"<path d='M4 20v-8M12 20V4m8 16V9' stroke-width='3'/>",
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
	c.accessibility_name=tip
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
	return grouped(elo)+" ELO" if elo>=100 else "Нет рейтинга FACEIT"

static func grouped(n:int)->String:
	var value:=str(n)
	for i in range(value.length()-3,0,-3): value=value.insert(i," ")
	return value


# Reference gutters follow the real browser workspace at every window size.
static func content_width(view_width: float) -> float:
	return minf(view_width - 104.0, minf(view_width * 0.95, 3030.0))

static var _veils: Dictionary = {}

static func veil(p: Control, vertical: bool = false) -> TextureRect:
	if not _veils.has(vertical):
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.32, 0.62, 1.0])
		ramp.colors = PackedColorArray([Color("#0c192c"), Color("#0d213af7"), Color("#102b4c9e"), Color("#10233a65")])
		if vertical:
			ramp.colors = PackedColorArray([Color("#0a142100"), Color("#0a142100"), Color("#0b152248"), Color("#0b1522ff")])
		var layer := GradientTexture2D.new()
		layer.gradient = ramp
		layer.fill_to = Vector2.DOWN if vertical else Vector2.RIGHT
		_veils[vertical] = layer
	var view := pic(p, _veils[vertical], 0, 0, 1, 1)
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return view

static func backdrop(p: Control, art: Texture2D) -> void:
	if art != null:
		var photo := pic(p, art, 0, 0, 1, 1)
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil(p)
	var marks := Control.new()
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(marks)
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marks.draw.connect(_stripes.bind(marks))
	marks.resized.connect(marks.queue_redraw)

static func _stripes(canvas: Control) -> void:
	var w := canvas.size.x
	var h := canvas.size.y
	for stripe in [[0.67,0.79,0.15],[0.81,0.86,0.15],[0.87,0.872,0.43],[0.993,1.3,0.61]]:
		var x := w * float(stripe[0])
		var end := w * float(stripe[1])
		var slant := h * 0.54
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(x,0), Vector2(end,0), Vector2(end-slant,h), Vector2(x-slant,h)]),Color(BLUE,float(stripe[2])))

static func cover(p: Control, texture: Texture2D, fallback: String) -> void:
	if texture != null:
		var view := pic(p,texture,0,0,1,1)
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var initial := txt(p,fallback.left(1),0,0,1,1,56,DIM,true,MID)
		initial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil(p,true)


# Use the alpha of the supplied dark crest on dark HLTV surfaces.
static var _light_crest:Texture2D
static func crest(tag:String,standard:Texture2D)->Texture2D:
	if tag!="NVP": return standard
	if _light_crest==null:
		const PATH:="res://assets/team_marks/spirit.svg"
		if not ResourceLoader.exists(PATH,"Texture2D"): return standard
		var mark:=load(PATH) as Texture2D
		if mark==null: return standard
		var original:=mark.get_image()
		if original==null or original.is_empty(): return standard
		original.convert(Image.FORMAT_RGBA8)
		original.resize(256,256,Image.INTERPOLATE_LANCZOS)
		var bytes:=original.get_data()
		for i in range(0,bytes.size(),4):
			bytes[i]=255
			bytes[i+1]=255
			bytes[i+2]=255
		var white:=Image.create_from_data(256,256,false,Image.FORMAT_RGBA8,bytes)
		white.generate_mipmaps()
		_light_crest=ImageTexture.create_from_image(white)
	return _light_crest
