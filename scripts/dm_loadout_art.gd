extends RefCounted
# Local CS2 inventory PNGs. See assets/cybershoke/weapons/SOURCES.md.
# Original hand-drawn fallback is retained for development builds without
# the third-party images; there are no runtime HTTP requests.
const FILES := {
	"AK-47":"res://assets/cybershoke/weapons/ak47.png",
	"M4A1-S":"res://assets/cybershoke/weapons/m4a1_silencer.png",
	"M4A4":"res://assets/cybershoke/weapons/m4a1.png",
	"AWP":"res://assets/cybershoke/weapons/awp.png",
	"Desert Eagle":"res://assets/cybershoke/weapons/deagle.png",
	"USP-S":"res://assets/cybershoke/weapons/usp_silencer.png",
	"Glock-18":"res://assets/cybershoke/weapons/glock.png",
}
# Decorative, stylised inventory silhouettes, hand drawn in SVG.
const TextureCache=preload("res://scripts/texture_cache.gd")
# All weapon variants share one bounded cache.
static var _textures:=TextureCache.new(96,16*1024*1024)

static func cache_metrics() -> Dictionary:
	return _textures.metrics()

static func clear_cache() -> void:
	_textures.clear()

const MATCH_ICON_SIZE := Vector2i(64,28)
const MATCH_ICON_NARROW_WIDTH := 54

static func _fallback(weapon: String) -> Texture2D:
	var shape := ""
	var accent := "#93b7d0"
	match weapon:
		"AK-47":
			accent="#d5a277"
			shape='<path d="M14 46L47 35H70V47L48 53L24 72H10Z M69 35H136V53H69Z M136 39H184V49H136Z M184 42H221V46H184Z" fill="#93a5b9"/><path d="M14 46L47 35H61V46L24 72H10Z M140 37H182V52H140Z" fill="#d5a277"/><path d="M100 52H122L117 70L130 82L117 90L101 76Z M76 52H90L82 72H68Z" fill="#66798f"/>'
		"M4A1-S", "M4A4":
			var end := 231 if weapon=="M4A1-S" else 217
			shape='<path d="M10 40H45L66 34H135V54H65L41 49H10Z M137 35H182V52H137Z M182 41H%dV47H182Z M77 53H93L86 74H72Z M105 54H125L119 81H100Z" fill="#93a5b9"/><path d="M81 30H128V35H81Z M143 38H177V49H143Z" fill="#c0ccda"/>'%end
			if weapon=="M4A1-S": shape+='<rect x="207" y="37" width="28" height="14" rx="3" fill="#66798f"/>'
		"AWP":
			accent="#8bc9aa"
			shape='<path d="M9 49L45 37H133L151 42H230V48H151L129 55H77L49 70H9Z" fill="#8bc9aa"/><path d="M82 34H134V40H82Z M76 25H90V35H76Z M90 27H126V33H90Z M126 24H143V35H126Z M106 53H127V68H106Z M76 55H89L82 74H70Z" fill="#93a5b9"/>'
		"Desert Eagle":
			accent="#e5c597"
			shape='<path d="M65 31H175V49H105L101 82H73L70 48H65Z" fill="#c6d0dc"/><path d="M74 49H99L95 79H77Z" fill="#637589"/><path d="M66 31H175V35H66Z" fill="#e5c597"/>'
		"USP-S":
			shape='<path d="M52 32H132V48H91L87 79H63L57 47H52Z M132 32H197V47H132Z" fill="#9aaec3"/><path d="M62 48H85L82 76H67Z" fill="#596d83"/>'
		_:
			accent="#c5ac90"
			shape='<path d="M68 34H163V49H107L103 79H77L73 49H68Z" fill="#93a5b9"/><path d="M77 48H101L97 76H81Z" fill="#c5ac90"/>'
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="104" viewBox="0 0 240 104"><rect width="240" height="104" rx="8" fill="#101824"/><path d="M0 104L70 0H120L50 104Z M168 104L238 0H240V76L221 104Z" fill="%s" opacity=".055"/><g stroke="#354459" stroke-width="1" opacity=".45"><path d="M8 16H232 M8 88H232 M25 8V96 M215 8V96"/></g><path d="M10 24V10H24 M216 10H230V24 M10 80V94H24 M216 94H230V80" stroke="%s" stroke-width="2" fill="none" opacity=".6"/>%s</svg>'%[accent,accent,shape]
	var image := Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	var result := ImageTexture.create_from_image(image)
	return _textures.store("art:"+weapon,result)

static func texture(weapon: String) -> Texture2D:
	return _load_art(weapon,false)

static func _load_art(weapon: String, want_icon: bool) -> Texture2D:
	var cached:=_textures.lookup("art:"+weapon)
	if cached!=null: return cached
	var path := str(FILES.get(weapon,""))
	if not path.is_empty() and ResourceLoader.exists(path,"Texture2D"):
		var original := load(path) as Texture2D
		if original!=null:
			var image := original.get_image()
			if image!=null and not image.is_empty():
				if image.is_compressed(): image.decompress()
				if not image.is_compressed():
					var bounds := image.get_used_rect()
					if bounds.has_area():
						bounds=bounds.grow(8).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
						var cropped := image.get_region(bounds)
						if not cropped.is_empty():
							var result:=_textures.store("art:"+weapon,ImageTexture.create_from_image(cropped))
							# Reuse the CPU crop before discarding it instead of reading
							# the texture back from the GPU immediately after upload.
							if want_icon: _store_icon(weapon,cropped)
							return result
			return _textures.store("art:"+weapon,original)
	return _fallback(weapon)

# A bounded thumbnail keeps the native popup menu from inheriting the
# full 512 px source dimensions. Both views share the same cropped texture.
static func icon(weapon: String) -> Texture2D:
	var cached:=_textures.lookup("icon:"+weapon)
	if cached!=null: return cached
	var source := _load_art(weapon,true)
	if source==null: return null
	cached=_textures.lookup("icon:"+weapon)
	if cached!=null: return cached
	return _store_icon(weapon,source.get_image())

static func _store_icon(weapon: String,source: Image) -> Texture2D:
	if source==null or source.is_empty(): return null
	# Some renderers retain the supplied Image. Never resize the full art.
	var image:=source.duplicate() as Image
	if image.is_compressed() and image.decompress()!=OK: return null
	image.convert(Image.FORMAT_RGBA8)
	var factor := minf(52.0/float(image.get_width()),24.0/float(image.get_height()))
	var w := maxi(1,roundi(float(image.get_width())*factor))
	var h := maxi(1,roundi(float(image.get_height())*factor))
	image.resize(w,h,Image.INTERPOLATE_LANCZOS)
	var thumb := Image.create_empty(56,28,false,Image.FORMAT_RGBA8)
	thumb.fill(Color.TRANSPARENT)
	thumb.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),Vector2i(floori(float(56-w)/2.0),floori(float(28-h)/2.0)))
	var result := ImageTexture.create_from_image(thumb)
	return _textures.store("icon:"+weapon,result)

# The live board uses detailed local artwork at a bounded size. Crop the
# transparent padding and fit each weapon by BOTH dimensions: a pistol
# must fill the vertical space, not be a tiny drawing in a rifle-sized view.
static func _match_art(weapon: String) -> Texture2D:
	var path := str(FILES.get(weapon,""))
	if path.is_empty() or not ResourceLoader.exists(path,"Texture2D"): return null
	var source := texture(weapon)
	if source==null: return null
	var image := source.get_image()
	if image==null or image.is_empty(): return null
	if image.is_compressed() and image.decompress()!=OK: return null
	image.convert(Image.FORMAT_RGBA8)
	var bounds := image.get_used_rect()
	if not bounds.has_area(): return null
	image=image.get_region(bounds)
	var pistol := category(weapon)=="PISTOL"
	var max_w := 58 if pistol else 62
	var max_h := 26 if pistol else 24
	var factor := minf(float(max_w)/float(image.get_width()),float(max_h)/float(image.get_height()))
	var w := maxi(1,roundi(float(image.get_width())*factor))
	var h := maxi(1,roundi(float(image.get_height())*factor))
	image.resize(w,h,Image.INTERPOLATE_LANCZOS)
	var thumb := Image.create_empty(MATCH_ICON_SIZE.x,MATCH_ICON_SIZE.y,false,Image.FORMAT_RGBA8)
	thumb.fill(Color.TRANSPARENT)
	thumb.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),Vector2i((MATCH_ICON_SIZE.x-w)>>1,(MATCH_ICON_SIZE.y-h)>>1))
	return ImageTexture.create_from_image(thumb)

static func scoreboard_width(wide: bool) -> int:
	return MATCH_ICON_SIZE.x if wide else MATCH_ICON_NARROW_WIDTH

# Cached real weapon sprites, with original vector art as an offline fallback.
static func scoreboard_icon(weapon: String) -> Texture2D:
	var cached:=_textures.lookup("board:"+weapon)
	if cached!=null: return cached
	var detailed := _match_art(weapon)
	if detailed!=null:
		return _textures.store("board:"+weapon,detailed)
	var shape := ""
	match weapon:
		"AK-47":
			shape='<path d="M3 19L27 12H39V10H65V13H90V15H115V18H91V21H65V24H49L45 32L52 39H43L36 31L40 23H32L27 33H21L25 22H19L4 29H3Z"/><path d="M58 10V7H63V10M87 13V9H91V13" />'
		"M4A1-S":
			shape='<path d="M3 15H20L31 10H65V13H87V15H99V11H119V21H99V18H88V22H65V24H52L49 36H39L42 24H34L29 32H23L26 22L17 20H3Z"/><path d="M36 8H65V11H36Z"/>'
		"M4A4":
			shape='<path d="M3 15H20L31 10H65V13H89V15H114V18H91V22H65V24H53L49 36H39L43 24H34L29 33H23L26 22L17 20H3Z"/><path d="M35 10V7H62V10M88 13V8H91V13"/>'
		"AWP":
			shape='<path d="M3 22L23 14H72L82 17H117V20H82L72 24H48L43 34H35L37 24H29L19 32H3Z"/><path d="M36 12V8H44V5H66V8H74V12H67V15H43V12Z M53 24H67V31H53Z"/>'
		"Desert Eagle":
			shape='<path d="M16 5H104L109 9V20H63L60 24H52L47 40H27L26 21H16Z" fill="#c6d0dc"/><path d="M16 5H104L109 9H16Z" fill="#f3f5ff"/><path d="M28 22H49L44 39H28Z" fill="#526178"/><path d="M50 20H75V25L67 31H55L53 27H65L70 23H50Z" fill="#8f9eb0"/><path d="M21 11H24V17H21Z M27 11H30V17H27Z M33 11H36V17H33Z M40 11H43V17H40Z M97 11H104V16H97Z" fill="#667588"/>'
		"USP-S":
			shape='<path d="M21 10H62V8H100V18H62V22H47L43 37H30L31 21H21Z M47 22H58V26H47Z"/>'
		"Glock-18":
			shape='<path d="M32 10H83V21H56L53 37H39L37 21H32Z M57 22H69V26H57Z"/>'
		_: return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="28" viewBox="0 0 122 42"><g fill="%s">%s</g></svg>'%[scoreboard_tint(weapon).to_html(false).insert(0,"#"),shape]
	var image := Image.new()
	if image.load_svg_from_string(svg)!=OK: return icon(weapon)
	var result := ImageTexture.create_from_image(image)
	return _textures.store("board:"+weapon,result)

static func scoreboard_tint(weapon: String) -> Color:
	match category(weapon):
		"SNIPER": return Color("#8be96b")
		"PISTOL": return Color("#c7a2ff")
	return Color("#72e5df")

static func category(weapon: String) -> String:
	if weapon=="AWP": return "SNIPER"
	if weapon in ["AK-47","M4A1-S","M4A4"]: return "RIFLE"
	return "PISTOL"

# Cached decorative lighting; keeps original inventory pixels unchanged.
static func tint(weapon: String) -> Color:
	match category(weapon):
		"SNIPER": return Color("#9ce0b1")
		"PISTOL": return Color("#c5b2ff")
	return Color("#8fded9")

static func glow(weapon: String) -> Texture2D:
	var kind := category(weapon)
	var cached:=_textures.lookup("glow:"+kind)
	if cached!=null: return cached
	var light := tint(weapon)
	var base := Color("#141e2c")
	var gradient := Gradient.new()
	gradient.offsets=PackedFloat32Array([0.0,0.44,1.0])
	gradient.colors=PackedColorArray([base.lerp(light,0.28),base.lerp(light,0.12),base])
	var background := GradientTexture2D.new()
	background.width=384
	background.height=160
	background.fill=GradientTexture2D.FILL_RADIAL
	background.fill_from=Vector2(0.69,0.48)
	background.fill_to=Vector2(0.02,0.95)
	background.gradient=gradient
	return _textures.store("glow:"+kind,background)
