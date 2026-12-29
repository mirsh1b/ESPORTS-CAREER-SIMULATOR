extends RefCounted

const NpcPages=preload("res://scripts/npc_history_pages.gd")
const Special = preload("res://scripts/special_npc.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const MECHANICS = ["aim", "reaction", "spray", "movement", "crosshair"]
const MENTAL = ["game_sense", "positioning", "utility", "communication", "clutch"]
const ROLES = ["RIFLER", "ENTRY", "SUPPORT", "AWP", "IGL"]
const MAPS = ["MIRAGE", "INFERNO", "ANCIENT", "NUKE", "ANUBIS"]
const Dates = preload("res://scripts/career_dates.gd")
const CreationBirth = preload("res://scripts/career_creation_birth.gd")
const AgeModel = preload("res://scripts/age_model.gd")
const EPOCH := Dates.EPOCH
const START_AGE := CreationBirth.START_AGE
const MAX_OVR := 99.0
const YEAR_DAYS := 365.2425
const DAILY_PRACTICE_LIMIT := 10.0
const NPC_DAILY_PRACTICE_LIMIT := 5.6
const PLAYER_GROWTH_MULTIPLIER := 0.40
const FULL_QUALITY_BUDGET := 6.0
const NPC_FULL_QUALITY_BUDGET := 3.2
const LATE_SESSION_FACTOR := 0.65
const MATCH_OVERFLOW_LIMIT := 5.0
const MATCH_OVERFLOW_RATES := [0.30,0.18,0.10,0.07,0.04,0.03,0.02]
const MATCH_SOURCES := ["FACEIT","TEAM","TRIAL","TOURNAMENT","AMATEUR"]
const SOURCE_UNITS := {"FOCUS":1.0,"ROLE":0.9,"FACEIT":0.8,"TEAM":0.95,"TRIAL":0.85,"TOURNAMENT":1.0,"AMATEUR":0.85,"AIM_DUEL":0.18,"DEATHMATCH":0.045}
const TALENT_VERSION := 4
const Nicknames = preload("res://scripts/npc_nicknames.gd")
const Birthdays = preload("res://scripts/real_player_birthdays.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
const AthleteLife = preload("res://scripts/athlete_life.gd")
const ElitePotential = preload("res://scripts/elite_potential.gd")
const GenerationBlueprint = preload("res://scripts/generation_blueprint.gd")

# Authored veterans may have a talent class without a signature rookie progression.
# Account aliases never receive their own talent lottery.
static func talent_class(identity: String) -> String:
	if identity == "you":
		return "PLAYER"
	var stream := Streamers.roster_profile(identity)
	if not stream.is_empty():
		return str(stream["talent"])
	var slot := absi(identity.hash()) % 1000
	if identity.begins_with("npc_") and identity.trim_prefix("npc_").is_valid_int():
		var number := int(identity.trim_prefix("npc_"))
		if number < 1000:
			var reference: Dictionary=Nicknames.REAL_PROFILES.get(identity,{})
			if reference.has("talent"): return str(reference["talent"])
			if Nicknames.GENIUSES.has(identity): return "PRODIGY"
			if number in Nicknames.TALENT_IDS: return "TALENT"
			if number in Nicknames.PROMISING_IDS: return "PROMISING"
			return "ORDINARY"
	if identity.begins_with("npc_") and identity.trim_prefix("npc_").is_valid_int():
		slot = (int(identity.trim_prefix("npc_")) * 613 + 397) % 1000
	# Reserve five fixed roster slots without changing the total population.
	var remap := {787:0,400:1,852:2,304:3,917:4,0:787,1:400,2:852,3:304,4:917}
	if identity.begins_with("npc_") and identity.trim_prefix("npc_").is_valid_int():
		slot = int(remap.get(slot,slot))
	elif slot<5:
		slot = 100
	if slot < 5:
		# New generations retain a rare chance to produce a true prodigy.
		return "PRODIGY" if identity.begins_with("npc_") and identity.trim_prefix("npc_").is_valid_int() else "TALENT"
	if slot < 25:
		return "TALENT"
	if slot < 100:
		return "PROMISING"
	return "ORDINARY"

const _TALENT_RATE := {"PRODIGY":1.45,"TALENT":1.20,"PROMISING":1.05,"ORDINARY":0.80,"PLAYER":1.0}

static func talent_rate(data: Dictionary) -> float:
	return float(_TALENT_RATE.get(data.get("talent_class","ORDINARY"),0.80))

# The visible prospect badge is rarer than the broad internal PROMISING class.
# For the original 1000 NPCs: 25 natural talents + 25 hard-working prospects.
# Derived from identity and existing development, so old saves need no reroll.
static func prospect_kind(profile: Dictionary) -> String:
	var id := str(profile.get("id",""))
	if id.is_empty() or id=="you":
		return ""
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size()==4:
			id = "npc_"+parts[2]
	var data: Variant = profile.get("development",{})
	if not data is Dictionary:
		return ""
	var kind := str(data.get("talent_class",""))
	if Special.is_identity(id) and kind=="PRODIGY" and not bool(profile.get("is_alias",false)): return "GENIUS"
	if kind in ["TALENT","PRODIGY"]:
		return "TALENT"
	if kind!="PROMISING":
		return ""
	var number := id.trim_prefix("npc_")
	if id.begins_with("npc_") and number.is_valid_int() and int(number)<1000:
		var position: int = Nicknames.PROMISING_IDS.find(int(number))
		return "WORKER" if position>=0 and position<25 else ""
	return "WORKER" if posmod((id+"/worker-v1").hash(),3)==0 else ""

static func prospect_label(kind: String, language: String) -> String:
	if kind=="GENIUS": return "Гений" if language=="ru" else "Genius"
	if kind=="TALENT":
		return "Талант" if language=="ru" else "Talent"
	if kind=="WORKER":
		return "Потенциальный талант" if language=="ru" else "Potential talent"
	return ""

static func prospect_hint(kind: String, language: String) -> String:
	if kind=="GENIUS": return "Состоявшийся гений-одиночка: выдающаяся механика, ограниченный возрастом рост." if language=="ru" else "Established solo genius: exceptional mechanics, age-limited growth."
	if kind=="TALENT":
		return "Быстрее учится, но может растерять потенциал. Знакомство может пригодиться." if language=="ru" else "Learns faster but may waste potential. Worth getting to know."
	if kind=="WORKER":
		return "Редкий трудолюбивый игрок: растёт за счёт тренировок, но успех не гарантирован." if language=="ru" else "Rare hard worker: improves through training, but success is not guaranteed."
	return ""

static func prospect_color(kind: String) -> Color:
	return Color("#dba5ff") if kind=="GENIUS" else (Color("#f4bd63") if kind=="TALENT" else Color("#81cbb2"))

# A prospect has an individual deterministic trajectory, including a chance
# of a longer slump. No extra random rolls on reopening a page or loading a save.
static func prospect_phase(profile: Dictionary, day: int) -> String:
	if Special.is_identity(str(profile.get("id",""))): return "NORMAL"
	if prospect_kind(profile).is_empty():
		return "NORMAL"
	var id := str(profile.get("generation_v2",{}).get("seed",profile.get("id","")))
	var rng := RandomNumberGenerator.new()
	rng.seed = (id+"/prospect-offset-v1").hash()
	var offset := rng.randi_range(0,83)
	var adjusted := maxi(0,day-(int(profile.get("debut_day",1)) if profile.has("generation_v2") else 1))+offset
	var era := floori(float(adjusted)/720.0)
	rng.seed = (id+"/prospect-era-v1/"+str(era)).hash()
	var prolonged := rng.randf()<0.20
	var onset := rng.randi_range(90,360)
	var duration := rng.randi_range(150,300)
	if prolonged and posmod(adjusted,720)>=onset and posmod(adjusted,720)<onset+duration:
		return "SETBACK"
	rng.seed = (id+"/prospect-phase-v1/"+str(floori(float(adjusted)/84.0))).hash()
	var roll := rng.randf()
	if roll<0.14:
		return "SETBACK"
	return "FOCUSED" if roll<0.58 else "NORMAL"

static func prospect_growth(profile: Dictionary, day: int) -> float:
	if Special.is_identity(str(profile.get("id",""))): return 0.35
	var kind := prospect_kind(profile)
	if kind.is_empty():
		return 1.0
	var phase := prospect_phase(profile,day)
	if phase=="SETBACK":
		return 0.18
	var base := 1.65 if kind=="TALENT" else 1.12
	return base*(1.20 if phase=="FOCUSED" else 1.0)

static func prospect_training_bonus(profile: Dictionary, day: int) -> int:
	if Special.is_identity(str(profile.get("id",""))): return -15
	var kind := prospect_kind(profile)
	if kind.is_empty():
		return 0
	var phase := prospect_phase(profile,day)
	if phase=="SETBACK":
		return -38
	return (24 if kind=="WORKER" else 5)+(8 if phase=="FOCUSED" else 0)

# Motivation slumps cause recoverable rust, not unlimited permanent erosion.
# Prime-age established players are more resilient; aging/injuries are separate.
static func prospect_rust(data: Dictionary) -> Dictionary:
	var rust: Dictionary = data.get("prospect_rust",{}) if data.get("prospect_rust",{}) is Dictionary else {}
	data["prospect_rust"]=rust
	return rust

static func prospect_daily_decay(profile: Dictionary, day: int) -> void:
	if prospect_phase(profile,day)!="SETBACK":
		return
	var data: Dictionary = profile["development"]
	if int(data.get("prospect_decay_day",-1))>=day: return
	data["prospect_decay_day"]=day
	var established := bool(data.get("signature_initialized_v3",false))
	var rust := prospect_rust(data)
	var cap := 1.5 if established else 3.0
	for key in MECHANICS:
		var old := float(data["attributes"][key])
		var held := clampf(float(rust.get(key,0.0)),0.0,cap)
		var loss := minf(0.006 if established else 0.018,cap-held)
		var next := snappedf(maxf(1.0,old-loss),0.001)
		data["attributes"][key]=next
		rust[key]=held+maxf(0.0,old-next)
	profile["skill"] = overall(data)

static func _recover_prospect_rust(profile: Dictionary,data: Dictionary,quality: float) -> void:
	if prospect_phase(profile,int(data.get("age_day",1)))=="SETBACK": return
	var rust := prospect_rust(data)
	var rate := (0.045 if bool(data.get("signature_initialized_v3",false)) else 0.035)*quality
	for key in MECHANICS:
		var held := maxf(0.0,float(rust.get(key,0.0)))
		if held<=0.0001: continue
		var old := float(data["attributes"][key])
		var recovery := minf(held,minf(rate,maxf(0.0,attribute_limit(data,key)-old)))
		var budget := AgeModel.growth_budget(data,MECHANICS+MENTAL)
		var next := _bounded_growth(old,old+recovery,attribute_limit(data,key))
		if next-old>budget:
			next=old+floorf(budget*1000.0)/1000.0
		data["attributes"][key]=next
		rust[key]=maxf(0.0,held-maxf(0.0,next-old))

# Correct the old initialization's random placeholder age. Existing careers
# do not get reset: compensate only documented legacy setback loss gradually.
static func _migrate_signature_progress(profile: Dictionary,data: Dictionary,identity: String) -> void:
	var id := identity if not identity.is_empty() else str(profile.get("id",""))
	if not Nicknames.GENIUSES.has(id) or bool(data.get("signature_progress_v1",false)): return
	data["signature_progress_v1"]=true
	var day := int(data.get("age_day",1))
	if day<=1 or int(data.get("age",0))>26 or profile.has("retired_day"): return
	var star: Dictionary=Nicknames.GENIUSES[id]
	var lost := 0.0
	for past in range(1,mini(day,3651)):
		if prospect_phase(profile,past)=="SETBACK": lost+=0.018
	var rust := prospect_rust(data)
	for i in range(MECHANICS.size()):
		var key: String=MECHANICS[i]
		var deficit := maxf(0.0,float(star["start"][i])-float(data["attributes"][key]))
		rust[key]=maxf(float(rust.get(key,0.0)),minf(lost,minf(deficit,3.0)))

static func match_prospect(lobby: Dictionary, id: String) -> String:
	for side in ["ours","theirs"]:
		for player in lobby.get(side,[]):
			if player is Dictionary and str(player.get("id",""))==id:
				return prospect_kind(player)
	return ""

# Hard limits are independent of Elo. Each identity gets a fixed specialty order.
const NPC_LIMITS = {"ORDINARY":89.0,"PROMISING":93.0,"TALENT":97.0,"PRODIGY":98.4}
const SPECIALTY_OFFSETS = [-12.0,-9.0,-7.0,-5.0,-3.0,-1.0,0.0,2.0,4.0,6.0]

static func attribute_limit(data: Dictionary, key: String) -> float:
	var caps: Dictionary = data.get("attribute_caps",{}) if data.get("attribute_caps",{}) is Dictionary else {}
	var value: Variant = caps.get(key,MAX_OVR)
	return clampf(float(value),1.0,100.0) if _finite_number(value) else MAX_OVR

# Depth calibration runs after the generic role seed. Correct the lost
# specialization once, keeping a veteran's earned gains and age-related loss.
static func calibrate_pro_specialty(p: Dictionary, data: Dictionary, fresh: bool) -> void:
	var id := str(p.get("id",""))
	var ref: Dictionary=Nicknames.REAL_PROFILES.get(id,{})
	if not ref.has("talent") or p.get("is_alias",false) or p.has("generation_v2"): return
	p["npc_category"]=ref["category"]
	p.erase("pre_club_category")
	if data.is_empty() or data.get("pro_specialty_v1",false): return
	var role := str(ref["role"])
	var scores: Dictionary=p.get("role_skills",{})
	var previous_cap := role_limit(data,true)
	data["talent_class"]=ref["talent"]
	data["signature_style"]=ref["signature_style"]
	data["potential"]=maxf(float(data.get("potential",0.0)),float(ref["potential"]))
	if p.get("career_life") is Dictionary: p["career_life"]["talent"]=talent_rate(data)
	if p.get("preferred_role")==role and scores.has(role):
		var target := minf(role_limit(data,true),float(ElitePotential.DEPTH[id])+9.0)
		var old := float(scores[role])
		var deficit := 0.0 if fresh else maxf(0.0,previous_cap-old)
		scores[role]=snappedf(maxf(old,target-deficit),0.001)
	data["pro_specialty_v1"]=true

static func role_limit(data: Dictionary, preferred: bool) -> float:
	if data.get("talent_class","PLAYER") == "PLAYER":
		return MAX_OVR
	var kind := str(data.get("talent_class","ORDINARY"))
	var maximum: float = {"ORDINARY":89.0,"PROMISING":93.0,"TALENT":97.0,"PRODIGY":99.0}.get(kind,89.0)
	return minf(maximum,float(data.get("potential",70.0)) + (6.0 if preferred else 0.0))

static func map_limit(data: Dictionary) -> float:
	if data.get("talent_class","PLAYER") == "PLAYER":
		return MAX_OVR
	return minf(float(NPC_LIMITS.get(data.get("talent_class","ORDINARY"),89.0)),float(data.get("potential",70.0))+5.0)

static func _talent_schema(data: Dictionary, profile: Dictionary, identity: String) -> void:
	var special_id := identity if not identity.is_empty() else str(profile.get("id",""))
	if Special.is_identity(special_id):
		var first := not bool(data.get("evil_arthas_v1",false))
		var migrate_arc := not bool(data.get("arthas_arc_v2",false))
		if migrate_arc:
			var arc_day: int=clampi(int(data.get("arthas_arc_elapsed",0)),0,Special.ARC_DAYS)
			var arc_values: Array=Special.arc_attributes(arc_day)
			var arc_keys: Array=MECHANICS+MENTAL
			var arc_caps: Dictionary={}
			for i in range(arc_keys.size()):
				data["attributes"][arc_keys[i]]=arc_values[i]
				arc_caps[arc_keys[i]]=arc_values[i]
			data["attribute_caps"]=arc_caps
			data["arthas_arc_elapsed"]=arc_day
			data["arthas_arc_v2"]=true
		var special_keys: Array=MECHANICS+MENTAL
		var special_caps := {}
		# The daily tick owns the phase caps. UI/match snapshots only read them.
		var old_caps: Dictionary=data.get("attribute_caps",{}) if data.get("attribute_caps",{}) is Dictionary else {}
		var fallback: Array=Special.arc_attributes(int(data.get("arthas_arc_elapsed",0))) if old_caps.size()!=special_keys.size() else []
		for i in range(special_keys.size()):
			var key: String=special_keys[i]
			var cap: float=float(old_caps.get(key,Special.CAPS[i])) if data.has("arthas_arc_elapsed") and fallback.is_empty() else (float(fallback[i]) if data.has("arthas_arc_elapsed") else float(Special.CAPS[i]))
			if first: cap=float(Special.START[i])
			special_caps[key]=cap
			data["attributes"][key]=Special.START[i] if first else minf(float(data["attributes"][key]),cap)
		data["potential"]=Special.POTENTIAL
		data["talent_class"]="PRODIGY"
		data["attribute_caps"]=special_caps
		data["talent_version"]=TALENT_VERSION
		data["signature_style"]="Independent clutch genius"
		data["evil_arthas_v1"]=true
		if first:
			data["arthas_arc_elapsed"]=0
			data["consistency"]=Special.CONSISTENCY_START
			profile["preferred_role"]="RIFLER"
			profile["role_skills"]=Special.ROLE_START.duplicate(true)
			data["maps"]=Special.MAP_START.duplicate(true)
		var rebalance_v3 := not bool(data.get("arthas_balance_v3",false))
		if rebalance_v3:
			var balance_day := clampi(int(data.get("arthas_arc_elapsed",0)),0,Special.ARC_DAYS)
			var balance_values: Array=Special.arc_attributes(balance_day)
			var balance_caps: Dictionary={}
			for i in range(special_keys.size()):
				var key: String=special_keys[i]
				var cap: float=float(balance_values[i])
				data["attributes"][key]=minf(float(data["attributes"][key]),cap)
				balance_caps[key]=cap
			data["attribute_caps"]=balance_caps
			var role_skills: Dictionary=profile.get("role_skills",{}) if profile.get("role_skills",{}) is Dictionary else {}
			for role in Special.ROLE_START:
				var role_cap: float=float(Special.ROLE_START[role])
				role_skills[role]=minf(float(role_skills.get(role,role_cap)),role_cap)
			profile["role_skills"]=role_skills
			var maps: Dictionary=data.get("maps",{}) if data.get("maps",{}) is Dictionary else {}
			for map_name in Special.MAP_START:
				var map_cap: float=float(Special.MAP_START[map_name])
				maps[map_name]=minf(float(maps.get(map_name,map_cap)),map_cap)
			data["maps"]=maps
			data["consistency"]=minf(float(data.get("consistency",Special.CONSISTENCY_START)),float(Special.CONSISTENCY_START))
			data["arthas_balance_v3"]=true
		# Re-apply the authored curve to saves that already completed v3.
		# Changing the peak constants alone would otherwise wait for the next
		# game day, or leave a completed arc at its previous 99 OVR forever.
		var rebalance_v4 := not bool(data.get("arthas_balance_v4",false))
		if rebalance_v4:
			var balance_day_v4 := clampi(int(data.get("arthas_arc_elapsed",0)),0,Special.ARC_DAYS)
			var balance_values_v4: Array=Special.arc_attributes(balance_day_v4)
			var balance_caps_v4: Dictionary={}
			for i in range(special_keys.size()):
				var key: String=special_keys[i]
				var cap: float=float(balance_values_v4[i])
				data["attributes"][key]=minf(float(data["attributes"][key]),cap)
				balance_caps_v4[key]=cap
			data["attribute_caps"]=balance_caps_v4
			data["potential"]=Special.POTENTIAL
			data["arthas_balance_v4"]=true
		# Historical peak is a career maximum, so clamp it to the highest point
		# the revised curve has reached so far (not to today's declining OVR).
		var rebalance_v5 := not bool(data.get("arthas_balance_v5",false))
		if rebalance_v5:
			var balance_day_v5 := clampi(int(data.get("arthas_arc_elapsed",0)),0,Special.ARC_DAYS)
			var peak_values_v5: Array=Special.arc_attributes(mini(balance_day_v5,Special.PEAK_DAY))
			var arc_peak_v5 := 0.0
			for value in peak_values_v5: arc_peak_v5+=float(value)
			arc_peak_v5=snappedf(arc_peak_v5/float(peak_values_v5.size()),0.1)
			var previous_peak: Variant=data.get("peak_ovr",arc_peak_v5)
			var previous_peak_value := float(previous_peak) if _finite_number(previous_peak) else arc_peak_v5
			data["peak_ovr"]=minf(previous_peak_value,arc_peak_v5)
			data["arthas_balance_v5"]=true
		for map_name in MAPS:
			data["maps"][map_name]=minf(float(data["maps"][map_name]),map_limit(data))
		return
	var generation: Dictionary = profile.get("generation_v2",{}) if profile.get("generation_v2",{}) is Dictionary else {}
	if int(generation.get("version",0))==2:
		if not data.get("attribute_caps") is Dictionary:
			data["attribute_caps"]={}
		GenerationBlueprint.apply(data,generation,MECHANICS+MENTAL)
		data["talent_version"]=TALENT_VERSION
		return
	if _finite_number(data.get("talent_version")) and int(data["talent_version"]) == TALENT_VERSION and data.get("attribute_caps",{}) is Dictionary:
		var existing_caps: Dictionary = data.get("attribute_caps",{})
		var valid_caps := str(data.get("talent_class","")) in ["PLAYER","ORDINARY","PROMISING","TALENT","PRODIGY"] and existing_caps.size()==10
		for key in MECHANICS+MENTAL:
			var cap: Variant = existing_caps.get(key)
			if not _finite_number(cap) or float(cap)<1.0 or float(cap)>100.0:
				valid_caps = false
		# Only the four athlete profiles need the new talent migration. Keep all other saved caps untouched.
		if valid_caps and not (AthleteLife.DATA.has(special_id) and str(data.get("talent_class",""))!="TALENT"):
			return
	var id := identity if not identity.is_empty() else str(profile.get("id","you"))
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size()>=4:
			id = "npc_"+parts[2]
	var kind := talent_class(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = (id + "/potential-v1").hash()
	var current := overall(data)
	var reference: Dictionary = Nicknames.REAL_PROFILES.get(id,{})
	if reference.is_empty():
		reference = Streamers.lookup_profile(id)
	var first_reference := not reference.is_empty() and not bool(data.get("real_profile_v1",false))
	if AthleteLife.DATA.has(id) and data.has("age_model_v1"):
		# Existing careers keep earned attributes, roles and maps, even if a legacy marker is absent.
		first_reference = false
	var legend: Dictionary = reference.get("legend_stats",{})
	if first_reference:
		current = float(reference["base"])
	var ceiling := 99.0
	match kind:
		"ORDINARY": ceiling = clampf(current + rng.randf_range(8.0,24.0),42.0,82.0)
		"PROMISING": ceiling = rng.randf_range(83.0,88.0)
		"TALENT": ceiling = rng.randf_range(89.0,94.0)
		"PRODIGY": ceiling = rng.randf_range(96.0,98.0)
	if not legend.is_empty():
		ceiling = float(legend["potential"])
	if reference.has("potential") and _finite_number(reference["potential"]):
		ceiling = clampf(float(reference["potential"]),maxf(current,1.0),99.0)
	var caps := {}
	var star: Dictionary = Nicknames.GENIUSES.get(id,{})
	if not star.is_empty():
		ceiling = 98.0
	var keys: Array = MECHANICS+MENTAL
	var shift := absi((id+"/specialty").hash())%10
	var reference_role := str(reference.get("role","RIFLER"))
	var role_bias: Array = {"RIFLER":[7,0,7,0,7,-2,-1,-5,-5,2],"ENTRY":[6,7,3,7,2,-3,-5,-4,-5,-3],"AWP":[5,8,-9,0,6,3,5,-4,-4,4],"SUPPORT":[-3,-4,-3,-2,-2,4,5,8,7,1],"IGL":[-6,-6,-5,-4,-2,9,6,6,10,2]}.get(reference_role,[])
	var specialty_order: Array = range(10)
	if not reference.is_empty():
		specialty_order.sort_custom(func(x: int,y: int) -> bool: return float(role_bias[x])<float(role_bias[y]) if role_bias[x]!=role_bias[y] else x<y)
	for i in range(keys.size()):
		var key: String = keys[i]
		var offset: float = SPECIALTY_OFFSETS[specialty_order.find(i)] if not reference.is_empty() else SPECIALTY_OFFSETS[(i+shift)%10]
		var limit := MAX_OVR if kind=="PLAYER" else minf(float(NPC_LIMITS[kind]),ceiling+offset)
		if not legend.is_empty():
			limit = float(legend["caps"][i])
		if not star.is_empty():
			limit = float(star["caps"][i])
		caps[key] = snappedf(limit,0.1)
		# Rebalance inflated legacy NPC stats, but leave the human's earned progress intact.
		if kind!="PLAYER":
			var current_value := float(data["attributes"][key])
			if first_reference and star.is_empty():
				current_value = float(legend["start"][i]) if not legend.is_empty() else clampf(float(reference["base"])+float(role_bias[i])+rng.randf_range(-2.0,2.0),1.0,94.0)
			if not star.is_empty() and not bool(data.get("signature_initialized_v3",false)):
				var years := float(data.get("age",22))
				if Birthdays.DATES.has(id):
					years=float(1-Birthdays.birth_day(id,EPOCH))/YEAR_DAYS
				# These are established real-world reference profiles, not raw rookies.
				var age_penalty := maxf(0.0,years-29.0)*1.5
				current_value = maxf(current_value,float(star["start"][i])-age_penalty)
			data["attributes"][key] = minf(current_value,float(caps[key]))
	data["potential"] = maxf(ceiling,overall(data)) if kind=="PLAYER" else ceiling
	data["talent_class"] = kind
	data["attribute_caps"] = caps
	data["talent_version"] = TALENT_VERSION
	if first_reference:
		data["real_profile_v1"] = true
		if reference.has("profile_version"):
			data["reference_profile_version"] = int(reference["profile_version"])
		data["reference_top20_2025"] = int(reference["rank"])
		if reference.has("source_elo"):
			data["reference_faceit_elo"] = int(reference["source_elo"])
			data["reference_status"] = reference["reference_status"]
		if reference.has("rating_vs_top20_2025"):
			data["reference_rating_vs_top20_2025"] = float(reference["rating_vs_top20_2025"])
		data["reference_role_known"] = bool(reference["role_known"])
		if star.is_empty():
			profile["preferred_role"] = reference_role
			var scores := {}
			for role in ROLES:
				var mastery := overall(data) + (9.0 if role==reference_role else -7.0)
				scores[role] = minf(role_limit(data,role==reference_role),maxf(1.0,mastery))
			profile["role_skills"] = scores
			data["consistency"] = clampf(float(reference["base"])+rng.randf_range(-9.0,5.0),35.0,92.0)
		if not legend.is_empty():
			data["consistency"] = float(legend["consistency"])
			data["signature_style"] = str(legend["style"])
			for i in range(MAPS.size()):
				data["maps"][MAPS[i]] = float(legend["maps"][i])
	if not star.is_empty():
		data["signature_initialized_v3"] = true
		data["signature_style"] = star["style"]
		profile["preferred_role"] = star["role"]
		var role_scores: Dictionary = profile.get("role_skills",{}) if profile.get("role_skills",{}) is Dictionary else {}
		role_scores[star["role"]] = maxf(float(role_scores.get(star["role"],0.0)),minf(97.0,overall(data)+5.0))
		profile["role_skills"] = role_scores
	if kind!="PLAYER":
		for map_name in MAPS:
			data["maps"][map_name] = minf(float(data["maps"][map_name]),map_limit(data))

# ScreaM is deliberately represented by an alternate young prime-era career profile.
# His factual birth date remains in Birthdays.DATES; only the simulation age is shifted.
const SCREAM_PRIME_START := [90.0,84.0,77.0,80.0,92.0,76.0,74.0,62.0,68.0,77.0]
const SCREAM_PRIME_CAPS := [92.0,90.0,84.0,86.0,92.0,84.0,82.0,74.0,78.0,84.0]
const SCREAM_PRIME_MAPS := {"MIRAGE":88.0,"INFERNO":86.0,"ANCIENT":84.0,"NUKE":82.0,"ANUBIS":84.0}
const LABELS = {"aim": "Aim", "reaction": "Reaction", "spray": "Spray control", "movement": "Movement", "crosshair": "Crosshair placement", "game_sense": "Game sense", "positioning": "Positioning", "utility": "Utility", "communication": "Communication", "clutch": "Clutch"}
const FOCUS = {"AIM": ["aim", "reaction", "spray", "crosshair"], "UTILITY": ["utility", "communication", "positioning"], "GAME SENSE": ["game_sense", "positioning", "clutch", "communication"], "MOVEMENT": ["movement", "crosshair", "reaction"], "CLUTCH": ["clutch", "game_sense", "aim"], "TEAM PLAY": ["communication", "positioning", "utility", "game_sense"]}
const ROLE_KEYS = {"RIFLER": ["aim", "spray", "crosshair"], "ENTRY": ["reaction", "movement", "aim"], "SUPPORT": ["utility", "communication", "positioning"], "AWP": ["reaction", "positioning", "crosshair"], "IGL": ["game_sense", "communication", "positioning"]}

static func average(attributes: Dictionary, keys: Array) -> float:
	var total := 0.0
	for key in keys:
		total += float(attributes.get(key, 34.0))
	return total / maxf(1.0, keys.size())

const ProGame = preload("res://scripts/pro_game_skill.gd")

static func overall(data: Dictionary) -> float:
	return snappedf(average(data["attributes"], MECHANICS + MENTAL), 0.1)

# Only verified, already-seen physical NPCs may omit the numeric schema
# writes. Every diary sample and identity migration keeps its original order.
static var native_age_noop_enabled := true # Allows the QA baseline to force stock.
static var _native_age_noop_capability := -1

# Age decay stores four decimal places; rounding to the training grid must
# never erase earned skill, or push a near-cap attribute above its limit.
static func _bounded_growth(old: float, proposed: float, ceiling: float) -> float:
	return clampf(snappedf(proposed,0.001),old,maxf(old,ceiling))

static func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static var native_growth_enabled := ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"grow_attributes")
static var direct_live_growth:=OS.get_environment("NR_FACEIT_NATIVE_GROWTH")!="0"

# Short aim duels improve mechanics, not tactical/communication skills or map knowledge.
const AdaptiveTraining = preload("res://scripts/npc_training_plan.gd")
