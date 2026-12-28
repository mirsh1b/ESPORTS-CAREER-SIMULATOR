extends RefCounted

# Lossless indexed cold pages embedded in the portable career checkpoint.
# Public scoreboards and private proof stay separate. Only the save worker
# encodes sealed pages; gameplay moves bounded, detached records.
const Codec = preload("res://scripts/career_save_codec.gd")
const DiskPage = preload("res://scripts/cold_checkpoint_page.gd")
const NativeArchive = preload("res://scripts/career_native_archive_read.gd")
const FIELD := "cold_match_archive_v1"
const VERSION := 1
const PAGE_ROWS := 32
const MAX_PAGE_RAW := 8 * 1024 * 1024
# Bound decoded cache by both page count and source JSON bytes. JSON bytes
# are a conservative workload budget, not an exact measurement of Variant RAM.
const CACHE_MAX_PAGES := 4
const CACHE_MAX_RAW := 4 * 1024 * 1024
static var _cache_lock: Mutex = Mutex.new()
static var _cache: Array[Dictionary] = []
static var _cache_raw := 0
static var _cache_hits := 0
static var _cache_misses := 0
static var _cache_epoch := 0

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _state(archive: Dictionary) -> Dictionary:
	var s: Variant=archive.get(FIELD)
	if not s is Dictionary or s.get("version")!=VERSION or not s.get("pages") is Dictionary or not s.get("index") is Dictionary: return {}
	return s

static func live_state(career: Dictionary) -> Dictionary:
	return _state(_dict(career.get("profile_match_archive")))

static func has_id(archive: Dictionary,id: String) -> bool:
	var s := _state(archive)
	return not s.is_empty() and s["index"].has(id)

static func _json_tree(value: Variant,depth: int=0) -> bool:
	if depth>32: return false
	if value is Dictionary:
		# Scoreboard and identity rows consist mostly of scalars. Validate
		# them here, preserving the same depth limit for every leaf.
		if depth==32 and not value.is_empty(): return false
		for key in value:
			if not key is String: return false
			var child: Variant=value[key]
			if child is Dictionary or child is Array:
				if not _json_tree(child,depth+1): return false
			elif typeof(child)>TYPE_STRING or (child is float and not is_finite(child)):
				return false
	elif value is Array:
		for child in value:
			if not _json_tree(child,depth+1): return false
	elif typeof(value)>TYPE_STRING or (value is float and not is_finite(value)):
		return false
	return true

static func _freeze(value: Variant) -> void:
	if value is Dictionary:
		if value.is_read_only(): return
		for key in value:
			var child: Variant=value[key]
			if child is Dictionary or child is Array: _freeze(child)
		value.make_read_only()
	elif value is Array:
		if value.is_read_only(): return
		for child in value:
			if child is Dictionary or child is Array: _freeze(child)
		value.make_read_only()

# A failed or unsupported page must leave the hot original intact.
static func archive_unreferenced(archive: Dictionary,used: Dictionary) -> void:
	var maps := _dict(archive.get("maps"))
	if maps.is_empty() or maps.is_read_only() or archive.is_read_only(): return
	var s := _state(archive)
	if archive.has(FIELD) and s.is_empty(): return
	var evidence := _dict(archive.get("identity_by_match"))
	var dialogue := _dict(archive.get("dialogue_by_match"))
	# Keep the original iteration order, but snapshot only the candidates
	# that can leave the hot archive. Sealing mutates maps, never this list.
	var index := _dict(s.get("index"))
	var candidates: Array[String] = []
	for raw_id in maps:
		if raw_id is String and not raw_id.is_empty() and not used.has(raw_id) and not index.has(raw_id):
			candidates.append(raw_id)
	var records: Dictionary={}
	for raw_id in candidates:
		var raw: Variant=maps[raw_id]
		if not raw is Dictionary: continue
		var entry: Dictionary={"card":raw}
		if evidence.has(raw_id): entry["identity"]=evidence[raw_id]
		if dialogue.has(raw_id): entry["dialogue"]=dialogue[raw_id]
		if not _json_tree(entry): continue
		# Never freeze the actual live scoreboard or another subsystem's data.
		entry=entry.duplicate(true)
		_freeze(entry)
		records[raw_id]=entry
		if records.size()==PAGE_ROWS:
			_seal(archive,maps,records)
			records={}
	if not records.is_empty(): _seal(archive,maps,records)

static func _seal(archive: Dictionary,maps: Dictionary,records: Dictionary) -> void:
	var s := _state(archive)
	if s.is_empty():
		if archive.has(FIELD): return
		s={"version":VERSION,"index":{},"pages":{}}
		archive[FIELD]=s
	var index: Dictionary=s["index"]
	var pages: Dictionary=s["pages"]
	if s.is_read_only(): return
	for id in records:
		if index.has(id) or not maps.has(id): return
	# Published snapshots share read-only maps. Detach only on new archive writes.
	if index.is_read_only():
		index=index.duplicate()
		s["index"]=index
	if pages.is_read_only():
		pages=pages.duplicate()
		s["pages"]=pages
	var page_id := "p"+str(records.keys()[0])
	while pages.has(page_id): page_id+="_"
	var page := {"records":records}
	_freeze(page)
	pages[page_id]=page
	for id in records: index[id]=page_id
	# Commit the complete indexed page BEFORE removing hot references.
	# All records remain present in the same career and the same checkpoint.
	for id in records: maps.erase(id)

# Copy only mutable containers. Sealed pages are read-only and can be shared
# with the existing save worker; replacing a page never mutates old snapshots.
static func snapshot(career: Dictionary) -> Dictionary:
	var s := live_state(career)
	if s.is_empty(): return {}
	var index: Dictionary=s["index"]
	var pages: Dictionary=s["pages"]
	var copy := s.duplicate()
	copy["index"]={}
	copy["pages"]={}
	copy=copy.duplicate(true)
	# Freeze the scalar index once; reuse it until a new page is published.
	var index_safe := true
	if not index.is_read_only():
		for id in index:
			if not id is String or not index[id] is String:
				index_safe=false
				break
		if index_safe: index.make_read_only()
	copy["index"]=index if index_safe else index.duplicate(true)
	# The page directory can also be shared once all pages are sealed.
	if not pages.is_read_only():
		var all_sealed := true
		for id in pages:
			var page: Variant=pages[id]
			if page is Dictionary and (page.is_read_only() or _resident_scalar_page(page) or _json_tree(page)):
				_freeze(page)
			else:
				all_sealed=false
		if all_sealed: pages.make_read_only()
	if pages.is_read_only():
		copy["pages"]=pages
	else:
		var detached: Dictionary={}
		for id in pages:
			var page: Variant=pages[id]
			if page is Dictionary and page.is_read_only(): detached[id]=page
			elif page is Dictionary or page is Array: detached[id]=page.duplicate(true)
			else: detached[id]=page
		copy["pages"]=detached
	return copy

static func _pack(page: Dictionary,resident: bool=false) -> Dictionary:
	var records: Variant=page.get("records")
	if not records is Dictionary or records.is_empty() or records.size()>PAGE_ROWS: return {}
	# Do not discard future fields or unrecognized page data.
	if page.size()!=1 or not _json_tree(records): return {}
	var raw := JSON.stringify(records,"",true,true).to_utf8_buffer()
	if raw.is_empty() or raw.size()>MAX_PAGE_RAW: return {}
	var digest := Codec._raw_digest(raw)
	if digest.length()!=64: return {}
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	if packed.is_empty() or packed.decompress(raw.size(),FileAccess.COMPRESSION_ZSTD)!=raw: return {}
	# The writer, acknowledged live page and next checkpoint index retain
	# one immutable object. Avoid the wrapper overhead on tiny pages.
	var body: Variant=NativeArchive.ResidentBody.new(packed,true) if resident and packed.size()>=192 else Marshalls.raw_to_base64(packed)
	var out := {"bytes":raw.size(),"digest":digest,"zstd":body}
	out.make_read_only()
	return out

# Worker-only: prepare an owned shallow root/branch copy. The original
# career is never mutated. Unsupported/oversized pages stay in raw form.
static func prepare_for_write(career: Dictionary,resident_min_rows: int=0) -> Dictionary:
	var s := live_state(career)
	if s.is_empty(): return {}
	# Keep the portable API and small monolithic checkpoints unchanged.
	var resident: bool=resident_min_rows>0 and s["index"].size()>=resident_min_rows and NativeArchive.resident_allowed()
	var replacements: Dictionary={}
	var pages: Dictionary=s["pages"]
	for id in pages:
		var page: Variant=pages[id]
		if not page is Dictionary or not page.has("records"): continue
		var packed := _pack(page,resident)
		if not packed.is_empty(): replacements[id]={"before":page,"after":packed}
	if replacements.is_empty(): return {}
	var root := career.duplicate()
	var archive: Dictionary=career["profile_match_archive"].duplicate()
	var cold := s.duplicate()
	var encoded := pages.duplicate()
	for id in replacements: encoded[id]=replacements[id]["after"]
	cold["pages"]=encoded
	archive[FIELD]=cold
	root["profile_match_archive"]=archive
	return {"career":root,"replacements":replacements}

# Main-thread acknowledgement AFTER the exact checkpoint was verified and
# published. A newer page/slot is never overwritten by a stale worker.
static func apply_compaction(target: Dictionary,replacements: Dictionary) -> void:
	if target.is_empty() or target.is_read_only() or not target.get("pages") is Dictionary: return
	var pages: Dictionary=target["pages"]
	for id in replacements:
		var change: Dictionary=replacements[id]
		if pages.has(id) and is_same(pages[id],change["before"]):
			if pages.is_read_only():
				pages=pages.duplicate()
				target["pages"]=pages
			pages[id]=change["after"]

# Only immutable packed scalar pages may be used as cache identity keys.
# A loaded mutable page or unknown format always takes the verified path.
static func is_sealed_packed(page: Dictionary) -> bool:
	return page.is_read_only() and page.size()==3 and page.has_all(["bytes","digest","zstd"]) and (page["bytes"] is int or page["bytes"] is float) and page["digest"] is String and page["zstd"] is String

# Disk pages are actual runtime Objects, not magic JSON fields that could
# be forged by a legacy checkpoint. They are only installed after publish.
static func is_disk_page(page: Dictionary) -> bool:
	return page.get("_runtime_disk_page") is DiskPage

static func is_resident_page(page: Dictionary) -> bool:
	return page.get("zstd") is NativeArchive.ResidentBody

static func _resident_scalar_page(page: Dictionary) -> bool:
	return is_resident_page(page) and page.size()==3 and (page.get("bytes") is float or page.get("bytes") is int) and page.get("digest") is String

# Both private forms require the page-aware streaming writer; only a disk
# locator needs the stronger existing fail-closed monolithic fallback guard.
static func has_runtime_pages(career: Dictionary) -> bool:
	return _has_runtime_pages(career,true)

static func has_disk_pages(career: Dictionary) -> bool:
	return _has_runtime_pages(career,false)

static func _has_runtime_pages(career: Dictionary,resident_too: bool) -> bool:
	var s:=live_state(career)
	if s.is_empty(): return false
	for id in s["pages"]:
		var page: Variant=s["pages"][id]
		if page is Dictionary and (is_disk_page(page) or (resident_too and is_resident_page(page))): return true
	return false

# Readers and pending snapshots share the locator for each immutable page.
# Publish the new file and update its offsets as one operation for readers.
static var _publish_lock:=Mutex.new()

static func publish_checkpoint(temp: String,path: String,checkpoint: Dictionary,replacements: Dictionary) -> Dictionary:
	if not checkpoint.is_empty():
		var file:=FileAccess.open(temp,FileAccess.READ)
		if file==null: return {}
		checkpoint["file_bytes"]=file.get_length()
		file.close()
	_publish_lock.lock()
	var result: Dictionary={}
	if DirAccess.rename_absolute(temp,path)==OK:
		result["replacements"]=disk_replacements(path,checkpoint,replacements)
	_publish_lock.unlock()
	return result

static func materialize_page(page: Dictionary) -> Dictionary:
	if is_resident_page(page):
		# Only the private body changes representation. Keep every other field,
		# original insertion order and JSON numeric type; never mutate the live page.
		var portable:=page.duplicate()
		var body: NativeArchive.ResidentBody=page["zstd"]
		portable["zstd"]=body.text()
		return portable
	if not is_disk_page(page): return page
	var backing: DiskPage=page["_runtime_disk_page"]
	_publish_lock.lock()
	var result:=backing.materialize()
	_publish_lock.unlock()
	return result

# Exceptional old monolithic writer only: it needs the complete portable
# object. The regular writer and gameplay materialize at most one page.
static func portable_for_fallback(career: Dictionary) -> Dictionary:
	var s:=live_state(career)
	if s.is_empty(): return career
	var pages: Dictionary=s["pages"]
	var ordinary: Dictionary={}
	for id in pages:
		var page: Variant=pages[id]
		if page is Dictionary and is_resident_page(page):
			if ordinary.is_empty(): ordinary=pages.duplicate()
			ordinary[id]=materialize_page(page)
	if ordinary.is_empty(): return career
	var root:=career.duplicate()
	var archive: Dictionary=career["profile_match_archive"].duplicate()
	var cold:=s.duplicate()
	cold["pages"]=ordinary
	archive[FIELD]=cold
	root["profile_match_archive"]=archive
	return root

static func disk_matches(page: Dictionary,path: String,checkpoint: Dictionary,frames: Array) -> bool:
	if not is_disk_page(page): return false
	var backing: DiskPage=page["_runtime_disk_page"]
	return backing.matches_checkpoint(path,checkpoint,frames)

# Rebase the backing shared by earlier snapshots before acknowledging the
# new locator. Failed writes never change a live page.
static func disk_replacements(path: String,checkpoint: Dictionary,replacements: Dictionary) -> Dictionary:
	if not checkpoint.has_all(["file_bytes","raw_bytes","digest","page_frames","page_sources"]): return replacements
	var enabled:=OS.get_environment("NR_ENABLE_DISK_COLD_PAGES")=="1"
	var result:=replacements.duplicate()
	var sources: Dictionary=checkpoint["page_sources"]
	for id in sources.keys():
		var page: Dictionary=sources[id]
		var already:=is_disk_page(page)
		if not already:
			if not enabled or not is_sealed_packed(page): continue
			var count:=float(page["bytes"])
			if not is_finite(count) or count!=floorf(count) or count<=0 or count>MAX_PAGE_RAW: continue
			if page["digest"].length()!=64 or not page["digest"].is_valid_hex_number(false) or page["zstd"].is_empty() or page["zstd"].length()>MAX_PAGE_RAW*2: continue
		var frames: Variant=checkpoint["page_frames"].get(id)
		if not frames is Array or frames.is_empty() or frames.size()>DiskPage.MAX_FRAMES: continue
		var backing: DiskPage=page["_runtime_disk_page"] if already else DiskPage.new()
		backing.configure(path,checkpoint,frames,page)
		var locator: Dictionary={"bytes":page["bytes"],"digest":page["digest"],"_runtime_disk_page":backing}
		locator.make_read_only()
		var before: Dictionary=page
		if result.has(id): before=result[id]["before"]
		result[id]={"before":before,"after":locator}
		sources[id]=locator
	return result

static func clear_cache() -> void:
	_cache_lock.lock()
	_cache.clear()
	_cache_raw=0
	_cache_hits=0
	_cache_misses=0
	_cache_epoch+=1
	_cache_lock.unlock()

static func cache_metrics() -> Dictionary:
	_cache_lock.lock()
	var result := {"pages":_cache.size(),"raw_bytes":_cache_raw,"hits":_cache_hits,"misses":_cache_misses,"limit_bytes":CACHE_MAX_RAW}
	_cache_lock.unlock()
	return result

static func _decode_page(page: Dictionary) -> Dictionary:
	if not is_sealed_packed(page) and not is_disk_page(page) and not (page.is_read_only() and _resident_scalar_page(page)): return _decode_page_uncached(page)
	_cache_lock.lock()
	for i in range(_cache.size()):
		if is_same(_cache[i]["source"],page):
			var item: Dictionary=_cache.pop_at(i)
			_cache.append(item)
			_cache_hits+=1
			var records: Dictionary=item["records"]
			_cache_lock.unlock()
			return records
	_cache_misses+=1
	var epoch := _cache_epoch
	_cache_lock.unlock()
	# Decompress and hash outside the mutex. A bad page is never cached.
	var decoded := _decode_page_uncached(page)
	if decoded.is_empty(): return decoded
	var count := int(page["bytes"])
	if count>CACHE_MAX_RAW: return decoded
	_freeze(decoded)
	_cache_lock.lock()
	# A slot switch can clear the cache while a worker is decoding.
	if epoch!=_cache_epoch:
		_cache_lock.unlock()
		return decoded
	for item in _cache:
		if is_same(item["source"],page):
			_cache_lock.unlock()
			return decoded
	while not _cache.is_empty() and (_cache.size()>=CACHE_MAX_PAGES or _cache_raw+count>CACHE_MAX_RAW):
		var evicted: Dictionary=_cache.pop_front()
		_cache_raw-=int(evicted["bytes"])
	_cache.append({"source":page,"records":decoded,"bytes":count})
	_cache_raw+=count
	_cache_lock.unlock()
	return decoded

static func _decode_page_uncached(page: Dictionary) -> Dictionary:
	if is_disk_page(page) or is_resident_page(page):
		var materialized:=materialize_page(page)
		if materialized.is_empty(): return {}
		return _decode_page_uncached(materialized)
	if page.get("records") is Dictionary: return page["records"]
	var count: Variant=page.get("bytes")
	var digest: Variant=page.get("digest")
	var encoded: Variant=page.get("zstd")
	if not (count is int or count is float) or not is_finite(float(count)) or float(count)!=floorf(float(count)) or count<=0 or count>MAX_PAGE_RAW: return {}
	if not digest is String or digest.length()!=64 or not digest.is_valid_hex_number(false): return {}
	if not encoded is String or encoded.is_empty() or encoded.length()>MAX_PAGE_RAW*2: return {}
	var packed := Marshalls.base64_to_raw(encoded)
	if packed.is_empty(): return {}
	var raw := packed.decompress(int(count),FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=int(count) or Codec._raw_digest(raw)!=digest: return {}
	var decoded: Variant=JSON.parse_string(raw.get_string_from_utf8())
	if not decoded is Dictionary or decoded.size()>PAGE_ROWS: return {}
	restore_counter_types(decoded)
	return decoded

# JSON decodes every number as a float. Normalize only the integer fields
# of newly parsed pages, before caching/freezing. Ratings and unknown fields
# must keep their precision, including values from future schemas.
static func _counter(value: Variant) -> bool:
	return value is float and is_finite(value) and absf(value)<9007199254740992.0 and value==floorf(value)

static func restore_counter_types(records: Dictionary) -> void:
	for record in records.values():
		if not record is Dictionary: continue
		var card_data: Variant=record.get("card")
		if card_data is Dictionary:
			for field in ["day","our_score","enemy_score","started_at","finished_at"]:
				if _counter(card_data.get(field)): card_data[field]=int(card_data[field])
			var board: Variant=card_data.get("scoreboard")
			if board is Array:
				for row in board:
					if not row is Dictionary: continue
					for field in ["team","kills","deaths","assists","headshots"]:
						if _counter(row.get(field)): row[field]=int(row[field])
		var dialogue: Variant=record.get("dialogue")
		if dialogue is Array:
			for item in dialogue:
				if not item is Array or item.size()!=4: continue
				for i in 3:
					if _counter(item[i]): item[i]=int(item[i])

# Borrow only inside this module; the read entry points detach their results
# from sealed pages. Decompression is still bounded to one indexed page.
static func _lookup_record(archive: Dictionary,id: String) -> Dictionary:
	var s := _state(archive)
	if s.is_empty(): return {}
	var page_id: Variant=s["index"].get(id)
	if not page_id is String: return {}
	var page := _dict(s["pages"].get(page_id))
	if page.is_empty(): return {}
	var records := _decode_page(page)
	return _dict(records.get(id))

# Internal consumers only: this preserves the private detached record API.
static func record_for(archive: Dictionary,id: String) -> Dictionary:
	return _lookup_record(archive,id).duplicate(true)

static func card(archive: Dictionary,id: String) -> Dictionary:
	# Deep-copy the public card, not the unrelated identity/dialogue branches.
	return _dict(_lookup_record(archive,id).get("card")).duplicate(true)
