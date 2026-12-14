extends RefCounted

# Private, fictional simulation state. Never derive evidence from K/D or rating.
const Nicknames = preload("res://scripts/npc_nicknames.gd")
const MODES := ["LEGIT","WH","AIM","RAGE"]
const BONUS := {"LEGIT":10.0,"WH":24.0,"AIM":38.0,"RAGE":65.0}
const THRESHOLD := {"LEGIT":18,"WH":10,"AIM":6,"RAGE":3}
const MAX_ACTIVE := 10 # baseline cap per 1000 living NPCs
const EFFECTS_VERSION := 2
const RELAPSE_COOLDOWN := 14
const RELAPSE_CHANCE := 0.006

static func protected_identity(p: Dictionary) -> bool:
	var reference: Variant = p.get("reference_stats",{})
	var has_reference: bool = reference!=null and (not reference is Dictionary or not reference.is_empty())
	var id := str(p.get("id",""))
	return id=="you" or id.begins_with("you:") or Nicknames.REAL_PROFILES.has(id) or not str(p.get("public_handle","")).is_empty() or has_reference or str(p.get("npc_category","")) in ["PRO","COMPETITIVE","VETERAN","STREAMER"]

static func protected_account(c: Dictionary, id: String) -> bool:
	var accounts = load("res://scripts/faceit_accounts.gd")
	var owner_id: String = accounts.owner_id(id)
	if id=="you" or id.begins_with("you:"): return true
	var person: Dictionary = accounts.owner(c,id)
	return person.is_empty() or Nicknames.REAL_PROFILES.has(owner_id) or protected_identity(person)

static func mode(p: Dictionary) -> String:
	if not p.has("_ac_mode") or protected_identity(p): return ""
	var value := str(p.get("_ac_mode",""))
	return value if MODES.has(value) else ""

static func bonus(value: String) -> float:
	return float(BONUS.get(value,0.0))

# Only abstract, fictional in-game effects. No real cheat implementation.
# Old saved matches use the original fixed bonus; new snapshots use v2.
static func combat_bonus(value: String, step: int, ct: bool, weapon: String, version: int) -> float:
	if version<EFFECTS_VERSION: return bonus(value)
	match value:
		"LEGIT": return 7.0 if step<3 else 11.0
		"WH": return (25.0 if step<3 else 13.0)+(4.0 if ct else 0.0)
		"AIM": return 16.0 if weapon=="AWP" else (28.0 if weapon=="RIFLE" else 23.0)
		"RAGE": return 65.0
	return 0.0

static func contact_multiplier(value: String, step: int, ct: bool, version: int) -> float:
	if version<EFFECTS_VERSION: return 1.0
	if value=="WH": return (1.20 if ct else 1.12) if step<3 else 1.05
	if value=="RAGE": return 1.25
	return 1.0

static func headshot_probability(base: float, value: String, weapon: String, version: int) -> float:
	if version<EFFECTS_VERSION or value.is_empty(): return base
	var extra := 0.0
	match value:
		"LEGIT": extra=0.035
		"AIM": extra=0.16 if weapon=="AWP" else 0.24
		"RAGE": extra=0.42
	return clampf(base+extra,0.0,0.96)

static func eligible(p: Dictionary) -> bool:
	if protected_identity(p) or p.has("retired_day"): return false
	var id := str(p.get("id",""))
	if not id.begins_with("npc_") or (not id.trim_prefix("npc_").is_valid_int() and not (id.begins_with("npc_gen_") and p.has("debut_day"))): return false
	# Identity-based propensity, not slot cutoff or generation ID spelling.
	# Already convicted/active fictional characters retain their eligibility.
	if not mode(p).is_empty() or int(p.get("_ac_convictions",0))>0: return true
	return posmod((id+"/ac-candidate").hash(),100)<19

static func population_cap(c: Dictionary) -> int:
	var population := 0
	for p in c.get("faceit_players",[]):
		if not p.has("retired_day"): population+=1
	return _population_cap(population)

static func _population_cap(population: int) -> int:
	return maxi(0,roundi(float(population)*float(MAX_ACTIVE)/1000.0))

static func _suspended(c: Dictionary, p: Dictionary, day: int) -> bool:
	return int(p.get("_ac_banned_until",0))>day or int(c.get("faceit_moderation",{}).get("bans",{}).get(str(p.get("id","")),0))>day

static func relapse_eligible(p: Dictionary, day: int) -> bool:
	return int(p.get("_ac_convictions",0))>0 and day>=int(p.get("_ac_banned_until",0))+RELAPSE_COOLDOWN

static func _rng(c: Dictionary, salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%s/ac-v1" % [c.get("player_name","ROOKIE"),salt]).hash()
	return rng

static func _pro(p: Dictionary) -> bool:
	return not str(p.get("career_life",{}).get("club","")).is_empty()

static func _start(p: Dictionary, rng: RandomNumberGenerator, day: int) -> void:
	if not eligible(p): return
	var roll := rng.randf()
	p["_ac_mode"] = "LEGIT" if roll<0.48 else ("WH" if roll<0.78 else ("AIM" if roll<0.96 else "RAGE"))
	p["_ac_since"] = day

static func initialize(c: Dictionary) -> void:
	# Recheck changed identities on each ensure, but there is nothing to clear
	# on an unmarked row. Check both keys for partially migrated saves.
	for p in c.get("faceit_players",[]):
		if (p.has("_ac_mode") or p.has("_ac_since")) and protected_identity(p):
			p.erase("_ac_mode")
			p.erase("_ac_since")
	if bool(c.get("anticheat_seeded_v1",false)): return
	var candidates: Array = []
	var population := 0
	for p in c.get("faceit_players",[]):
		if not p.has("retired_day"): population+=1
		if eligible(p) and not _pro(p) and not _suspended(c,p,int(c.get("day",1))): candidates.append(p)
	var rng := _rng(c,"initial")
	var cap := _population_cap(population)
	var count := mini(candidates.size(),rng.randi_range(ceili(float(cap)*0.5),cap))
	for i in range(count):
		var p: Dictionary = candidates.pop_at(rng.randi_range(0,candidates.size()-1))
		_start(p,rng,int(c.get("day",1)))
	c["anticheat_seeded_v1"]=true
	c["anticheat_last_day"]=int(c.get("day",1))

static func daily(c: Dictionary, day: int) -> void:
	initialize(c)
	if day<=int(c.get("anticheat_last_day",0)): return
	c["anticheat_last_day"]=day
	var rng := _rng(c,str(day))
	var active := 0
	var candidates: Array = []
	var relapses: Array = []
	var population := 0
	for p in c.get("faceit_players",[]):
		if not p.has("retired_day"): population+=1
		if not eligible(p) or _suspended(c,p,day): continue
		if not mode(p).is_empty():
			if rng.randf()<0.012:
				p.erase("_ac_mode")
				p.erase("_ac_since")
			else:
				active+=1
		elif int(p.get("_ac_convictions",0))==0:
			candidates.append(p)
		elif relapse_eligible(p,day) and rng.randf()<RELAPSE_CHANCE:
			relapses.append(p)
	var cap := _population_cap(population)
	# Scale population pressure, not a forced daily quota. Existing active
	# cases are never deleted merely because the population changed.
	for p in relapses:
		if active>=cap: break
		if not _pro(p) or rng.randf()<0.005:
			_start(p,rng,day)
			active+=1
	var desired := mini(cap,roundi(float(cap)*0.6))
	if active<desired and not candidates.is_empty() and rng.randf()<0.65:
		while not candidates.is_empty():
			var p: Dictionary=candidates.pop_at(rng.randi_range(0,candidates.size()-1))
			if not _pro(p) or rng.randf()<0.005:
				_start(p,rng,day)
				break

# The engine records actual simulated assisted kills in a private result
# channel. Evidence survives quitting cheats and does not rely on reports.
static func collect(c: Dictionary, rows: Dictionary, day: int, token: String) -> Array:
	if rows.is_empty(): return []
	var ledger: Dictionary = c.get("anticheat_evidence",{})
	c["anticheat_evidence"]=ledger
	var ready: Array = []
	for id in rows:
		if protected_account(c,str(id)): continue
		var accounts = load("res://scripts/faceit_accounts.gd")
		var person: Dictionary = accounts.owner(c,str(id))
		if _suspended(c,person,day): continue
		var record: Dictionary = rows[id]
		var kind := str(record.get("mode",""))
		var assisted := int(record.get("assisted",0))
		if not MODES.has(kind) or assisted<=0: continue
		var entry: Dictionary = ledger.get(id,{})
		# A processed conviction cannot count toward a new one. Only new
		# post-ban match events may start the next evidence episode.
		if entry.is_empty() or bool(entry.get("processed",false)):
			if day<int(person.get("_ac_banned_until",0)) or day<=int(entry.get("processed_day",-1)): continue
			if token in entry.get("tokens",[]): continue
			entry={"points":0,"matches":0,"first":day,"last":day,"tokens":[],"mode":kind,"accounts":[]}
		var tokens: Array = entry.get("tokens",[])
		if token in tokens: continue
		tokens.append(token)
		if tokens.size()>32: tokens.pop_front()
		entry["tokens"]=tokens
		entry["first"]=mini(int(entry.get("first",day)),day)
		entry["last"]=maxi(int(entry.get("last",day)),day)
		entry["matches"]=int(entry["matches"])+1
		entry["points"]=int(entry["points"])+clampi(1+floori(float(assisted)/8.0),1,3)
		entry["mode"]=kind
		ledger[id]=entry
		if confirmed(c,str(id),day): ready.append(str(id))
	return ready

static func confirmed(c: Dictionary, id: String, day: int) -> bool:
	if protected_account(c,id): return false
	var accounts = load("res://scripts/faceit_accounts.gd")
	if _suspended(c,accounts.owner(c,id),day): return false
	var e: Dictionary = c.get("anticheat_evidence",{}).get(id,{})
	if e.is_empty() or bool(e.get("processed",false)): return false
	var kind := str(e.get("mode",""))
	var first := int(e.get("first",day))
	var last := int(e.get("last",first))
	# A later review date is not a second day of actual evidence.
	return MODES.has(kind) and int(e.get("matches",0))>=2 and int(e.get("points",0))>=int(THRESHOLD[kind]) and first<last and last<=day

static func convict(c: Dictionary, p: Dictionary, id: String, day: int) -> int:
	if protected_identity(p) or protected_account(c,id) or not confirmed(c,id,day) or _suspended(c,p,day): return 0
	var entry: Dictionary = c.get("anticheat_evidence",{}).get(id,{})
	if entry.is_empty() or bool(entry.get("processed",false)): return 0
	var accounts = load("res://scripts/faceit_accounts.gd")
	var owner_id: String = accounts.owner_id(id)
	# One sanction covers the identity, including its alternate accounts.
	# Close every old evidence episode so it cannot produce a second ban.
	for key in c.get("anticheat_evidence",{}):
		if accounts.owner_id(str(key))==owner_id:
			c["anticheat_evidence"][key]["processed"]=true
			c["anticheat_evidence"][key]["processed_day"]=day
	var duration := 365 if _pro(p) else (90 if int(p.get("_ac_convictions",0))>0 else 45)
	p.erase("_ac_mode")
	p.erase("_ac_since")
	p["_ac_convictions"]=int(p.get("_ac_convictions",0))+1
	p["_ac_banned_until"]=day+duration
	p["_ac_return_checked"]=false
	return duration
