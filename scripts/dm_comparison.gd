extends RefCounted

# A comparison is two sets of *observed* full windows, not two personal bests.
# Never infer windows from profile minutes, kills, or the current server slot.
const Maps = preload("res://scripts/dm_view/maps/catalog.gd")
const DAYS := 90
const PAGE := 30
const DENSITY := ["6–9","10–14","15–20"]

static func _integer(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and floorf(value)==value)

# Both JSON integer-valued floats and native saves are accepted. Reject invalid
# bands here, before either indexing a label or merging a sample into a cohort.
static func _key(value: Variant,day: int,weapons: Array) -> int:
	if not value is Array or value.size()!=8: return -1
	if not _integer(value[0]) or value[0]<maxi(1,day-DAYS+1) or value[0]>day: return -1
	if not _integer(value[1]) or value[1]<0 or value[1]>=Maps.ARCHIVE.size(): return -1
	if not _integer(value[3]) or value[3]<0 or value[3]>=DENSITY.size(): return -1
	if not _integer(value[4]) or value[4]<0 or value[4]>6: return -1
	if not value[2] is String: return -1
	var weapon := weapons.find(value[2])
	if weapon<0: return -1
	if not _integer(value[5]) or not _integer(value[6]) or not _integer(value[7]): return -1
	if value[5]<0 or value[6]<0 or value[7]<0 or value[7]>value[5]: return -1
	return ((int(value[1])*weapons.size()+weapon)*DENSITY.size()+int(value[3]))*7+int(value[4])

static func _groups(rows: Variant,day: int,weapons: Array) -> Dictionary:
	var groups := {}
	if not rows is Array: return groups
	for entry in rows:
		var key := _key(entry,day,weapons)
		if key<0: continue
		if not groups.has(key): groups[key]=[]
		var group: Array = groups[key]
		# Normal histories append. On an out-of-order legacy save keep same-day
		# chronology stable, without sorting or changing the persisted array.
		var at := group.size()
		while at>0 and int(group[at-1][0])>int(entry[0]): at-=1
		group.insert(at,entry)
	return groups

static func _shared(rows: Variant,keys: Dictionary,formats: Dictionary,day: int,weapons: Array) -> bool:
	if not rows is Array or rows.size()<2: return false
	var seen := {}
	for entry in rows:
		# Most retained windows do not even use a qualifying loadout. Reject
		# them before decoding the remaining numeric columns.
		if not entry is Array or entry.size()!=8 or not entry[2] is String or not formats.has(entry[2]): continue
		var key := _key(entry,day,weapons)
		if not keys.has(key): continue
		if seen.has(key): return true
		seen[key]=true
	return false

static func _subject(id: String) -> bool:
	return not id.is_empty() and id!="you" and not id.begins_with("npc_alt_") and not id.begins_with("alt_")

# DM uses the roster character, not the current FACEIT account or a retired alias.
# No lookup by internal ID, historical nickname, account UID, or linked identity.
static func _public_name(person: Variant,id: String) -> String:
	if not person is Dictionary or not _subject(id) or str(person.get("id",""))!=id: return ""
	if person.has("retired_day") or bool(person.get("retired",false)) or bool(person.get("is_alias",false)): return ""
	if not person.get("name") is String or not person.get("id") is String: return ""
	if person.get("retirement_reason")=="CATALOG_REMOVED" or id!=id.strip_edges(): return ""
	var nickname := str(person["name"]).strip_edges()
	return nickname if nickname!=id else ""

static func current_name(c: Dictionary,option: Dictionary) -> String:
	var roster: Variant = c.get("faceit_players")
	var slot := int(option.get("slot",-1))
	if not roster is Array or slot<0 or slot>=roster.size(): return ""
	return _public_name(roster[slot],str(option.get("id","")))

# Scope the selector to this viewer; the archive itself stays character-wide.
static func viewer(c: Dictionary) -> Array:
	var accounts: Variant = c.get("faceit_accounts")
	if not accounts is Dictionary: return ["","",str(c.get("player_name",""))]
	var active := str(accounts.get("active",""))
	var own: Variant = accounts.get("own")
	var row: Variant = own.get(active) if own is Dictionary else null
	var uid := str(row.get("account_uid","")) if row is Dictionary else ""
	return [active,uid,str(c.get("player_name",""))]

static func stamp(c: Dictionary,book: Dictionary,arena: bool) -> Array:
	var revision: Variant = book.get("comparison_revision",0)
	var roster: Variant = c.get("faceit_players")
	var samples: Variant = book.get("comparison_samples")
	return [viewer(c),int(c.get("day",1)),arena,int(revision) if _integer(revision) else 0,
		roster.size() if roster is Array else 0,samples.size() if samples is Dictionary else 0]

# Built only when Comparison is visible. The selector holds small public labels
# and slots, never character profiles or copies of the world or of the samples.
static func directory(c: Dictionary,book: Dictionary,weapons: Array) -> Dictionary:
	var people: Array[Dictionary] = []
	var result := {"people":people,"mine":0,"pairs":0}
	var samples: Variant = book.get("comparison_samples")
	if not samples is Dictionary: return result
	var day := int(c.get("day",1))
	var own := _groups(samples.get("you"),day,weapons)
	var usable := {}
	var formats := {}
	var count := 0
	for key in own:
		count+=own[key].size()
		if own[key].size()>=2:
			usable[key]=true
			formats[own[key][0][2]]=true
	result["mine"]=count
	result["pairs"]=usable.size()
	var roster: Variant = c.get("faceit_players")
	if usable.is_empty() or not roster is Array: return result
	var seen := {}
	for slot in roster.size():
		var person: Variant = roster[slot]
		if not person is Dictionary: continue
		var id := str(person.get("id",""))
		if seen.has(id) or not samples.has(id): continue
		var nickname := _public_name(person,id)
		if nickname.is_empty() or not _shared(samples[id],usable,formats,day,weapons): continue
		seen[id]=true
		people.append({"id":id,"slot":slot,"name":nickname,"key":nickname.to_lower()})
	people.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a["key"]!=b["key"]: return a["key"]<b["key"]
		return int(a["slot"])<int(b["slot"]))
	return result

static func filter_people(people: Array,query: String) -> Array:
	var needle := query.strip_edges().to_lower()
	if needle.is_empty(): return people
	var exact := []
	var prefix := []
	var other := []
	for option in people:
		var key: String = option["key"]
		if key==needle: exact.append(option)
		elif key.begins_with(needle): prefix.append(option)
		elif key.contains(needle): other.append(option)
	exact.append_array(prefix)
	exact.append_array(other)
	return exact

static func totals(rows: Array,window: int) -> Dictionary:
	var k := 0
	var d := 0
	var hs := 0
	for entry in rows:
		k+=int(entry[5])
		d+=int(entry[6])
		hs+=int(entry[7])
	var minutes := rows.size()*window
	return {"windows":rows.size(),"minutes":minutes,"k":k,"d":d,"hs":hs,
		"first":int(rows[0][0]) if not rows.is_empty() else 0,
		"last":int(rows[-1][0]) if not rows.is_empty() else 0,
		"kd":float(k)/d if d>0 else null,"kpm":float(k)/minutes if minutes>0 else null,
		"hs_pct":100.0*hs/k if k>0 else null}

static func compare(samples: Dictionary,id: String,day: int,weapons: Array,window: int) -> Dictionary:
	if not _subject(id): return {}
	var rows: Variant = samples.get("you")
	if not rows is Array or rows.size()<2: return {}
	var own := _groups(rows,day,weapons)
	var other := _groups(samples.get(id),day,weapons)
	var chosen := -1
	var latest := 0
	# Preserve the most recent shared conditions on the player's side. The
	# order within a day is the order in which windows were actually settled.
	for item in rows:
		var key := _key(item,day,weapons)
		if key<0 or not other.has(key) or own[key].size()<2 or other[key].size()<2: continue
		if int(item[0])>=latest:
			chosen=key
			latest=int(item[0])
	if chosen<0: return {}
	var a: Array = own[chosen]
	var b: Array = other[chosen]
	var focus: Array = a[-1]
	var mid := floori(float(a.size())/2.0)
	return {"map":Maps.ARCHIVE[int(focus[1])],"weapon":focus[2],"density":int(focus[3]),"opposition":int(focus[4]),
		"own":totals(a,window),"npc":totals(b,window),"early":totals(a.slice(0,mid),window),"late":totals(a.slice(mid),window)}
