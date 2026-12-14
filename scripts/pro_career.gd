extends RefCounted
const QualificationIdentity = preload("res://scripts/identity_qualification.gd")
const AmateurRoster = preload("res://scripts/amateur_roster.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")
const Memories = preload("res://scripts/career_memories.gd")
const Agents = preload("res://scripts/career_agents.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Mail = preload("res://scripts/player_mail.gd")
const Network = preload("res://scripts/career_network.gd")
const Respect = preload("res://scripts/player_respect.gd")

const ProStats = preload("res://scripts/pro_stats.gd")

const DynamicCareer = preload("res://scripts/dynamic_career.gd")

const Accounts = preload("res://scripts/faceit_accounts.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")

const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")

const GameData = preload("res://scripts/game_data.gd")
const Roles = preload("res://scripts/role_system.gd")
const Review = preload("res://scripts/club_scout_review.gd")
const ScoutDesk = preload("res://scripts/club_scout_record.gd")
const Vacancy = preload("res://scripts/club_scout_vacancy.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const TIERS := ["T3", "T2", "T1"]
const MIN_MATCHES := [15, 15, 20]
const MIN_SKILL := [55, 70, 85]
const SALARY := [140, 700, 2100]
const TERM := [56, 84, 112]


# Runtime dependencies prevent a partially compiled script from poisoning contract data.
static func _life_script():
	return load("res://scripts/living_world.gd")

static func _simulator_script():
	return load("res://scripts/match_simulator.gd")

static func _world_script():
	return load("res://scripts/faceit_world.gd")

static func _market_script():
	return load("res://scripts/club_market.gd")


static func fresh() -> Dictionary:
	return ContractData.fresh()


static func state(c: Dictionary) -> Dictionary:
	return ContractData.state(c)

static func profile_link_ready(c: Dictionary) -> bool:
	Accounts.state(c)
	return LinkConnections.own_has_connection(c)


static func team(tag: String, c: Dictionary = {}) -> Dictionary:
	if not c.is_empty():
		_world_script().ensure_world(c)
		_market_script().state(c)
		return _life_script().scene_team(c,tag)
	return GameData.scene_club(tag)

static func status(c: Dictionary) -> String:
	return ContractData.status(c)

static func note(c: Dictionary, message: String,notify: bool=true) -> void:
	var events: Array = state(c)["events"]
	events.push_front("DAY %d  ·  %s" % [int(c["day"]), message])
	while events.size() > 30:
		events.pop_back()
	if notify: Mail.note(c,message)

static func assessment(c: Dictionary, tier: int) -> Dictionary:
	var s := state(c)
	var dev := Attributes.ensure(c)
	var role := Roles.player_data(c)
	# Admission is the same career stage as before. Do not silently use a
	# different account after a primary transfer, or count corrupt rows.
	var samples: Array[float] = []
	if tier==0:
		var recent: Variant=Accounts.value(c,"main","faceit_history",[])
		if recent is Array:
			for i in range(maxi(0,recent.size()-Review.RANKED_WINDOW),recent.size()):
				var row: Variant=recent[i]
				if row is Dictionary and Review._number(row.get("rating")) and float(row["rating"])>=0.0:
					samples.append(float(row["rating"]))
	else:
		for row in s["history"]:
			if not row is Dictionary or not Review._number(row.get("rating")) or float(row["rating"])<0.0: continue
			var played_tier := str(row.get("tier",""))
			if played_tier.is_empty(): played_tier=str(terms(str(row.get("tag",""))).get("tier",""))
			if not bool(row.get("trial", false)) and played_tier==TIERS[tier-1]:
				samples.append(float(row["rating"]))
			if samples.size() >= 20:
				break
	var mean := 1.0
	if not samples.is_empty():
		mean = 0.0
		for value in samples:
			mean += value / float(samples.size())
	var spread := 0.0
	for value in samples:
		spread += absf(value - mean) / float(samples.size())
	var skill := float(c["skill"])
	var elo_target := float(GameData.scene_rosters()[tier]["threshold"])
	var exposure: int = int(Accounts.value(c,"main","matches",0)) if tier == 0 else int(s["appearances"].get(TIERS[tier-1], 0))
	var elo:=int(Accounts.value(c,"main","elo",0))
	var factors := {
		"ELO": clampf(float(elo) / elo_target * 75.0, 0.0, 100.0),
		"FORM": clampf(mean * 65.0, 0.0, 100.0),
		"CONSISTENCY": clampf(float(dev["consistency"]) * 0.5 + (100.0 - spread * 180.0) * 0.5, 0.0, 100.0),
		"ROLE": Roles.skill(role, str(role["preferred_role"])),
		"POTENTIAL": float(dev["potential"]),
		"CHARACTER": float(s["professionalism"]),
		"TOURNAMENTS": minf(100.0, 35.0 + 8.0 * float(s["tournament_maps"]) + 15.0 * float(c.get("tournaments", {}).get("player_titles", 0)) + 12.0 * float(s["amateur"].get("titles", 0))),
		"EXPERIENCE": minf(100.0, float(exposure) / float(MIN_MATCHES[tier]) * 85.0)
	}
	factors["RESPECT"] = Respect.score(c)
	var score := 0.0
	var weights := {"ELO":0.11,"FORM":0.18,"CONSISTENCY":0.10,"ROLE":0.15,"POTENTIAL":0.07,"CHARACTER":0.09,"TOURNAMENTS":0.09,"EXPERIENCE":0.11,"RESPECT":0.10}
	for key in factors:
		score += float(factors[key]) * float(weights[key])
	# Respect can only help an otherwise qualified player; do not make
	# first-team access harder merely because a rookie has no fame yet.
	var minimum: float = [60.0, 67.0, 74.0][tier]
	score = clampf((score-float(factors["RESPECT"])*0.10)/0.90 + float(factors["RESPECT"])*0.085,0.0,100.0)
	# ELO still contributes to the weighted assessment and to the club's
	# comparison of candidates. A seasonal reset is never a veto by itself.
	var required_elo := 0 # Compatibility field for older consumers.
	var required_maps := 8 if tier==0 else (18 if tier==1 else 25)
	var required_skill := float(MIN_SKILL[tier])-10.0 if tier==0 else (65.0 if tier==1 else 80.0)
	var recent_ok := tier==0 or (samples.size()>=8 and mean>=1.0)
	var hard_gates := exposure>=required_maps and skill>=required_skill and recent_ok
	return {"score":score,"minimum":minimum,"factors":factors,"eligible":hard_gates and score>=minimum,"samples":samples.size(),"hard_gates":hard_gates,"required_elo":required_elo,"required_maps":required_maps,"required_skill":required_skill,"recent_rating":mean,"recent_ok":recent_ok,"actual_elo":elo,"actual_maps":exposure,"actual_skill":skill}

static func eligible(c: Dictionary, tier: int) -> bool:
	return bool(assessment(c, tier)["eligible"])

static func stage(c: Dictionary) -> int:
	var s := state(c)
	var highest := int(s["highest_tier"])
	for i in range(TIERS.size()):
		if int(s["appearances"].get(TIERS[i],0)) > 0:
			highest = maxi(highest,i)
	var deal: Dictionary = s["contract"]
	if not deal.is_empty():
		highest = maxi(highest, TIERS.find(deal["tier"]))
	if highest >= 2 and int(s["t1_titles"]) >= 3 and int(s["appearances"]["T1"]) >= 60 and float(s["reputation"]) >= 80.0:
		return 6
	if highest >= 0:
		return highest + 3
	if not s["amateur"].is_empty():
		return 2
	if int(Accounts.primary(c, "matches", 0)) >= 10 and (int(Accounts.primary(c, "elo", 650)) >= 1100 or float(c["skill"]) >= 48.0):
		return 1
	return 0

static func _scout_player(c: Dictionary) -> Dictionary:
	var p:=Roles.player_data(c)
	# An empty inventory or an active alternate is not the main account.
	# Legacy inventory initialization still belongs to Accounts.value.
	p["elo"]=int(Accounts.value(c,"main","elo",0))
	p["history"]=Accounts.value(c,"main","faceit_history",[])
	return p

static func _scout_context(c: Dictionary,after_trial: bool=false,ensure_population: bool=false) -> Dictionary:
	var candidate:=_scout_player(c)
	var w:=Review.window(c,int(c["day"]),true)
	var report:=Review.report(w,candidate)
	# No world scan and no rewriting a real earlier decision with today's
	# date when there is no evidence. Three new trial maps are evidence too.
	if not after_trial and not Review.current(report,int(c["day"])): return {}
	if ensure_population: _world_script().ensure_world(c)
	var market=_market_script()
	var clubs: Dictionary=market.state(c)["clubs"]
	# After declining an invitation, a map on an unrelated role does not
	# re-open the same comparison. Only new evidence for the requested job.
	var proof: Dictionary=report["performances"].get(candidate["preferred_role"],{})
	return {"window":w,"clubs":clubs,"career":c,
		"applicant":candidate,"last":int(proof.get("last",0))}

static func _scout_decision(ctx: Dictionary,tag: String,trial_mean: float=-1.0,role: String="",prior: Dictionary={}) -> Dictionary:
	var club: Dictionary=ctx["clubs"].get(tag,{})
	var tier:=int(club.get("tier",-1))
	if tier<0 or tier>=TIERS.size(): return {}
	var position:=str(ctx["applicant"]["preferred_role"]) if role.is_empty() else role
	if not position in Roles.ROLES: return {}
	var w: Dictionary=ctx["window"]
	var market=_market_script()
	var opening: Dictionary={}
	if trial_mean<0.0:
		opening=Vacancy.position(Vacancy.plan(ctx["career"],club,int(w["day"])),position)
		if opening.is_empty(): return {}
		var watch:=Review.observation(w,ctx["applicant"],tag,opening)
		if not watch.is_empty(): return watch
	elif prior.has("position"):
		opening=Vacancy.snapshot(prior)
		if opening.is_empty(): return {}
	# No roster or free-agent indexing for closed positions and observations.
	# Every live comparison in this pass shares one index and one pool.
	if not ctx.has("profiles"): ctx["profiles"]=market._profile_index(ctx["career"])
	if trial_mean>=0.0 and not prior.has("method"):
		return Review.decision(w,club,ctx["profiles"],ctx["applicant"],{},trial_mean,position)
	if not ctx.has("pool"): ctx["pool"]=market.free_agents(ctx["career"],false)
	var rival: Dictionary=market._find_candidate(ctx["pool"],position,tier,0.0,ctx["career"],w,tag,0,opening)
	return Review.decision(w,club,ctx["profiles"],ctx["applicant"],rival,trial_mean,position,opening)

static func scout(c: Dictionary) -> void:
	if Injuries.blocked(c,int(c.get("day",1))): return
	var s := state(c)
	if s["invitations"].size()+s["offers"].size()>=3:
		return
	var day := int(c["day"])
	var qualification: Dictionary = c.get("faceit_social", {}).get("qualification", {})
	var fast_track: bool = QualificationIdentity.until(c,"you",day,qualification)>0
	if day < int(s["next_scout"]) and not fast_track:
		return
	var current: Dictionary = s["contract"]
	var current_tier: int = -1 if current.is_empty() else TIERS.find(GameData.current_tier(c,str(current["tag"]),str(current["tier"])))
	var ctx: Dictionary={}
	var market=_market_script()
	if int(s.get("last_scout_pass_v1",-1))==day and day<int(s["next_scout"]): return
	for i in range(2, -1, -1):
		if i < current_tier and not (i == current_tier - 1 and (DynamicCareer.transfer_approved(c) or int(s["bench_since"]) > 0)):
			continue
		var exposure: int = int(Accounts.value(c,"main","matches",0)) if i == 0 else int(s["appearances"].get(TIERS[i - 1], 0))
		if exposure < (8 if i == 0 else 10): continue
		var admission:=assessment(c,i)
		if not bool(admission["eligible"]): continue
		var count_before: int = s["invitations"].size() + s["offers"].size()
		if ctx.is_empty():
			ctx=_scout_context(c,false,true)
			s["last_scout_pass_v1"]=day
			if ctx.is_empty():
				s["next_scout"]=day+7
				return
		var shortlist: Dictionary={}
		var teams: Array=[]
		# Prefer a real need over the old day-based club rotation. Consult the
		# career's current tier rather than rebuilding the static roster list.
		for club_tag in ctx["clubs"]:
			var tag:=str(club_tag)
			if int(ctx["clubs"][tag].get("tier",-1))!=i: continue
			if not Review.Staff.STAFF.has(tag) or not ScoutDesk.can_review(s,tag,day,int(ctx["last"])): continue
			var fit:=_scout_decision(ctx,tag)
			if fit.is_empty(): continue
			fit["source"]="T3_SCOUT" if i==0 else "CLUB_SCOUT"
			Review.remember(s,tag,fit,ctx["window"])
			if not bool(fit.get("approved",false)): continue
			shortlist[tag]=fit
			teams.append(tag)
		teams.sort_custom(func(a,b):
			var x:=float(shortlist[a]["need"])
			var y:=float(shortlist[b]["need"])
			return x>y if x!=y else str(a)<str(b))
		for club_tag in teams:
			var tag:=str(club_tag)
			if not market.affordable(c,tag,int(terms(tag,c)["daily"]),DynamicCareer.transfer_fee(c)):
				ScoutDesk.mark(s,tag,"BUDGET",day)
				continue
			var fit: Dictionary=shortlist[tag]
			var source:=str(fit["source"])
			if bool(fit["direct"]) and (current_tier >= 0 or (i>0 and Respect.score(c)>=65.0)) and float(admission["score"]) >= 70.0:
				var offer:=_offer(c,tag,str(fit["role"]))
				if not market.affordable(c,tag,int(offer["daily"]),DynamicCareer.transfer_fee(c),int(offer.get("win_bonus",0))):
					ScoutDesk.mark(s,tag,"BUDGET",day)
					continue
				offer["scout_fit"]=fit.duplicate()
				ScoutDesk.mark(s,tag,"OFFER",day)
				offer["source"]=source
				s["offers"].append(offer)
				note(c, "Direct contract offer from %s." % tag)
			else:
				var invitation: Dictionary={"tag":tag,"expires":day+10,"source":source,"scout_fit":fit.duplicate()}
				s["invitations"].append(invitation)
				ScoutDesk.mark(s,tag,"INVITE",day)
				note(c, "Trial invitation from %s." % tag)
			if s["invitations"].size() + s["offers"].size() >= 3:
				break
		if s["invitations"].size()+s["offers"].size()==count_before: continue
		Mail.sync(c)
		s["next_scout"] = day + maxi(6,14-roundi(Respect.score(c)/12.5))
		if fast_track: QualificationIdentity.consume(c,"you",qualification)
		return
	if not ctx.is_empty(): s["next_scout"]=day+7

# A genuine club teammate can get a qualified or nearly qualified player a
# three-map trial. Financial and competitive requirements remain intact.
static func recommended_trial(c: Dictionary,sponsor: String) -> bool:
	if Accounts.active_id(c)!="main" or not Accounts.signed_in(c) or not Network.sponsor_ready(c,Rules.social(c),sponsor):
		return false
	var s := state(c)
	var day := int(c["day"])
	if not s["trial"].is_empty() or not s["loan"].is_empty() or s["invitations"].size()+s["offers"].size()>=3:
		return false
	var person := Accounts.owner(c,sponsor)
	var tag := str(person.get("career_life",{}).get("club",""))
	if tag.is_empty() or tag==str(s["contract"].get("tag","")) or day<int(Network.state(c)["club_until"].get(tag,0)):
		return false
	var club: Dictionary = _market_script().state(c)["clubs"].get(tag,{})
	if club.is_empty():
		return false
	var tier := int(club.get("tier",-1))
	if tier<0 or tier>=TIERS.size():
		return false
	var on_roster := false
	for deal in club.get("roster",[]):
		if deal is Dictionary and str(deal.get("id",""))==sponsor:
			on_roster = true
			break
	if not on_roster:
		return false
	var current_tier := TIERS.find(GameData.current_tier(c,str(s["contract"].get("tag","")),str(s["contract"].get("tier",""))))
	if current_tier>=0 and tier<current_tier:
		return false
	for item in s["invitations"]+s["offers"]:
		if str(item.get("tag",""))==tag:
			return false
	var report := assessment(c,tier)
	var exposure := int(Accounts.value(c,"main","matches",0)) if tier==0 else int(s["appearances"].get(TIERS[tier-1],0))
	if (tier>0 and not bool(report["hard_gates"])) or not Network.referral_ready(report,exposure,float(c["skill"]),tier,float(s["professionalism"])):
		return false
	if not _market_script().affordable(c,tag,int(terms(tag,c)["daily"]),DynamicCareer.transfer_fee(c)):
		return false
	if not ScoutDesk.can_review(s,tag,day,day): return false
	var ctx:=_scout_context(c)
	if ctx.is_empty() or not ScoutDesk.can_review(s,tag,day,int(ctx["last"])): return false
	var fit:=_scout_decision(ctx,tag)
	if fit.is_empty(): return false
	fit["source"]="NETWORK"
	Review.remember(s,tag,fit,ctx["window"])
	if not bool(fit.get("approved",false)): return false
	ScoutDesk.mark(s,tag,"INVITE",day)
	s["invitations"].append({"tag":tag,"expires":day+10,"recommended_by":sponsor,"recommended_name":str(person["name"]),"source":"NETWORK","scout_fit":fit})
	# Preserve the regular club workflow and its existing contract test.
	note(c,"Trial invitation from %s."%tag)
	Mail.sync(c)
	return true

static func _offer(c: Dictionary, tag: String,position: String="") -> Dictionary:
	var deal := terms(tag,c)
	var s := state(c)
	var tier := TIERS.find(deal["tier"])
	var market = _market_script()
	var club: Dictionary = market.club(c,tag)
	var role := position if position in Roles.ROLES else str(c.get("preferred_role","ENTRY"))
	if position in Roles.ROLES: deal["role"]=position
	var maps := int(s.get("matches",0))
	var rating := float(s.get("rating_sum",0.0))/float(maxi(1,maps)) if maps>0 else 1.0
	deal["daily"] = market.salary_quote(c,tier,role,int(club.get("cash",0)),rating,maps)
	deal["buyout"] = int(deal["daily"])*35
	deal["win_bonus"] = maxi(1, roundi(float(deal["daily"]) * 0.75))
	deal["cap"] = roundi(float(deal["daily"]) * 1.15)
	deal["expires"] = int(c["day"]) + 10
	deal["rounds"] = 0
	Agents.baseline(deal)
	return deal

static func offers(c: Dictionary) -> Array:
	var s:=state(c)
	_issue_trial_offer(c,s)
	return s["offers"]

static func _issue_trial_offer(c: Dictionary,s: Dictionary,quoted: Dictionary={}) -> void:
	var trial: Dictionary=s["trial"]
	if not bool(trial.get("offer",false)): return
	for pending in s["offers"]:
		if pending.get("tag")==trial.get("tag"): return
	# A reviewed quote is the very quote checked for affordability. Legacy
	# pending trials with no quote retain the existing deferred materialization.
	var opening:=Vacancy.snapshot(ScoutDesk._dict(trial.get("scout_fit")))
	var role:=str(opening.get("role",""))
	var item:=quoted if not quoted.is_empty() else _offer(c,str(trial["tag"]),role)
	item["expires"]=trial["expires"]
	for key in ["recommended_by","recommended_name","source","scout_fit"]:
		if trial.has(key): item[key]=trial[key]
	s["offers"].append(item)
	Mail.sync(c)

static func negotiate(c: Dictionary, tag: String, salary_percent: int, bonus_percent: int) -> bool:
	for item in offers(c):
		if str(item.get("tag",""))==tag:
			return negotiate_terms(c,tag,roundi(float(item["daily"])*clampf(float(salary_percent)/100.0,1.0,1.4)),roundi(float(item.get("win_bonus",0))*clampf(float(bonus_percent)/100.0,1.0,1.5)),int(item["duration"]),int(item.get("buyout",0)),int(item["expires"]))
	return false

static func negotiate_terms(c: Dictionary,tag: String,daily: int,bonus: int,duration: int,buyout: int,expires: int) -> bool:
	for item in offers(c):
		if str(item.get("tag",""))!=tag or int(item.get("expires",0))!=expires or int(c["day"])>=expires or int(item.get("rounds",0))>=3: continue
		var fit:=ScoutDesk._dict(item.get("scout_fit"))
		if fit.has("position") and not Vacancy.changed(c,tag,fit).is_empty():
			_reconcile_positions(c,state(c),int(c["day"]))
			return false
		var b := Agents.baseline(item)
		if daily==int(item["daily"]) and bonus==int(item.get("win_bonus",0)) and duration==int(item["duration"]) and buyout==int(item.get("buyout",0)): return false
		item["rounds"] = int(item.get("rounds",0))+1
		var accepted := Agents.acceptable(c,b,daily,bonus,duration,buyout) and bool(_market_script().affordable(c,tag,daily,DynamicCareer.transfer_fee(c),bonus))
		item["negotiation_result"] = "ACCEPTED" if accepted else "REJECTED"
		if accepted:
			item["daily"] = daily
			item["win_bonus"] = bonus
			item["duration"] = duration
			item["buyout"] = buyout
			Agents.credit(c,item)
		note(c,"%s accepted your counteroffer." % tag if accepted else "%s rejected your counteroffer. Original terms remain." % tag)
		Mail.sync(c)
		return accepted
	return false

static func hire_agent(c: Dictionary,id: String) -> bool:
	if not Agents.hire(c,id): return false
	note(c,"Agent hired: "+str(Agents.active(c)["name"]))
	return true

static func dismiss_agent(c: Dictionary) -> bool:
	if not Agents.dismiss(c): return false
	note(c,"Agent dismissed. Agreed contract fees remain unchanged.")
	return true

static func self_buyout(c: Dictionary,tag: String,expected_end: int,expected_fee: int) -> bool:
	if _official_pending(c): return false
	var s := state(c)
	var deal: Dictionary = s["contract"]
	if deal.is_empty() or str(deal.get("tag",""))!=tag or not s["loan"].is_empty() or int(c["day"])>=int(deal["end"]) or int(deal["end"])!=expected_end: return false
	var fee := maxi(0,int(deal.get("buyout",0)))
	if fee!=expected_fee or int(s["balance"])<fee: return false
	s["balance"] = int(s["balance"])-fee
	_market_script().post(c,tag,"transfer_in",fee)
	release(c,"Player paid release clause")
	return true

static func coach_talk(c: Dictionary, constructive: bool) -> bool:
	var s := state(c)
	if s["contract"].is_empty() or int(s["last_coach_day"]) == int(c["day"]):
		return false
	s["last_coach_day"] = int(c["day"])
	s["coach_relation"] = clampi(int(s["coach_relation"]) + (7 if constructive else -15),0,100)
	s["professionalism"] = clampf(float(s["professionalism"]) + (2.0 if constructive else -8.0),0.0,100.0)
	s["confidence"] = clampi(int(s["confidence"]) + (5 if constructive else -12),0,100)
	if int(s["confidence"]) <= 25 and int(s["bench_since"]) == 0:
		s["bench_since"] = int(c["day"])
		DynamicCareer.event(c, "BENCHED", str(s["contract"]["tag"]))
	note(c, "Constructive coach meeting." if constructive else "Public disagreement with coach.")
	return true

static func loan_options(c: Dictionary) -> Array:
	if _official_pending(c): return []
	var s := state(c)
	var deal: Dictionary = s["contract"]
	if deal.is_empty() or not s["loan"].is_empty() or int(s["bench_since"]) == 0 or int(c["day"])-int(s["last_loan_day"]) < 28 or int(deal["end"])-int(c["day"]) < 14:
		return []
	var tier := maxi(0, TIERS.find(deal["tier"])-1)
	var tags: Array = []
	for club in GameData.scene_rosters(c)[tier]["teams"]:
		if club["tag"] != deal["tag"] and _market_script().affordable(c,str(club["tag"]),maxi(int(deal["daily"]),int(terms(str(club["tag"]),c)["daily"]))):
			tags.append(club["tag"])
	return tags

static func loan(c: Dictionary, tag: String) -> bool:
	if not profile_link_ready(c): return false
	if not tag in loan_options(c):
		return false
	var s := state(c)
	var parent: Dictionary = s["contract"].duplicate(true)
	var deal := terms(tag,c)
	deal["start"] = int(c["day"])
	deal["end"] = mini(int(parent["end"]),int(c["day"])+28)
	deal["daily"] = maxi(int(parent["daily"]),int(deal["daily"]))
	for key in ["agent_name","agent_fee","agent_fee_remainder"]:
		if parent.has(key): deal[key] = parent[key]
	s["loan"] = {"parent":parent,"end":deal["end"]}
	s["last_loan_day"] = int(c["day"])
	s["contract"] = deal
	s["paid_through"] = int(c["day"])
	s["confidence"] = 60
	s["bench_since"] = 0
	DynamicCareer.withdraw_request(c)
	DynamicCareer.event(c, "LOAN STARTED", tag)
	note(c, "Loan to %s until day %d." % [tag,deal["end"]])
	return true

static func create_amateur(c: Dictionary, title: String) -> bool:
	if not AmateurRoster.found(c,title): return false
	note(c,"Founded amateur team " + title.strip_edges())
	return true

static func amateur_match(c: Dictionary, seed_value: int = -1, clocked: bool=false) -> bool:
	if Injuries.blocked(c,int(c.get("day",1))) or not AmateurRoster.match_reason(c).is_empty(): return false
	var s := state(c)
	var a: Dictionary = s["amateur"]
	if a.is_empty() or bool(a.get("recruitment_v1",false)) or not s["contract"].is_empty() or int(c["day"]) < int(a["next_day"]):
		return false
	var activity=load("res://scripts/npc_activity.gd")
	var minute:=int(c.get("calendar",{}).get("minute",720))
	var live: Array=_world_script().live_ids(c) if clocked else []
	var ours: Array = [_world_script().player_profile(c)]
	for id in a["roster"]:
		var profile: Dictionary = _world_script().profile(c,str(id))
		if profile.is_empty() or profile.has("retired_day") or Injuries.blocked(profile,int(c["day"])):
			return false
		if clocked and activity.fixture_unavailable(c,profile,int(c["day"]),minute,live,true): return false
		ours.append(profile)
	var theirs: Array = []
	var picked: Dictionary = _world_script().make_lobby(c, [], "MIRAGE", seed_value)
	for profile in picked.get("theirs",[]):
		var duplicate := false
		for own in ours:
			if Accounts.owner_id(str(own["id"])) == Accounts.owner_id(str(profile["id"])):
				duplicate = true
		if not duplicate and (not clocked or not activity.fixture_unavailable(c,profile,int(c["day"]),minute,live,true)):
			theirs.append(profile)
	if theirs.size() != 5:
		for profile in _world_script().ladder(c):
			var used := false
			for own in ours + theirs:
				if Accounts.owner_id(str(own["id"])) == Accounts.owner_id(str(profile["id"])):
					used = true
			if not used and not Injuries.blocked(profile,int(c["day"])) and (not clocked or not activity.fixture_unavailable(c,profile,int(c["day"]),minute,live,true)):
				theirs.append(profile)
			if theirs.size() == 5:
				break
	if theirs.size() != 5:
		return false
	var lobby := {"ours":ours,"theirs":theirs,"our_avg":average(ours),"enemy_avg":average(theirs)}
	lobby["chemistry_official"]=true
	var result: Dictionary = _simulator_script().new().simulate_match(c,"MIRAGE",seed_value,lobby)
	if clocked:
		var duration: int=activity.LifeTime.map_minutes(result["rounds"].size())
		activity.reserve_roster(c,result["scoreboard"],int(c["day"]),minute,duration,"TEAM MATCH DAY",false)
		s["last_manual_duration"]=duration
	Chemistry.record(c,result)
	Memories.match_result(c,result,"AMATEUR")
	Attributes.practice(c, str(result["map"]), str(result["scoreboard"][0]["role"]), float(result["player_rating"]), false, "AMATEUR", result["rounds"].size())
	_credit_npc_participants(c,result,"AMATEUR")
	Roles.experience(Roles.player_data(c), str(result["scoreboard"][0]["role"]), 0.35)
	Form.update(c,"MATCH",int(c["day"]),float(result["player_rating"]),bool(result["won"]),result["rounds"].size())
	a["matches"] = int(a["matches"])+1
	a["next_day"] = int(c["day"])+1
	s["tournament_maps"] = int(s["tournament_maps"])+1
	s["reputation"] = minf(100.0,float(s["reputation"])+1.0)
	if bool(result["won"]):
		a["wins"] = int(a["wins"])+1
		a["cup_round"] = int(a["cup_round"])+1
		if int(a["cup_round"]) == 3:
			a["titles"] = int(a["titles"])+1
			a["cup_round"] = 0
			var before_income := Memories.income(c)
			s["balance"] = int(s["balance"])+150
			var museum := Memories.museum(c)
			museum["amateur_income"] = int(museum.get("amateur_income",0))+150
			Memories.unlock(c,"FIRST_TROPHY",int(c["day"]),str(a.get("name",a.get("title","Amateur Cup")))+" · Amateur Cup")
			Memories.income_changed(c,before_income)
			note(c,"Amateur cup champion — $150 personal prize.")
	else:
		a["cup_round"] = 0
	note(c,"Amateur cup map %d:%d." % [result["our_score"],result["enemy_score"]])
	return true

# Called exactly at day rollover, including legacy direct match advancement.
static func injury_day(c: Dictionary) -> void:
	Form.ensure(c)
	var day := int(c.get("day",1))
	var result := Injuries.daily(c,day,Injuries.seed_for(c))
	if result.is_empty(): return
	var e: Dictionary = result["episode"]
	var kind := str(result["event"])
	if kind == "INJURY" and int(e["severity"]) == 3:
		var s := state(c)
		if not s["contract"].is_empty():
			s["confidence"] = maxi(0,int(s["confidence"])-8)
	Mail.send(c,"medical:%d:%s" % [int(e["start"]),kind],"INFO","Медицинский центр","MEDICAL_"+kind,"","",0,day,e)

static func tick(c: Dictionary, recovery: int = 0) -> void:
	DynamicCareer.tick(c)
	var s := state(c)
	var day := int(c["day"])
	_world_script().ensure_world(c)
	_market_script().advance(c)
	AmateurRoster.reconcile(c)
	Mail.week_closed(c,day)
	var contract: Dictionary = s["contract"]
	if contract.is_empty() and day%7==0: Mail.salary(c,"",0,day)
	if not contract.is_empty():
		var until := mini(day, int(contract["end"]))
		var elapsed := maxi(0, until - maxi(int(s["paid_through"]),int(contract.get("start",day))))
		var gross := elapsed * int(contract["daily"])
		var amount := Agents.net(c,contract,gross)
		var before_income := Memories.income(c)
		s["balance"] = int(s["balance"]) + amount
		s["earned"] = int(s["earned"]) + gross
		Memories.income_changed(c,before_income)
		_market_script().post(c,str(contract["tag"]),"wages",-gross)
		s["paid_through"] = maxi(int(s["paid_through"]), until)
		Mail.salary(c,str(contract["tag"]),amount,day,day>=int(contract["end"]))
		var official_pending: bool=c.get("tournaments",{}).get("pending_people",{}).has("you")
		if day >= int(contract["end"]) and not official_pending:
			if not s["loan"].is_empty():
				var parent: Dictionary = s["loan"]["parent"]
				if contract.has("agent_fee_remainder"): parent["agent_fee_remainder"] = contract["agent_fee_remainder"]
				s["loan"] = {}
				s["contract"] = parent
				s["paid_through"] = day
				s["confidence"] = 55
				s["bench_since"] = 0
				DynamicCareer.event(c, "LOAN ENDED", str(parent["tag"]))
				note(c,"Loan ended; returned to " + str(parent["tag"]))
				if day >= int(parent["end"]):
					release(c,"Parent contract expired")
			else:
				release(c, "Contract expired")
		elif int(s["bench_since"]) > 0 and not official_pending and not Injuries.blocked(c,day):
			s["confidence"] = mini(100, int(s["confidence"]) + recovery)
			var contest: Dictionary = _market_script().competition(c,str(contract["tag"]))
			if int(s["confidence"]) >= 55 and float(contest["score"]) >= float(contest["best"])-4.0:
				s["bench_since"] = 0
				DynamicCareer.event(c, "STARTING SPOT REGAINED", str(contract["tag"]))
				note(c, "Coach restored your starting spot.")
			elif day - int(s["bench_since"]) >= 14:
				release(c, "Released after unsuccessful bench period")
	_update_selection(c)
	var available: Array = s["offers"]
	for i in range(available.size()-1,-1,-1):
		if day >= int(available[i]["expires"]):
			ScoutDesk.mark(s,str(available[i]["tag"]),"EXPIRED",int(available[i]["expires"]))
			available.remove_at(i)
	var invitations: Array = s["invitations"]
	for i in range(invitations.size() - 1, -1, -1):
		if day >= int(invitations[i]["expires"]):
			ScoutDesk.mark(s,str(invitations[i]["tag"]),"EXPIRED",int(invitations[i]["expires"]))
			invitations.remove_at(i)
	var trial: Dictionary = s["trial"]
	if not trial.is_empty() and day >= int(trial["expires"]):
		ScoutDesk.mark(s,str(trial["tag"]),"EXPIRED",int(trial["expires"]))
		note(c, "Trial / offer expired: %s." % trial["tag"])
		s["trial"] = {}
	_reconcile_positions(c,s,day)
	Network.tick(c,func(sponsor: String) -> bool: return recommended_trial(c,sponsor))
	scout(c)
	Mail.sync(c)

static func _update_selection(c: Dictionary) -> void:
	if Injuries.blocked(c,int(c.get("day",1))): return
	var s := state(c)
	var deal: Dictionary = s["contract"]
	if deal.is_empty():
		return
	_world_script().ensure_world(c)
	var contest: Dictionary = _market_script().competition(c,str(deal["tag"]))
	var gap := float(contest["best"])-float(contest["score"])
	var grace := int(c["day"])-int(deal.get("start",0)) < 3
	if int(s["bench_since"]) == 0 and (int(s["confidence"]) <= 25 or (not grace and (gap > 12.0 or (int(s["confidence"]) < 65 and gap > 6.0)))):
		s["bench_since"] = int(c["day"])
		var rivals: Array = contest["rivals"]
		DynamicCareer.event(c, "BENCHED", str(deal["tag"]))
		note(c,"Lost %s starting spot to %s." % [contest["role"],str(rivals[0]["name"]) if not rivals.is_empty() else "the reserve"])
	elif int(s["bench_since"]) > 0 and int(s["confidence"]) >= 55 and float(contest["score"]) >= float(contest["best"])-2.0:
		s["bench_since"] = 0
		DynamicCareer.event(c, "STARTING SPOT REGAINED", str(deal["tag"]))
		note(c,"Won back the starting spot in " + str(contest["role"]))


static func release(c: Dictionary, reason: String) -> void:
	var s := state(c)
	if s["contract"].is_empty():
		return
	DynamicCareer.released(c, str(s["contract"]["tag"]), reason)
	note(c, "%s — %s." % [reason, s["contract"]["tag"]])
	s["contract"] = {}
	s["loan"] = {}
	s["confidence"] = 60
	s["bench_since"] = 0
	s["next_scout"] = maxi(int(s["next_scout"]), int(c["day"]) + 3)

# Never reserve an opening for a letter. If another signing happened in
# the same week, close only that exact opportunity against the live club.
# This is not a refusal by the player and must not set a refusal timer.
static func _reconcile_positions(c: Dictionary,s: Dictionary,day: int) -> void:
	for key in ["invitations","offers"]:
		var list: Array=s[key]
		var kind:="TRIAL" if key=="invitations" else "OFFER"
		for i in range(list.size()-1,-1,-1):
			var item: Variant=list[i]
			if not item is Dictionary or not item.get("scout_fit") is Dictionary: continue
			var fit: Dictionary=item["scout_fit"]
			if not fit.has("position") or ScoutDesk._day(item.get("expires"))<=day: continue
			var tag:=str(item.get("tag",""))
			var reason:=Vacancy.changed(c,tag,fit)
			if reason.is_empty(): continue
			ScoutDesk.close(s,tag,reason,day)
			Mail.resolve(c,kind,tag,int(item["expires"]),"CLOSED")
			list.remove_at(i)
			if key=="offers" and bool(s["trial"].get("offer",false)) and s["trial"].get("tag")==tag:
				s["trial"]={}
			note(c,"%s: %s"%[GameData.club_display_name(tag),reason],false)

static func _position_ready(c: Dictionary,s: Dictionary,entry: Dictionary) -> bool:
	var fit:=ScoutDesk._dict(entry.get("scout_fit"))
	if not fit.has("position"): return true
	var tag:=str(entry.get("tag",""))
	if not Vacancy.changed(c,tag,fit).is_empty():
		_reconcile_positions(c,s,int(c["day"]))
		return false
	var warning:=Vacancy.role_warning(c,fit)
	if not warning.is_empty():
		note(c,"%s: %s"%[GameData.club_display_name(tag),warning],false)
		return false
	return true

static func start_trial(c: Dictionary, tag: String) -> bool:
	var s := state(c)
	if not s["trial"].is_empty():
		return false
	for invitation in s["invitations"]:
		if str(invitation["tag"]) == tag and int(c["day"]) < int(invitation["expires"]):
			if not _position_ready(c,s,invitation): return false
			s["trial"] = {"tag": tag, "games": 0, "wins": 0, "rating_sum": 0.0, "expires": int(c["day"]) + 10, "offer": false}
			for key in ["recommended_by","recommended_name","source","scout_fit"]:
				if invitation.has(key):
					s["trial"][key] = invitation[key]
			ScoutDesk.mark(s,tag,"TRIAL",int(c["day"]))
			Mail.resolve(c,"TRIAL",tag,int(invitation["expires"]),"ACCEPTED")
			s["invitations"].erase(invitation)
			# Keep the timeline entry, but send only the actionable calendar notice.
			Mail.sync(c)
			note(c, "Started a three-map trial at %s." % tag,false)
			Mail.trial_opened(c,s["trial"])
			return true
	return false

static func decline_one(c: Dictionary,kind: String,tag: String,expires: int) -> bool:
	var s := state(c)
	if kind not in ["TRIAL","OFFER"] or expires<=int(c["day"]): return false
	var list: Array = s["invitations"] if kind=="TRIAL" else offers(c)
	for i in range(list.size()):
		var entry: Dictionary=list[i]
		if str(entry.get("tag",""))!=tag or int(entry.get("expires",0))!=expires: continue
		var fit:=ScoutDesk._dict(entry.get("scout_fit"))
		if fit.has("position") and not Vacancy.changed(c,tag,fit).is_empty():
			_reconcile_positions(c,s,int(c["day"]))
			return false
		ScoutDesk.mark(s,tag,"DECLINED",int(c["day"]))
		Mail.resolve(c,kind,tag,expires,"DECLINED")
		list.remove_at(i)
		if kind=="OFFER" and bool(s["trial"].get("offer",false)) and str(s["trial"].get("tag",""))==tag:
			s["trial"]={}
		note(c,"Declined offer from %s."%tag)
		s["next_scout"]=maxi(int(s["next_scout"]),int(c["day"])+7)
		return true
	return false

static func decline(c: Dictionary) -> void:
	var s := state(c)
	if not s["offers"].is_empty() or not s["invitations"].is_empty():
		_reconcile_positions(c,s,int(c["day"]))
		if s["offers"].is_empty() and s["invitations"].is_empty() and s["trial"].is_empty(): return
	ScoutDesk.dismiss_all(s,int(c["day"]))
	s["trial"] = {}
	s["invitations"] = []
	s["offers"] = []
	s["next_scout"] = maxi(int(s["next_scout"]), int(c["day"]) + 7)
	note(c, "Declined current opportunities.")

# No career means historical fallback for old match rows without a tier.
static func terms(tag: String,c: Dictionary={}) -> Dictionary:
	return ContractData._terms(tag,c)

@warning_ignore("shadowed_global_identifier")
static func sign(c: Dictionary, tag: String = "") -> bool:
	if _official_pending(c): return false
	var s := state(c)
	if not s["loan"].is_empty():
		return false
	if tag.is_empty():
		tag = str(s["trial"].get("tag",""))
	var deal: Dictionary = {}
	for offer in offers(c):
		if offer["tag"] == tag and int(c["day"]) < int(offer["expires"]):
			deal = offer.duplicate(true)
			break
	if deal.is_empty():
		return false
	if not profile_link_ready(c):
		note(c,"Перед подписанием профессионального контракта зарегистрируй LINK и привяжи к нему хотя бы один аккаунт FACEIT.")
		return false
	var previous: Dictionary = s["contract"]
	# A current-club offer must not create a transfer to the same club or
	# charge a fictitious buyout. Extensions use the existing renewal path.
	if not previous.is_empty() and str(previous.get("tag",""))==tag: return false
	_world_script().ensure_world(c)
	if not _position_ready(c,s,deal): return false
	if not _market_script().affordable(c,tag,int(deal["daily"]),DynamicCareer.transfer_fee(c),int(deal.get("win_bonus",0))):
		note(c,"Transfer blocked: club cannot afford the contract.")
		return false
	if not previous.is_empty():
		var fee := DynamicCareer.transfer_fee(c)
		_market_script().transfer(c,str(previous["tag"]),tag,fee)
		s["transfer_fees"] = int(s["transfer_fees"])+fee
		s["transfer_history"].push_front({"from":previous["tag"],"to":deal["tag"],"fee":fee,"day":c["day"]})
		if s["transfer_history"].size()>30:
			s["transfer_history"].pop_back()
		note(c, "Transfer %s → %s; acquiring club pays $%d." % [previous["tag"], deal["tag"], fee])
	else:
		note(c, "Signed first-team contract with %s." % deal["tag"])
	deal["start"] = int(c["day"])
	deal["end"] = int(c["day"]) + int(deal["duration"])
	Agents.lock_contract(c,deal)
	s["contract"] = deal
	ScoutDesk.dismiss_all(s,int(c["day"]),tag)
	ScoutDesk.mark(s,tag,"SIGNED",int(c["day"]))
	Mail.resolve(c,"OFFER",tag,int(deal.get("expires",0)),"ACCEPTED")
	AmateurRoster.reconcile(c)
	Memories.unlock(c,"FIRST_CONTRACT",int(c["day"]),str(deal["tag"]))
	s["highest_tier"] = maxi(int(s["highest_tier"]), TIERS.find(deal["tier"]))
	s["trial"] = {}
	s["invitations"] = []
	s["offers"] = []
	s["paid_through"] = int(c["day"])
	s["confidence"] = 60
	s["bench_since"] = 0
	s["coach_relation"] = 65
	s["next_scout"] = int(c["day"]) + 14
	DynamicCareer.signed(c, tag, str(previous.get("tag", "")))
	return true

static func renew(c: Dictionary) -> bool:
	var s := state(c)
	var deal: Dictionary = s["contract"]
	if deal.is_empty() or not s["loan"].is_empty() or int(s["confidence"]) < 55 or int(deal["end"]) - int(c["day"]) > 14 or int(c["day"]) >= int(deal["end"]):
		return false
	if not profile_link_ready(c):
		note(c,"Для продления профессионального контракта нужна привязка FACEIT к LINK.")
		return false
	if not _market_script().affordable(c,str(deal["tag"]),0,0,int(deal.get("win_bonus",0))):
		note(c,"Club cannot fund a contract extension.")
		return false
	deal["end"] = int(deal["end"]) + int(deal["duration"])
	note(c, "Contract extended with %s." % deal["tag"])
	return true

static func lineup(c: Dictionary, t: Dictionary, player: bool) -> Array:
	_world_script().ensure_world(c)
	return _market_script().lineup(c,str(t["tag"]),player)


static func average(players: Array) -> float:
	var total := 0.0
	for p in players:
		total += float(p["elo"])
	return total / maxf(1.0, float(players.size()))

const ProGame = preload("res://scripts/pro_game_skill.gd")

static func prepare_live(c: Dictionary,trial_match: bool,seed_value: int=-1,clocked: bool=false) -> Dictionary:
	if Injuries.blocked(c,int(c.get("day",1))): return {}
	var s := state(c)
	var deal: Dictionary = s["trial"] if trial_match else s["contract"]
	if deal.is_empty(): return {}
	if trial_match:
		if bool(deal.get("offer",false)) or int(c["day"])>=int(deal["expires"]): return {}
	elif not profile_link_ready(c) or int(s["bench_since"])>0 or int(c["day"])>=int(deal["end"]):
		return {}
	var ours := team(str(deal["tag"]),c)
	if ours.is_empty(): return {}
	var tier := TIERS.find(ours["tier"])
	var rivals: Array = GameData.scene_rosters(c)[tier]["teams"]
	var rival_tag := ""
	for offset in range(rivals.size()):
		var candidate: String = rivals[(int(c["day"])+offset)%rivals.size()]["tag"]
		if candidate!=ours["tag"]:
			rival_tag=candidate
			break
	var theirs := team(rival_tag,c)
	if theirs.is_empty(): return {}
	var activity=load("res://scripts/npc_activity.gd")
	var minute:=int(c.get("calendar",{}).get("minute",720))
	var live: Array=_world_script().live_ids(c) if clocked else []
	var unavailable:=func(p: Dictionary)->bool: return activity.fixture_unavailable(c,p,int(c["day"]),minute,live,true)
	var own_players: Array=_market_script().lineup(c,str(ours["tag"]),true,unavailable) if clocked else lineup(c,ours,true)
	var selected: Array=own_players.map(func(person): return str(person.get("id","")))
	var enemy_unavailable:=func(person: Dictionary)->bool: return str(person.get("id","")) in selected or unavailable.call(person)
	var enemy_players: Array=_market_script().lineup(c,str(theirs["tag"]),false,enemy_unavailable) if clocked else lineup(c,theirs,false)
	if own_players.size()!=5 or enemy_players.size()!=5: return {}
	var participants: Dictionary={}
	var participant_ids: Array=[]
	for member in own_players+enemy_players:
		var identity:=str(member.get("id",""))
		if identity.is_empty() or participants.has(identity): return {}
		participants[identity]=true
		participant_ids.append(identity)
	var lobby := {"ours":own_players,"theirs":enemy_players,"our_avg":average(own_players),"enemy_avg":average(enemy_players),"pro_tier":str(ours["tier"]),"pro_trial":trial_match}
	var maps := ["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"]
	var map_name: String=maps[int(c["day"])%maps.size()]
	_market_script().prepare_lobby(lobby,map_name)
	var simulator=_simulator_script().new()
	var started_result: Dictionary=simulator.start_match(c,map_name,seed_value,lobby)
	started_result["team_meta"]={
		"0":{"tag":str(ours["tag"]),"name":str(ours["name"])},
		"1":{"tag":str(theirs["tag"]),"name":str(theirs["name"])}
	}
	return {
		"simulator":simulator,
		"trial_match":trial_match,
		"tag":str(ours["tag"]),
		"opponent":str(theirs["name"]),
		"tier":str(ours["tier"]),
		"map":map_name,
		"day":int(c["day"]),
		"minute":minute,
		"clocked":clocked,
		"seed":seed_value,
		"ours":ours,
		"theirs":theirs,
		"own_players":own_players,
		"enemy_players":enemy_players,
		"participant_ids":participant_ids
	}

static func finish_live(c: Dictionary,session: Dictionary,advance_day: bool=true) -> bool:
	if bool(session.get("_settled",false)): return false
	var simulator: Variant=session.get("simulator",null)
	if simulator==null or not bool(simulator.finished): return false
	if int(session.get("day",-1))!=int(c.get("day",0)): return false
	var trial_match:=bool(session.get("trial_match",false))
	var s := state(c)
	var deal: Dictionary=s["trial"] if trial_match else s["contract"]
	if deal.is_empty() or str(deal.get("tag",""))!=str(session.get("tag","")): return false
	var result: Dictionary=simulator.result
	if result.is_empty() or not result.get("scoreboard",[]) is Array or result["scoreboard"].size()!=10: return false
	if result["scoreboard"][0].get("id")!="you" or int(result["scoreboard"][0].get("team",-1))!=0: return false
	var ours: Dictionary=session["ours"]
	var theirs: Dictionary=session["theirs"]
	var own_players: Array=session["own_players"]
	var enemy_players: Array=session["enemy_players"]
	# Official archive validation must succeed before rewards, condition,
	# contract counters and team statistics can change.
	if not trial_match and not ProStats.record(c,result,int(session["day"]),str(ours["tag"]),str(theirs["tag"]),str(ours["tier"]),"OFFICIAL",own_players,enemy_players): return false
	session["_settled"]=true
	result["opponent"]=str(session.get("opponent","OPPONENT"))
	if not result.get("anticheat_evidence",{}).is_empty():
		var moderation: Script=load("res://scripts/faceit_moderation.gd")
		moderation.observe_anticheat(c,result,int(c.get("day",1)),"official:%d:%s" % [int(c.get("day",1)),str(session.get("seed",-1))])
	if bool(session.get("clocked",false)):
		var activity=load("res://scripts/npc_activity.gd")
		var duration: int=activity.LifeTime.map_minutes(result["rounds"].size())
		activity.reserve_roster(c,result["scoreboard"],int(session["day"]),int(session["minute"]),duration,"TEAM MATCH DAY",false)
		s["last_manual_duration"]=duration
		session["duration"]=duration
	Chemistry.record(c,result)
	if not trial_match:
		_market_script().record_map(c,str(ours["tag"]),result["scoreboard"],bool(result["won"]),int(session["day"]))
		_market_script().record_map(c,str(theirs["tag"]),result["scoreboard"],not bool(result["won"]),int(session["day"])+1)
		_life_script().record_pro(c,str(ours["tag"]),own_players,bool(result["won"]),result["scoreboard"],str(session["map"]),"TEAM",int(session["day"]),result["rounds"].size())
		_life_script().record_pro(c,str(theirs["tag"]),enemy_players,not bool(result["won"]),result["scoreboard"],str(session["map"]),"TEAM",int(session["day"]),result["rounds"].size())
	record(c,trial_match,result)
	if advance_day:
		c["day"]=int(c["day"])+1
		injury_day(c)
	tick(c)
	return true

static func play(c: Dictionary,trial_match: bool,seed_value: int=-1,advance_day: bool=true,clocked: bool=false) -> bool:
	var session := prepare_live(c,trial_match,seed_value,clocked)
	if session.is_empty(): return false
	var simulator: Variant=session["simulator"]
	while not bool(simulator.finished):
		simulator.play_round()
	return finish_live(c,session,advance_day)

# Trial and player amateur games do not pass through the official club settlement.
static func _credit_npc_participants(c: Dictionary,result: Dictionary,source: String) -> void:
	var by_id: Dictionary = _life_script().index(c)
	var day := int(c["day"])
	var rounds: int = result.get("rounds",[]).size()
	var seen := {}
	for row in result.get("scoreboard",[]):
		var id := Accounts.owner_id(str(row["id"]))
		if id=="you" or not by_id.has(id) or seen.has(id): continue
		seen[id]=true
		var person: Dictionary = by_id[id]
		var role := str(row.get("role",person["preferred_role"]))
		var rating := float(row.get("rating",1.0))
		var won := bool(result["won"])==(int(row["team"])==0)
		Attributes.practice(person,str(result["map"]),role,rating,true,source,rounds,day)
		Roles.experience(person,role,0.35 if source=="AMATEUR" else 0.45)
		Form.update(person,"MATCH",day,rating,won,rounds,true)

# The ordinary three-map pass and T3 lineup contest remain prerequisites.
# Only a new position-bound case also needs the same opening, the played
# role and enough money at the END of the trial. A lost opening is a club
# decision, not a bad performance or a refusal by the applicant.
static func _review_trial(c: Dictionary,s: Dictionary,deal: Dictionary,mean: float,passed: bool,selection: bool) -> Dictionary:
	var outcome:={"passed":passed and selection,"closed":"","quote":{}}
	var prior:=ScoutDesk._dict(deal.get("scout_fit"))
	if prior.get("version")!=2: return outcome
	var tag:=str(deal["tag"])
	var role:=str(prior.get("role",""))
	var day:=int(c["day"])
	var current:=prior.has("position")
	var summary:=ScoutDesk.trial_evidence(deal,role,mean) if current else {}
	var reason:=Vacancy.changed(c,tag,prior)
	if not reason.is_empty():
		var old:=ScoutDesk.note(s,tag)
		if not old.is_empty():
			old["trial_rating"]=snappedf(mean,0.01)
			old["trial_wins"]=int(deal["wins"])
			old.merge(summary["report"],true)
			old.erase("trial_weighted")
		return {"passed":false,"closed":reason,"quote":{}}
	var ctx:=_scout_context(c,true)
	var comparison:=float(summary["mean"]) if current else mean
	var fit:=_scout_decision(ctx,tag,comparison,role,prior)
	if fit.is_empty(): return {"passed":false,"closed":"","quote":{}}
	fit["source"]="TRIAL"
	fit["entry_source"]=str(prior.get("source",deal.get("source","")))
	fit["entry_day"]=prior.get("day",0)
	fit["trial_rating"]=snappedf(mean,0.01)
	fit["trial_wins"]=int(deal["wins"])
	if current:
		fit.merge(summary["report"],true)
		if int(prior.get("on_role",0))>0 and ScoutDesk._number(prior.get("role_rating")): fit["prior_rating"]=prior["role_rating"]
		if ScoutDesk._number(prior.get("place")): fit["prior_place"]=int(prior["place"])
	if current and not bool(summary["enough"]):
		fit["approved"]=false
		fit["reason"]="На двух или трёх картах была другая роль. Для решения нужны минимум две игры на позиции «%s»."%ScoutDesk.role_name(role)
	elif not passed:
		fit["approved"]=false
		fit["reason"]="Результата трёх карт не хватило: рейтинг %.2f, побед — %d из 3."%[mean,int(deal["wins"])]
	elif not selection:
		fit["approved"]=false
		fit["reason"]="По рейтингу просмотр пройден, но конкуренцию с действующим составом на этой позиции ты не выиграл."
	elif not bool(fit["approved"]) and bool(fit.get("needs_gain",false)):
		fit["reason"]="Просмотр пройден по результату, но клуб искал усиление. После трёх карт преимущества над основой не хватило."
	elif bool(fit["approved"]) and current:
		var quote:=_offer(c,tag,role)
		if quote.is_empty() or not _market_script().affordable(c,tag,int(quote["daily"]),DynamicCareer.transfer_fee(c),int(quote.get("win_bonus",0))):
			fit["approved"]=false
			fit["reason"]="По игре просмотр пройден. Бюджет клуба не позволяет оплатить контракт и переход."
			outcome["closed"]=fit["reason"]
		else:
			outcome["quote"]=quote
			fit["reason"]="Просмотр пройден. После сравнения на позиции «%s» клуб одобрил контракт."%ScoutDesk.role_name(role)
	outcome["passed"]=bool(fit["approved"])
	Review.remember(s,tag,fit,ctx["window"])
	if str(outcome["closed"]).is_empty(): ScoutDesk.finish_trial(s,tag,deal,bool(outcome["passed"]),day)
	else:
		var saved:=ScoutDesk.note(s,tag)
		if not saved.is_empty(): saved["review_maps"]=ScoutDesk._list(deal.get("review_maps")).slice(0,3)
	deal["scout_fit"]=fit
	return outcome

static func record(c: Dictionary, trial_match: bool, result: Dictionary) -> void:
	var s := state(c)
	var deal: Dictionary = s["trial"] if trial_match else s["contract"]
	if deal.is_empty():
		return
	_world_script().ensure_world(c)
	var rating := float(result["player_rating"])
	# Initialise legacy XP before incrementing the official appearance counter.
	if not trial_match:
		ProGame.record(Attributes.ensure(c,"you"),str(deal.get("tier","")),result.get("rounds",[]).size())
	Memories.match_result(c,result,"TRIAL" if trial_match else "OFFICIAL")
	var won := bool(result["won"])
	DynamicCareer.match_result(c, "TRIAL" if trial_match else "OFFICIAL", rating, won)
	if result.get("scoreboard", []) is Array and not result.get("scoreboard", []).is_empty():
		var personal: Dictionary = result["scoreboard"][0]
		var role := str(personal.get("role", c.get("preferred_role", "RIFLER")))
		var source := "TRIAL" if trial_match else ("TOURNAMENT" if bool(result.get("official_cup", false)) else "TEAM")
		Attributes.practice(c, str(result["map"]), role, rating, false, source, result.get("rounds", []).size())
		Roles.experience(Roles.player_data(c), role, 0.45)
		Form.update(c,"MATCH",int(c["day"]),rating,won,result.get("rounds",[]).size())
	var history: Array = s["history"]
	history.push_front({"day": c["day"], "tag": deal["tag"], "tier":str(deal.get("tier","")), "trial": trial_match, "opponent": result["opponent"], "map": result["map"], "score": "%d:%d" % [result["our_score"], result["enemy_score"]], "won": won, "rating": rating})
	while history.size() > 40:
		history.pop_back()
	if trial_match:
		_credit_npc_participants(c,result,"TRIAL")
		ScoutDesk.record_trial(s,deal,result,int(c["day"]))
		deal["games"] = int(deal["games"]) + 1
		deal["wins"] = int(deal["wins"]) + int(won)
		deal["rating_sum"] = float(deal["rating_sum"]) + rating
		if int(deal["games"]) >= 3:
			var mean := float(deal["rating_sum"]) / 3.0
			var selection_ok := true
			if deal.get("source","")=="T3_SCOUT":
				# One off-role map is allowed. Compare the applicant and the
				# incumbents on the invited position, not the last preference.
				var fit:=ScoutDesk._dict(deal.get("scout_fit"))
				var brief:=Vacancy.snapshot(fit) if fit.get("version")==2 and fit.get("source")=="T3_SCOUT" else {}
				var invited_role:=str(brief.get("role","")) if brief.get("division")=="T3" else ""
				var competition: Dictionary=_market_script().competition(c,str(deal["tag"]),invited_role)
				selection_ok=float(competition["score"])+(mean-1.0)*25.0>=float(competition["best"])-8.0
			var passed_trial:=mean>=1.0-Respect.score(c)*0.0007 or (int(deal["wins"])>=2 and mean>=0.90)
			var verdict:=_review_trial(c,s,deal,mean,passed_trial,selection_ok)
			if not str(verdict["closed"]).is_empty():
				var reason:=str(verdict["closed"])
				ScoutDesk.close(s,str(deal["tag"]),reason,int(c["day"]))
				note(c,"%s: %s"%[GameData.club_display_name(str(deal["tag"])),reason])
				s["trial"]={}
			elif bool(verdict["passed"]):
				deal["offer"] = true
				deal["expires"] = int(c["day"]) + 7
				DynamicCareer.event(c, "TRIAL PASSED", str(deal["tag"]))
				note(c, "%s offered you a contract." % deal["tag"],false)
				_issue_trial_offer(c,s,verdict["quote"])
			else:
				ScoutDesk.mark(s,str(deal["tag"]),"FAILED",int(c["day"]))
				DynamicCareer.event(c, "TRIAL FAILED", str(deal["tag"]))
				note(c, "%s declined after the trial." % deal["tag"])
				s["trial"] = {}
				s["next_scout"] = maxi(int(s["next_scout"]), int(c["day"]) + 7)
		return
	s["matches"] = int(s["matches"]) + 1
	s["wins"] = int(s["wins"]) + int(won)
	s["rating_sum"] = float(s["rating_sum"]) + rating
	var appearances: Dictionary = s["appearances"]
	var tier: String = deal["tier"]
	appearances[tier] = int(appearances.get(tier, 0)) + 1
	if won:
		var bonus := int(deal.get("win_bonus",0))
		s["balance"] = int(s["balance"])+Agents.net(c,deal,bonus)
		var before_income := Memories.income(c)
		s["win_bonuses"] = int(s["win_bonuses"])+bonus
		Memories.income_changed(c,before_income)
		_market_script().post(c,str(deal["tag"]),"bonuses",-bonus)
	s["best_rating"] = maxf(float(s["best_rating"]),rating)
	s["reputation"] = clampf(float(s["reputation"])+(1.2 if rating >= 1.05 else 0.3)+(0.5 if won else 0.0),0.0,100.0)
	var rival_skill: float = float(_market_script().competition(c,str(deal["tag"]))["best"])
	var role_score := Roles.skill(Roles.player_data(c),str(c.get("preferred_role","ENTRY")))
	var change := 6 if rating >= 1.05 else (-10 if rating < 0.85 else -2)
	if rating < 1.0 and role_score < rival_skill-12.0:
		change -= 3
	if int(s["coach_relation"]) < 40:
		change -= 2
	if deal["tier"] == "T1" and rating < 0.95:
		change -= 3
	change += 3 if won else -2
	s["confidence"] = clampi(int(s["confidence"]) + change, 0, 100)
	if int(s["confidence"]) <= 25 and int(s["bench_since"]) == 0:
		s["bench_since"] = int(c["day"])
		DynamicCareer.event(c, "BENCHED", str(deal["tag"]))
		note(c, "Coach benched you. Train or perform well in FACEIT to regain trust.")
	_update_selection(c)


# Contract-changing actions must not detach a player from a map that has
# already started and is still awaiting its actual settlement.
static func _official_pending(c: Dictionary) -> bool:
	return c.get("tournaments",{}).get("pending_people",{}).has("you")
