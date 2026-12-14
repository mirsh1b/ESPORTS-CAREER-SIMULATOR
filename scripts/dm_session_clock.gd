extends RefCounted

# A separate display clock. Gameplay, XP, energy, membership and awards continue
# to use completed minutes. Never add a whole elapsed_ticks clock to minutes.
const Trail = preload("res://scripts/dm_view/trail.gd")
const MINUTE := Trail.TICKS_PER_MINUTE
const PARTIAL_HINT := "Для части тренировок сохранились только целые минуты. Показываем записанное время без оценки недостающих секунд."

static func measured(row: Dictionary) -> int:
	if row.has("elapsed_ticks"): return maxi(0,int(row["elapsed_ticks"]))
	if row.has("elapsed_seconds"): return maxi(0,roundi(float(row["elapsed_seconds"])*Trail.HZ))
	return -1

static func format_ticks(ticks: int) -> String:
	if ticks<0: return "—"
	var seconds := floori(float(ticks)/Trail.HZ)
	var stamp := "%02d:%02d"%[floori(seconds/60.0),seconds%60]
	if ticks%Trail.HZ!=0: stamp += ","+str(ticks%Trail.HZ)
	return stamp

static func session_time(session: Dictionary) -> String:
	var raw := measured(session)
	if raw>0: return format_ticks(raw)
	if int(session.get("minutes",0))>0: return "%d мин"%int(session["minutes"])
	return "—"

# Called once when a visit settles, or only on a fresh roll-up of saved rows.
# The difference, not the whole visit, is added to the existing minute ledger.
static func account(total: Dictionary, session: Dictionary) -> void:
	var ticks := measured(session)
	var whole := maxi(0,int(session.get("minutes",0)))*MINUTE
	if ticks<=0 or ticks<whole: return
	total["clock_tail_ticks"] = int(total.get("clock_tail_ticks",0))+ticks-whole
	total["clock_visits"] = int(total.get("clock_visits",0))+1

# Old ledgers may still have the exact visits in the 20-row archive. Supply a
# view-only clock only on full agreement. Do not mix unknown and retained rows.
static func retained(history: Array, by_day: bool) -> Dictionary:
	var groups := {}
	for entry in history:
		if not entry is Dictionary: continue
		var key := str(int(entry.get("day",0))) if by_day else "all"
		var bucket: Dictionary = groups.get(key,{})
		bucket["sessions"] = int(bucket.get("sessions",0))+1
		for field in ["minutes","k","d","hs"]:
			bucket[field] = int(bucket.get(field,0))+int(entry.get(field,0))
		account(bucket,entry)
		groups[key] = bucket
	return groups

static func with_retained(total: Dictionary, archive: Dictionary) -> Dictionary:
	if int(archive.get("clock_visits",0))<=int(total.get("clock_visits",0)): return total
	for field in ["sessions","minutes","k","d","hs"]:
		if int(total.get(field,0))!=int(archive.get(field,0)): return total
	var view := total.duplicate(false)
	view["clock_tail_ticks"] = archive["clock_tail_ticks"]
	view["clock_visits"] = archive["clock_visits"]
	return view

static func partly_measured(total: Dictionary) -> bool:
	return int(total.get("sessions",0))>int(total.get("clock_visits",0))

static func total_ticks(total: Dictionary) -> int:
	return maxi(0,int(total.get("minutes",0)))*MINUTE+maxi(0,int(total.get("clock_tail_ticks",0)))

static func total_time(total: Dictionary) -> String:
	var ticks := total_ticks(total)
	if int(total.get("sessions",0))<=0: return "—"
	if partly_measured(total):
		if ticks<=0: return "—"
		return "≥ "+(format_ticks(ticks) if ticks%MINUTE!=0 else "%d мин"%floori(float(ticks)/MINUTE))
	return format_ticks(ticks)

static func per_minute(kills: int,ticks: int) -> String:
	return "%.2f"%(float(kills)*MINUTE/ticks) if kills>=0 and ticks>0 else "—"

# Per-weapon credits may assign a whole training minute to its main setup.
# Their actual visit lengths are independent, not a remainder on those credits.
static func split_ticks(session: Dictionary, row: Dictionary) -> int:
	var ticks := measured(row)
	if ticks>0: return ticks
	if measured(session)>=0 or session.has("live_visit"): return -1
	var minutes := int(row.get("minutes",0))
	return minutes*MINUTE if minutes>0 else -1

static func account_split(total: Dictionary,session: Dictionary,row: Dictionary) -> void:
	var ticks := split_ticks(session,row)
	if ticks<0:
		total["missing_time"] = true
		return
	total["observed_ticks"] = int(total.get("observed_ticks",0))+ticks
	if measured(row)<0: total["whole_only"] = true

static func split_time(total: Dictionary) -> String:
	var ticks := int(total.get("observed_ticks",0))
	if ticks<=0: return "—"
	var prefix := "≥ " if bool(total.get("missing_time",false)) else ""
	if bool(total.get("whole_only",false)) and ticks%MINUTE==0: return prefix+"%d мин"%floori(float(ticks)/MINUTE)
	return prefix+format_ticks(ticks)
