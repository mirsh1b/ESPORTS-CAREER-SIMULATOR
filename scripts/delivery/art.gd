extends RefCounted

const K = preload("res://scripts/career_home_kit.gd")

# Six individual shop marks, shared by the map, the listings and the receipt.
const MARKS := [
	"<path d='M13 2C14 9 2 11 6 18a7 7 0 0 0 13-4q0-3-2-5l-2 4Q17 6 13 2ZM12 14q-4 5 0 7 4-2 0-7Z'/>",
	"<path d='M3 7q9-8 18 0l-9 15ZM5 10q7-6 14 0'/><circle cx='11' cy='11' r='1'/><circle cx='14' cy='14' r='1'/>",
	"<ellipse cx='12' cy='8' rx='9' ry='5'/><ellipse cx='12' cy='8' rx='3' ry='1.6'/><path d='M3 8v8a9 5 0 0 0 18 0V8M7 15v4'/>",
	"<path d='M14 2 4 14h7l-1 8 10-13h-7z' fill='currentColor'/>",
	"<path d='M18 16A9 9 0 0 1 8 4 9 9 0 1 0 20 16ZM17 3v7m-3.5-3.5h7'/>",
	"<path d='M5 3h14l-1 7a6 6 0 0 1-12 0ZM6 8h12m-6 8v5m-4 0h8'/>"
]
const GLYPHS := {
	"grid":"<path d='M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z'/>",
	"map":"<path d='M3 6l6-3 6 3 6-3v15l-6 3-6-3-6 3ZM9 3v15m6-12v15'/>",
	"list":"<path d='M8 5h13M8 12h13M8 19h13M3 5h.3M3 12h.3M3 19h.3'/>",
	"time":"<circle cx='12' cy='12' r='9'/><path d='M12 7v5l4 2'/>",
	"bag":"<path d='M5 7h14l1.5 14h-17ZM9 10V6a3 3 0 0 1 6 0v4'/>",
	"check":"<path d='M4 13l5 5L20 6'/>",
	"pin":"<path d='M12 22S4 15 4 10a8 8 0 1 1 16 0q0 5-8 12Z'/><circle cx='12' cy='10' r='3'/>"
}
static var _icons := {}

static func icon(parent: Control, key: Variant, color: Color, x: float, y: float, d: float) -> void:
	var cache_key := str(key)+color.to_html()
	if not _icons.has(cache_key):
		var path: String = MARKS[key] if key is int else GLYPHS[key]
		var xml := "<svg xmlns='http://www.w3.org/2000/svg' width='96' height='96' viewBox='0 0 24 24'><g stroke='#%s' fill='none' stroke-linejoin='round' stroke-linecap='round' stroke-width='1.9'>%s</g></svg>"%[color.to_html(false),path.replace("currentColor","#"+color.to_html(false))]
		var img := Image.new()
		if img.load_svg_from_string(xml)!=OK: return
		img.generate_mipmaps()
		_icons[cache_key] = ImageTexture.create_from_image(img)
	K.place(K.texture(parent,_icons[cache_key]),x,y,d,d)

static func photo(parent: Control, id: String, x: float, y: float, w: float, h: float) -> TextureRect:
	var path := "res://assets/delivery/"+id+".webp"
	var pic := K.texture(parent,load(path) if ResourceLoader.exists(path) else null)
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	K.place(pic,x,y,w,h)
	return pic

static func shade(parent: Control, color: Color, vertical: bool) -> void:
	var gradient := GradientTexture2D.new()
	gradient.gradient=Gradient.new()
	gradient.gradient.offsets=PackedFloat32Array([0.0,0.42,0.78,1.0])
	gradient.gradient.colors=PackedColorArray([Color(color,0.06),Color(color,0.04),Color(color,0.78),color])
	gradient.fill_to=Vector2.DOWN if vertical else Vector2.RIGHT
	var overlay := K.texture(parent,gradient)
	overlay.stretch_mode=TextureRect.STRETCH_SCALE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
