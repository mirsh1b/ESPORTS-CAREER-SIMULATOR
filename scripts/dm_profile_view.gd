extends RefCounted

# A read-only view over one character's DM records. Never merge calendar
# buckets into the career ledger: they have different retention windows.
const Career = preload("res://scripts/dm_career.gd")
const Compare = preload("res://scripts/dm_comparison.gd")
const SUGGESTIONS := 6

static func entry(s: Dictionary,field: String,id: String) -> Dictionary:
	var ledger: Variant=s.get(field)
	var value: Variant=ledger.get(id) if ledger is Dictionary else null
	return value if value is Dictionary else {}

static func _tuple(raw: Variant) -> Array:
	if not raw is Array or raw.size()<4: return []
	var values := []
	for i in 4:
		var count := Career._whole(raw[i])
		if count<0: return []
		values.append(count)
	if values[3]>values[1]: return []
	return values

static func _group(raw: Variant,view: Dictionary) -> Dictionary:
	var group := {}
	if not raw is Dictionary:
		view["incomplete"]=true
		return group
	for label in raw:
		var sample := _tuple(raw[label])
		if not label is String or label.strip_edges().is_empty() or sample.is_empty():
			view["incomplete"]=true
			continue
		# A fragment may contain a kill/death without a whole credited minute.
		if sample[0]>0 or sample[1]>0 or sample[2]>0: group[label]=sample
	return group

static func ordered_keys(group: Dictionary) -> Array:
	var keys := group.keys()
	keys.sort_custom(func(a,b):
		var left := int(group[a][0])
		var right := int(group[b][0])
		return left>right if left!=right else str(a)<str(b))
	return keys

static func detail(s: Dictionary,id: String,today: int) -> Dictionary:
	var ledger := entry(s,"career_profiles",id)
	var view := {"incomplete":false,"days":{},"dates":[],"minutes":-1}
	var total := _tuple(ledger.get("total"))
	if not total.is_empty(): view["minutes"]=total[0]
	elif not ledger.is_empty(): view["incomplete"]=true
	for field in ["weapons","maps"]:
		var group := _group(ledger.get(field,{}),view)
		var credited := 0
		for row in group.values(): credited+=int(row[0])
		var covered: bool=credited==int(view["minutes"])
		if not covered and (credited>0 or int(view["minutes"])>0): view["incomplete"]=true
		# Never present a share or favourite against an impossible denominator.
		view[field]=group
		view[field+"_base"]=int(view["minutes"]) if credited<=int(view["minutes"]) else -1
		view[field+"_covered"]=covered
	var raw: Variant=entry(s,"profile_days",id).get("days",{})
	if not raw is Dictionary:
		view["incomplete"]=true
		return view
	# JSON keys are strings. Some older snapshots use integer keys. Prefer
	# the canonical string bucket, just like dm_window, and never sum both.
	var days: Dictionary=view["days"]
	for key in raw:
		var stamp := -1
		if key is String and key.is_valid_int() and str(int(key))==key: stamp=int(key)
		elif key is int: stamp=int(key)
		if stamp<1 or stamp>today:
			view["incomplete"]=true
			continue
		if key is int and raw.has(str(stamp)): continue
		var day: Variant=raw[key]
		if not day is Dictionary:
			view["incomplete"]=true
			continue
		# A best-only day may legitimately have no weapon bucket yet.
		var samples := _group(day.get("weapons",{}),view)
		if samples.is_empty(): continue
		var totals := Career.blank()
		for value in samples.values():
			for j in 4: totals[j]+=int(value[j])
		days[stamp]={"weapons":samples,"total":totals}
	var dates := days.keys()
	dates.sort()
	dates.reverse()
	view["dates"]=dates
	return view

# The directory is local to this screen, materialised only for non-empty
# input. Search and validate the DM character, not a LINK/alternate account.
static func search(c: Dictionary,cache: Dictionary,query: String) -> Array:
	var roster: Variant=c.get("faceit_players")
	if not roster is Array: return []
	var signature := [Compare.viewer(c),int(c.get("day",1)),roster.size()]
	if cache.get("signature")!=signature:
		var people := []
		var seen := {}
		for slot in roster.size():
			var person: Variant=roster[slot]
			if not person is Dictionary: continue
			var id := str(person.get("id",""))
			if seen.has(id): continue
			var nickname := Compare._public_name(person,id)
			if nickname.is_empty() or nickname==id: continue
			seen[id]=true
			people.append({"id":id,"name":nickname,"key":nickname.to_lower(),"slot":slot})
		people.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			if a["key"]!=b["key"]: return a["key"]<b["key"]
			return a["id"]<b["id"])
		cache["signature"]=signature
		cache["people"]=people
	return Compare.filter_people(cache["people"],query)
