extends "res://scripts/club_market/common.gd"

static func transfer(c: Dictionary, origin: String, destination: String, fee: int) -> void:
	if fee <= 0 or origin == destination:
		return
	post(c,destination,"transfer_out",-fee)
	post(c,origin,"transfer_in",fee)

static func _npc_score(p: Dictionary, d: Dictionary, c: Dictionary = {}) -> float:
	return clampf(Roles.skill(p,str(d["role"]))*0.55 + float(p["skill"])*0.15 + float(d.get("form",1.0))*15.0 + float(Form.ensure(p)["confidence"])*0.15+Respect.selection_bonus(Respect.score(c,p,0))-Injuries.penalty(Form.ensure(p))*0.6,0.0,100.0)

static func competition(c: Dictionary, tag: String, invited_role: String = "") -> Dictionary:
	var b := club(c,tag)
	var ps: Dictionary = c.get("pro_career",{})
	var role := invited_role if invited_role in Roles.ROLES else str(c.get("preferred_role","ENTRY"))
	if not role in Roles.ROLES:
		role = "ENTRY"
	var form := 1.0
	var count := 0
	for entry in ps.get("history",[]):
		if not bool(entry.get("trial",false)) and entry.get("tag","")==tag:
			if count == 0:
				form = 0.0
			form += float(entry.get("rating",1.0))
			count += 1
			if count == 8:
				break
	if count > 0:
		form /= float(count)
	var trust := float(ps.get("confidence",60))
	var player_score := clampf(Roles.skill(Roles.player_data(c),role)*0.55 + float(c["skill"])*0.15 + form*15.0 + trust*0.15+Respect.selection_bonus(Respect.score(c,{},0))-Injuries.penalty(Form.ensure(c))*0.6,0.0,100.0)
	var rivals: Array = []
	for d in b.get("roster",[]):
		if d["role"] != role:
			continue
		var p := _profile(c,str(d["id"]))
		if not p.is_empty() and not Injuries.blocked(p,int(c.get("day",1))):
			rivals.append({"id":d["id"],"name":p["name"],"score":_npc_score(p,d,c),"form":d["form"],"skill":Roles.skill(p,role)})
	rivals.sort_custom(func(a: Dictionary,b: Dictionary): return float(a["score"]) > float(b["score"]))
	return {"role":role,"score":player_score,"rivals":rivals,"best":float(rivals[0]["score"]) if not rivals.is_empty() else 0.0}

# Deterministic emergency stand-ins, unique across all clubs on the day.
# No transfer, wage or roster mutation just for opening a lineup.
static func _ac_excluded(p: Dictionary) -> bool:
	return int(p.get("_ac_convictions",0))>0

# One synchronous scene read owns the context; never retain it across ticks.
static func lineup_context(c: Dictionary,read_only_indices: bool=false) -> Dictionary:
	var market:=state(c)
	var index:=_profile_index(c)
	# When no two rows have the same ID, the first and last owner agree.
	# Only borrow one map for read-only consumers; legacy collisions still
	# need both selection orders, and other callers keep independent maps.
	if read_only_indices and index.size()==c.get("faceit_players",[]).size():
		return {"clubs":market["clubs"],"index":index,"first":index}
	var first: Dictionary={}
	for p in c.get("faceit_players",[]):
		var id:=str(p["id"])
		if not first.has(id): first[id]=p
	return {"clubs":market["clubs"],"index":index,"first":first}

static func _lineup_profile(c: Dictionary,id: String,context: Dictionary) -> Dictionary:
	if context.is_empty(): return _profile(c,id)
	return context["first"].get(id,{})

static func _medical_cover(c: Dictionary, tag: String, context: Dictionary={}) -> Array:
	if context.has("medical_cover"): return context["medical_cover"].get(tag,[])
	var clubs: Dictionary = state(c)["clubs"] if context.is_empty() else context["clubs"]
	var day := int(c.get("day",1))
	var index: Dictionary = _profile_index(c) if context.is_empty() else context["index"]
	var all_cover: Dictionary={}
	var assigned:=MixTerm.protected_ids(c,day)
	var deficits := {}
	var gaps: Dictionary={}
	var tags := clubs.keys()
	tags.sort()
	for club_tag in tags:
		var healthy := 0
		var covered: Dictionary={}
		for d in clubs[club_tag].get("roster",[]):
			var id := str(d["id"])
			assigned[id] = true
			if index.has(id) and pro_age_eligible(index[id],day) and LinkConnections.npc_pro_linkable(index[id]) and not _ac_excluded(index[id]) and not Injuries.blocked(index[id],day):
				healthy+=1
				covered[str(d.get("role",""))]=true
		deficits[club_tag] = maxi(0,5-healthy)
		var missing:=Roles.ROLES.filter(func(role):return not covered.has(role))
		# Protect the scarce tactical duties first when an internal reserve
		# can cover one of several vacant positions.
		missing.sort_custom(func(a,b):return int(a in ["AWP","IGL"])>int(b in ["AWP","IGL"]) if (a in ["AWP","IGL"])!=(b in ["AWP","IGL"]) else Roles.ROLES.find(a)<Roles.ROLES.find(b))
		gaps[club_tag]=missing
	var pool: Array = []
	for p in index.values():
		if not assigned.has(p["id"]) and not p.has("retired_day") and not _ac_excluded(p) and not Injuries.blocked(p,day) and not Special.is_identity(str(p["id"])) and str(p.get("npc_category",""))!="ATHLETE" and pro_age_eligible(p,day) and LinkConnections.npc_pro_linkable(p):
			pool.append(p)
	pool.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a["skill"]) > float(b["skill"]) if float(a["skill"]) != float(b["skill"]) else str(a["id"]) < str(b["id"]))
	for club_tag in tags:
		var selected: Array=[]
		var tier:=clampi(int(clubs[club_tag].get("tier",0)),0,2)
		for vacancy in range(int(deficits[club_tag])):
			var role:=str(gaps[club_tag][vacancy])
			var best_index: int=-1
			var best_score: float=-INF
			for i in range(pool.size()):
				var p: Dictionary=pool[i]
				# Keep the real rookie history and skill checks. An ELO reset by
				# itself must not disqualify an available emergency substitute.
				if p.has("debut_day") and int(p.get("career_life",{}).get("pro_maps",0))==0:
					if int(p.get("matches",0))<8 or float(p.get("skill",0.0))<[45.0,60.0,72.0][tier]: continue
				var score:=ClubRoles.cover_score(p,role)
				if score>best_score:
					best_index=i
					best_score=score
			if best_index>=0: selected.append(pool.pop_at(best_index))
		if context.is_empty():
			if club_tag==tag: return selected
		else:
			all_cover[club_tag]=selected
	if not context.is_empty():
		context["medical_cover"]=all_cover
		return all_cover.get(tag,[])
	return []

static func lineup(c: Dictionary, tag: String, human: bool, unavailable: Callable=Callable(), context: Dictionary={}, planning_only: bool=false) -> Array:
	var b: Dictionary = club(c,tag) if context.is_empty() else context["clubs"].get(tag,{})
	var day := int(c.get("day",1))
	human = human and not Injuries.blocked(c,day)
	var result: Array = []
	var used := {}
	var human_role := str(c.get("preferred_role","ENTRY"))
	if not human_role in Roles.ROLES:
		human_role = "ENTRY"
	if human:
		var you := Roles.player_data(c)
		you["name"] = c["player_name"]
		you["elo"] = int(Accounts.primary(c, "elo", 650))
		you["development"] = Attributes.ensure(c,"you").duplicate(true)
		you["condition"] = Form.ensure(c).duplicate(true)
		you["role"] = human_role
		result.append(you)
	for role in Roles.ROLES:
		if human and role == human_role:
			continue
		var best: Dictionary = {}
		var best_score := -1.0
		for d in b.get("roster",[]):
			if d["role"] != role or used.has(d["id"]):
				continue
			var p := _lineup_profile(c,str(d["id"]),context)
			if (not pro_age_eligible(p,day) or not LinkConnections.npc_pro_linkable(p)) or _ac_excluded(p) or Injuries.blocked(p,day) or (unavailable.is_valid() and bool(unavailable.call(p))):
				continue
			var score := _npc_score(p,d,c)
			if score > best_score:
				best_score = score
				best = p.duplicate(not planning_only)
		if not best.is_empty():
			best["role"] = role
			used[best["id"]] = true
			result.append(best)
	# Keep healthy specialists in place. Optimize only the uncovered slots
	# across eligible internal substitutes, then external medical cover.
	if result.size()<5:
		var assigned: Array=result.map(func(member):return str(member.get("role","")))
		var missing:=Roles.ROLES.filter(func(role):return not role in assigned)
		var candidates: Array=[]
		for d in b.get("roster",[]):
			if used.has(d["id"]): continue
			var p:=_lineup_profile(c,str(d["id"]),context)
			if (not pro_age_eligible(p,day) or not LinkConnections.npc_pro_linkable(p)) or _ac_excluded(p) or Injuries.blocked(p,day) or (unavailable.is_valid() and bool(unavailable.call(p))): continue
			candidates.append({"person":p,"contract":d["role"],"form":d.get("form",1.0)})
		for pick in ClubRoles.select_cover(candidates,missing):
			var fill: Dictionary=pick["person"].duplicate(not planning_only)
			fill["role"]=pick["role"]
			result.append(fill)
			used[fill["id"]]=true
	if result.size()<5:
		var assigned: Array=result.map(func(member):return str(member.get("role","")))
		var missing:=Roles.ROLES.filter(func(role):return not role in assigned)
		var candidates: Array=[]
		for p in _medical_cover(c,tag,context):
			if used.has(p["id"]) or (unavailable.is_valid() and bool(unavailable.call(p))): continue
			candidates.append({"person":p})
		for pick in ClubRoles.select_cover(candidates,missing):
			var fill: Dictionary=pick["person"].duplicate(not planning_only)
			fill["role"]=pick["role"]
			fill["medical_standin"]=true
			result.append(fill)
	if not ClubRoles.unique(result):
		# The exceptional role-repair path may consult skills; give it full
		# owned inputs even when the caller only wants planning identities.
		if planning_only: result=result.duplicate(true)
		ClubRoles.repair_lineup(result)
	if planning_only:
		var compact: Array=[]
		for member in result:
			compact.append({"id":member["id"],"role":member.get("role",member.get("preferred_role","ENTRY")),"medical_standin":bool(member.get("medical_standin",false))})
		return compact
	return result
