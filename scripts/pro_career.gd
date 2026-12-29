extends "res://scripts/pro_career/common.gd"

const Scouting = preload("res://scripts/pro_career/scouting.gd")

static func loan_options(c: Dictionary) -> Array:
	if Scouting._official_pending(c): return []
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
	ProGame.record(Attributes.ensure(c,"you"),"AMATEUR",result.rounds.size(),"CUP")
	Form.ControllerRules.record_match(c,int(c.day),float(result.player_rating),bool(result.won))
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
			Form.ControllerRules.milestone(c,"AMATEUR",int(c.day))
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
					Scouting.release(c,"Parent contract expired")
			else:
				Scouting.release(c, "Contract expired")
		elif int(s["bench_since"]) > 0 and not official_pending and not Injuries.blocked(c,day):
			s["confidence"] = mini(100, int(s["confidence"]) + recovery)
			var contest: Dictionary = _market_script().competition(c,str(contract["tag"]))
			if int(s["confidence"]) >= 55 and float(contest["score"]) >= float(contest["best"])-4.0:
				s["bench_since"] = 0
				DynamicCareer.event(c, "STARTING SPOT REGAINED", str(contract["tag"]))
				note(c, "Coach restored your starting spot.")
			elif day - int(s["bench_since"]) >= 14:
				Scouting.release(c, "Released after unsuccessful bench period")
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
	Scouting._reconcile_positions(c,s,day)
	Network.tick(c,func(sponsor: String) -> bool: return Scouting.recommended_trial(c,sponsor))
	Scouting.scout(c)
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

static func _position_ready(c: Dictionary,s: Dictionary,entry: Dictionary) -> bool:
	var fit:=ScoutDesk._dict(entry.get("scout_fit"))
	if not fit.has("position"): return true
	var tag:=str(entry.get("tag",""))
	if not Vacancy.changed(c,tag,fit).is_empty():
		Scouting._reconcile_positions(c,s,int(c["day"]))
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
	var list: Array = s["invitations"] if kind=="TRIAL" else Scouting.offers(c)
	for i in range(list.size()):
		var entry: Dictionary=list[i]
		if str(entry.get("tag",""))!=tag or int(entry.get("expires",0))!=expires: continue
		var fit:=ScoutDesk._dict(entry.get("scout_fit"))
		if fit.has("position") and not Vacancy.changed(c,tag,fit).is_empty():
			Scouting._reconcile_positions(c,s,int(c["day"]))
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
		Scouting._reconcile_positions(c,s,int(c["day"]))
		if s["offers"].is_empty() and s["invitations"].is_empty() and s["trial"].is_empty(): return
	ScoutDesk.dismiss_all(s,int(c["day"]))
	s["trial"] = {}
	s["invitations"] = []
	s["offers"] = []
	s["next_scout"] = maxi(int(s["next_scout"]), int(c["day"]) + 7)
	note(c, "Declined current opportunities.")

@warning_ignore("shadowed_global_identifier")
static func sign(c: Dictionary, tag: String = "") -> bool:
	if Scouting._official_pending(c): return false
	var s := state(c)
	if not s["loan"].is_empty():
		return false
	if tag.is_empty():
		tag = str(s["trial"].get("tag",""))
	var deal: Dictionary = {}
	for offer in Scouting.offers(c):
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
	s.erase("t3_review_day")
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
static func _credit_npc_participants(c: Dictionary,result: Dictionary,source: String,tier: String="") -> void:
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
		if source=="TRIAL":
			ProGame.record(Attributes.ensure(person),tier,rounds,"SCRIM")
		elif source=="AMATEUR": ProGame.record(Attributes.ensure(person),"AMATEUR",rounds,"CUP")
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
	var ctx:=Scouting._scout_context(c,true)
	var comparison:=float(summary["mean"]) if current else mean
	var fit:=Scouting._scout_decision(ctx,tag,comparison,role,prior)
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
		var quote:=Scouting._offer(c,tag,role)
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

# Freeze the evidence in the letter before the next scouting pass replaces it.
static func _coach_report(c: Dictionary,s: Dictionary,deal: Dictionary,mean: float,threshold: float,selection_ok: bool,closed: String) -> void:
	var tag:=str(deal.tag)
	var day:=int(c.day)
	var fit: Dictionary=deal.get("scout_fit",{})
	var reviewed: bool=fit.get("source","")=="TRIAL" and int(fit.get("day",0))==day
	var why:=closed
	if why.is_empty() and reviewed: why=str(fit.get("reason",""))
	if why.is_empty():
		why="Не хватило среднего рейтинга." if mean<threshold else ("Не удалось обойти основу." if not selection_ok else "Клуб не подтвердил место в составе.")
	var lines:=PackedStringArray([why,"","Победы — %d из 3. Средний рейтинг %.3f, проходной %.3f."%[int(deal.wins),mean,threshold]])
	var role:=str(fit.get("role",""))
	if reviewed and fit.has("trial_known"): lines.append(ScoutDesk.trial_line(fit))
	if reviewed and fit.has("place") and int(fit.get("field",0))>0:
		lines.append("Среди кандидатов на позицию — %d из %d."%[int(fit.place),int(fit.field)+1])
	var cards: Array=deal.get("review_maps",[])
	if cards.size()!=3:
		cards=[]
		for row in s.history:
			if not row.get("trial",false) or row.get("tag")!=tag: break
			cards.push_front(row)
			if cards.size()==3: break
	lines.append("")
	var low: Dictionary={}
	var high: Dictionary={}
	for card in cards:
		var detail:=str(card.get("facts",""))
		var pos:=str(card.get("role",""))
		if not pos.is_empty(): detail=ScoutDesk.role_name(pos)+"  "+detail
		lines.append("%s · %s · %s · %.2f  %s"%[card.map,card.get("opponent_name",card.get("opponent","")),card.score,float(card.rating),detail.strip_edges()])
		if low.is_empty() or float(card.rating)<float(low.rating): low=card
		if high.is_empty() or float(card.rating)>float(high.rating): high=card
	lines.append("")
	if not low.is_empty() and float(high.rating)-float(low.rating)>=0.25:
		lines.append("Самая сильная карта — %s против %s. Разница с худшей картой составила %.2f по рейтингу."%[high.map,high.get("opponent_name",high.get("opponent","")),float(high.rating)-float(low.rating)])
	if not closed.is_empty():
		lines.append("Место закрыто. Новое приглашение зависит от вакансии клуба.")
	elif reviewed and int(fit.get("trial_known",0))-int(fit.get("trial_on_role",0))>=2:
		lines.append("На следующем просмотре сыграй минимум две карты на позиции «%s»."%ScoutDesk.role_name(role))
	elif mean<threshold and low.is_empty():
		lines.append("Для следующего просмотра ориентируйся на средний рейтинг %.3f при таком же числе побед."%threshold)
	elif mean<threshold:
		lines.append("Начни разбор с %s против %s. Чтобы пройти по рейтингу с тем же числом побед, нужно прибавить %.3f в среднем."%[low.map,low.get("opponent_name",low.get("opponent","")),threshold-mean])
	else:
		lines.append("Порог по рейтингу пройден. Сыграй свежую серию на своей позиции, чтобы скаут сравнил её с игрой конкурентов.")
	Mail.send(c,"trial_report:%s:%d:%d"%[tag,day,int(deal.get("expires",0))],"CAREER","Тренер · "+GameData.club_display_name(tag),"TRIAL_REPORT","\n".join(lines),tag)

static func record(c: Dictionary, trial_match: bool, result: Dictionary) -> void:
	var s := state(c)
	var deal: Dictionary = s["trial"] if trial_match else s["contract"]
	if deal.is_empty():
		return
	_world_script().ensure_world(c)
	var rating := float(result["player_rating"])
	# Initialise legacy XP before incrementing the official appearance counter.
	# Trial deals in existing saves have a tag but no tier. Use the same
	# current division as prepare_live, including after club promotion.
	var map_tier:=str(deal.get("tier",""))
	if trial_match:
		map_tier=str(GameData.scene_club(str(deal["tag"]),c).get("tier",map_tier))
	ProGame.record(Attributes.ensure(c,"you"),map_tier,result.get("rounds",[]).size(),"TRIAL" if trial_match else "OFFICIAL")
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
	history.push_front({"day": c["day"], "tag": deal["tag"], "tier":map_tier, "trial": trial_match, "opponent": result["opponent"], "map": result["map"], "score": "%d:%d" % [result["our_score"], result["enemy_score"]], "won": won, "rating": rating})
	while history.size() > 40:
		history.pop_back()
	if trial_match:
		_credit_npc_participants(c,result,"TRIAL",map_tier)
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
			var threshold:=1.0-Respect.score(c)*0.0007
			if int(deal.wins)>=2: threshold=minf(threshold,0.90)
			var passed_trial:=mean>=threshold
			var verdict:=_review_trial(c,s,deal,mean,passed_trial,selection_ok)
			if not str(verdict["closed"]).is_empty():
				var reason:=str(verdict["closed"])
				ScoutDesk.close(s,str(deal["tag"]),reason,int(c["day"]))
				note(c,"%s: %s"%[GameData.club_display_name(str(deal["tag"])),reason],false)
				_coach_report(c,s,deal,mean,threshold,selection_ok,reason)
				s["trial"]={}
			elif bool(verdict["passed"]):
				deal["offer"] = true
				deal["expires"] = int(c["day"]) + 7
				DynamicCareer.event(c, "TRIAL PASSED", str(deal["tag"]))
				note(c, "%s offered you a contract." % deal["tag"],false)
				Scouting._issue_trial_offer(c,s,verdict["quote"])
			else:
				ScoutDesk.mark(s,str(deal["tag"]),"FAILED",int(c["day"]))
				DynamicCareer.event(c, "TRIAL FAILED", str(deal["tag"]))
				note(c, "%s declined after the trial." % deal["tag"],false)
				_coach_report(c,s,deal,mean,threshold,selection_ok,"")
				if map_tier=="T2" and s.contract.is_empty():
					s["t3_review_day"]=int(c.day)+1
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

static func _scout_player(c: Dictionary) -> Dictionary:
	return Scouting._scout_player(c)

static func _scout_context(c: Dictionary,after_trial: bool=false,ensure_population: bool=false) -> Dictionary:
	return Scouting._scout_context(c, after_trial, ensure_population)

static func _scout_decision(ctx: Dictionary,tag: String,trial_mean: float=-1.0,role: String="",prior: Dictionary={}) -> Dictionary:
	return Scouting._scout_decision(ctx, tag, trial_mean, role, prior)

static func scout(c: Dictionary) -> void:
	Scouting.scout(c)

static func recommended_trial(c: Dictionary,sponsor: String) -> bool:
	return Scouting.recommended_trial(c, sponsor)

static func _offer(c: Dictionary, tag: String,position: String="") -> Dictionary:
	return Scouting._offer(c, tag, position)

static func offers(c: Dictionary) -> Array:
	return Scouting.offers(c)

static func _issue_trial_offer(c: Dictionary,s: Dictionary,quoted: Dictionary={}) -> void:
	Scouting._issue_trial_offer(c, s, quoted)

static func negotiate(c: Dictionary, tag: String, salary_percent: int, bonus_percent: int) -> bool:
	return Scouting.negotiate(c, tag, salary_percent, bonus_percent)

static func negotiate_terms(c: Dictionary,tag: String,daily: int,bonus: int,duration: int,buyout: int,expires: int) -> bool:
	return Scouting.negotiate_terms(c, tag, daily, bonus, duration, buyout, expires)

static func hire_agent(c: Dictionary,id: String) -> bool:
	return Scouting.hire_agent(c, id)

static func dismiss_agent(c: Dictionary) -> bool:
	return Scouting.dismiss_agent(c)

static func self_buyout(c: Dictionary,tag: String,expected_end: int,expected_fee: int) -> bool:
	return Scouting.self_buyout(c, tag, expected_end, expected_fee)

static func coach_talk(c: Dictionary, constructive: bool) -> bool:
	return Scouting.coach_talk(c, constructive)

static func release(c: Dictionary, reason: String) -> void:
	Scouting.release(c, reason)

static func _reconcile_positions(c: Dictionary,s: Dictionary,day: int) -> void:
	Scouting._reconcile_positions(c, s, day)

static func _official_pending(c: Dictionary) -> bool:
	return Scouting._official_pending(c)
