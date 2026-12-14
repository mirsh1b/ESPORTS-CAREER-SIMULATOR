extends RefCounted

## Original generated stills. Only confirmed fictional roster entries get a face.
## The two arena sheets are unidentified players seen from behind: no attempt to
## pass off someone else's photo as a real player, or to identify an alias.
const STAGE := "res://assets/characters/stage_identity.webp"
const ARENA := "res://assets/characters/arena_identity.webp"
const STUDIO := "res://assets/characters/roster_studio.webp"

# Explicit, stable cells: do not derive identity from display name or list order.
# 0..48 on STAGE, 49..84 on ARENA. Each retired ink portrait gets its own tile.
const ARENA_CELLS := {
	"npc_0235": 0, "npc_0236": 1, "npc_0237": 2, "npc_0238": 3,
	"npc_0239": 4, "npc_0289": 5, "npc_0290": 6, "npc_0291": 7,
	"npc_0292": 8, "npc_0293": 9, "npc_0294": 10, "npc_0295": 11,
	"npc_0296": 12, "npc_0297": 13, "npc_0298": 14, "npc_0299": 15,
	"npc_0300": 16, "npc_0301": 17, "npc_0302": 18, "npc_0303": 19,
	"npc_0304": 20, "npc_0305": 21, "npc_0306": 22, "npc_0307": 23,
	"npc_0308": 24, "npc_0309": 25, "npc_0311": 26, "npc_0312": 27,
	"npc_0313": 28, "npc_0314": 29, "npc_0315": 30, "npc_0316": 31,
	"npc_0317": 32, "npc_0318": 33, "npc_0319": 34, "npc_0320": 35,
	"npc_0321": 36, "npc_0322": 37, "npc_0323": 38, "npc_0324": 39,
	"npc_0325": 40, "npc_0326": 41, "npc_0327": 42, "npc_0328": 43,
	"npc_0329": 44, "npc_0330": 45, "npc_0331": 46, "npc_0332": 47,
	"npc_0333": 48, "npc_0335": 49, "npc_0346": 50, "npc_0385": 51,
	"npc_0409": 53, "npc_0443": 54, "npc_0445": 55, "npc_0446": 56,
	"npc_0449": 58, "npc_0450": 59, "npc_0466": 61, "npc_0520": 62,
	"npc_0618": 63, "npc_0620": 65, "npc_0621": 66, "npc_0673": 68,
	"npc_0779": 69, "npc_0826": 71, "npc_0841": 72, "npc_0842": 73,
	"npc_0915": 75, "npc_0917": 76,
}
const STUDIO_CELLS := {
	"npc_0815": 16, "npc_0816": 8, "npc_0818": 19, "npc_0820": 12,
	"npc_0821": 24, "npc_0823": 33, "npc_0824": 27, "npc_0825": 13,
	"npc_0827": 25, "npc_900255": 30, "npc_900256": 7, "npc_900257": 10,
	"npc_900258": 17, "npc_900259": 20, "npc_900260": 21, "npc_900261": 31,
	"npc_900262": 23, "npc_900263": 35, "npc_900234": 1,
}
# Missing bespoke WebPs: preserve the priority of a future named asset.
const RESERVE_CELLS := {
	"npc_900151": 78, "npc_900152": 80, "npc_900153": 81, "npc_900154": 83,
	"npc_900353": 84, "npc_900354": 52,
}
const STAGE_X := [91, 274, 455, 631, 807, 985, 1164]
const STAGE_Y := [92, 276, 456, 635, 811, 983, 1163]

# Three lazy RGB8 sources at most (~13.5 MiB combined). No atlas UV leakage in
# LINK's rounded mask. The caller caches individual mipmapped Texture2Ds.
static var _sheets: Dictionary = {}
# Several fallback IDs can select the exact same immutable atlas crop.
# Keep no extra GPU allocation alive and never key on profile/owner data.
static var _live_tiles: Dictionary = {}

static func clear_cache() -> void:
	_sheets.clear()
	_live_tiles.clear()

static func replaces_illustration(id: String) -> bool:
	return ARENA_CELLS.has(id) or STUDIO_CELLS.has(id)

static func replacement(id: String) -> Texture2D:
	if STUDIO_CELLS.has(id):
		var side := 176 if id == "npc_900234" else 160
		return _tile(STUDIO, int(STUDIO_CELLS[id]), side)
	if ARENA_CELLS.has(id):
		return _anonymous(int(ARENA_CELLS[id]))
	return null

static func fallback(id: String) -> Texture2D:
	var cell := int(RESERVE_CELLS.get(id, posmod(id.hash(), 85)))
	var result := _anonymous(cell)
	if result != null:
		return result
	# If one sheet was omitted at import, never substitute a named character.
	return _tile(ARENA, cell % 36, 160) if cell < 49 else _tile(STAGE, cell % 49, 160)

static func _anonymous(cell: int) -> Texture2D:
	return _tile(STAGE, cell, 160) if cell < 49 else _tile(ARENA, cell - 49, 160)

static func _sheet(path: String) -> Image:
	if _sheets.has(path):
		return _sheets[path] as Image
	_sheets[path] = null
	var source: Image = null
	if ResourceLoader.exists(path, "Texture2D"):
		var sheet := ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
		if sheet != null:
			source = sheet.get_image()
	elif FileAccess.file_exists(path):
		source = Image.new()
		if source.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			return null
	if source == null or source.is_empty() or source.get_size() != Vector2i(1254, 1254):
		return null
	if source.is_compressed() and source.decompress() != OK:
		return null
	source.clear_mipmaps()
	source.convert(Image.FORMAT_RGB8)
	_sheets[path] = source
	return source

static func _tile(path: String, cell: int, side: int) -> Texture2D:
	var key := "%s:%d:%d" % [path, cell, side]
	var ref := _live_tiles.get(key) as WeakRef
	if ref != null:
		var resident := ref.get_ref() as Texture2D
		if resident != null:
			return resident
	var source := _sheet(path)
	if source == null:
		return null
	var area: Rect2i
	if path == STAGE:
		var col := int(STAGE_X[cell % 7])
		var row := int(STAGE_Y[floori(float(cell) / 7.0)])
		area = Rect2i(col - 80, row - 80, 160, 160)
	else:
		area = Rect2i((cell % 6) * 209 + 6, floori(float(cell) / 6.0) * 209 + 6, 196, 196)
	var tile := source.get_region(area)
	if tile.get_width() != side:
		tile.resize(side, side, Image.INTERPOLATE_LANCZOS)
	tile.generate_mipmaps()
	var texture := ImageTexture.create_from_image(tile)
	texture.set_meta(&"portrait_mips", true)
	_live_tiles[key] = weakref(texture)
	return texture
