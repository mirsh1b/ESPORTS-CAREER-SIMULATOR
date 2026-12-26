extends RefCounted

const Batch=preload("res://scripts/simulation_batches.gd")

const LEGACY := 1
const CURRENT := 2
const FIELDS := ["impact_points","team_points","objective_points"]
const WEAPON_VALUE := {"PISTOL":0,"SMG":1,"RIFLE":2,"AWP":2}
const COMPONENTS := ["KPR","ADR","SURVIVAL","KAST","IMPACT","TEAMPLAY","OBJECTIVE"]

static func blank() -> Dictionary:
	return {"impact_points":0.0,"team_points":0.0,"objective_points":0.0}

# Read the actual chronological ledger, never the participant's identity or OVR.
static func round_contributions(events: Array, purchases: Array, winner: int) -> Array:
	var rows: Array=[]
	var weapons: Array[String]=["PISTOL","PISTOL","PISTOL","PISTOL","PISTOL","PISTOL","PISTOL","PISTOL","PISTOL","PISTOL"]
	for i in range(10): rows.append(blank())
	for buy in purchases:
		var i:=int(buy.get("player",-1))
		if i>=0 and i<10: weapons[i]=str(buy.get("weapon","PISTOL"))
	var alive: Array[int]=[5,5]
	var dead: Array[bool]=[false,false,false,false,false,false,false,false,false,false]
	var opening:=true
	var planted:=false
	for e in events:
		var i:=int(e.get("actor",-1))
		var j:=int(e.get("target",-1))
		if i<0 or i>=10 or dead[i]: continue
		var side:=int(i>=5)
		var rival:=1-side
		match str(e.get("type","")):
			"kill":
				if j<0 or j>=10 or dead[j] or int(j>=5)==side: continue
				var weight:=1.0
				if opening: weight+=0.30
				if bool(e.get("trade",false)):
					weight+=0.15
					rows[i]["team_points"]+=0.60
				# Context at the moment of the duel, not hindsight from the final score.
				if alive[side]==1 and alive[rival]>=2: weight+=0.30
				elif alive[side]>=alive[rival]+3: weight*=0.85
				if alive[side]+2<=alive[rival] and not planted and not opening: weight*=0.90
				var weapon:=str(e.get("weapon",weapons[i]))
				var gap:=int(WEAPON_VALUE.get(weapon,0))-int(WEAPON_VALUE.get(weapons[j],0))
				if gap>0: weight*=1.0-0.125*gap
				elif gap<0: weight*=1.0+0.075*(-gap)
				rows[i]["impact_points"]+=weight
				alive[rival]-=1
				dead[j]=true
				opening=false
			"assist","grenade","flash":
				if j>=0 and j<10 and not dead[j] and int(j>=5)!=side:
					rows[i]["team_points"]+=1.0 if e.get("type")=="flash" else clampf(float(e.get("damage",0))/55.0,0.0,1.0)
			"plant":
				if not planted:
					rows[i]["objective_points"]+=0.50 if side==winner else 0.35
					planted=true
			"defuse":
				if planted and side==winner: rows[i]["objective_points"]+=1.0
			"clutch":
				if side==winner: rows[i]["impact_points"]+=0.35
	return rows

# Private round scratch for the same three ordered contribution columns.
# No row Dictionary, gameplay decisions, float rounding or RNG change.
# Compare this result to round_contributions whenever the scoring rules move.
static func round_contributions_flat(events: Array,purchases: Array,winner: int,rows: PackedFloat64Array) -> PackedFloat64Array:
	if rows.size()!=30: rows.resize(30)
	rows.fill(0.0)
	var weapons:=PackedInt32Array([0,0,0,0,0,0,0,0,0,0])
	for buy in purchases:
		var i:=int(buy.get("player",-1))
		if i>=0 and i<10: weapons[i]=int(WEAPON_VALUE.get(str(buy.get("weapon","PISTOL")),0))
	var alive: Array[int]=[5,5]
	var dead:=0
	var opening:=true
	var planted:=false
	for e in events:
		var i:=int(e.get("actor",-1))
		var j:=int(e.get("target",-1))
		if i<0 or i>=10 or (dead&(1<<i))!=0: continue
		var side:=int(i>=5)
		var rival:=1-side
		var kind:=str(e.get("type",""))
		match kind:
			"kill":
				if j<0 or j>=10 or (dead&(1<<j))!=0 or int(j>=5)==side: continue
				var weight:=1.0
				if opening: weight+=0.30
				if bool(e.get("trade",false)):
					weight+=0.15
					rows[10+i]+=0.60
				if alive[side]==1 and alive[rival]>=2: weight+=0.30
				elif alive[side]>=alive[rival]+3: weight*=0.85
				if alive[side]+2<=alive[rival] and not planted and not opening: weight*=0.90
				var weapon:=int(WEAPON_VALUE.get(str(e["weapon"]),0)) if e.has("weapon") else weapons[i]
				var gap:=weapon-weapons[j]
				if gap>0: weight*=1.0-0.125*gap
				elif gap<0: weight*=1.0+0.075*(-gap)
				rows[i]+=weight
				alive[rival]-=1
				dead|=1<<j
				opening=false
			"assist","grenade","flash":
				if j>=0 and j<10 and (dead&(1<<j))==0 and int(j>=5)!=side:
					rows[10+i]+=1.0 if e.get("type")=="flash" else clampf(float(e.get("damage",0))/55.0,0.0,1.0)
			"plant":
				if not planted:
					rows[20+i]+=0.50 if side==winner else 0.35
					planted=true
			"defuse":
				if planted and side==winner: rows[20+i]+=1.0
			"clutch":
				if side==winner: rows[i]+=0.35
	return rows

# LIVE has ten private rows. Wait for the ordinary K/D, damage and KAS
# counters, then score the completed round once, before chat and incidents.
# An older payload or any unexpected input leaves the board untouched.
static func live_board(board: Array,events: Array,buys: Array,winner: int,rounds: int) -> PackedFloat64Array:
	if not Batch.enabled or not Batch.clock_batches or CURRENT!=2: return PackedFloat64Array()
	var values:=Batch.run(board,[Batch.LIVE_BOARD,events,buys,winner,rounds])
	return values if values.size()==40 else PackedFloat64Array()

# Fixed calibration anchors from V4 neutral/ordinary matches; no lobby-based
# normalization, no rating ceiling. Objective credit has diminishing returns
# because the same designated planter can act in every T-side round.
static func components(row: Dictionary, rounds: int) -> Array[float]:
	if rounds<=0: return [0.0,0.0,0.0,0.0,0.0,0.0,0.0]
	var n:=float(rounds)
	var kpr:=float(row.get("kills",0))/n
	var dpr:=float(row.get("deaths",0))/n
	var adr:=float(row.get("damage",0))/n
	var kast:=clampf(float(row.get("kas",0))/n,0.0,1.0)
	var impact:=float(row.get("impact_points",0.0))/n
	var team:=float(row.get("team_points",0.0))/n
	var objective:=maxf(0.0,float(row.get("objective_points",0.0))/n)
	return [0.25*kpr/0.68,0.20*adr/68.0,0.15*clampf(1.0-dpr,0.0,1.0)/0.32,0.10*kast/0.63,0.15*impact/0.71,0.10*team/0.23,0.20*objective/(objective+0.12)]

static func calculate(row: Dictionary, rounds: int) -> float:
	if rounds<=0: return 0.0
	# Same component formulas and left-to-right accumulation as components().
	# The scoreboard uses this hot path ten times per round; do not allocate
	# a seven-element typed array when no component breakdown is requested.
	var n:=float(rounds)
	var kpr:=float(row.get("kills",0))/n
	var dpr:=float(row.get("deaths",0))/n
	var adr:=float(row.get("damage",0))/n
	var kast:=clampf(float(row.get("kas",0))/n,0.0,1.0)
	var impact:=float(row.get("impact_points",0.0))/n
	var team:=float(row.get("team_points",0.0))/n
	var objective:=maxf(0.0,float(row.get("objective_points",0.0))/n)
	var total:=0.0
	total+=0.25*kpr/0.68
	total+=0.20*adr/68.0
	total+=0.15*clampf(1.0-dpr,0.0,1.0)/0.32
	total+=0.10*kast/0.63
	total+=0.15*impact/0.71
	total+=0.10*team/0.23
	total+=0.20*objective/(objective+0.12)
	return snappedf(maxf(0.0,total),0.01)

# Optional packed C++ arithmetic; old binaries and unsupported inputs use
# the identical established rating function for every participant.
static func calculate_board(board: Array,rounds: int) -> PackedFloat64Array:
	var out:=PackedFloat64Array()
	if rounds>0 and OS.get_environment("NR_ENABLE_NATIVE_BATCH_RATING")=="1" and ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"compute"):
		var packet:=PackedFloat64Array([rounds])
		for key in ["kills","deaths","damage","kas","impact_points","team_points","objective_points"]:
			for row in board: packet.append(float(row.get(key,0.0)))
		var values: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",6,packet)
		if values is PackedFloat64Array and values.size()==board.size():
			var valid:=true
			for value in values:
				if not valid_number(value): valid=false
			if valid: return values
	for row in board: out.append(calculate(row,rounds))
	return out

# Invalid or future metadata is not evidence that a map used either formula.
static func valid_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0

static func valid_count(value: Variant, limit: float=1000000000.0) -> bool:
	return valid_number(value) and float(value)<=limit and float(value)==floorf(float(value))

static func recorded_version(row: Dictionary) -> int:
	var raw: Variant=row.get("rating_model_version",LEGACY)
	return int(raw) if valid_number(raw) and float(raw) in [1.0,2.0] else 0

# Existing gameplay consumers retain their legacy fallback; archive statistics
# use recorded_version so unknown versions are never silently counted as V1.
static func version_of(row: Dictionary) -> int:
	return maxi(LEGACY,recorded_version(row))

static func copy_evidence(target: Dictionary, row: Dictionary) -> void:
	var version:=recorded_version(row)
	if row.has("rating_model_version"): target["rating_model_version"]=version
	if version!=CURRENT: return
	for field in FIELDS:
		if valid_number(row.get(field)): target[field]=float(row[field])
		else: target.erase(field)

static func _valid_record(raw: Variant) -> bool:
	return raw is Dictionary and valid_count(raw.get("matches")) and valid_number(raw.get("rating_sum")) and valid_number(raw.get("best_rating"))

# Migrate only truly unversioned totals. If a version ledger exists but is
# damaged, retain its valid records and do not invent a historical split.
static func rating_records(bucket: Dictionary) -> Dictionary:
	if bucket.has("rating_records"):
		var raw: Variant=bucket["rating_records"]
		var records: Dictionary={}
		if raw is Dictionary:
			for key in ["1","2"]:
				if _valid_record(raw.get(key)): records[key]=raw[key]
		return records
	var legacy: Dictionary={"matches":bucket.get("matches",0),"rating_sum":bucket.get("rating_sum",0.0),"best_rating":bucket.get("best_rating",0.0)}
	return {"1":legacy} if _valid_record(legacy) else {}

# Must be called before the aggregate match count/sum increments.
static func record_rating(bucket: Dictionary, row: Dictionary) -> void:
	var records:=rating_records(bucket)
	bucket["rating_records"]=records
	var version:=recorded_version(row)
	if version==0 or not valid_number(row.get("rating")): return
	var key:=str(version)
	var record: Dictionary=records.get(key,{"matches":0,"rating_sum":0.0,"best_rating":0.0}).duplicate()
	var rating:=float(row["rating"])
	record["matches"]=int(record["matches"])+1
	record["rating_sum"]=float(record["rating_sum"])+rating
	record["best_rating"]=maxf(float(record["best_rating"]),rating)
	records[key]=record
