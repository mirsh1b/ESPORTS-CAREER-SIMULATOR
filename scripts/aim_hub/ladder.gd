extends "res://scripts/aim_hub/common.gd"

static func ladder(c: Dictionary) -> Array:
	var s := state(c)
	var legacy := int(s["rating_version"])<RATING_VERSION
	var rows: Array = [{"id":"you","name":str(c["player_name"]),"elo":int(s["elo"]),"ranked":legacy or int(s["ranked_played"])>0}]
	for p in c.get("faceit_players", []):
		var stats: Dictionary = s["npc_stats"].get(p["id"],{})
		rows.append({"id":p["id"],"name":p["name"],"elo":_rating_from_state(s,p),"ranked":legacy or int(stats.get("ranked_played",0))>0})
	return _ordered_ladder(rows)

static func _reference_ladder_order(rows: Array) -> Array:
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if bool(a["ranked"])!=bool(b["ranked"]): return bool(a["ranked"])
		return int(a["elo"])>int(b["elo"]) if int(a["elo"])!=int(b["elo"]) else str(a["id"])<str(b["id"]))
	return rows

# The visible ladder order is ranked first, Elo high to low, then literal
# string ID (not localized display name). Give each exact unique ID a
# lexical ordinal, and sort integers without Dictionary lookups in each
# comparator. Old ambiguous rows keep the original engine tie behavior.
static func _ordered_ladder(rows: Array) -> Array:
	var n := rows.size()
	if n<128 or n>65536: return _reference_ladder_order(rows)
	var by_id := {}
	for row in rows:
		var id: Variant=row["id"]
		if not id is String or by_id.has(id): return _reference_ladder_order(rows)
		by_id[id]=row
	var ids:=by_id.keys()
	ids.sort()
	var order:=PackedInt64Array()
	if order.resize(n)!=OK: return _reference_ladder_order(rows)
	for i in range(n):
		var row: Dictionary=by_id[ids[i]]
		var elo: Variant=row["elo"]
		if not elo is int or elo<0 or elo>4000 or not row["ranked"] is bool:
			return _reference_ladder_order(rows)
		if i>0 and not ids[i-1]<ids[i]: return _reference_ladder_order(rows)
		var band:=4000-int(elo)+(0 if row["ranked"] else 4001)
		order[i]=band*n+i
	order.sort()
	for i in range(n): rows[i]=by_id[ids[order[i]%n]]
	return rows
