extends RefCounted
## Pure UI helpers; no singleton or world dependencies.
const FONT = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const BG := Color("#090e19")
const PANEL := Color("#111b2b")
const EDGE := Color("#2a394f")
const INK := Color("#f3f8ff")
const MUTED := Color("#b1c2db")
const ACCENT := Color("#56f5c5")
const BLUE := Color("#74a8ff")
const RAISED := Color("#1b2a40")
const WARM := Color("#ffae76")
const FAINT := Color("#90a5c4")
const CLEAR := Color.TRANSPARENT

# 24 × 24 strokes, rendered once per color/shape in this screen.
const ICONS := {
	"moon": "<path d='M20.5 14A9 9 0 0 1 10 3.5 9 9 0 1 0 20.5 14Z'/>",
	"crest": "<path d='M8 4h13l-3 3H7ZM6 10h11l-3 3H5ZM4 16h13l-3 3H3Z' fill='currentColor' stroke='none'/>",
	"home": "<path d='M3 11l9-8 9 8M5 10v10h5v-6h4v6h5V10'/>",
	"reload": "<path d='M20 5v6h-6M20 10a8 8 0 1 0-1 6'/>",
	"back": "<path d='M20 12H4M11 5l-7 7 7 7'/>",
	"settings": "<path d='M3 7h3m5 0h10M3 17h10m5 0h3'/><circle cx='8' cy='7' r='2.5'/><circle cx='16' cy='17' r='2.5'/>",
	"slashes": "<path d='M1 20 7 4h4L5 20zm7 0 6-16h4l-6 16zm7 0 6-16h3l-6 16z' stroke='none' fill='currentColor'/>",
	"calendar": "<rect x='3' y='5' width='18' height='16' rx='2.5'/><path d='M7 3v4M17 3v4M3 10h18M7 14h2M12 14h2M7 17h2'/>",
	"play": "<path d='M6 4l13 8-13 8z' fill='currentColor' stroke-width='1.5'/>",
	"pause": "<path d='M8 5v14M16 5v14' stroke-width='4'/>",
	"arrow": "<path d='M4 12h16M13 5l7 7-7 7'/>",
	"open": "<path d='M5.5 18.5L18.5 5.5M7 5.5h11.5V17'/>",
	"energy": "<path d='M14 2L4.5 13h6.4l-.9 9L20 10.5h-7z'/>",
	"form": "<path d='M2 18l7-7 4 4 8-9M15 6h6v6'/>",
	"fatigue": "<path d='M2 12h5l3-9 4 18 3-9h5'/>",
	"lock": "<rect x='5' y='10' width='14' height='11' rx='2'/><path d='M8 10V7a4 4 0 0 1 8 0v3M12 14v3'/>",
	"sunrise": "<path d='M2 17h20M6 21h12M7 17a5 5 0 1 1 10 0M12 2v6M9 5l3-3 3 3M5 10 3 8M19 10l2-2'/>",
	"music": "<path d='M8 18V6l12-3v12M8 9l12-3'/><ellipse cx='5.3' cy='18.5' rx='2.7' ry='2.4'/><ellipse cx='17.3' cy='15.5' rx='2.7' ry='2.4'/>",
	"letter": "<rect x='3' y='5' width='18' height='14' rx='2.5'/><path d='m4 7 8 6 8-6'/>",
	"close": "<path d='M5 5l14 14M5 19 19 5'/>"
}
static var _glyphs := {}
static var _crest: Texture2D
const CREST_PATH := "res://assets/brand/ftl-icon.svg"

# Optional art must not be a compile-time dependency of a career page.
static func crest() -> Texture2D:
	if _crest != null: return _crest
	if ResourceLoader.exists(CREST_PATH,"Texture2D"):
		_crest = ResourceLoader.load(CREST_PATH,"Texture2D") as Texture2D
	if _crest == null and FileAccess.file_exists(CREST_PATH):
		var raw := Image.new()
		if raw.load_svg_from_string(FileAccess.get_file_as_string(CREST_PATH)) == OK and not raw.is_empty():
			_crest = ImageTexture.create_from_image(raw)
	if _crest == null: _crest = icon("crest",ACCENT)
	return _crest

static func icon(key: String, tint: Color) -> Texture2D:
	var id := key + tint.to_html()
	if _glyphs.has(id): return _glyphs[id] as Texture2D
	var hex := "#" + tint.to_html(false)
	var shape: String = ICONS[key].replace("currentColor",hex)
	var xml := "<svg xmlns='http://www.w3.org/2000/svg' width='96' height='96' viewBox='0 0 24 24'><g stroke='%s' stroke-width='2' stroke-linejoin='round' stroke-linecap='round' fill='none'>%s</g></svg>" % [hex,shape]
	var img := Image.new()
	if img.load_svg_from_string(xml) != OK: return null
	img.generate_mipmaps()
	_glyphs[id] = ImageTexture.create_from_image(img)
	return _glyphs[id] as Texture2D

static func place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = Vector2(roundf(x),roundf(y))
	c.size = Vector2(maxf(1,roundf(x+w)-c.position.x),maxf(1,roundf(y+h)-c.position.y))

static func skin(fill: Color, edge: Color = CLEAR, radius: int = 12, stroke: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_corner_radius_all(radius)
	s.set_border_width_all(stroke if edge.a > 0 else 0)
	s.set_content_margin_all(0)
	s.corner_detail = 10
	return s

static func panel(parent: Node, fill: Color, edge: Color = CLEAR, radius: int = 12) -> Panel:
	var c := Panel.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_theme_stylebox_override("panel",skin(fill,edge,radius))
	parent.add_child(c)
	return c

static func label(parent: Node, value: String, pt: int, tint: Color = INK, bold: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var c := Label.new()
	c.text = value
	c.add_theme_font_override("font",BOLD if bold else FONT)
	c.add_theme_font_size_override("font_size",pt)
	c.add_theme_color_override("font_color",tint)
	c.horizontal_alignment = align
	c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.clip_text = true
	# The enclosing button owns tooltips. A non-empty decorative description
	# also keeps the global readability pass from re-enabling pointer input.
	c.tooltip_text = value if not value.is_empty() else "Карьера"
	c.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(c)
	return c

static func fit(c: Label, width: float, top: int, bottom: int) -> void:
	var font: Font = c.get_theme_font("font")
	var pt := top
	while pt > bottom and font.get_string_size(c.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x > width-2:
		pt -= 1
	if c.get_theme_font_size("font_size") != pt: c.add_theme_font_size_override("font_size",pt)

static func texture(parent: Node, art: Texture2D) -> TextureRect:
	var c := TextureRect.new()
	c.texture = art
	c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

static func button(parent: Node, tip: String, fill: Color, edge: Color, accent: Color, radius: int = 12, solid: bool = false) -> Button:
	var c := Button.new()
	c.name = "Action"
	c.tooltip_text = tip
	c.accessibility_name = tip
	c.focus_mode = Control.FOCUS_ALL
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.add_theme_stylebox_override("normal",skin(fill,edge,radius))
	var hover := fill.lightened(0.13) if solid else Color(fill.lerp(accent,0.10),1)
	c.add_theme_stylebox_override("hover",skin(hover,accent,radius))
	c.add_theme_stylebox_override("pressed",skin(fill.darkened(0.12),accent,radius))
	c.add_theme_stylebox_override("disabled",skin(fill.darkened(0.06),edge,radius))
	c.add_theme_stylebox_override("focus",skin(CLEAR,Color("#e2fff7"),radius,3))
	parent.add_child(c)
	return c
