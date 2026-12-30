extends RefCounted

## Use a front-facing studio portrait when a named asset is missing.
const STUDIO := "res://assets/characters/roster_studio.webp"

const STUDIO_CELLS := {"npc_900234": 1}

static var _sheets: Dictionary = {}
const SHEET_IDLE_SECONDS := 60.0
static var _expiry_ref: WeakRef
static var _expiry_tree := 0
# Several fallback IDs can select the exact same immutable atlas crop.
# Keep no extra GPU allocation alive and never key on profile/owner data.
static var _live_tiles: Dictionary = {}

static func clear_cache() -> void:
	_expiry_ref = null
	_sheets.clear()
	_live_tiles.clear()

# Rearm one timer only when a crop needs source pixels. Showing a texture
# already in the UI/LRU never touches the timer or reloads an atlas.
static func _keep_sheets() -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id(): return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return
	var expiry: SceneTreeTimer = _expiry_ref.get_ref() if _expiry_ref else null
	if expiry and _expiry_tree == tree.get_instance_id() and expiry.time_left > 0.0:
		expiry.time_left = SHEET_IDLE_SECONDS
		return
	expiry = tree.create_timer(SHEET_IDLE_SECONDS, true, false, true)
	_expiry_tree = tree.get_instance_id()
	_expiry_ref = weakref(expiry)
	expiry.timeout.connect(_expire_sheets.bind(expiry.get_instance_id()), CONNECT_ONE_SHOT)

static func _expire_sheets(identity: int) -> void:
	var expiry: SceneTreeTimer = _expiry_ref.get_ref() if _expiry_ref else null
	if not expiry or expiry.get_instance_id() != identity: return
	_expiry_ref = null
	# Keep negative lookups so a missing resource isn't probed repeatedly.
	for path in _sheets.keys():
		if _sheets[path] != null: _sheets.erase(path)

static func replaces_illustration(id: String) -> bool:
	return STUDIO_CELLS.has(id)

static func replacement(id: String) -> Texture2D:
	if STUDIO_CELLS.has(id):
		return _tile(STUDIO, int(STUDIO_CELLS[id]), 176)
	return null

static func fallback(id: String) -> Texture2D:
	# Reserve cell 1 for the fixed portrait above.
	var cell := posmod(id.hash(), 35)
	return _tile(STUDIO, cell if cell == 0 else cell + 1, 160)

static func _sheet(path: String) -> Image:
	if _sheets.has(path):
		if _sheets[path] != null: _keep_sheets()
		return _sheets[path] as Image
	_sheets[path] = null
	var source: Image = null
	if ResourceLoader.exists(path):
		var sheet := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		# The current atlas import is CPU-only. Keep the older Texture2D
		# remap usable for packs and editor caches made before this switch.
		if sheet is Image:
			source = sheet as Image
		elif sheet is Texture2D:
			source = (sheet as Texture2D).get_image()
	if source == null and FileAccess.file_exists(path):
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
	_keep_sheets()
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
	var area := Rect2i((cell % 6) * 209 + 6, floori(float(cell) / 6.0) * 209 + 6, 196, 196)
	var tile := source.get_region(area)
	if tile.get_width() != side:
		tile.resize(side, side, Image.INTERPOLATE_LANCZOS)
	tile.generate_mipmaps()
	var texture := ImageTexture.create_from_image(tile)
	texture.set_meta(&"portrait_mips", true)
	_live_tiles[key] = weakref(texture)
	return texture
