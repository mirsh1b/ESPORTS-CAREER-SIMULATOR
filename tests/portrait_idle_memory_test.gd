extends SceneTree

# Independent image fixture, no gameplay or elapsed-time waits.
const Pack = preload("res://scripts/npc_portrait_pack.gd")
# Keep all three source fixtures for multi-sheet memory regression coverage,
# although anonymous production portraits now use the studio sheet only.
const STAGE_FIXTURE := "res://assets/characters/stage_identity.webp"
const ARENA_FIXTURE := "res://assets/characters/arena_identity.webp"
const PATHS := [STAGE_FIXTURE, ARENA_FIXTURE, Pack.STUDIO]
const MISSING := "res://assets/characters/portrait_idle_missing.webp"

func _hash(sheet: Image) -> String:
	var digest := HashingContext.new()
	assert(digest.start(HashingContext.HASH_SHA256) == OK)
	assert(digest.update(sheet.get_data()) == OK)
	return digest.finish().hex_encode()

func _check() -> bool:
	Pack.clear_cache()
	assert(Pack._sheet(MISSING) == null)
	var sources: Array[WeakRef] = []
	var hashes: Array[String] = []
	var tiles: Array[Texture2D] = []
	var timer: SceneTreeTimer
	var source_bytes := 0
	for path in PATHS:
		if timer: timer.time_left = 1.0
		var tile := Pack._tile(path, 1, 160)
		assert(tile != null and tile.has_meta(&"portrait_mips"))
		tiles.append(tile)
		sources.append(weakref(Pack._sheets[path]))
		hashes.append(_hash(Pack._sheets[path]))
		source_bytes += Pack._sheets[path].get_data().size()
		if timer == null: timer = Pack._expiry_ref.get_ref()
		assert(timer == Pack._expiry_ref.get_ref() and timer.time_left == Pack.SHEET_IDLE_SECONDS)
	assert(source_bytes == 3 * 1254 * 1254 * 3)
	timer.time_left = 1.0
	assert(Pack._tile(STAGE_FIXTURE, 2, 160) != null)
	assert(timer == Pack._expiry_ref.get_ref() and timer.time_left == Pack.SHEET_IDLE_SECONDS)
	print("RAM_PORTRAITS stage=loaded source_bytes=", source_bytes, " memory_bytes=", OS.get_static_memory_usage())
	timer.timeout.emit()
	for i in PATHS.size():
		assert(sources[i].get_ref() == null)
		assert(Pack._tile(PATHS[i], 1, 160) == tiles[i])
		assert(not Pack._sheets.has(PATHS[i]))
	assert(Pack._sheets.has(MISSING) and Pack._sheets[MISSING] == null)
	print("RAM_PORTRAITS stage=idle source_bytes=0 memory_bytes=", OS.get_static_memory_usage())
	for i in PATHS.size():
		assert(_hash(Pack._sheet(PATHS[i])) == hashes[i])
	# A callback left behind by a previous career must not trim new sources.
	var stale: SceneTreeTimer = Pack._expiry_ref.get_ref()
	Pack.clear_cache()
	assert(Pack._sheet(STAGE_FIXTURE) != null)
	stale.timeout.emit()
	assert(Pack._sheets.has(STAGE_FIXTURE))
	Pack.clear_cache()
	assert(Pack._sheets.is_empty() and Pack._live_tiles.is_empty())
	print("PASS portrait sources expire, living tiles survive and reloaded pixels match")
	return true

func _run() -> void:
	quit(0 if _check() else 1)

func _initialize() -> void:
	_run.call_deferred()
