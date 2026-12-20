extends RefCounted

# Direct materialization of the common packed ASCII page/index subtree.
# This code does not do file IO, decode page payloads, or change any checks.
const FIELD := "profile_match_archive"
const COLD := "cold_match_archive_v1"
const CORE := &"NRNativeCoreV1"
const METHOD := &"archive_cold_section_v2"
const MIN_BYTES := 256 * 1024

static func enabled() -> bool:
	return OS.get_environment("NR_EXPERIMENT_NATIVE_ARCHIVE_PARSE")=="1" and ClassDB.class_exists(CORE) and ClassDB.class_has_method(CORE,METHOD)

# Both container and C++ outputs are private scratch until the caller accepts
# the whole section. Unknown/malformed/ambiguous shapes use original bytes.
static func _ordinary_part(bytes: PackedByteArray,begin: int,end: int,opening: bool) -> Variant:
	if begin==-1 and end==-1: return {}
	if begin<0 or end<=begin+1 or end>bytes.size(): return null
	var section:=bytes.slice(begin,end)
	# Original UTF-8 and Godot's JSON parser for every ordinary field:
	# interchangeable before/after the cold member in old and new saves.
	if opening: section[0]=123
	else: section[section.size()-1]=125
	var stock:=JSON.new()
	if stock.parse(section.get_string_from_utf8())!=OK or not stock.data is Dictionary: return null
	return stock.data

static func try_parse(bytes: PackedByteArray) -> Dictionary:
	var parsed: Variant=ClassDB.class_call_static(CORE,METHOD,bytes)
	if not parsed is Dictionary or not parsed.get("cold") is Dictionary: return {}
	var before: Variant=_ordinary_part(bytes,parsed["prefix_begin"],parsed["prefix_end"],false)
	if not before is Dictionary or before.has(COLD): return {}
	var after: Variant=_ordinary_part(bytes,parsed["begin"],parsed["end"],true)
	if not after is Dictionary or after.has(COLD): return {}
	# Reproduce insertion-order semantics, including duplicates of ordinary
	# keys on opposite sides. A duplicate cold key always takes stock fallback.
	before[COLD]=parsed["cold"]
	before.merge(after,true)
	if OS.get_environment("NR_TRACE_NATIVE_ARCHIVE_PARSE")=="1":
		var generic_bytes:int=parsed["prefix_end"]-parsed["prefix_begin"]+parsed["end"]-parsed["begin"]
		print("NATIVE ARCHIVE READ | rows=",before[COLD]["index"].size()," pages=",before[COLD]["pages"].size()," bytes=",bytes.size()," generic_bytes=",generic_bytes)
	return {FIELD:before}
