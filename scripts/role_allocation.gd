extends RefCounted

# Controller-neutral allocation. The caller supplies initialized profiles and
# actual requests. Stable identity resolves verified role history and legacy, never raw combat power.
const ROLES = ["ENTRY", "AWP", "SUPPORT", "RIFLER", "IGL"]
const FIT = {"ENTRY":["aim","reaction","movement"],"AWP":["aim","reaction","positioning"],"RIFLER":["aim","spray","crosshair"],"SUPPORT":["utility","communication","positioning"],"IGL":["game_sense","communication","positioning"]}

const Nicknames = preload("res://scripts/npc_nicknames.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
const Respect = preload("res://scripts/player_respect.gd")

# Immutable seed fallback for old saves and snapshots. Role assignment also
# runs inside LIVE/background worker threads, so it must not traverse scene
# data or touch Godot Nodes while resolving a player's club tier.
const CLUB_TIER_BY_TAG := {
	"POL": "T3",
	"LBC": "T3",
	"NTH": "T3",
	"VRS036": "T3",
	"VRS037": "T3",
	"VRS038": "T3",
	"VRS039": "T3",
	"VRS040": "T3",
	"VRS041": "T3",
	"VRS042": "T3",
	"VRS043": "T3",
	"VRS044": "T3",
	"VRS045": "T3",
	"VRS046": "T3",
	"VRS047": "T3",
	"VRS048": "T3",
	"VNT": "T2",
	"CDF": "T2",
	"ZHR": "T2",
	"VRS020": "T2",
	"VRS021": "T2",
	"VRS022": "T2",
	"VRS023": "T2",
	"VRS024": "T2",
	"VRS025": "T2",
	"VRS026": "T2",
	"VRS027": "T2",
	"VRS028": "T2",
	"VRS029": "T2",
	"VRS030": "T2",
	"VRS031": "T2",
	"VRS032": "T2",
	"AUR": "T1",
	"VRX": "T1",
	"NVP": "T1",
	"VRS001": "T1",
	"VRS005": "T1",
	"VRS006": "T1",
	"VRS007": "T1",
	"VRS008": "T1",
	"VRS009": "T1",
	"VRS010": "T1",
	"VRS011": "T1",
	"VRS012": "T1",
	"VRS013": "T1",
	"VRS014": "T1",
	"VRS015": "T1",
	"VRS016": "T1"
}

# Kept as the shared initialization entry point used by RoleSystem. The tier
# lookup is now a static immutable table and needs no thread-affine warmup.
static func warm_cache() -> void:
	pass

static func _reference_id(p: Dictionary) -> String:
	var id := str(p.get("id", ""))
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size() >= 4 and str(parts[2]).is_valid_int():
			return "npc_" + str(parts[2])
	return id

static func reference_role(p: Dictionary) -> String:
	# Generated people never inherit a catalog identity's specialization.
	if p.has("generation_v2") or p.get("development",{}).has("role_aptitude_v1"): return ""
	var id:=_reference_id(p)
	var reference: Dictionary = Nicknames.REAL_PROFILES.get(id, {})
	if reference.is_empty(): reference=Streamers.roster_profile(id)
	if not bool(reference.get("role_known", false)):
		return ""
	var role := str(reference.get("role", ""))
	return role if role in ROLES else ""

static func _legend_bonus(p: Dictionary) -> float:
	var id := _reference_id(p)
	if not id.begins_with("npc_"):
		return 0.0
	var suffix := id.trim_prefix("npc_")
	if not suffix.is_valid_int():
		return 0.0
	var slot := int(suffix)
	if slot < 0 or slot >= Nicknames.NAMES.size():
		return 0.0
	var nickname := Nicknames.for_index(slot).to_lower()
	var legacy := float(Respect.LEGENDS.get(nickname, 0.0))
	return clampf((legacy - 60.0) * 0.18, 0.0, 7.0)

static func _contract_tier(p: Dictionary) -> String:
	var raw_pro: Variant = p.get("pro_career", {})
	var pro: Dictionary = raw_pro if raw_pro is Dictionary else {}
	var raw_deal: Variant = pro.get("contract", {})
	var deal: Dictionary = raw_deal if raw_deal is Dictionary else {}
	var tier := str(deal.get("tier", "")).to_upper()
	if tier in ["T1", "T2", "T3"]:
		return tier
	var raw_life: Variant = p.get("career_life", {})
	var life: Dictionary = raw_life if raw_life is Dictionary else {}
	tier = str(life.get("contract_tier", life.get("tier", ""))).to_upper()
	if tier in ["T1", "T2", "T3"]:
		return tier
	var club_tag := str(life.get("club", ""))
	if club_tag.is_empty():
		return ""
	return str(life.get("club_tier",CLUB_TIER_BY_TAG.get(club_tag, "")))

static func _is_amateur(p: Dictionary) -> bool:
	var raw_life: Variant = p.get("career_life", {})
	var life: Dictionary = raw_life if raw_life is Dictionary else {}
	if not str(life.get("mix", "")).is_empty():
		return true
	var raw_pro: Variant = p.get("pro_career", {})
	var pro: Dictionary = raw_pro if raw_pro is Dictionary else {}
	var raw_amateur: Variant = pro.get("amateur", {})
	var amateur: Dictionary = raw_amateur if raw_amateur is Dictionary else {}
	var roster: Variant = amateur.get("roster", [])
	return roster is Array and not roster.is_empty()

# Status affects only the right to retain a requested role, not combat stats.
static func _claim_priority_bonus(p: Dictionary, role: String) -> float:
	var bonus := 0.0
	var historical_role := reference_role(p)
	if not historical_role.is_empty() and historical_role == role:
		bonus += 9.0
	match _contract_tier(p):
		"T1":
			bonus += 7.0
		"T2":
			bonus += 4.5
		"T3":
			bonus += 2.0
		_:
			if _is_amateur(p):
				bonus += 0.45
	bonus += _legend_bonus(p)
	return bonus

static func role_fit(p: Dictionary, role: String) -> float:
	var a: Dictionary = p.get("development",{}).get("attributes",{})
	var base := float(p.get("skill",34.0))
	var keys: Array = FIT.get(role,["aim","game_sense","positioning"])
	var total := 0.0
	for key in keys: total += float(a.get(key,base))
	return total / float(keys.size())

static func role_score(p: Dictionary, role: String, ranked: bool = true) -> float:
	var mastery := float(p.get("role_skills",{}).get(role,p.get("skill",34.0)))
	return mastery*0.8+role_fit(p,role)*0.2 if ranked else mastery

static func requests(team: Array, requested: String = "", actor: String = "you") -> Dictionary:
	var wanted := {}
	for p in team:
		var id := str(p["id"])
		var historical_role := reference_role(p)
		var role := historical_role if not historical_role.is_empty() else str(p.get("requested_role",p.get("preferred_role","ENTRY")))
		# A deliberate request from the acting player may override the historical default.
		if id==actor and requested in ROLES: role=requested
		if not role in ROLES: role=str(p.get("preferred_role","ENTRY"))
		wanted[id]=role if role in ROLES else "ENTRY"
	return wanted

static func claims(wanted: Dictionary) -> Dictionary:
	var out := {}
	for id in wanted:
		var role: String = wanted[id]
		if not out.has(role): out[role]=[]
		out[role].append(id)
	return out

static func _pick(scores: Array[Dictionary], permutations: Array, seed_value: int) -> Array:
	var best_score := -INF
	var tied: Array = []
	for option in permutations:
		var total := 0.0
		for i in range(5): total+=float(scores[i][option[i]])
		if total>best_score+0.00000001:
			best_score=total
			tied=[option]
		elif absf(total-best_score)<=0.00000001:
			tied.append(option)
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	return tied[rng.randi_range(0,tied.size()-1)]

static func assign_roles(team: Array, wanted: Dictionary, permutations: Array, seed_value: int, ranked: bool = true) -> Dictionary:
	var claimants := claims(wanted)
	var highest := {}
	# Keep only the requested score. Other claimed roles are impossible, so
	# evaluating them would do work for a result that is immediately discarded.
	var requested_scores: Dictionary = {}
	for p in team:
		var id := str(p["id"])
		var role: String = wanted[id]
		var score := role_score(p,role,ranked)
		requested_scores[id]=score
		highest[role]=maxf(float(highest.get(role,-INF)),score)
	var scores: Array[Dictionary] = []
	for p in team:
		var id := str(p["id"])
		var by_role := {}
		var wanted_role: String = wanted[id]
		for role in ROLES:
			# Every claimed role belongs to one of its claimants. Only vacant roles are filled.
			if role!=wanted_role and claimants.has(role):
				by_role[role]=-INF
				continue
			var value := float(requested_scores[id]) if role==wanted_role else role_score(p,role,ranked)
			if role==wanted_role:
				if ranked:
					var mastery := role_score(p,role,false)
					var others := 0.0
					for alt in ROLES:
						if alt!=role: others+=role_score(p,alt,false)/4.0
					value+=13.0+maxf(0.0,value-50.0)*0.65+clampf((mastery-others)*0.15,0.0,5.0)
					value+=2.5*(float(requested_scores[id])-float(highest[role]))
				else:
					value+=11.0
				value+=clampf(float(p.get("respect",0.0))*0.05,0.0,5.0)
				value+=_claim_priority_bonus(p,wanted_role)
				if claimants[role].size()>1:
					var matches := maxf(0.0,float(p.get("role_matches",{}).get(role,0)))
					var established_pro := not reference_role(p).is_empty() or not _contract_tier(p).is_empty() or _legend_bonus(p)>0.0
					if established_pro:
						# Professionals' proven role experience carries more weight in a direct conflict.
						value+=1.0+minf(5.0,log(1.0+matches))
					else:
						# Preserve the existing flexible experience weighting for ordinary NPCs.
						value+=1.0+minf(3.0,log(1.0+matches)*0.7)
			by_role[role]=value
		scores.append(by_role)
	var selected := _pick(scores,permutations,seed_value)
	var out := {}
	for i in range(5): out[str(team[i]["id"])]=selected[i]
	return out

# Each CT request has the same value and is settled by actual role proficiency.
# The default positions are unique; manual requests cannot seize a slot.
static func assign_positions(team: Array, roles: Dictionary, defaults: Dictionary, wanted: Dictionary, positions: Array, permutations: Array, seed_value: int, ranked: bool = true) -> Dictionary:
	# If nobody claims the same position, assigning every request is the
	# exact optimum. Avoid the second 120-permutation search on ordinary maps.
	var occupied := {}
	for pos in wanted.values(): occupied[pos]=true
	if occupied.size()==5: return wanted.duplicate()
	var scores: Array[Dictionary] = []
	for p in team:
		var id := str(p["id"])
		var by_role := {}
		for i in range(5):
			var pos: String = positions[i]
			var value := 1.0 if pos==defaults[id] else 0.0
			if pos==wanted[id]: value+=100.0+role_score(p,str(roles[id]),ranked)
			by_role[ROLES[i]]=value
		scores.append(by_role)
	var selected := _pick(scores,permutations,seed_value^0x3c6ef372)
	var out := {}
	for i in range(5): out[str(team[i]["id"])]=positions[ROLES.find(selected[i])]
	return out
