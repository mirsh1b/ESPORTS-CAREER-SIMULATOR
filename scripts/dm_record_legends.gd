extends RefCounted

## Each official all-time book owns its podium. Views, receipts, K/D totals
## and approximate comparison histories never credit a window.
const Maps = preload("res://scripts/dm_view/maps/catalog.gd")
const PLACES := 3
const FIELD := 20
const WINDOWS := 5

# Three non-overlapping 21-bit fields. At their maxima the largest key is
# 2^63-1, so ordinary ascending signed integer sort is sufficient.
const ORDER_BITS := 21
const ORDER_MASK := (1 << ORDER_BITS)-1

static func _verified(r: Variant,version: int,weapons: Array) -> bool:
	if not r is Dictionary or int(r.get("combat_version",0))!=version: return false
	var id := str(r.get("id",""))
	if id.is_empty() or id.begins_with("npc_alt_") or int(r.get("day",0))<1: return false
	if str(r.get("map","")) not in Maps.ARCHIVE or str(r.get("weapon","")) not in weapons: return false
	return int(r.get("d",-1))>=0 and int(r.get("hs",-1))>=0 and int(r.get("k",-1))>=int(r["hs"])

# Exactly the same tie-break as the unfiltered records page. One PB per ID.
static func ahead(a: Dictionary,b: Dictionary) -> bool:
	if int(a.get("k",0))!=int(b.get("k",0)): return int(a.get("k",0))>int(b.get("k",0))
	if int(a.get("d",0))!=int(b.get("d",0)): return int(a.get("d",0))<int(b.get("d",0))
	return str(a.get("id",""))<str(b.get("id",""))

static func _full_sort(best: Dictionary) -> Array:
	var rows := best.values()
	rows.sort_custom(ahead)
	return rows

static func _order_field(value: Variant) -> int:
	if value is int and value>=0 and value<=ORDER_MASK: return int(value)
	# JSON careers may store whole numbers as floats.
	if value is float and is_finite(value) and value>=0.0 and value<=ORDER_MASK and floorf(value)==value:
		return int(value)
	return -1

# Display only, after the original best-window selection. Keep the same
# complete order as ahead(): K descending, D ascending, exact string ID
# ascending. No hash, case folding, index truncation or player cap.
static func ordered_rows(best: Dictionary) -> Array:
	var n := best.size()
	if n<128 or n>ORDER_MASK+1: return _full_sort(best)
	var ids := best.keys()
	for key in ids:
		if not key is String: return _full_sort(best)
	ids.sort()
	var order := PackedInt64Array()
	if order.resize(n)!=OK: return _full_sort(best)
	for i in n:
		var id: String = ids[i]
		var row: Dictionary = best[id]
		if not row.get("id") is String or row["id"]!=id: return _full_sort(best)
		if i>0 and not (ids[i-1]<id): return _full_sort(best)
		var kills := _order_field(row.get("k"))
		var deaths := _order_field(row.get("d"))
		if kills<0 or deaths<0: return _full_sort(best)
		order[i] = ((ORDER_MASK-kills) << (2*ORDER_BITS)) | (deaths << ORDER_BITS) | i
	order.sort()
	var rows: Array = []
	if rows.resize(n)!=OK: return _full_sort(best)
	for i in n:
		rows[i] = best[ids[order[i] & ORDER_MASK]]
	return rows

static func _consider(top: Array,r: Dictionary) -> bool:
	if top.size()==PLACES and not ahead(r,top[-1]): return false
	for i in top.size():
		if str(top[i]["id"])!=str(r["id"]): continue
		if not ahead(r,top[i]): return false
		top.remove_at(i)
		break
	var place := 0
	while place<top.size() and not ahead(r,top[place]): place+=1
	top.insert(place,{"id":str(r["id"]),"name":str(r.get("name",r["id"])),"k":int(r["k"]),"d":int(r["d"]),"day":int(r["day"]),"map":str(r["map"])})
	if top.size()>PLACES: top.pop_back()
	return true

static func _publish(book: Dictionary) -> void:
	var index: Dictionary = book["record_podium"]
	var proof: Dictionary = index["proof"]
	var top: Array = index["top"]
	var holders := {}
	if proof.size()>=FIELD:
		for i in top.size():
			var best: Dictionary = top[i]
			var id := str(best["id"])
			# Check the actual podium AFTER ranking, never advance fourth place.
			if int(best["k"])<=0 or int(proof[id][1])<WINDOWS: continue
			var title := best.duplicate()
			title["rank"] = i+1
			holders[id] = title
	if holders!=book["legends"]:
		book["legends"] = holders
		book["legend_revision"] = int(book.get("legend_revision",0))+1

# One-time conversion. A scope PB proves a distinct window. So does a daily
# PB, but the two sets overlap: take their maximum, not the sum. Ignore v1,
# old awards, unversioned comparison samples and lifetime totals as evidence.
static func ensure(book: Dictionary,arena: bool,weapons: Array) -> void:
	var version := 3 if arena else 2
	var saved: Variant = book.get("record_podium")
	if saved is Dictionary and int(saved.get("version",0))==version and saved.get("proof") is Dictionary and saved.get("top") is Array and book.get("legends") is Dictionary: return
	if book.get("legends") is Dictionary and not book.legends.is_empty() and not book.has("legacy_legends"):
		book["legacy_legends"] = book["legends"]
	book["legends"] = {}
	var proof := {}
	var top := []
	book["record_podium"] = {"proof":proof,"top":top,"version":version}
	for r in book.get("record_scopes",{}).values():
		if not _verified(r,version,weapons): continue
		var id := str(r["id"])
		var entry: Array = proof.get(id,[0,0])
		entry[0] = int(entry[0])+1
		entry[1] = mini(WINDOWS,int(entry[0]))
		proof[id] = entry
		_consider(top,r)
	var daily := {}
	for day in book.get("record_days",{}):
		var bucket: Variant = book.record_days[day]
		if not bucket is Dictionary: continue
		for r in bucket.values():
			if not r is Dictionary or int(r.get("day",0))!=int(day): continue
			var id := str(r.get("id",""))
			if not proof.has(id) or int(proof[id][1])>=WINDOWS or not _verified(r,version,weapons): continue
			daily[id] = int(daily.get(id,0))+1
			proof[id][1] = maxi(int(proof[id][1]),int(daily[id]))
	_publish(book)

# Called once by _score, after the official PB write. Both counters are
# bounded: [number of retained scopes, completed windows capped at five].
static func credited(book: Dictionary,r: Dictionary,new_scope: bool,personal_best: bool) -> void:
	var id := str(r["id"])
	if id.is_empty() or id.begins_with("npc_alt_"): return
	var index: Dictionary = book["record_podium"]
	var proof: Dictionary = index["proof"]
	var first := not proof.has(id)
	var entry: Array = [0,0] if first else proof[id]
	if new_scope or first: entry[0] = int(entry[0])+1
	var reached := int(entry[1])==WINDOWS-1
	if int(entry[1])<WINDOWS: entry[1] = int(entry[1])+1
	if first: proof[id] = entry
	var changed := personal_best and _consider(index["top"],r)
	if changed or (first and proof.size()==FIELD) or reached:
		_publish(book)

# The book evicts its weakest scopes in very long careers. Only rescan if
# that eviction could have changed the podium itself; never on a UI refresh.
static func removing(book: Dictionary,r: Dictionary,weapons: Array) -> void:
	var index: Dictionary = book["record_podium"]
	if not _verified(r,int(index["version"]),weapons): return
	var proof: Dictionary = index["proof"]
	var id := str(r["id"])
	if not proof.has(id): return
	var entry: Array = proof[id]
	entry[0] = int(entry[0])-1
	if int(entry[0])<=0:
		proof.erase(id)
		if proof.size()==FIELD-1: index["refresh"] = true
	for best in index["top"]:
		if str(best["id"])==id and (not proof.has(id) or (int(best["k"])==int(r["k"]) and int(best["d"])==int(r["d"]))):
			index["rebuild"] = true

static func after_pruning(book: Dictionary,weapons: Array) -> void:
	var index: Dictionary = book["record_podium"]
	if index.erase("rebuild"):
		index["top"] = []
		for r in book["record_scopes"].values():
			if _verified(r,int(index["version"]),weapons): _consider(index["top"],r)
		index["refresh"] = true
	if index.erase("refresh"): _publish(book)
