extends RefCounted

# Screen-only projection. Progress.period() may prune or bootstrap a ledger:
# give it only a detached range, never the save or its nested dictionaries.
const Progress = preload("res://scripts/dm_progress.gd")
const Clock = preload("res://scripts/dm_session_clock.gd")

static func _numeric(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _whole(value: Variant) -> int:
	if not _numeric(value) or value<0 or floorf(float(value))!=value: return -1
	return int(value)

static func known(row: Dictionary,key: String) -> bool:
	return row.has(key) and not row.get("_missing",{}).has(key)

static func count_text(row: Dictionary,key: String) -> String:
	return str(int(row[key])) if known(row,key) else "—"

static func clock_text(row: Dictionary) -> String:
	return Clock.total_time(row) if known(row,"minutes") else "—"

static func _usable(row: Variant,faceit: bool) -> bool:
	if not row is Dictionary: return false
	if not faceit: return _whole(row.get("sessions"))>0
	for key in ["warm","none"]:
		var group: Variant=row.get(key)
		if group is Dictionary and _whole(group.get("matches"))>0: return true
	return false

# One usable day only. A JSON key is canonical; a native key is a
# fallback, not a second source of sessions, matches, or bonus points.
static func bucket(book: Dictionary,stamp: int,faceit: bool=false) -> Dictionary:
	var canonical: Variant=book.get(str(stamp))
	if _usable(canonical,faceit): return canonical
	var older: Variant=book.get(stamp)
	return older if _usable(older,faceit) else {}

static func _day(row: Dictionary,missing: Dictionary) -> Dictionary:
	var clean := Progress.empty_day()
	for key in Progress.COUNTERS:
		var value := _whole(row.get(key))
		if value>=0: clean[key]=value
		elif key!="combat_minutes" and key!="sessions": missing[key]=true
	if clean["hs"]>clean["k"]: missing["hs"]=true
	var gain: Variant=row.get("gain")
	if gain is Dictionary:
		for key in gain:
			if _numeric(gain[key]) and gain[key]>=0: clean["gain"][key]=gain[key]
			else: missing["gain"]=true
	else:
		missing["gain"]=true
	var visits := _whole(row.get("clock_visits"))
	var tail := _whole(row.get("clock_tail_ticks"))
	if visits>0 and visits<=int(clean["sessions"]) and tail>=0 and not missing.has("minutes"):
		clean["clock_visits"]=visits
		clean["clock_tail_ticks"]=tail
	return clean

static func _archive(s: Dictionary,today: int,issues: Dictionary,legacy: bool) -> Array:
	var history: Variant=s.get("history")
	var rows := []
	if not history is Array: return rows
	for raw in history:
		if not raw is Dictionary: continue
		var day := _whole(raw.get("day"))
		if day<1 or day>today: continue
		var missing := {}
		var row := _day(raw,missing)
		var ticks := _whole(raw.get("elapsed_ticks"))
		if not raw.has("elapsed_ticks") and _numeric(raw.get("elapsed_seconds")) and raw["elapsed_seconds"]>=0:
			ticks=Clock.measured(raw)
		if ticks>0: row["elapsed_ticks"]=ticks
		if int(row["minutes"])<=0 and ticks<=0: continue
		if legacy:
			var fields: Dictionary=issues.get(day,{})
			fields.merge(missing)
			issues[day]=fields
		elif missing.has("k") or missing.has("d") or missing.has("hs") or missing.has("minutes"):
			# A partial archive must not certify a more precise clock.
			continue
		row["day"]=day
		rows.append(row)
	return rows

static func sessions(s: Dictionary,day: int,length: int) -> Dictionary:
	var start := maxi(1,day-clampi(length,1,Progress.DAYS)+1)
	var raw: Variant=s.get("progress_days")
	var legacy := not raw is Dictionary
	var issues := {}
	var snapshot := {"history":_archive(s,day,issues,legacy)}
	var unknown := {}
	var since := _whole(s.get("progress_since"))
	if legacy:
		var all_time: Variant=s.get("personal")
		if all_time is Dictionary and _whole(all_time.get("sessions"))>0:
			snapshot["personal"]={"sessions":int(all_time["sessions"])}
	else:
		snapshot["progress_days"]={}
		if since>0 and since<=day: snapshot["progress_since"]=since
		for stamp in range(start,day+1):
			var row := bucket(raw,stamp)
			if row.is_empty():
				if raw.has(str(stamp)) or raw.has(stamp): unknown[stamp]=true
				continue
			var missing := {}
			snapshot["progress_days"][str(stamp)]=_day(row,missing)
			if not missing.is_empty(): issues[stamp]=missing
	var data := Progress.period(snapshot,day,length)
	var partial_start := not legacy and (since<=0 or since>day)
	var missing_totals := {}
	for point in data["points"]:
		var stamp := int(point["day"])
		if int(point.get("sessions",0))<=0:
			if unknown.has(stamp) or partial_start: point["known"]=false
			continue
		var missing: Dictionary=issues.get(stamp,{})
		if missing.is_empty(): continue
		point["_missing"]=missing
		missing_totals.merge(missing)
	if not unknown.is_empty() and int(data["total"]["sessions"])==0: missing_totals["sessions"]=true
	if not missing_totals.is_empty(): data["total"]["_missing"]=missing_totals
	data["partial"]=data["partial"] or partial_start
	data["incomplete"]=not unknown.is_empty() or not missing_totals.is_empty()
	return data

static func faceit(s: Dictionary,day: int,length: int) -> Dictionary:
	var raw: Variant=s.get("faceit_progress_days",{})
	var days := {}
	var issues := {"warm":{},"none":{}}
	var incomplete := not raw is Dictionary
	if raw is Dictionary:
		for stamp in range(maxi(1,day-clampi(length,1,Progress.DAYS)+1),day+1):
			var row := bucket(raw,stamp,true)
			if row.is_empty():
				if raw.has(str(stamp)) or raw.has(stamp): incomplete=true
				continue
			var clean := {}
			for key in ["warm","none"]:
				if not row.has(key): continue
				var group: Variant=row[key]
				if not group is Dictionary or _whole(group.get("matches"))<=0:
					incomplete=true
					continue
				var totals := Progress.empty_match()
				for field in Progress.MATCH_COUNTERS:
					var value: Variant=group.get(field)
					var valid := _numeric(value) if field in ["rating","bonus","fatigue"] else _whole(value)>=0
					if valid and field=="wins": valid=value<=group["matches"]
					if valid and field in ["bonus","fatigue"]: valid=value>=0
					if valid: totals[field]=value
					else: issues[key][field]=true
				clean[key]=totals
			days[str(stamp)]=clean
	var since := _whole(s.get("faceit_progress_since"))
	var data := Progress.faceit_period({"faceit_progress_days":days,"faceit_progress_since":since if since>0 and since<=day else day},day,length)
	for key in ["warm","none"]:
		if not issues[key].is_empty():
			data[key]["_missing"]=issues[key]
			incomplete=true
	if incomplete:
		for key in ["warm","none"]:
			if int(data[key]["matches"])<=0:
				issues[key]["matches"]=true
				data[key]["_missing"]=issues[key]
	data["incomplete"]=incomplete
	return data
