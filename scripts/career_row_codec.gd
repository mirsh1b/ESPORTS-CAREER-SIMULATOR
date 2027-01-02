extends RefCounted
# NRZ3 changes only these two tables. Each row has its own schema, so no
# row depends on a previous checkpoint, an NPC ID or another observer.
const Derived=preload("res://scripts/save_derived_data.gd")
const NpcPages=preload("res://scripts/npc_history_pages.gd")
const Encounters=preload("res://scripts/career_encounter_pages.gd")
const PLAYERS := "faceit_players"
const KNOWLEDGE := "identity_knowledge_v1"
const FIELDS := [PLAYERS, KNOWLEDGE]
const DIARIES := [
	["condition","history"], ["development","history_v1"],
	["adaptive_training","matches"], ["adaptive_training","recent_matches"],
	["","community_reputation_history"], ["","history"], ["","dm_coach_matches"]
]
const BONDS:="career_life.social_bonds"
const LEDGERS := ["_ranked_familiar_baseline","_ranked_reply_baseline"]

# Column names appear once. Keep unusual/new schemas intact, including
# nonuniform records and keys the current game doesn't know about.
static func _native_columns(rows: Array,keys: Array) -> Array:
	if rows.size()<32 or not ClassDB.class_exists(&"NRNativeCoreV1") or not ClassDB.class_has_method(&"NRNativeCoreV1",&"history_changes_v1"): return []
	var changes: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"history_changes_v1",rows,keys)
	if not changes is PackedFloat64Array or changes.is_empty() or changes[0]!=rows.size(): return []
	var width:=keys.size()
	var day:=keys.find("day")
	var columns: Array=[]
	for key in keys: columns.append([0,rows[0][key]])
	# Day is always dense, including late corrections with equal dates.
	for i in range(1,rows.size()):
		columns[day].append(i)
		columns[day].append(rows[i]["day"])
	var prior:=width-1
	for pos in range(1,changes.size()):
		var offset:=int(changes[pos])
		if offset<=prior or offset>=rows.size()*width or offset!=changes[pos]: return []
		prior=offset
		var j:=offset%width
		if j==day: continue
		@warning_ignore("integer_division")
		var index:=offset/width
		columns[j].append(index)
		columns[j].append(rows[index][keys[j]])
	return [keys,rows.size(),columns]

# Only production immutable samples may be retained by the last verified
# checkpoint. A replaced or reordered row invalidates the suffix.
class GrowthIndex:
	var samples: Array=[]
	var table: Array=[]
	var page_cache: NpcPages.WireCache

	static func stable(row: Variant,previous: Variant) -> bool:
		if not row is Dictionary or not row.is_read_only() or row.get_typed_key_builtin()!=TYPE_STRING: return false
		for k in row:
			var v: Variant=row[k]
			if typeof(v)<=TYPE_STRING: continue
			if not v is Dictionary or not v.is_read_only(): return false
			if previous is Dictionary and is_same(previous.get(k),v): continue
			for field in v:
				if not field is String or typeof(v[field])>TYPE_STRING: return false
		return true

	func prepare(rows: Array,prior: GrowthIndex) -> Array:
		var prefix:=0
		if prior!=null:
			while prefix<mini(rows.size(),prior.samples.size()) and is_same(rows[prefix],prior.samples[prefix]): prefix+=1
			if prefix==rows.size() and prefix==prior.samples.size():
				samples=prior.samples
				table=prior.table
				return table
		if prefix>=6 and rows.size()-prefix<32:
			var keys: Array=prior.table[0]
			for i in range(prefix,rows.size()):
				if not rows[i] is Dictionary or rows[i].size()!=keys.size() or not rows[i].has_all(keys): return []
			var columns: Array=[]
			for j in keys.size():
				var col: Array=prior.table[2][j].duplicate()
				while col[-2]>=prefix: col.resize(col.size()-2)
				var key: String=keys[j]
				for i in range(prefix,rows.size()):
					var cell: Variant=rows[i][key]
					if key=="day" or typeof(col[-1])!=typeof(cell) or col[-1]!=cell:
						col.append(i)
						col.append(cell)
				columns.append(col)
			table=[keys,rows.size(),columns]
		if table.is_empty(): return []
		return table

	func remember(rows: Array,encoded: Array,prior: GrowthIndex) -> void:
		if not samples.is_empty() or encoded.size()!=3 or not encoded[1] is int: return
		var keys: Array=encoded[0]
		if not keys.has("attributes") or not keys.has("maps") or not keys.has("day"): return
		# Bound retained column storage for dense / imported diaries.
		var cells:=rows.size()
		for col in encoded[2]: cells+=col.size()
		if cells>4096:
			table=[]
			return
		for i in rows.size():
			if prior!=null and i<prior.samples.size() and is_same(rows[i],prior.samples[i]): continue
			if not stable(rows[i],rows[i-1] if i>0 else null):
				table=[]
				return
		samples=rows.duplicate()
		table=encoded

static func _table(rows: Array,allow_native: bool=true) -> Array:
	if rows.size()<6 or not rows[0] is Dictionary: return []
	var keys: Array=rows[0].keys()
	if keys.is_empty() or not keys.all(func(k): return k is String): return []
	# Growth diaries dominate mature profiles. Encode directly from their
	# dictionaries instead of retaining a second rows × fields matrix.
	# Each column still begins at zero and stores every change in full.
	if keys.has("attributes") and keys.has("maps") and keys.has("day"):
		if allow_native:
			var fast:=_native_columns(rows,keys)
			if not fast.is_empty(): return fast
		for row in rows:
			if not row is Dictionary or row.size()!=keys.size() or not row.has_all(keys): return []
		var columns: Array=[]
		for key in keys:
			var column: Array=[0,rows[0][key]]
			var last: Variant=column[1]
			var every: bool=key=="day"
			for i in range(1,rows.size()):
				var cell: Variant=rows[i][key]
				if every or typeof(cell)!=typeof(last) or cell!=last:
					column.append(i)
					column.append(cell)
					last=cell
			columns.append(column)
		return [keys,rows.size(),columns]
	# Write dense columns directly. Never retain a second transposed
	# matrix of per-row Arrays during a large checkpoint.
	if rows.size()>=16 and keys.size()<=12:
		var columns: Array=[]
		for key in keys:
			var column: Array=[]
			column.resize(rows.size())
			columns.append(column)
		for i in rows.size():
			var row: Variant=rows[i]
			if not row is Dictionary or row.size()!=keys.size() or not row.has_all(keys): return []
			for j in keys.size(): columns[j][i]=row.get(keys[j])
		return [keys,null,columns]
	var vectors: Array=[]
	for row in rows:
		if not row is Dictionary or row.size()!=keys.size(): return []
		if row.keys()==keys:
			vectors.append(row.values())
		else:
			if not row.has_all(keys): return []
			var ordered: Array=[]
			for key in keys: ordered.append(row.get(key))
			vectors.append(ordered)
	return [keys,vectors]

# Read-only checkpoint validation uses the exact same table checks, but
# deliberately does not materialize profile history the caller will discard.
# Full restore still creates independent mutable rows and repeated cells.
static func _can_seal(keys: Array,columns: Array) -> bool:
	# The private slot reader normally freezes these blocks after expanding
	# them. Validate before sharing to avoid a deep copy per day.
	for j in keys.size():
		var changes: Variant=columns[j]
		if not changes is Array: return false
		for i in range(1,changes.size(),2):
			var value: Variant=changes[i]
			if typeof(value)<=TYPE_STRING: continue
			if keys[j] not in ["attributes","maps"] or not value is Dictionary: return false
			for key in value:
				if not key is String or typeof(value[key])>TYPE_STRING: return false
	return true

# A private roster fragment owns its lookup, even on parallel loads. Many
# players made the same reputation step on the same day. Reuse only the
# sealed scalar record, never the array or an imported extension. Positive
# JSON floats exclude signed zero and keep exact types on a hit.
class ReputationPool:
	const LIMIT:=16384
	const LIVE_ORDER:=["day","reason","before","after","delta"]
	const SORTED_ORDER:=["after","before","day","delta","reason"]
	var seen: Dictionary={}

	static func _index(day: Variant,before: Variant,after: Variant,delta: Variant,reason: Variant,sorted_keys: bool) -> int:
		if not reason is String or reason!="RANKED_PARTICIPATION": return -1
		if not (day is float and day>0 and day<=10000000): return -1
		if not (before is float and before>0 and before<=100): return -1
		if not (after is float and after>0 and after<=100): return -1
		if not (delta is float and delta>0 and delta<=100): return -1
		# This is only an index. Check every value before sharing.
		return (int(day)*10001+roundi(before*100.0))*2+int(sorted_keys)

	func decode(columns: Array,rows: Array,sorted_keys: bool) -> void:
		var days: Array=columns[2 if sorted_keys else 0]
		var reasons: Array=columns[4 if sorted_keys else 1]
		var starts: Array=columns[1 if sorted_keys else 2]
		var ends: Array=columns[0 if sorted_keys else 3]
		var deltas: Array=columns[3 if sorted_keys else 4]
		for i in rows.size():
			var day: Variant=days[i]
			var before: Variant=starts[i]
			var after: Variant=ends[i]
			var delta: Variant=deltas[i]
			var reason: Variant=reasons[i]
			var key:=_index(day,before,after,delta,reason,sorted_keys)
			if key>=0:
				var prior: Variant=seen.get(key)
				if prior!=null and prior.day==day and prior.before==before and prior.after==after and prior.delta==delta:
					rows[i]=prior
					continue
			var row: Dictionary
			if sorted_keys:
				row={"after":after,"before":before,"day":day,"delta":delta,"reason":reason}
			else:
				row={"day":day,"reason":reason,"before":before,"after":after,"delta":delta}
			if key>=0 and seen.size()<LIMIT:
				row.make_read_only()
				seen[key]=row
			rows[i]=row

static func _decode_rows(table: Array, rows: Array, materialize: bool,seal: bool=false,pool: ReputationPool=null) -> bool:
	if table.size() not in [2,3] or not table[0] is Array: return false
	var keys: Array=table[0]
	var row: Dictionary={}
	for key in keys:
		if not key is String or row.has(key): return false
		row[key]=null
	if row.is_empty(): return false
	if table.size()==2:
		if not table[1] is Array or table[1].is_empty(): return false
		for vector in table[1]:
			if not vector is Array or vector.size()!=keys.size(): return false
			if materialize:
				var record:=row.duplicate()
				for j in keys.size(): record[keys[j]]=vector[j]
				rows.append(record)
		return true
	var columns: Variant=table[2]
	if not columns is Array or columns.size()!=keys.size(): return false
	if table[1]==null:
		if not columns[0] is Array or columns[0].is_empty(): return false
		var count: int=columns[0].size()
		for column in columns:
			if not column is Array or column.size()!=count: return false
		if not materialize: return true
		# Normal form events contain only scalars. Build the final typed
		# records once; imported nested cells still need the legacy checks.
		if seal:
			for column in columns:
				for value in column:
					if typeof(value)>TYPE_STRING:
						seal=false
						break
				if not seal: break
		if seal:
			var typed: Dictionary[String,Variant]={}
			typed.assign(row)
			row=typed
		rows.resize(count)
		# Common, exactly ordered columns can build a row in one pass. Keep
		# the generic decoder for custom column orders and immutable diaries.
		if pool!=null and (keys==ReputationPool.LIVE_ORDER or keys==ReputationPool.SORTED_ORDER):
			pool.decode(columns,rows,keys==ReputationPool.SORTED_ORDER)
			return true
		if not seal and keys==ReputationPool.SORTED_ORDER:
			for i in count:
				rows[i]={"after":columns[0][i],"before":columns[1][i],"day":columns[2][i],"delta":columns[3][i],"reason":columns[4][i]}
			return true
		if not seal and keys==["d","day","id","k","ol","opening_known","ow","rating","won"]:
			for i in count:
				rows[i]={"d":columns[0][i],"day":columns[1][i],"id":columns[2][i],"k":columns[3][i],"ol":columns[4][i],
					"opening_known":columns[5][i],"ow":columns[6][i],"rating":columns[7][i],"won":columns[8][i]}
			return true
		if not seal and keys==["conflicts","cooldown","games","last_day","since","status","tension","trust","wins"]:
			for i in count:
				rows[i]={"conflicts":columns[0][i],"cooldown":columns[1][i],"games":columns[2][i],"last_day":columns[3][i],
					"since":columns[4][i],"status":columns[5][i],"tension":columns[6][i],"trust":columns[7][i],"wins":columns[8][i]}
			return true
		for i in count:
			var record:=row.duplicate()
			for j in keys.size(): record[keys[j]]=columns[j][i]
			if seal: record.make_read_only()
			rows[i]=record
		return true
	if not keys.has("day"): return false
	var days: Variant=columns[keys.find("day")]
	if not days is Array or typeof(table[1]) not in [TYPE_INT,TYPE_FLOAT] or table[1]<1 or table[1]>days.size() or table[1]!=floorf(table[1]): return false
	var count:=int(table[1])
	seal=seal and materialize and _can_seal(keys,columns)
	if seal:
		var typed: Dictionary[String,Variant]={}
		typed.assign(row)
		row=typed
	if materialize:
		for i in count: rows.append(row.duplicate())
	for j in keys.size():
		var changes: Variant=columns[j]
		if not changes is Array or changes.is_empty() or changes.size()%2!=0: return false
		var end:=count
		var field_names: Array=[]
		for i in range(changes.size()-2,-1,-2):
			var start: Variant=changes[i]
			if typeof(start) not in [TYPE_INT,TYPE_FLOAT] or start!=floorf(start) or start<0 or start>=end: return false
			if materialize:
				var cell: Variant=changes[i+1]
				if seal and cell is Dictionary:
					# A private JSON load owns each change. Retain one set of
					# field strings for identically ordered numeric blocks.
					if field_names.is_empty(): field_names=cell.keys()
					elif not cell.is_typed() and cell.keys()==field_names:
						var compact: Dictionary={}
						for field in field_names: compact[field]=cell[field]
						cell=compact
					cell.make_read_only()
				var deep: bool=not seal and (cell is Array or cell is Dictionary)
				for r in range(int(start),end):
					rows[r][keys[j]]=cell.duplicate(true) if deep and r!=int(start) else cell
			end=int(start)
		if end!=0: return false
	if seal:
		for sample in rows: sample.make_read_only()
	return true

static func _player(person: Dictionary,prior: GrowthIndex=null,next: GrowthIndex=null) -> Array:
	var base:=person.duplicate()
	var tables: Dictionary={}
	for path in DIARIES:
		var parent: Variant=base if path[0]=="" else base.get(path[0])
		if not parent is Dictionary: continue
		var rows: Variant=parent.get(path[1])
		if not rows is Array: continue
		# NPCs can share the very same sealed participation event. Parallel
		# writers must never subscript or JSON-encode that dictionary from
		# different lanes. This also covers short histories below _table's
		# threshold and the exit writer that borrows live profiles.
		if path[1]=="community_reputation_history" and not rows.is_empty():
			rows=rows.duplicate(true)
			base[path[1]]=rows
		var archive: Array=[]
		if path[0] in NpcPages.DIARIES and (NpcPages.packed(parent) or str(person.get("id","")).begins_with("npc_")):
			# The exit writer may be borrowing a live profile. Roll a shallow
			# projection only, never the owner's arrays or snapshot.
			parent=parent.duplicate()
			if not NpcPages.packed(parent): NpcPages.roll(parent,path[1])
			if NpcPages.packed(parent):
				archive=parent[NpcPages.FIELD]
				parent.erase(NpcPages.FIELD)
				rows=parent[path[1]]
		var table: Array=[]
		var indexed: bool=next!=null and path[0]=="development" and rows.size()>=32 and rows.size()<=4096
		if indexed: table=next.prepare(rows,prior)
		if table.is_empty(): table=_table(rows)
		if indexed: next.remember(rows,table,prior)
		if not archive.is_empty():
			# Older readers require an Array of keys and reject this tag.
			# The writer only supplies prior/next for the current numbered slot
			# of a verified checkpoint. A changed owner or any changed bytes
			# invalidate that entry; the literal and uncached paths are intact.
			if next!=null and next.page_cache==null and person.get("id") is String and person.id.begins_with("npc_"):
				next.page_cache=NpcPages.WireCache.new()
				next.page_cache.owner=person.id
			var before: NpcPages.WireCache=prior.page_cache if prior!=null else null
			if before!=null and before.owner!=person.get("id"): before=null
			var after: NpcPages.WireCache=next.page_cache if next!=null else null
			table=[NpcPages.TAG,NpcPages.wire_pages(archive,path[0]=="development",before,after),[rows] if table.is_empty() else table]
		if table.is_empty(): continue
		if path[0]!="":
			parent=parent.duplicate()
			base[path[0]]=parent
		parent.erase(path[1])
		tables[path[1] if path[0]=="" else path[0]+"."+path[1]]=table
	# Repeated relationship keys can cost more than the values themselves.
	# Use the existing dense codec only for uniform, string-keyed records.
	var life: Variant=base.get("career_life")
	if life is Dictionary and life.get("social_bonds") is Dictionary and life.social_bonds.size()>=16:
		var bonds: Dictionary=life.social_bonds
		var ids:=bonds.keys()
		if ids.all(func(id):return id is String):
			ids.sort()
			var records: Array=[]
			for id in ids: records.append(bonds[id])
			var dense:=_table(records,false)
			if dense.size()==3 and dense[1]==null:
				base["career_life"]=life.duplicate()
				base.career_life.erase("social_bonds")
				tables[BONDS]=[ids,dense]
	return [base,tables]

static func _restore_player(base: Dictionary,tables: Dictionary,materialize: bool=true,seal: bool=false,pool: ReputationPool=null) -> bool:
	var remaining:=tables.size()
	if tables.has(BONDS):
		var life: Variant=base.get("career_life")
		var packed: Variant=tables[BONDS]
		if not life is Dictionary or life.has("social_bonds") or not packed is Array or packed.size()!=2: return false
		if not packed[0] is Array or not packed[1] is Array or packed[1].size()!=3 or packed[1][1]!=null: return false
		var ids: Array=packed[0]
		var records: Array=[]
		if not _decode_rows(packed[1],records,materialize) or ids.size()!=packed[1][2][0].size(): return false
		var bonds: Dictionary={}
		for i in ids.size():
			if not ids[i] is String or (i>0 and ids[i]<=ids[i-1]): return false
			if materialize: bonds[ids[i]]=records[i]
		if materialize:
			life["social_bonds"]=bonds
			tables.erase(BONDS)
		remaining-=1
	for path in DIARIES:
		var k: String=path[1] if path[0]=="" else path[0]+"."+path[1]
		if not tables.has(k): continue
		var parent: Variant=base if path[0]=="" else base.get(path[0])
		if not parent is Dictionary or parent.has(path[1]) or not tables[k] is Array: return false
		var rows: Array=[]
		var pages: Array=[]
		var table: Array=tables[k]
		var diary: bool=path[0] in NpcPages.DIARIES
		if table.size()==3 and table[0] is String and table[0]==NpcPages.TAG:
			if not diary or parent.has(NpcPages.FIELD) or not table[2] is Array: return false
			pages=NpcPages.read_pages(table[1],path[0]=="development")
			if pages.is_empty(): return false
			table=table[2]
		if not pages.is_empty() and table.size()==1:
			if not table[0] is Array: return false
			rows=table[0]
		elif not _decode_rows(table,rows,materialize,seal and diary,pool if k=="community_reputation_history" else null): return false
		if materialize:
			parent[path[1]]=rows
			if not pages.is_empty():
				parent[NpcPages.FIELD]=pages
				if not seal: NpcPages.expand(parent,path[1])
			tables.erase(k)
		remaining-=1
	return remaining==0

# An identity-only reader still rejects malformed NPC rows. Validate the
# parsed wire arrays without cloning or modifying their original cells.
static func validate_players(rows: Variant) -> bool:
	if not rows is Array: return false
	for wire: Variant in rows:
		if not wire is Array or wire.size() not in [1,2]: return false
		if wire.size()==2:
			if not wire[0] is Dictionary or not wire[1] is Dictionary or not _restore_player(wire[0],wire[1],false): return false
	return true

# A day points at an event only when its full contents match. In particular
# a historical sample without an event field is NOT the same observation.
# Common samples use tuples; every other shape is stored literally.
const FULL := ["day","event","headshots","kills","map","rating","rating_model_version","role"]
const SHORT := ["day","event","map","rating","rating_model_version","role"]
const REPLY := ["day","event","kind"]
const SCHEMAS := [
	FULL,SHORT,REPLY,
	["day","headshots","kills","map","rating","rating_model_version","role"],
	["day","map","rating","rating_model_version","role"]
]

static func _sample(row: Variant) -> Array:
	if not row is Dictionary: return [row]
	# Each known schema has a different width. Keep the existing wire tags
	# and full key check, even for an imported row with the same field count.
	match row.size():
		8:
			if row.has_all(FULL): return [0,row.day,row.event,row.headshots,row.kills,row.map,row.rating,row.rating_model_version,row.role]
		6:
			if row.has_all(SHORT): return [1,row.day,row.event,row.map,row.rating,row.rating_model_version,row.role]
		3:
			if row.has_all(REPLY): return [2,row.day,row.event,row.kind]
		7:
			if row.has_all(SCHEMAS[3]): return [3,row.day,row.headshots,row.kills,row.map,row.rating,row.rating_model_version,row.role]
		5:
			if row.has_all(SCHEMAS[4]): return [4,row.day,row.map,row.rating,row.rating_model_version,row.role]
	return [row]

# The usual single encounter repeats the event ID three times and the date
# three times. Elide only exact projections; divergent or unknown rows use
# the original literal representation below.
static func _event_tuple(row: Array) -> bool:
	if row.size()<4 or not (row[0] is int or row[0] is float): return false
	var kind:=int(row[0])
	if kind<0 or kind>2 or row[0]!=kind or row.size()!=SCHEMAS[kind].size()+1: return false
	return NpcPages._day(row[1]) and row[2] is String and not row[2].is_empty()

static func _memory(value: Variant) -> Array:
	if not value is Dictionary or value.size()!=3 or not value.has("last_day") or not value.get("days") is Dictionary or not value.get("events") is Dictionary: return [value]
	var events: Dictionary=value.events
	if events.size()==1 and value.days.size()==1:
		var id: Variant=events.keys()[0]
		var row: Variant=events[id]
		if id is String and row is Dictionary and row.get("event")==id and NpcPages._day(row.get("day")) and NpcPages._day(value.last_day) and value.last_day==row.day:
			var by_day: Variant=value.days.get(String.num_int64(int(row.day)))
			if by_day is Dictionary and (is_same(by_day,row) or by_day==row):
				var single:=_sample(row)
				if _event_tuple(single): return single
	if events.size()>=2 and events.size()<=64:
		var packed:=_indexed_memory(value)
		if not packed.is_empty(): return packed
	var history: Dictionary={}
	var days: Dictionary={}
	for id in events: history[id]=_sample(events[id])
	for date in value.days:
		var row: Variant=value.days[date]
		var event: Variant=row.get("event") if row is Dictionary else null
		if event is String and not event.is_empty() and events.has(event) and (is_same(events[event],row) or events[event]==row):
			days[date]=event
		else:
			days[date]=_sample(row)
	return [value.last_day,history,days]

# Multiple events can share a date. Keep the exact choice of day record
# as an index, not a "latest" heuristic. Sort both maps just as JSON would.
static func _indexed_memory(value: Dictionary) -> Array:
	var events: Dictionary=value.events
	var ids:=events.keys()
	var dates: Array=value.days.keys()
	if dates.size()>ids.size(): return []
	for id in ids:
		if not id is String: return []
	for date in dates:
		if not date is String: return []
	ids.sort()
	dates.sort()
	var records: Array=[]
	for id in ids:
		var sample:=_sample(events[id])
		# _sample owns the tag and width here. Imported tuples still pass
		# the complete _event_tuple check on read.
		if sample.size()==1 or sample[0]>2 or not NpcPages._day(sample[1]): return []
		if not sample[2] is String or sample[2]!=id or id.is_empty(): return []
		records.append(sample)
	var refs: Array=[]
	for date in dates:
		var row: Variant=value.days[date]
		if not row is Dictionary or not row.get("event") is String: return []
		var i:=ids.find(row.event)
		if i<0 or date!=String.num_int64(int(records[i][1])): return []
		var original: Dictionary=events[row.event]
		if not is_same(original,row) and original!=row: return []
		refs.append(i)
	return [value.last_day,records,refs]

static func _read_indexed(entry: Array,materialize: bool) -> Dictionary:
	var records: Array=entry[1]
	if records.size()<2 or records.size()>64 or not entry[2] is Array or entry[2].size()>records.size(): return {}
	var events: Dictionary={}
	var days: Dictionary={}
	var previous:=""
	for sample in records:
		if not sample is Array or not _event_tuple(sample) or sample[2]<=previous: return {}
		previous=sample[2]
		if materialize: events[previous]=_event_record(sample)
	previous=""
	for i in entry[2]:
		if not (i is int or i is float) or i<0 or i>=records.size() or i!=floorf(i): return {}
		var sample: Array=records[int(i)]
		var date:=String.num_int64(int(sample[1]))
		if date<=previous: return {}
		previous=date
		if materialize: days[date]=events[sample[2]]
	return {"last_day":entry[0],"events":events,"days":days}

# Called only after validating the event wire for this entry. On the
# identity-only path it has not been expanded into a Dictionary yet.
static func _matches_event_wire(wire: Array,id: String) -> bool:
	if wire.size()==1:
		var event: Variant=wire[0]
		return event is Dictionary and event.get("event")==id
	var fields: Array=SCHEMAS[int(wire[0])]
	var event_field:=fields.find("event")
	return event_field>=0 and wire[event_field+1]==id

# Keep the original key order, including for non-JSON metadata tests.
static func _event_record(s: Array) -> Dictionary:
	match int(s[0]):
		0: return {"day":s[1],"event":s[2],"headshots":s[3],"kills":s[4],"map":s[5],"rating":s[6],"rating_model_version":s[7],"role":s[8]}
		1: return {"day":s[1],"event":s[2],"map":s[3],"rating":s[4],"rating_model_version":s[5],"role":s[6]}
		2: return {"day":s[1],"event":s[2],"kind":s[3]}
	var keys: Array=SCHEMAS[int(s[0])]
	var record: Dictionary={}
	for i in keys.size(): record[keys[i]]=s[i+1]
	return record

static func _expand_samples(rows: Dictionary,events: Variant=null,materialize: bool=true) -> bool:
	for id in rows:
		var sample: Variant=rows[id]
		if sample is String and events is Dictionary:
			if not events.has(sample): return false
			var source: Variant=events[sample]
			if materialize:
				if not source is Dictionary or source.get("event")!=sample: return false
				rows[id]=source
			elif not _matches_event_wire(source,sample): return false
			continue
		if not sample is Array or sample.is_empty(): return false
		if sample.size()==1:
			if materialize: rows[id]=sample[0]
			continue
		var index: Variant=sample[0]
		if typeof(index) not in [TYPE_INT,TYPE_FLOAT] or index<0 or index>=SCHEMAS.size() or index!=floorf(index): return false
		var keys: Array=SCHEMAS[int(index)]
		if sample.size()!=keys.size()+1: return false
		if materialize: rows[id]=_event_record(sample)
	return true

static func _observer(local: Dictionary) -> Array:
	var base:=local.duplicate()
	var tables: Dictionary={}
	for branch in LEDGERS:
		var ledger: Variant=local.get(branch)
		if not ledger is Dictionary: continue
		var table: Dictionary={}
		base.erase(branch)
		if branch==Encounters.BRANCH and ledger.size()>=32 and ledger.keys().all(func(k): return k is String):
			tables[branch]=Encounters.encode(ledger,table,_memory)
		else:
			for uid in ledger: table[uid]=_memory(Encounters.expand(ledger[uid]))
			tables[branch]=table
	return [base,tables]

static func _restore_observer(base: Dictionary,tables: Dictionary,materialize: bool=true,link: bool=false,lazy: bool=false,shared_ids: Dictionary={}) -> bool:
	for branch in tables:
		var ledger: Variant=tables[branch]
		if branch not in LEDGERS or base.has(branch): return false
		var packed: Variant=null
		if branch==Encounters.BRANCH and ledger is Array:
			packed=Encounters.decode(ledger,materialize,lazy,shared_ids)
			if not packed is Dictionary: return false
			ledger=ledger[3]
		if not ledger is Dictionary: return false
		for uid in ledger:
			var entry: Variant=ledger[uid]
			if not entry is Array: return false
			if entry.size()==1:
				if materialize:
					ledger[uid]=entry[0]
					if link: Derived.relink_memory(entry[0])
				continue
			if entry.size()!=3:
				if not _event_tuple(entry): return false
				if materialize:
					var item:=_event_record(entry)
					ledger[uid]={"last_day":item.day,"events":{item.event:item},"days":{String.num_int64(int(item.day)):item}}
				continue
			if entry[1] is Array:
				var unpacked:=_read_indexed(entry,materialize)
				if unpacked.is_empty(): return false
				if materialize: ledger[uid]=unpacked
				continue
			if not entry[1] is Dictionary or not entry[2] is Dictionary: return false
			if not _expand_samples(entry[1],null,materialize) or not _expand_samples(entry[2],entry[1],materialize): return false
			if materialize:
				ledger[uid]={"last_day":entry[0],"events":entry[1],"days":entry[2]}
				if link: Derived.relink_memory(ledger[uid])
		if materialize:
			if packed is Dictionary:
				packed.merge(ledger)
				packed.sort()
				ledger=packed
			base[branch]=ledger
	return true

# The metadata reader still checks every observer event and day reference on
# the parsed JSON wire. It has no reason to construct the decoded memories.
static func validate_observers(rows: Variant) -> bool:
	if not rows is Dictionary: return false
	for id in rows:
		var wire: Variant=rows[id]
		if not wire is Array or wire.size() not in [1,2]: return false
		if wire.size()==2:
			if not wire[0] is Dictionary or not wire[1] is Dictionary or not _restore_observer(wire[0],wire[1],false): return false
	return true

static func encode(key: String,row: Variant,prior: GrowthIndex=null,next: GrowthIndex=null) -> String:
	if key not in FIELDS: return JSON.stringify(row,"",true,true)
	var wire: Array=[row]
	if row is Dictionary: wire=_player(row,prior,next) if key==PLAYERS else _observer(row)
	return JSON.stringify(wire,"",true,true)

# JSON parsing allocated disjoint wire rows. Keep public restore() serial
# for arbitrary caller-owned arrays which may contain aliased dictionaries.
class RestoreBatch:
	var rows: Array
	var ok:=false

static func restore_parsed(rows: Variant,seal: bool) -> bool:
	if not rows is Array: return false
	if rows.size()<24 or OS.has_feature("web") or OS.get_processor_count()<4 or WorkerThreadPool.get_caller_task_id()!=-1:
		return restore(PLAYERS,rows,seal)
	var jobs: Array[RestoreBatch]=[]
	var stride:=ceili(float(rows.size())/4.0)
	for start in range(0,rows.size(),stride):
		var job:=RestoreBatch.new()
		job.rows=rows.slice(start,start+stride)
		jobs.append(job)
	var execute:=func(i: int): jobs[i].ok=restore(PLAYERS,jobs[i].rows,seal)
	var group:=WorkerThreadPool.add_group_task(execute,jobs.size(),mini(4,jobs.size()),false,"Decode roster")
	if group<0: return restore(PLAYERS,rows,seal)
	WorkerThreadPool.wait_for_group_task_completion(group)
	var index:=0
	for job in jobs:
		if not job.ok: return false
		for profile in job.rows:
			rows[index]=profile
			index+=1
	return index==rows.size()

static func restore(key: String,rows: Variant,seal: bool=false,link: bool=false) -> bool:
	var players:=key==PLAYERS
	if (players and not rows is Array) or (not players and not rows is Dictionary): return false
	var shared_ids: Dictionary={}
	var pool:=ReputationPool.new() if players and seal and rows.size()>1 else null
	for i in (range(rows.size()) if players else rows.keys()):
		var wire: Variant=rows[i]
		if not wire is Array or wire.size() not in [1,2]: return false
		# Compact single and indexed memories already share their exact
		# event rows. Link the literal base before installing those tables.
		if link and not players and wire[0] is Dictionary: Derived.relink_observer(wire[0])
		if wire.size()==2:
			if not wire[0] is Dictionary or not wire[1] is Dictionary: return false
			if players:
				if not _restore_player(wire[0],wire[1],true,seal,pool): return false
			elif not _restore_observer(wire[0],wire[1],true,link,seal and link,shared_ids): return false
		rows[i]=wire[0]
	return true
