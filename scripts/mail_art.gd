extends Control
# Original mailbox glyphs, stamp and folded envelopes. Cache by size and tone;
# never fetch an asset, animate, or redraw per message on the game clock.
static var _icons: Dictionary = {}
const BRAND_SHAPE := """<g stroke='none'>
<rect x='1' y='4' width='22' height='16' rx='3' fill='#c96046'/>
<path d='M1 7l11 8 11-8v10q0 3-3 3H4q-3 0-3-3z' fill='#f78260'/>
<path d='M1.5 18.5L10 11h4l8.5 7.5Q22 20 20 20H4q-2 0-2.5-1.5' fill='#ffac83'/>
<path d='M1 6q.5-2 3-2h16q2.5 0 3 2l-9.5 8q-1.5 1-3 0z' fill='#ffe4c8'/>
<circle cx='20.5' cy='4.7' r='3.2' fill='#fe7a54' stroke='#1b1a19' stroke-width='1.3'/>
</g>"""
const GLYPHS := {
	"message": "<rect x='2.5' y='4.5' width='19' height='15' rx='3'/><path d='M4 7l8 6 8-6'/>",
	"inbox": "<path d='M3 13v5q0 2 2 2h14q2 0 2-2v-5l-3.5-9h-11zM3 13h5a4 4 0 0 0 8 0h5'/>",
	"unread": "<path d='M21 12v5q0 2-2 2H5q-2 0-2-2V7q0-2 2-2h8M3.5 7l8.5 6 4-3'/><circle cx='19.5' cy='5' r='3' fill='currentColor'/>",
	"contract": "<path d='M14 3H6q-2 0-2 2v14q0 2 2 2h11q2 0 2-2v-9zM14 3v6h5M8 13h7m-7 4h4'/>",
	"network": "<circle cx='9' cy='8.5' r='3.7'/><path d='M2 20v-1a7 5 0 0 1 14 0v1M16 5a4 4 0 0 1 0 7m2 3q4 1 4 5'/>",
	"archive": "<rect x='3' y='4' width='18' height='5' rx='1.5'/><path d='M5 9v9q0 2 2 2h10q2 0 2-2V9m-9 4h4'/>",
	"out": "<path d='M4 13v6q0 2 2 2h12q2 0 2-2v-6M12 16V3m-5 5 5-5 5 5'/>",
	"medical": "<path d='M9 3h6v6h6v6h-6v6H9v-6H3V9h6z'/>",
	"security": "<path d='M12 2l8 3v6c0 5-3 8-8 11-5-3-8-6-8-11V5zM9 12l2 2 4-5'/>",
	"finance": "<rect x='3' y='5' width='18' height='14' rx='2'/><path d='M3 10h18M7 15h3'/>",
	"career": "<rect x='2' y='7' width='20' height='13' rx='2'/><path d='M8 7V4h8v3M2 12q10 4 20 0m-10 1v2'/>",
	"reward": "<path d='M4 12h16v9H4zm-1-4h18v4H3zm9 0v13m0-13Q5.5 8 5.5 5c0-4 5-3 6.5 3 2-6 7-7 7-3q0 3-7 3z'/>",
	"read": "<path d='M2 12l5 5L18 6m-7 9 2 2 9-10'/>",
	"clock": "<circle cx='12' cy='12' r='9'/><path d='M12 7v5l4 2'/>",
	"search": "<circle cx='10.2' cy='10.2' r='6.9'/><path d='M15 15l6 6'/>",
	"sort": "<path d='M3 6h13M3 11h10M3 16h6M18 10v10l-3-3m3 3 3-3'/>",
	"filter": "<path d='M3 7h3m5 0h10M3 17h10m5 0h3'/><circle cx='8' cy='7' r='2.5'/><circle cx='16' cy='17' r='2.5'/>",
	"back": "<path d='M20 12H4m7-7-7 7 7 7'/>",
	"prev": "<path d='M15 5l-7 7 7 7'/>",
	"next": "<path d='M9 5l7 7-7 7'/>",
	"open": "<path d='M4 12h16m-7-7 7 7-7 7'/>",
	"check": "<path d='M3 12l6 6L21 5'/>",
	"close": "<path d='M6 6l12 12M6 18 18 6'/>",
}

static func icon(key: String,tint: Color,pixels: int=22) -> Texture2D:
	var hex := "#"+tint.to_html(false)
	var cache_key := "%s%s/%d"%[key,hex,pixels]
	if _icons.has(cache_key): return _icons[cache_key]
	var shape := str(GLYPHS.get(key,GLYPHS.message)).replace("currentColor",hex)
	if key=="brand":
		shape = BRAND_SHAPE
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 24 24' stroke='%s' stroke-width='1.8' fill='none' stroke-linecap='round' stroke-linejoin='round'>%s</svg>"%[pixels,pixels,hex,shape]
	var image := Image.new()
	if image.load_svg_from_string(svg,2.0)!=OK: return null
	image.resize(pixels,pixels,Image.INTERPOLATE_LANCZOS)
	var result := ImageTexture.create_from_image(image)
	_icons[cache_key]=result
	return result

func _init() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _sheet(points: Array,tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),tint)

func _draw() -> void:
	# A perforated postage stamp and an unfolded letter, composed in 350×210.
	var factor:=minf(size.x/350.0,size.y/210.0)
	if factor<=0.0: return
	var origin:=size*0.5
	draw_set_transform(origin,-0.13,Vector2.ONE*factor)
	draw_circle(Vector2.ZERO,97,Color("#ff96650b"))
	draw_arc(Vector2.ZERO,96,0,TAU,104,Color("#ffc49e22"),1.4,true)
	for j in 35:
		var t:=float(j)/35.0
		var point:=Vector2(-172+344*t,44*sin(t*7.7)-7)
		draw_circle(point,1.3,Color("#ffc49e86"))
	for p in [Vector2(-114,-49),Vector2(-137,19),Vector2(103,46),Vector2(130,-56)]:
		draw_line(p-Vector2(5,0),p+Vector2(5,0),Color("#f9bd84"),1.8,true)
		draw_line(p-Vector2(0,5),p+Vector2(0,5),Color("#f9bd84"),1.8,true)
	_sheet([Vector2(-83,-23),Vector2(0,-82),Vector2(83,-23),Vector2(83,71),Vector2(-83,71)],Color("#9a4735"))
	draw_rect(Rect2(-63,-55,126,112),Color("#ffe6c9"))
	draw_rect(Rect2(-49,-39,36,6),Color("#cc7958"))
	for j in 4:
		draw_rect(Rect2(-49,-22+12*j,92 if j<3 else 37,4),Color("#cba58a"))
	_sheet([Vector2(-83,-23),Vector2(24,49),Vector2(-83,71)],Color("#e27954"))
	_sheet([Vector2(83,-23),Vector2(-23,49),Vector2(83,71)],Color("#fc8d60"))
	_sheet([Vector2(-83,71),Vector2(-7,17),Vector2(7,17),Vector2(83,71)],Color("#ffad7d"))
	draw_set_transform(origin+Vector2(80,-41)*factor,0.18,Vector2.ONE*factor)
	draw_rect(Rect2(-21,-25,42,50),Color("#f8ce9f"))
	for side in [-1,1]:
		for i in 7: draw_circle(Vector2(side*21,i*7-21),1.8,Color("#392c26"))
		for i in 6: draw_circle(Vector2(i*7-17.5,side*25),1.8,Color("#392c26"))
	draw_rect(Rect2(-15,-19,30,38),Color("#b85f42"))
	_sheet([Vector2(-11,1),Vector2(11,-11),Vector2(4,11),Vector2(0,3)],Color("#f9d1a3"))
	draw_line(Vector2(0,3),Vector2(8,-7),Color("#b85f42"),1.6,true)
