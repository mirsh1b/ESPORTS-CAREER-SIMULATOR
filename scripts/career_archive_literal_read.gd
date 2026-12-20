extends RefCounted
## The normal JSON reader copies each large already-literal packed history
## string through the tokenizer while keeping the ENTIRE UTF-32 archive
## text alive. On canonical old archive rows, take the same Godot String
## directly while its original authenticated frame is in hand instead.
## No page is skipped, unfolded, deferred or bound to an external file.
## Every field, byte, key order and value type still comes from the source.
const MARK := "__nr_literal_restore_"
const FIELD := "profile_match_archive"
const TAG := '"zstd":"'
const MIN_LEAF := 1024
const MAX_LEAVES := 262144
# RegEx offsets on this 1-byte-to-1-codepoint Latin-1 scan match offsets in
# the ORIGINAL buffer, even if ordinary untouched fields contain UTF-8.
# We capture only unescaped ASCII inside literal quotes, never arbitrary
# UTF-8 text or JSON numbers. Strings may be semantically invalid Base64;
# as in the stock reader their EXACT original contents, not a decoded value,
# are retained. The game's actual page reader keeps its independent checks.
var _leaf := RegEx.new()
var _enabled := false
var _suspect := false
var _guard_end := ""
# Keep speculative literals one byte per character until the skeleton has
# finished allocating. Return genuine Godot Strings eagerly *before* any
# rehydrate hook; the runtime archive never contains a packed-array proxy.
var _values: Array[PackedByteArray] = []
var _at := PackedInt64Array()
var captured_bytes := 0
var projected := false

func _init() -> void:
	_enabled = _leaf.compile('"zstd":"([A-Za-z0-9+/=]{1024,}+)"') == OK

func compact_block(block: PackedByteArray, absolute: int) -> PackedByteArray:
	if not _enabled or _suspect: return block
	var scan := block.get_string_from_ascii()
	# Without raw marker text or Unicode escape syntax, an ORIGINAL JSON
	# string cannot decode to an ASCII marker. Check across physical frames
	# too. On conflict, replay exact source spans, never guess from a marker.
	if scan.length()!=block.size():
		_suspect=true
		return block
	var crossing:=_guard_end+scan.left(MARK.length())
	if scan.contains(MARK) or scan.contains("\\u") or crossing.contains(MARK) or crossing.contains("\\u"):
		_suspect=true
		return block
	_guard_end=(crossing if scan.length()<MARK.length() else scan).right(MARK.length())
	if block.size()<MIN_LEAF or _values.size()>=MAX_LEAVES or not scan.contains(TAG): return block
	var found:=_leaf.search_all(scan)
	if found.is_empty(): return block
	var out:=PackedByteArray()
	var last:=0
	for hit in found:
		if _values.size()>=MAX_LEAVES: break
		var begin:=hit.get_start(1)
		var end:=hit.get_end(1)
		out.append_array(block.slice(last,begin))
		_at.append(absolute+out.size())
		out.append_array((MARK+str(_values.size())).to_ascii_buffer())
		_values.append(block.slice(begin,end))
		captured_bytes+=end-begin
		last=end
	out.append_array(block.slice(last))
	return out

func _expand(skeleton: PackedByteArray, parse: Callable) -> Dictionary:
	var value: Variant=parse.call(skeleton)
	if not value is Dictionary or not value.get(FIELD) is Dictionary: return {}
	var cold: Variant=value[FIELD].get("cold_match_archive_v1")
	if not cold is Dictionary or not cold.get("pages") is Dictionary: return {}
	# Prove EVERY destination without modifying or discarding source bytes.
	# Then commit in order, freeing each byte buffer as its final UTF-32 String
	# is installed. No previously captured full String is pinned while JSON
	# parses the rest of the archive; no fallback can lose consumed bodies.
	var destinations: Array=[]
	if destinations.resize(_values.size())!=OK: return {}
	var restored:=0
	for id in cold.pages:
		var page: Variant=cold.pages[id]
		if not page is Dictionary: continue
		var s: Variant=page.get("zstd")
		if not s is String or not s.begins_with(MARK): continue
		var n:=int(s.substr(MARK.length()))
		if n<0 or n>=_values.size() or s!=MARK+str(n) or destinations[n]!=null: return {}
		destinations[n]=page
		restored+=1
	# Each inserted token existed exactly once in the source skeleton; no
	# source string could forge it. A duplicate/overwritten key or candidate
	# under any other path cannot pass this one-to-one exhaustive accounting.
	if restored!=_values.size(): return {}
	for n in _values.size():
		destinations[n]["zstd"]=_values[n].get_string_from_ascii()
		_values[n]=PackedByteArray()
	projected=true
	return value

# Used by the caller when a projection cannot be proven. As original bytes
# are rebuilt release each hoisted byte buffer; do NOT pin the entire
# earlier speculative archive through the stock parser's second allocation.
func original_bytes(skeleton: PackedByteArray, release: bool=false) -> PackedByteArray:
	var out:=PackedByteArray()
	var last:=0
	for i in _values.size():
		var offset:=_at[i]
		out.append_array(skeleton.slice(last,offset))
		out.append_array(_values[i])
		if release: _values[i]=PackedByteArray()
		last=offset+MARK.length()+str(i).length()
	out.append_array(skeleton.slice(last))
	if release:
		_values=[]
		_at=PackedInt64Array()
		_suspect=true
	return out

func try_parse(skeleton: PackedByteArray,parse: Callable) -> Dictionary:
	if _values.is_empty(): return parse.call(skeleton)
	if not _suspect: return _expand(skeleton,parse)
	return {}

func must_replay() -> bool: return _suspect and not _values.is_empty()

func leaf_count() -> int: return _values.size()
