extends RefCounted

# Read-only projection of the retained rivalry records. No entries are added
# to the save, and no display-only correction can affect the underlying score.
const DuelStats = preload("res://scripts/dm_duel_stats.gd")
const Contacts = preload("res://scripts/dm_contact_view.gd")
const PAGE := 60

static func _count(value: Variant) -> int:
	if value is int: return value if value>=0 else -1
	if value is float and is_finite(value) and value>=0 and value==floorf(value): return int(value)
	return -1

static func pair(value: Variant) -> Array:
	if not value is Array or value.size()<2: return []
	var k := _count(value[0])
	var d := _count(value[1])
	return [k,d] if k>=0 and d>=0 else []

static func analysis(raw: Dictionary) -> Dictionary:
	var out := {}
	for key in DuelStats.GROUPS:
		var row := pair(raw.get(key))
		if not row.is_empty(): out[key]=row
	var full := pair(raw.get("ALL"))
	if not full.is_empty(): out["ALL"]=full
	return out

static func _history(rows: Variant,day: int) -> Array:
	var result := []
	if not rows is Array: return result
	for sample in rows:
		if not sample is Array or sample.size()<3: continue
		var score := pair(sample)
		var stamp := _count(sample[2])
		if stamp<1 or stamp>day or score.is_empty() or int(score[0])+int(score[1])<DuelStats.MIN_DUELS: continue
		result.append([score[0],score[1],stamp])
	return result

# Rivalries remember a DM nickname, not a FACEIT account or ELO at the
# encounter. Do not join yesterday's name to a newly purchased account.
# Resolve the bounded set of candidates in one scan, never one walk per row.
static func prepare(c: Dictionary,raw: Variant) -> Dictionary:
	var out := {}
	var roster: Variant=c.get("faceit_players")
	if not raw is Dictionary or not roster is Array: return out
	var day := int(c.get("day",1))
	var scope := Contacts.visibility(c)
	var archive := Contacts._archive(c)
	var candidates := {}
	for raw_id in raw:
		if not raw_id is String or not Contacts.permitted(scope,raw_id): continue
		var record: Variant=raw[raw_id]
		if not record is Dictionary or _count(record.get("meetings"))<2: continue
		var k := _count(record.get("k"))
		var d := _count(record.get("d"))
		if k<0 or d<0 or k+d==0: continue
		candidates[raw_id]=true
	var slots := Contacts.roster_slots(roster,archive,day,candidates,{})
	for id in slots:
		var slot := int(slots[id])
		var person := Contacts._person(roster,archive,slot,id)
		if person.is_empty(): continue
		var record: Dictionary=raw[id]
		var k := int(record["k"])
		var d := int(record["d"])
		var meetings := int(record["meetings"])
		var seen := str(record["name"]).strip_edges() if record.get("name") is String else ""
		var available := not seen.is_empty() and seen==str(person["name"]).strip_edges()
		var nickname := seen if available else "Соперник из архива"
		var last := _count(record.get("last_day"))
		if last<1 or last>day: last=0
		var caption := "%s · %d дуэлей · %d встреч"%[nickname,k+d,meetings]
		if not available and last>0: caption+=" · день %d"%last
		out[id]={"k":k,"d":d,"meetings":meetings,"last_day":last,"name":nickname,
			"key":nickname.to_lower() if available else "","slot":slot,
			"early":_history(record.get("early"),day),"recent":_history(record.get("recent"),day),
			"caption":caption,"available":available}
	return out

# Apply current visibility before both the page size and the match count.
# Cached slots never fall through to another identity after a roster refresh.
static func visible_ids(c: Dictionary,rivals: Dictionary,ids: Array) -> Array:
	var result := []
	var roster: Variant=c.get("faceit_players")
	if not roster is Array: return result
	var archive := Contacts._archive(c)
	var scope := Contacts.visibility(c)
	for id in ids:
		if not rivals.has(id) or not Contacts.permitted(scope,id): continue
		var item: Dictionary=rivals[id]
		var person := Contacts._person(roster,archive,int(item["slot"]),id)
		if person.is_empty(): continue
		if item["available"] and item["name"]!=str(person["name"]).strip_edges(): continue
		result.append(id)
	return result

static func sorted_ids(rivals: Dictionary,sort_mode: int) -> Array:
	var ordered_ids := rivals.keys()
	ordered_ids.sort_custom(func(a,b):
		var left: Dictionary=rivals[a]
		var right: Dictionary=rivals[b]
		var left_duels := int(left.get("k",0))+int(left.get("d",0))
		var right_duels := int(right.get("k",0))+int(right.get("d",0))
		var left_meetings := int(left.get("meetings",0))
		var right_meetings := int(right.get("meetings",0))
		var left_day := int(left.get("last_day",0))
		var right_day := int(right.get("last_day",0))
		if sort_mode==0:
			if left_duels!=right_duels: return left_duels>right_duels
			if left_meetings!=right_meetings: return left_meetings>right_meetings
		elif sort_mode==1:
			if left_meetings!=right_meetings: return left_meetings>right_meetings
			if left_duels!=right_duels: return left_duels>right_duels
		elif sort_mode==2:
			if left_day!=right_day: return left_day>right_day
			if left_duels!=right_duels: return left_duels>right_duels
		else:
			var left_name := str(left.get("name",a)).to_lower()
			var right_name := str(right.get("name",b)).to_lower()
			if left_name!=right_name: return left_name<right_name
			if left_duels!=right_duels: return left_duels>right_duels
		if left_day!=right_day: return left_day>right_day
		return str(a)<str(b))
	return ordered_ids

static func search(ordered_ids: Array,rivals: Dictionary,query: String) -> Array:
	var needle := query.strip_edges().to_lower()
	if needle.is_empty(): return ordered_ids
	var matches := []
	for id in ordered_ids:
		if str(rivals[id]["key"]).contains(needle): matches.append(id)
	return matches
