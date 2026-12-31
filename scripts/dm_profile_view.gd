extends RefCounted

# A read-only view over one character's DM records. Never merge calendar
# buckets into the career ledger: they have different retention windows.
const Career = preload("res://scripts/dm_career.gd")
const Compare = preload("res://scripts/dm_comparison.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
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
		var day: Variant=Career.DailyPages.read(raw[key])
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

# Use only the season ledger. Profile minutes include servers and fragments
# outside the ranked sample and must never stand in for qualification.
static func season_rules() -> String:
	return "За сезон: %d мин., %d контактов и %d зачётных дней. За день: от %d мин. и %d контактов. Нужны подтверждённые отрезки с 6 и более игроками. Контакты = фраги + смерти."%[Career.MIN_RANK_MINUTES,Career.MIN_RANK_ENCOUNTERS,Career.MIN_RANK_DAYS,Career.MIN_DAY_MINUTES,Career.MIN_DAY_ENCOUNTERS]

static func _day_note(row: Dictionary,today: int) -> String:
	var rule := "За день: от %d мин. и %d контактов."%[Career.MIN_DAY_MINUTES,Career.MIN_DAY_ENCOUNTERS]
	if Career._whole(row.get("rate_day"))!=today: return rule
	var minutes := Career._whole(row.get("day_minutes"))
	var contacts := Career._whole(row.get("day_contacts"))
	if minutes<0 or contacts<0: return rule
	if minutes>=Career.MIN_DAY_MINUTES and contacts>=Career.MIN_DAY_ENCOUNTERS:
		return "Сегодняшний день зачтён." if row.get("day_qualified")==true else rule
	return "Сегодня: %d/%d мин. · %d/%d контактов."%[minutes,Career.MIN_DAY_MINUTES,contacts,Career.MIN_DAY_ENCOUNTERS]

static func _own_progress(row: Dictionary,today: int) -> String:
	if row.is_empty(): return "Пока нет зачётных записей. Нужны серверы с 6 и более игроками."
	var sample: Variant=row.get("total")
	var days := Career._whole(row.get("rank_days"))
	if not sample is Array or sample.size()<3 or days<0: return "Сохранились не все данные квалификации."
	var minutes := Career._whole(sample[0])
	var k := Career._whole(sample[1])
	var d := Career._whole(sample[2])
	if minutes<0 or k<0 or d<0: return "Сохранились не все данные квалификации."
	var remaining := PackedStringArray()
	if minutes<Career.MIN_RANK_MINUTES: remaining.append("%d мин."%(Career.MIN_RANK_MINUTES-minutes))
	if k+d<Career.MIN_RANK_ENCOUNTERS: remaining.append("контактов: %d"%(Career.MIN_RANK_ENCOUNTERS-k-d))
	if days<Career.MIN_RANK_DAYS: remaining.append("дней: %d"%(Career.MIN_RANK_DAYS-days))
	var text := "До квалификации осталось:\n"+" · ".join(remaining)
	if days<Career.MIN_RANK_DAYS: text+="\n"+_day_note(row,today)
	return text

static func season(c: Dictionary,s: Dictionary,id: String,first: int,today: int) -> Dictionary:
	var result := {"rank":0,"note":"Нет места в открытой таблице."}
	var key := str(first)
	var awards: Variant=s.get("season_awards")
	var snapshot: Dictionary=entry(awards,"archive",key) if awards is Dictionary else {}
	var rows: Array=[]
	if not snapshot.is_empty():
		# Published rows are definitive, including pre-migration results.
		if not snapshot.get("rows") is Array: return result
		rows=snapshot["rows"]
	else:
		var book := entry(s,"career_seasons",key)
		var row: Variant=book.get(id,{})
		if not row is Dictionary: return result
		if id=="you" and Moderation.banned(c,id):
			result["note"]="Во время блокировки место в лиге недоступно."
			return result
		if not row.is_empty():
			var sample: Variant=row.get("total",[])
			if not sample is Array or sample.size()<3: return result
			for value in [sample[0],sample[1],sample[2],row.get("rank_days",0)]:
				if value is int or (value is float and is_finite(value)) or (value is String and value.is_valid_int()): continue
				if id=="you": result["note"]="Сохранились не все данные квалификации."
				return result
		# Same gate as ladder(), not a second approximation. Ineligible
		# players need neither a population scan nor a full leaderboard sort.
		if row.is_empty() or not Career.qualified(row):
			if id=="you": result["note"]=_own_progress(row,today)
			return result
		var current := _current_standing(c,book,id,row)
		if not current.is_empty(): return current
		rows=Career.ladder(s,first,c)
	for index in rows.size():
		var listed: Variant=rows[index]
		if not listed is Dictionary or str(listed.get("id",""))!=id: continue
		result["rank"]=index+1
		var points := Career._whole(listed.get("points"))
		result["note"]="Очки DM: %d"%points if points>=0 else "Место в сезонной таблице."
		break
	return result

# A normal season has unique String keys, so a profile can count strictly
# earlier rows in Career.ladder order. Never infer an order from ambiguous
# legacy IDs (e.g. 7 and "7"); fall back to the full ladder in that case.
static func _current_standing(c: Dictionary,book: Dictionary,id: String,row: Dictionary) -> Dictionary:
	if id.is_empty() or not row.has("name") or not row.has("expected") or not row.has("exposure"): return {}
	for key in book:
		if typeof(key)!=TYPE_STRING or key.is_empty(): return {}
		var entry_row: Variant=book[key]
		if not entry_row is Dictionary: return {}
		var sample: Variant=entry_row.get("total")
		if not sample is Array or sample.size()<3: return {}
	var field := Career.ranked_field(book,c)
	if not field.has(id): return {}
	var peak := Career.most_kills(field)
	var score := Career.points(row,peak)
	var days := int(row["rank_days"])
	var contacts := int(row["total"][1])+int(row["total"][2])
	var place := 1
	for key in field:
		if key==id: continue
		var other: Dictionary=field[key]
		var total: Array=other["total"]
		if not other.has("name") or not other.has("expected") or not other.has("exposure"): return {}
		var other_score := Career.points(other,peak)
		if other_score!=score:
			if other_score>score: place+=1
			continue
		var other_days := int(other["rank_days"])
		if other_days!=days:
			if other_days>days: place+=1
			continue
		var other_contacts := int(total[1])+int(total[2])
		if other_contacts>contacts or (other_contacts==contacts and str(key)<id): place+=1
	return {"rank":place,"note":"Очки DM: %d"%score}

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
