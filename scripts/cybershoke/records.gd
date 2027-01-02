extends "res://scripts/cybershoke/common.gd"

static func state(c: Dictionary) -> Dictionary:
	var raw: Variant = c.get("cybershoke")
	var s: Dictionary = raw if raw is Dictionary else {}
	Schema.fill_template(s,_STATE_TEMPLATE)
	if not s["servers"] is Array or s["servers"].size()!=MAPS.size():
		s["servers"] = [empty_server(),empty_server(),empty_server()]
		s["bucket"] = -1
		s["ids"] = {}
	# Guard legacy and partially written saves before any state is consumed.
	for key in _STATE_DICTIONARIES:
		if not s[key] is Dictionary:
			s[key] = {}
	s["opponent_analysis_monthly_since"] = maxi(0,int(s.get("opponent_analysis_monthly_since",0)))
	if not s["history"] is Array:
		s["history"] = []
	# Old PREMIUM already included PRO access; retain that entitlement.
	if not bool(s.get("plans_v2",false)):
		s["subscription"] = {"LITE":"PREMIUM","PREMIUM":"ELITE"}.get(str(s["subscription"]),"FREE")
		s["plans_v2"] = true
	if not str(s["subscription"]) in TIERS:
		s["subscription"] = "FREE"
	s["credit_cents"] = clampi(int(s.get("credit_cents",0)),0,99)
	if not s.has("pro_alerts"):
		s["pro_alerts"] = true
	c["cybershoke"] = s
	_migrate_records(s)
	_migrate_combat_records(s)
	if not s.has("dust_rotation"):
		# A partially counted Ancient window must not become a Dust II PB.
		# Keep cumulative scores, completed records and ongoing visits intact.
		var old: Variant = s["servers"][2]
		if old is Dictionary and old.get("rows") is Array:
			for participant in old.rows:
				if participant is Dictionary and int(participant.get("sample_minutes",0)) > 0:
					_reset_sample(participant)
		s["dust_rotation"] = true
	CareerDM.migrate_rankings(s,int(c.get("day",1)))
	if not s.get("comparison_samples") is Dictionary:
		s["comparison_samples"] = {}
	if not s.get("npc_totals") is Dictionary:
		s["npc_totals"] = {}
	RecordPodium.ensure(s,false,WEAPONS)
	if s.get("arena_records") is Dictionary and not s["arena_records"].get("record_podium") is Dictionary:
		record_book(s,true,true)
	if not s.get("program") is Dictionary:
		s["program"] = {}
	return s

# The original book and its v1 archive keep their exact layout. The active
# arena has its own PBs, samples and independent DM LEGEND podium.
# Reading an empty arena in a menu never creates a book in the save.
static func record_book(s: Dictionary,arena: bool,create: bool = false) -> Dictionary:
	if not arena: return s
	var book: Dictionary = s["arena_records"] if s.get("arena_records") is Dictionary else {}
	for key in ["records","record_scopes","record_days","comparison_samples","legends"]:
		if not book.get(key) is Dictionary: book[key] = {}
	if create or s.get("arena_records") is Dictionary: RecordPodium.ensure(book,true,WEAPONS)
	if create: s["arena_records"] = book
	return book

static func _set_record_pace(p: Dictionary,arena: bool) -> void:
	if bool(p.get("sample_arena",false))==arena: return
	_reset_sample(p)
	p.erase("record_pressure_until")
	if arena: p["sample_arena"] = true
	else: p.erase("sample_arena")

# Store best windows by historical map, weapon and FACEIT level. A single
# overall PB cannot answer filtered queries. Daily buckets retain 30 days.
static func _better(a: Dictionary,b: Dictionary) -> bool:
	return int(a.get("k",0))>int(b.get("k",0)) if int(a.get("k",0))!=int(b.get("k",0)) else int(a.get("d",0))<int(b.get("d",0))

static func _record_key(r: Dictionary) -> String:
	return "%s|%s|%s|%d"%[str(r.get("id","")),str(r.get("map","")),str(r.get("weapon","")),Rules.level(int(r.get("elo",650)))]

static func _store_best(bucket: Dictionary,key: String,r: Dictionary) -> void:
	var old: Dictionary = bucket.get(key,EMPTY_RECORD)
	if old.is_empty() or _better(r,old):
		bucket[key] = r

static func _migrate_records(s: Dictionary) -> void:
	if not s.get("record_scopes") is Dictionary:
		s["record_scopes"] = {}
	if not s.get("record_days") is Dictionary:
		s["record_days"] = {}
	if bool(s.get("records_v2",false)):
		return
	for r in Schema.dictionary_rows(s["records"].values()):
		_store_best(s["record_scopes"],_record_key(r),r)
		var day := str(int(r.get("day",0)))
		if not s["record_days"].has(day):
			s["record_days"][day] = {}
		_store_best(s["record_days"][day],_record_key(r),r)
	s["records_v2"] = true

# Previous results remain accessible but cannot block new PBs under the
# corrected combat rules. Preserve all career/session totals and history.
static func _migrate_combat_records(s: Dictionary) -> void:
	if int(s.get("combat_records_version",0))>=2: return
	s["legacy_combat_records"] = s["record_scopes"]
	s["legacy_combat_absolute"] = s["records"]
	s["legacy_combat_days"] = s["record_days"]
	s["record_scopes"] = {}
	s["record_days"] = {}
	s["records"] = {}
	s["records_pruned_day"] = -1
	# Do not finish an old 15-minute window using two different combat models.
	for server in s["servers"]:
		if not server is Dictionary or not server.get("rows") is Array: continue
		for participant in server["rows"]:
			if participant is Dictionary: _reset_sample(participant)
	s["combat_records_version"] = 2

static func _scope_prune_reference(scopes: Dictionary,keys: Array) -> Array:
	keys.sort_custom(func(a,b): return _better(scopes[b],scopes[a]))
	return keys

# Scopes keep exactly the original weakest-first ordering. Project the
# integer fields once when mature saves cross the cap, rather than decode
# dictionary records at every comparison. The index sort starts in the
# very same insertion order and evaluates the same comparator, including
# ties; do not replace this with a new alphabetical tie-breaker.
static func _scope_prune_order(scopes: Dictionary,remove_count: int) -> Array:
	var keys:=scopes.keys()
	var n:=keys.size()
	var kills:=PackedInt64Array()
	var deaths:=PackedInt64Array()
	if kills.resize(n)!=OK or deaths.resize(n)!=OK:
		return _scope_prune_reference(scopes,keys)
	var weakest: int=-1
	var tied:=false
	for i in range(n):
		var raw: Variant=scopes[keys[i]]
		if not raw is Dictionary:
			return _scope_prune_reference(scopes,keys)
		var k: Variant=raw.get("k",0)
		var d: Variant=raw.get("d",0)
		if not _scope_order_number(k) or not _scope_order_number(d):
			return _scope_prune_reference(scopes,keys)
		kills[i]=int(k)
		deaths[i]=int(d)
		if remove_count!=1 or str(raw.get("id",""))=="you": continue
		if weakest<0 or kills[i]<kills[weakest] or (kills[i]==kills[weakest] and deaths[i]>deaths[weakest]):
			weakest=i
			tied=false
		elif kills[i]==kills[weakest] and deaths[i]==deaths[weakest]:
			tied=true
	# A unique non-player minimum is independent of every tie, even if a
	# protected player's record sorts before it.
	if weakest>=0 and not tied:
		return [keys[weakest]]
	var slots: Array=range(n)
	slots.sort_custom(func(a: int,b: int): return kills[a]<kills[b] if kills[a]!=kills[b] else deaths[a]>deaths[b])
	# A tied minimum still needs the exact old permutation, but a single
	# eviction need not materialize thousands of unused ordered keys.
	if remove_count==1:
		for slot in slots:
			var key: Variant=keys[slot]
			if str(scopes[key].get("id",""))!="you": return [key]
		return []
	var ordered:= []
	ordered.resize(n)
	for i in range(n): ordered[i]=keys[int(slots[i])]
	return ordered

static func _scope_order_number(value: Variant) -> bool:
	# Leave unexpected imports and unusual conversions to the reference
	# comparator. Ordinary save int and finite float counters are exact.
	return value is int or (value is float and is_finite(value) and absf(value)<9.22e18)

# A single server publishes at most CAPACITY scored rows per 15-minute window.
# Capture only the bottom of its mature scope book. Records which aren't in
# that bottom may only improve (_store_best); all later scored keys are
# watched explicitly. Never keep this across servers, yields or saves.
class ScopePruneFrontier:
	const BITS := 21
	const MASK := (1 << BITS)-1
	const ABOVE := 1 << (BITS*2)
	const KEEP := CAPACITY+1
	# Keep the opt-in native window experiment independent of the runtime
	# index. A window never owns or serializes the persistent cache.
	var reuse_index := OS.get_environment("NR_CPP_DM_FRONTIER")!="1"
	var captured := false
	var usable := false
	var omitted_floor := ABOVE
	var watched: Dictionary = {}
	var owner: Dictionary
	var cpp_rows := 0 # transient: positive only for an accepted native batch

	func _try_cpp(scopes: Dictionary,keys: Array) -> bool:
		if not ClassDB.class_exists(&"NRNativeCoreV1") or not ClassDB.class_has_method(&"NRNativeCoreV1",&"dm_scope_frontier_v1"): return false
		# Same synchronous, single-writer point as capture. Dictionary keys and values
		# have matching insertion order; a maximum of 22 small numbers come back.
		var raw: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"dm_scope_frontier_v1",keys,scopes.values())
		if not raw is PackedFloat64Array or raw.is_empty() or raw.size()>KEEP+1: return false
		var floor_value: float=raw[0]
		if not is_finite(floor_value) or floor_value<0.0 or floor_value>ABOVE or floorf(floor_value)!=floor_value: return false
		var candidates: Dictionary={}
		for j in range(1,raw.size()):
			var slot: float=raw[j]
			if not is_finite(slot) or slot<0.0 or slot>=keys.size() or floorf(slot)!=slot: return false
			candidates[keys[int(slot)]]=true
		if candidates.size()!=raw.size()-1: return false
		watched=candidates
		omitted_floor=int(floor_value)
		cpp_rows=keys.size()
		usable=true
		return true

	func capture(scopes: Dictionary) -> void:
		captured = true
		owner = scopes
		var keys := scopes.keys()
		if keys.size()>MASK: return
		if OS.get_environment("NR_CPP_DM_FRONTIER")=="1" and _try_cpp(scopes,keys): return
		var ranks := PackedInt64Array()
		if ranks.resize(keys.size())!=OK: return
		var n := 0
		for i in keys.size():
			var key: Variant = keys[i]
			var row: Variant = scopes[key]
			if not key is String or key.is_empty() or not row is Dictionary: return
			var k: Variant = row.get("k",0)
			var d: Variant = row.get("d",0)
			if not (k is int and d is int):
				if not (k is int or (k is float and is_finite(k) and k>=0.0 and k<=MASK)): return
				if not (d is int or (d is float and is_finite(d) and d>=0.0 and d<=MASK)): return
			var kills := int(k)
			var deaths := int(d)
			if kills<0 or kills>MASK or deaths<0 or deaths>MASK: return
			if str(row.get("id",""))=="you": continue
			# Packing is only for the candidate set, never a tie-breaking rule.
			ranks[n] = (kills << (2*BITS)) | ((MASK-deaths) << BITS) | i
			n += 1
		ranks.resize(n)
		ranks.sort()
		for i in mini(KEEP,n):
			watched[keys[ranks[i]&MASK]] = true
		if n>KEEP: omitted_floor = ranks[KEEP] >> BITS
		usable = true

	func note_write(key: String,kills: int,deaths: int) -> void:
		if not usable: return
		if kills>MASK or deaths>MASK:
			usable=false
		else:
			watched[key]=true

	func unique_key(scopes: Dictionary) -> String:
		if not captured: capture(scopes)
		if not usable or not is_same(owner,scopes): return ""
		var best := ABOVE
		var selected := ""
		var unique := false
		for key: String in watched:
			if not scopes.has(key): continue
			var row: Dictionary = scopes[key]
			if str(row.get("id",""))=="you": continue
			var rank := (int(row.get("k",0)) << BITS) | (MASK-int(row.get("d",0)))
			if rank<best:
				best=rank
				selected=key
				unique=true
			elif rank==best:
				unique=false
		# An omitted equal score could change Godot's unstable tie order.
		# Let the original exact sort choose in both kinds of tie.
		return selected if unique and best<omitted_floor else ""

static func _prune_records(s: Dictionary,day: int,frontier: ScopePruneFrontier=null) -> void:
	if int(s.get("records_pruned_day",-1))==day and s["record_scopes"].size()<=RECORD_SCOPE_CAP:
		return
	s["records_pruned_day"] = day
	for key in s["record_days"].keys():
		if int(key)<day-29 or int(key)>day:
			s["record_days"].erase(key)
	# Bound long generational saves while keeping the player's own PBs.
	var scopes: Dictionary = s["record_scopes"]
	if scopes.size()>RECORD_SCOPE_CAP:
		var prune_started:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
		var first_capture := prune_started>0 and frontier!=null and not frontier.captured
		var indexed:=frontier==null or frontier.reuse_index
		var exact_key := ""
		if scopes.size()==RECORD_SCOPE_CAP+1:
			exact_key=ScopeIndex.weakest(s) if indexed else frontier.unique_key(scopes)
		else:
			ScopeIndex.invalidate(s)
		# A tie still counts as a fallback from the unique minimum. Try
		# sorting the indexed scores before decoding every record again.
		var selected:=exact_key
		if selected.is_empty() and indexed and scopes.size()==RECORD_SCOPE_CAP+1:
			selected=ScopeIndex.sorted_weakest(s)
		var order := [selected] if not selected.is_empty() else _scope_prune_order(scopes,scopes.size()-RECORD_SCOPE_CAP)
		for key in order:
			if scopes.size()<=RECORD_SCOPE_CAP:
				break
			if str(scopes[key].get("id",""))!="you":
				RecordPodium.removing(s,scopes[key],WEAPONS)
				scopes.erase(key)
				if key is String: ScopeIndex.changed(s,key)
		RecordPodium.after_pruning(s,WEAPONS)
		if prune_started>0:
			_record_time("scope_prune_us",prune_started)
			if indexed:
				var label := "scope_index_selected" if not exact_key.is_empty() else "scope_index_fallback"
				_dm_route_totals[label]=int(_dm_route_totals.get(label,0))+1
			if frontier!=null:
				if first_capture and frontier.cpp_rows>0:
					_dm_route_totals["scope_cpp_captures"]=int(_dm_route_totals.get("scope_cpp_captures",0))+1
					_dm_route_totals["scope_cpp_rows"]=int(_dm_route_totals.get("scope_cpp_rows",0))+frontier.cpp_rows
				var metric := "scope_frontier_selected" if not exact_key.is_empty() else "scope_frontier_fallback"
				_dm_route_totals[metric]=int(_dm_route_totals.get(metric,0))+1
			_dm_route_totals["scope_prunes"]=int(_dm_route_totals.get("scope_prunes",0))+1

static func _score(c: Dictionary, p: Dictionary, index: int, end: int, s: Dictionary = {},frontier: ScopePruneFrontier=null,write_day: Variant=null) -> void:
	if s.is_empty(): s=state(c)
	# A record is an actual completed, sufficiently populated 15-minute window.
	if int(p.get("sample_minutes",0))!=WINDOW or int(p.get("sample_density",0))<6*WINDOW: return
	if index<0 or index>=MAPS.size() or str(p.get("weapon","")) not in WEAPONS: return
	var kills := int(p.get("sample_k",0))
	var deaths := int(p.get("sample_d",0))
	var heads := int(p.get("sample_hs",0))
	if kills<0 or deaths<0 or heads<0 or heads>kills: return
	var key := str(p["id"])
	var day := floori(float(maxi(0,end-1))/1440.0)+1
	var arena := bool(p.get("sample_arena",false))
	var platform := s
	s = record_book(platform,arena,true)
	_prune_records(s,day,frontier)
	var r := {"id":key,"name":p["name"],"elo":p["elo"],"weapon":p["weapon"],"map":MAPS[index],"k":kills,"d":deaths,"hs":heads,"day":day,"combat_version":3 if arena else 2}
	_observe_window(s,p,index,day)
	if arena:
		# Daily minutes and K/D/HS already went through DailyProfile.dm once.
		_store_best(DailyProfile.bucket(platform,key,day),"arena_best",r.duplicate())
	elif write_day is Dictionary:
		DailyProfile.update_dm_best(write_day,r)
	else:
		DailyProfile.dm_best(s,key,day,r)
	_store_best(s["records"],key,r)
	var scope := _record_key(r)
	var previous: Dictionary = s["record_scopes"].get(scope,{})
	if p.get("habit","")=="RECORD_HUNTER" and int(previous.get("k",0))>0 and int(r["k"])<int(previous["k"]) and int(r["k"])*10>=int(previous["k"])*9:
		p["record_pressure_until"]=end+WINDOW
	_store_best(s["record_scopes"],scope,r)
	if is_same(s["record_scopes"][scope],r) and s["record_scopes"].size()>=RECORD_SCOPE_CAP:
		ScopeIndex.changed(s,scope)
	if frontier!=null: frontier.note_write(scope,kills,deaths)
	var day_key := str(day)
	if not s["record_days"].has(day_key):
		s["record_days"][day_key] = {}
	_store_best(s["record_days"][day_key],scope,r)
	# Only the settled full window credits a participant, never a camera or clock tick.
	RecordPodium.credited(s,r,previous.is_empty(),is_same(s["record_scopes"][scope],r))
	# Keep one compact receipt, never a copy of the book or podium.
	if arena and key=="you" and platform.get("session") is Dictionary and int(platform["session"].get("server",-1))==index:
		SessionReport.window_result(platform["session"],r,Rules.level(int(r["elo"])),previous.is_empty(),is_same(s["record_scopes"][scope],r),is_same(s["records"].get(key),r))
	# Keep legacy absolute PBs bounded as before.
	if s["records"].size()>1600:
		var weakest := ""
		var minimum := 100000
		for id in s["records"]:
			if id!="you" and int(s["records"][id].get("k",0))<minimum:
				minimum = int(s["records"][id].get("k",0))
				weakest = str(id)
		if not weakest.is_empty():
			s["records"].erase(weakest)

# Compare actual completed 15-minute records, never synthetic NPC statistics.
# A common map, weapon and FACEIT level are required; these are personal bests.
static func compare_records(c: Dictionary,npc_id: String,map_name: String,weapon: String,level: int,arena: bool = false) -> Dictionary:
	if npc_id.is_empty() or npc_id=="you" or npc_id.begins_with("npc_alt_") or map_name not in Maps.ARCHIVE or weapon not in WEAPONS or level<1 or level>10:
		return {}
	# Comparison needs only two personal bests, never the global sorted table.
	var best := _best_records(c,map_name,weapon,30,level,{"you":true,npc_id:true},arena)
	var own: Dictionary = best.get("you",{})
	var rival: Dictionary = best.get(npc_id,{})
	if own.is_empty() or rival.is_empty():
		return {}
	return {"player":_comparison_metrics(own),"npc":_comparison_metrics(rival),"map":map_name,"weapon":weapon,"level":level,"days":30,"minutes":WINDOW}

static func _comparison_metrics(record: Dictionary) -> Dictionary:
	var kills := int(record.get("k",0))
	var deaths := int(record.get("d",0))
	return {"k":kills,"d":deaths,"kd":float(kills)/maxf(1.0,float(deaths)),"hs_percent":100.0*float(record.get("hs",0))/maxf(1.0,float(kills)),"kpm":float(kills)/float(WINDOW),"day":int(record.get("day",0))}

static func _best_records(c: Dictionary,map_filter: String,weapon_filter: String,days: int,level: int,wanted: Dictionary = {},arena: bool = false) -> Dictionary:
	var s := record_book(state(c),arena)
	var today := int(c.get("day",1))
	_prune_records(s,today)
	var buckets: Array = []
	if days==-1:
		buckets.append(s.get("legacy_combat_records",{}))
	elif days==0:
		buckets.append(s["record_scopes"])
	else:
		for key in s["record_days"]:
			if int(key)>=today-clampi(days,1,30)+1 and int(key)<=today:
				buckets.append(s["record_days"][key])
	var best := {}
	# Iteration preserves insertion order, including the first PB on an
	# exact tie. Only the separate 'best' dictionary is modified.
	for bucket in buckets:
		if not bucket is Dictionary: continue
		for scope in bucket:
			var r: Variant = bucket[scope]
			if not r is Dictionary:
				continue
			var id := str(r.get("id",""))
			if not wanted.is_empty() and not wanted.has(id): continue
			if not map_filter.is_empty() and str(r.get("map",""))!=map_filter:
				continue
			if not weapon_filter.is_empty() and str(r.get("weapon",""))!=weapon_filter:
				continue
			if level>0 and Rules.level(int(r.get("elo",650)))!=level:
				continue
			_store_best(best,id,r)
	return best

static func records(c: Dictionary,map_filter: String = "",weapon_filter: String = "",days: int = 0,level: int = 0,arena: bool = false) -> Array:
	var rows := RecordPodium.ordered_rows(_best_records(c,map_filter,weapon_filter,days,level,{},arena))
	# Old PB dictionaries may carry permanent flags. Only decorate returned
	# copies; rotating titles must never rewrite a PB or tag the v1 archive.
	var holders: Dictionary = record_book(c["cybershoke"],arena)["legends"] if days>=0 else {}
	for i in rows.size():
		var best: Dictionary = rows[i]
		var active := holders.has(str(best.get("id","")))
		if best.has("legend") or active:
			var view := best.duplicate()
			if active: view["legend"] = true
			else: view.erase("legend")
			rows[i] = view
	return rows
