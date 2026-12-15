extends RefCounted
const Cuda = preload("res://scripts/cuda_hybrid.gd")
const ComputeScheduler = preload("res://scripts/compute_scheduler.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")

# Exact encounter sampler. The slice freezes each participant's mechanics,
# rhythm and contact weights before any combat event; only counts change.
static func hit_chance(p: float, other: float, population: int) -> float:
	var gap := p-other
	var clear := 1.0/(1.0+exp(-gap/25.0))
	var messy := 1.0/(1.0+exp(-gap/110.0))
	var contested := lerpf(0.45,0.55,clampf(float(population-2)/18.0,0.0,1.0))
	return lerpf(clear,messy,contested)

# Relative stopping power in mixed-loadout encounters. Apply to odds, not
# mechanics: even crowded/spawn-contested fights retain weapon differences.
# Abstract engagement contexts, averaged once per directed pair.
# Same weapon has exactly the original skill-only chance.
const LOADOUT_ODDS := {
	"AK-47":[1.0,1.0,1.0],
	"M4A1-S":[0.94,0.96,0.98],
	"M4A4":[1.04,0.95,0.92],
	"AWP":[0.85,1.55,2.10],
	"Desert Eagle":[0.68,0.52,0.44],
	"USP-S":[0.53,0.36,0.23],
	"Glock-18":[0.56,0.29,0.14]
}
const CONTEXT_WEIGHTS := [0.30,0.50,0.20]

static func weapon_hit_chance(p: float,other: float,population: int,weapon: String,enemy_weapon: String) -> float:
	var base := hit_chance(p,other,population)
	if weapon==enemy_weapon: return base
	var own: Array = LOADOUT_ODDS.get(weapon,LOADOUT_ODDS["AK-47"])
	var enemy: Array = LOADOUT_ODDS.get(enemy_weapon,LOADOUT_ODDS["AK-47"])
	var result := 0.0
	for i in range(CONTEXT_WEIGHTS.size()):
		var adjusted := base*float(own[i])
		result += float(CONTEXT_WEIGHTS[i])*adjusted/(adjusted+(1.0-base)*float(enemy[i]))
	return result

# Fixed reference mechanics, with the same weapon power and actual opponent
# strength used by combat. No player's own skill enters their expectation.
const RANK_REFERENCE_POWER := 65.0

# Opt-in until the exact native/fallback and release gates are approved.
# The shared script sampler remains the production default.
static var native_dm_enabled := false

static func native_available() -> bool:
	return ClassDB.class_exists(&"NRNativeRoundV1") and ClassDB.class_has_method(&"NRNativeRoundV1",&"dm_slice_v1")

static func _integer(value: Variant,lo: int,hi: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=float(lo) and float(value)<=float(hi) and floorf(float(value))==float(value)

# A private NPC-only slice has no human encounter dictionaries to publish.
# Prepare typed data without changing rows or counters; validate the entire
# result before committing any changes. On rejection restore the RNG state.
# The same reference expectation helper consumes the native contact ledger.
static func _prepare_native(rows: Array,fluctuating: Dictionary,prefix: Array[float],weights: Array[float],total_weight: float,events: int,rng: RandomNumberGenerator,counts: Dictionary,ranking: Variant) -> Dictionary:
	var n:=rows.size()
	if n<2 or n>64 or events<1 or events>1000000 or prefix.size()!=n or weights.size()!=n or not native_available(): return {}
	var rank_enabled: bool=ranking is Dictionary and n>=6
	var ids: Array=[]
	var seen: Dictionary={}
	var powers:=PackedFloat64Array()
	var weapons:=PackedStringArray()
	var types:=LOADOUT_ODDS.keys()
	var input:=PackedFloat64Array([n,events,total_weight,int(rank_enabled)])
	for i in range(n):
		var raw: Variant=rows[i]
		if not raw is Dictionary: return {}
		var row: Dictionary=raw
		var id: Variant=row.get("id")
		if not id is String or id=="you" or id.is_empty() or seen.has(id) or row.is_read_only(): return {}
		var counter: Variant=counts.get(id)
		if not counter is Array or counter.size()<3 or counter.is_read_only(): return {}
		var power: Variant=fluctuating.get(id)
		if not (power is int or power is float): return {}
		var weapon:=str(row.get("weapon","AK-47"))
		var slot:=types.find(weapon)
		if slot<0: return {}
		var tilted: bool=row.get("habit","")=="TILT"
		var streak: Variant=row.get("death_streak",0) if tilted else 0
		var worst: Variant=row.get("worst_streak",0) if tilted else 0
		if not _integer(streak,0,1000000000) or not _integer(worst,0,1000000000): return {}
		var sniper:=str(row.get("weapon",""))=="AWP"
		var rhythm_scale:=0.0005 if sniper else 0.002
		var hs_max:=0.25 if sniper else 0.90
		var hs:=clampf(float(row["hs_rate"])+float(row.get("rhythm",{}).get("modifier",0.0))*rhythm_scale,0.03,hs_max)
		seen[id]=true
		ids.append(id)
		powers.append(float(power))
		weapons.append(weapon)
		input.append_array(PackedFloat64Array([prefix[i],weights[i],float(power),slot,hs,int(tilted),int(streak),int(worst)]))
	return {"input":input,"ids":ids,"powers":powers,"weapons":weapons,"rank_enabled":rank_enabled,"state":rng.state}

static func _validate_native_result(raw_result: Variant,n: int,events: int,rank_enabled: bool) -> Dictionary:
	if not raw_result is PackedFloat64Array or raw_result.size()!=n*5+(n*n if rank_enabled else 0):
		return {}
	var result: PackedFloat64Array=raw_result
	var kills:=0
	var deaths:=0
	for i in range(n):
		var off:=i*5
		if not _integer(result[off],0,events) or not _integer(result[off+1],0,events) or not _integer(result[off+2],0,int(result[off])) or not _integer(result[off+3],0,1000000000+events) or not _integer(result[off+4],0,1000000000+events):
			return {}
		kills+=int(result[off])
		deaths+=int(result[off+1])
	if kills!=events or deaths!=events:
		return {}
	var contact_counts:=PackedInt32Array()
	if rank_enabled:
		contact_counts.resize(n*n)
		var total_contacts:=0
		for i in range(n*n):
			var value:=result[n*5+i]
			if not _integer(value,0,events) or (i%(n+1)==0 and value!=0):
				return {}
			contact_counts[i]=int(value)
			total_contacts+=int(value)
		if total_contacts!=events:
			return {}
	return {"result":result,"contacts":contact_counts}

static func _try_native(rows: Array,fluctuating: Dictionary,prefix: Array[float],weights: Array[float],total_weight: float,events: int,rng: RandomNumberGenerator,counts: Dictionary,ranking: Variant,weapon_power: Dictionary,wave_context: Dictionary={}) -> bool:
	var wave: bool=bool(wave_context.get("wave",false))
	var prepared: Dictionary=wave_context.get("prepared",{}) if wave else _prepare_native(rows,fluctuating,prefix,weights,total_weight,events,rng,counts,ranking)
	if prepared.is_empty() or int(prepared["state"])!=rng.state: return false
	var n:=rows.size()
	var rank_enabled: bool=prepared["rank_enabled"]
	var ids: Array=prepared["ids"]
	var powers: PackedFloat64Array=prepared["powers"]
	var weapons: PackedStringArray=prepared["weapons"]
	var input: PackedFloat64Array=prepared["input"]
	var saved_rng: int=rng.state
	var observe_cuda:=Cuda.available(Cuda.DM)
	var candidate: Dictionary=wave_context.get("candidate",{}) if wave and observe_cuda else {}
	# Explicit waves have already offered every independent input together.
	# The normal main-thread server loop observes asynchronously.
	if not wave and observe_cuda and OS.get_thread_caller_id()!=OS.get_main_thread_id() and ComputeScheduler.can_dispatch():
		candidate=Cuda.offer(Cuda.DM,input,saved_rng)
	var started: int=Time.get_ticks_usec() if observe_cuda else 0
	var raw_result: Variant
	if candidate.is_empty():
		raw_result=ClassDB.class_call_static(&"NRNativeRoundV1",&"dm_slice_v1",input,rng)
	else:
		raw_result=candidate["trace"]
	var checked:=_validate_native_result(raw_result,n,events,rank_enabled)
	if checked.is_empty() and not candidate.is_empty():
		# Retry the exact CPU native implementation before the script fallback.
		# No game counters or RNG state were committed by the rejected result.
		Cuda.reject(Cuda.DM)
		rng.state=saved_rng
		candidate={}
		observe_cuda=false
		raw_result=ClassDB.class_call_static(&"NRNativeRoundV1",&"dm_slice_v1",input,rng)
		checked=_validate_native_result(raw_result,n,events,rank_enabled)
	if checked.is_empty():
		rng.state=saved_rng
		return false
	var result: PackedFloat64Array=checked["result"]
	var contact_counts: PackedInt32Array=checked["contacts"]
	# The entire output passed the original native DM validator. Only now
	# publish the candidate RNG or enqueue the immutable CPU observation.
	if not candidate.is_empty():
		rng.state=int(candidate["state"])
	elif observe_cuda:
		var elapsed:=Time.get_ticks_usec()-started
		if wave:
			wave_context["observation"]={"input":input,"state":saved_rng,"trace":result,"next":rng.state,"cpu_us":elapsed}
		else:
			Cuda.observe(Cuda.DM,input,saved_rng,result,rng.state,elapsed)
	for i in range(n):
		var off:=i*5
		var counter: Array=counts[ids[i]]
		counter[0]+=int(result[off])
		counter[1]+=int(result[off+1])
		counter[2]+=int(result[off+2])
		var row: Dictionary=rows[i]
		if row.get("habit","")=="TILT":
			if result[off]+result[off+1]>0: row["death_streak"]=int(result[off+3])
			if result[off+1]>0: row["worst_streak"]=int(result[off+4])
	if rank_enabled: _rank_samples(ids,powers,weapons,contact_counts,ranking,weapon_power)
	return true


# The world coordinator calls this only after proving server/person independence.
# Every context belongs to a single worker; the outer array is read-only.
static func cuda_wave_enabled() -> bool:
	return native_dm_enabled and Cuda.mode!=0 and OS.get_environment("NR_CUDA_WAVES")=="1" and Cuda.available(Cuda.DM)

static func prepare_cuda_wave(packets: Array) -> Array:
	var contexts: Array=[]
	var jobs: Array=[]
	var slots: Array[int]=[]
	for i in range(packets.size()):
		var packet: Dictionary=packets[i]
		var prefix: Array[float]=packet["prefix"]
		var weights: Array[float]=packet["weights"]
		var prepared: Dictionary={}
		if not bool(packet["connected"]):
			prepared=_prepare_native(packet["rows"],packet["fluctuating"],prefix,weights,float(packet["total_weight"]),int(packet["events"]),packet["rng"],packet["counts"],packet["ranking"])
		contexts.append({"wave":true,"prepared":prepared,"candidate":{}})
		if not prepared.is_empty():
			jobs.append({"input":prepared["input"],"state":prepared["state"]})
			slots.append(i)
	if Cuda.mode==2 and not jobs.is_empty():
		var candidates:=Cuda.offer_wave(Cuda.DM,jobs)
		if candidates.size()==slots.size():
			for i in range(slots.size()): contexts[slots[i]]["candidate"]=candidates[i]
	return contexts

static func observe_cuda_wave(contexts: Array) -> void:
	var observations: Array=[]
	for context in contexts:
		var observation: Dictionary=context.get("observation",{})
		if not observation.is_empty(): observations.append(observation)
	if not observations.is_empty(): Cuda.observe_wave(Cuda.DM,observations)

static func ranking_expectation(weapon: String,enemy_weapon: String,enemy_power: float,population: int,weapon_power: Dictionary) -> float:
	return weapon_hit_chance(RANK_REFERENCE_POWER+float(weapon_power.get(weapon,0.0)),enemy_power,population,weapon,enemy_weapon)

# Same odds/HS arithmetic for the foreground and for the batch sampler.
# The foreground freezes inputs and consumes the original packet RNG only at
# accepted contacts. Settlement consumes the result, not a second roll.
class PacedRoll:
	var rng: RandomNumberGenerator
	var powers := PackedFloat64Array()
	var weapons := PackedStringArray()
	var heads := PackedFloat64Array()


static func _head_rate(row: Dictionary) -> float:
	var sniper := str(row.get("weapon",""))=="AWP"
	var rhythm_scale := 0.0005 if sniper else 0.002
	var hs_max := 0.25 if sniper else 0.90
	return clampf(float(row["hs_rate"])+float(row.get("rhythm",{}).get("modifier",0.0))*rhythm_scale,0.03,hs_max)


static func paced_roll(rows: Array, fluctuating: Dictionary, rng_seed: int) -> PacedRoll:
	var result := PacedRoll.new()
	result.rng = RandomNumberGenerator.new()
	result.rng.seed = rng_seed
	for row in rows:
		result.powers.append(float(fluctuating[row["id"]]))
		result.weapons.append(str(row.get("weapon","AK-47")))
		result.heads.append(_head_rate(row))
	return result


static func paced_contact(a: int, b: int, state: PacedRoll) -> int:
	var chance := weapon_hit_chance(state.powers[a],state.powers[b],state.powers.size(),state.weapons[a],state.weapons[b])
	var winner := a if state.rng.randf()<chance else b
	var loser := b if winner==a else a
	var headshot := int(state.rng.randf()<state.heads[winner])
	return (winner<<6)|(loser<<1)|headshot


# Only an actual disjoint receipt can bypass the directed chance cache.
# A generic caller may provide repeated/reversed contacts, which must keep
# the first sampled direction and its complement exactly as before.
static func _one_contact_per_member(pairs: PackedInt32Array,n: int) -> bool:
	if n>32 or pairs.size()*2>n: return false
	var used := 0
	for pair in pairs:
		var a := pair>>5
		var b := pair&31
		if a<0 or a>=n or b>=n or a==b: return false
		var both := (1<<a)|(1<<b)
		if (used&both)!=0: return false
		used |= both
	return true

static func roll(rows: Array, fluctuating: Dictionary, prefix: Array[float], weights: Array[float], total_weight: float, events: int, rng: RandomNumberGenerator, counts: Dictionary, connected: bool, encounters: Dictionary, slice_pairs: Dictionary, ranking: Variant = null, weapon_power: Dictionary = {}, wave_context: Dictionary={}, journey: Variant=null) -> void:
	var n := rows.size()
	if n<2 or events<=0: return
	if native_dm_enabled and not connected and _try_native(rows,fluctuating,prefix,weights,total_weight,events,rng,counts,ranking,weapon_power,wave_context): return
	var ids: Array = []
	var powers := PackedFloat64Array()
	var weapons := PackedStringArray()
	var headshots := PackedFloat64Array()
	var counters: Array = []
	var tilts: Array[bool] = []
	var humans: Array[bool] = []
	var paced: bool = connected and journey != null and journey.pairs.size() == events
	var paced_pairs: Variant = journey.pairs if paced else null
	var single_contact: bool = paced_pairs is PackedInt32Array and _one_contact_per_member(paced_pairs,n)
	var pre_scored: bool = paced and journey is Trail and journey.pre_scored
	# A live route is closed and validated by Minute.seal before any write.
	if pre_scored and (not single_contact or not journey.valid_results(n)): return
	var remaining: Array[float] = []
	var left_edges: Array[float] = []
	# Geometric contacts never use these aggregate sampling projections.
	if not paced:
		for j in range(n):
			remaining.append(total_weight-weights[j])
			left_edges.append(prefix[j]-weights[j])
	for row in rows:
		var id: Variant = row["id"]
		ids.append(id)
		humans.append(id=="you")
		powers.append(float(fluctuating[id]))
		weapons.append(str(row.get("weapon","AK-47")))
		if not pre_scored: headshots.append(_head_rate(row))
		counters.append(counts[id])
		tilts.append(row.get("habit","")=="TILT")
	# Lazy directed-pair cache: short slices need not calculate unused pairs.
	# Float64 preserves the original arithmetic, including asymmetric rounding.
	var kills := PackedInt64Array()
	var deaths := PackedInt64Array()
	var hs_counts := PackedInt64Array()
	kills.resize(n)
	deaths.resize(n)
	hs_counts.resize(n)
	var chances := PackedFloat64Array()
	if not single_contact:
		chances.resize(n*n)
		chances.fill(-1.0)
	var rank_enabled := ranking is Dictionary and n>=6
	var contact_counts := PackedInt32Array()
	var opponents := PackedInt32Array()
	if rank_enabled:
		if single_contact:
			opponents.resize(n)
			opponents.fill(-1)
		else:
			contact_counts.resize(n*n)
	for i in range(events):
		var a: int
		var b: int
		if paced:
			# One server with a human present. Only how and when people
			# encounter one another changes. Use the same combat math.
			a = paced_pairs[i] >> 5
			b = paced_pairs[i] & 31
		else:
			a = clampi(prefix.bsearch(rng.randf()*total_weight,false),0,n-1)
			var value := rng.randf()*remaining[a]
			var left := left_edges[a]
			if value>=left: value+=weights[a]
			b = clampi(prefix.bsearch(value,false),0,n-1)
			if b==a: b=(a+1)%n
		var pair := a*n+b
		if rank_enabled:
			if single_contact:
				opponents[a] = b
				opponents[b] = a
			else:
				contact_counts[pair] += 1
		var winner: int
		var loser: int
		var headshot: int
		if pre_scored:
			var code: int = journey.codes[i]
			winner = code>>6
			loser = (code>>1)&31
			headshot = code&1
		else:
			var chance: float
			if single_contact:
				chance = weapon_hit_chance(powers[a],powers[b],n,weapons[a],weapons[b])
			else:
				chance = chances[pair]
				if chance<0.0:
					chance=weapon_hit_chance(powers[a],powers[b],n,weapons[a],weapons[b])
					chances[pair]=chance
					chances[b*n+a]=1.0-chance
			winner = a if rng.randf()<chance else b
			loser = b if winner==a else a
			headshot = int(rng.randf()<headshots[winner])
			if paced: journey.codes[i] = (winner<<6)|(loser<<1)|headshot
		kills[winner]+=1
		deaths[loser]+=1
		if tilts[winner]: rows[winner]["death_streak"]=0
		if tilts[loser]:
			var row: Dictionary=rows[loser]
			var streak := int(row.get("death_streak",0))+1
			row["death_streak"]=streak
			row["worst_streak"]=maxi(int(row.get("worst_streak",0)),streak)
		hs_counts[winner]+=headshot
		if connected and (humans[winner] or humans[loser]):
			var contact := str(ids[loser] if humans[winner] else ids[winner])
			var encounter: Dictionary = encounters.get(contact,{"wins":0,"losses":0})
			var result_key := "wins" if humans[winner] else "losses"
			encounter[result_key]=int(encounter[result_key])+1
			encounters[contact]=encounter
			var own_win := int(humans[winner])
			var entry: Array=slice_pairs.get(contact,[0,0])
			entry[0]=int(entry[0])+own_win
			entry[1]=int(entry[1])+1-own_win
			slice_pairs[contact]=entry
	for j in range(n):
		var counter: Array = counters[j]
		counter[0]+=kills[j]
		counter[1]+=deaths[j]
		counter[2]+=hs_counts[j]

	# Only the optional money ladder consumes this output. No extra RNG calls,
	# and no weapon expectation calculation inside the encounter loop.
	if rank_enabled:
		if single_contact:
			_rank_single_contacts(ids,powers,weapons,opponents,ranking,weapon_power)
		else:
			_rank_samples(ids,powers,weapons,contact_counts,ranking,weapon_power)

static func _rank_single_contacts(ids: Array,powers: PackedFloat64Array,weapons: PackedStringArray,opponents: PackedInt32Array,ranking: Dictionary,weapon_power: Dictionary) -> void:
	var n := ids.size()
	for i in range(n):
		var enemy := opponents[i]
		var expected := 0.0
		var exposure := 0.0
		if enemy>=0:
			# The dense accumulator has exactly one count-1 term per
			# person, so the summation order cannot affect either value.
			var chance := ranking_expectation(weapons[i],weapons[enemy],powers[enemy],n,weapon_power)
			expected += chance
			exposure += 4.0*chance*(1.0-chance)
		ranking[ids[i]] = [expected,exposure]

static func _rank_samples(ids: Array,powers: PackedFloat64Array,weapons: PackedStringArray,contacts: PackedInt32Array,ranking: Dictionary,weapon_power: Dictionary) -> void:
	var n := ids.size()
	var types := LOADOUT_ODDS.keys()
	var slots := PackedInt32Array()
	for weapon in weapons: slots.append(maxi(0,types.find(weapon)))
	# Reference expectation depends on own weapon type and the actual enemy.
	# Cache at most seven probabilities per enemy, not one per encounter.
	var cache := PackedFloat64Array()
	cache.resize(types.size()*n)
	cache.fill(-1.0)
	var expected := PackedFloat64Array()
	var exposure := PackedFloat64Array()
	expected.resize(n)
	exposure.resize(n)
	for a in range(n):
		for b in range(a+1,n):
			var count := contacts[a*n+b]+contacts[b*n+a]
			if count<=0: continue
			var ab := slots[a]*n+b
			var ba := slots[b]*n+a
			if cache[ab]<0.0: cache[ab]=ranking_expectation(weapons[a],weapons[b],powers[b],n,weapon_power)
			if cache[ba]<0.0: cache[ba]=ranking_expectation(weapons[b],weapons[a],powers[a],n,weapon_power)
			var pa := cache[ab]
			var pb := cache[ba]
			expected[a]+=float(count)*pa
			expected[b]+=float(count)*pb
			exposure[a]+=float(count)*4.0*pa*(1.0-pa)
			exposure[b]+=float(count)*4.0*pb*(1.0-pb)
	for i in range(n): ranking[ids[i]]=[expected[i],exposure[i]]
