extends RefCounted

# Borrow the clock's unique-ID index on the main thread only. The clock
# owns its lifetime and no player data is attached to saves or retained here.
static var _clock: WeakRef

static func bind_clock(dispatch: RefCounted) -> void:
	if OS.get_thread_caller_id()==OS.get_main_thread_id():
		_clock=weakref(dispatch)

# Stable original roster slots, including the append-only media/legend pack.
# Always verify the actual ID: shuffled saves and retired/replaced slots fall
# back to the authoritative live array, never a stale cached dictionary.
static func active(players: Array, id: String) -> Dictionary:
	var number := id.trim_prefix("npc_")
	if id.begins_with("npc_") and number.is_valid_int():
		var slot := int(number)
		if slot>=900000:
			slot = 1000+slot-900000
		if slot>=0 and slot<players.size() and players[slot]["id"]==id:
			return players[slot]
	if OS.get_thread_caller_id()==OS.get_main_thread_id() and _clock!=null:
		var dispatch: Variant=_clock.get_ref()
		if dispatch!=null:
			var pos: int=dispatch.roster_slot(players,id)
			if pos>=0 and pos<players.size() and players[pos]["id"]==id:
				return players[pos]
	for p in players:
		if p["id"]==id:
			return p
	return {}

static func precedes(a: Dictionary,b: Dictionary) -> bool:
	var ae := int(a["elo"])
	var be := int(b["elo"])
	return ae>be if ae!=be else str(a["id"])<str(b["id"])

# The same total order as account_ladder, without sorting unrelated players.
# ID takes priority over nickname, including in malformed legacy duplicates.
static func find(entries: Array,id: String,nickname: String="",with_rank: bool=true) -> Dictionary:
	var exact: Dictionary = {}
	var named: Dictionary = {}
	for p in entries:
		if str(p["id"])==id:
			if exact.is_empty() or precedes(p,exact): exact=p
		elif not nickname.is_empty() and p["id"]!="you" and str(p["name"])==nickname:
			if named.is_empty() or precedes(p,named): named=p
	var chosen := named if exact.is_empty() else exact
	if chosen.is_empty(): return {}
	var rank := 0
	if with_rank:
		rank=1
		for p in entries:
			if precedes(p,chosen): rank+=1
	return {"player":chosen,"rank":rank,"population":entries.size()}
