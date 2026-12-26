extends RefCounted

# Runtime only. Each book has a single simulation writer. The lock protects
# the two cache slots when independent careers run on different threads.
# The low bits identify a slot, never a tiebreaker for an eviction.
const BITS := 21
const MASK := (1 << BITS)-1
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
	if by_key.has(key):
		var old: int=by_key[key]
		var at:=ordered.bsearch(old)
		if at<ordered.size() and ordered[at]==old: ordered.remove_at(at)
		unused.append(old&MASK)
		by_key.erase(key)
	if not owner.has(key):
		sort_rows.erase(key)
		return true
	var rank:=_rank(owner[key])
	if rank<0: return false
	var slot:=keys.size()
	if unused.is_empty():
		if slot>MASK: return false
		keys.append(key)
	else:
		slot=unused.pop_back()
		keys[slot]=key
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
