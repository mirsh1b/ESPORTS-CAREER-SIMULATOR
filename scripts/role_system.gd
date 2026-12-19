extends RefCounted

const Attributes = preload("res://scripts/player_attributes.gd")
const Nicknames = preload("res://scripts/npc_nicknames.gd")
const Negotiation = preload("res://scripts/role_negotiation.gd")
const RankedModel = preload("res://scripts/ranked_match_model.gd")
const Choice = preload("res://scripts/role_choice.gd")
const Allocation = preload("res://scripts/role_allocation.gd")
const Blueprint = preload("res://scripts/generation_blueprint.gd")
const LegacyNegotiation = preload("res://scripts/role_negotiation_legacy.gd")
const CONTROLLER_POLICY_VERSION := 5
const ROLES = Choice.ROLES
const DESCRIPTIONS = {"ENTRY":"Opening fights / space", "AWP":"Long-range picks", "SUPPORT":"Utility / assists", "RIFLER":"Rifle duels / trades", "IGL":"Team coordination"}
const POSITIONS = {"MIRAGE":["A ANCHOR","CONNECTOR","WINDOW","SHORT","B ANCHOR"], "INFERNO":["A PIT","A SITE","ARCH","BANANA","B SITE"], "ANCIENT":["A SITE","MID","DONUT","CAVE","B SITE"], "NUKE":["A SITE","RAMP","OUTSIDE","SECRET","B SITE"], "ANUBIS":["A SITE","MID","CANAL","CONNECTOR","B SITE"]}

static func positions(map_name: String) -> Array:
	return POSITIONS.get(map_name, POSITIONS["MIRAGE"])

static func preferred_ct(map_name: String, role: String) -> String:
	var order: Array = {"MIRAGE":[1,2,4,0,3],"INFERNO":[3,2,4,0,1],"ANCIENT":[1,2,4,0,3],"NUKE":[1,2,4,3,0],"ANUBIS":[1,2,4,0,3]}.get(map_name,[1,2,4,0,3])
	return str(positions(map_name)[order[maxi(0,ROLES.find(role))]])

static func _seed_role(id: String,rng: RandomNumberGenerator) -> String:
	return str({"you":"ENTRY","npc_0000":"RIFLER","npc_0001":"SUPPORT","npc_0002":"AWP","npc_0003":"IGL"}.get(id,ROLES[rng.randi_range(0,4)]))

# Legacy signature profiles could acquire a second, incorrectly seeded specialty.
# Only repair a deterministic off-role with limited training/experience.
static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func repair_early_signature(p: Dictionary) -> bool:
	if bool(p.get("role_initialization_v2",false)): return false
	var data: Dictionary=p.get("development",{}) if p.get("development",{}) is Dictionary else {}
	if not bool(data.get("signature_initialized_v3",false)): return false
	var id := str(p.get("id",""))
	var main := str(p.get("preferred_role",""))
	if id.is_empty() or id=="you" or not main in ROLES: return false
	var raw_day: Variant = data.get("age_day")
	var raw_training: Variant = data.get("training_units",0.0)
	if not _number(raw_day) or not _number(raw_training) or not _number(p.get("skill")): return false
	var day := int(raw_day)
	if day<1 or day>60 or float(raw_training)<0.0 or float(raw_training)>60.0: return false
	var rng := RandomNumberGenerator.new()
	rng.seed=absi(id.hash())+9137
	var legacy := _seed_role(id,rng)
	if legacy==main: return false
	if not p.get("role_skills") is Dictionary or not p.get("role_matches") is Dictionary: return false
	var scores: Dictionary=p["role_skills"]
	var counts: Dictionary=p["role_matches"]
	var raw_matches: Variant=counts.get(legacy,0)
	if not _number(raw_matches) or not _number(scores.get(legacy)) or not _number(scores.get(main)): return false
	var matches := int(raw_matches)
	var base := float(p["skill"])
	if matches<0 or matches>50 or float(scores[legacy])<base+3.0: return false
	var credit := float(matches)*0.1+float(raw_training)*0.1
	var repaired := snappedf(clampf(base-7.0+credit,1.0,Attributes.role_limit(data,false)),0.001)
	if repaired>=float(scores[legacy]): return false
	scores[legacy]=repaired
	p["role_initialization_v2"]=true
	return true

# Check every active NPC, but leave valid, earned mastery and counters untouched.
static func audit_legacy_profile(p: Dictionary) -> bool:
	var repaired := repair_early_signature(p)
	var main := str(p.get("preferred_role",""))
	var scores: Dictionary = p.get("role_skills",{}) if p.get("role_skills") is Dictionary else {}
	var counts: Dictionary = p.get("role_matches",{}) if p.get("role_matches") is Dictionary else {}
	var data: Dictionary = p.get("development",{}) if p.get("development") is Dictionary else {}
	var invalid := not main in ROLES or not p.get("role_matches") is Dictionary or scores.has("LURK") or counts.has("LURK")
	for role in ROLES:
		var score: Variant = scores.get(role)
		var count: Variant = counts.get(role,0)
		if not _number(score) or float(score)<1.0 or float(score)>100.0:
			invalid = true
		elif data.has("talent_class") and data["talent_class"]!="PLAYER" and float(score)>mastery_limit(p,role)+0.001:
			invalid = true
		if not _number(count) or float(count)<0.0 or floorf(float(count))!=float(count):
			invalid = true
	if invalid:
		init_profile(p)
	return repaired or invalid

# A verified role is identity metadata, not a per-match stat buff.
# Repair a mismatched legacy specialty once, but never refill mastery lost
# naturally through aging when the preferred role is already correct.
static func sync_reference_role(p: Dictionary) -> bool:
	var role:=Allocation.reference_role(p)
	if role.is_empty(): return false
	var previous_role:=str(p.get("preferred_role",""))
	if previous_role==role: return false
	var data: Dictionary=Attributes.ensure(p,str(p.get("id","")))
	init_profile(p)
	p["preferred_role"]=role
	var scores: Dictionary=p["role_skills"]
	var mastery_floor:=minf(mastery_limit(p,role),Attributes.overall(data)+9.0)
	# Aliases are match adapters, not new physical people. Do not grant
	# them mastery merely because an alternate account requested a role.
	if not str(p.get("id","")).begins_with("npc_alt_") and not bool(data.get("reference_specialty_repaired_v1",false)):
		scores[role]=maxf(float(scores.get(role,1.0)),snappedf(mastery_floor,0.001))
		data["reference_specialty_repaired_v1"]=true
	init_profile(p)
	return true

# New generated players have a permanent birth aptitude and an optional
# secondary role. The current preference can evolve without erasing mastery
# or moving the ceilings every time an account experiments with another role.
static func mastery_limit(p: Dictionary,role: String) -> float:
	var data: Dictionary=p.get("development",{}) if p.get("development",{}) is Dictionary else {}
	var aptitude: Variant=data.get("role_aptitude_v1")
	if aptitude is Dictionary and str(aptitude.get("primary","")) in ROLES and str(aptitude.get("secondary","")) in ROLES:
		return Attributes.role_limit(data,role==aptitude["primary"] or role==aptitude["secondary"])
	return Attributes.role_limit(data,role==p.get("preferred_role",""))

static func init_generated_specialization(p: Dictionary) -> void:
	var spec: Dictionary=p.get("generation_v2",{})
	var data: Dictionary=p.get("development",{})
	var main:=str(spec.get("role",""))
	if int(spec.get("role_model",0))!=1 or not main in ROLES or data.is_empty(): return
	if data.has("role_aptitude_v1") or p.has("role_skills") or int(p.get("matches",0))!=0: return
	var rng:=Blueprint.rng_for(str(spec.get("seed","")),"secondary-role")
	var secondary: String=""
	var best: float=-INF
	var fits: Dictionary={}
	for role in ROLES:
		var fit:=Allocation.role_fit(p,role)
		fits[role]=fit
		if role==main: continue
		var candidate:=fit+rng.randf_range(-5.0,5.0)
		if candidate>best:
			best=candidate
			secondary=role
	data["role_aptitude_v1"]={"primary":main,"secondary":secondary}
	p["preferred_role"]=main
	var base:=float(p.get("skill",34.0))
	var primary_score:=minf(mastery_limit(p,main),clampf(base+9.0+clampf((float(fits[main])-base)*0.3,-2.0,2.0),1.0,100.0))
	var secondary_score:=minf(mastery_limit(p,secondary),clampf(minf(primary_score-4.0,base+2.0+clampf((float(fits[secondary])-base)*0.3,-2.0,2.0)),1.0,100.0))
	var scores: Dictionary={}
	var counts: Dictionary={}
	for role in ROLES:
		var value:=base+rng.randf_range(-13.0,-5.0)+clampf((float(fits[role])-base)*0.3,-2.0,2.0)
		if role==main: value=primary_score
		elif role==secondary: value=secondary_score
		else: value=minf(value,secondary_score-2.0)
		scores[role]=snappedf(clampf(value,1.0,mastery_limit(p,role)),0.001)
		counts[role]=0
	p["role_skills"]=scores
	p["role_matches"]=counts
	p["role_initialization_v2"]=true

# Review actual experience, not a random preference flip. Two consecutive
# monthly observations with new off-role maps and a meaningful mastery lead.
# Professional contracts and verified historical specialties are protected.
static func review_specialization(p: Dictionary,day: int) -> String:
	if str(p.get("id",""))=="you" or p.has("retired_day") or not Allocation.reference_role(p).is_empty(): return ""
	# Amateur team duties are independent of personal preference. A genuine
	# new specialty can develop without reshuffling the established roster.
	if not str(p.get("career_life",{}).get("club","")).is_empty():
		var review: Dictionary=p.get("role_review_v1",{}) if p.get("role_review_v1") is Dictionary else {}
		for key in ["candidate","candidate_day","candidate_maps"]: review.erase(key)
		return ""
	init_profile(p)
	var main:=str(p["preferred_role"])
	var scores: Dictionary=p["role_skills"]
	var counts: Dictionary=p["role_matches"]
	var state: Dictionary=p.get("role_review_v1",{}) if p.get("role_review_v1") is Dictionary else {}
	if day<=int(state.get("last_review",0)): return ""
	state["last_review"]=day
	p["role_review_v1"]=state
	if day-int(p.get("debut_day",1))<56 or day<int(state.get("last_switch",-112))+112: return ""
	var candidate: String=""
	var lead: float=7.0
	for role in ROLES:
		if role==main or int(counts.get(role,0))<24: continue
		var advantage:=float(scores[role])-float(scores[main])
		if advantage>lead:
			lead=advantage
			candidate=role
	if candidate.is_empty():
		state.erase("candidate")
		state.erase("candidate_day")
		state.erase("candidate_maps")
		return ""
	var actual_maps:=int(counts[candidate])
	if str(state.get("candidate",""))!=candidate:
		state["candidate"]=candidate
		state["candidate_day"]=day
		state["candidate_maps"]=actual_maps
		return ""
	if day-int(state.get("candidate_day",day))<28 or actual_maps-int(state.get("candidate_maps",actual_maps))<6: return ""
	# Old profiles have preference-based ceilings; don't destroy learned
	# mastery by demoting their previous specialty.
	var data: Dictionary=p.get("development",{})
	if not data.has("role_aptitude_v1") and float(scores[main])>Attributes.role_limit(data,false)+0.001: return ""
	p["preferred_role"]=candidate
	state["last_switch"]=day
	state.erase("candidate")
	state.erase("candidate_day")
	state.erase("candidate_maps")
	return candidate

static func init_profile(p: Dictionary) -> void:
	var id := str(p.get("id", "you"))
	var base := clampf(float(p.get("skill", 34.0)), 1.0, 100.0)
	var scores: Dictionary = p.get("role_skills", {}) if p.get("role_skills", {}) is Dictionary else {}
	if scores.has("LURK"):
		scores["RIFLER"] = scores.get("RIFLER", scores["LURK"])
		scores.erase("LURK")
	if p.get("preferred_role", "") == "LURK":
		p["preferred_role"] = "RIFLER"
	var counts: Dictionary = p.get("role_matches", {}) if p.get("role_matches", {}) is Dictionary else {}
	for role in ROLES+["LURK"]:
		if counts.has(role):
			var value: Variant = counts[role]
			counts[role] = maxi(0,int(value)) if (value is int or value is float) and is_finite(float(value)) else 0
	if counts.has("LURK"):
		counts["RIFLER"] = int(counts.get("RIFLER", 0)) + int(counts["LURK"])
		counts.erase("LURK")
	var complete: bool = ROLES.has(str(p.get("preferred_role", "")))
	for role in ROLES:
		if not _number(scores.get(role)) or float(scores[role])<1.0 or float(scores[role])>100.0:
			complete = false
	if complete:
		_limit_existing(p,scores)
		p["role_skills"] = scores
		p["role_matches"] = counts
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(id.hash()) + 9137
	var main := _seed_role(id,rng)
	if not p.get("preferred_role", "") in ROLES:
		var origin:=str(p.get("development",{}).get("role_aptitude_v1",{}).get("primary",p.get("generation_v2",{}).get("role","")))
		p["preferred_role"] = origin if origin in ROLES else main
	# A new player's initial specialization follows the chosen role. Existing
	# mastery values are never overwritten when the preferred role changes.
	var legacy_score_present := main != str(p["preferred_role"]) and _number(scores.get(main))
	main = str(p["preferred_role"])
	for role in ROLES:
		if not _number(scores.get(role)) or float(scores[role])<1.0 or float(scores[role])>100.0:
			var offset := 12.0 if role == main else rng.randf_range(-18.0, 3.0)
			scores[role] = snappedf(clampf(base+offset, 1.0, 100.0), 0.1)
	_limit_existing(p,scores)
	p["role_skills"] = scores
	p["role_matches"] = counts
	if legacy_score_present: repair_early_signature(p)
	p["role_initialization_v2"]=true

static func _limit_existing(p: Dictionary, scores: Dictionary) -> void:
	var data: Dictionary = p.get("development",{}) if p.get("development",{}) is Dictionary else {}
	if not data.has("talent_class") or data["talent_class"]=="PLAYER":
		return
	for role in ROLES:
		scores[role] = minf(float(scores[role]),mastery_limit(p,role))

static func player_data(career: Dictionary) -> Dictionary:
	var p := {"id":"you","development":career.get("development",{}),"skill":career.get("skill",34.0),"preferred_role":career.get("preferred_role","ENTRY"),"role_skills":career.get("role_skills",{}),"role_matches":career.get("role_matches",{})}
	init_profile(p)
	career["preferred_role"] = p["preferred_role"]
	career["role_skills"] = p["role_skills"]
	career["role_matches"] = p["role_matches"]
	return p

static func skill(p: Dictionary, role: String) -> float:
	init_profile(p)
	return float(p["role_skills"].get(role,p.get("skill",34.0)))

# assign() already initializes, bounds and (where needed) repairs every
# seat. Its remaining negotiation and position logic only reads that state.
# Refuse a noncanonical row rather than skipping a legacy repair.
static func _prepared_live_skill(p: Dictionary,role: String) -> float:
	var scores: Variant=p.get("role_skills")
	if not scores is Dictionary or scores.has("LURK") or not p.get("preferred_role","") in ROLES: return skill(p,role)
	for key in ROLES:
		var value: Variant=scores.get(key)
		if not _number(value) or float(value)<1.0 or float(value)>100.0: return skill(p,role)
	return float(scores.get(role,p.get("skill",34.0)))

static func train(p: Dictionary, role: String, amount: float) -> void:
	if not role in ROLES:
		return
	init_profile(p)
	var scores: Dictionary = p["role_skills"]
	var old := float(scores[role])
	if amount <= 0.0:
		scores[role] = snappedf(clampf(old + amount,1.0,100.0),0.001)
		return
	var data: Dictionary = p.get("development", {})
	var potential := float(data.get("potential", 99.0))
	var base := float(p.get("skill",34.0))
	var cap := minf(mastery_limit(p,role), minf(potential + 8.0, base + (22.0 if role == p["preferred_role"] else 14.0)))
	var gain := amount * clampf((cap-old)/25.0, 0.0, 1.0)
	scores[role] = snappedf(minf(maxf(old,cap),old+gain),0.001)

# All physical players lose a little role mastery from age 30. The
# persistent date prevents duplicate ticks during calendar refresh/reload.
static func age_roles(p: Dictionary, day: int) -> void:
	var data: Dictionary=p.get("development",{})
	if not data.has("birth_day"): return
	var last := int(data.get("role_age_day",day-1))
	if day<=last: return
	data["role_age_day"]=day
	if int(data.get("age",0))<30: return
	var first := last+1+posmod(-(last+1),7)
	var loss := 0.0
	for tick in range(first,day+1,7):
		loss+=Attributes.AgeModel.weekly_role_loss(Attributes.age_on_day(data,tick))
	if loss<=0.0: return
	init_profile(p)
	var scores: Dictionary=p["role_skills"]
	for role in ROLES: scores[role]=snappedf(maxf(1.0,float(scores[role])-loss),0.001)

static func experience(p: Dictionary, role: String, amount: float = 0.35) -> void:
	if not role in ROLES:
		return
	train(p,role,amount)
	var count: Dictionary = p["role_matches"]
	count[role] = int(count.get(role,0))+1

static var _cached_permutations: Array = []

static func _permutations(remaining: Array, current: Array, out: Array) -> void:
	if remaining.is_empty():
		out.append(current)
		return
	for i in range(remaining.size()):
		var rest := remaining.duplicate()
		var value: String = rest.pop_at(i)
		var next := current.duplicate()
		next.append(value)
		_permutations(rest,next,out)

static func _temperament(id: String) -> float:
	var bucket := absi(id.hash()) % 100
	return 1.0 if bucket < 14 else (0.25 if bucket < 48 else 0.5)

static func warm_cache() -> void:
	Allocation.warm_cache()
	if _cached_permutations.is_empty():
		_permutations(ROLES, [], _cached_permutations)

static func assign(team: Array, requested: String = "", insist: bool = false, ct_choice: String = "", map_name: String = "MIRAGE", context: Dictionary = {}, model_version: int = RankedModel.VERSION, compact_live: bool=false) -> Dictionary:
	if team.size()!=5: return {}
	warm_cache()
	for p in team:
		init_profile(p)
		sync_reference_role(p)
	var evaluation_context := context.duplicate() if not context.is_empty() else auto_context(team,0)
	# A caller's explicit request defaults to the human adapter only. An
	# automatic NPC context must never redirect that request to a random NPC.
	var actor := str(context.get("actor_id","you")) if not requested.is_empty() or not ct_choice.is_empty() else str(evaluation_context.get("actor_id","you"))
	var seed_value := int(evaluation_context.get("seed",0))
	var ranked := model_version>=RankedModel.VERSION
	var wanted := Allocation.requests(team,requested,actor)
	var assignments := Allocation.assign_roles(team,wanted,_cached_permutations,seed_value,ranked,compact_live)
	var defaults := {}
	var requested_positions := {}
	var map_positions := positions(map_name)
	for p in team:
		var id := str(p["id"])
		defaults[id]=preferred_ct(map_name,str(assignments[id]))
		var choice := str(p.get("requested_ct",""))
		if id==actor and ct_choice in map_positions: choice=ct_choice
		requested_positions[id]=choice if choice in map_positions else defaults[id]
	var ct := Allocation.assign_positions(team,assignments,defaults,requested_positions,map_positions,_cached_permutations,seed_value,ranked)
	evaluation_context["actor_id"]=actor
	evaluation_context["requested_role"]=requested
	evaluation_context["role_requests"]=wanted
	# Insistence and conversational style affect reactions, not role ownership.
	evaluation_context["insist"]=insist or bool(evaluation_context.get("insist",false))
	var plan := {"roles":assignments,"ct":ct,"map":map_name,"role_requests":wanted,"ct_requests":requested_positions,"role_policy":2}
	var outcome := Negotiation.evaluate(team,assignments,ct,requested_positions,evaluation_context)
	plan.merge(outcome,true)
	plan["style"]=evaluation_context.get("style","BALANCED")
	if assignments.has("you"):
		plan["chat"].append("YOU: %s / CT %s" % [assignments["you"],ct["you"]])
	return plan

static func auto_context(team: Array, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var seed := Negotiation.roll_seed(team,{},rng)
	var actor := str(team[rng.randi_range(0,team.size()-1)]["id"]) if not team.is_empty() else ""
	var roll := rng.randf()
	var style := "TEAM FIRST" if roll<0.20 else ("SHOW SKILL" if roll<0.35 else ("FIRM" if roll<0.45 else "BALANCED"))
	return {"style":style,"seed":seed,"actor_id":actor,"insist":style=="FIRM"}

static func prepare(lobby: Dictionary, requested: String = "", insist: bool = false, ct_choice: String = "", map_name: String = "MIRAGE", context: Dictionary = {}, compact_live: bool=false) -> void:
	if lobby.get("ours",[]).size()!=5 or lobby.get("theirs",[]).size()!=5:
		return
	if lobby.has("round_balance_model") and int(lobby["round_balance_model"])<CONTROLLER_POLICY_VERSION and int(lobby.get("role_policy",1))<2:
		legacy_prepare(lobby,requested,insist,ct_choice,map_name,context)
		return
	lobby["role_policy"]=2
	var seed_value := int(lobby.get("auto_role_seed",context.get("seed",0)))
	var ours_context := context if not context.is_empty() else auto_context(lobby["ours"],seed_value)
	# Explicit UI requests belong to the controller; automatic requests can
	# belong to any member, including an NPC on either side.
	var has_human: bool = lobby["ours"].any(func(p): return str(p.get("id",""))=="you")
	var explicit_npc: bool = not context.is_empty() and context.has("actor_id")
	var request_for_ours := requested if has_human or explicit_npc else ""
	var ct_for_ours := ct_choice if has_human or explicit_npc else ""
	if has_human and not explicit_npc:
		ours_context=ours_context.duplicate()
		ours_context["actor_id"]="you"
	var theirs_context := auto_context(lobby["theirs"],seed_value ^ 0x7f4a7c15)
	var model_version := clampi(int(lobby.get("round_balance_model",RankedModel.VERSION)),1,RankedModel.VERSION)
	lobby["role_plan_ours"] = assign(lobby["ours"],request_for_ours,insist if has_human or explicit_npc else false,ct_for_ours,map_name,ours_context,model_version,compact_live)
	lobby["role_plan_theirs"] = assign(lobby["theirs"],"",false,"",map_name,theirs_context,model_version,compact_live)
	for side in ["ours","theirs"]:
		var plan: Dictionary = lobby["role_plan_"+side]
		for p in lobby[side]:
			var id: String = p["id"]
			p["role"] = plan["roles"][id]
			p["ct_position"] = plan["ct"][id]
			p["role_skill"] = _prepared_live_skill(p,p["role"]) if compact_live else skill(p,p["role"])

# Historical snapshots only: retain pre-policy allocation to replay their rounds.
static func legacy_assign(team: Array, requested: String = "", insist: bool = false, ct_choice: String = "", map_name: String = "MIRAGE", context: Dictionary = {}, model_version: int = RankedModel.VERSION) -> Dictionary:
	if team.size() != 5:
		return {}
	warm_cache()
	var permutations: Array = _cached_permutations
	var best: Array = []
	var best_score: float = -INF
	var own_index := -1
	for i in range(5):
		init_profile(team[i])
		if team[i]["id"] == "you":
			own_index = i
	var claimants := LegacyNegotiation.claims(team,requested) if not context.is_empty() else {}
	# Cache additive terms once, preserving addition and permutation order.
	var scores: Array[Dictionary] = []
	for i in range(5):
		var p: Dictionary = team[i]
		var by_role := {}
		for role in ROLES:
			var terms := PackedFloat64Array([RankedModel.role_score(p,role) if model_version>=RankedModel.VERSION else float(p["role_skills"].get(role,p.get("skill",34.0)))])
			if role == p["preferred_role"]:
				if model_version>=RankedModel.VERSION:
					terms.append(RankedModel.primary_bonus(p,role,_temperament(str(p["id"]))))
					terms.append(RankedModel.claim_priority(p,role,team,requested))
				else:
					terms.append(7.0 + 8.0*_temperament(str(p["id"])))
				if not context.is_empty() and i != own_index:
					terms.append(clampf(float(p.get("respect",0.0))*0.05,0.0,5.0) if model_version>=RankedModel.VERSION else float(p.get("respect",0.0))*0.26)
				if i != own_index:
					if claimants.get(role,[]).size()>1:
						# NPCs defend their main role rather than automatically
						# yielding to a low-mastery human.
						var stake := (7.0 if role in ["AWP","ENTRY"] else 4.0)*_temperament(str(p["id"]))
						terms.append(2.0*_temperament(str(p["id"]))+minf(3.0,log(1.0+float(p["role_matches"].get(role,0)))*0.7) if model_version>=RankedModel.VERSION else stake+minf(4.0,float(p["role_matches"].get(role,0))*0.025))
					var preference := LegacyNegotiation.preference_weight(str(p["id"]),maxi(0,i-int(own_index>=0 and i>own_index)),context)
					terms.append(clampf(preference,-3.0,4.0) if model_version>=RankedModel.VERSION else preference)
					if str(context.get("backed_id","")) == str(p["id"]):
						terms.append(18.0)
			if i==own_index and role==requested:
				terms.append(28.0 if context.get("style", "")=="FIRM" else (8.0 if context.get("style", "")=="TEAM FIRST" else 18.0))
				if not context.is_empty():
					terms.append(clampf(float(p.get("respect",0.0))*0.05,0.0,5.0) if model_version>=RankedModel.VERSION else float(p.get("respect",0.0))*0.30)
			by_role[role] = terms
		scores.append(by_role)
	for option in permutations:
		if insist and own_index >= 0 and requested in ROLES and option[own_index] != requested:
			continue
		var score := 0.0
		for i in range(5):
			for term in scores[i][option[i]]:
				score += float(term)
		if score > best_score:
			best_score = score
			best = option
	var assignments := {}
	var chat: Array = []
	var friction := 0.0
	var map_positions: Array = positions(map_name)
	var ct := {}
	var available: Array = map_positions.duplicate()
	if own_index >= 0 and ct_choice in available:
		var conceded := true
		var me: Dictionary = team[own_index]
		if not context.is_empty() and me.has("respect") and not insist:
			for i in range(5):
				if i == own_index:
					continue
				var rival: Dictionary = team[i]
				if preferred_ct(map_name,str(best[i])) == ct_choice and float(rival.get("respect",0.0)) > float(me.get("respect",0.0))+20.0:
					ct[str(rival["id"])] = ct_choice
					available.erase(ct_choice)
					conceded = false
					break
		if conceded:
			ct["you"] = ct_choice
			available.erase(ct_choice)
	for i in range(5):
		var p: Dictionary = team[i]
		var id := str(p["id"])
		var role: String = best[i]
		assignments[id] = role
		if id != "you":
			if p["preferred_role"] != role:
				var temper := _temperament(id)
				friction += temper * 4.0
				chat.append("%s: I wanted %s. %s" % [p["name"],p["preferred_role"],"Fine, I will fill %s." % role if temper < 0.9 else "Seriously? Guess I am stuck on %s." % role])
			else:
				chat.append("%s: I can take %s." % [p["name"],role])
		if not ct.has(id):
			var preferred_position: String = preferred_ct(map_name,role)
			var chosen: String = preferred_position if preferred_position in available else available[0]
			ct[id] = chosen
			available.erase(chosen)
		if id != "you":
			if ct[id] != preferred_ct(map_name,role):
				friction += _temperament(id)*1.5
				chat.append("%s: Wanted %s. I will cover %s." % [p["name"],preferred_ct(map_name,role),ct[id]])
			else:
				chat.append("%s: CT, I take %s." % [p["name"], ct[id]])
	if own_index >= 0:
		chat.append("YOU: %s / CT %s" % [assignments["you"],ct["you"]])
	var plan := {"roles":assignments,"ct":ct,"friction":friction,"chat":chat,"map":map_name}
	if not context.is_empty():
		var preferences := {}
		for p in team:
			var id := str(p["id"])
			preferences[id] = preferred_ct(map_name, str(assignments[id]))
		var evaluation_context := context.duplicate()
		evaluation_context["requested_role"] = requested
		evaluation_context["insist"] = insist
		var outcome: Dictionary = LegacyNegotiation.evaluate(team, assignments, ct, preferences, evaluation_context)
		plan.merge(outcome, true)
		plan["style"] = context.get("style", "BALANCED")
		if own_index >= 0:
			plan["chat"].append("YOU: %s / CT %s" % [assignments["you"], ct["you"]])
	return plan

static func legacy_auto_context(team: Array, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return {"style":"BALANCED","seed":LegacyNegotiation.roll_seed(team,{},rng)}

static func legacy_prepare(lobby: Dictionary, requested: String = "", insist: bool = false, ct_choice: String = "", map_name: String = "MIRAGE", context: Dictionary = {}) -> void:
	if lobby.get("ours",[]).size()!=5 or lobby.get("theirs",[]).size()!=5:
		return
	var ours_context := context
	var theirs_context := {}
	if lobby.has("auto_role_seed"):
		var seed_value := int(lobby["auto_role_seed"])
		if ours_context.is_empty(): ours_context = legacy_auto_context(lobby["ours"],seed_value)
		theirs_context = legacy_auto_context(lobby["theirs"],seed_value ^ 0x7f4a7c15)
	elif not context.is_empty():
		theirs_context = legacy_auto_context(lobby["theirs"],int(context.get("seed",0)) ^ 0x7f4a7c15)
	var model_version := clampi(int(lobby.get("round_balance_model",RankedModel.VERSION)),1,RankedModel.VERSION)
	lobby["role_plan_ours"] = legacy_assign(lobby["ours"],requested,insist,ct_choice,map_name,ours_context,model_version)
	lobby["role_plan_theirs"] = legacy_assign(lobby["theirs"],"",false,"",map_name,theirs_context,model_version)
	for side in ["ours","theirs"]:
		var plan: Dictionary = lobby["role_plan_"+side]
		for p in lobby[side]:
			var id: String = p["id"]
			p["role"] = plan["roles"][id]
			p["ct_position"] = plan["ct"][id]
			p["role_skill"] = skill(p,p["role"])

static func team_power(team: Array, plan: Dictionary, ct: bool) -> float:
	if team.size()!=5:
		return 0.0
	var total := 0.0
	for p in team:
		var role := str(p.get("role",p.get("preferred_role","ENTRY")))
		var aptitude := skill(p,role)
		var weight: float = {"ENTRY":1.3,"AWP":1.15,"SUPPORT":1.2,"RIFLER":1.0,"IGL":1.35}.get(role,1.0)
		if ct:
			weight = {"ENTRY":0.95,"AWP":1.4,"SUPPORT":1.15,"RIFLER":1.2,"IGL":1.3}.get(role,1.0)
		total += (aptitude-float(p.get("skill",34.0)))*weight
		if ct and p.get("ct_position","") == preferred_ct(str(plan.get("map","MIRAGE")),role):
			total += 3.0
	return total*0.9-float(plan.get("friction",0.0))*1.6

# The prepared autonomous match needs both independent display advantages.
# No shared profiles or interactive role edits occur between the two views.
# Keep double precision and the original left-to-right order within each sum.
static func live_team_powers(team: Array,plan: Dictionary) -> Array[float]:
	if team.size()!=5: return [0.0,0.0]
	for member in team:
		var data: Dictionary=member.get("development",{}) if member.get("development",{}) is Dictionary else {}
		var potential: Variant=data.get("potential",70.0)
		if not _number(potential) or float(potential)<1.0 or not member.get("role","") in ROLES:
			return [team_power(team,plan,true),team_power(team,plan,false)]
	var ct_total := 0.0
	var t_total := 0.0
	var map_name := str(plan.get("map","MIRAGE"))
	for p in team:
		var role: String=p["role"]
		# Recompute the now-current cap once: combat setup may have finished
		# refreshing an aged profile after the original role negotiation.
		var aptitude:=skill(p,role)
		var difference:=aptitude-float(p.get("skill",34.0))
		var ct_weight: float={"ENTRY":0.95,"AWP":1.4,"SUPPORT":1.15,"RIFLER":1.2,"IGL":1.3}.get(role,1.0)
		var t_weight: float={"ENTRY":1.3,"AWP":1.15,"SUPPORT":1.2,"RIFLER":1.0,"IGL":1.35}.get(role,1.0)
		ct_total+=difference*ct_weight
		if p.get("ct_position","")==preferred_ct(map_name,role): ct_total+=3.0
		t_total+=difference*t_weight
	var friction:=float(plan.get("friction",0.0))
	return [ct_total*0.9-friction*1.6,t_total*0.9-friction*1.6]

static func event_weight(p: Dictionary, event: String) -> float:
	var role := str(p.get("role","ENTRY"))
	var aptitude := float(p.get("role_skill",p.get("skill",34.0)))
	var factor := 1.0
	match event:
		"kill": factor = {"ENTRY":1.20,"AWP":1.28,"SUPPORT":0.82,"RIFLER":1.06,"IGL":0.88}.get(role,1.0)
		"death": factor = {"ENTRY":1.35,"AWP":0.85,"SUPPORT":1.0,"RIFLER":0.76,"IGL":1.0}.get(role,1.0)
		"assist": factor = {"ENTRY":0.85,"AWP":0.65,"SUPPORT":1.9,"RIFLER":0.7,"IGL":1.35}.get(role,1.0)
	return maxf(0.1, factor*(0.6+aptitude/55.0) if event!="death" else factor*(1.4-aptitude/150.0))

static func pick(profiles: Array, candidates: Array, event: String, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for i in candidates:
		total += event_weight(profiles[i],event)
	var point := rng.randf()*total
	for i in candidates:
		point -= event_weight(profiles[i],event)
		if point <= 0.0:
			return int(i)
	return int(candidates.back())
