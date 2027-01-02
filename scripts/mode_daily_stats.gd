extends RefCounted
const DailyPages=preload("res://scripts/daily_stat_pages.gd")

# Compact sparse calendar buckets, one per active identity/day. Lifetime
# totals stay in their original ledgers. Only the rolling year is retained.
const DAYS := 365
# A per-book proof of the last validated canonical day-key set. Old saves
# lack it and take the exact existing scan before using the fast path.
const RETENTION_CHECK := "_retention_checked_day"

static func _prune_days(book: Dictionary,days: Dictionary,day: int) -> void:
	var previous := int(book["last"])
	if previous==day: return
	var cutoff := day-DAYS+1
	var checked: bool = book.has(RETENTION_CHECK) and book[RETENTION_CHECK]==previous
	if checked and day<previous:
		# An out-of-order event lowers the cutoff, so nothing can expire.
		# The next forward event will remove any newly expired late bucket.
		pass
	elif checked and day-previous<=days.size():
		for expired in range(previous-DAYS+1,cutoff): days.erase(str(expired))
	else:
		var canonical := true
		for key in days.keys():
			var stamp := int(key)
			if stamp<cutoff: days.erase(key)
			elif not key is String or str(stamp)!=key: canonical=false
		if not canonical:
			book.erase(RETENTION_CHECK)
			book["last"] = day
			return
	book[RETENTION_CHECK] = day
	book["last"] = day

static func bucket(state: Dictionary,id: String,day: int) -> Dictionary:
	if not state.get("profile_days") is Dictionary:
		state["profile_days"] = {}
	var ledger: Dictionary = state["profile_days"]
	var book: Dictionary = ledger.get(id,{"since":day,"last":-1,"days":{}})
	var days: Dictionary = book["days"]
	# A periodic save can still be writing this table. Expiry mutates
	# the directory, and late results may reopen any retained date.
	if days.is_read_only():
		days=days.duplicate()
		book["days"]=days
	_prune_days(book,days,day)
	var key := str(day)
	var entry: Dictionary = DailyPages.read(days.get(key,{}))
	if entry.is_read_only(): entry=entry.duplicate(true)
	days[key] = entry
	ledger[id] = book
	return entry

static func report(state: Dictionary,id: String,day: int,period: int) -> Dictionary:
	var book: Dictionary = state.get("profile_days",{}).get(id,{})
	var result := {}
	for key in book.get("days",{}):
		if int(key)>=day-period+1 and int(key)<=day:
			result[key] = DailyPages.read(book["days"][key])
	return {"days":result,"since":int(book.get("since",0))}

static func dm(state: Dictionary,id: String,day: int,weapon: String,count: Array,minutes: int) -> void:
	add_dm(bucket(state,id,day),weapon,count,minutes)

# One writable date obtained after copy-on-write. This reference is valid
# only for the synchronous publication of this participant's combat row.
static func add_dm(entry: Dictionary,weapon: String,count: Array,minutes: int) -> void:
	var weapons: Dictionary = entry.get("weapons",{})
	var values: Array = weapons.get(weapon,[0,0,0,0])
	values[0] += minutes
	for i in range(3): values[i+1] += int(count[i])
	weapons[weapon] = values
	entry["weapons"] = weapons

static func dm_best(state: Dictionary,id: String,day: int,record: Dictionary) -> void:
	update_dm_best(bucket(state,id,day),record)

static func update_dm_best(entry: Dictionary,record: Dictionary) -> void:
	var best: Dictionary = entry.get("best",{})
	if best.is_empty() or int(record["k"])>int(best["k"]):
		entry["best"] = record.duplicate()

static func duel(state: Dictionary,id: String,day: int,mode: String,won: bool,peak: int) -> void:
	var entry := bucket(state,id,day)
	entry["played"] = int(entry.get("played",0))+1
	entry["wins"] = int(entry.get("wins",0))+int(won)
	entry["peak"] = maxi(int(entry.get("peak",0)),peak)
	if mode.is_empty(): return
	var modes: Dictionary = entry.get("modes",{})
	var values: Array = modes.get(mode,[0,0])
	values[0] += 1
	values[1] += int(won)
	modes[mode] = values
	entry["modes"] = modes

static func cup(state: Dictionary,id: String,day: int,won: bool,prize: int) -> void:
	var entry := bucket(state,id,day)
	entry["titles"] = int(entry.get("titles",0))+int(won)
	entry["prize"] = int(entry.get("prize",0))+prize
