extends RefCounted

# Direct materialization of the common packed ASCII page/index subtree.
# This code does not do file IO, decode page payloads, or change any checks.
const FIELD := "profile_match_archive"
const COLD := "cold_match_archive_v1"
const CORE := &"NRNativeCoreV1"
const METHOD := &"archive_cold_section_v2"
const JSON_METHOD := &"career_json_v1"
const MIN_BYTES := 256 * 1024
const RESIDENT_METHOD := &"archive_cold_resident_v3"
const RESIDENT_SECTION_MIN := 32 * 1024 * 1024
const RESIDENT_BODY_MIN := 16 * 1024 * 1024
const RESIDENT_DISABLE := "NR_DISABLE_ADAPTIVE_ARCHIVE"

# Loaded pages retain the original ASCII including Base64 padding. Newly
# compressed pages already own the Zstd bytes, so encode them only when
# emitting portable text. No mutable buffer escapes to callers.
class ResidentBody:
	var _data: PackedByteArray
	var _binary: bool
	func _init(owned: PackedByteArray,binary: bool=false) -> void:
		_data=owned
		_binary=binary
	func text() -> String:
		return Marshalls.raw_to_base64(_data) if _binary else _data.get_string_from_ascii()
	func size() -> int:
		return _data.size()

static func resident_allowed() -> bool:
	# New pages already have a verified Zstd body. Only parsing existing
	# archives needs a verified native V3 reader. Honor controls on both paths.
	return OS.get_environment(RESIDENT_DISABLE)!="1" and OS.get_environment("NR_DISABLE_NATIVE")!="1" and not OS.has_environment("NR_EXPERIMENT_NATIVE_ARCHIVE_PARSE") and OS.get_environment("NR_EXPERIMENT_LOAD_ARCHIVE_LITERALS")!="1" and OS.get_environment("NR_ENABLE_DISK_COLD_PAGES")!="1"

static func resident_enabled() -> bool:
	return resident_allowed() and ClassDB.class_exists(CORE) and ClassDB.class_has_method(CORE,RESIDENT_METHOD)

static func enabled() -> bool:
	return OS.get_environment("NR_EXPERIMENT_NATIVE_ARCHIVE_PARSE")=="1" and ClassDB.class_exists(CORE) and ClassDB.class_has_method(CORE,METHOD)

# Both container and C++ outputs are private scratch until the caller accepts
# the whole section. Unknown/malformed/ambiguous shapes use original bytes.
static func try_json(bytes: PackedByteArray) -> Dictionary:
	if bytes.size()<32*1024 or not ClassDB.class_exists(CORE) or not ClassDB.class_has_method(CORE,JSON_METHOD): return {}
	if OS.get_environment("NR_DISABLE_NATIVE")=="1": return {}
	var result: Variant=ClassDB.class_call_static(CORE,JSON_METHOD,bytes)
	return result if result is Dictionary else {}

static func _ordinary_part(bytes: PackedByteArray,begin: int,end: int,opening: bool) -> Variant:
	if begin==-1 and end==-1: return {}
	if begin<0 or end<=begin+1 or end>bytes.size(): return null
	var section:=bytes.slice(begin,end)
	# Keep the original UTF-8 on native decline, including unusual escapes.
	if opening: section[0]=123
	else: section[section.size()-1]=125
	var fast:=try_json(section)
	if not fast.is_empty(): return fast
	var stock:=JSON.new()
	if stock.parse(section.get_string_from_utf8())!=OK or not stock.data is Dictionary: return null
	return stock.data

static func try_parse(bytes: PackedByteArray) -> Dictionary:
	return _assemble(bytes,ClassDB.class_call_static(CORE,METHOD,bytes),false)

static func try_resident(bytes: PackedByteArray) -> Dictionary:
	if bytes.size()<RESIDENT_SECTION_MIN or not resident_enabled(): return {}
	return _assemble(bytes,ClassDB.class_call_static(CORE,RESIDENT_METHOD,bytes),true)

static func _assemble(bytes: PackedByteArray,parsed: Variant,resident: bool) -> Dictionary:
	if not parsed is Dictionary or not parsed.get("cold") is Dictionary: return {}
	if resident:
		if not parsed.get("resident_bytes") is int or parsed["resident_bytes"]<RESIDENT_BODY_MIN: return {}
		for key in ["begin","end","prefix_begin","prefix_end"]:
			if not parsed.get(key) is int: return {}
	var before: Variant=_ordinary_part(bytes,parsed["prefix_begin"],parsed["prefix_end"],false)
	if not before is Dictionary or before.has(COLD): return {}
	var after: Variant=_ordinary_part(bytes,parsed["begin"],parsed["end"],true)
	if not after is Dictionary or after.has(COLD): return {}
	if resident:
		# An incomplete result, dangling reference or changed ABI is NEVER a
		# partial success. On decline the caller still owns the original section.
		var cold: Dictionary=parsed["cold"]
		if cold.get("version")!=1 or not cold.get("pages") is Dictionary or not cold.get("index") is Dictionary: return {}
		var pages: Dictionary=cold["pages"]
		var index: Dictionary=cold["index"]
		if index.is_empty() or index.size()>32*pages.size(): return {}
		for id in index:
			if not id is String or id.is_empty() or not pages.has(index[id]): return {}
		var total:=0
		for id in pages:
			var page: Variant=pages[id]
			if not page is Dictionary or not page.get("zstd") is PackedByteArray: return {}
			var body: PackedByteArray=page["zstd"]
			total+=body.size()
			page["zstd"]=ResidentBody.new(body)
		if total<RESIDENT_BODY_MIN or total!=parsed.get("resident_bytes"): return {}
		if OS.get_environment("NR_TRACE_NATIVE_ARCHIVE_PARSE")=="1":
			print("ADAPTIVE ARCHIVE RESIDENT | pages=",pages.size()," ascii_bytes=",total," section_bytes=",bytes.size())
	# Reproduce insertion-order semantics, including duplicates of ordinary
	# keys on opposite sides. A duplicate cold key always takes stock fallback.
	before[COLD]=parsed["cold"]
	before.merge(after,true)
	if OS.get_environment("NR_TRACE_NATIVE_ARCHIVE_PARSE")=="1":
		var generic_bytes:int=parsed["prefix_end"]-parsed["prefix_begin"]+parsed["end"]-parsed["begin"]
		print("NATIVE ARCHIVE READ | rows=",before[COLD]["index"].size()," pages=",before[COLD]["pages"].size()," bytes=",bytes.size()," generic_bytes=",generic_bytes)
	return {FIELD:before}
