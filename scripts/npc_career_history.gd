extends RefCounted

# Compact identity-local ledger. Weekly samples never evict earlier years.
# The recent match window remains unchanged; only career records are retained.
const BEST_LIMIT := 10
const VERSION := 2
# One immutable prehistory archive is indexed lazily, then reused by every profile.
static var _indexed_maps: Array = []
static var _prehistory_index: Dictionary = {}
static var _indexed_count := -1
# Hard caps on auxiliary coordinates, not on the retained career history.
const INDEX_MAX_ROWS:=262144
const INDEX_MAX_IDENTITIES:=8192
static var _indexed_rows:=0
static var _index_complete:=true

static func _packed_samples(raw: Variant) -> PackedInt32Array:
	if raw is PackedInt32Array:
		return raw
	var packed := PackedInt32Array()
	if not raw is Array:
		return packed
	# Current saves use a flat numeric stream of complete triples. Convert it
	# with the same constructor once, without temporary arrays per sample.
	# Legacy rows, partial tails and bad entries retain the original filtering.
	if raw.size()>=6 and raw.size()%3==0 and not raw[0] is Array:
		var numeric := true
		for value in raw:
			if not (value is int or value is float):
				numeric = false
				break
		if numeric:
			return PackedInt32Array(raw)
	if not raw.is_empty() and raw[0] is Array:
		for row in raw:
			if row is Array and row.size()==3 and (row[0] is int or row[0] is float) and (row[1] is int or row[1] is float) and (row[2] is int or row[2] is float):
				packed.append_array(PackedInt32Array(row))
	else:
		for i in range(0,raw.size()-2,3):
			if (raw[i] is int or raw[i] is float) and (raw[i+1] is int or raw[i+1] is float) and (raw[i+2] is int or raw[i+2] is float):
				packed.append_array(PackedInt32Array([raw[i],raw[i+1],raw[i+2]]))
	return packed

static func pack_existing(p: Dictionary) -> void:
	var h: Variant = p.get("career_chronicle")
	if h is Dictionary and h.get("version",0) in [1,VERSION]:
		h["version"] = VERSION
		if not h.get("samples") is PackedInt32Array:
			h["samples"] = _packed_samples(h.get("samples",[]))

static func state(p: Dictionary, day: int) -> Dictionary:
	pack_existing(p)
	var h: Dictionary = p.get("career_chronicle",{}) if p.get("career_chronicle",{}) is Dictionary else {}
	if h.get("version",0)!=VERSION:
		h = {"version":VERSION,"since":day,"samples":[],"teams":[],"best":[],"phases":[],"wages":0,"paid_day":-1,"prizes":0,"prize_events":{}}
		p["career_chronicle"] = h
	if not h.get("samples") is PackedInt32Array:
		h["samples"] = _packed_samples(h.get("samples",[]))
	for key in ["teams","best","phases"]:
		if not h.get(key) is Array: h[key] = []
	for key in ["since","wages","paid_day","prizes"]:
		if not (h.get(key) is int or h.get(key) is float) or not is_finite(float(h[key])):
			h[key] = day if key=="since" else (-1 if key=="paid_day" else 0)
	if not h.get("prize_events") is Dictionary: h["prize_events"]={}
	return h

static func team(p: Dictionary, day: int, tag: String) -> void:
	_team(state(p,day),day,tag)

static func _team(h: Dictionary, day: int, tag: String) -> void:
	var rows: Array = h["teams"]
	if not rows.is_empty() and rows[-1] is Array and rows[-1].size()==2:
		if int(rows[-1][0])>day or str(rows[-1][1])==tag: return
	rows.append([day,tag])

static func sample(p: Dictionary, day: int, force: bool = false) -> void:
	_sample(state(p,day),p,day,force)

static func _sample(h: Dictionary, p: Dictionary, day: int, force: bool) -> void:
	var rows: PackedInt32Array = h["samples"]
	var same_day := false
	if rows.size()>=3:
		var previous := rows[-3]
		if day<previous: return
		same_day = day==previous
		if not same_day and not force and day-previous<7: return
	# The sampling cadence is unchanged. Read/round values only when recording
	# or updating a real sample; the other six days need no numeric conversion.
	var elo := int(p.get("elo",650))
	var skill := roundi(float(p.get("skill",0.0))*10.0)
	if same_day:
		rows[-2]=elo
		rows[-1]=skill
		return
	rows.append(day)
	rows.append(elo)
	rows.append(skill)

static func observe(p: Dictionary, day: int, force: bool = false) -> void:
	var life: Dictionary = p.get("career_life",{})
	var tag := str(life.get("club",""))
	if tag.is_empty() and not str(life.get("mix","")).is_empty():
		tag = "MIX:"+str(life["mix"])
	# Both operations use the same normalized identity-local ledger. No
	# samples or historical records are removed or approximated.
	var h := state(p,day)
	_team(h,day,tag)
	_sample(h,p,day,force)

static func salary(p: Dictionary, day: int, amount: int) -> void:
	var h := state(p,day)
	if amount<=0 or day<=int(h["paid_day"]): return
	h["wages"] = int(h["wages"])+amount
	h["paid_day"] = day

static func phase(p: Dictionary,day: int,value: String) -> void:
	var h := state(p,day)
	var rows: Array = h["phases"]
	if not rows.is_empty() and rows[-1] is Array and rows[-1].size()==2:
		if int(rows[-1][0])>day or str(rows[-1][1])==value: return
	rows.append([day,value])

static func prize(p: Dictionary,day: int,event_id: String,amount: int) -> bool:
	var h := state(p,day)
	if amount<=0 or h["prize_events"].has(event_id): return false
	h["prize_events"][event_id]=true
	h["prizes"]=int(h["prizes"])+amount
	return true

static func _rank(a: Dictionary,b: Dictionary) -> bool:
	if not is_equal_approx(float(a["rating"]),float(b["rating"])):
		return float(a["rating"])>float(b["rating"])
	if int(a["kills"])!=int(b["kills"]): return int(a["kills"])>int(b["kills"])
	return int(a["day"])>int(b["day"])

static func _record(row: Dictionary, day: int, source: String) -> Dictionary:
	if not (row.get("rating") is float or row.get("rating") is int) or not is_finite(float(row["rating"])) or float(row["rating"])<0.0:
		return {}
	var record: Dictionary={"day":day,"source":source,"map":str(row.get("map","")),"score":str(row.get("score","")),"rating":float(row["rating"]),"kills":int(row.get("kills",0)),"deaths":int(row.get("deaths",0)),"assists":int(row.get("assists",0))}
	var started: Variant=row.get("started_at",-1)
	if (started is int or started is float) and is_finite(float(started)) and floorf(float(started))==float(started) and float(started)>=0.0 and float(started)<1000000000.0: record["started_at"]=int(started)
	return record

static func _insert(rows: Array, entry: Dictionary) -> void:
	if entry.is_empty(): return
	for i in range(rows.size()-1,-1,-1):
		if not rows[i] is Dictionary or not rows[i].has("rating") or not rows[i].has("kills") or not rows[i].has("day"): rows.remove_at(i)
	if rows.size()>=BEST_LIMIT and not _rank(entry,rows[-1]): return
	rows.append(entry)
	rows.sort_custom(_rank)
	if rows.size()>BEST_LIMIT: rows.resize(BEST_LIMIT)

static func match_result(p: Dictionary, row: Dictionary, day: int, source: String) -> void:
	var h := state(p,day)
	_insert(h["best"],_record(row,day,source))

# Store only integer coordinates into immutable history. The actual rows
# stay in the original archive; a selected profile materializes its own
# history, never copies all match reports or invents missing scoreboards.
static func _history_rows(game: Dictionary) -> Array:
	var rows: Variant=game.get("rows",game.get("scoreboard",[]))
	return rows if rows is Array else []

static func _index_prehistory(maps: Array) -> void:
	if is_same(_indexed_maps,maps) and _indexed_count==maps.size() and maps.is_read_only(): return
	clear_index()
	_indexed_maps=maps
	_indexed_count=maps.size()
	if maps.size()>INDEX_MAX_ROWS:
		_index_complete=false
		return
	for game_index in range(maps.size()):
		var game: Variant=maps[game_index]
		if not game is Dictionary: continue
		var rows:=_history_rows(game)
		for row_index in range(rows.size()):
			var row: Variant=rows[row_index]
			if not row is Dictionary: continue
			var id:=str(row.get("id",""))
			if id.is_empty(): continue
			if _indexed_rows>=INDEX_MAX_ROWS or (not _prehistory_index.has(id) and _prehistory_index.size()>=INDEX_MAX_IDENTITIES):
				_prehistory_index.clear()
				_indexed_rows=0
				_index_complete=false
				return
			var offsets: PackedInt32Array=_prehistory_index.get(id,PackedInt32Array())
			# Remove the previous reference before extending a packed buffer.
			_prehistory_index.erase(id)
			offsets.append(game_index)
			offsets.append(row_index)
			_prehistory_index[id]=offsets
			_indexed_rows+=1

static func cache_metrics() -> Dictionary:
	return {"rows":_indexed_rows,"identities":_prehistory_index.size(),"packed_bytes":_indexed_rows*8,"limit_rows":INDEX_MAX_ROWS,"complete":_index_complete}

static func clear_index() -> void:
	_indexed_maps=[]
	_indexed_count=-1
	_prehistory_index.clear()
	_indexed_rows=0
	_index_complete=true

static func _collect_pre_row(row: Dictionary,game: Dictionary,pre: Dictionary,best: Array) -> void:
	var d:=int(row.get("day",game.get("day",0)))
	if row.has("elo_before") and row.has("elo_after"):
		if not pre.has(d-1): pre[d-1]=int(row["elo_before"])
		pre[d]=int(row["elo_after"])
	var detail:=row.duplicate()
	if not detail.has("map"): detail["map"]=game.get("map","")
	if not detail.has("score") and game.has_all(["our_score","enemy_score"]):
		var side: Variant=row.get("team")
		if side==0: detail["score"]="%d:%d"%[game["our_score"],game["enemy_score"]]
		elif side==1: detail["score"]="%d:%d"%[game["enemy_score"],game["our_score"]]
	if not detail.has("started_at") and game.has("started_at"): detail["started_at"]=game["started_at"]
	_insert(best,_record(detail,d,"FACEIT"))

# Historical ELO can be reconstructed from real archived prehistory rows.
# No OVR, salary, club membership or match statistics are guessed for missing years.
static func report(c: Dictionary,p: Dictionary) -> Dictionary:
	var day := int(p.get("retired_day",c.get("day",1)))
	var id := str(p.get("id",""))
	var h: Dictionary = p.get("career_chronicle",{}) if p.get("career_chronicle",{}) is Dictionary else {}
	var points: Array = []
	var maps: Array = c.get("world_prehistory",{}).get("maps",[])
	_index_prehistory(maps)
	var pre := {}
	var best: Array = []
	if _index_complete:
		var offsets: PackedInt32Array=_prehistory_index.get(id,PackedInt32Array())
		for offset in range(0,offsets.size(),2):
			var game: Dictionary=maps[offsets[offset]]
			_collect_pre_row(_history_rows(game)[offsets[offset+1]],game,pre,best)
	else:
		# Exact fallback for oversized archives. No history is discarded.
		for game in maps:
			if not game is Dictionary: continue
			for row in _history_rows(game):
				if row is Dictionary and str(row.get("id",""))==id:
					_collect_pre_row(row,game,pre,best)
	var keys := pre.keys()
	keys.sort()
	for d in keys: points.append([int(d),int(pre[d]),-1])
	var samples := _packed_samples(h.get("samples",[]))
	for i in range(0,samples.size()-2,3):
		points.append([samples[i],samples[i+1],samples[i+2]])
	var live := [day,int(p.get("elo",0)),roundi(float(p.get("skill",0.0))*10.0)]
	if not points.is_empty() and int(points[-1][0])==day: points[-1]=live
	else: points.append(live)
	for row in h.get("best",[]):
		if row is Dictionary: _insert(best,_record(row,int(row.get("day",day)),str(row.get("source","FACEIT"))))
	# Existing saves keep their actual last matches even before this patch.
	for row in p.get("history",[]):
		if not row is Dictionary or row.has("prehistory_id"): continue
		if h.has("since") and row.has("day") and int(row["day"])>=int(h["since"]): continue
		_insert(best,_record(row,int(row.get("day",-999999)),"FACEIT"))
	var teams: Array = []
	# Recover still-retained, structured market events without estimating missing dates.
	var market_news: Array = c.get("club_market",{}).get("news",[])
	for i in range(market_news.size()-1,-1,-1):
		var event = market_news[i]
		if not event is Dictionary or str(event.get("id",""))!=id or not str(event.get("kind","")) in ["SIGN","RELEASE","TRANSFER","RETIREMENT"]: continue
		var event_day := int(event.get("day",day))
		if not event.has("day") or event_day>=int(h.get("since",day)): continue
		var destination := str(event.get("to",""))
		if destination=="FREE": destination=""
		if teams.is_empty() or str(teams[-1][1])!=destination: teams.append([event_day,destination])
	for row in h.get("teams",[]):
		if row is Array and row.size()==2 and (teams.is_empty() or str(teams[-1][1])!=str(row[1])): teams.append(row.duplicate())
	var current := str(p.get("career_life",{}).get("club",""))
	if current.is_empty() and not str(p.get("career_life",{}).get("mix","")).is_empty():
		current = "MIX:"+str(p["career_life"]["mix"])
	if teams.is_empty() or str(teams[-1][1])!=current: teams.append([day,current])
	return {"samples":points,"teams":teams,"best":best,"phases":h.get("phases",[]),"wages":int(h.get("wages",0)),"prizes":int(h.get("prizes",0)),"since":int(h.get("since",day)),"day":day}
