extends RefCounted

# A runtime-only locator into a verified portable NRZ2 checkpoint.
# The primary and its independent previous backup remain the authority.
# No Object or locator is ever written into a save.
const Codec = preload("res://scripts/career_save_codec.gd")
const MAX_FRAMES := 64
const MAX_JSON_BYTES := 20*1024*1024

var _path: String
var _header: Dictionary
var _frames: Array
var _bytes: int
var _digest: String

func configure(path: String,checkpoint: Dictionary,frames: Array,page: Dictionary) -> void:
	_path=path
	_header={"digest":checkpoint["digest"],"raw_bytes":checkpoint["raw_bytes"],"file_bytes":checkpoint["file_bytes"]}
	_frames=frames.duplicate(true)
	_bytes=int(page["bytes"])
	_digest=str(page["digest"])

func matches_checkpoint(path: String,checkpoint: Dictionary,frames: Array) -> bool:
	return path==_path and checkpoint.get("digest")==_header["digest"] and checkpoint.get("raw_bytes")==_header["raw_bytes"] and checkpoint.get("file_bytes")==_header["file_bytes"] and frames==_frames

func materialize() -> Dictionary:
	var page:=_read(_path)
	# Rotation can move the referenced checkpoint to its independent .bak.
	# Always match the old exact header and all frame hashes, never just ID.
	if page.is_empty(): page=_read(_path+".bak")
	return page

func _read(path: String) -> Dictionary:
	var source:=FileAccess.open(path,FileAccess.READ)
	if source==null: return {}
	var page:=_read_open(source)
	source.close()
	return page

func _read_open(source: FileAccess) -> Dictionary:
	var size:=source.get_length()
	if size!=int(_header["file_bytes"]) or size<=Codec.HEADER_BYTES or _frames.is_empty() or _frames.size()>MAX_FRAMES: return {}
	if not Codec.chunked(source.get_buffer(4).get_string_from_ascii()) or source.get_64()!=int(_header["raw_bytes"]) or source.get_buffer(64).get_string_from_ascii()!=_header["digest"]: return {}
	var raw:=PackedByteArray()
	var next_offset:=-1
	for frame in _frames:
		var offset:=int(frame.get("offset",-1))
		if offset<Codec.HEADER_BYTES or offset>size-8 or (next_offset>=0 and next_offset!=offset): return {}
		source.seek(offset)
		var count:=source.get_32()
		var stored:=source.get_32()
		if count<=0 or count>Codec.CHUNK_BYTES or stored<0 or stored>=count or raw.size()+count>MAX_JSON_BYTES: return {}
		var payload_size:=count if stored==0 else stored
		if payload_size>size-source.get_position(): return {}
		var block:=source.get_buffer(payload_size)
		if block.size()!=payload_size: return {}
		next_offset=source.get_position()
		if stored>0: block=block.decompress(count,FileAccess.COMPRESSION_ZSTD)
		if block.size()!=count or Codec._raw_digest(block)!=str(frame.get("digest","")): return {}
		raw.append_array(block)
	var decoded: Variant=JSON.parse_string(raw.get_string_from_utf8())
	if not decoded is Dictionary or decoded.size()!=3 or not decoded.has_all(["bytes","digest","zstd"]) or decoded.get("bytes")!=_bytes or decoded.get("digest")!=_digest or not decoded.get("zstd") is String: return {}
	return decoded
