extends RefCounted

# Editable source for the launcher's monochrome glyphs. Rasterize each used
# symbol once at 4x resolution; do not generate or poll anything per frame.
const PATHS := {
	"copy": "M9 8H21V21H9ZM15 5V3H3V16H6",
	"home": "M3 11L12 3 21 11V21H15V14H9V21H3Z",
	"news": "M5 4H20V18C20 20 19 21 17 21H5C3 21 2 20 2 18V8H5ZM5 8V17M9 8H16M9 12H16M9 16H13",
	"services": "M2 13H7L10 4 14 20 17 11 19 13H22",
	"screens": "M8 5L10 2H15L17 5H20Q22 5 22 7V18Q22 20 20 20H4Q2 20 2 18V7Q2 5 4 5ZM16 12A4 4 0 1 1 8 12A4 4 0 1 1 16 12",
	"settings": "M4 5H11M17 5H20M4 12H6M12 12H20M4 19H13M19 19H20M16 5A2.5 2.5 0 1 1 11 5A2.5 2.5 0 1 1 16 5M11 12A2.5 2.5 0 1 1 6 12A2.5 2.5 0 1 1 11 12M18 19A2.5 2.5 0 1 1 13 19A2.5 2.5 0 1 1 18 19",
	"users": "M12 8A4 4 0 1 1 4 8A4 4 0 1 1 12 8M2 20V18Q2 14 6 14H10Q14 14 14 18V20M16 4Q22 8 16 12M18 14Q22 15 22 19V20",
	"switch": "M3 7H20L16 3M21 17H4L8 21",
	"logout": "M12 3H5Q3 3 3 5V19Q3 21 5 21H12M9 12H21M16 7L21 12L16 17",
	"refresh": "M20.5 4V10H14.5M20.3 10A8.5 8.5 0 0 0 5 7M3.5 20V14H9.5M3.7 14A8.5 8.5 0 0 0 19 17",
	"shield": "M12 2L21 6V12Q21 17 12 22Q3 17 3 12V6ZM8 12L11 15 16 9",
	"folder": "M2 18V6Q2 4 4 4H10L12 7H20Q22 7 22 9V18Q22 20 20 20H4Q2 20 2 18M2 10H22",
	"box": "M3 7L12 2 21 7 21 17 12 22 3 17ZM3 7L12 12 21 7M12 12V22M7.5 4.5L16.5 9.5",
	"logs": "M5 2H14L20 8V22H5ZM14 2V8H20M9 12H16M9 16H15",
	"cpu": "M6 5H18Q19 5 19 6V18Q19 19 18 19H6Q5 19 5 18V6Q5 5 6 5ZM9 9H15V15H9ZM9 2V5M15 2V5M9 19V22M15 19V22M2 9H5M2 15H5M19 9H22M19 15H22",
	"down": "M6 9L12 15 18 9",
	"right": "M5 12H20M14 6L20 12 14 18",
	"diag": "M5 19L19 5M7 5H19V17",
	"clock": "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12M12 7V12L16 14",
	"cup": "M6 3H18V9C18 14 15 16 12 16C9 16 6 14 6 9ZM6 5H2V7Q2 12 7 12M18 5H22V7Q22 12 17 12M12 16V20M8 21H16",
	"check": "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12M8 12L11 15 16 9",
	"done": "M4 12L10 18 20 6",
	"cloud": "M7 18Q2 18 2 13Q2 9 6 9Q9 1 15 5Q17 6 18 10Q22 11 22 14Q22 18 18 18ZM12 10V15M9 13L12 16L15 13",
	"play": "M5 2L22 12 5 22Z",
	"pause": "M5 3H10V21H5ZM14 3H19V21H14Z",
	"save": "M4 20V5Q4 3 6 3H16L21 8V19Q21 21 19 21H6Q4 21 4 20M8 3V9H16V3M8 21V13H17V21",
	"download": "M12 2V16M6 10L12 16 18 10M3 17V21H21V17",
	"stop": "M6 6H18V18H6Z",
	"close": "M6 6L18 18M6 18L18 6",
}
static var _cache: Dictionary = {}

static func get_icon(id: String) -> Texture2D:
	if id.is_empty() or not PATHS.has(id): return null
	if _cache.has(id): return _cache[id]
	var shape := 'fill="#fff"' if id in ["play", "pause", "stop"] else 'stroke="#fff" fill="none" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round"'
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="%s" %s/></svg>' % [PATHS[id], shape]
	var image := Image.new()
	if image.load_svg_from_string(svg, 4.0) != OK: return null
	var texture := ImageTexture.create_from_image(image)
	_cache[id] = texture
	return texture

