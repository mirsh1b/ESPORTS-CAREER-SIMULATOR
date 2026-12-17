extends RefCounted
const Staff = preload("res://scripts/club_staff.gd")
const Special = preload("res://scripts/special_npc.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const Respect = preload("res://scripts/player_respect.gd")

# A single persistent roster/finance ledger; FACEIT IDs remain the source of player identity.
const Data = preload("res://scripts/game_data.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const Form = preload("res://scripts/player_form.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Roles = preload("res://scripts/role_system.gd")
const ClubRoles = preload("res://scripts/club_role_plan.gd")
const Scout = preload("res://scripts/club_scouting.gd")
const Review = preload("res://scripts/club_scout_review.gd")
const Vacancy = preload("res://scripts/club_scout_vacancy.gd")
const Board = preload("res://scripts/club_scout_board.gd")
const Academy = preload("res://scripts/club_academy.gd")
const Nicknames = preload("res://scripts/npc_nicknames.gd")
const START_CASH = [40000, 200000, 700000]
const SPONSOR = [330, 1600, 5000]
const OPERATIONS = [90, 450, 1600]
const BASE_WAGE = [20, 100, 300]
const CONTRACT_DAYS = [56, 84, 112]
const ROSTER_LIMIT = Vacancy.LIMIT
const PRO_MAX_AGE := 40

# The upper bound is exclusive: the 40th birthday ends pro eligibility.
# Read the actual birthday even before the daily development update.
static func pro_age_eligible(p: Dictionary,day: int = -1) -> bool:
	if Staff.is_staff(str(p.get("id",""))): return false
	if p.is_empty() or p.has("pro_retired_day_v1") or p.has("retired_day") or bool(p.get("retired",false)): return false
	var development: Dictionary=p.get("development",{})
	if day>=1 and development.has("birth_day") and (development["birth_day"] is int or development["birth_day"] is float):
		return Attributes.age_on_day(development,day)<PRO_MAX_AGE
	return int(development.get("age",25))<PRO_MAX_AGE

static func _event(s: Dictionary, day: int, kind: String, id: String, origin: String, destination: String, fee: int = 0) -> void:
	s["news"].push_front({"day":day,"kind":kind,"id":id,"from":origin,"to":destination,"fee":fee})
	if s["news"].size() > 80:
		s["news"].pop_back()

static func _profile_index(c: Dictionary) -> Dictionary:
	var out := {}
	for p in c.get("faceit_players", []):
		out[str(p["id"])] = p
	return out

static func _profile(c: Dictionary, id: String) -> Dictionary:
	for p in c.get("faceit_players",[]):
		if str(p["id"]) == id:
			return p
	return {}

# The player offer passes the entire career here, not just a player row.
# Detach only the inputs read by Attributes.ensure / Roles.skill. Their
# migration and history writes stay private and cannot touch the live save.
static func _payroll_profile(p: Dictionary) -> Dictionary:
	var fields: Dictionary={}
	for key in ["id","skill","day","debut_day","retired_day","is_alias","generation_v2","career_life","preferred_role","role_skills","role_matches","role_initialization_v2"]:
		if p.has(key): fields[key]=p[key]
	if p.get("development") is Dictionary:
		var growth: Dictionary=p["development"].duplicate()
		# History is output-only for skill normalization. Keep a scratch
		# ledger without recursively copying prior days of this career.
		if growth.has("history_v1"): growth["history_v1"]=[]
		fields["development"]=growth
	if p.get("pro_career") is Dictionary:
		var pro: Dictionary=p["pro_career"]
		fields["pro_career"]={"matches":pro.get("matches",0),"appearances":pro.get("appearances",{})}
	return fields.duplicate(true)

# Shared salary valuation for human and NPC contracts. Existing contracts stay fixed.
static func salary_quote(p: Dictionary, tier: int, role: String, cash: int, rating: float = 1.0, maps: int = 0) -> int:
	return _quote(p,tier,role,cash,rating,maps,false)

# Preserve normalization on the original payroll path. A speculative quote
# already has its own detached profile for Roles.skill; reuse that same
# scratch record for Attributes.ensure, with identical inputs and order.
static func _quote(p: Dictionary,tier: int,role: String,cash: int,rating: float,maps: int,detached: bool) -> int:
	tier = clampi(tier,0,2)
	var quality := clampf((Roles.skill(p,role)*0.6+float(p.get("skill",50))*0.4)/100.0,0.0,1.0)
	var performance := lerpf(1.0,clampf(rating,0.65,1.45),clampf(float(maps)/20.0,0.0,1.0))
	var finances := clampf(sqrt(float(maxi(cash,0))/float(START_CASH[tier])),0.55,1.45)
	var overall := Attributes.overall(Attributes.ensure(p if detached else _payroll_profile(p)))
	quality = clampf((quality*0.35+overall/100.0*0.65),0.0,1.0)
	var quality_curve := pow(clampf(quality/0.58,0.55,1.65),1.35)
	var elite := 1.0 + 1.8*pow(clampf((quality-0.85)/0.15,0.0,1.0),1.5) if tier==2 else 1.0
	return maxi(1,roundi(float(BASE_WAGE[tier])*(0.45+quality*1.1)*quality_curve*performance*finances*elite))

static func _new_deal(p: Dictionary, tier: int, role: String, day: int, duration: int = 0, cash: int = -1) -> Dictionary:
	var daily := salary_quote(p,tier,role,START_CASH[tier] if cash<0 else cash)
	return {"id":p["id"],"signed_day":day,"role":role,"daily":daily,"end":day+(CONTRACT_DAYS[tier] if duration <= 0 else duration),"buyout":daily*35,"form":1.0,"maps":0}


# Reallocate each club's existing NPC payroll by actual player overall.
# The total daily payroll is conserved exactly per club, so the average wage
# does not change; only the split between stronger and weaker players changes.
static func _rebalance_club_payroll(c: Dictionary, club_data: Dictionary, known_index: Variant = null) -> void:
	var roster: Array = club_data.get("roster",[])
	if roster.size()<2: return
	var index: Dictionary = known_index if known_index is Dictionary else _profile_index(c)
	var total := 0
	var weights: Array[float] = []
	for deal in roster:
		total += maxi(1,int(deal.get("daily",1)))
		var profile: Dictionary = index.get(str(deal.get("id","")), {})
		var ovr := float(profile.get("skill",35.0))
		if not profile.is_empty():
			ovr = Attributes.overall(Attributes.ensure(_payroll_profile(profile)))
			var role := str(deal.get("role",profile.get("preferred_role","ENTRY")))
			ovr = ovr*0.78+Roles.skill(_payroll_profile(profile),role)*0.22
		weights.append(pow(maxf(1.0,ovr),2.0))
	var distributable := maxi(0,total-roster.size())
	var weight_sum := 0.0
	for weight in weights: weight_sum += weight
	if weight_sum<=0.0: return
	var assigned := roster.size()
	var fractions: Array[Dictionary] = []
	for i in range(roster.size()):
		var exact := float(distributable)*weights[i]/weight_sum
		var whole := floori(exact)
		roster[i]["daily"] = 1+whole
		assigned += whole
		fractions.append({"index":i,"fraction":exact-float(whole),"weight":weights[i]})
	fractions.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if not is_equal_approx(float(a["fraction"]),float(b["fraction"])):
			return float(a["fraction"])>float(b["fraction"])
		return float(a["weight"])>float(b["weight"]))
	var remainder := total-assigned
	for i in range(remainder):
		var target := int(fractions[i%fractions.size()]["index"])
		roster[target]["daily"] = int(roster[target]["daily"])+1
	for deal in roster:
		deal["buyout"] = maxi(1,int(deal["daily"]))*35

static func _rebalance_all_club_payroll(c: Dictionary, market_state: Dictionary) -> void:
	var index := _profile_index(c)
	for club_data in market_state.get("clubs",{}).values():
		if club_data is Dictionary:
			_rebalance_club_payroll(c,club_data,index)

# Repair initial positional contracts once. Never touch wages, duration,
# results, earned mastery or the role of a later legitimate signing.
static func _migrate_seed_roles(s: Dictionary,index: Dictionary) -> bool:
	if bool(s.get("club_role_schema_v1",false)): return true
	if index.is_empty(): return false
	var complete := true
	# An incomplete legacy club must not block repair of the other 47.
	for division in Data.scene_rosters():
		for club_data in division["teams"]:
			var b: Dictionary=s.get("clubs",{}).get(club_data["tag"],{})
			if b.is_empty() or not b.get("roster") is Array:
				complete=false
				continue
			if bool(b.get("club_role_schema_v1",false)): continue
			var roster: Array=b["roster"]
			var ready := not roster.is_empty()
			for deal in roster:
				if not deal is Dictionary or not index.has(str(deal.get("id",""))):
					ready=false
					break
			if not ready:
				complete=false
				continue
			var original := {}
			for i in range(club_data["players"].size()):
				var slot: int=Nicknames.NAMES.find(club_data["players"][i])
				if slot>=0: original["npc_%04d"%slot]=Roles.ROLES[i]
			var positional := 0
			for deal in roster:
				var id := str(deal["id"])
				if original.has(id) and str(deal.get("role",""))==str(original[id]): positional+=1
			var full_legacy := positional==5
			var team: Array=[]
			var eligible := {}
			var locked := {}
			for i in range(roster.size()):
				var deal: Dictionary=roster[i]
				var id := str(deal["id"])
				var p: Dictionary=index[id]
				var role := str(deal.get("role",""))
				# The first-day seed is the only unsigned positional policy.
				# A complete five-slot fingerprint also covers old worlds
				# initialized on a different day.
				var initial := int(deal.get("signed_day",1))<=1 or (full_legacy and original.has(id))
				if i<5:
					team.append(p)
					if initial: eligible[id]=true
					elif role in Roles.ROLES: locked[id]=role
				elif initial:
					var main := ClubRoles.preferred(p)
					if not main.is_empty(): deal["role"]=main
			if eligible.is_empty():
				b["club_role_schema_v1"]=true
				continue
			var assigned := ClubRoles.assign(team,locked)
			if assigned.is_empty():
				complete=false
				continue
			for i in range(mini(5,roster.size())):
				var deal: Dictionary=roster[i]
				var id := str(deal["id"])
				if eligible.has(id) and assigned.has(id): deal["role"]=assigned[id]
			b["club_role_schema_v1"]=true
	if complete: s["club_role_schema_v1"]=true
	return complete

static func _assign_new_club_roles(roster: Array,index: Dictionary,tier: int) -> void:
	var team: Array=[]
	for i in range(mini(5,roster.size())):
		team.append(index[str(roster[i]["id"])])
	var assigned := ClubRoles.assign(team)
	for i in range(mini(5,roster.size())):
		var deal: Dictionary=roster[i]
		var id := str(deal["id"])
		if not assigned.has(id) or deal["role"]==assigned[id]: continue
		deal["role"]=assigned[id]
		# Only newly created contracts are priced with the correct role.
		deal["daily"]=salary_quote(index[id],tier,str(deal["role"]),START_CASH[tier])
		deal["buyout"]=int(deal["daily"])*35

static func state(c: Dictionary) -> Dictionary:
	var current: Dictionary = c.get("club_market", {}) if c.get("club_market", {}) is Dictionary else {}
	if not current.is_empty() and not current.get("staff_slots_v1",false):
		preload("res://scripts/club_staff_migration.gd").ensure(c)
	if bool(current.get("startup_schema_v2", false)) and current.get("clubs", {}) is Dictionary:
		var complete := true
		for tag in Data.club_tags():
			if not current["clubs"].has(tag):
				complete = false
				break
		if complete:
			if not bool(current.get("club_role_schema_v1",false)):
				var role_index:=_profile_index(c)
				_migrate_seed_roles(current,role_index)
				_sync_contract_roles(current,role_index)
			if not bool(current.get("club_role_training_v1",false)):
				_sync_contract_roles(current,_profile_index(c))
				current["club_role_training_v1"]=true
			if not bool(current.get("salary_distribution_v1",false)):
				_rebalance_all_club_payroll(c,current)
				current["salary_distribution_v1"]=true
			if not bool(current.get("team_friend_links_v1",false)):
				var migration_complete := _sync_team_friend_links(c,current,_profile_index(c))
				if migration_complete:
					current["team_friend_links_v1"]=true
				c["club_market"]=current
			return current
	var index := _profile_index(c)
	var by_name := {}
	var pool: Array = []
	for p in index.values():
		if not pro_age_eligible(p,int(c.get("day",1))) or not LinkConnections.npc_pro_linkable(p): continue
		by_name[str(p.get("public_handle",p["name"]))] = p
		pool.append(p)
	pool.sort_custom(func(a: Dictionary,b: Dictionary): return int(a["elo"]) > int(b["elo"]))
	var s := current
	var defaults := {"clubs": {}, "news": [], "last_day": int(c.get("day", 1)), "last_market": int(c.get("day", 1)) - 7}
	for key in defaults:
		if not s.has(key) or (defaults[key] is Dictionary and not s[key] is Dictionary) or (defaults[key] is Array and not s[key] is Array):
			s[key] = defaults[key]
	var used := {}
	var life: Dictionary = c.get("living_world",{})
	var reserved := {}
	for tag in life.get("clubs",{}):
		for id in life["clubs"][tag].get("roster", []):
			reserved[str(id)] = true
	for tag in s["clubs"]:
		var saved_club = s["clubs"][tag]
		if saved_club is Dictionary:
			for entry in saved_club.get("roster", []):
				var id := str(entry.get("id", "")) if entry is Dictionary else str(entry)
				if index.has(id):
					reserved[id] = true
	var divisions := Data.scene_rosters(c)
	for tier in range(divisions.size()):
		for club in divisions[tier]["teams"]:
			var tag: String = club["tag"]
			var roster: Array = []
			var previous: Array = life.get("clubs", {}).get(tag, {}).get("roster", [])
			var saved: Dictionary = s["clubs"].get(tag, {}) if s["clubs"].get(tag, {}) is Dictionary else {}
			var saved_roster: Array = saved.get("roster", []) if saved.get("roster", []) is Array else []
			for entry in saved_roster:
				var id := str(entry.get("id", "")) if entry is Dictionary else str(entry)
				if not index.has(id) or used.has(id) or Staff.is_staff(id):
					continue
				var p: Dictionary = index[id]
				var role := str(entry.get("role", p.get("preferred_role", "ENTRY"))) if entry is Dictionary else str(p.get("preferred_role", "ENTRY"))
				if not role in Roles.ROLES:
					role = str(Roles.ROLES[roster.size() % 5])
				var deal := _new_deal(p, tier, role, int(c["day"]))
				if entry is Dictionary:
					deal.merge(entry, true)
					if not entry.has("signed_day"):
						deal["signed_day"] = int(p.get("career_life",{}).get("joined",c["day"]))
				deal["id"] = id
				deal["role"] = role
				roster.append(deal)
				used[id] = true
			for i in range(maxi(6, previous.size())):
				if roster.size() >= maxi(6, previous.size()):
					break
				var role: String = Roles.ROLES[i % 5] if i < 5 else Roles.ROLES[posmod(str(tag).hash()+i,5)]
				var p: Dictionary = {}
				if i < previous.size():
					p = index.get(str(previous[i]), {})
					if not p.is_empty() and (used.has(p["id"]) or not pro_age_eligible(p,int(c.get("day",1)))):
						p = {}
				elif i < 5:
					p = by_name.get(str(club["players"][i]),{})
					if not p.is_empty() and (used.has(p["id"]) or reserved.has(p["id"])):
						p = {}
				if p.is_empty():
					for candidate in pool:
						if candidate["id"] != "you" and not used.has(candidate["id"]) and not reserved.has(candidate["id"]) and ClubRoles.preferred(candidate) == role:
							p = candidate
							break
				if p.is_empty():
					for candidate in pool:
						if candidate["id"] != "you" and not used.has(candidate["id"]) and not reserved.has(candidate["id"]):
							p = candidate
							break
				if p.is_empty() or used.has(p["id"]):
					continue
				used[p["id"]] = true
				var days: int = 7 + posmod(str(p["id"]).hash(), int(CONTRACT_DAYS[tier]))
				var main := ClubRoles.preferred(p)
				roster.append(_new_deal(p,tier,main if not main.is_empty() else role,int(c["day"]),days))
			if saved_roster.is_empty():
				_assign_new_club_roles(roster,index,tier)
				saved["club_role_schema_v1"]=true
			var club_defaults := {"tag": tag, "tier": tier, "cash": START_CASH[tier], "income": 0, "wages": 0, "operations": 0, "transfer_in": 0, "transfer_out": 0, "prizes": 0, "bonuses": 0, "sponsor": 0, "ledger": []}
			for key in club_defaults:
				if not saved.has(key) or (key == "ledger" and not saved[key] is Array):
					saved[key] = club_defaults[key]
			saved["tier"] = tier
			Staff.assign(saved,tag)
			saved["roster"] = roster
			s["clubs"][tag] = saved
	_migrate_seed_roles(s,index)
	if not bool(s.get("salary_distribution_v1",false)):
		_rebalance_all_club_payroll(c,s)
		s["salary_distribution_v1"]=true
	c["club_market"] = s
	var team_links_complete := _sync_team_friend_links(c,s,index)
	_sync_life(c, s, int(c["day"]),index)
	s["club_role_training_v1"]=true
	s["team_friend_links_v1"] = team_links_complete
	s["staff_slots_v1"] = true
	s["startup_schema_v2"] = true
	return s

static func club(c: Dictionary, tag: String) -> Dictionary:
	return state(c)["clubs"].get(tag,{})

static func post(c: Dictionary, tag: String, category: String, amount: int, day: int = -1) -> void:
	var b := club(c,tag)
	if b.is_empty() or amount == 0:
		return
	_post_club(b,category,amount,int(c["day"]) if day < 0 else day)

# Daily clearing already owns a normalized club record. Reuse it instead
# of revalidating the entire club market for each individual ledger line.
static func _post_club(b: Dictionary,category: String,amount: int,day: int) -> void:
	if b.is_empty() or amount==0: return
	b["cash"] = int(b["cash"])+amount
	if b.has(category):
		b[category] = int(b[category])+absi(amount)
	if amount > 0:
		b["income"] = int(b["income"])+amount
	b["ledger"].push_front({"day":day,"category":category,"amount":amount})
	if b["ledger"].size()>90:
		b["ledger"].pop_back()

static func wage_bill(c: Dictionary, tag: String) -> int:
	var b := club(c,tag)
	var total := 0
	for d in b.get("roster",[]):
		total += int(d["daily"])
	var human: Dictionary = c.get("pro_career",{}).get("contract",{})
	if human.get("tag","") == tag:
		total += int(human["daily"])
	return total

static func affordable(c: Dictionary, tag: String, daily: int, fee: int = 0, bonus: int = 0) -> bool:
	var b := club(c,tag)
	if b.is_empty():
		return false
	# Keep 14 days of committed expenditure after a signing; bonuses estimated at two weekly wins.
	var tier := int(b["tier"])
	var required: int = fee + 14 * (wage_bill(c, tag) + daily + int(OPERATIONS[tier])) + 4 * bonus
	return int(b["cash"]) >= required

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
	var assigned := {}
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
	var five := lineup(c,tag,false)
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
	var used := {}
	for b in state(c)["clubs"].values():
		for d in b["roster"]:
			used[d["id"]] = true
	var pool: Array = []
	for p in c.get("faceit_players",[]):
		if Special.is_identity(str(p.get("id",""))):
			continue
		if str(p.get("npc_category",""))!="ATHLETE" and pro_age_eligible(p,day) and LinkConnections.npc_pro_linkable(p) and not used.has(p["id"]) and not _ac_excluded(p):
			pool.append(p)
	if sort_by_skill: pool.sort_custom(func(a: Dictionary,b: Dictionary): return float(a["skill"]) > float(b["skill"]))
	return pool

# One transient role index per market pass. Never store player objects
# or the archive on a contract. The taken set follows signings within the pass.
static func _consider_candidate(w: Dictionary,p: Dictionary,role: String="",from_pool: bool=false) -> void:
	if float(p.get("skill",0.0))<45.0: return
	var day:=int(w["day"])
	if not from_pool and (Special.is_identity(str(p.get("id",""))) or _ac_excluded(p) or not pro_age_eligible(p,day) or not LinkConnections.npc_pro_linkable(p)): return
	if Injuries.blocked(p,day): return
	if p.has("debut_day") and int(p.get("career_life",{}).get("pro_maps",0))==0 and int(p.get("matches",0))<8: return
	var keys: Array=Roles.ROLES if role.is_empty() else [role]
	var evidence: Dictionary={}
	for key in keys:
		if not ClubRoles.qualified(p,key): continue
		# The full pool remains available to emergency cover. On a normal
		# search, skip unconfirmed records once here, not for each club.
		w["eligible"][key].append(p)
		if not from_pool: continue
		if evidence.is_empty(): evidence=Review.report(w,p)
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
	var taken: Dictionary=w.get("taken",{})
	var day:=int(w["day"])
	var personal:=bool(w.get("personal",false))
	var urgent:=minimum<=0.0 and not personal and opening.is_empty()
	var positioned:=not opening.is_empty() and not urgent and Review.Staff.STAFF.has(tag)
	var cutoff:=minf(entry_floor,minimum) if positioned and entry_floor>=0.0 else minimum
	var style:=int(Review.Staff.STAFF[tag][1]) if positioned else 0
	for p in Review.contenders(w,role,tier,tag,positioned):
		if taken.has(str(p["id"])) or float(p["skill"])<[45.0,60.0,72.0][tier]: continue
		if w.has("work"): Review.observe(w,p,role)
		var evidence:=Review.report(w,p)
		var fresh:=Review.current(evidence,day)
		if not fresh and not urgent: continue
		# The personal pass filters this in Review.contenders before truncation.
		if positioned and not personal and Board.readiness(evidence,role,day,tier,style)==Board.WAIT: continue
		var value:=Review.grade(w,p,role,tier,tag)
		if value>cutoff or (positioned and value==cutoff):
			Review.nominate(list if fresh else emergency,p,value,tag)
	# Only an actual vacancy below five may call for an unproven stand-in.
	if list.is_empty() and urgent: list=emergency
	w["shortlist"]=list
	if not w.has("work"): return {} if list.is_empty() else list[0][1]
	var b:=Vacancy.club(c,tag)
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
			var ready:=Board.direct(sample,opening,depth) and float(row[0])-minimum>=2.0
			if not Board.consider(council,report,tag,id,ready,minimum-float(row[0])): continue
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


# A normal paid move requires a meaningful spell at the current club.
# Renewals do not reset this clock. Legacy saves use the existing joined date.
static func transfer_eligible(p: Dictionary, deal: Dictionary, day: int, tier: int) -> bool:
	if not pro_age_eligible(p,day): return false
	var life: Dictionary = p.get("career_life",{})
	var joined := int(deal.get("signed_day",life.get("joined",day)))
	return day-joined >= CONTRACT_DAYS[clampi(tier,0,2)]

# A club can name alternative roles for its last place, but can sign only
# one person into that place. Compare the gain over the actual requirement
# for each role before committing a wage or releasing a candidate.
static func _free_pick(c: Dictionary,b: Dictionary,openings: Array,squad: Dictionary,pool: Array,w: Dictionary) -> Dictionary:
	var best: Dictionary={}
	var tier:=int(b["tier"])
	var tag:=str(b["tag"])
	for row in openings:
		if row["kind"]=="RENEW": continue
		var role:=str(row["role"])
		var rival:=float(squad["best"].get(role,0.0))
		var anchor_grade:=Review.role_baseline(squad,role)
		var minimum:=Vacancy.floor_grade(row,rival,anchor_grade)
		var candidate:=_find_candidate(pool,role,tier,minimum,c,w,tag,0,row,Vacancy.invite_floor(anchor_grade,minimum))
		if candidate.is_empty(): continue
		var gain:=maxf(0.0,Review.grade(w,candidate,role,tier,tag)-minimum)+Vacancy.priority(row)
		if not best.is_empty() and gain<=float(best["gain"]): continue
		best={"person":candidate,"role":role,"gain":gain}
	return best

static func _sign_pick(c: Dictionary,s: Dictionary,b: Dictionary,choice: Dictionary,pool: Array,w: Dictionary) -> bool:
	if choice.is_empty(): return false
	var role:=str(choice["role"])
	var tag:=str(b["tag"])
	var day:=int(w["day"])
	var p: Dictionary=choice["person"]
	var id:=str(p["id"])
	if Staff.is_staff(id) or w["taken"].has(id): return false
	var deal:=_new_deal(p,int(b["tier"]),role,day,0,maxi(0,int(b["cash"])))
	if not affordable(c,tag,int(deal["daily"])):
		Board.stage(w,role,"BUDGET")
		return false
	b["roster"].append(deal)
	Review.hired(w,b,p,role,"SIGN" if Review.current(Review.report(w,p),day) else "COVER")
	pool.erase(p)
	w["taken"][id]=true
	_event(s,day,"SIGN",id,"FREE",tag)
	return true

static func _market_day(c: Dictionary, day: int, index: Dictionary, tree: SceneTree = null) -> void:
	var s := state(c)
	var scan_started:=Time.get_ticks_usec()
	var pool := free_agents(c,false)
	# Only observed, recent match evidence. Persist a bounded public report,
	# keep the larger per-pass lookup local to this market review.
	var reports:=Review.window(c,day)
	var scouting:=Scout.start(day)
	reports["eligible"]={}
	reports["observed"]={}
	for role in Roles.ROLES:
		reports["eligible"][role]=[]
		reports["observed"][role]=[]
	# The player's live deal is separate from the NPC payroll. Count the
	# occupied position, without appending to / changing a real roster.
	var contract: Dictionary=c.get("pro_career",{}).get("contract",{})
	if int(contract.get("start",day))<=day and day<int(contract.get("end",0)):
		var member:=Roles.player_data(c)
		member["elo"]=int(Accounts.value(c,"main","elo",0))
		member["history"]=Accounts.value(c,"main","faceit_history",[])
		reports["signed"]={"id":"you","tag":contract.get("tag",""),"role":contract.get("role",member["preferred_role"]),"member":member}
	for p in pool:
		if tree!=null and Time.get_ticks_usec()-scan_started>=8000:
			await tree.process_frame
			scan_started=Time.get_ticks_usec()
		_consider_candidate(reports,p,"",true)
		Scout.observe(scouting,p,reports)
	scouting.erase("reports")
	s["scouting_v1"]=scouting
	# A player may change employer only once in this market pass.
	# The roster mutates while clubs are visited; without this guard a newly
	# signed reserve can be bought repeatedly by subsequent clubs on the same day.
	var moved_today := {}
	reports["taken"]=moved_today
	# Routine departures are paced per club, including sales to other clubs.
	# Emergency replacements (retirement, sanctions) are independent.
	var outgoing := {}
	var slice_started := Time.get_ticks_usec()
	for tag in s["clubs"]:
		if tree != null and Time.get_ticks_usec()-slice_started >= 8000:
			await tree.process_frame
			slice_started = Time.get_ticks_usec()
		var b: Dictionary = s["clubs"][tag]
		var tier := int(b["tier"])
		var roster: Array = b["roster"]
		reports["work"]={"ids":{},"roles":[],"with_maps":0,"with_official":0}
		for i in range(roster.size()-1,-1,-1):
			if tree != null and Time.get_ticks_usec()-slice_started >= 8000:
				await tree.process_frame
				slice_started = Time.get_ticks_usec()
			var d: Dictionary = roster[i]
			var p: Dictionary = index.get(str(d["id"]),{})
			# Never extend an ineligible contract even during a standalone market pass.
			if not pro_age_eligible(p,day): continue
			# Existing saves may contain an old long Papich contract. Bring it
			# down to his solo-first 28-day ceiling before considering renewal.
			if Special.is_identity(str(d.get("id",""))):
				var life: Dictionary=p.get("career_life",{}) if p.get("career_life",{}) is Dictionary else {}
				var signed_day := int(d.get("signed_day",life.get("joined",day)))
				var solo_end := signed_day+Special.TEAM_TERM_DAYS
				d["end"]=mini(int(d.get("end",solo_end)),solo_end)
			if day < int(d["end"]):
				continue
			if c.get("tournaments",{}).get("pending_people",{}).has(str(d["id"])): continue
			var role_count := 0
			for member in roster:
				if member["role"] == d["role"]:
					role_count += 1
			var threshold:=Review.grade(reports,p,str(d["role"]),tier,str(tag))+3.0
			var succession:={"role":str(d["role"]),"kind":"RENEW","division":Vacancy.DIVISIONS[tier],
				"coverage":role_count,"appointed":maxi(0,Vacancy._whole(d.get("signed_day")))}
			var candidate:=_find_candidate(pool,str(d["role"]),tier,threshold,c,reports,str(tag),int(d["daily"]),succession)
			if Special.is_identity(str(d.get("id",""))):
				# Papich does not roll into a normal renewal. Replace him when
				# possible; otherwise release an extra or keep only a 7-day
				# emergency hold so a five-player lineup is never broken.
				var replacement: Dictionary=_new_deal(candidate,tier,str(d["role"]),day,0,maxi(0,int(b["cash"]))) if not candidate.is_empty() else {}
				if not replacement.is_empty() and affordable(c,tag,maxi(0,int(replacement["daily"])-int(d["daily"]))) and not outgoing.has(tag):
					roster[i]=replacement
					Review.hired(reports,b,candidate,str(d["role"]),"REPLACE")
					pool.erase(candidate)
					moved_today[str(candidate["id"])]=true
					moved_today[str(d["id"])]=true
					if not p.is_empty(): Special.team_left(p,day)
					outgoing[tag]=true
					_event(s,day,"RELEASE",str(d["id"]),tag,"FREE")
					_event(s,day,"SIGN",str(candidate["id"]),"FREE",tag)
				elif roster.size()>5 and not outgoing.has(tag):
					outgoing[tag]=true
					roster.remove_at(i)
					if not p.is_empty(): Special.team_left(p,day)
					moved_today[str(d["id"])]=true
					_event(s,day,"RELEASE",str(d["id"]),tag,"FREE")
				else:
					d["end"]=day+7
				continue
			# Preserve a legal five even during financial trouble; release extras or replace expired starters.
			if role_count > 1 and roster.size()>5 and (float(d["form"]) < 0.95 or int(b["cash"]) < 0):
				if outgoing.has(tag):
					d["end"] = day+7
					continue
				outgoing[tag] = true
				roster.remove_at(i)
				if not p.is_empty():
					moved_today[str(p["id"])] = true
				_event(s,day,"RELEASE",str(d["id"]),tag,"FREE")
			elif not candidate.is_empty():
				var next := _new_deal(candidate,tier,str(d["role"]),day,0,maxi(0,int(b["cash"])))
				if affordable(c,tag,maxi(0,int(next["daily"])-int(d["daily"]))):
					if outgoing.has(tag):
						d["end"] = day+7
						continue
					outgoing[tag] = true
					roster[i] = next
					Review.hired(reports,b,candidate,str(d["role"]),"REPLACE")
					pool.erase(candidate)
					moved_today[str(candidate["id"])] = true
					if not p.is_empty():
						moved_today[str(p["id"])] = true
					_event(s,day,"RELEASE",str(d["id"]),tag,"FREE")
					_event(s,day,"SIGN",str(candidate["id"]),"FREE",tag)
				else:
					d["end"] = day+14
			else:
				var renewed := salary_quote(p,tier,str(d["role"]),int(b["cash"]),float(d["form"]),int(d["maps"])) if not p.is_empty() else int(d["daily"])
				if affordable(c,tag,maxi(0,renewed-int(d["daily"]))):
					d["daily"] = renewed
					d["buyout"] = renewed*35
				d["end"] = day+CONTRACT_DAYS[tier]
				Board.stage(reports,str(d["role"]),"RENEWED")
				_event(s,day,"RENEW",str(d["id"]),tag,tag)
		var squad:=Review.squad(reports,b,index)
		var openings:=Vacancy.plan(c,b,day)
		var added:=false
		if roster.size()<5:
			# Preserve the emergency path. Even a club with its human away
			# must be able to field five and never wait a week for paperwork.
			var coverage: Dictionary={}
			var quality: Dictionary={}
			for role in Roles.ROLES:
				coverage[role]=int(squad["count"].get(role,0))
				quality[role]=float(squad["best"].get(role,0.0))
			var priorities: Array=Roles.ROLES.duplicate()
			priorities.sort_custom(func(a,b):
				if int(coverage[a])!=int(coverage[b]): return int(coverage[a])<int(coverage[b])
				if float(quality[a])!=float(quality[b]): return float(quality[a])<float(quality[b])
				return Roles.ROLES.find(a)<Roles.ROLES.find(b))
			for role in priorities:
				var p:=_find_candidate(pool,role,tier,Review.role_baseline(squad,role),c,reports,str(tag))
				if p.is_empty(): continue
				var deal:=_new_deal(p,tier,role,day,0,maxi(0,int(b["cash"])))
				if not affordable(c,tag,int(deal["daily"])): continue
				roster.append(deal)
				Review.hired(reports,b,p,role,"SIGN" if Review.current(Review.report(reports,p),day) else "COVER")
				pool.erase(p)
				moved_today[str(p["id"])]=true
				_event(s,day,"SIGN",str(p["id"]),"FREE",tag)
				added=true
				break
		elif roster.size()<6:
			added=_sign_pick(c,s,b,_free_pick(c,b,openings,squad,pool,reports),pool,reports)
		if added:
			squad=Review.squad(reports,b,index)
			openings=Vacancy.plan(c,b,day)
		# Count the human's signed agreement too. An invitation, an ongoing
		# trial or a shortlisting is not a reservation or a payment.
		if roster.size()>=ROSTER_LIMIT or not openings.any(func(row): return row["kind"]!="RENEW"):
			Review.finish_club(reports,b)
			continue
		# Compare an upgrade on the free market with a paid transfer for
		# the SAME remaining place. No second free signing in one pass.
		var challenger:=_free_pick(c,b,openings,squad,pool,reports) if not added and roster.size()>=6 else {}
		var best_deal: Dictionary = {}
		var best_origin := ""
		var best_value := float(challenger.get("gain",0.0))
		for other in s["clubs"]:
			if tree != null and Time.get_ticks_usec()-slice_started >= 8000:
				await tree.process_frame
				slice_started = Time.get_ticks_usec()
			if other == tag or outgoing.has(other):
				continue
			var seller: Dictionary = s["clubs"][other]
			if int(seller["tier"]) > tier or seller["roster"].size() <= 5:
				continue
			for d in seller["roster"]:
				var need:=Vacancy.position(openings,str(d["role"]))
				if need.is_empty() or need["kind"]=="RENEW": continue
				var same_role := 0
				for mate in seller["roster"]:
					if mate["role"] == d["role"]:
						same_role += 1
				if same_role < 2:
					continue
				var p: Dictionary = index.get(str(d["id"]),{})
				if Special.is_identity(str(d.get("id",""))) or (not pro_age_eligible(p,day) or not LinkConnections.npc_pro_linkable(p)) or c.get("tournaments",{}).get("pending_people",{}).has(str(d["id"])) or moved_today.has(str(d["id"])) or not transfer_eligible(p,d,day,int(seller["tier"])):
					continue
				var target_role:=str(d["role"])
				if not ClubRoles.qualified(p,target_role) or Injuries.blocked(p,day) or _ac_excluded(p): continue
				var value:=Review.grade(reports,p,target_role,tier,str(tag))
				Review.observe(reports,p,target_role)
				var proof:=Review.report(reports,p)
				if not Review.current(proof,day): continue
				var style:=int(Review.Staff.STAFF[tag][1])
				var sample:=Board.sample(proof,target_role,day)
				if not Board.direct(sample,need,Board.level(sample,day,tier,style)): continue
				var local_best:=float(squad["best"].get(target_role,0.0))
				var minimum:=maxf(Review.role_baseline(squad,target_role),local_best+5.0)
				var gain:=value-minimum+Vacancy.priority(need)
				if value>minimum and gain>best_value and affordable(c,tag,int(d["daily"]),int(d["buyout"])):
					best_value = gain
					best_deal = d
					best_origin = other
		if not best_deal.is_empty():
			var fee := int(best_deal["buyout"])
			s["clubs"][best_origin]["roster"].erase(best_deal)
			outgoing[best_origin] = true
			var bought := best_deal.duplicate(true)
			bought["end"] = day+CONTRACT_DAYS[tier]
			bought["signed_day"] = day
			roster.append(bought)
			Review.hired(reports,b,index[str(bought["id"])],str(bought["role"]),"TRANSFER")
			moved_today[str(bought["id"])] = true
			transfer(c,best_origin,tag,fee)
			_event(s,day,"TRANSFER",str(bought["id"]),best_origin,tag,fee)
		elif not challenger.is_empty():
			_sign_pick(c,s,b,challenger,pool,reports)
		Review.finish_club(reports,b)

# Replace a retiring player before removing his identity from the active pool.
# An emergency starter keeps every club playable even during a deficit.
static func replace_retiree(c: Dictionary, id: String, day: int, reason: String = "RETIREMENT") -> bool:
	var s := state(c)
	var used := {}
	var tag := ""
	var position := -1
	for club_tag in s["clubs"]:
		var roster: Array = s["clubs"][club_tag]["roster"]
		for i in range(roster.size()):
			var member: Dictionary = roster[i]
			used[member["id"]] = true
			if member["id"] == id:
				tag = str(club_tag)
				position = i
	if tag.is_empty():
		return true
	var b: Dictionary = s["clubs"][tag]
	var roster: Array = b["roster"]
	var previous: Dictionary = roster[position]
	var role := str(previous["role"])
	var candidate: Dictionary = {}
	var best := -INF
	var reports:=Review.window(c,day)
	for p in c.get("faceit_players", []):
		if used.has(p["id"]) or _ac_excluded(p) or Injuries.blocked(p,day) or (not pro_age_eligible(p,day) or not LinkConnections.npc_pro_linkable(p)) or p.has("retired_day") or str(p.get("npc_category",""))=="ATHLETE" or int(p.get("development", {}).get("age", 25)) >= 35:
			continue
		if Special.is_identity(str(p.get("id",""))) and not Special.accepts_team_offer(p,day,tag):
			continue
		# A future rookie cannot use an emergency vacancy to bypass the real
		# amateur/ranked route. Established pros still qualify as emergency cover.
		if p.has("debut_day") and int(p.get("career_life",{}).get("pro_maps",0))==0:
			var tier := int(b["tier"])
			if int(p.get("matches",0))<8 or float(p["skill"])<[45.0,60.0,72.0][tier]: continue
		# Prefer a natural replacement; retain the emergency fallback if
		# nobody qualified is available and the club would lose its five.
		var score:=Review.grade(reports,p,role,int(b["tier"]),tag)
		if ClubRoles.qualified(p,role): score+=20.0
		if score > best:
			best = score
			candidate = p
	if candidate.is_empty():
		if roster.size() <= 5 and not reason in ["AGE_LIMIT","CATALOG_REMOVED"]:
			return false
		roster.remove_at(position)
	else:
		var duration := Special.TEAM_TERM_DAYS if Special.is_identity(str(candidate.get("id",""))) else 0
		roster[position] = _new_deal(candidate, int(b["tier"]), role, day,duration)
		if Special.is_identity(str(candidate.get("id",""))): Special.team_joined(candidate,day)
		_event(s, day, "SIGN", str(candidate["id"]), "FREE", tag)
	_event(s, day, reason, id, tag, "")
	_sync_life(c, s, day)
	return true

# A club funds at most one youth course at a time. This does not sign a
# player, reserve their time, block other offers or grant promotion.
static func _academy_eligible(p: Dictionary,day: int) -> bool:
	return Academy.available(p,day) and not _ac_excluded(p) and not Special.is_identity(str(p["id"])) and str(p.get("npc_category",""))!="ATHLETE" and pro_age_eligible(p,day) and LinkConnections.npc_pro_linkable(p) and not Injuries.blocked(p,day) and Academy.willing(p,day)

static func _academy_review(c: Dictionary,s: Dictionary,index: Dictionary,day: int,tree: SceneTree=null) -> void:
	if day<=int(s.get("academy_review_day",0)): return
	# Recover a missing club pointer from its paid personal ledger; never
	# debit the budget a second time on restore.
	var eligible: Array=[]
	for p in index.values():
		var course:=Academy.pending_or_active(p,day)
		if not course.is_empty():
			var tag:=str(course["club"])
			var club: Dictionary=s["clubs"].get(tag,{})
			if club.is_empty():
				Academy.finish(p,tag,day,"CONFLICT")
			elif not Academy.refresh_club(club,index,tag,day,c.get("npc_generations",{}).get("retired",{})):
				club["academy_v1"]={"id":str(p["id"]),"role":course["role"],"start":course["start"],"until":course["until"]}
			elif not Academy.matches(club["academy_v1"],p,tag):
				# A valid paid pointer wins if a damaged save contains two
				# courses for one club. No new charge, refund or training.
				Academy.finish(p,tag,day,"CONFLICT")
			continue
		if not _academy_eligible(p,day): continue
		eligible.append(p)
	var options:=Academy.options(eligible,day)
	var claimed: Dictionary={}
	var started:=Time.get_ticks_usec()
	var tags: Array=s["clubs"].keys()
	# Rotate first choice weekly to avoid the same club always taking a prospect.
	tags.sort()
	if not tags.is_empty():
		var offset:=posmod(floori(float(day)/7.0),tags.size())
		tags=tags.slice(offset)+tags.slice(0,offset)
	for tag in tags:
		if tree!=null and Time.get_ticks_usec()-started>=8000:
			await tree.process_frame
			started=Time.get_ticks_usec()
		var b: Dictionary=s["clubs"][tag]
		if Academy.refresh_club(b,index,str(tag),day,c.get("npc_generations",{}).get("retired",{})):
			claimed[str(b["academy_v1"]["id"])]=true
			continue
		var tier:=clampi(int(b.get("tier",0)),0,2)
		var cost:=int(Academy.COST[tier])
		if not affordable(c,str(tag),0,cost): continue
		var enrolled:=false
		for need in Academy.priorities(b.get("roster",[]),index,day):
			if need["risk"]=="COVERED": continue
			var role:=str(need["role"])
			for candidate in options[role]:
				var id:=str(candidate["id"])
				if claimed.has(id) or int(candidate["elo"])<int(Academy.ENTRY_ELO[tier]): continue
				var p: Dictionary=index.get(id,{})
				if not _academy_eligible(p,day) or int(p.get("elo",0))<int(Academy.ENTRY_ELO[tier]) or not Academy.enroll(p,str(tag),role,day,cost): continue
				_post_club(b,"operations",-cost,day)
				b["academy_v1"]={"id":id,"role":role,"start":day+1,"until":day+1+Academy.DURATION}
				claimed[id]=true
				enrolled=true
				break
			if enrolled: break
	s["academy_review_day"]=day

static func advance(c: Dictionary, through_day: int = -1, tree: SceneTree = null, known_players: Dictionary = {}) -> void:
	var s := state(c)
	var today := int(c["day"]) if through_day < 0 else through_day
	if today<=int(s["last_day"]): return
	var index := _profile_index(c) if known_players.is_empty() else known_players
	var slice_started := Time.get_ticks_usec()
	for day in range(int(s["last_day"])+1,today+1):
		for tag in s["clubs"]:
			if tree != null and Time.get_ticks_usec()-slice_started >= 8000:
				await tree.process_frame
				slice_started = Time.get_ticks_usec()
			var b: Dictionary = s["clubs"][tag]
			if b.has("academy_v1"): Academy.refresh_club(b,index,str(tag),day,c.get("npc_generations",{}).get("retired",{}))
			var tier := int(b["tier"])
			var wages := 0
			for d in b["roster"]:
				wages += int(d["daily"])
				if index.has(str(d["id"])): Chronicle.salary(index[str(d["id"])],day,int(d["daily"]))
			_post_club(b,"sponsor",SPONSOR[tier],day)
			_post_club(b,"operations",-OPERATIONS[tier],day)
			_post_club(b,"wages",-wages,day)
		if day-int(s["last_market"]) >= 7:
			var group_market: bool=day==int(c["day"]) and not bool(c.get("_world_generation_active",false))
			if group_market: load("res://scripts/team_promotion.gd").market_review(c,day)
			if tree != null:
				await _market_day(c,day,index,tree)
				slice_started = Time.get_ticks_usec()
			else:
				_market_day(c,day,index)
			_sync_life(c,s,day,index)
			if group_market:
				if tree!=null: await _academy_review(c,s,index,day,tree)
				else: _academy_review(c,s,index,day)
			s["last_market"] = day
			if group_market: load("res://scripts/team_promotion.gd").offer_human(c,day)
		s["last_day"] = day

# Living World remains the source of player relationships and career history.
# Market contracts are the sole authority for professional membership.
static func _account_social_for(c: Dictionary,member_id: String,index: Dictionary) -> Dictionary:
	if member_id == "you":
		var raw_player: Variant = c.get("faceit_social",{})
		return raw_player if raw_player is Dictionary else {}
	var person: Dictionary = index.get(member_id,{})
	if person.is_empty():
		return {}
	var payload: Variant = person.get("faceit_account_payload",{})
	var raw_social: Variant = payload.get("faceit_social",person.get("faceit_social",{})) if payload is Dictionary else person.get("faceit_social",{})
	return raw_social if raw_social is Dictionary else {}

static func _team_friend_allowed(c: Dictionary,own_id: String,friend_id: String,own_social: Dictionary,index: Dictionary) -> bool:
	var own_blocked: Variant = own_social.get("blocked",[])
	if own_blocked is Array and (friend_id in own_blocked or Accounts.owner_id(friend_id) in own_blocked):
		return false
	var friend_social := _account_social_for(c,friend_id,index)
	var friend_blocked: Variant = friend_social.get("blocked",[])
	if friend_blocked is Array and (own_id in friend_blocked or Accounts.owner_id(own_id) in friend_blocked):
		return false
	return true

static func _remember_team_friends(c: Dictionary,social: Dictionary,own_id: String,team_ids: Array,club_tag: String,index: Dictionary) -> void:
	var raw_team: Variant = social.get("team_friends",[])
	var team_friends: Array = []
	if raw_team is Array:
		for raw_team_friend in raw_team:
			var saved_team_id := str(raw_team_friend)
			if not saved_team_id.is_empty() and saved_team_id != own_id and not team_friends.has(saved_team_id) and _team_friend_allowed(c,own_id,saved_team_id,social,index):
				team_friends.append(saved_team_id)
	var raw_friends: Variant = social.get("friends",[])
	var friends: Array = []
	if raw_friends is Array:
		for raw_account_friend in raw_friends:
			var saved_friend_id := str(raw_account_friend)
			if not saved_friend_id.is_empty() and saved_friend_id != own_id and not friends.has(saved_friend_id) and _team_friend_allowed(c,own_id,saved_friend_id,social,index):
				friends.append(saved_friend_id)
	var raw_requests: Variant = social.get("friend_requests",{})
	var requests: Dictionary = raw_requests if raw_requests is Dictionary else {}
	for raw in team_ids:
		var friend_id := str(raw)
		if friend_id.is_empty() or friend_id == own_id or not _team_friend_allowed(c,own_id,friend_id,social,index):
			continue
		Dialogue.sync_team_status(c,social,friend_id,true,club_tag)
		if not team_friends.has(friend_id):
			team_friends.append(friend_id)
		if not friends.has(friend_id):
			friends.append(friend_id)
		var request: Variant = requests.get(friend_id,{})
		if request is Dictionary and str(request.get("status","")) in ["PENDING","INCOMING"]:
			request["status"] = "ACCEPTED"
			request["resolved"] = int(c.get("day",1))
			request["reason"] = "TEAMMATE"
			requests[friend_id] = request
	# Former teammates remain friends, but their active roster spell closes.
	for raw_former in team_friends.duplicate():
		var former_id := str(raw_former)
		if former_id.is_empty() or former_id == own_id or team_ids.has(former_id) or not friends.has(former_id):
			continue
		Dialogue.sync_team_status(c,social,former_id,false)
	team_friends.sort()
	friends.sort()
	social["team_friends"] = team_friends
	social["friends"] = friends
	var final_links: Variant = social.get("friend_links",{})
	social["friend_links"] = final_links if final_links is Dictionary else {}
	social["friend_requests"] = requests

static func _remember_person_team_friends(c: Dictionary,p: Dictionary,team_ids: Array,club_tag: String,index: Dictionary) -> void:
	var payload: Variant = p.get("faceit_account_payload",{})
	var raw_social: Variant = payload.get("faceit_social",p.get("faceit_social",{})) if payload is Dictionary else p.get("faceit_social",{})
	var social: Dictionary = raw_social.duplicate(true) if raw_social is Dictionary else {}
	_remember_team_friends(c,social,str(p.get("id","")),team_ids,club_tag,index)
	if payload is Dictionary and not payload.is_empty():
		payload["faceit_social"] = social
		p["faceit_account_payload"] = payload
	else:
		p["faceit_social"] = social

static func _remember_human_team_friends(c: Dictionary,team_ids: Array,club_tag: String,index: Dictionary) -> void:
	var raw_social: Variant = c.get("faceit_social",{})
	var social: Dictionary = raw_social.duplicate(true) if raw_social is Dictionary else {}
	_remember_team_friends(c,social,"you",team_ids,club_tag,index)
	c["faceit_social"] = social

# Record each roster as a reciprocal FACEIT friend group. Team links are
# account-scoped snapshots and remain after transfers.
static func _sync_team_friend_links(c: Dictionary, s: Dictionary, index: Dictionary) -> bool:
	var complete := true
	var human_tag := str(c.get("pro_career",{}).get("contract",{}).get("tag",""))
	for tag in s.get("clubs",{}):
		var team_ids: Array = []
		for d in s["clubs"][tag].get("roster",[]):
			var member_id := str(d.get("id",""))
			if member_id.is_empty():
				continue
			if member_id == "you":
				if str(tag) == human_tag:
					team_ids.append("you")
				continue
			if not index.has(member_id):
				if c.get("npc_generations",{}).get("retired",{}).has(Accounts.owner_id(member_id)):
					continue
				complete = false
				continue
			var member: Dictionary = index[member_id]
			if member.has("retired_day") or bool(member.get("faceit_no_account",false)):
				continue
			team_ids.append(member_id)
		if str(tag) == human_tag and not team_ids.has("you"):
			team_ids.append("you")
		var unique_team_ids: Array = []
		for raw_member_id in team_ids:
			var unique_member_id := str(raw_member_id)
			if not unique_member_id.is_empty() and not unique_team_ids.has(unique_member_id):
				unique_team_ids.append(unique_member_id)
		team_ids = unique_team_ids
		for member_id in team_ids:
			if member_id == "you":
				var npc_ids: Array = team_ids.filter(func(value): return str(value) != "you")
				_remember_human_team_friends(c,npc_ids,str(tag),index)
			elif index.has(member_id):
				_remember_person_team_friends(c,index[member_id],team_ids,str(tag),index)
	return complete

# Repair derived training duties without changing membership, friends,
# contracts or event history when opening an older save.
static func _sync_contract_roles(s: Dictionary,index: Dictionary) -> void:
	for b in s.get("clubs",{}).values():
		for deal in b.get("roster",[]):
			var p: Dictionary=index.get(str(deal.get("id","")),{})
			var life: Dictionary=p.get("career_life",{})
			if not life.is_empty() and str(life.get("club",""))==str(b.get("tag","")):
				life["club_role"]=str(deal.get("role",""))

static func _sync_life(c: Dictionary, s: Dictionary, day: int, known_players: Dictionary = {}) -> void:
	var life: Dictionary = c.get("living_world",{})
	var index := _profile_index(c) if known_players.is_empty() else known_players
	# FACEIT roster friendships must still sync in old saves that predate the
	# Living World club ledger.
	_sync_team_friend_links(c,s,index)
	# Reconcile signed members even if the derived living-world ledger is absent.
	LinkConnections.sync_pro_connections(c)
	if life.is_empty() or not life.get("clubs", {}) is Dictionary:
		return
	var assigned := {}
	var assigned_roles := {}
	var moved := {}
	for tag in s["clubs"]:
		var ids: Array = []
		for d in s["clubs"][tag]["roster"]:
			var id := str(d["id"])
			assigned[id] = tag
			assigned_roles[id]=str(d.get("role",""))
			ids.append(id)
		if life["clubs"].has(tag):
			life["clubs"][tag]["roster"] = ids
			life["clubs"][tag]["offer"] = {}
	for p in index.values():
		var id := str(p["id"])
		var data: Dictionary = p.get("career_life",{})
		if data.is_empty():
			continue
		var old := str(data.get("club",""))
		var next := str(assigned.get(id,""))
		data["club_role"]=str(assigned_roles.get(id,""))
		# category() and role allocation also run without a career argument.
		if next.is_empty():
			data.erase("club_tier")
		elif Data.tier_cycle(c).has("tiers"):
			data["club_tier"]=Data.current_tier(c,next,"T3")
		data["offer"] = {}
		if old == next:
			continue
		Chronicle.observe(p,day)
		data["club"] = next
		if not next.is_empty() and p.get("academy_v1") is Dictionary:
			var academy_tag:=str(p["academy_v1"].get("club",""))
			Academy.finish(p,academy_tag,day)
			var academy_club: Dictionary=s["clubs"].get(academy_tag,{})
			if not academy_club.is_empty():
				Academy.remember_report(academy_club,p,p["academy_v1"])
				if Academy.matches(academy_club.get("academy_v1",{}),p,academy_tag): academy_club.erase("academy_v1")
		Chronicle.team(p,day,next)
		data["joined"] = day
		if not known_players.is_empty() and not bool(c.get("_world_generation_active",false)):
			load("res://scripts/link_profile_status.gd").team(p,day,next)
		if next.is_empty():
			data["released_day"] = day
		else:
			if not str(data.get("mix","")).is_empty():
				moved[str(data["mix"])] = true
			life["transfers"] = int(life["transfers"])+1
		var event := {"day":day,"id":id,"text":"%s: %s → %s" % [p["name"],old if not old.is_empty() else "FREE",next if not next.is_empty() else "FREE"]}
		if not data.get("events", []) is Array:
			data["events"] = []
		if not data.has("events"):
			data["events"] = []
		data["events"].push_front(event.duplicate())
		while data["events"].size()>12:
			data["events"].pop_back()
		life["events"].push_front(event)
		while life["events"].size()>80:
			life["events"].pop_back()
	for mix_id in moved:
		if not life["mixes"].has(mix_id):
			continue
		var mix: Dictionary=life["mixes"][mix_id]
		for member in mix["roster"].duplicate():
			if not assigned.has(str(member)): continue
			mix["roster"].erase(member)
			if index.has(member): index[member]["career_life"]["mix"] = ""
		mix["vacant_since"]=day
