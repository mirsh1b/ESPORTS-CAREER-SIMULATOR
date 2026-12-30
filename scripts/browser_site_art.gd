extends RefCounted

# Compact, original site marks for the 18 px tab and 24 px menu slots.
# Use a distinct accent per service and one cached texture per known site.
const TextureCache=preload("res://scripts/texture_cache.gd")
static var _cache:=TextureCache.new(96,2*1024*1024)

static func cache_metrics() -> Dictionary:
	return _cache.metrics()

static func clear_cache() -> void:
	_cache.clear()

const COLORS := {"my-career":"#56f5c5","delivery":"#ffab61","achievements":"#c1a8ff","scrims":"#50e7c2","pc-store":"#b59aff","housing":"#f5ba78","twitch":"#bb91ff","home":"#56f5c5","faceit":"#ff792f","aim":"#d390ff","cybershoke":"#39e3c2","cs-updates":"#ffc05b","messages":"#b897ff","mail":"#ff926d","team":"#ffd073","market":"#51d9a5","case-rush":"#ff8b45","skins":"#bbeb56","darknet":"#ff82a4","scene":"#74a8ff","settings":"#a5b8ce"}
const SHAPES := {
	"my-career":"<path fill='currentColor' stroke='none' d='M2 19 10 5h5L7 19z M10 19l8-14h5l-8 14z M18 19l4-7v7z'/>",
	"delivery":"<path d='M4 10a8 6 0 0 1 16 0ZM3 13h7l3 2 3-2h5M4 16q0 4 4 4h8q4 0 4-4M10 7h.2m4 0h.2'/>",
	"achievements":"<path d='M2 6.5 12 1l10 5.5V18l-10 5L2 18zM2 6.5l10 6 10-6M12 12.5V23'/>",
	"scrims":"<path d='M3 4h18v16H3zM12 4v16M3 9h3v6H3m18-6h-3v6h3'/><circle cx='12' cy='12' r='3'/>",
	"pc-store":"<rect x='2' y='4' width='20' height='13' rx='2'/><path d='M12 17v3M7 20h10M10 8l-3 5m8-5-3 5'/>",
	"housing":"<path d='M4 20V9l9-5v16M13 10h6v10M3 20h18M8 11h1m-1 4h1m7-1h.5'/>",
	"twitch":"<path d='M4.6 3.8h15.2v11l-5.3 5.2h-4.1l-4.2 3v-3H4.6z'/><path d='M11 7.5v5.5m4-5.5v5.5'/>",
	"home":"<path d='M4.6 11.2 12 4.8l7.4 6.4v7.5h-5V13h-4.8v5.7h-5z' fill='currentColor' stroke='none'/><path d='M3.3 12.3 12 4.5l8.7 7.8' stroke-width='1.5'/>",
	"faceit":"<path d='M5 5.2 19.8 12 5 18.8l4.8-6.8z' fill='currentColor' stroke='none'/><path d='M4.6 20h8.2' stroke-width='1.3' opacity='.55'/>",
	"aim":"<circle cx='12' cy='12' r='6.3'/><path d='M12 3.2v4.1m0 9.4v4.1M3.2 12h4.1m9.4 0h4.1'/><circle cx='12' cy='12' r='1.8' fill='currentColor' stroke='none'/>",
	"cybershoke":"<path d='m13.4 3.8-8.2 9.1h6.3l-1 7.3 8.3-10.4h-6.1z' fill='currentColor' stroke='none'/><path d='M4.3 6.3h3.4m8.6 11.4h3.4' stroke-width='1.2' opacity='.55'/>",
	"cs-updates":"<path d='M5.2 4.5h9.6l4 4.1v10.9H5.2z' fill='currentColor' fill-opacity='.16'/><path d='M14.8 4.5v4.1h4M8 11.7h7.8M8 15.4h5.5'/><circle cx='18.2' cy='5.3' r='1.7' fill='currentColor' stroke='none'/>",
	"messages":"<path d='M4.4 5.3h15.2v10.5h-7.3l-4.4 4.1v-4.1H4.4z' fill='currentColor' fill-opacity='.16'/><circle cx='8' cy='10.6' r='1.15' fill='currentColor' stroke='none'/><circle cx='12' cy='10.6' r='1.15' fill='currentColor' stroke='none'/><circle cx='16' cy='10.6' r='1.15' fill='currentColor' stroke='none'/>",
	"mail":preload("res://scripts/mail_art.gd").BRAND_SHAPE,
	"team":"<circle cx='12' cy='7.7' r='3.1' fill='currentColor' stroke='none'/><circle cx='5.5' cy='9.5' r='2.2' fill='currentColor' stroke='none' opacity='.62'/><circle cx='18.5' cy='9.5' r='2.2' fill='currentColor' stroke='none' opacity='.62'/><path d='M7 19v-2.6a5 5 0 0 1 10 0V19z' fill='currentColor' stroke='none'/><path d='M3.4 17.9v-2.1a3 3 0 0 1 3-3m14.2 5.1v-2.1a3 3 0 0 0-3-3' opacity='.75'/>",
	"market":"<path d='M4.8 8h13.8l-3.7-3.4M19.2 16H5.4l3.7 3.4' stroke-width='2.2'/><path d='m14.9 11.4 3.7-3.4M9.1 12.6 5.4 16' stroke-width='1.5'/>",
	"case-rush":"<path d='M3 9h18v11H3zM2 5h20v4H2zM12 5v15M8 5C2-2 12 1 12 5S22-2 16 5'/>",
	"skins":"<path d='m12 4 7.2 4v8L12 20l-7.2-4V8z' fill='currentColor' fill-opacity='.14'/><path d='m4.8 8 7.2 4 7.2-4M12 12v8'/><path d='m8 6.3 7.3 4.1' opacity='.7'/>",
	"darknet":"<path fill='currentColor' stroke='none' d='M1.5 20 11.6 3.2H16L22.5 20H18L13.3 8.6 6.3 20Z M8.7 20 13 12.8 16.3 20 12.8 18Z'/>",
	"scene":"<path d='M8 4.6h8v6.2c0 3-1.6 4.8-4 4.8s-4-1.8-4-4.8z' fill='currentColor' fill-opacity='.22'/><path d='M8 6.5H4.5v2.6c0 2.3 1.6 3.7 3.8 3.7M16 6.5h3.5v2.6c0 2.3-1.6 3.7-3.8 3.7M12 15.6V19M8.6 19.4h6.8'/>",
	"settings":"<path d='M10.1 4.2h3.8l.7 2.4 2.2 1.3 2.4-.5 1.8 3.2-1.7 1.8v2.3l1.7 1.8-1.8 3.2-2.4-.5-2.2 1.3-.7 2.1h-3.8l-.7-2.1-2.2-1.3-2.4.5L3 16.5l1.7-1.8v-2.3L3 10.6l1.8-3.2 2.4.5 2.2-1.3z' transform='translate(0 -1.5)' fill='currentColor' fill-opacity='.14' stroke-width='1.3'/><circle cx='12' cy='12' r='3'/>"}

const SECONDARY_COLORS := {
	"messages":"#f06ed4","faceit":"#ffc05b","scene":"#7de0ff","aim":"#ff83cb",
	"scrims":"#53f5c2","cybershoke":"#8cff65","mail":"#ffac83","cs-updates":"#ff633f","case-rush":"#ff8642","skins":"#2fd6a2","darknet":"#9d6bff"
}
const SURFACE_COLORS := {
	"messages":"#251936","faceit":"#2d1b14","scene":"#14243a","aim":"#27162f",
	"scrims":"#133c46","cybershoke":"#102c29","mail":"#51332a","cs-updates":"#302014","case-rush":"#432827","skins":"#202b14","darknet":"#301629"
}

static func accent(site: String) -> Color:
	return Color(str(COLORS.get(site,"#56f5c5")))

static func secondary(site: String) -> Color:
	return Color(str(SECONDARY_COLORS.get(site, COLORS.get(site, "#56f5c5"))))

static func surface_color(site: String) -> Color:
	return Color(str(SURFACE_COLORS.get(site, "#142234")))

static func badge_svg(site: String) -> String:
	if not SHAPES.has(site): site="home"
	var hex := accent(site).to_html(false)
	var shape: String = SHAPES[site].replace("currentColor","#"+hex)
	if site=="mail":
		return "<svg xmlns='http://www.w3.org/2000/svg' width='48' height='48' viewBox='0 0 24 24'>%s</svg>" % shape
	# Render at 2x then downsample: the texture still occupies exactly 24 px.
	return "<svg xmlns='http://www.w3.org/2000/svg' width='48' height='48' viewBox='0 0 24 24'><path d='M4 .6H23.4V20L20 23.4H.6V4Z' fill='#0b1527' stroke='#%s' stroke-opacity='.45' stroke-linejoin='round'/><path d='M4.5 1h18V20L19.5 23H1.5V4Z' fill='#%s' fill-opacity='.13'/><path d='M1.3 4.1 4.2 1.2M19.8 22.8l2.9-2.9' stroke='#%s' stroke-width='1.1'/><g stroke='#%s' stroke-width='1.75' fill='none' stroke-linejoin='round' stroke-linecap='round'>%s</g></svg>" % [hex,hex,hex,hex,shape]

static func icon(site: String, extent: int=24) -> Texture2D:
	if not SHAPES.has(site): site="home"
	extent=clampi(extent,24,64)
	var key := site+":"+str(extent)
	var cached:=_cache.lookup(key)
	if cached!=null: return cached
	var image := Image.new()
	# Rasterize at the requested density; larger launcher icons stay sharp.
	if image.load_svg_from_string(badge_svg(site),maxf(1.0,float(extent)/24.0))!=OK: return null
	image.resize(extent,extent,Image.INTERPOLATE_LANCZOS)
	var texture := ImageTexture.create_from_image(image)
	return _cache.store(key,texture)
