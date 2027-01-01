extends RefCounted
## A bounded LRU for immutable UI textures. Assume a mip chain unless
## the producer knows it created a single-level image.
const MAX_ENTRIES := 160
const MAX_BYTES := 64 * 1024 * 1024
# Dictionary iteration follows insertion order. Remove/reinsert on a touch:
# no full Array.erase scan and no shift of the remaining keys on eviction.
var _entries: Dictionary = {}
# Different UI keys can refer to the very same Texture2D (e.g. atlas tiles).
# Count its bytes once. Entries, not this ledger, own the texture references.
var _residents: Dictionary = {}
var _newest: String = ""
var _bytes: int = 0
var _entry_limit: int
var _byte_limit: int

func _init(entry_limit: int=MAX_ENTRIES, byte_limit: int=MAX_BYTES) -> void:
	_entry_limit=maxi(1,entry_limit)
	_byte_limit=maxi(1,byte_limit)

static func estimate(texture: Texture2D, mipmaps: bool=true) -> int:
	if texture == null:
		return 0
	var base := texture.get_width() * texture.get_height() * 4
	return ceili(base * 4.0 / 3.0) if mipmaps else base

func lookup(key: String) -> Texture2D:
	if not _entries.has(key):
		return null
	var entry: Dictionary = _entries[key]
	if _newest != key:
		_entries.erase(key)
		_entries[key] = entry
		_newest = key
	return entry["texture"]

func _oldest() -> String:
	# Keep frequently reused, expensive-to-build marks ahead of one-off
	# previews. Both tiers share the same strict byte and entry limits.
	var oldest: String=""
	for key in _entries:
		if not _entries[key]["preferred"]: return key
		if oldest.is_empty(): oldest=key
	return oldest

func _remove(key: String) -> void:
	if not _entries.has(key):
		return
	var id: int = _entries[key]["id"]
	_entries.erase(key)
	var resident: Dictionary = _residents[id]
	var remaining := int(resident["keys"])-1
	if remaining == 0:
		_bytes -= int(resident["bytes"])
		_residents.erase(id)
	else:
		resident["keys"] = remaining

func store(key: String, texture: Texture2D, mipmaps: bool=true, preferred: bool=false) -> Texture2D:
	if texture == null:
		return null
	var weight := estimate(texture,mipmaps)
	var id := texture.get_instance_id()
	_remove(key)
	# Do not retain oversized resources solely because they were viewed once.
	if weight > _byte_limit:
		return texture
	while not _entries.is_empty():
		# Evicting the last existing alias can make the new entry own its full weight.
		var extra := 0 if _residents.has(id) else weight
		if _entries.size() < _entry_limit and _bytes + extra <= _byte_limit:
			break
		_remove(_oldest())
	_entries[key] = {"texture":texture,"id":id,"preferred":preferred}
	if _residents.has(id):
		var resident: Dictionary = _residents[id]
		resident["keys"] = int(resident["keys"]) + 1
	else:
		_residents[id] = {"keys":1,"bytes":weight}
		_bytes += weight
	_newest = key
	return texture

func metrics() -> Dictionary:
	return {"entries":_entries.size(),"estimated_bytes":_bytes,"limit_bytes":_byte_limit,"limit_entries":_entry_limit}

func clear() -> void:
	_entries.clear()
	_residents.clear()
	_newest = ""
	_bytes = 0
