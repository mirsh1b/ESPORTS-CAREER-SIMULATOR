extends RefCounted

# Independent UTF-8 blocks inside the largest dictionaries. Preserve the
# original JSON numbers and key order, including unknown/imported fields.
# Cold archive pages remain separately seekable and are never wrapped.
const Block=preload("res://scripts/career_numeric_block.gd")
const Native=preload("res://scripts/career_native_archive_read.gd")
const FIELDS:=["team_chemistry","aim_hub","cybershoke","team_life","faceit_moderation","faceit_ranked_contacts_v1","identity_account_suspicion_v1"]
const HOT:=["maps","identity_by_match"]
const ARCHIVE:="profile_match_archive"
const TAG:="nr_blocks_v1"
const MAX_BYTES:=256*1024*1024
const MARK:="\t\t"

static func marked(bytes: PackedByteArray) -> bool:
	# Two literal tabs after the root colon are reserved in NRZ3. A string
	# containing the tag (or an unrelated application array) is ordinary data.
	var colon:=bytes.find(58)
	return colon>=0 and colon<160 and colon+2<bytes.size() and bytes[colon+1]==9 and bytes[colon+2]==9

static func _restore(owner: Dictionary,key: String,owned: bool=false) -> bool:
	var value: Variant=owner.get(key)
	if not value is Array or value.is_empty() or value[0]!=TAG: return true
	if value.size()<2 or value.size()>1025: return false
	var bytes:=PackedByteArray()
	for i in range(1,value.size()):
		var part:=Block.decode(value[i])
		if part.is_empty() or bytes.size()+part.size()>MAX_BYTES: return false
		bytes.append_array(part)
	if owned:
		var fast:=Native.try_json(bytes)
		if not fast.is_empty():
			owner[key]=fast
			return true
	var json:=JSON.new()
	if json.parse(bytes.get_string_from_utf8())!=OK or not json.data is Dictionary: return false
	owner[key]=json.data
	return true

static func restore(section: Dictionary,owned: bool=false) -> bool:
	if section.size()!=1: return false
	var field: String=section.keys()[0]
	if field in FIELDS: return _restore(section,field,owned)
	if field!=ARCHIVE or not section[field] is Dictionary: return false
	for key in HOT:
		if not _restore(section[field],key,owned): return false
	return true
