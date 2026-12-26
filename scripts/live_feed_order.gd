extends RefCounted

# Runtime-only permutation. An identical vector of sums in original input
# order implies exactly the same comparator outcomes (including ties). Use
# Godot's original sort_custom on indices, not a different stable tie-break.
# Never retain a lobby, game Dictionary, or caller's returned Array.
const LIMIT:=4096
var _keys:=PackedFloat64Array()
var _order: Array[int]=[]

static func uncached(source: Array) -> Array:
	var games:=source.duplicate()
	games.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return float(a["lobby"]["our_avg"])+float(a["lobby"]["enemy_avg"]) > float(b["lobby"]["our_avg"])+float(b["lobby"]["enemy_avg"]))
	return games

func sorted(source: Array) -> Array:
	if source.size()<2: return source.duplicate()
	if source.size()>LIMIT: return uncached(source)
	var keys:=PackedFloat64Array()
	keys.resize(source.size())
	for i in source.size():
		var game: Variant=source[i]
		if not game is Dictionary: return uncached(source)
		var lobby: Variant=game.get("lobby")
		if not lobby is Dictionary: return uncached(source)
		var ours: Variant=lobby.get("our_avg")
		var theirs: Variant=lobby.get("enemy_avg")
		if not (ours is int or ours is float) or not (theirs is int or theirs is float): return uncached(source)
		var key:=float(ours)+float(theirs)
		if not is_finite(key): return uncached(source)
		keys[i]=key
	if _keys!=keys:
		_keys=keys
		_order.clear()
		for i in source.size(): _order.append(i)
		_order.sort_custom(func(a: int,b: int) -> bool: return keys[a]>keys[b])
	var result:=source.duplicate()
	for i in _order.size(): result[i]=source[_order[i]]
	return result
