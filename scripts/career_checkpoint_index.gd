extends RefCounted

# A disposable sidecar for direct reads of individual cold pages in NRZ2/NRZ3.
# It contains offsets and IDs, never the only copy of a match or its proof.
# Older readers and launcher backups remain independent of this index.
const Codec = preload("res://scripts/career_save_codec.gd")
const Cold = preload("res://scripts/cold_match_archive.gd")
const SUFFIX := ".archive-index.json"
const VERSION := 1
const MAX_INDEX_BYTES := 64 * 1024 * 1024
const MAX_PAGE_JSON_BYTES := 20 * 1024 * 1024
const MAX_PAGE_FRAMES := 64

static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floorf(float(value)) and absf(float(value))<9007199254740992.0

static func _hex(value: Variant) -> bool:
	return value is String and value.length()==64 and value.is_valid_hex_number(false)

# Called only after the new portable checkpoint has passed independent
# verification and been atomically published. A failed sidecar is harmless.
static func publish(path: String, career: Dictionary, checkpoint: Dictionary) -> bool:
	var pages: Variant=checkpoint.get("page_frames")
	var cold := Cold.live_state(career)
	if cold.is_empty() or not pages is Dictionary or pages.is_empty() or not _hex(checkpoint.get("digest")): return false
	var source := FileAccess.open(path,FileAccess.READ)
	if source==null: return false
	var physical_size := source.get_length()
	source.close()
	var metadata := {"version":VERSION,"digest":checkpoint["digest"],"raw_bytes":checkpoint["raw_bytes"],"file_bytes":physical_size,"pages":pages,"matches":cold["index"]}
	var raw := JSON.stringify(metadata,"",true,true).to_utf8_buffer()
	if raw.is_empty() or raw.size()>MAX_INDEX_BYTES: return false
	var stage := path+SUFFIX+".tmp"
	var output := FileAccess.open(stage,FileAccess.WRITE)
	if output==null: return false
	output.store_buffer(raw)
	output.flush()
	var ok := output.get_error()==OK
	output.close()
	if not ok or FileAccess.get_sha256(stage)!=Codec._raw_digest(raw) or DirAccess.rename_absolute(stage,path+SUFFIX)!=OK:
		DirAccess.remove_absolute(stage)
		return false
	return true

static func _read_index(path: String) -> Dictionary:
	var file := FileAccess.open(path+SUFFIX,FileAccess.READ)
	if file==null: return {}
	var size := file.get_length()
	if size<=0 or size>MAX_INDEX_BYTES:
		file.close()
		return {}
	var raw := file.get_buffer(size)
	file.close()
	if raw.size()!=size: return {}
	var value: Variant=JSON.parse_string(raw.get_string_from_utf8())
	if not value is Dictionary or value.get("version")!=VERSION or not _hex(value.get("digest")) or not _integer(value.get("raw_bytes")) or not _integer(value.get("file_bytes")) or not value.get("pages") is Dictionary or not value.get("matches") is Dictionary: return {}
	return value

# The live manager can supply its own trusted publication metadata, rather
# than allowing a stale/malformed sidecar to choose which match is returned.
static func read_verified_card(path: String,match_id: String,checkpoint: Dictionary) -> Dictionary:
	var matches: Variant=checkpoint.get("page_matches")
	var pages: Variant=checkpoint.get("page_frames")
	if match_id.is_empty() or not matches is Dictionary or not pages is Dictionary: return {}
	var page_id: Variant=matches.get(match_id)
	if not page_id is String: return {}
	var frames: Variant=pages.get(page_id)
	if not frames is Array or frames.is_empty() or frames.size()>MAX_PAGE_FRAMES: return {}
	if not _hex(checkpoint.get("digest")) or not _integer(checkpoint.get("raw_bytes")) or not _integer(checkpoint.get("file_bytes")): return {}
	var source := FileAccess.open(path,FileAccess.READ)
	if source==null: return {}
	var record := _read_record_from_file(source,checkpoint,frames,match_id)
	source.close()
	var card: Variant=record.get("card")
	return card if card is Dictionary else {}

# Validate the bound checkpoint header and every requested frame. An older,
# missing, damaged or oversized sidecar never authorizes a fabricated card.
static func read_record(path: String,match_id: String) -> Dictionary:
	if match_id.is_empty(): return {}
	var meta := _read_index(path)
	if meta.is_empty(): return {}
	var page_id: Variant=meta["matches"].get(match_id)
	if not page_id is String: return {}
	var frames: Variant=meta["pages"].get(page_id)
	if not frames is Array or frames.is_empty() or frames.size()>MAX_PAGE_FRAMES: return {}
	var source := FileAccess.open(path,FileAccess.READ)
	if source==null: return {}
	var record := _read_record_from_file(source,meta,frames,match_id)
	source.close()
	return record

static func _read_record_from_file(source: FileAccess,meta: Dictionary,frames: Array,match_id: String) -> Dictionary:
	var size := source.get_length()
	if size<=Codec.HEADER_BYTES or size!=int(meta["file_bytes"]): return {}
	if not Codec.chunked(source.get_buffer(4).get_string_from_ascii()) or source.get_64()!=int(meta["raw_bytes"]) or source.get_buffer(64).get_string_from_ascii()!=meta["digest"]: return {}
	var raw := PackedByteArray()
	var next_offset := -1
	for frame in frames:
		if not frame is Dictionary or not _integer(frame.get("offset")) or not _hex(frame.get("digest")): return {}
		var offset := int(frame["offset"])
		if offset<Codec.HEADER_BYTES or offset>size-8 or (next_offset>=0 and next_offset!=offset): return {}
		source.seek(offset)
		var count := source.get_32()
		var stored := source.get_32()
		if count<=0 or count>Codec.CHUNK_BYTES or stored<0 or stored>=count or raw.size()+count>MAX_PAGE_JSON_BYTES: return {}
		var payload_size := count if stored==0 else stored
		if payload_size>size-source.get_position(): return {}
		var block := source.get_buffer(payload_size)
		if block.size()!=payload_size: return {}
		next_offset=source.get_position()
		if stored>0: block=block.decompress(count,FileAccess.COMPRESSION_ZSTD)
		if block.size()!=count or Codec._raw_digest(block)!=frame["digest"]: return {}
		raw.append_array(block)
	var page: Variant=JSON.parse_string(raw.get_string_from_utf8())
	if not page is Dictionary: return {}
	if page.get("records") is Dictionary: Cold.restore_counter_types(page["records"])
	var records := Cold._decode_page(page)
	var record: Variant=records.get(match_id)
	return record if record is Dictionary else {}

# The public accessor never exposes private identity or dialogue evidence.
static func read_card(path: String,match_id: String) -> Dictionary:
	var record := read_record(path,match_id)
	var card: Variant=record.get("card")
	return card if card is Dictionary else {}
