extends RefCounted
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
const START_AGE := 16
const MAX_OVR := 99.0
const YEAR_DAYS := 365.2425
const DAILY_PRACTICE_LIMIT := 5.6
const PLAYER_GROWTH_MULTIPLIER := 0.40
const FULL_QUALITY_BUDGET := 3.2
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

# Exactly 5 signature prodigies, 20 talents, 75 promising players and 900 ordinary players.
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

static func _scream_prime_birth_day() -> int:
	var timestamp := Time.get_unix_time_from_datetime_dict({"year":2003,"month":7,"day":2,"hour":0,"minute":0,"second":0})
	return 1+roundi(float(timestamp-EPOCH)/86400.0)

static func _scream_prime_identity(identity: String) -> bool:
	var id := identity
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size()>=4: id="npc_"+parts[2]
	return id=="npc_0319"

static func _apply_scream_prime(profile: Dictionary,data: Dictionary,identity: String) -> void:
	var id := identity if not identity.is_empty() else str(profile.get("id",""))
	if not _scream_prime_identity(id) or int(data.get("scream_prime_version",0))>=3:
		return
	var attrs: Dictionary=data.get("attributes",{}) if data.get("attributes",{}) is Dictionary else {}
	var caps: Dictionary=data.get("attribute_caps",{}) if data.get("attribute_caps",{}) is Dictionary else {}
	var keys: Array=MECHANICS+MENTAL
	for i in range(keys.size()):
		var key: String=keys[i]
		# This version is an intentional baseline rebalance, not a growth bonus.
		attrs[key]=SCREAM_PRIME_START[i]
		caps[key]=SCREAM_PRIME_CAPS[i]
	data["attributes"]=attrs
	data["attribute_caps"]=caps
	data["potential"]=92.0
	data["consistency"]=80.0
	data["talent_class"]="TALENT"
	var maps: Dictionary=data.get("maps",{}) if data.get("maps",{}) is Dictionary else {}
	for map_name in SCREAM_PRIME_MAPS:
		maps[map_name]=maxf(float(maps.get(map_name,0.0)),float(SCREAM_PRIME_MAPS[map_name]))
	data["maps"]=maps
	data["peak_age"]=23
	data["peak_reached_age"]=23
	data["start_ceiling"]=92.0
	data["birth_day"]=_scream_prime_birth_day()
	data["birth_reference_quality"]="SIMULATED PRIME AGE"
	data["scream_prime_version"]=3
	data["reference_profile_version"]=3
	data["real_profile_v1"]=true
	var life: Dictionary=profile.get("career_life",{}) if profile.get("career_life",{}) is Dictionary else {}
	if not life.is_empty():
		life["birth_day"]=int(data["birth_day"])
		profile["career_life"]=life
	var role_scores: Dictionary=profile.get("role_skills",{}) if profile.get("role_skills",{}) is Dictionary else {}
	var prime_roles := {"RIFLER":88.0,"ENTRY":84.0,"SUPPORT":60.0,"AWP":28.0,"IGL":58.0}
	for role in prime_roles:
		role_scores[role]=maxf(float(role_scores.get(role,0.0)),float(prime_roles[role]))
	profile["role_skills"]=role_scores
	profile["preferred_role"]="RIFLER"
	profile["npc_category"]="PRO"
	var age_day := maxi(1,int(data.get("age_day",profile.get("day",1))))
	_refresh_age(data,age_day,false,true)
	data["peak_ovr"]=overall(data)
	profile["skill"]=overall(data)

const LABELS = {"aim": "Aim", "reaction": "Reaction", "spray": "Spray control", "movement": "Movement", "crosshair": "Crosshair placement", "game_sense": "Game sense", "positioning": "Positioning", "utility": "Utility", "communication": "Communication", "clutch": "Clutch"}
const FOCUS = {"AIM": ["aim", "reaction", "spray", "crosshair"], "UTILITY": ["utility", "communication", "positioning"], "GAME SENSE": ["game_sense", "positioning", "clutch", "communication"], "MOVEMENT": ["movement", "crosshair", "reaction"], "CLUTCH": ["clutch", "game_sense", "aim"], "TEAM PLAY": ["communication", "positioning", "utility", "game_sense"]}
const ROLE_KEYS = {"RIFLER": ["aim", "spray", "crosshair"], "ENTRY": ["reaction", "movement", "aim"], "SUPPORT": ["utility", "communication", "positioning"], "AWP": ["reaction", "positioning", "crosshair"], "IGL": ["game_sense", "communication", "positioning"]}

static func _bounded(value: float) -> float:
	return snappedf(clampf(value, 0.0, 100.0), 0.1)

static func average(attributes: Dictionary, keys: Array) -> float:
	var total := 0.0
	for key in keys:
		total += float(attributes.get(key, 34.0))
	return total / maxf(1.0, keys.size())

const ProGame = preload("res://scripts/pro_game_skill.gd")

static func overall(data: Dictionary) -> float:
	return snappedf(average(data["attributes"], MECHANICS + MENTAL), 0.1)

# The displayed maximum for calibrated elite/rookie profiles is the actual
# attainable mean of the ten attributes, not the largest individual cap.
static func peak_capacity(data: Dictionary) -> float:
	if not bool(data.get("generation_caps_v2",false)) and not bool(data.get("elite_ceiling_v1",false)):
		return float(data["potential"])
	var sum := 0.0
	for key in MECHANICS+MENTAL:
		sum+=minf(float(data["potential"]),attribute_limit(data,key))
	return snappedf(sum/10.0,0.1)

# Only the population's daily, physical, already-seen NPC path may omit the
# numeric schema pass. Everything after that pass, including *both* diary
# samples and every identity migration, keeps its original order.
static var native_age_noop_enabled := true # Allows the QA baseline to force stock.
static var _native_age_noop_capability := -1

static func _native_age_noop_available() -> bool:
	# PlayerAttributes can be preloaded before the extensions register. Only
	# resolve and cache the capability at the first eligible daily sync.
	if _native_age_noop_capability<0:
		_native_age_noop_capability=int(ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"age_numeric_noop_v1"))
	return _native_age_noop_capability==1

static func _can_skip_age_numeric(profile: Dictionary, data: Dictionary, day: int) -> bool:
	if not native_age_noop_enabled or day<1 or TALENT_VERSION!=4 or AgeModel.VERSION!=3 or ProGame.DISTRIBUTION_VERSION!=3:
		return false
	var id: Variant=profile.get("id")
	var alias: Variant=profile.get("is_alias",false)
	if not id is String or not alias is bool or alias or profile.has("generation_v2") or profile.has("debut_day"):
		return false
	if Streamers.seed_slot(id)<0 or Special.is_identity(id) or _scream_prime_identity(id):
		return false
	var kind: Variant=data.get("talent_class")
	if not kind is String or not NPC_LIMITS.has(kind) or (AthleteLife.DATA.has(id) and kind!="TALENT"):
		return false
	# V1 proves types, bounds, writable containers and the input to the
	# eager float(profile.skill). Unrecognized data must still run stock.
	return _native_age_noop_available() and ClassDB.class_call_static(&"NRNativeCoreV1",&"age_numeric_noop_v1",profile,day)==true

# Lazy migration keeps old save files, old tests and standalone lineups compatible.
static func ensure(profile: Dictionary, identity: String = "", refresh_age: bool = true, defer_sample: bool = false, daily_age_day: int = 0) -> Dictionary:
	var raw: Variant=profile.get("development")
	var existing: Dictionary=raw if raw is Dictionary else {}
	if not existing.is_empty():
		var numeric_complete := daily_age_day>0 and _can_skip_age_numeric(profile,existing,daily_age_day)
		if not numeric_complete:
			var base := clampf(float(profile.get("skill",34.0)),0.0,100.0)
			for group in ["attributes","maps"]:
				var raw_values: Variant=existing.get(group)
				var values: Dictionary=raw_values if raw_values is Dictionary else {}
				var keys: Array = MECHANICS+MENTAL if group=="attributes" else MAPS
				for key in keys:
					if not _finite_number(values.get(key)):
						values[key] = base
					else:
						values[key] = clampf(float(values[key]),0.0,100.0)
				existing[group] = values
			for key in ["potential","consistency","age"]:
				if not _finite_number(existing.get(key)):
					existing[key] = 60.0 if key=="consistency" else (20 if key=="age" else maxf(base,70.0))
			_talent_schema(existing, profile, identity)
		_age_schema(existing, profile, identity, numeric_complete)
		_apply_reference_birth(existing,profile,identity)
		ElitePotential.apply(existing,identity if not identity.is_empty() else str(profile.get("id","you")),MECHANICS+MENTAL,false,profile.has("debut_day") and not profile.has("generation_v2"))
		_apply_scream_prime(profile,existing,identity)
		if refresh_age and profile.has("day"):
			_refresh_age(existing, int(profile["day"]))
		_migrate_signature_progress(profile,existing,identity)
		ProGame.ensure(profile,existing,identity)
		profile["skill"] = overall(existing)
		# A synchronous LIVE practice writes this exact date after the gain.
		# Missing/legacy diaries must still be inserted before the practice
		# ledger, preserving dictionary order as well as serialized values.
		if not defer_sample or int(existing.get("history_version",0))!=1 or not existing.get("history_v1") is Array:
			record_history(profile,int(profile.get("day",existing.get("age_day",1))))
		return existing
	var base := clampf(float(profile.get("skill", 34.0)), 0.0, 100.0)
	var id := identity if not identity.is_empty() else str(profile.get("id", "you"))
	var rng := RandomNumberGenerator.new()
	rng.seed = str(profile.get("generation_v2",{}).get("seed",id)).hash()
	var attributes := {}
	var keys: Array = MECHANICS + MENTAL
	# Paired offsets retain the old OVR exactly (even at the bounds).
	for i in range(0, keys.size(), 2):
		var offset := rng.randf_range(-10.0, 10.0) if id != "you" else rng.randf_range(-5.0, 5.0)
		var limit := minf(base, 100.0 - base)
		offset = clampf(offset, -limit, limit)
		attributes[keys[i]] = _bounded(base + offset)
		attributes[keys[i+1]] = _bounded(base - offset)
	if profile.get("generation_v2") is Dictionary:
		GenerationBlueprint.specialize_start(attributes,profile["generation_v2"],keys)
	var maps := {}
	for map_name in MAPS:
		maps[map_name] = _bounded(base + rng.randf_range(-15.0, 15.0))
	var data := {"attributes": attributes, "maps": maps, "potential": maxf(base, MAX_OVR if id == "you" else rng.randf_range(maxf(55.0, base), 100.0)), "consistency": _bounded(rng.randf_range(35.0, 90.0)), "age": START_AGE if id == "you" else rng.randi_range(16 if base < 65.0 else 20, 32)}
	profile["development"] = data
	_talent_schema(data, profile, identity)
	_age_schema(data, profile, identity)
	_apply_reference_birth(data,profile,identity)
	ElitePotential.apply(data,id,keys,true,profile.has("debut_day") and not profile.has("generation_v2"))
	_apply_scream_prime(profile,data,identity)
	_record_peak(data)
	_migrate_signature_progress(profile,data,identity)
	ProGame.ensure(profile,data,identity)
	profile["skill"] = overall(data)
	record_history(profile,int(profile.get("day",data.get("age_day",1))))
	return data

# Apply an explicitly versioned real-player calibration to legacy saves without resetting earned progress.
static func apply_reference_profile_upgrade(profile: Dictionary) -> bool:
	var raw_id := str(profile.get("id",""))
	var id := raw_id
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size()>=4:
			id = "npc_"+parts[2]
	var reference: Dictionary = Nicknames.REAL_PROFILES.get(id,{})
	var version := int(reference.get("profile_version",0))
	if version<=0:
		return false
	var category := str(reference.get("category",""))
	if not category.is_empty():
		profile["npc_category"] = category
		var slot_text := id.trim_prefix("npc_")
		if slot_text.is_valid_int() and category in ["PRO","COMPETITIVE","VETERAN","STREAMER"]:
			profile["public_handle"] = Nicknames.for_index(int(slot_text))
	var data: Dictionary = ensure(profile,raw_id)
	if int(data.get("reference_profile_version",0))>=version:
		return false
	var role := str(reference.get("role","RIFLER"))
	if not role in ROLES:
		return false
	var base := clampf(float(reference.get("base",overall(data))),1.0,99.0)
	var potential := clampf(float(reference.get("potential",data.get("potential",base))),base,99.0)
	var kind := str(data.get("talent_class",talent_class(id)))
	var max_attribute := float(NPC_LIMITS.get(kind,89.0))
	var role_biases := {"RIFLER":[7,0,7,0,7,-2,-1,-5,-5,2],"ENTRY":[6,7,3,7,2,-3,-5,-4,-5,-3],"AWP":[5,8,-9,0,6,3,5,-4,-4,4],"SUPPORT":[-3,-4,-3,-2,-2,4,5,8,7,1],"IGL":[-6,-6,-5,-4,-2,9,6,6,10,2]}
	var role_bias: Array = role_biases.get(role,[0,0,0,0,0,0,0,0,0,0])
	var specialty_order: Array = range(10)
	specialty_order.sort_custom(func(x: int,y: int) -> bool: return float(role_bias[x])<float(role_bias[y]) if role_bias[x]!=role_bias[y] else x<y)
	var rng := RandomNumberGenerator.new()
	rng.seed = (id+"/reference-profile-"+str(version)).hash()
	var attributes: Dictionary = data["attributes"]
	var caps: Dictionary = data.get("attribute_caps",{})
	data["potential"] = maxf(float(data.get("potential",potential)),potential)
	var keys: Array = MECHANICS+MENTAL
	for i in range(keys.size()):
		var key: String = keys[i]
		var offset: float = SPECIALTY_OFFSETS[specialty_order.find(i)]
		var cap := minf(max_attribute,float(data["potential"])+offset)
		var target := clampf(base+float(role_bias[i])+rng.randf_range(-2.0,2.0),1.0,94.0)
		var current_value := float(attributes.get(key,base))
		var next_value := maxf(current_value,minf(cap,target))
		attributes[key] = maxf(current_value,_bounded(next_value))
		caps[key] = maxf(float(caps.get(key,1.0)),maxf(cap,float(attributes[key])))
	data["attributes"] = attributes
	data["attribute_caps"] = caps
	var maps: Dictionary = data["maps"]
	for map_name in MAPS:
		var target_map := clampf(base+rng.randf_range(-6.0,6.0),1.0,100.0)
		maps[map_name] = maxf(float(maps.get(map_name,base)),minf(map_limit(data),target_map))
	data["maps"] = maps
	data["consistency"] = maxf(float(data.get("consistency",60.0)),float(reference.get("consistency_floor",76.0)))
	data["reference_profile_version"] = version
	data["reference_role_known"] = bool(reference.get("role_known",false))
	data["real_profile_v1"] = true
	profile["skill"] = overall(data)
	data["peak_ovr"] = maxf(float(data.get("peak_ovr",profile["skill"])),float(profile["skill"]))
	return true

# Age decay stores four decimal places; rounding to the training grid must
# never erase earned skill, or push a near-cap attribute above its limit.
static func _bounded_growth(old: float, proposed: float, ceiling: float) -> float:
	return clampf(snappedf(proposed,0.001),old,maxf(old,ceiling))

static func _improve(data: Dictionary, keys: Array, amount: float) -> void:
	var a: Dictionary = data["attributes"]
	var potential := age_ceiling(data)
	var budget := AgeModel.growth_budget(data,MECHANICS+MENTAL)
	for key in keys:
		var old := float(a[key])
		# Individual ceilings may sit above overall potential, but age still matters.
		var ceiling := maxf(1.0,attribute_limit(data,str(key)) - maxf(0.0,float(data["potential"])-potential))
		var gain := amount * clampf((100.0 - old) / 65.0, 0.2, 1.0)
		gain *= clampf((ceiling-old)/18.0,0.0,1.0)
		var next := _bounded_growth(old,old+gain,ceiling)
		if next-old>budget: next=old+floorf(budget*1000.0)/1000.0
		a[key]=next
		budget=maxf(0.0,budget-maxf(0.0,next-old))
	_record_peak(data)

# Shared physical-player learning ledger. Alternate accounts use their owner's ledger.
static func progress_state(data: Dictionary, activity_day: int = -2147483648) -> Dictionary:
	var day := int(data["age_day"]) if activity_day == -2147483648 else activity_day
	var ledger: Dictionary = data.get("practice_v2", {}) if data.get("practice_v2", {}) is Dictionary else {}
	if not _finite_number(ledger.get("day")):
		ledger["day"] = day
	if not _finite_number(ledger.get("used")):
		ledger["used"] = 0.0
	if not _finite_number(ledger.get("match_overflow")):
		ledger["match_overflow"] = 0.0
	for key in ["sources", "counts", "last"]:
		if not ledger.get(key) is Dictionary:
			ledger[key] = {}
	if int(ledger["day"]) != day:
		ledger["day"] = day
		ledger["used"] = 0.0
		ledger["match_overflow"] = 0.0
	ledger["used"] = clampf(float(ledger["used"]), 0.0, DAILY_PRACTICE_LIMIT)
	ledger["match_overflow"] = clampf(float(ledger["match_overflow"]),0.0,MATCH_OVERFLOW_LIMIT)
	for key in ["sources","counts"]:
		var bucket: Dictionary = ledger[key]
		for source in bucket.keys():
			if not SOURCE_UNITS.has(source) or not _finite_number(bucket[source]):
				bucket.erase(source)
			else:
				bucket[source] = maxf(0.0,float(bucket[source]))
	var last: Dictionary = ledger["last"]
	if not last.is_empty() and (not SOURCE_UNITS.has(last.get("source","")) or not _finite_number(last.get("gain")) or not _finite_number(last.get("units")) or not _finite_number(last.get("quality")) or not last.get("attributes") is Dictionary):
		ledger["last"] = {}
	data["practice_v2"] = ledger
	return ledger

static func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

# Reading the clock must not reset the player's ledger during a day transition.
static func practice_used_on(profile: Dictionary, day: int) -> float:
	var data: Variant = profile.get("development")
	var ledger: Variant = data.get("practice_v2") if data is Dictionary else null
	if ledger is Dictionary and ledger.get("day")==day and _finite_number(ledger.get("used")):
		return clampf(float(ledger["used"]),0.0,DAILY_PRACTICE_LIMIT)
	return 0.0

static func remaining_practice(profile: Dictionary) -> float:
	return maxf(0.0, DAILY_PRACTICE_LIMIT - float(progress_state(ensure(profile))["used"]))

static func practice_quality(profile: Dictionary) -> float:
	var condition: Dictionary = profile.get("condition", {}) if profile.get("condition", {}) is Dictionary else {}
	var value = condition.get("fatigue",0.0)
	return (clampf(1.0 - 0.006 * float(value), 0.60, 1.0) if _finite_number(value) else 1.0) * Injuries.practice_factor(condition)

static var native_growth_enabled := ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"grow_attributes")

static func _native_growth_values(data: Dictionary, keys: Array, broad: float, cap: float, learning: float, credit: float, quality: float) -> PackedFloat64Array:
	if not native_growth_enabled: return PackedFloat64Array()
	var ordered := MECHANICS + MENTAL
	var mask := 0
	for key in keys:
		var index := ordered.find(key)
		if index>=0: mask |= 1<<index
	var caps: Dictionary = data.get("attribute_caps",{}) if data.get("attribute_caps",{}) is Dictionary else {}
	var values = ClassDB.class_call_static(&"NRNativeCoreV1",&"grow_attributes",data["attributes"],caps,PackedFloat64Array([MAX_OVR,learning,credit,quality,PLAYER_GROWTH_MULTIPLIER,cap,broad,mask]))
	if not values is PackedFloat64Array or values.size()!=20: return PackedFloat64Array()
	return values

static func _begin_growth(profile: Dictionary, data: Dictionary, source: String, keys: Array, broad: float, intensity: float = 1.0, activity_day: int = -2147483648, unit_scale: float = 1.0,dm_ledger: Variant=null) -> Dictionary:
	var ledger: Dictionary=dm_ledger if dm_ledger!=null else progress_state(data,activity_day)
	var used := float(ledger["used"])
	var raw := float(SOURCE_UNITS.get(source, 0.0))*maxf(0.0,unit_scale)
	var accepted := minf(raw, maxf(0.0, DAILY_PRACTICE_LIMIT - used))
	var fresh := minf(accepted, maxf(0.0, FULL_QUALITY_BUDGET - used))
	var credit := fresh + (accepted - fresh) * LATE_SESSION_FACTOR
	ledger["used"] = minf(DAILY_PRACTICE_LIMIT, used + accepted)
	# Only full matches may learn beyond the normal daily budget. Each 0.8
	# additional load grants less credit; the finite reserve prevents farming.
	if source in MATCH_SOURCES:
		var overflow := float(ledger["match_overflow"])
		var extra := minf(raw-accepted,maxf(0.0,MATCH_OVERFLOW_LIMIT-overflow))
		var end := overflow + extra
		for band in range(MATCH_OVERFLOW_RATES.size()):
			var segment := maxf(0.0,minf(end,float(band+1)*0.8)-maxf(overflow,float(band)*0.8))
			credit += segment * float(MATCH_OVERFLOW_RATES[band])
		ledger["match_overflow"] = end
	# Count every played map, even if a saturated daily reserve grants no further growth.
	if source in MATCH_SOURCES:
		ledger["counts"][source] = int(ledger["counts"].get(source, 0)) + 1
	if credit <= 0.00001:
		ledger["last"] = {"source":source,"units":0.0,"gain":0.0,"quality":0.0,"attributes":{}}
		return {}
	ledger["sources"][source] = float(ledger["sources"].get(source, 0.0)) + credit
	if source not in MATCH_SOURCES:
		ledger["counts"][source] = int(ledger["counts"].get(source, 0)) + 1
	data["training_units"] = float(data["training_units"]) + credit
	if source in ["FOCUS", "ROLE"]:
		data["training_sessions"] = int(data["training_sessions"]) + 1
	var quality := practice_quality(profile) * clampf(intensity, 0.65, 1.15)
	var cap := age_ceiling(data)
	var age_budget := AgeModel.growth_budget(data,MECHANICS+MENTAL)
	var learning := prospect_growth(profile,int(ledger["day"]))
	return {"data":data,"source":source,"keys":keys,"broad":broad,"cap":cap,"learning":learning,"credit":credit,"quality":quality,"ledger":ledger,"age_budget":age_budget}

static func _finish_growth(profile: Dictionary,job: Dictionary,native: PackedFloat64Array, defer_history: bool = false, batch_offset: int = -1) -> float:
	if job.is_empty(): return 0.0
	var data: Dictionary=job["data"]
	var ledger: Dictionary=job["ledger"]
	var source: String=job["source"]
	var keys: Array=job["keys"]
	var broad:=float(job["broad"])
	var cap:=float(job["cap"])
	var learning:=float(job["learning"])
	var credit:=float(job["credit"])
	var quality:=float(job["quality"])
	var age_budget:=float(job["age_budget"])
	var attrs: Dictionary=data["attributes"]
	var gains: Dictionary={}
	var total:=0.0
	if not native.is_empty():
		var ordered := MECHANICS + MENTAL
		var start:=maxi(0,batch_offset)
		for i in range(ordered.size()):
			var offset:=start+i*2
			if native[offset]<0.0: continue
			var key: String = ordered[i]
			var old := float(attrs[key])
			# Both batch producers validate all pairs against the exact
			# ceilings. Keep the scalar clamp for any changed input.
			var value:=native[offset+1]
			if batch_offset<0 or native[offset]!=old:
				value=clampf(value,old,maxf(old,minf(attribute_limit(data,key),cap)))
			attrs[key]=value
			if value>old:
				gains[key]=value-old
				total+=value-old
	else:
		for key in MECHANICS + MENTAL:
			var weight := 1.0 if key in keys else broad
			if weight <= 0.0:
				continue
			var old := float(attrs[key])
			var ceiling := minf(attribute_limit(data, str(key)), cap)
			var speed := 0.27 * pow(clampf((MAX_OVR - old) / 65.0, 0.0, 1.0), 0.75) + 0.015
			speed *= learning
			var value := _bounded_growth(old,old+speed*credit*weight*quality*PLAYER_GROWTH_MULTIPLIER,ceiling)
			attrs[key] = value
			if value > old:
				gains[key] = value - old
				total += value - old
	# Limit actual total skill gain, not only individual training ceilings.
	# Shared postprocessing covers both native and GDScript growth.
	if total>age_budget:
		var ratio := age_budget/total
		total=0.0
		for key in gains.keys():
			var gain := float(gains[key])
			var allowed := floorf(gain*ratio*1000.0)/1000.0
			var previous := float(attrs[key])-gain
			attrs[key]=maxf(previous,previous+allowed)
			if allowed>0.0: gains[key]=allowed
			else: gains.erase(key)
			total+=allowed
	ledger["last"] = {"source":source,"units":credit,"gain":total / 10.0,"quality":quality,"attributes":gains}
	profile["skill"] = _record_peak(data)
	# Match practice writes this same day after applying map knowledge.
	# Atomic background DM windows also publish once after the last step.
	if not defer_history and source not in MATCH_SOURCES:
		record_history(profile)
	return credit

static func _player_growth(profile: Dictionary, data: Dictionary, source: String, keys: Array, broad: float, intensity: float = 1.0, activity_day: int = -2147483648, unit_scale: float = 1.0, defer_history: bool = false,dm_ledger: Variant=null) -> float:
	var job:=_begin_growth(profile,data,source,keys,broad,intensity,activity_day,unit_scale,dm_ledger)
	if job.is_empty(): return 0.0
	return _finish_growth(profile,job,_native_growth_values(data,keys,broad,float(job["cap"]),float(job["learning"]),float(job["credit"]),float(job["quality"])),defer_history)

# Only detached, mutually independent NPC profiles may enter this routine.
# Preparation and publication still use the original ledger/age cap methods.
static func train_npc_batch(profiles: Array,roles: Array,intensities: Array,day: int) -> PackedFloat64Array:
	var credits:=PackedFloat64Array()
	credits.resize(profiles.size())
	if profiles.size()!=roles.size() or profiles.size()!=intensities.size(): return PackedFloat64Array()
	var jobs: Array=[]
	var datas: Array=[]
	var slots: Array[int]=[]
	for i in range(profiles.size()):
		var data:=ensure(profiles[i])
		datas.append(data)
		var job:=_begin_growth(profiles[i],data,"ROLE",ROLE_KEYS.get(roles[i],MENTAL),0.0,float(intensities[i]),day,30.0/90.0)
		if not job.is_empty():
			jobs.append(job)
			slots.append(i)
	var n:=jobs.size()
	var values:=_growth_packet(jobs) if OS.get_environment("NR_ENABLE_NATIVE_BATCH_TRAINING")=="1" else PackedFloat64Array()
	for i in range(n):
		var slot:=slots[i]
		var profile: Dictionary=profiles[slot]
		var job: Dictionary=jobs[i]
		var data: Dictionary=job["data"]
		var native:=values.slice(i*20,i*20+20) if not values.is_empty() else _native_growth_values(data,job["keys"],float(job["broad"]),float(job["cap"]),float(job["learning"]),float(job["credit"]),float(job["quality"]))
		credits[slot]=_finish_growth(profile,job,native)
		if credits[slot]>0.0 and data.has("prospect_rust"): _recover_prospect_rust(profile,data,practice_quality(profile))
	for i in range(profiles.size()): profiles[i]["skill"]=overall(datas[i])
	return credits

# Shared CPU packet. Validate the entire reply before any attribute is applied.
static func _growth_packet(jobs: Array) -> PackedFloat64Array:
	var values:=PackedFloat64Array()
	var n:=jobs.size()
	if n>0 and native_growth_enabled:
		var ordered:=MECHANICS+MENTAL
		var packet:=PackedFloat64Array()
		packet.resize(n*28)
		for i in range(n):
			var job: Dictionary=jobs[i]
			var data: Dictionary=job["data"]
			var mask:=0
			for key in job["keys"]:
				var index:=ordered.find(key)
				if index>=0: mask|=1<<index
			var params: Array=[MAX_OVR,job["learning"],job["credit"],job["quality"],PLAYER_GROWTH_MULTIPLIER,job["cap"],job["broad"],mask]
			for k in range(8): packet[k*n+i]=float(params[k])
			for k in range(10):
				packet[(8+k)*n+i]=float(data["attributes"][ordered[k]])
				packet[(18+k)*n+i]=attribute_limit(data,ordered[k])
		var raw: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",7,packet)
		if raw is PackedFloat64Array and raw.size()==n*20:
			var valid:=true
			for i in range(n):
				var mask:=int(packet[7*n+i])
				for k in range(10):
					var old:=float(packet[(8+k)*n+i])
					var ceiling:=minf(float(packet[(18+k)*n+i]),float(packet[5*n+i]))
					var weight:=1.0 if (mask&(1<<k))!=0 else float(packet[6*n+i])
					var from_value: float=raw[i*20+k*2]
					var to_value: float=raw[i*20+k*2+1]
					if not is_finite(from_value) or not is_finite(to_value):
						valid=false
					elif weight<=0.0:
						if from_value!=-1.0 or to_value!=0.0: valid=false
					elif from_value!=old or to_value<old or to_value>maxf(old,ceiling):
						valid=false
			if valid: values=raw
	return values

static func train(profile: Dictionary, focus: String, intensity: float = 1.0) -> bool:
	if not FOCUS.has(focus):
		return false
	var data := ensure(profile)
	_player_growth(profile, data, "FOCUS", FOCUS[focus], 0.0, intensity)
	profile["skill"] = overall(data)
	return true

static func preview_training(profile: Dictionary, focus: String, intensity: float = 1.0) -> Dictionary:
	var data := ensure(profile)
	var condition: Dictionary = profile.get("condition",{}) if profile.get("condition",{}) is Dictionary else {}
	# Growth uses current attributes and the practice ledger, not the archive.
	# Avoid recursively cloning years of immutable daily snapshots for each UI
	# forecast. The detached calculation can still record its own scratch day.
	var preview_data:=data.duplicate()
	preview_data.erase("history_v1")
	preview_data.erase("history_version")
	var snapshot := {"day":int(profile.get("day",1)),"skill":overall(data),"development":preview_data.duplicate(true),"condition":condition.duplicate(true)}
	train(snapshot, focus, intensity)
	return progress_state(snapshot["development"])["last"]

# The NPC flag is retained for compatibility with callers; it does not select a learning model.
static func practice(profile: Dictionary, map_name: String, role: String, rating: float, _npc: bool = false, source: String = "FACEIT", rounds: int = 24, activity_day: int = -2147483648) -> void:
	var data := ensure(profile)
	var gain := clampf(rating, 0.5, 1.5)
	var kind := source if source in MATCH_SOURCES else "FACEIT"
	var quality := clampf(0.94 + (gain - 1.0) * 0.20 + (float(rounds) - 24.0) * 0.003, 0.78, 1.12)
	var broad := 0.45 if kind == "FACEIT" else 0.70
	var credit := _player_growth(profile, data, kind, ROLE_KEYS.get(role, MENTAL), broad, quality, activity_day) / float(SOURCE_UNITS[kind])
	_finish_map_practice(profile,data,map_name,gain,credit)

static func _finish_map_practice(profile: Dictionary,data: Dictionary,map_name: String,gain: float,credit: float) -> void:
	if map_name in MAPS:
		var old_map := float(data["maps"][map_name])
		var cap := map_limit(data)
		var growth := gain * 0.65 * credit * clampf((cap-old_map)/40.0,0.0,1.0)
		data["maps"][map_name] = snappedf(minf(maxf(old_map,cap),old_map+growth),0.001)
	profile["skill"] = overall(data)
	record_history(profile)


static var direct_live_growth:=OS.get_environment("NR_FACEIT_NATIVE_GROWTH")!="0"

static func _live_growth_packet(jobs: Array) -> PackedFloat64Array:
	var n:=jobs.size()
	# The native bootstrap can run after this script was preloaded.
	if not direct_live_growth or not native_growth_enabled or n<1 or n>10: return PackedFloat64Array()
	if not ClassDB.class_has_method(&"NRNativeCoreV1",&"faceit_growth_v1"): return PackedFloat64Array()
	var ordered:=MECHANICS+MENTAL
	var attrs: Array=[]
	var caps: Array=[]
	var packet:=PackedFloat64Array()
	packet.resize(8*n)
	for i in n:
		var job: Dictionary=jobs[i]
		var data: Dictionary=job["data"]
		var mask:=0
		for key in job["keys"]:
			var index:=ordered.find(key)
			if index>=0: mask|=1<<index
		attrs.append(data["attributes"])
		caps.append(data.get("attribute_caps"))
		packet[i]=MAX_OVR
		packet[n+i]=job["learning"]
		packet[2*n+i]=job["credit"]
		packet[3*n+i]=job["quality"]
		packet[4*n+i]=PLAYER_GROWTH_MULTIPLIER
		packet[5*n+i]=job["cap"]
		packet[6*n+i]=job["broad"]
		packet[7*n+i]=mask
	var raw: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_growth_v1",attrs,caps,packet)
	if raw is PackedFloat64Array and raw.size()==20*n: return raw
	return PackedFloat64Array()

# Only distinct validated physical players of one NPC map. Empty jobs
# still update map knowledge/history exactly like a saturated scalar ledger.
# The return value reports actual use of the direct dictionary packet.
static func practice_live_batch(profiles: Array,board: Array,map_name: String,rounds: int,day: int) -> bool:
	var jobs: Array=[]
	var data_rows: Array=[]
	var gains:=PackedFloat64Array()
	var slots:=PackedInt32Array()
	for i in profiles.size():
		var person: Dictionary=profiles[i]
		var row: Dictionary=board[i]
		var data:=ensure(person,"",true,true)
		var gain:=clampf(float(row["rating"]),0.5,1.5)
		var quality:=clampf(0.94+(gain-1.0)*0.20+(float(rounds)-24.0)*0.003,0.78,1.12)
		var job:=_begin_growth(person,data,"FACEIT",ROLE_KEYS.get(str(row["role"]),MENTAL),0.45,quality,day)
		data_rows.append(data)
		gains.append(gain)
		slots.append(-1 if job.is_empty() else jobs.size())
		if not job.is_empty(): jobs.append(job)
	var values:=_live_growth_packet(jobs)
	var direct:=not values.is_empty()
	if not direct: values=_growth_packet(jobs)
	for i in profiles.size():
		var person: Dictionary=profiles[i]
		var data: Dictionary=data_rows[i]
		var slot:=slots[i]
		var credit:=0.0
		if slot>=0:
			var job: Dictionary=jobs[slot]
			if values.is_empty():
				var native:=_native_growth_values(data,job["keys"],float(job["broad"]),float(job["cap"]),float(job["learning"]),float(job["credit"]),float(job["quality"]))
				credit=_finish_growth(person,job,native)
			else:
				credit=_finish_growth(person,job,values,false,slot*20)
			credit/=float(SOURCE_UNITS["FACEIT"])
		_finish_map_practice(person,data,map_name,gains[i],credit)
	return direct

# The calendar is authoritative. Migrate the former static age without resetting skills.
static func _age_schema(data: Dictionary, profile: Dictionary, identity: String, numeric_complete: bool = false) -> void:
	if bool(data.get("age_model_v1", false)):
		var complete := true
		if not numeric_complete:
			for key in ["birth_day", "age_day", "training_sessions", "training_units", "training_start_day", "peak_age", "peak_ovr", "peak_reached_age", "start_ceiling", "age_exact"]:
				if not _finite_number(data.get(key)):
					complete = false
		if complete and data.get("is_player") is bool:
			# Retain the saved individual peak and exact last processed date.
			data["age_model_version"]=AgeModel.VERSION
			return
	var id := identity if not identity.is_empty() else str(profile.get("id", "you"))
	var player := id == "you"
	var day := maxi(1, int(profile.get("day", 1)))
	var rng := RandomNumberGenerator.new()
	rng.seed = (id + "/birthday").hash()
	# Migration only restores these five numeric fields. Do not copy the
	# full development diary, per-map history or practice ledger.
	var preserved := {}
	for key in ["birth_day", "peak_age", "peak_ovr", "peak_reached_age", "start_ceiling"]:
		var value: Variant=data.get(key)
		if _finite_number(value): preserved[key]=value
	var birth_day := 1 - roundi(START_AGE * YEAR_DAYS)
	if player:
		birth_day = Dates.day_from_date(CreationBirth.DEFAULT_DATE)
	else:
		var old_age := clampi(int(data.get("age", 21)), 16, 40)
		var life: Dictionary = profile.get("career_life",{}) if profile.get("career_life",{}) is Dictionary else {}
		var fallback_birth := 1 - roundi(old_age*YEAR_DAYS) - rng.randi_range(2,350)
		var stored_birth: Variant = life.get("birth_day",fallback_birth)
		birth_day = int(stored_birth) if _finite_number(stored_birth) else fallback_birth
	data["age_model_v1"] = true
	data["age_model_version"] = AgeModel.VERSION
	data["is_player"] = player
	data["birth_day"] = birth_day
	data["age_day"] = day
	data["training_sessions"] = int(data.get("training_sessions", 0)) if data.get("training_sessions", 0) is int or data.get("training_sessions", 0) is float else 0
	data["training_units"] = float(data.get("training_units", 0.0)) if data.get("training_units", 0.0) is int or data.get("training_units", 0.0) is float else 0.0
	data["training_start_day"] = int(data.get("training_start_day", day)) if data.get("training_start_day", day) is int or data.get("training_start_day", day) is float else day
	data["peak_age"] = 26 if Special.is_identity(id) else rng.randi_range(22, 25)
	data["peak_ovr"] = overall(data)
	data["peak_reached_age"] = -1
	var initial := 52.0
	for key in MECHANICS + MENTAL:
		initial = maxf(initial, float(data["attributes"][key]) + 2.0)
	data["start_ceiling"] = minf(98.4, initial)
	# The talent model owns potential. Age initialization must not overwrite it.
	for key in preserved: data[key]=preserved[key]
	_refresh_age(data, day, false, true)

# Correct existing age data without retroactive decay, rating or skill changes.
# This migration is identity-specific and idempotent.
static func _apply_reference_birth(data: Dictionary, profile: Dictionary, identity: String) -> void:
	var id := identity if not identity.is_empty() else str(profile.get("id","you"))
	if bool(data["is_player"]) or profile.has("debut_day"):
		return
	if id in Birthdays.UNKNOWN:
		data["birth_reference_quality"] = "UNVERIFIED AGE"
		return
	if not Birthdays.DATES.has(id):
		return
	var reference := str(Birthdays.DATES[id])
	var effective_birth_day := Birthdays.birth_day(id,EPOCH)
	if id=="npc_0319": effective_birth_day = _scream_prime_birth_day()
	if str(data.get("birth_reference_v1","")) == reference and int(data["birth_day"])==effective_birth_day:
		return
	data["birth_reference_v1"] = reference
	data["birth_reference_quality"] = "SIMULATED PRIME AGE" if id=="npc_0319" else ("ESTIMATED AGE" if id in Birthdays.ESTIMATED else "PUBLIC BIRTH DATE")
	data["birth_day"] = effective_birth_day
	var life: Dictionary = profile.get("career_life",{}) if profile.get("career_life",{}) is Dictionary else {}
	if not life.is_empty():
		life["birth_day"] = data["birth_day"]
	_refresh_age(data,int(data["age_day"]),false,true)

# One read-only conversion of the current date per population pass.
# Birth dates remain individual; a different requested day always falls back.
class AgeDate:
	var day: int
	var parts: Dictionary

static func age_date(day: int) -> AgeDate:
	var stamp:=AgeDate.new()
	stamp.day=day
	stamp.parts=_date(day)
	stamp.parts.make_read_only()
	return stamp

static func age_on_day(data: Dictionary, day: int, today_hint: AgeDate=null) -> int:
	var birth := _date(int(data["birth_day"]))
	var today := today_hint.parts if today_hint!=null and today_hint.day==day else _date(day)
	return Dates.completed_years(birth,today)

static func _date(day: int) -> Dictionary:
	return Dates.date(day)

static func is_birthday(data: Dictionary, day: int) -> bool:
	return Dates.is_anniversary(_date(int(data["birth_day"])),_date(day))

static func apply_initial_player_birth(profile: Dictionary, birth_day: int, start_day: int) -> bool:
	# The world worker calls this once, after NPC history and before handing off
	# a newly created career. This is not a migration or a character editor.
	if not bool(profile.get("_world_generation_active",false)) or str(profile.get("id","you"))!="you" or bool(profile.get("is_alias",false)):
		return false
	if int(profile.get("day",0))!=start_day or int(profile.get("matches",0))!=0 or not CreationBirth.valid_day(birth_day,start_day):
		return false
	var data: Variant = profile.get("development")
	if not data is Dictionary or not bool(data.get("is_player",false)) or not data.has("birth_day"):
		return false
	if int(data["birth_day"])==birth_day: return true
	data["birth_day"]=birth_day
	_refresh_age(data,start_day,false,true)
	# Existing snapshots came from the absent player's default during world
	# history; none are lived days for this newly created character.
	data["history_v1"]=[]
	data["history_version"]=1
	record_history(profile,start_day)
	return true

# Return the exact OVR already calculated while updating the peak. A
# skipped refresh has no such value; the caller can use the normal path.
static func _refresh_age(data: Dictionary, day: int, decay: bool = true, force: bool = false, today_hint: AgeDate=null) -> float:
	var previous_day := int(data.get("age_day", day))
	if not force and day <= previous_day:
		return -1.0
	var years := age_on_day(data,day,today_hint)
	var exact := clampf(float(day - int(data["birth_day"])) / YEAR_DAYS, float(years), float(years) + 0.999)
	var previous_exact := float(data.get("age_exact", exact))
	data["age"] = years
	data["age_exact"] = exact
	data["age_day"] = day
	if decay: AgeModel.decay(data,previous_exact,exact,MECHANICS,MENTAL)
	return _record_peak(data)

static func sync_age(profile: Dictionary, day: int, decay: bool = true, today_hint: AgeDate=null) -> Dictionary:
	# Explicit synchronization owns the elapsed interval; ensure must not
	# advance a profile with a day field before the requested decay flag.
	var daily_age_day := day if decay and today_hint!=null and today_hint.day==day else 0
	var data := ensure(profile,"",false,false,daily_age_day)
	var life: Dictionary = profile.get("career_life", {})
	var refreshed_ovr: float
	if life.has("birth_day") and int(life["birth_day"]) != int(data["birth_day"]):
		data["birth_day"] = int(life["birth_day"])
		refreshed_ovr=_refresh_age(data,day,false,true,today_hint)
	else:
		refreshed_ovr=_refresh_age(data,day,decay,false,today_hint)
	if Special.is_identity(str(profile.get("id",""))) and not profile.has("retired_day"):
		var elapsed:=mini(Special.ARC_DAYS,Special.arc_elapsed(profile,day))
		if elapsed>int(data.get("arthas_arc_elapsed",-1)):
			var values:=Special.arc_attributes(elapsed)
			var keys: Array=MECHANICS+MENTAL
			for i in range(keys.size()):
				data["attributes"][keys[i]]=values[i]
				data["attribute_caps"][keys[i]]=values[i]
			data["arthas_arc_elapsed"]=elapsed
			refreshed_ovr=_record_peak(data)
			if elapsed>=Special.PEAK_DAY and int(data.get("peak_reached_age",-1))<0:
				data["peak_reached_age"]=int(data["age"])
				data["peak_age"]=int(data["age"])
	profile["skill"] = refreshed_ovr if refreshed_ovr>=0.0 else overall(data)
	record_history(profile,day)
	# Return the exact normalized object so daily callers do not immediately
	# run the full schema/migration pass a second time for the same player.
	return data

static func training_pace(data: Dictionary) -> float:
	var days := maxi(90, int(data["age_day"]) - int(data["training_start_day"]) + 1)
	return float(data["training_units"]) / float(days)

static func history_snapshot(data: Dictionary, day: int) -> Dictionary:
	var attributes: Variant=data.get("attributes")
	var maps: Variant=data.get("maps")
	if not attributes is Dictionary or not maps is Dictionary: return {}
	var attribute_values: Dictionary = {}
	var map_values: Dictionary = {}
	var keys: Array = MECHANICS+MENTAL
	var total := 0.0
	for key in keys:
		var value: Variant = attributes.get(key)
		if not _finite_number(value):
			return {}
		var bounded := clampf(float(value),0.0,100.0)
		attribute_values[key] = bounded
		total += bounded
	for key in MAPS:
		var map_value: Variant = maps.get(key)
		if not _finite_number(map_value):
			return {}
		map_values[key] = clampf(float(map_value),0.0,100.0)
	var current_ovr := snappedf(total / maxf(1.0,keys.size()),0.1)
	var sample: Dictionary[String,Variant] = {
		"day":maxi(1,day),
		"ovr":current_ovr,
		"age":maxi(0,int(data.get("age",0))),
		"potential":peak_capacity(data),
		"consistency":clampf(float(data.get("consistency",60.0)),0.0,100.0),
		"age_ceiling":age_ceiling(data),
		"peak_age":maxi(0,int(data.get("peak_age",0))),
		"peak_ovr":clampf(float(data.get("peak_ovr",current_ovr)),0.0,99.0),
		"training_sessions":maxi(0,int(data.get("training_sessions",0))),
		"training_pace":training_pace(data),
		"pro_game_xp":maxf(0.0,float(data.get("pro_game_xp",0.0))),
		"attributes":attribute_values,
		"maps":map_values
	}
	return sample


static func _normalize_history(data: Dictionary) -> Array:
	var raw: Variant = data.get("history_v1",[])
	var rows: Array = []
	if raw is Array:
		for candidate in raw:
			if not candidate is Dictionary:
				continue
			var attributes: Variant = candidate.get("attributes",{})
			var maps: Variant = candidate.get("maps",{})
			if not attributes is Dictionary or not maps is Dictionary:
				continue
			var valid := true
			for key in ["day","ovr","age","potential","consistency","age_ceiling","peak_age","peak_ovr","training_sessions","training_pace","pro_game_xp"]:
				if not _finite_number(candidate.get(key)):
					valid = false
					break
			if not valid or int(candidate["day"])<1:
				continue
			for key in MECHANICS+MENTAL:
				if not _finite_number(attributes.get(key)):
					valid = false
					break
			if not valid:
				continue
			for key in MAPS:
				if not _finite_number(maps.get(key)):
					valid = false
					break
			if not valid:
				continue
			var row := {
				"day":int(candidate["day"]),
				"ovr":clampf(float(candidate["ovr"]),0.0,99.0),
				"age":maxi(0,int(candidate["age"])),
				"potential":clampf(float(candidate["potential"]),0.0,99.0),
				"consistency":clampf(float(candidate["consistency"]),0.0,100.0),
				"age_ceiling":clampf(float(candidate["age_ceiling"]),0.0,99.0),
				"peak_age":maxi(0,int(candidate["peak_age"])),
				"peak_ovr":clampf(float(candidate["peak_ovr"]),0.0,99.0),
				"training_sessions":maxi(0,int(candidate["training_sessions"])),
				"training_pace":maxf(0.0,float(candidate["training_pace"])),
				"pro_game_xp":maxf(0.0,float(candidate["pro_game_xp"])),
				"attributes":{},
				"maps":{}
			}
			for key in MECHANICS+MENTAL:
				row["attributes"][key]=clampf(float(attributes[key]),0.0,100.0)
			for key in MAPS:
				row["maps"][key]=clampf(float(maps[key]),0.0,100.0)
			# A chronological archive need not rescan every previous day.
			# Equal and out-of-order dates keep the legacy last-valid-row rule.
			if rows.is_empty() or int(row["day"])>int(rows.back()["day"]):
				rows.append(row)
				continue
			var inserted := false
			for index in range(rows.size()):
				if int(rows[index]["day"])==int(row["day"]):
					rows[index]=row
					inserted=true
					break
				if int(rows[index]["day"])>int(row["day"]):
					rows.insert(index,row)
					inserted=true
					break
			if not inserted:
				rows.append(row)
	data["history_v1"]=rows
	data["history_version"]=1
	return rows


# Stores a compact daily development record for every persistent player and NPC profile.
# History is complete for newly recorded days; no arbitrary age limit is applied.
static func record_history(profile: Dictionary, day: int = -1) -> void:
	# Every persistent profile receives its own development timeline, including NPCs.
	var value: Variant = profile.get("development")
	if not value is Dictionary or value.is_empty():
		return
	var data: Dictionary = value
	var target_day := maxi(1,day if day>0 else int(profile.get("day",data.get("age_day",1))))
	var snapshot := history_snapshot(data,target_day)
	if snapshot.is_empty():
		return
	var history: Array = data["history_v1"] if int(data.get("history_version",0))==1 and data.get("history_v1") is Array else _normalize_history(data)
	# NPC growth is settled by replacing complete daily rows. Intern only
	# identical, immutable numeric blocks in adjacent newly created snapshots.
	# Never freeze caller-owned live stats or editable rows restored from disk.
	if str(profile.get("id","")).begins_with("npc_"):
		var prior: Variant=history.back() if not history.is_empty() else null
		for field in ["attributes","maps"]:
			var block: Dictionary=snapshot[field]
			var old: Variant=prior.get(field) if prior is Dictionary else null
			if old is Dictionary and old.is_read_only() and old==block:
				snapshot[field]=old
			else:
				block.make_read_only()
		snapshot.make_read_only()
	# Normal simulation advances chronologically: append in O(1). Only late
	# settlements need a backwards insertion search to preserve sorted history.
	if history.is_empty():
		history.append(snapshot)
	else:
		var last: Variant=history[history.size()-1]
		var last_day:=int(last.get("day",-1)) if last is Dictionary else -1
		if last_day<target_day:
			history.append(snapshot)
		elif last_day==target_day:
			if last==snapshot: return
			history[history.size()-1]=snapshot
		else:
			var inserted:=false
			for index in range(history.size()-1,-1,-1):
				var entry: Variant=history[index]
				if not entry is Dictionary: continue
				var existing_day:=int(entry.get("day",-1))
				if existing_day==target_day:
					if entry==snapshot: return
					history[index]=snapshot
					inserted=true
					break
				if existing_day<target_day:
					history.insert(index+1,snapshot)
					inserted=true
					break
			if not inserted: history.push_front(snapshot)
	data["history_v1"]=history
	data["history_version"]=1


static func history_at(data: Dictionary, day: int) -> Dictionary:
	var rows: Variant = data.get("history_v1",[])
	if not rows is Array:
		return {}
	# history_v1 is kept sorted; binary search remains fast as careers grow.
	var low:=0
	var high: int=rows.size()-1
	while low<=high:
		var middle: int=int((low+high)/2)
		var entry: Variant=rows[middle]
		if not entry is Dictionary: return {}
		var entry_day:=int(entry.get("day",-1))
		if entry_day==day: return history_snapshot_from_entry(entry)
		if entry_day<day: low=middle+1
		else: high=middle-1
	return {}


static func history_snapshot_from_entry(entry: Dictionary) -> Dictionary:
	var attributes: Variant = entry.get("attributes",{})
	var maps: Variant = entry.get("maps",{})
	if not attributes is Dictionary or not maps is Dictionary:
		return {}
	for key in MECHANICS+MENTAL:
		if not _finite_number(attributes.get(key)):
			return {}
	for key in MAPS:
		if not _finite_number(maps.get(key)):
			return {}
	for key in ["day","ovr","age","potential","consistency","age_ceiling","peak_age","peak_ovr","training_sessions","training_pace","pro_game_xp"]:
		if not _finite_number(entry.get(key)):
			return {}
	return entry.duplicate(true)


static func _note_training(data: Dictionary, units: float) -> void:
	data["training_sessions"] = int(data["training_sessions"]) + 1
	data["training_units"] = float(data["training_units"]) + units

static func age_ceiling(data: Dictionary) -> float:
	# The authored career arc is a historical character rule, not a controller rule.
	if bool(data.get("evil_arthas_v1",false)) and int(data.get("arthas_arc_elapsed",0))<Special.ARC_DAYS:
		return 97.0
	return AgeModel.ceiling(data)

static func _record_peak(data: Dictionary) -> float:
	var current := overall(data)
	data["peak_ovr"] = maxf(float(data.get("peak_ovr", current)), current)
	# Reaching the personal mature capacity is an earned milestone. It never
	# moves the biological peak or assumes every participant can reach 99.
	if bool(data.get("evil_arthas_v1",false)) or int(data.get("peak_reached_age",-1))>=0 or int(data["age"])<int(data["peak_age"]):
		return current
	if current>=peak_capacity(data):
		data["peak_reached_age"]=int(data["age"])
	return current


static func train_role(profile: Dictionary, role: String, intensity: float = 1.0) -> void:
	if not ROLE_KEYS.has(role):
		return
	var data := ensure(profile)
	_player_growth(profile, data, "ROLE", ROLE_KEYS[role], 0.0, intensity)
	profile["skill"] = overall(data)

# Autonomous practice is a 30-minute role drill, not a second growth formula.
# A 90-minute manual drill earns the same credit per minute.
# Same growth source and same 30-minute unit as individual role practice.
# Demo and opponent analysis focus on mental/tactical attributes instead of aim.
static func train_team_focus(profile: Dictionary,role: String,focus: String,day: int) -> float:
	if not focus in ["DEMO","OPPONENT","TACTICS"]: return train_npc(profile,role,1.0,day)
	var data:=ensure(profile)
	var credit:=_player_growth(profile,data,"ROLE",MENTAL,0.0,1.0,day,30.0/90.0)
	if credit>0.0 and data.has("prospect_rust"): _recover_prospect_rust(profile,data,practice_quality(profile))
	profile["skill"]=overall(data)
	return credit

static func train_npc(profile: Dictionary, role: String, intensity: float, activity_day: int = -2147483648) -> float:
	var data := ensure(profile)
	var credit := _player_growth(profile,data,"ROLE",ROLE_KEYS.get(role,MENTAL),0.0,intensity,activity_day,30.0/90.0)
	if credit>0.0 and data.has("prospect_rust"):
		_recover_prospect_rust(profile,data,practice_quality(profile))
	profile["skill"] = overall(data)
	return credit

# Short aim duels improve mechanics, not tactical/communication skills or map knowledge.
const AdaptiveTraining = preload("res://scripts/npc_training_plan.gd")

static func practice_aim(profile: Dictionary, mode: String, activity_day: int = -2147483648) -> void:
	var data := ensure(profile)
	var keys: Array = {"RIFLE": ["aim", "spray", "crosshair"], "PISTOL": ["aim", "movement", "reaction"], "AWP": ["aim", "reaction", "crosshair"]}.get(mode, ["aim"])
	var day := int(data["age_day"]) if activity_day == -2147483648 else activity_day
	_player_growth(profile, data, "AIM_DUEL", keys, 0.0,1.0,day)
	if not bool(data["is_player"]):
		AdaptiveTraining.practice(profile,day,15)
	profile["skill"] = overall(data)


# Both manual DM steps and autonomous DM segments settle the same three-minute unit.
# The NPC caller reuses the already validated development dictionary for a batch.
static func practice_dm_credit(profile: Dictionary,data: Dictionary,keys: Array,quality: float,activity_day: int,unit_scale: float = 1.0) -> void:
	_player_growth(profile,data,"DEATHMATCH",keys,0.0,quality,activity_day,unit_scale)

# The caller commits history before leaving the synchronous DM window.
# Never defer the training ledger, fatigue-dependent learning or peak checks.
static func practice_dm_credit_deferred(profile: Dictionary,data: Dictionary,keys: Array,quality: float,activity_day: int,unit_scale: float,ledger: Variant=null) -> bool:
	# A synchronous NPC slice validates its ledger once. Between steps only
	# the DM count changes type. Preserve progress_state's int→float conversion
	# even when the daily budget is exhausted on the next step.
	if ledger!=null and ledger["counts"].has("DEATHMATCH"):
		ledger["counts"]["DEATHMATCH"]=float(ledger["counts"]["DEATHMATCH"])
	return _player_growth(profile,data,"DEATHMATCH",keys,0.0,quality,activity_day,unit_scale,true,ledger)>0.0

static func practice_dm(profile: Dictionary, keys: Array, quality: float) -> Dictionary:
	var data := ensure(profile)
	practice_dm_credit(profile,data,keys,quality,int(data["age_day"]))
	return data["practice_v2"]["last"].get("attributes",{}).duplicate(true)
