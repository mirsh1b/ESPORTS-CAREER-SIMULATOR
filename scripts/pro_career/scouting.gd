extends "res://scripts/pro_career/common.gd"

const Tryouts=preload("res://scripts/club_tryouts.gd")

static func _scout_player(c: Dictionary) -> Dictionary:
	var p:=Roles.player_data(c)
	# An empty inventory or an active alternate is not the main account.
	# Legacy inventory initialization still belongs to Accounts.value.
	p["elo"]=int(Accounts.value(c,"main","elo",0))
	p["history"]=Accounts.value(c,"main","faceit_history",[])
	return p

static func _scout_context(c: Dictionary,after_trial: bool=false,ensure_population: bool=false,window: Dictionary={}) -> Dictionary:
	var candidate:=_scout_player(c).duplicate()
	var w:=window if not window.is_empty() else Review.window(c,int(c["day"]),true)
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
	var followup:=int(s.get("t3_review_day",0))
	var revisit: bool=followup>0 and day>=followup and s["contract"].is_empty()
	var t3_only: bool=revisit and day<int(s["next_scout"]) and not fast_track
	if day < int(s["next_scout"]) and not fast_track and not revisit:
		return
	var current: Dictionary = s["contract"]
	var current_tier: int = -1 if current.is_empty() else TIERS.find(GameData.current_tier(c,str(current["tag"]),str(current["tier"])))
	var ctx: Dictionary={}
	var market=_market_script()
	if int(s.get("last_scout_pass_v1",-1))==day and day<int(s["next_scout"]): return
	# Keep standard progression intact. A free agent can also earn a
	# tryout on verified ranked evidence, never a contract from this shortcut.
	var queues: Dictionary={}
	var counts: Dictionary={}
	var initial: int=s.invitations.size()+s.offers.size()
	if revisit: s.erase("t3_review_day")
	var window: Dictionary={}
	var ranked: Dictionary={}
	var ranked_role:=""
	if current.is_empty() and int(Accounts.value(c,"main","matches",0))>=8:
		var candidate:=_scout_player(c)
		ranked_role=str(candidate["preferred_role"])
		window=Review.window(c,day,true)
		ranked=Review.report(window,candidate)
	for i in range(2, -1, -1):
		if t3_only and i!=0: continue
		if i < current_tier and not (i == current_tier - 1 and (DynamicCareer.transfer_approved(c) or int(s["bench_since"]) > 0)):
			continue
		var exposure: int = int(Accounts.value(c,"main","matches",0)) if i == 0 else int(s["appearances"].get(TIERS[i - 1], 0))
		var cup_candidate:=i==0 and current.is_empty() and not ranked.is_empty() and day-int(s.get("cup_scout_day",-100))<=14
		var prospect:=cup_candidate or (not ranked.is_empty() and Review.ranked_trial(ranked,ranked_role,i,day))
		if not prospect and exposure < (8 if i == 0 else 10): continue
		var admission: Dictionary={} if prospect else assessment(c,i)
		if not prospect and not bool(admission["eligible"]): continue
		if ctx.is_empty():
			ctx=_scout_context(c,false,true,window)
			s["last_scout_pass_v1"]=day
			if ctx.is_empty():
				if not t3_only: s["next_scout"]=day+7
				return
		if i==0 and current.is_empty() and int(s.get("matches",0))==0:
			ctx.applicant["unsigned_rookie"]=true
		var shortlist: Dictionary={}
		var teams: Array=[]
		# Prefer a real need over the old day-based club rotation. Consult the
		# career's current tier rather than rebuilding the static roster list.
		for club_tag in ctx["clubs"]:
			var tag:=str(club_tag)
			if int(ctx["clubs"][tag].get("tier",-1))!=i: continue
			if not Review.Staff.STAFF.has(tag) or not ScoutDesk.can_review(s,tag,day,int(ctx["last"])): continue
			if cup_candidate:
				var life=load("res://scripts/team_life.gd")
				var reputation:=int(life.summary(c,life.own_key(c)).get("scout_reputation",0))
				ctx.applicant["cup_bonus"]=minf(3.0,1.0+reputation*0.02)
			var fit:=_scout_decision(ctx,tag)
			if fit.is_empty(): continue
			if prospect:
				fit["direct"]=false
				if cup_candidate and fit.get("approved",false):
					fit["reason"]="После победы в любительском кубке приглашаем тебя на просмотр в Т3."
				elif fit.get("approved",false) and not fit.get("needs_gain",false):
					fit["reason"]="На FACEIT у тебя рейтинг %.2f за %d карт на позиции «%s». Хотим посмотреть, как ты сыграешь с командой на трёх картах."%[float(fit.role_rating),int(fit.on_role),Vacancy.ROLES[ranked_role]]
			fit["source"]="T3_SCOUT" if i==0 else "CLUB_SCOUT"
			Review.remember(s,tag,fit,ctx["window"])
			if not bool(fit.get("approved",false)): continue
			var referral:=Tryouts.recommend_human(c,ctx.clubs[tag])
			if not referral.is_empty():
				fit["referral"]=referral
			shortlist[tag]=fit
			teams.append(tag)
		teams.sort_custom(func(a,b):
			var x:=float(shortlist[a]["need"])+int(shortlist[a].has("referral"))
			var y:=float(shortlist[b]["need"])+int(shortlist[b].has("referral"))
			return x>y if x!=y else str(a)<str(b))
		var queue: Array=[]
		for club_tag in teams:
			var tag:=str(club_tag)
			if not market.affordable(c,tag,int(terms(tag,c)["daily"]),DynamicCareer.transfer_fee(c)):
				ScoutDesk.mark(s,tag,"BUDGET",day)
				continue
			var fit: Dictionary=shortlist[tag]
			var offer: Dictionary={}
			if not prospect and bool(fit["direct"]) and (current_tier >= 0 or (i>0 and Respect.score(c)>=65.0)) and float(admission["score"]) >= 70.0:
				offer=_offer(c,tag,str(fit["role"]))
				if offer.is_empty() or not market.affordable(c,tag,int(offer["daily"]),DynamicCareer.transfer_fee(c),int(offer.get("win_bonus",0))):
					ScoutDesk.mark(s,tag,"BUDGET",day)
					continue
			queue.append({"tag":tag,"fit":fit,"offer":offer})
		if not queue.is_empty():
			queues[i]=queue
			counts[i]=0
			for pending in s.invitations+s.offers:
				if int(ctx.clubs.get(pending.tag,{}).get("tier",-1))==i: counts[i]+=1
	# All divisions finish their comparisons before the shared inbox is filled.
	while s.invitations.size()+s.offers.size()<3:
		var tier:=-1
		for i in range(2,-1,-1):
			if queues.get(i,[]).is_empty(): continue
			if tier<0 or counts[i]<counts[tier]: tier=i
		if tier<0: break
		var pick: Dictionary=queues[tier].pop_front()
		counts[tier]+=1
		var tag:=str(pick.tag)
		var fit: Dictionary=pick.fit
		var offer: Dictionary=pick.offer
		var direct:=not offer.is_empty()
		var item:=offer if direct else {"tag":tag,"expires":day+10}
		item["source"]=fit.source
		item["scout_fit"]=fit.duplicate()
		item.merge(fit.get("referral",{}))
		if direct:
			s.offers.append(item)
			ScoutDesk.mark(s,tag,"OFFER",day)
			note(c,"Direct contract offer from %s."%tag)
		else:
			s.invitations.append(item)
			if not s.has("first_trial_invite_day"): s["first_trial_invite_day"]=day
			DynamicCareer.ControllerRules.milestone(c,"INVITE",day)
			ScoutDesk.mark(s,tag,"INVITE",day)
			note(c,"Trial invitation from %s."%tag)
	if s.invitations.size()+s.offers.size()>initial:
		Mail.sync(c)
		if not t3_only: s["next_scout"]=day+maxi(6,14-roundi(Respect.score(c)/12.5))
		if fast_track: QualificationIdentity.consume(c,"you",qualification)
	elif not ctx.is_empty() and not t3_only: s["next_scout"]=day+7

# A genuine club teammate can get a qualified or nearly qualified player a
# three-map trial. Financial and competitive requirements remain intact.
static func recommended_trial(c: Dictionary,sponsor: String) -> bool:
	if Accounts.active_id(c)!="main" or not Accounts.signed_in(c): return false
	var social:=Rules.social(c)
	if not Network.sponsor_ready(c,social,sponsor): return false
	if not Tryouts.referral_form(social.get("shared_matches",{}).get(sponsor,{})): return false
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
	DynamicCareer.ControllerRules.milestone(c,"INVITE",day)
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

# Contract-changing actions must not detach a player from a map that has
# already started and is still awaiting its actual settlement.
static func _official_pending(c: Dictionary) -> bool:
	return c.get("tournaments",{}).get("pending_people",{}).has("you")
