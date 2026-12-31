extends RefCounted

# A lobby snapshot describes the opponents at kickoff. Settlement starts
# from the account balance after any intervening refunds or corrections.
static func settle(row: Dictionary,before: int,after: int) -> void:
	var start: Variant=row.get("elo_at_start",row.get("elo_before",before))
	if _whole(start) and start>=0 and start!=before:
		row["elo_at_start"]=int(start)
		row["elo_external_delta"]=before-int(start)
	else:
		row.erase("elo_at_start")
		row.erase("elo_external_delta")
	row["elo_before"]=before
	row["elo_after"]=after
	row["elo_delta_actual"]=after-before

static func _whole(value: Variant) -> bool:
	return _valid_number(value) and absf(float(value))<=9007199254740991.0 and int(value)==value

static func settled(row: Dictionary) -> bool:
	for key in ["elo_before","elo_after","elo_delta_actual"]:
		if not _whole(row.get(key)): return false
	if row.elo_before<0 or row.elo_after<0 or int(row.elo_after)-int(row.elo_before)!=int(row.elo_delta_actual): return false
	if not row.has("elo_at_start") and not row.has("elo_external_delta"): return true
	return _whole(row.get("elo_at_start")) and _whole(row.get("elo_external_delta")) and row.elo_at_start>=0 and int(row.elo_before)-int(row.elo_at_start)==int(row.elo_external_delta)

# Use the exact same legacy predicate on hot and lazily decoded cards.
# Never replay the old migration, touch balances, or rewrite sealed pages.
const DAMAGE_PER_KILL := 100
const EXTREME_ROUND_LIMIT := 204

static func _valid_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _round_count(card: Dictionary) -> int:
	var ours: Variant=card.get("our_score",0)
	var other: Variant=card.get("enemy_score",0)
	var count:=maxi(0,int(ours)+int(other)) if _whole(ours) and _whole(other) else 0
	var order: Variant = card.get("round_order", "")
	if order is String:
		count = maxi(count, order.length())
	return count


static func invalid_legacy(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var card: Dictionary = value
	if card.get("combat_rollback_v1",false)==true: return true
	var version: Variant=card.get("combat_flow_version",2)
	if _whole(version) and int(version)>=3:
		return false
	if _round_count(card) > EXTREME_ROUND_LIMIT:
		return true

	var board: Variant = card.get("scoreboard", [])
	if not board is Array or board.size() != 10:
		return false
	var total_kills := 0.0
	var total_damage := 0.0
	for raw_row in board:
		if not raw_row is Dictionary:
			return false
		var row: Dictionary = raw_row
		if not _valid_number(row.get("kills")) or not _valid_number(row.get("damage")):
			return false
		total_kills += maxf(0.0, float(row["kills"]))
		total_damage += maxf(0.0, float(row["damage"]))
	return total_damage > total_kills * float(DAMAGE_PER_KILL) + 0.01
