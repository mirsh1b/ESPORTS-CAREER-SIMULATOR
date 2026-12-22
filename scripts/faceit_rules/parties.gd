extends "res://scripts/faceit_rules/common.gd"

const Online = preload("res://scripts/faceit_rules/online.gd")
const Presence = preload("res://scripts/faceit_rules/presence.gd")
const Social = preload("res://scripts/faceit_rules/social.gd")

static func party_accept_reason(c: Dictionary, id: String) -> String:
	if SharedQueue.LFG.locked(c).has(Accounts.owner_id(id)): return "Игрок уже договорился играть в другой пати."
	if Dialogue.minute(c)<int(npc_party_review(c,id).get("until",0)): return "Этот игрок пока не хочет снова играть с тобой."
	var reason := Presence.party_reason(c,id,true)
	return Presence.availability_reason(c,id) if reason.is_empty() else reason

# A synchronous UI pass may supply its freshly normalized social state and
# owner set. No cache survives a frame. Actual invitations use fresh reads.
static func party_invite_reason(c: Dictionary, id: String,allow_group_join: bool=false,social_view: Dictionary={},live: Variant=null) -> String:
	if not allow_group_join and SharedQueue.LFG.locked(c).has(Accounts.owner_id(id)): return "Игрок уже договорился играть в другой пати."
	if Dialogue.minute(c)<int(npc_party_review(c,id,social_view).get("until",0)): return "Этот игрок пока не хочет снова играть с тобой."
	var reason := Presence.party_reason(c,id,false,social_view)
	if not reason.is_empty():
		return reason
	var status := Presence.availability_reason(c,id,live)
	if not status.is_empty():
		return status
	var view := Social.social(c) if social_view.is_empty() else social_view
	if Dialogue.minute(c) < int(view["party_cooldown"].get(id,0)):
		return "PARTY INVITE COOLDOWN"
	return ""

static func _party_vouch_bonus(c: Dictionary,s: Dictionary,id: String,party_members: Array) -> float:
	if party_members.is_empty(): return 0.0
	var target := contact_profile(c,id)
	if target.is_empty(): return 0.0
	var seen := {}
	var bonus := 0.0
	for raw in party_members:
		var friend_id := str(raw)
		if friend_id==id or seen.has(friend_id): continue
		seen[friend_id]=true
		if not friend_id in s["friends"] or _blocked(s,friend_id) or friend_id in s["muted"]: continue
		var link := Dialogue.friendship(c,s,friend_id)
		if not bool(link.get("active",false)): continue
		var friend_profile := contact_profile(c,friend_id)
		if friend_profile.is_empty(): continue
		var relation := RankedContacts.row(c,target,friend_profile,int(c.get("day",1)))
		if str(relation.get("status","CONTACT"))!="FRIEND" or int(relation.get("tension",0))>=55: continue
		var player_bond := Dialogue.bond(s,friend_id)
		var personal := clampf((float(player_bond.get("trust",40))-40.0)/60.0,0.0,1.0)
		var shared := clampf((float(relation.get("trust",40))-45.0)/55.0,0.0,1.0)
		var maturity := 0.55 + clampf((float(link.get("level",1))-1.0)/3.0,0.0,1.0)*0.45
		bonus += 0.035*personal*shared*maturity
	return minf(0.07,bonus)

# One shared calculation feeds both the preview and the actual, non-rerollable decision.
# The returned context is also used by the UI so the player can see why each NPC
# is likely (or unlikely) to accept the request.
static func _party_acceptance_factors(c: Dictionary,id: String,cold: bool,public_lfg: bool,party_members: Array = [],social_view: Dictionary={}) -> Dictionary:
	var p := contact_profile(c,id)
	if p.is_empty(): return {"chance":0.0,"vouch":0.0}
	var s := Social.social(c) if social_view.is_empty() else social_view
	var bond := Dialogue.bond(s,id)
	var friendship := Dialogue.friendship(c,s,id)
	var traits := Dialogue.traits(id)
	var shared_record: Dictionary = s["shared_matches"].get(id,{})
	var rival_record: Dictionary = s["rivals"].get(id,{})
	var dm_all: Variant = s.get("dm_encounters",{})
	var dm_record: Dictionary = dm_all.get(id,{}) if dm_all is Dictionary and dm_all.get(id,{}) is Dictionary else {}
	var shared_games := maxi(0,int(shared_record.get("played",0)))
	var rival_games := maxi(0,int(rival_record.get("played",0)))
	var contact_days := maxi(maxi(0,int(dm_record.get("days",0))),maxi(0,int(friendship.get("contact_days",0))))
	var impression: Dictionary = s["impressions"].get(id,{})
	var memory := Social._party_memory(c,s,id)
	var memory_day := int(impression.get("party_day",impression.get("day",-1))) if not impression.is_empty() else -1
	var memory_age := maxi(0,int(c.get("day",1))-memory_day) if memory_day>=1 else -1
	var authority := Respect.score(c,{},-1,true)
	var context := {
		"trust":int(bond.get("trust",40)),
		"chemistry":int(bond.get("chemistry",0)),
		"tension":int(bond.get("tension",0)),
		"friendship_level":int(friendship.get("level",0)),
		"friendship_active":bool(friendship.get("active",false)),
		"friendship_days":int(friendship.get("days",0)),
		"friendship_matches":int(friendship.get("matches",0)),
		"friendship_contact_days":int(friendship.get("contact_days",0)),
		"shared_games":shared_games,
		"rival_games":rival_games,
		"contact_days":contact_days,
		"memory":memory,
		"memory_age":memory_age,
		"memory_reason":str(impression.get("party_reason",impression.get("reason",""))),
		"personality":personality(id),
		"sociability":int(traits.get("sociability",50)),
		"ambition":int(traits.get("ambition",50)),
		"respect":roundi(authority),
		"elo":int(p.get("elo",650)),
		"elo_gap":_gap(c,p),
		"friendship_bonus":0.0,
		"current_teammate":Social._current_team_mate(c,id),
		"team_bonus":0.0,
		"history_bonus":0.0,
		"personality_bonus":0.0,
		"sociability_bonus":0.0,
		"memory_bonus":0.0,
		"vouch":0.0
	}
	if id in STARTER_FRIENDS and Accounts.active_id(c)=="main" and RankedContacts.original(p) and id in s["friends"] and not _blocked(s,id) and not public_lfg:
		context["chance"] = 1.0
		return context
	var fatigue := float(Accounts.owner(c,id).get("condition",{}).get("fatigue",0.0))
	# Willingness is not a hard eligibility limit. Keep the existing social
	# distance penalty bounded even for unrestricted high-Elo parties.
	var own_elo := int(c.get("elo",650))
	var willingness_cap := 400 if own_elo<1000 else (500 if own_elo<2000 else 700)
	var chance := clampf(0.48 + float(bond["trust"])*0.004 + float(bond["chemistry"])*0.002 - float(bond["tension"])*0.005 - float(mini(_gap(c,p),willingness_cap))*0.00045 - maxf(0.0,fatigue-45.0)*0.004 + Respect.party_bonus(authority),0.08,0.96)
	if bool(context["current_teammate"]) and not cold:
		context["team_bonus"] = 0.04
		chance = minf(0.96,chance+0.04)
	if friendship["active"] and not cold:
		var friendship_bonus := float([0.0,0.0,0.03,0.08,0.13][clampi(int(friendship["level"]),0,4)])
		context["friendship_bonus"] = friendship_bonus
		chance = minf(0.96,chance+friendship_bonus)
	if Special.is_identity(Accounts.owner_id(id)):
		chance *= Special.party_factor(float(bond["trust"]),float(bond["tension"]))
	var vouch := _party_vouch_bonus(c,s,id,party_members)
	context["vouch"] = vouch
	if cold:
		# A stranger's history matters, but it never outweighs current Elo or reputation.
		var interest := Social._interest(c,s,id,0.05,0.06,0.55,true)
		if public_lfg: interest=maxf(interest,clampf(0.30-float(_gap(c,p))*0.0004,0.10,0.30))
		chance = minf(chance,clampf(interest+vouch,0.0,0.94))
	else:
		# Long-term teammates gradually become more willing to queue together.
		# These bonuses are deliberately small and capped; friendship is not a guarantee.
		var history_bonus := minf(0.025,log(1.0+float(shared_games))*0.008)
		history_bonus += minf(0.015,log(1.0+float(contact_days))*0.005)
		var personality_bonus := 0.025 if str(context["personality"])=="FRIENDLY" else (-0.025 if str(context["personality"])=="TOXIC" else 0.0)
		var sociability_bonus := clampf((float(context["sociability"])-50.0)*0.00035,-0.0175,0.0175)
		var memory_bonus := clampf(memory*0.05,-0.05,0.06)
		context["history_bonus"] = history_bonus
		context["personality_bonus"] = personality_bonus
		context["sociability_bonus"] = sociability_bonus
		context["memory_bonus"] = memory_bonus
		chance += history_bonus+personality_bonus+sociability_bonus+memory_bonus+vouch
	context["chance"] = clampf(chance,0.0,0.96)
	return context

static func _party_acceptance_chance(c: Dictionary,id: String,cold: bool,public_lfg: bool,party_members: Array = []) -> float:
	return float(_party_acceptance_factors(c,id,cold,public_lfg,party_members).get("chance",0.0))

# A posted vacancy is a request for applicants, not a cold invitation.
# The captain assesses the application once. The existing teammate still
# consents independently, without a second copy of the captain's selection.
static func _lfg_factors(c: Dictionary,s: Dictionary,id: String,members: Array) -> Dictionary:
	var captain:=id==str(members[0])
	var traits:=Dialogue.traits(id)
	var bond:=Dialogue.bond(s,id)
	var friendship:=Dialogue.friendship(c,s,id)
	var trust:=float(bond.get("trust",40))
	var tension:=float(bond.get("tension",0))
	var chemistry:=float(bond.get("chemistry",0))
	var played:=maxi(0,int(s["shared_matches"].get(id,{}).get("played",0)))
	var memory:=Social._party_memory(c,s,id)
	var affinity:=(trust-40.0)*0.003+chemistry*0.0015-tension*0.004
	affinity+=clampf(memory*0.06,-0.06,0.07)+minf(0.035,log(1.0+float(played))*0.012)
	if bool(friendship.get("active",false)):
		affinity+=0.025*clampi(int(friendship.get("level",1)),1,4)
	affinity+=_party_vouch_bonus(c,s,id,members)
	var fatigue:=float(Accounts.owner(c,id).get("condition",{}).get("fatigue",0.0))
	var chance:=0.54 if captain else 0.90
	chance+=clampf(affinity,-0.32,0.20)-maxf(0.0,fatigue-45.0)*0.003
	chance+=(float(traits.get("sociability",50))-50.0)*(0.0015 if captain else 0.0007)
	var factors: Dictionary={}
	if captain:
		var advert:=SharedQueue.LFG.advert(c,id)
		if advert.get("members",[])!=members: return {"chance":0.0}
		var roster: Array=[]
		for member in members: roster.append(contact_profile(c,str(member)))
		var wanted:=str(advert.get("role",""))
		var slots:=SharedQueue.LFG.target_size(advert)-members.size()
		factors=LfgReview.assess(c,roster,wanted if wanted in SharedQueue.LFG.ROLES else "",slots,float(traits.get("ambition",50)))
		# Keep public recognition without ranking the whole world on a click.
		var authority:=Respect.score(c,{},0,true)
		chance+=float(factors["fit"])+minf(0.08,Respect.party_bonus(authority)*0.5)
		factors["respect"]=roundi(authority)
		factors["strained"]=tension>=30.0 and affinity<0.0
		factors["poor_together"]=played>0 and (memory< -0.1 or chemistry<0.0)
	chance=clampf(chance,0.04,0.96)
	if Special.is_identity(Accounts.owner_id(id)): chance*=Special.party_factor(trust,tension)
	factors["chance"]=chance
	return factors

# An optional reply in the existing LFG notice, never a new message or consent
# roll. Only the captain speaks; a teammate's private reason stays private.
static func _lfg_decline_reply(c: Dictionary,s: Dictionary,members: Array,id: String,now: int,cold: bool,factors: Dictionary) -> String:
	if members.is_empty(): return ""
	var captain := str(members[0])
	if _blocked(s,captain) or not Dialogue.can_write(s,captain): return ""
	var profile := Accounts.primary_profile(contact_profile(c,captain))
	var nick := str(profile.get("name","")).strip_edges()
	if nick.is_empty() or bool(profile.get("faceit_no_account",false)): return ""
	var sociability := int(Dialogue.traits(captain).get("sociability",50))
	var answer := posmod(("%s/%s/%d/lfg-reply"%[Accounts.active_id(c),captain,now]).hash(),10000)
	if answer%100>=clampi(20+roundi(0.7*sociability),20,90): return ""
	var brief := answer>=5000
	var line := ""
	if id!=captain:
		line="Не все в пати согласны, сорри." if brief else "Я за, но мы не договорились по составу."
	elif bool(factors.get("strained",false)):
		line="Давай пока отдельно, надо остыть." if brief else "Между нами сейчас напряжённо. Давай в другой раз."
	elif bool(factors.get("poor_together",false)):
		line="Пока не сыгрались, сорри." if brief else "Вместе у нас не очень пошло. Сегодня поищу другого."
	elif factors.get("issue")=="ROLE":
		line="Пока ищу %s."%factors["wanted"] if brief else "Спасибо за отклик. Сейчас в приоритете %s, у тебя %s."%[factors["wanted"],factors["role"]]
	elif factors.get("issue")=="FORM":
		line="По последним играм пока пас." if brief else "Глянул последние матчи. Сейчас хочу взять кого-то в форме получше."
	elif factors.get("issue")=="ELO":
		line="Ищу ELO повыше." if brief else "В этот раз хочу взять игрока с рейтингом повыше."
	elif int(factors.get("delta",0))>0:
		line="ELO хороший, но пока пас." if brief else "ELO у тебя выше среднего по пати. Пока посмотрю другие заявки."
	else:
		line="Спасибо за отклик, пока поищу ещё." if cold else "Давай в другой раз, пока продолжу набор."
	return "%s: «%s»"%[nick,line] if not line.is_empty() else ""

# NPC consent is independent of chat cooldown and cannot be rerolled by reopening the UI.
static func request_party(c: Dictionary, id: String, online: bool, busy: bool, emit_message: bool = true, cold: bool = false, record_initiative: bool = true, public_lfg: bool = false, party_members: Array = [], lfg_feedback: Dictionary = {}) -> String:
	var group_join: bool=public_lfg and id in party_members
	if group_join:
		var vacancy := SharedQueue.LFG.join_target_reason(c,party_members)
		if not vacancy.is_empty(): return vacancy
	var reason := party_invite_reason(c,id,group_join)
	if not reason.is_empty():
		return reason
	if group_join and (not online or busy): return "PLAYER UNAVAILABLE"
	var s := Social.social(c)
	var now := Dialogue.minute(c)
	s["party_cooldown"][id] = now + PARTY_COOLDOWN_MINUTES
	var factors := _lfg_factors(c,s,id,party_members) if group_join else _party_acceptance_factors(c,id,cold,public_lfg,party_members)
	var chance := float(factors.get("chance",0.0))
	var roll := float(posmod(("%s/%s/%d/party" % [Accounts.active_id(c),id,now]).hash(),10000))/10000.0
	var accepted: bool = online and not busy and (Presence.paid_partner(c,id) or roll < chance)
	if emit_message:
		Dialogue.emit(c,s,id,"ACCEPT" if accepted else "BUSY","PARTY")
	if not accepted:
		if group_join and online and not busy and not emit_message:
			var reply := _lfg_decline_reply(c,s,party_members,id,now,cold,factors)
			if not reply.is_empty(): lfg_feedback["notice"]=reply
			elif id!=str(party_members[0]): lfg_feedback["notice"]="Не все участники пати одобрили заявку."
			else: lfg_feedback["notice"]=LfgReview.declined(factors)
		return "PLAYER UNAVAILABLE" if not online or busy else "PARTY INVITATION DECLINED"
	# A successful invitation may be retried after leaving, but never by spam-clicking.
	s["party_cooldown"][id] = now + 15
	if record_initiative and id in s["friends"] and not id in s["muted"]:
		Reciprocity.record(s,id,"outgoing",int(c.get("day",1)))
		# An accepted outgoing invite already satisfies an outstanding incoming one.
		if id in s["invites"]:
			s["invites"].erase(id)
			s["invite_expiry"].erase(id)
			s["requeue_offers"].erase(id)
			s["reciprocal_offers"].erase(id)
	return "PARTY INVITATION ACCEPTED"

# Preview exact admission constraints without granting a temporary guest pass.
static func npc_party_review(c: Dictionary,id: String,social_view: Dictionary={}) -> Dictionary:
	var view:=Social.social(c) if social_view.is_empty() else social_view
	var all: Variant=view.get("npc_party_reviews",{})
	if not all is Dictionary: return {}
	var record: Variant=all.get(id,{})
	if not record is Dictionary: return {}
	var p:=contact_profile(c,id)
	if p.is_empty(): return {}
	var uid:=str(p.get("account_uid",p.get("faceit_account_uid",id)))
	if record.has("uid") and record["uid"]!=uid: return {}
	return record

static func record_npc_party_review(c: Dictionary,id: String,pressure: float,action: String,until: int=0) -> void:
	var p:=contact_profile(c,id)
	if p.is_empty(): return
	var s:=Social.social(c)
	var all: Dictionary=s.get("npc_party_reviews",{}) if s.get("npc_party_reviews",{}) is Dictionary else {}
	var now:=Dialogue.minute(c)
	var old:=npc_party_review(c,id)
	all[id]={"uid":str(p.get("account_uid",p.get("faceit_account_uid",id))),"pressure":clampf(pressure,0.0,6.0),"at":now,"action":action,"until":maxi(until,int(old.get("until",0)))}
	while all.size()>48:
		var oldest: String=str(all.keys()[0])
		for key in all:
			if int(all[key].get("at",0))<int(all[oldest].get("at",0)): oldest=str(key)
		all.erase(oldest)
	s["npc_party_reviews"]=all

# A visible advert may outlive this account's right to reply, or expire
# before that right returns. Capture the latest member cooldown, not the
# advert's lifetime. Nothing here issues an invitation or infers a past result.
static func _lfg_retry_notice(c: Dictionary,s: Dictionary,members: Array,now: int,feedback: Dictionary) -> void:
	var retry_at := now
	var nick := ""
	for raw in members:
		var id := str(raw)
		var deadline := int(s["party_cooldown"].get(id,0))
		if deadline<=retry_at: continue
		retry_at=deadline
		nick=str(Accounts.primary_profile(contact_profile(c,id)).get("name","")).strip_edges()
	if retry_at<=now: return
	var at := posmod(retry_at,1440)
	var days := floori(float(retry_at)/1440.0)-floori(float(now)/1440.0)
	var day := "" if days==0 else ("завтра " if days==1 else "через %d дн. "%days)
	feedback["retry_at"]=retry_at
	feedback["notice"]=("%s: "%nick if not nick.is_empty() else "")+"повторный запрос не раньше %s%02d:%02d."%[day,floori(float(at)/60.0),at%60]

static func join_party_reason(c: Dictionary, members: Array,_public_lfg: bool = true,feedback: Dictionary = {}) -> String:
	feedback.clear()
	# All entry points share the persisted captain's advertised intention.
	# A computed friend group is not an invitation and a full duo cannot
	# be converted to a trio by a third person's request.
	if members.is_empty(): return "NO AVAILABLE NPC PARTY"
	var target_reason := SharedQueue.LFG.join_target_reason(c,members)
	if not target_reason.is_empty(): return target_reason
	if members.size() not in [1,2]: return "PARTY FULL"
	var low:=int(c.get("elo",650))
	var high:=low
	for raw in members:
		var id := str(raw)
		if Dialogue.minute(c)<int(npc_party_review(c,id).get("until",0)): return "Этот игрок пока не хочет снова играть с тобой."
		var p:=contact_profile(c,id)
		if p.is_empty(): return "NO AVAILABLE NPC PARTY"
		low=mini(low,int(p["elo"]))
		high=maxi(high,int(p["elo"]))
	if not SharedQueue.LFG.compatible_elo(low,high):
		feedback["notice"]="Разница в пати: %d ELO. Допустимо до %d."%[high-low,SharedQueue.LFG.gap(low)]
		return "PARTY ELO GAP TOO LARGE"
	# Reject an advertisement whose existing members no longer fit one another.
	var people: Array=[]
	for raw in members: people.append(Accounts.owner(c,str(raw)))
	if not SharedQueue.LFG._valid_group(people): return "NO AVAILABLE NPC PARTY"
	var s := Social.social(c)
	var original: Dictionary = s["requeue_until"]
	var temporary := original.duplicate()
	var now := Dialogue.minute(c)
	for raw in members:
		var id := str(raw)
		if not id in s["friends"]: temporary[id]=now+120
	s["requeue_until"]=temporary
	var reason := validate_party(c,members)
	if reason.is_empty():
		for raw in members:
			var id := str(raw)
			reason=party_invite_reason(c,id,true,s)
			# Public presence already checked the current routine and DM. A
			# future AIM reservation can still prevent the actual ranked invite.
			if reason.is_empty() and Activity.cup_overlaps(Accounts.owner(c,id),int(c.get("day",1)),int(c.get("calendar",{}).get("minute",Social.queue_hour(c)*60)),Activity.CUP_FACEIT_RESERVE):
				reason="PLAYER UNAVAILABLE"
				feedback["notice"]="Участник уже занят на время матча."
			if not reason.is_empty(): break
	s["requeue_until"]=original
	if reason=="PARTY INVITE COOLDOWN": _lfg_retry_notice(c,s,members,now,feedback)
	return reason

static func join_party_preview(c: Dictionary,members: Array,public_lfg: bool = true) -> Dictionary:
	var reason := join_party_reason(c,members,public_lfg)
	if not reason.is_empty(): return {"reason":reason,"chance":0.0,"members":[]}
	var s := Social.social(c)
	var overall := 1.0
	var respect := 0
	var rows: Array=[]
	for raw in members:
		var id := str(raw)
		var p := Accounts.primary_profile(contact_profile(c,id))
		if p.is_empty(): return {"reason":"NO AVAILABLE NPC PARTY","chance":0.0,"members":[]}
		var factors:=_lfg_factors(c,s,id,members)
		var chance:=1.0 if Presence.paid_partner(c,id) else float(factors.get("chance",0.0))
		overall*=chance
		if id==str(members[0]): respect=int(factors.get("respect",0))
		# Expose the published FACEIT profile, not private reasons or the owner.
		var encounters:=int(s["shared_matches"].get(id,{}).get("played",0))+int(s["rivals"].get(id,{}).get("played",0))
		rows.append({"id":id,"name":str(p.get("name","")),"friend":id in s["friends"],"encounters":encounters,
			"elo":int(p["elo"]),"elo_gap":_gap(c,p),"chance":chance})
	return {"reason":"","chance":clampf(overall,0.0,1.0),"members":rows,"respect":respect}

static func request_join_party(c: Dictionary, members: Array,public_lfg: bool = true,feedback: Dictionary = {}) -> String:
	var preview := join_party_reason(c,members,public_lfg,feedback)
	if not preview.is_empty():
		return preview
	# Check everyone before recording any vote/cooldown. This transaction
	# is synchronous and guards the same routine as the old per-member call.
	var day:=int(c.get("day",1))
	var minute:=int(c.get("calendar",{}).get("minute",Social.queue_hour(c)*60))
	for raw in members:
		if not Online.available(c,str(raw),day,minute):
			feedback["notice"]="Участник пати сейчас недоступен."
			return "PLAYER UNAVAILABLE"
	var s := Social.social(c)
	var old_guests: Dictionary = s["requeue_until"].duplicate(true)
	var now := Dialogue.minute(c)
	for raw in members:
		var id := str(raw)
		if not id in s["friends"]:
			s["requeue_until"][id] = now+120
	var reason := validate_party(c,members)
	if reason.is_empty():
		for raw in members:
			var id := str(raw)
			var accepted := request_party(c,id,true,false,false,not id in s["friends"],false,true,members,feedback)
			if accepted != "PARTY INVITATION ACCEPTED":
				reason = accepted
				break
	if not reason.is_empty():
		s["requeue_until"] = old_guests
		return reason
	return "JOINED NPC PARTY"

# Candidate consent remains identical to ordinary party admission. No
# outgoing initiative is credited to the player for a captain's invite.
static func request_npc_led_recruit(c: Dictionary,id: String,members: Array) -> String:
	if members.size()!=1 or id in members: return "PARTY FULL"
	if not SharedQueue.LFG.can_recruit(c,id,members): return "PLAYER UNAVAILABLE"
	var now:=Dialogue.minute(c)
	if now<int(npc_party_review(c,id).get("until",0)): return "PARTY INVITATION DECLINED"
	var s:=Social.social(c)
	var old_guests: Dictionary=s["requeue_until"].duplicate()
	var cold: bool=not (id in s["friends"])
	if cold: s["requeue_until"][id]=now+180
	var proposed:=members.duplicate()
	proposed.append(id)
	var reason:=validate_party(c,proposed)
	if reason.is_empty():
		reason=request_party(c,id,Online.available(c,id,int(c.get("day",1)),int(c.get("calendar",{}).get("minute",0))),false,false,cold,false,true,members)
	if reason!="PARTY INVITATION ACCEPTED": s["requeue_until"]=old_guests
	return reason

static func queue_party_reason(c: Dictionary, party: Array) -> String:
	if party.size()>PARTY_LIMIT: return "PARTY TOO LARGE"
	var contract: Dictionary=c.get("darknet_service",{}).get("active",{})
	var helper:=str(contract.get("helper_account",""))
	if not helper.is_empty() and Accounts.active_id(c)==str(contract.get("slot","")) and not helper in party:
		return "Для совместного буста нужен согласованный напарник в пати."
	return validate_party(c,party)

static func validate_party(c: Dictionary, party: Array, incoming_id: String = "") -> String:
	if party.size() > PARTY_LIMIT:
		return "PARTY FULL"
	var owners := {}
	var low := int(c.get("elo",650))
	var high := low
	for raw in party:
		var id := str(raw)
		var reason := Presence.party_reason(c,id,id == incoming_id)
		if not reason.is_empty():
			return reason
		var owner := Accounts.owner_id(id)
		if owners.has(owner):
			return "DUPLICATE PLAYER"
		owners[owner] = true
		var elo := int(contact_profile(c,id)["elo"])
		low = mini(low,elo)
		high = maxi(high,elo)
	if not NPCParties.rating_compatible(low,high):
		# A current professional teammate is a roster-approved exception;
		# unrelated mixed-rank stacks still need earned friendship and consent.
		var s := Social.social(c)
		var allowed := true
		for raw in party:
			var member_id := str(raw)
			if not Social._current_team_mate(c,member_id) and not mixed_friend_day(c,s,member_id):
				allowed = false
				break
		if not allowed:
			return "PARTY ELO GAP TOO LARGE"
	return ""
