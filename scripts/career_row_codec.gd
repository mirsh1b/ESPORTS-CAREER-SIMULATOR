extends RefCounted
# NRZ3 changes only these two tables. Each row has its own schema, so no
# row depends on a previous checkpoint, an NPC ID or another observer.
const PLAYERS := "faceit_players"
const KNOWLEDGE := "identity_knowledge_v1"
const FIELDS := [PLAYERS, KNOWLEDGE]
const DIARIES := [
	["condition","history"], ["development","history_v1"],
	["adaptive_training","matches"], ["adaptive_training","recent_matches"],
	["","community_reputation_history"], ["","history"], ["","dm_coach_matches"]
]
const LEDGERS := ["_ranked_familiar_baseline","_ranked_reply_baseline"]

# Column names appear once. Keep unusual/new schemas intact, including
# nonuniform records and keys the current game doesn't know about.
static func _table(rows: Array) -> Array:
	if rows.size()<6 or not rows[0] is Dictionary: return []
	var keys: Array=rows[0].keys()
	if keys.is_empty() or not keys.all(func(k): return k is String): return []
	# Growth diaries dominate mature profiles. Encode directly from their
	# dictionaries instead of retaining a second rows × fields matrix.
	# Each column still begins at zero and stores every change in full.
	if keys.has("attributes") and keys.has("maps") and keys.has("day"):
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
			for j in keys.size(): columns[j][i]=row[keys[j]]
		return [keys,null,columns]
	var vectors: Array=[]
	for row in rows:
		if not row is Dictionary or row.size()!=keys.size(): return []
		if row.keys()==keys:
			vectors.append(row.values())
		else:
			if not row.has_all(keys): return []
			var ordered: Array=[]
			for key in keys: ordered.append(row[key])
			vectors.append(ordered)
	return [keys,vectors]

# Read-only checkpoint validation uses the exact same table checks, but
# deliberately does not materialize profile history the caller will discard.
# Full restore still creates independent mutable rows and repeated cells.
static func _decode_rows(table: Array, rows: Array, materialize: bool) -> bool:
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
		if materialize:
			for i in count: rows.append(row.duplicate())
		for j in keys.size():
			var column: Variant=columns[j]
			if not column is Array or column.size()!=count: return false
			if materialize:
				for i in count: rows[i][keys[j]]=column[i]
		return true
	if not keys.has("day"): return false
	var days: Variant=columns[keys.find("day")]
	if not days is Array or typeof(table[1]) not in [TYPE_INT,TYPE_FLOAT] or table[1]<1 or table[1]>days.size() or table[1]!=floorf(table[1]): return false
	var count:=int(table[1])
	if materialize:
		for i in count: rows.append(row.duplicate())
	for j in keys.size():
		var changes: Variant=columns[j]
		if not changes is Array or changes.is_empty() or changes.size()%2!=0: return false
		var end:=count
		for i in range(changes.size()-2,-1,-2):
			var start: Variant=changes[i]
			if typeof(start) not in [TYPE_INT,TYPE_FLOAT] or start!=floorf(start) or start<0 or start>=end: return false
			if materialize:
				var cell: Variant=changes[i+1]
				for r in range(int(start),end):
					# Snapshots must stay independently editable after loading.
					rows[r][keys[j]]=cell.duplicate(true) if r!=int(start) and (cell is Array or cell is Dictionary) else cell
			end=int(start)
		if end!=0: return false
	return true

static func _player(person: Dictionary) -> Array:
	var base:=person.duplicate()
	var tables: Dictionary={}
	for path in DIARIES:
		var parent: Variant=base if path[0]=="" else base.get(path[0])
		if not parent is Dictionary: continue
		var rows: Variant=parent.get(path[1])
		if not rows is Array: continue
		var table:=_table(rows)
		if table.is_empty(): continue
		if path[0]!="":
			parent=parent.duplicate()
			base[path[0]]=parent
		parent.erase(path[1])
		tables[path[1] if path[0]=="" else path[0]+"."+path[1]]=table
	return [base,tables]

static func _restore_player(base: Dictionary,tables: Dictionary,materialize: bool=true) -> bool:
	var remaining:=tables.size()
	for path in DIARIES:
		var k: String=path[1] if path[0]=="" else path[0]+"."+path[1]
		if not tables.has(k): continue
		var parent: Variant=base if path[0]=="" else base.get(path[0])
		if not parent is Dictionary or parent.has(path[1]) or not tables[k] is Array: return false
		var rows: Array=[]
		if not _decode_rows(tables[k],rows,materialize): return false
		if materialize:
			parent[path[1]]=rows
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
	if row is Dictionary:
		for i in SCHEMAS.size():
			var keys: Array=SCHEMAS[i]
			if row.size()!=keys.size() or not row.has_all(keys): continue
			var sample: Array=[i]
			for k in keys: sample.append(row[k])
			return sample
	return [row]

static func _memory(value: Variant) -> Array:
	if not value is Dictionary or value.size()!=3 or not value.has("last_day") or not value.get("days") is Dictionary or not value.get("events") is Dictionary: return [value]
	var events: Dictionary=value.events
	var history: Dictionary={}
	var days: Dictionary={}
	for id in events: history[id]=_sample(events[id])
	for date in value.days:
		var row: Variant=value.days[date]
		var event: Variant=row.get("event") if row is Dictionary else null
		if event is String and not event.is_empty() and events.has(event) and events[event]==row:
			days[date]=event
		else:
			days[date]=_sample(row)
	return [value.last_day,history,days]

# Called only after validating the event wire for this entry. On the
# identity-only path it has not been expanded into a Dictionary yet.
static func _matches_event_wire(wire: Array,id: String) -> bool:
	if wire.size()==1:
		var event: Variant=wire[0]
		return event is Dictionary and event.get("event")==id
	var fields: Array=SCHEMAS[int(wire[0])]
	var event_field:=fields.find("event")
	return event_field>=0 and wire[event_field+1]==id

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
		if materialize:
			var record: Dictionary={}
			for i in keys.size(): record[keys[i]]=sample[i+1]
			rows[id]=record
	return true

static func _observer(local: Dictionary) -> Array:
	var base:=local.duplicate()
	var tables: Dictionary={}
	for branch in LEDGERS:
		var ledger: Variant=local.get(branch)
		if not ledger is Dictionary: continue
		var table: Dictionary={}
		for uid in ledger: table[uid]=_memory(ledger[uid])
		base.erase(branch)
		tables[branch]=table
	return [base,tables]

static func _restore_observer(base: Dictionary,tables: Dictionary,materialize: bool=true) -> bool:
	for branch in tables:
		var ledger: Variant=tables[branch]
		if branch not in LEDGERS or base.has(branch) or not ledger is Dictionary: return false
		for uid in ledger:
			var entry: Variant=ledger[uid]
			if not entry is Array: return false
			if entry.size()==1:
				if materialize: ledger[uid]=entry[0]
				continue
			if entry.size()!=3 or not entry[1] is Dictionary or not entry[2] is Dictionary: return false
			if not _expand_samples(entry[1],null,materialize) or not _expand_samples(entry[2],entry[1],materialize): return false
			if materialize: ledger[uid]={"last_day":entry[0],"events":entry[1],"days":entry[2]}
		if materialize: base[branch]=ledger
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

static func encode(key: String,row: Variant) -> String:
	if key not in FIELDS: return JSON.stringify(row,"",true,true)
	var wire: Array=[row]
	if row is Dictionary: wire=_player(row) if key==PLAYERS else _observer(row)
	return JSON.stringify(wire,"",true,true)

static func restore(key: String,rows: Variant) -> bool:
	var players:=key==PLAYERS
	if (players and not rows is Array) or (not players and not rows is Dictionary): return false
	for i in (range(rows.size()) if players else rows.keys()):
		var wire: Variant=rows[i]
		if not wire is Array or wire.size() not in [1,2]: return false
		if wire.size()==2:
			if not wire[0] is Dictionary or not wire[1] is Dictionary: return false
			if players:
				if not _restore_player(wire[0],wire[1]): return false
			elif not _restore_observer(wire[0],wire[1]): return false
		rows[i]=wire[0]
	return true
