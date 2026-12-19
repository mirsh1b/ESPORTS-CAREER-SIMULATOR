extends RefCounted
# Personality changes are deterministic across save/reload; no daily reroll.
# The dominant habit lasts roughly a season, not a permanent archetype.
const KINDS := ["REGULAR","HARDWORKER","SNIPER","PERFECTIONIST","TILT","RECORD_HUNTER"]
static func roll(id: String,salt: String,count: int) -> int:
	var x := (id+"/"+salt).hash() & 0xffffffff
	x = ((x ^ (x >> 16))*0x45d9f3b) & 0xffffffff
	x = ((x ^ (x >> 16))*0x45d9f3b) & 0xffffffff
	return posmod(x ^ (x >> 16),count)

static func habit(p: Dictionary,day: int,pro: bool = false) -> String:
	var id := str(p.get("id",""))
	if id=="you": return "REGULAR"
	if pro and roll(id,"professional-warmup",100)<70: return "PRO_WARMUP"
	var base := roll(id,"dm-habit-base",100)
	var phase := floori(float(maxi(1,day)+roll(id,"dm-habit-offset",90))/90.0)
	if roll(id,"dm-habit-shift/%d"%phase,100)<24:
		base = roll(id,"dm-habit-kind/%d"%phase,100)
	if base<22: return "REGULAR"
	if base<43: return "HARDWORKER"
	if base<57: return "SNIPER"
	if base<73: return "PERFECTIONIST"
	if base<86: return "TILT"
	return "RECORD_HUNTER"

const _INTEREST := {"HARDWORKER":1.20,"SNIPER":1.05,"PERFECTIONIST":1.12,"TILT":0.92,"RECORD_HUNTER":1.10,"PRO_WARMUP":0.90}

static func interest(kind: String) -> float:
	return float(_INTEREST.get(kind,1.0))

# Streak is consecutive deaths in the actual event ledger, not inferred
# from aggregate K/D. Decisions are made at simulation boundaries.
static func tilt_exit(row: Dictionary,at: int,window: int) -> bool:
	if str(row.get("habit",""))!="TILT" or not row.has("joined_at"): return false
	var elapsed := at-int(row["joined_at"])
	var kills := int(row.get("k",0))
	var deaths := int(row.get("d",0))
	if elapsed<15 or deaths<12 or deaths<=kills*2 or int(row.get("worst_streak",0))<8: return false
	var id := str(row["id"])
	return roll(id,"dm-tilt/%d/%d"%[int(row["joined_at"]),floori(float(at)/window)],100)<45

# Extra play only if an actual record exists and the current measured
# 15-minute window is close to beating it, never beyond daily limits.
static func wants_record(row: Dictionary,best: Dictionary) -> bool:
	var minutes := int(row.get("sample_minutes",0))
	var kills := int(row.get("sample_k",0))
	var target := int(best.get("k",0))
	return str(row.get("habit",""))=="RECORD_HUNTER" and target>0 and minutes>=6 and minutes<15 and kills<target and float(kills)*15.0/float(minutes)>=float(target)*0.90
