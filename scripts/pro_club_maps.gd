extends RefCounted

## Keep the global statistics window contiguous. When it rolls over, only
## a report still needed by one of its two clubs can move to the reserve.
## Neither extra maps nor the small index are fed back into ranks, records,
## rosters, award selection or simulation. No archive is seeded for new games.
const Dossier = preload("res://scripts/identity_pro_dossier.gd")
const Order = preload("res://scripts/official_map_order.gd")
const LIMIT := 50

static func _needed(index: Dictionary,m: Dictionary) -> bool:
	for side in ["a","b"]:
		for stub in index.get(m.get(side,""),[]):
			if int(stub.id)==int(m.id): return true
	return false

static func _stub(m: Dictionary) -> Dictionary:
	return {"id":int(m.id),"day":int(m.day),"ended_at":Order.end_stamp(m)}

static func _seed(stats: Dictionary,day: int,old: Dictionary) -> Dictionary:
	# Upgrade lazily, once, before the first eviction. The same validator as
	# HLTV rejects malformed or ambiguous legacy records, including serials.
	var rows: Array=stats.maps+old.values()
	var valid:=Dossier.valid_maps({"day":day,"pro_stats":{"maps":rows}})
	valid.sort_custom(Order.latest_first)
	var index:={}
	var extra:={}
	for m in valid:
		for tag in [m.a,m.b]:
			if not index.has(tag): index[tag]=[]
			if index[tag].size()>=LIMIT: continue
			index[tag].append(_stub(m))
			var key:=str(int(m.id))
			if old.has(key): extra[key]=m
	return {"index":index,"extra":extra}

static func _insert(tail: Dictionary,m: Dictionary) -> void:
	var stub:=_stub(m)
	for tag in [m.a,m.b]:
		if not tail.index.has(tag): tail.index[tag]=[]
		var items: Array=tail.index[tag]
		items.insert(items.bsearch_custom(stub,Order.latest_first),stub)
		if items.size()<=LIMIT: continue
		var expired: Dictionary=items.pop_back()
		var key:=str(int(expired.id))
		if tail.extra.has(key) and not _needed(tail.index,tail.extra[key]):
			tail.extra.erase(key)

static func before_drop(stats: Dictionary,excess: int,day: int) -> void:
	var tail:=Dossier._dict(stats.get("club_tail"))
	var old:=Dossier._dict(tail.get("extra"))
	if not tail.get("index") is Dictionary or not tail.get("extra") is Dictionary or int(tail.get("serial",-1))!=int(stats.serial)-1:
		tail=_seed(stats,day,old)
		stats["club_tail"]=tail
	else:
		_insert(tail,stats.maps.back())
	tail.serial=int(stats.serial)
	for i in excess:
		var m:=Dossier._dict(stats.maps[i])
		if Dossier._int(m.get("id")) and _needed(tail.index,m):
			tail.extra[str(int(m.id))]=m

static func reserve(cache: Dictionary,day: int) -> Array:
	# Cache belongs to the existing HLTV archive revision, never the save.
	if cache.has("club_reserve"): return cache.club_reserve
	var archive:=Dossier._dict(cache.get("archive"))
	var tail:=Dossier._dict(archive.get("club_tail"))
	var extra:=Dossier._dict(tail.get("extra"))
	var out:=[]
	if not extra.is_empty():
		var known:={}
		for raw in Dossier._array(archive.get("maps")):
			var m:=Dossier._dict(raw)
			if Dossier._int(m.get("id")): known[int(m.id)]=true
		for m in Dossier.valid_maps({"day":day,"pro_stats":{"maps":extra.values()}}):
			if not known.has(int(m.id)) and extra.has(str(int(m.id))): out.append(m)
	cache["club_reserve"]=out
	return out
