extends RefCounted
const MixTerm=preload("res://scripts/mix_commitment.gd")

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
# Permanent identities only: a namesake, replacement generation or renamed
# account must never inherit an offer meant for a particular player.
const BCG_ROLES:={"npc_0043":"AWP","npc_0037":"IGL","npc_900495":"SUPPORT","npc_0297":"RIFLER","npc_0049":"ENTRY"}

# Brand backing follows the organisation through promotion and relegation.
# These are game balance parameters, independent of results and match skill.
static func backing(tag:String)->int:
	if tag in ["VRX","VRS026","BCG"]: return 2
	for team in Data.SCENE_ROSTERS[2].teams:
		if team.tag==tag: return 1
	return 0

# Reputation is distinct from sponsorship. Recent career success can
# put another organisation on equal footing with an established name.
static func prestige(tag:String,titles:Dictionary)->int:
	var established:=tag in ["VRS001","AUR","VRX","NVP","VRS005","VRS006","VRS007","VRS012","VRS013","VRS015"]
	return maxi(2 if established else int(backing(tag)>0),clampi(int(titles.get(tag,0)),0,2))

static func sponsor_daily(b:Dictionary)->int:
	var tier:=int(b.tier)
	var base:=int(SPONSOR[tier])
	match backing(str(b.tag)):
		2: return maxi(4500,base+3000)
		1: return maxi(3600,base+2200)
	return base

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
		growth.erase(Attributes.NpcPages.FIELD)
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

static func _assign_new_club_roles(roster: Array,index: Dictionary,tier: int,tag:String="") -> void:
	var team: Array=[]
	for i in range(mini(5,roster.size())):
		team.append(index[str(roster[i]["id"])])
	var assigned := ClubRoles.assign(team,BCG_ROLES if tag=="BCG" else {})
	for i in range(mini(5,roster.size())):
		var deal: Dictionary=roster[i]
		var id := str(deal["id"])
		if not assigned.has(id) or deal["role"]==assigned[id]: continue
		deal["role"]=assigned[id]
		# Only newly created contracts are priced with the correct role.
		deal["daily"]=salary_quote(index[id],tier,str(deal["role"]),START_CASH[tier])
		deal["buyout"]=int(deal["daily"])*35

static func _init_bcg(b:Dictionary,day:int,legacy:bool)->void:
	if b.has("bcg_recruitment_v1"): return
	var pending:=BCG_ROLES.keys() if legacy else []
	for d in b.roster:
		if d is Dictionary: pending.erase(d.id)
	b["bcg_recruitment_v1"]={"until":day+112,"pending":pending,"reviews":{}}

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
			_init_bcg(current.clubs.BCG,int(c.get("day",1)),true)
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
	var reserved:=MixTerm.protected_ids(c,int(c.get("day",1)))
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
			# Catalog expansion must not fill vacancies or renew other clubs.
			var target_size:=roster.size() if not saved_roster.is_empty() and current.get("startup_schema_v2",false) else maxi(6,previous.size())
			for i in range(target_size):
				if roster.size() >= target_size:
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
				_assign_new_club_roles(roster,index,tier,tag)
				saved["club_role_schema_v1"]=true
			var club_defaults := {"tag": tag, "tier": tier, "cash": START_CASH[tier]+150000*backing(tag), "income": 0, "wages": 0, "operations": 0, "transfer_in": 0, "transfer_out": 0, "prizes": 0, "bonuses": 0, "sponsor": 0, "ledger": []}
			for key in club_defaults:
				if not saved.has(key) or (key == "ledger" and not saved[key] is Array):
					saved[key] = club_defaults[key]
			saved["tier"] = tier
			Staff.assign(saved,tag)
			saved["roster"] = roster
			if tag=="BCG":
				var legacy:=bool(current.get("startup_schema_v2",false))
				_init_bcg(saved,int(c["day"]),legacy)
				if legacy and saved_roster.is_empty():
					for d in roster:
						if not BCG_ROLES.has(d.id): d["bcg_cover"]=true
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
		if not life["clubs"].has(tag):
			life["clubs"][tag]={"tier":Vacancy.DIVISIONS[int(s.clubs[tag].tier)],"maps":0,"wins":0}
			Staff.assign(life["clubs"][tag],tag)
		life["clubs"][tag]["roster"] = ids
		life["clubs"][tag]["offer"] = {}
	for p in index.values():
		var id := str(p["id"])
		var data: Dictionary = p.get("career_life",{})
		if data.is_empty():
			continue
		var old := str(data.get("club",""))
		var next := str(assigned.get(id,""))
		Nicknames.sync_club_category(p,next)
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
		var morale=preload("res://scripts/match_controller_rules.gd")
		if next.is_empty(): morale.milestone(p,"RELEASED",day)
		elif old.is_empty() and not data.get("contract_reward",false):
			data["contract_reward"]=true
			morale.milestone(p,"CONTRACT",day)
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
