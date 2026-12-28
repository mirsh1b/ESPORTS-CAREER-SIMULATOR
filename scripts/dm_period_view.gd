extends RefCounted

# One public identity at a time. No state(), household account fallback,
# save migration, record updates or calendar advancement from a profile.
const DM = preload("res://scripts/cybershoke.gd")
const Career = preload("res://scripts/dm_career.gd")
const Profile = preload("res://scripts/dm_profile_view.gd")
const Compare = preload("res://scripts/dm_comparison.gd")
const Clock = preload("res://scripts/dm_session_clock.gd")
const Scores = preload("res://scripts/dm_view/scoreboard.gd")

static func count(row: Dictionary,key: String) -> int:
	return Career._whole(row.get(key))

static func label(value: int) -> String:
	return str(value) if value>=0 else "—"

static func score(row: Dictionary) -> String:
	return label(count(row,"k"))+" / "+label(count(row,"d"))

static func ratio(row: Dictionary) -> String:
	return Scores.ratio(count(row,"k"),count(row,"d"))

static func heads(row: Dictionary) -> String:
	return Scores.hs_percent(count(row,"k"),count(row,"hs"))

static func present(row: Dictionary) -> bool:
	return count(row,"sessions")>0 or count(row,"minutes")>0 or count(row,"k")>0 or count(row,"d")>0

static func _has_clock(row: Dictionary) -> bool:
	return count(row,"sessions")>0 and count(row,"minutes")>=0 and count(row,"clock_tail_ticks")>=0 and count(row,"clock_visits")==count(row,"sessions")

static func duration(row: Dictionary,personal: bool=false) -> String:
	if personal and _has_clock(row) and Clock.total_ticks(row)>0:
		return Clock.total_time(row)
	var minutes := count(row,"minutes")
	if minutes==0 and not personal: return "0 полн. мин"
	if minutes<=0: return "—"
	return ("≥ " if personal else "")+"%d мин"%minutes

static func pace(row: Dictionary,personal: bool,uncertain: bool) -> String:
	if uncertain or (personal and not _has_clock(row)): return "—"
	var ticks := Clock.total_ticks(row) if personal else count(row,"minutes")*Clock.MINUTE
	return Clock.per_minute(count(row,"k"),ticks)

static func _valid_time(row: Dictionary) -> bool:
	if row.has("elapsed_ticks") and count(row,"elapsed_ticks")<0: return false
	if row.has("elapsed_seconds"):
		var secs: Variant=row["elapsed_seconds"]
		if not (secs is float or secs is int) or not is_finite(float(secs)) or secs<0: return false
	return true

static func partial_minute(s: Dictionary,id: String) -> bool:
	var active: Variant=s.get("session")
	if not active is Dictionary or count(active,"live_ticks")<=0: return false
	if id=="you": return true
	var slot := count(active,"server")
	var servers: Variant=s.get("servers")
	if not servers is Array or slot<0 or slot>=servers.size(): return false
	var server: Variant=servers[slot]
	if not server is Dictionary or not server.get("rows") is Array: return false
	for member in server["rows"]:
		if member is Dictionary and member.get("id")==id: return true
	return false

static func lifetime(s: Dictionary,id: String,coverage: Dictionary) -> Dictionary:
	if id!="you":
		coverage["pending"]=partial_minute(s,id)
		return Profile.entry(s,"npc_totals",id)
	var total: Dictionary=s["personal"] if s.get("personal") is Dictionary else {}
	if _has_clock(total): return total
	var history: Array=s["history"] if s.get("history") is Array else []
	if not total.is_empty():
		# No guessing fractions from visits that left the retained archive.
		if count(total,"sessions")!=history.size() or history.is_empty(): return total
		if total.has("clock_visits") and count(total,"clock_visits")<0: return total
		for field in ["k","d","hs","minutes"]:
			if count(total,field)<0: return total
		for session in history:
			if not session is Dictionary or not _valid_time(session): return total
			for field in ["k","d","hs","minutes"]:
				if count(session,field)<0: return total
			if session["hs"]>session["k"]: return total
		return Clock.with_retained(total,Clock.retained(history,false).get("all",{}))
	# Only for pre-ledger saves. Never insert an archive roll-up into the save.
	var local := {"personal":{"sessions":0,"minutes":0,"k":0,"d":0,"hs":0,"energy":0,"gain":{}}}
	var missing := {}
	for visit in history:
		if not visit is Dictionary or (not present(visit) and count(visit,"elapsed_ticks")<=0):
			coverage["incomplete"]=true
			continue
		var row: Dictionary=visit.duplicate(false)
		for field in ["minutes","k","d","hs"]:
			if count(row,field)<0:
				row.erase(field)
				missing[field]=true
		if count(row,"hs")>count(row,"k"):
			row.erase("hs")
			missing["hs"]=true
		if not _valid_time(row):
			row.erase("elapsed_ticks")
			row.erase("elapsed_seconds")
		if count(row,"energy")<0: row.erase("energy")
		var gain := {}
		if row.get("gain") is Dictionary:
			for key in row["gain"]:
				var value: Variant=row["gain"][key]
				if (value is int or value is float) and is_finite(float(value)): gain[key]=value
		row["gain"]=gain
		DM._update_personal(local,row)
	for field in missing: local["personal"][field]=-1
	if not missing.is_empty(): coverage["incomplete"]=true
	coverage["retained"]=local["personal"]["sessions"]>0
	return local["personal"]

static func record(value: Variant,id: String,version: int,first: int,last: int) -> Dictionary:
	if not value is Dictionary or value.get("id")!=id or count(value,"combat_version")!=version: return {}
	var stamp := count(value,"day")
	if stamp<first or stamp>last: return {}
	if value.get("map") not in DM.Maps.ARCHIVE or value.get("weapon") not in DM.WEAPONS: return {}
	if count(value,"k")<0 or count(value,"d")<0 or count(value,"hs")<0 or value["hs"]>value["k"]: return {}
	return value

static func windows(book: Dictionary,id: String,first: int,last: int) -> Array:
	var result := []
	var source: Variant=book.get("comparison_samples")
	var rows: Variant=source.get(id) if source is Dictionary else null
	if not rows is Array: return result
	for row in rows:
		if not row is Array or row.size()!=8: continue
		var stamp := Career._whole(row[0])
		# Validate against the sample's own day: a 365-day profile is not
		# limited to the comparison tab's 90-day matchmaking horizon.
		if stamp<first or stamp>last or Compare._key(row,stamp,DM.WEAPONS)<0: continue
		var index := result.size()
		while index>0 and int(result[index-1][0])>stamp: index-=1
		result.insert(index,row)
	return result

static func _entry(raw: Variant,id: String,stamp: int) -> Dictionary:
	raw=Career.DailyPages.read(raw)
	if not raw is Dictionary: return {}
	var entry := {"incomplete":false}
	var samples := Profile._group(raw.get("weapons",{}),entry)
	for weapon in samples.keys():
		if weapon not in DM.WEAPONS:
			entry["incomplete"]=true
			samples.erase(weapon)
	entry["weapons"]=samples
	for key in ["best","arena_best"]:
		if not raw.has(key): continue
		var pb := record(raw[key],id,3 if key=="arena_best" else 2,stamp,stamp)
		if not pb.is_empty(): entry[key]=pb
		elif not raw[key] is Dictionary or not raw[key].is_empty(): entry["incomplete"]=true
	if samples.is_empty() and not entry.has("best") and not entry.has("arena_best"): return {}
	return entry

static func daily(s: Dictionary,id: String,today: int,period: int) -> Dictionary:
	var book := Profile.entry(s,"profile_days",id)
	var since := count(book,"since")
	if since<1 or since>today: since=0
	var report := {"days":{},"since":since,"before":since,"incomplete":false,"clockless":{},"pending":partial_minute(s,id)}
	var raw: Variant=book.get("days",{})
	if not raw is Dictionary:
		report["incomplete"]=true
		return report
	# String keys are canonical. Fall back to the native integer bucket if
	# the canonical copy is unusable, never sum two copies of a day.
	for key in raw:
		var stamp := -1
		if key is int: stamp=key
		elif key is String and key.is_valid_int() and str(int(key))==key: stamp=int(key)
		if stamp<1 or stamp>today: continue
		if key is int and raw.has(str(stamp)): continue
		if report["before"]==0 or stamp<report["before"]: report["before"]=stamp
		if stamp<today-period+1: continue
		var entry := _entry(raw[key],id,stamp)
		if (entry.is_empty() or entry.get("incomplete",false)) and key is String and raw.has(stamp):
			var other := _entry(raw[stamp],id,stamp)
			if not other.is_empty() and (entry.is_empty() or not other["incomplete"]): entry=other
		if entry.is_empty() or entry.get("incomplete",false): report["incomplete"]=true
		if entry.is_empty(): continue
		for weapon in entry["weapons"]:
			if entry["weapons"][weapon][0]==0: report["clockless"][weapon]=true
		report["days"][stamp]=entry
	return report
