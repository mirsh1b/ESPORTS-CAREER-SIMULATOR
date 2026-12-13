extends Control
# Native UI glyphs and clearly labelled text plates for missing optional art.
# Never fetch remote images or present a made-up item as a catalog photograph.
const PATHS := {
	"market":"M3 9 5 4h14l2 5M3 9v1a3 3 0 0 0 6 0 3 3 0 0 0 6 0 3 3 0 0 0 6 0V9H3M5 13v7h14v-7m-9 7v-5h4v5",
	"owned":"M3 5h4v14H3zM10 5h4v14h-4zM16 6l4-1 2 13-4 1zM4 9h2m5 0h2",
	"inventory":"M3 5h18v4H3zM5 9v11h14V9M10 13h4",
	"peer":"M4 8h16l-4-4M20 16H4l4 4",
	"my_listings":"M3 5h10l8 8-8 8-10-10zM8 9a1 1 0 1 0 0 .1",
	"cases":"M2 8h20v12H2zM8 8V5h8v3M2 12h20m-16-2v5m12-5v5",
	"offers":"M3 5h18v14H3zM3 6l9 7 9-7",
	"history":"M3 11a9 9 0 1 1 2 7M3 5v6h6m3-4v5l4 2",
	"filter":"M3 7h3m5 0h10M3 17h10m5 0h3M6 4h5v6H6zM13 14h5v6h-5z",
	"grid":"M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z",
	"list":"M4 6h1m4 0h11M4 12h1m4 0h11M4 18h1m4 0h11",
	"search":"M17 10a7 7 0 1 1-14 0 7 7 0 0 1 14 0m-2 5 6 6",
	"wallet":"M20 9V6H3v14h17v-4M3 6l13-3v3M21 10h-7v5h7z",
	"stack":"M12 2 1 8l11 6 11-6zM2 13l10 5 10-5M2 17l10 5 10-5",
	"check":"M5 12l5 5L20 6",
	"previous":"M15 5l-7 7 7 7",
	"next":"M9 5l7 7-7 7",
	"clear":"M6 6l12 12M6 18 18 6"
}
static var _icons: Dictionary = {}

static func icon(key: String,pixels: int=20) -> Texture2D:
	var token := "%s:%d"%[key,pixels]
	if not _icons.has(token):
		var raw := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>'%[pixels,pixels,PATHS[key]]
		var image := Image.new()
		if image.load_svg_from_string(raw)!=OK: return null
		_icons[token]=ImageTexture.create_from_image(image)
	return _icons[token]

var tint: Color
var family: String
var variant: int
var has_star: bool

func _init(item: Dictionary,favorite_control: bool=false) -> void:
	has_star=favorite_control
	tint=Color(str(item.get("color","#66c0f4")))
	family=str(item.get("weapon","")).strip_edges()
	variant=posmod(family.hash(),4)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true

func _draw() -> void:
	if size.x<2 or size.y<2: return
	var dark := Color("#121820").lerp(tint,0.07)
	var accent := dark.lerp(tint,0.34)
	var bright := dark.lerp(tint,0.17)
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]),PackedColorArray([bright,dark,accent,dark]))
	var half := size*0.5
	var extent := minf(half.x,half.y*1.7)
	# Abstract inventory stationery only. Same family/category = same motif.
	for side: int in [-1,1]:
		var start := Vector2(0,size.y) if side<0 else Vector2(size.x,0)
		var heading := PI*1.5 if side<0 else PI*0.5
		if variant in [0,2]:
			var center := start+Vector2(0,-side*extent*0.12)
			for i in 5:
				draw_arc(center,extent*(0.39+i*0.12),heading,heading+PI*0.5,20,Color(tint,0.24),maxf(1,extent*0.015),true)
		if variant in [1,2,3]:
			var shift := Vector2(-extent*(0.36 if variant==1 else 0.62),extent*0.95)*side
			for i in 4:
				var p := start-Vector2(1,0)*side*extent*(0.15*i-0.15)
				draw_line(p,p+shift,Color(tint,0.20),maxf(1,extent*0.034),true)
		if variant==3:
			for i in 4:
				for j in 3:
					draw_circle(start-Vector2(side*extent*(0.68+i*0.08),-side*extent*(0.09+0.08*j)),maxf(1,extent*0.013),Color(tint,0.65))
	var font := get_theme_default_font()
	var large := size.x>244 and size.y>=130
	var small := size.x<115 or size.y<48
	var cap := "НЕТ ИЗОБРАЖЕНИЯ" if large else "ПРЕВЬЮ"
	var letter := 16 if large else (10 if small else 12)
	var token_width := maxf(1.0,size.x-8.0)
	var safe_width := token_width-(58.0 if has_star else 12.0)
	var display := family if not family.is_empty() else "CS2"
	var scale := clampi(roundi(extent*0.39),13,42)
	while scale>12 and font.get_string_size(display,HORIZONTAL_ALIGNMENT_LEFT,-1,scale).x>safe_width: scale-=1
	if size.y>=44:
		draw_string(font,Vector2(4,half.y+float(scale)*0.20-4),display,HORIZONTAL_ALIGNMENT_CENTER,token_width,scale,tint.lightened(0.60))
	var y := half.y+float(letter)*0.32 if size.y<44 else half.y+float(scale)*0.27+letter
	draw_string(font,Vector2(4,minf(y,size.y-3)),cap,HORIZONTAL_ALIGNMENT_CENTER,token_width,letter,Color("#d4ddea"))
