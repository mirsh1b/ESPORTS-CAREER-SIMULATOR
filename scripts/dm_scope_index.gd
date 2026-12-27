extends RefCounted

# Runtime only. Each book has a single simulation writer. The lock protects
# the two cache slots when independent careers run on different threads.
# The low bits identify a slot, never a tiebreaker for an eviction.
const BITS := 21
const MASK := (1 << BITS)-1
const SORT_ENGINE_HASH := "6b1d9928daae3867beddb1110a99468b4b09cf34" # 4.8-stable
static var _lock := Mutex.new()
static var _books: Array = [null,null]

var owner: Dictionary
var ordered := PackedInt64Array()
var by_key: Dictionary = {}
var sort_rows: Dictionary = {}
var keys: Array[String] = []
var unused: Array[int] = []

static func clear() -> void:
	_lock.lock()
	_books.fill(null)
	_lock.unlock()

static func _slot(book: Dictionary) -> int:
	return 1 if int(book.get("record_podium",{}).get("version",2))==3 else 0

static func _lookup(book: Dictionary) -> Variant:
	var index: Variant = _books[_slot(book)]
	return index if index!=null and is_same(index.owner,book["record_scopes"]) else null

static func invalidate(book: Dictionary) -> void:
	_lock.lock()
	if _lookup(book)!=null: _books[_slot(book)]=null
	_lock.unlock()

static func weakest(book: Dictionary) -> String:
	_lock.lock()
	var rows: Dictionary=book["record_scopes"]
	var index: Variant=_lookup(book)
	if index==null or index.by_key.size()!=rows.size():
		index=new()
		if not index._build(rows): index=null
		_books[_slot(book)]=index
	_lock.unlock()
	return index._unique() if index!=null else ""

static func sorted_weakest(book: Dictionary) -> String:
	_lock.lock()
	var index: Variant=_lookup(book)
	_lock.unlock()
	return index._tied() if index!=null and index.by_key.size()==index.owner.size() else ""

static func changed(book: Dictionary,key: String) -> void:
	_lock.lock()
	var index: Variant=_lookup(book)
	_lock.unlock()
	if index!=null and not index._update(key): invalidate(book)

func _rank(row: Variant) -> int:
	if not row is Dictionary: return -1
	var k: Variant=row.get("k",0)
	var d: Variant=row.get("d",0)
	if not (k is int or (k is float and is_finite(k))) or not (d is int or (d is float and is_finite(d))): return -1
	if k<0 or d<0 or k>MASK or d>MASK: return -1
	return (int(k)<<BITS)|(MASK-int(d))

func _build(rows: Dictionary) -> bool:
	owner=rows
	for key in rows:
		if not key is String or key.is_empty() or keys.size()>MASK: return false
		var rank:=_rank(rows[key])
		if rank<0: return false
		var token:=(rank<<BITS)|keys.size()
		keys.append(key)
		by_key[key]=token
		sort_rows[key]=[rank]
		if str(rows[key].get("id",""))!="you": ordered.append(token)
	ordered.sort()
	return true

func _update(key: String) -> bool:
	var slot:=keys.size()
	if by_key.has(key):
		var old: int=by_key[key]
		var at:=ordered.bsearch(old)
		if at<ordered.size() and ordered[at]==old: ordered.remove_at(at)
		slot=old&MASK
		# Updating an existing PB preserves its insertion position. New
		# records may reuse a storage slot, never its position in by_key.
		if not owner.has(key):
			unused.append(slot)
			by_key.erase(key)
			sort_rows.erase(key)
			return true
	elif not owner.has(key): return true
	elif unused.is_empty():
		if slot>MASK: return false
		keys.append(key)
	else:
		slot=unused.pop_back()
		keys[slot]=key
	var rank:=_rank(owner[key])
	if rank<0: return false
	var token:=(rank<<BITS)|slot
	by_key[key]=token
	sort_rows[key]=[rank]
	if str(owner[key].get("id",""))!="you": ordered.insert(ordered.bsearch(token),token)
	return true

func _unique() -> String:
	if ordered.is_empty(): return ""
	var best:=ordered[0]
	# Equal minima require Godot's original unstable ordering, including
	# protected player rows, so the existing full sort must decide.
	if ordered.size()>1 and (ordered[1]>>BITS)==(best>>BITS): return ""
	return keys[best&MASK]

# Keep the original insertion order and Godot's own unstable permutation.
# A one-element Array compares only by score, yet retains its identity for
# mapping a tied winner back to the record. Player scores take part in the
# sort, even though their records can never be evicted.
func _tied() -> String:
	if ordered.is_empty(): return ""
	if Engine.get_version_info().get("hash","")==SORT_ENGINE_HASH:
		var first:=_first_partition()
		if not first.is_empty(): return first
	var rank:=ordered[0]>>BITS
	var rows:=sort_rows.values()
	rows.sort()
	for row in rows:
		if row[0]<rank: continue
		for token in ordered:
			if token>>BITS!=rank: break
			var key:=keys[token&MASK]
			if is_same(row,sort_rows[key]): return key
	return ""

# The only query is the first non-protected score. Follow the leftmost
# partitions of Godot 4.8's SortArray (core/templates/sort_array.h).
# Sorting a disjoint right partition cannot affect this prefix. The final
# insertion pass keeps equal scores in the order produced by partitioning.
func _first_partition() -> String:
	var values:=PackedInt64Array(by_key.values())
	var end:=values.size()
	var depth:=0
	var size_left:=end
	while size_left>1:
		depth+=2
		size_left>>=1
	while end>16:
		if depth==0: return "" # The engine would switch to heapsort.
		depth-=1
		var a:=values[0]>>BITS
		var b:=values[end>>1]>>BITS
		var c:=values[end-1]>>BITS
		var pivot:=clampi(c,mini(a,b),maxi(a,b))
		var left:=0
		var right:=end-1
		while true:
			while (values[left]>>BITS)<pivot: left+=1
			while (values[right]>>BITS)>pivot: right-=1
			if left>=right: break
			var tmp:=values[left]
			values[left]=values[right]
			values[right]=tmp
			left+=1
			right-=1
		if left<=0 or left>=end: return ""
		end=left
	var result:=""
	var best:=1<<(2*BITS)
	for i in end:
		var token:=values[i]
		if (token>>BITS)>=best: continue
		var key:=keys[token&MASK]
		if str(owner[key].get("id",""))=="you": continue
		best=token>>BITS
		result=key
	# A prefix of protected rows needs the original complete sort.
	return result
