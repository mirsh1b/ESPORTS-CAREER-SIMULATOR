extends RefCounted

# A detached prefix of complete NPC diaries. Pages are immutable once installed.
# The writable tail keeps at least the last 30 calendar days (including gaps).
# Day and form are dense. Growth fields store [row, value, ...] per skill,
# including the initial value at row 0. No chained arithmetic or rounding.
const FIELD:="_npc_history_pages_v1"
const TAG:="npc_columns_v1"
const KEEP_DAYS:=30
const MIN_PREFIX:=64
const GROWTH:=["day","ovr","age","potential","consistency","age_ceiling","peak_age","peak_ovr","training_sessions","training_pace","pro_game_xp","attributes","maps"]
const FORM:=["day","action","form","fatigue","strain","confidence"]
# First-generation form rows predate strain. The explicit marker distinguishes
# them from a truncated modern page. Never synthesize a zero for a missing key.
const EARLY_FORM:=["day","action","form","fatigue","confidence"]
const EARLY_MARK:="_before_strain"
const DIARIES:={"development":"history_v1","condition":"history"}

static func _number(x: Variant) -> bool:
	return (x is float and is_finite(x)) or (x is int and x>=-9007199254740991 and x<=9007199254740991)

static func _day(x: Variant) -> bool:
	return _number(x) and x>=1 and x<=9007199254740991 and x==floorf(x)

static func packed(parent: Dictionary) -> bool:
	var pages: Variant=parent.get(FIELD)
	return pages is Array and not pages.is_empty() and pages[0] is Dictionary and pages[0].get("day") is PackedFloat64Array

static func _changes(rows: Array,key: String,field: String,count: int) -> PackedFloat64Array:
	var changes:=PackedFloat64Array()
	for i in count:
		var x: Variant=rows[i][key] if field.is_empty() else rows[i][key].get(field)
		if not _number(x): return PackedFloat64Array()
		if i==0 or changes[-1]!=x:
			changes.append(i)
			changes.append(x)
	return changes

static func _pack(rows: Array,count: int,growth: bool) -> Dictionary:
	var early: bool=not growth and not rows[0].has("strain")
	var keys: Array=GROWTH if growth else (EARLY_FORM if early else FORM)
	var page: Dictionary={}
	if early: page[EARLY_MARK]=true
	for i in count:
		var row: Variant=rows[i]
		if not row is Dictionary or row.size()!=keys.size() or not row.has_all(keys): return {}
		if growth:
			for k in ["attributes","maps"]:
				if not row[k] is Dictionary or row[k].size()!=rows[0][k].size(): return {}
	for key in keys:
		if key=="action":
			var actions:=PackedStringArray()
			for i in count:
				if not rows[i].action is String: return {}
				actions.append(rows[i].action)
			page[key]=actions
		elif key=="day" or not growth:
			var values:=PackedFloat64Array()
			values.resize(count)
			for i in count:
				var x: Variant=rows[i][key]
				if not _number(x): return {}
				values[i]=x
			page[key]=values
		elif key in ["attributes","maps"]:
			var block: Dictionary={}
			for field in rows[0][key]:
				if not field is String or field.is_empty(): return {}
				var changes:=_changes(rows,key,field,count)
				if changes.is_empty(): return {}
				block[field]=changes
			if block.is_empty(): return {}
			block.make_read_only()
			page[key]=block
		else:
			var changes:=_changes(rows,key,"",count)
			if changes.is_empty(): return {}
			page[key]=changes
	page.make_read_only()
	return page

# Called only on detached parents or at a settled daily boundary. Replace both
# containers, so a save already in progress keeps its own complete timeline.
static func roll(parent: Dictionary,field: String) -> void:
	var rows: Variant=parent.get(field)
	if not rows is Array or rows.size()<=MIN_PREFIX or parent.is_read_only(): return
	if parent.has(FIELD) and not packed(parent): return
	var growth:=field=="history_v1"
	var previous:=0
	if growth and parent.has(FIELD): previous=int(parent[FIELD][-1].day[-1])
	var latest:=0
	for row in rows:
		if not row is Dictionary or not _day(row.get("day")): return
		if growth and row.day<=previous: return
		previous=int(row.day)
		latest=maxi(latest,previous)
	var end:=0
	while end<rows.size() and rows[end].day<=latest-KEEP_DAYS: end+=1
	if end<MIN_PREFIX: return
	var pages: Array=parent.get(FIELD,[]).duplicate()
	# Build on a detached array. One unexpected row leaves the entire diary
	# untouched. Only split at a real schema transition, never per action.
	var begin:=0
	if not growth:
		while begin<end and not rows[begin].has("strain"): begin+=1
		if begin>0:
			var early:=_pack(rows,begin,false)
			if early.is_empty(): return
			pages.append(early)
	if begin<end:
		var page:=_pack(rows if begin==0 else rows.slice(begin,end),end-begin,growth)
		if page.is_empty(): return
		pages.append(page)
	pages.make_read_only()
	parent[FIELD]=pages
	parent[field]=rows.slice(end)

static func roll_profile(person: Dictionary) -> void:
	if not str(person.get("id","")).begins_with("npc_"): return
	for branch in DIARIES:
		var parent: Variant=person.get(branch)
		if parent is Dictionary: roll(parent,DIARIES[branch])

# Convert only verified JSON arrays. Reject duplicate/out-of-range change
# offsets, missing initial values and inconsistent day counts before use.
static func _read_changes(raw: Variant,count: int) -> PackedFloat64Array:
	if not raw is Array or raw.is_empty() or raw.size()%2!=0 or raw[0]!=0: return PackedFloat64Array()
	var last:=-1
	for i in range(0,raw.size(),2):
		var pos: Variant=raw[i]
		if not _number(pos) or pos!=floorf(pos) or pos<=last or pos>=count or not _number(raw[i+1]): return PackedFloat64Array()
		last=int(pos)
	return PackedFloat64Array(raw)

static func read_pages(raw: Variant,growth: bool) -> Array:
	if not raw is Array or raw.is_empty(): return []
	var pages: Array=[]
	var previous:=0
	for source in raw:
		if not source is Dictionary: return []
		var early: bool=not growth and source.get(EARLY_MARK) is bool and source[EARLY_MARK]
		var keys: Array=GROWTH if growth else (EARLY_FORM if early else FORM)
		if source.size()!=keys.size()+int(early) or not source.has_all(keys): return []
		if not source.day is Array or source.day.is_empty(): return []
		var count: int=source.day.size()
		var page: Dictionary={}
		if early: page[EARLY_MARK]=true
		for key in keys:
			var col: Variant=source[key]
			if key in ["attributes","maps"]:
				if not col is Dictionary or col.is_empty(): return []
				var block: Dictionary={}
				for name in col:
					if not name is String or name.is_empty(): return []
					var changes:=_read_changes(col[name],count)
					if changes.is_empty(): return []
					block[name]=changes
				block.make_read_only()
				page[key]=block
			elif growth and key!="day":
				var changes:=_read_changes(col,count)
				if changes.is_empty(): return []
				page[key]=changes
			else:
				if not col is Array or col.size()!=count: return []
				for x in col:
					if key=="day":
						if not _day(x) or (growth and x<=previous): return []
						previous=int(x)
					elif key=="action":
						if not x is String: return []
					elif not _number(x): return []
				page[key]=PackedStringArray(col) if key=="action" else PackedFloat64Array(col)
		page.make_read_only()
		pages.append(page)
	pages.make_read_only()
	return pages

static func _value(changes: PackedFloat64Array,index: int) -> float:
	var lo:=0
	var hi:=changes.size()>>1
	while lo+1<hi:
		var mid:=(lo+hi)>>1
		if changes[mid*2]<=index: lo=mid
		else: hi=mid
	return changes[lo*2+1]

static func _row(page: Dictionary,index: int) -> Dictionary:
	var row: Dictionary={}
	for key in page:
		if key==EARLY_MARK: continue
		var col: Variant=page[key]
		if col is Dictionary:
			var block: Dictionary={}
			for name in col: block[name]=_value(col[name],index)
			row[key]=block
		elif key=="day" or page.has("action"): row[key]=col[index]
		else: row[key]=_value(col,index)
	return row

static func growth_at(data: Dictionary,day: int) -> Dictionary:
	if not packed(data): return {}
	for page in data[FIELD]:
		if page.day[-1]<day: continue
		var index: int=page.day.bsearch(day)
		if index<page.day.size() and page.day[index]==day: return _row(page,index)
		break
	return {}

static func first_day(data: Dictionary,minimum: int,fallback: int) -> int:
	if packed(data):
		for page in data[FIELD]:
			var index: int=page.day.bsearch(minimum)
			if index<page.day.size(): return int(page.day[index])
	return fallback

# Editable full records for public reads, non-table formats and corrections.
static func expand(parent: Dictionary,field: String) -> void:
	if not packed(parent): return
	var rows: Array=[]
	for page in parent[FIELD]:
		for i in page.day.size(): rows.append(_row(page,i))
	rows.append_array(parent[field])
	parent[field]=rows
	parent.erase(FIELD)

static func portable_profile(person: Dictionary) -> Dictionary:
	var copy:=person
	for branch in DIARIES:
		var parent: Variant=person.get(branch)
		if not parent is Dictionary or not packed(parent): continue
		if is_same(copy,person): copy=person.duplicate()
		copy[branch]=parent.duplicate()
		expand(copy[branch],DIARIES[branch])
	return copy

# Retired profiles and small/plain saves do not use the roster table codec.
# Rebuild their full JSON representation on the writer's projection only.
static func portable(career: Dictionary,include_roster: bool) -> Dictionary:
	var out:=career
	var generations: Variant=career.get("npc_generations")
	var retired: Variant=generations.get("retired") if generations is Dictionary else null
	var players: Variant=career.get("faceit_players") if include_roster else null
	for source in [players,retired]:
		if not source is Array and not source is Dictionary: continue
		var copy: Variant=source
		for i in (source.keys() if source is Dictionary else range(source.size())):
			if not source[i] is Dictionary: continue
			var person:=portable_profile(source[i])
			if is_same(person,source[i]): continue
			if is_same(copy,source): copy=source.duplicate()
			copy[i]=person
		if is_same(copy,source): continue
		if is_same(out,career): out=career.duplicate()
		if is_same(source,players): out["faceit_players"]=copy
		else:
			out["npc_generations"]=generations.duplicate()
			out.npc_generations["retired"]=copy
	return out
