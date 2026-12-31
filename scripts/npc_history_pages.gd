extends RefCounted

# A detached prefix of complete NPC diaries. Pages are immutable once installed.
# Keep the latest dates writable. Earlier dates are still queryable and
# a late settlement expands just that profile before inserting a correction.
# Day and form are dense. Growth fields store [row, value, ...] per skill,
# including the initial value at row 0. No chained arithmetic or rounding.
const FIELD:="_npc_history_pages_v1"
const TAG:="npc_columns_v1"
const KEEP_DAYS:=30
# Public readers and direct exports keep the original page layout. In the
# live world only the latest few dates need full editable dictionaries.
# Grow pages in batches and merge adjacent small pages, never across schemas.
const LIVE_DAYS:=4
const LIVE_GROWTH_ROWS:=8
const LIVE_FORM_ROWS:=16
const LIVE_INTERVAL:=4
const MIN_PREFIX:=64
const GROWTH_PREFIX:=24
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

# Join only the last short page, without reconstructing daily dictionaries.
# The two sources may still belong to an in-flight save. Never append to an
# array obtained directly from a read-only Dictionary (it can be aliased).
static func _join_changes(left: PackedFloat64Array,right: PackedFloat64Array,offset: int) -> PackedFloat64Array:
	var result:=left.duplicate()
	for i in range(0,right.size(),2):
		if i==0 and result[-1]==right[1]: continue
		result.append(offset+right[i])
		result.append(right[i+1])
	return result

static func _append_growth(pages: Array,page: Dictionary) -> void:
	var last: Dictionary=pages.back() if not pages.is_empty() else {}
	if page.day.size()>=MIN_PREFIX or last.is_empty() or not last.is_read_only() or last.day.size()>=MIN_PREFIX or last.keys()!=page.keys():
		pages.append(page)
		return
	if last.attributes.keys()!=page.attributes.keys() or last.maps.keys()!=page.maps.keys():
		pages.append(page)
		return
	var offset: int=last.day.size()
	var combined: Dictionary={}
	for key in page:
		if key=="day":
			var days: PackedFloat64Array=last.day.duplicate()
			days.append_array(page.day)
			combined[key]=days
		elif key in ["attributes","maps"]:
			var block: Dictionary={}
			for name in page[key]:
				block[name]=_join_changes(last[key][name],page[key][name],offset)
			block.make_read_only()
			combined[key]=block
		else:
			combined[key]=_join_changes(last[key],page[key],offset)
	combined.make_read_only()
	pages[-1]=combined

# Do not edit columns held by a pending checkpoint. Merge short runs up to
# the literal boundary so the save can use the existing full-precision path.
static func _append_form(pages: Array,page: Dictionary) -> void:
	var last: Dictionary=pages.back() if not pages.is_empty() else {}
	if last.is_empty() or not last.is_read_only() or last.keys()!=page.keys() or last.day.size()+page.day.size()>=96:
		pages.append(page)
		return
	var combined:=last.duplicate()
	for field in page:
		if field==EARLY_MARK: continue
		var column: Variant=last[field].duplicate()
		column.append_array(page[field])
		combined[field]=column
	combined.make_read_only()
	pages[-1]=combined

# An unpaged source being serialized directly keeps the original threshold
# and full incremental column index. Only the resident roster rolls early.
# Replace both containers so an in-flight save keeps its complete timeline.
static func roll(parent: Dictionary,field: String,resident: bool=false,live: bool=false) -> void:
	var rows: Variant=parent.get(field)
	if not rows is Array or parent.is_read_only(): return
	var growth:=field=="history_v1"
	var early_growth:=growth and resident
	var prefix:=GROWTH_PREFIX if early_growth else MIN_PREFIX
	var keep:=LIVE_DAYS if live else KEEP_DAYS
	if live: prefix=LIVE_GROWTH_ROWS if growth else LIVE_FORM_ROWS
	if rows.size()<(keep+prefix if early_growth else prefix+1): return
	if parent.has(FIELD) and not packed(parent): return
	var previous:=0
	if growth and parent.has(FIELD): previous=int(parent[FIELD][-1].day[-1])
	var latest:=0
	for row in rows:
		if not row is Dictionary or not _day(row.get("day")): return
		if growth and row.day<=previous: return
		previous=int(row.day)
		latest=maxi(latest,previous)
	var end:=0
	while end<rows.size() and rows[end].day<=latest-keep: end+=1
	if end<prefix: return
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
		if growth: _append_growth(pages,page)
		elif live: _append_form(pages,page)
		else: pages.append(page)
	pages.make_read_only()
	parent[FIELD]=pages
	parent[field]=rows.slice(end)

static func roll_profile(person: Dictionary,include_form: bool=true,live: bool=false) -> void:
	if not str(person.get("id","")).begins_with("npc_"): return
	for branch in DIARIES:
		if branch=="condition" and not include_form: continue
		var parent: Variant=person.get(branch)
		if not parent is Dictionary: continue
		# Let the original schema migration validate any unversioned tails.
		var version: String="history_version" if branch=="development" else "history_schema_version"
		roll(parent,DIARIES[branch],true,live and parent.get(version)==1)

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

# Store long form pages in exact tenths when possible. A high bit records
# which floating-point operation reproduces the original value. Unsupported
# precision and new action types are kept by the ordinary column writer.
const Block=preload("res://scripts/career_numeric_block.gd")
const FORM_TAG:="form16_v1"
const GROWTH_TAG:="growth64_v1"

static func _form_wire(page: Dictionary) -> Variant:
	var count: int=page.day.size()
	if count<96 or count>65535: return page
	var early:=page.has(EARLY_MARK)
	var keys:=EARLY_FORM if early else FORM
	var actions: Dictionary={}
	var bytes:=PackedByteArray()
	bytes.resize(count*(keys.size()*2-1))
	for i in count:
		var action: String=page.action[i]
		if not actions.has(action):
			if actions.size()>=256: return page
			actions[action]=actions.size()
		bytes[i]=actions[action]
	var pos:=count
	for field in keys:
		if field=="action": continue
		var col: PackedFloat64Array=page[field]
		if col.size()!=count: return page
		for number in col:
			if not (number>=0.0 and number<=3276.7): return page
			var code:=roundi(number*10.0)
			if code/10.0!=number:
				if code*0.1!=number: return page
				code|=32768
			bytes.encode_u16(pos,code)
			pos+=2
	return [FORM_TAG,early,actions.keys(),Block.encode(bytes)]

static func _read_form(raw: Array) -> Dictionary:
	if raw.size()!=4 or raw[0]!=FORM_TAG or not raw[1] is bool or not raw[2] is Array: return {}
	var actions: Array=raw[2]
	if actions.is_empty() or actions.size()>256: return {}
	for name in actions:
		if not name is String: return {}
	var bytes:=Block.decode(raw[3])
	var keys:=EARLY_FORM if raw[1] else FORM
	var width:=keys.size()*2-1
	if bytes.is_empty() or bytes.size()%width!=0: return {}
	@warning_ignore("integer_division")
	var count:=bytes.size()/width
	if count>65535: return {}
	var page: Dictionary={}
	if raw[1]: page[EARLY_MARK]=true
	var pos:=count
	for field in keys:
		if field=="action":
			var labels:=PackedStringArray()
			labels.resize(count)
			for i in count:
				if bytes[i]>=actions.size(): return {}
				labels[i]=actions[bytes[i]]
			page[field]=labels
			continue
		var col:=PackedFloat64Array()
		col.resize(count)
		for i in count:
			var code:=bytes.decode_u16(pos)
			pos+=2
			col[i]=(code&32767)*0.1 if code&32768 else code/10.0
		page[field]=col
	for day in page.day:
		if not _day(day): return {}
	page.make_read_only()
	return page

# Growth carries arbitrary precision doubles. Pack exact offsets separately
# from numeric values so long stretches of consecutive offsets compress well.
static func _growth_wire(page: Dictionary) -> Variant:
	var count: int=page.day.size()
	if count<MIN_PREFIX or count>65535: return page
	var layout: Array=[]
	var offsets:=PackedByteArray()
	var values: PackedFloat64Array=page.day.duplicate()
	for field in GROWTH:
		if field=="day": continue
		var nested: bool=field in ["attributes","maps"]
		var names: Array=page[field].keys() if nested else [""]
		if nested: layout.append(names)
		for name in names:
			var col: PackedFloat64Array=page[field][name] if nested else page[field]
			layout.append(col.size()>>1)
			var pos:=offsets.size()
			offsets.resize(pos+col.size())
			for i in range(0,col.size(),2):
				offsets.encode_u16(pos+i,int(col[i]))
				values.append(col[i+1])
	# Newly simulated doubles can differ by one ULP from Godot's JSON
	# round trip. Match the old column reader for deterministic replays.
	var canonical: Variant=JSON.parse_string(JSON.stringify(values,"",true,true))
	if not canonical is Array or canonical.size()!=values.size(): return page
	var bytes:=PackedFloat64Array(canonical).to_byte_array()
	bytes.append_array(offsets)
	var body:=Block.encode(bytes)
	return page if body.is_empty() else [GROWTH_TAG,count,layout,body]

static func _read_growth(raw: Array,previous: int) -> Dictionary:
	if raw.size()!=4 or raw[0]!=GROWTH_TAG or not _day(raw[1]) or raw[1]>65535 or not raw[2] is Array: return {}
	var count:=int(raw[1])
	var layout: Array=raw[2]
	var bytes:=Block.decode(raw[3])
	var extra:=bytes.size()-count*8
	if extra<=0 or extra%10!=0: return {}
	@warning_ignore("integer_division")
	var pos:=count*8+(extra/10)*8
	var values:=bytes.slice(0,pos).to_float64_array()
	var days:=values.slice(0,count)
	for day in days:
		if not _day(day) or day<=previous: return {}
		previous=int(day)
	var page: Dictionary={"day":days}
	var cursor:=0
	var value:=count
	for field in GROWTH:
		if field=="day": continue
		if cursor>=layout.size(): return {}
		var nested: bool=field in ["attributes","maps"]
		var names: Variant=layout[cursor] if nested else [field]
		if not names is Array or names.is_empty(): return {}
		if nested: cursor+=1
		var block: Dictionary={}
		for name in names:
			if not name is String or name.is_empty() or block.has(name) or cursor>=layout.size(): return {}
			var size: Variant=layout[cursor]
			cursor+=1
			if not _day(size) or size>count or value+size>values.size(): return {}
			var col:=PackedFloat64Array()
			col.resize(int(size)*2)
			var prior:=-1
			for i in range(0,col.size(),2):
				var index:=bytes.decode_u16(pos)
				if index<=prior or index>=count or (i==0 and index!=0) or not is_finite(values[value]): return {}
				col[i]=index
				col[i+1]=values[value]
				prior=index
				pos+=2
				value+=1
			block[name]=col
		block.make_read_only()
		page[field]=block if nested else block[field]
	if cursor!=layout.size() or pos!=bytes.size(): return {}
	page.make_read_only()
	return page

# Certify the shape before sealing only a privately owned periodic snapshot.
# Godot's packed arrays are mutable even behind a read-only Dictionary. The
# writer MUST still compare their full serialized bytes; dictionary identity,
# an object hash, the number of rows or a read-only flag is never enough.
static func _page_shape(page: Variant,growth: bool) -> bool:
	if not page is Dictionary: return false
	var early: bool=not growth and page.get(EARLY_MARK)==true
	var keys: Array=GROWTH if growth else (EARLY_FORM if early else FORM)
	if page.size()!=keys.size()+int(early) or not page.has_all(keys): return false
	if early and not page[EARLY_MARK] is bool: return false
	for key in page:
		if not key is String: return false
	for field in keys:
		var value: Variant=page[field]
		if field=="attributes" or field=="maps":
			if not value is Dictionary or value.is_empty(): return false
			for name in value:
				if not name is String or not value[name] is PackedFloat64Array: return false
		elif field=="action":
			if not value is PackedStringArray: return false
		elif not value is PackedFloat64Array: return false
	return true

static func seal_snapshot_pages(person: Dictionary) -> void:
	for branch in DIARIES:
		var parent: Variant=person.get(branch)
		if not parent is Dictionary: continue
		var pages: Variant=parent.get(FIELD)
		if not pages is Array or pages.is_empty() or pages.is_read_only(): continue
		var growth: bool=branch=="development"
		if not pages.all(func(page): return _page_shape(page,growth)): continue
		for page in pages:
			if growth:
				page.attributes.make_read_only()
				page.maps.make_read_only()
			page.make_read_only()
		pages.make_read_only()

# One private writer cache per roster slot in the last verified checkpoint.
# Two generations can coexist while writing. The 2048-slot cap in the
# checkpoint writer and this 48 KiB per-slot cap bound retained proof/wire
# payloads to 96 MiB per generation (plus small container overhead).
# No live references, Dict equality, lossy hashes, or saving this cache to disk.
class WireCache:
	const LIMIT_BYTES:=48*1024
	const FORM_LIMIT_BYTES:=16*1024 # reserve most of the budget for expensive growth pages
	const LIMIT_PAGES:=32
	var owner: String=""
	var entries: Dictionary={}
	var bytes:=0
	var form_bytes:=0
	var hits:=0

	# _growth_wire/_form_wire return only arrays of scalar values and nested
	# arrays on the compact route. Freeze that result before borrowing it.
	static func _seal_wire(value: Array) -> void:
		for item in value:
			if item is Array: _seal_wire(item)
		value.make_read_only()

static func _cached_wire(page: Dictionary,growth: bool,slot: int,prior: WireCache,next: WireCache) -> Variant:
	var remaining:=WireCache.LIMIT_BYTES-next.bytes
	if not growth: remaining=mini(remaining,WireCache.FORM_LIMIT_BYTES-next.form_bytes)
	if next.owner.is_empty() or next.entries.size()>=WireCache.LIMIT_PAGES or remaining<=0 or not page.is_read_only() or not _page_shape(page,growth) or (growth and (not page.attributes.is_read_only() or not page.maps.is_read_only())):
		return _growth_wire(page) if growth else _form_wire(page)
	var key:=Vector2i(int(growth),slot)
	# Full variant bytes preserve nested field order, types, and every bit of
	# every packed value (including signed zero). No mutable source retained.
	var proof:=var_to_bytes(page)
	if proof.is_empty() or proof.size()>remaining:
		return _growth_wire(page) if growth else _form_wire(page)
	var old: Variant=prior.entries.get(key) if prior!=null and prior.owner==next.owner else null
	if old is Array and old[0]==proof and int(old[2])<=remaining:
		next.entries[key]=old
		next.bytes+=int(old[2])
		if not growth: next.form_bytes+=int(old[2])
		next.hits+=1
		return old[1]
	var wire: Variant=_growth_wire(page) if growth else _form_wire(page)
	# A literal fallback may alias the source page. Never retain it.
	if wire is Array and wire.size()==4 and wire[3] is Array and wire[3].size()==2:
		var cost:=proof.size()+4*var_to_bytes(wire).size()+512
		if cost<=remaining:
			WireCache._seal_wire(wire)
			var entry:Array=[proof,wire,cost]
			entry.make_read_only()
			next.entries[key]=entry
			next.bytes+=cost
			if not growth: next.form_bytes+=cost
	return wire

static func wire_pages(pages: Array,growth: bool,prior: WireCache=null,next: WireCache=null) -> Array:
	var result: Array=[]
	for i in pages.size():
		var page: Dictionary=pages[i]
		# Settled exit has no next cache. Reuse exactly matching pages only.
		# Packed arrays can change in place even behind read-only dictionaries.
		if next==null and prior!=null and pages.is_read_only() and page.is_read_only():
			var old: Variant=prior.entries.get(Vector2i(int(growth),i))
			if old is Array and _page_shape(page,growth) and var_to_bytes(page)==old[0]:
				result.append(old[1])
				continue
		result.append(_cached_wire(page,growth,i,prior,next) if next!=null and pages.is_read_only() else (_growth_wire(page) if growth else _form_wire(page)))
	return result

static func read_pages(raw: Variant,growth: bool) -> Array:
	if not raw is Array or raw.is_empty(): return []
	var pages: Array=[]
	var previous:=0
	for source in raw:
		if source is Array:
			var decoded:=_read_growth(source,previous) if growth else _read_form(source)
			if decoded.is_empty(): return []
			if growth: previous=int(decoded.day[-1])
			pages.append(decoded)
			continue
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
