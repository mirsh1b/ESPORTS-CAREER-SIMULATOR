extends RefCounted

# Small independent blocks inside table rows. Length is checked before use.
# These contain only fixed-width numbers, never Variants or serialized objects.
const LIMIT:=4*1024*1024

static func encode(bytes: PackedByteArray) -> Array:
	if bytes.is_empty() or bytes.size()>LIMIT: return []
	var compressed:=bytes.compress(FileAccess.COMPRESSION_ZSTD)
	if compressed.is_empty() or compressed.size()>=bytes.size(): return [0,Marshalls.raw_to_base64(bytes)]
	return [bytes.size(),Marshalls.raw_to_base64(compressed)]

static func decode(block: Variant) -> PackedByteArray:
	if not block is Array or block.size()!=2 or not block[1] is String or block[1].length()>6*1024*1024: return PackedByteArray()
	var size: Variant=block[0]
	if not (size is int or size is float) or size<0 or size>LIMIT or int(size)!=size: return PackedByteArray()
	var bytes:=Marshalls.base64_to_raw(block[1])
	if bytes.is_empty() or bytes.size()>LIMIT or Marshalls.raw_to_base64(bytes)!=block[1]: return PackedByteArray()
	if size==0: return bytes
	if bytes.size()>=size: return PackedByteArray()
	var raw:=bytes.decompress(int(size),FileAccess.COMPRESSION_ZSTD)
	return raw if raw.size()==size else PackedByteArray()
