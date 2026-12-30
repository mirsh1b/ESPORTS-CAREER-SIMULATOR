extends "res://scripts/club_market/common.gd"

const Tryouts = preload("res://scripts/club_tryouts.gd")
const Transfers = preload("res://scripts/club_market/transfers.gd")

# Official club roles are selected by the coach, not renegotiated as in FACEIT.
static func prepare_lobby(lobby: Dictionary, map_name: String) -> void:
	if lobby.get("ours",[]).size()!=5 or lobby.get("theirs",[]).size()!=5: return
	for side in ["ours","theirs"]:
		var team: Array=lobby[side]
		if not ClubRoles.unique(team): ClubRoles.repair_lineup(team)
		if not ClubRoles.unique(team): return
	for side in ["ours","theirs"]:
		var team: Array=lobby[side]
		var roles := {}
		var ct := {}
		var positions := Roles.positions(map_name).duplicate()
		for p in team:
			var id := str(p["id"])
			var role := str(p["role"])
			var position := Roles.preferred_ct(map_name,role)
			if not position in positions:
				position = str(positions[0])
			positions.erase(position)
			p["role"] = role
			p["role_skill"] = Roles.skill(p,role)
			p["ct_position"] = position
			roles[id] = role
			ct[id] = position
		lobby["role_plan_"+side] = {"roles":roles,"ct":ct,"friction":0.0,"chat":[],"map":map_name,"commitment":0.0,"reactions":{}}

static func strength(c: Dictionary, tag: String) -> float:
	var five := Transfers.lineup(c,tag,false)
	var total := 0.0
	for p in five:
		total += float(p["skill"])
	return total/maxf(1.0,five.size())

static func record_map(c: Dictionary, tag: String, board: Array, won: bool, seed_value: int) -> void:
	var b := club(c,tag)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var played := {}
	for p in board:
		played[str(p["id"])] = float(p.get("rating",1.0))
	for d in b.get("roster",[]):
		if not played.has(d["id"]):
			continue
		var p := _profile(c,str(d["id"]))
		if p.is_empty():
			continue
		var rating := float(played[d["id"]])
		if rating < 0.0:
			rating = clampf(0.7+float(p["skill"])*0.004+(0.10 if won else -0.07)+rng.randfn(0.0,0.13),0.35,1.8)
		d["form"] = snappedf(lerpf(float(d["form"]),rating,0.30),0.01)
		d["maps"] = int(d["maps"])+1
		# Role and attribute learning are settled once by LivingWorld.record_pro.

static func free_agents(c: Dictionary,sort_by_skill: bool=true) -> Array:
	var day:=int(c.get("day",1))
	var used:=MixTerm.protected_ids(c,day)
	for b in state(c)["clubs"].values():
		for d in b["roster"]:
			used[d["id"]] = true
	var pool: Array = []
	for p in c.get("faceit_players",[]):
		if Special.is_identity(str(p.get("id",""))):
			continue
		if str(p.get("npc_category",""))!="ATHLETE" and pro_age_eligible(p,day) and LinkConnections.npc_pro_linkable(p) and not used.has(p["id"]) and not Transfers._ac_excluded(p):
			pool.append(p)
	if sort_by_skill: pool.sort_custom(func(a: Dictionary,b: Dictionary): return float(a["skill"]) > float(b["skill"]))
	return pool

# One transient role index per market pass. Never store player objects
# or the archive on a contract. The taken set follows signings within the pass.
static func _consider_candidate(w: Dictionary,p: Dictionary,role: String="",from_pool: bool=false) -> void:
	var day:=int(w["day"])
	if not from_pool and (Special.is_identity(str(p.get("id",""))) or Transfers._ac_excluded(p) or not pro_age_eligible(p,day) or not LinkConnections.npc_pro_linkable(p)): return
	if Injuries.blocked(p,day): return
	if p.has("debut_day") and int(p.get("career_life",{}).get("pro_maps",0))==0 and int(p.get("matches",0))<8: return
	var keys: Array=Roles.ROLES if role.is_empty() else [role]
	var evidence:=Review.report(w,p)
	for key in keys:
		if not Review.role_seen(evidence,key): continue
		# The full pool remains available to emergency cover. On a normal
		# search, skip unconfirmed records once here, not for each club.
		w["eligible"][key].append(p)
		if not from_pool: continue
		if not w.has("observed") or int(evidence["samples"])<2: continue
		var last:=int(evidence["performances"].get(key,{}).get("last",0))
		if last>0 and day-last<=Vacancy.MAX_AGE: w["observed"][key].append(p)

static func _find_candidate(pool: Array,role: String,tier: int,minimum: float,c: Dictionary={},reports: Dictionary={},tag: String="",replacing_daily: int=0,opening: Dictionary={},entry_floor: float=-1.0) -> Dictionary:
	var w:=reports if reports.has("official") else Review.window(c,int(c.get("day",1)))
	if not w.has("eligible"): w["eligible"]={}
	if not w["eligible"].has(role):
		w["eligible"][role]=[]
		for p in pool: _consider_candidate(w,p,role)
	var list: Array=[]
	var emergency: Array=[]
	var referrals: Array=[]
	var taken: Dictionary=w.get("taken",{})
	var day:=int(w["day"])
	var personal:=bool(w.get("personal",false))
	var urgent:=minimum<=0.0 and not personal and opening.is_empty()
	var positioned:=not opening.is_empty() and not urgent and Review.Staff.STAFF.has(tag)
	var cutoff:=minf(entry_floor,minimum) if positioned and entry_floor>=0.0 else minimum
	var style:=int(Review.Staff.STAFF[tag][1]) if positioned else 0
	var b:=Vacancy.club(c,tag)
	var trials: bool=positioned and w.has("tryout_offers") and opening.kind!="RENEW"
	var field_cache: Variant=Review.market_field_cache(w,role,tier,style) if positioned and not personal else null
	for p in Review.contenders(w,role,tier,tag,positioned):
		if positioned and w.get("visiting",{}).has(p.id): continue
		if positioned and c.get("tournaments",{}).get("pending_people",{}).has(p.id): continue
		if taken.has(str(p["id"])): continue
		if w.has("work"): Review.observe(w,p,role)
		var evidence:=Review.report(w,p)
		# Unpositioned emergency signings skip the normal trial shortlist.
		if tier==1 and not evidence.get("t2_access",int(evidence.pro)>0): continue
		var fresh:=Review.current(evidence,day)
		if not fresh and not urgent: continue
		# An unavailable trialist must not block a place in the top three.
		if trials and int(evidence.pro)==0 and not Tryouts.available(b,p,day): continue
		# The personal pass filters this in Review.contenders before truncation.
		if positioned and not personal and not Review.market_in_field(field_cache,str(p["id"]),evidence,role,day,tier,style): continue
		if positioned and not Review.signing_standard(w,evidence,tier,tag): continue
		var value:=Review.grade(w,p,role,tier,tag)
		if value>cutoff or (positioned and value==cutoff):
			Review.nominate(list if fresh else emergency,p,value,tag)
			# One independently recommended player can join the scout's top three.
			if positioned and w.has("tryout_offers") and w.get("referrals",{}).has(p.id):
				Review.nominate(referrals,p,value,tag)
	# Only an actual vacancy below five may call for an unproven stand-in.
	if list.is_empty() and urgent: list=emergency
	if not referrals.is_empty() and not list.any(func(entry):return entry[1].id==referrals[0][1].id):
		list.append(referrals[0])
	w["shortlist"]=list
	if not w.has("work"): return {} if list.is_empty() else list[0][1]
	var council:=Board.begin(w,b,opening) if positioned else {}
	if list.is_empty(): return {}
	var work: Dictionary=w["work"]
	if not work.has("shortlist"): work["shortlist"]={}
	var options: Array=[]
	for row in list:
		var candidate: Dictionary=row[1]
		var id:=str(candidate["id"])
		work["shortlist"][id]=true
		if positioned:
			var report:=Review.report(w,candidate)
			var sample:=Board.sample(report,role,day)
			var depth:=Board.level(sample,day,tier,style)
			# Unsigned FACEIT prospects compete for a trial across clubs.
			# A T3 club visited first must not pre-empt every T2 invitation.
			var ranked_only:=trials and int(report.pro)==0
			var ready:=not ranked_only and Board.direct(sample,opening,depth) and float(row[0])-minimum>=2.0
			var gap:=minimum-float(row[0])
			var approved:=Board.consider(council,report,tag,id,ready and (tier==0 or opening.kind=="RENEW"),gap)
			if not ready and trials:
				Tryouts.propose(c,b,w,candidate,role,gap)
				continue
			if not approved: continue
		options.append(candidate)
	if options.is_empty():
		Board.stage(w,role,"FOLLOW")
		return {}
	# Keep the shortlist after the first unaffordable quote. The quote alone
	# neither registers the person as employed nor reserves a cent.
	var cash:=maxi(0,int(b.get("cash",0)))
	for candidate in options:
		var daily:=_quote(_payroll_profile(candidate),tier,role,cash,1.0,0,true)
		if affordable(c,tag,maxi(0,daily-replacing_daily)):
			Board.stage(w,role,"FIELD")
			return candidate
	Board.stage(w,role,"BUDGET")
	return {}
