extends RefCounted

const Vacancy=preload("res://scripts/club_scout_vacancy.gd")
const Scouts=preload("res://scripts/club_scout_staff.gd")
const Contacts=preload("res://scripts/faceit_npc_contacts.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Injuries=preload("res://scripts/player_injuries.gd")
const MAPS=3
const REFERRAL_MAPS:=5
const REFERRAL_RATING:=1.15

# Use the applicant's performance alongside this particular teammate.
# Older shared histories may have a total but no separate rated count.
static func referral_form(games: Dictionary) -> bool:
	var played:=int(games.get("played",0))
	var rated:=int(games.get("our_rated",played))
	if rated<REFERRAL_MAPS or rated>played: return false
	var total:=float(games.get("our_rating_sum",0.0))
	return is_finite(total) and total+0.000001>=REFERRAL_RATING*rated

# Only a teammate with recent first-hand experience can vouch for a player.
# A referral changes priority, never the scouting threshold or the payroll.
static func recommendations(c: Dictionary,b: Dictionary,by_uid: Dictionary,index: Dictionary,day: int) -> Dictionary:
	var referrals: Dictionary={}
	for deal in b.roster:
		var mate: Dictionary=index.get(deal.id,{})
		if mate.is_empty(): continue
		for id in Contacts.slots(c,mate,by_uid,day):
			if referrals.has(id) or not index.has(id): continue
			var link:=Contacts.row(c,mate,index[id],day)
			if link.status=="FORMER" or link.tension>=30 or link.trust<55: continue
			if link.games>=2 and day-int(link.last_day)<=28:
				referrals[id]={"id":mate.id,"name":mate.name}
	return referrals

static func recommend_human(c: Dictionary,b: Dictionary) -> Dictionary:
	if Accounts.active_id(c)!="main" or not Accounts.signed_in(c): return {}
	var social: Dictionary=c.get("faceit_social",{})
	for deal in b.roster:
		var id:=str(deal.id)
		if id in social.get("blocked",[]): continue
		var games: Dictionary=social.get("shared_matches",{}).get(id,{})
		var n:=int(games.get("played",0))
		if games.get("recent",[]).is_empty() or int(c.day)-int(games.recent.back().get("day",0))>28: continue
		if not referral_form(games) or int(games.get("conflicts",0))*3>=n: continue
		if int(games.get("wins",0))*2<n: continue
		var person:=Accounts.owner(c,id)
		if person.is_empty() or "you" in Contacts.social(person).get("blocked",[]): continue
		if load("res://scripts/link_faceit_connections.gd")._link_restricted(c,"you",id): continue
		return {"recommended_by":id,"recommended_name":person.name}
	return {}

static func available(b: Dictionary,p: Dictionary,day: int) -> bool:
	if b.has("tryout"): return false
	var last: Dictionary=b.get("last_tryout",{})
	if last.get("id")==p.id and day-int(last.get("closed",0))<21: return false
	var life: Dictionary=p.get("career_life",{})
	return str(life.get("mix","")).is_empty() and str(life.get("club","")).is_empty()

static func propose(_c: Dictionary,b: Dictionary,w: Dictionary,p: Dictionary,role: String,gap: float) -> void:
	if gap>Vacancy.TRIAL_RANGE or not available(b,p,int(w.day)): return
	var member: Dictionary=w.get("referrals",{}).get(p.id,{})
	var scout:=Scouts.for_club(b.tag)
	if scout.is_empty(): return
	# Prefer a promising rookie among eligible trials. Keep the actual gap for signing.
	var interest:=preload("res://scripts/club_scout_review.gd").youth_interest(p,int(b.tier),int(p.get("career_life",{}).get("pro_maps",0)))
	w.tryout_offers.append({"tag":b.tag,"id":p.id,"name":p.name,"role":role,
		"scout":scout.name,"scout_id":scout.id,"sponsor":member.get("name",scout.name),
		"sponsor_id":member.get("id",scout.id),"priority":(2.0 if not member.is_empty() else 0.0)-gap+interest,
		"gap":maxf(0.0,gap),"issued":w.day,"expires":w.day+14,"maps":[]})

static func _vacant(c: Dictionary,b: Dictionary,t: Dictionary,day: int) -> bool:
	var opening:=Vacancy.position(Vacancy.plan(c,b,day),t.role)
	return not opening.is_empty() and opening.kind!="RENEW"

# Resolve competition only after the weekly pass. A signed contract wins
# over an unpaid tryout. A free agent visits one club at a time.
static func invite(c: Dictionary,s: Dictionary,w: Dictionary,pool: Array) -> void:
	var market=load("res://scripts/club_market.gd")
	var free: Dictionary={}
	for p in pool: free[p.id]=p
	var booked: Dictionary={}
	for b in s.clubs.values():
		if not b.has("tryout"): continue
		var t: Dictionary=b.tryout
		if not free.has(t.id) or not _vacant(c,b,t,w.day):
			_close(b,"Вакансия закрыта",w.day)
		else: booked[t.id]=true
	# A player can attend only one tryout. Resolve higher-division offers
	# first, with the scout's ranking and affordability deciding each seat.
	w.tryout_offers.sort_custom(func(a,b):
		var first:=int(s.clubs[a.tag].tier)
		var second:=int(s.clubs[b.tag].tier)
		if first!=second: return first>second
		return a.priority>b.priority if a.priority!=b.priority else str(a.tag)<str(b.tag))
	for t in w.tryout_offers:
		var b: Dictionary=s.clubs[t.tag]
		if b.has("tryout") or booked.has(t.id) or not free.has(t.id) or w.taken.has(t.id): continue
		if not _vacant(c,b,t,w.day): continue
		var daily: int=market.salary_quote(free[t.id],b.tier,t.role,b.cash)
		if not market.affordable(c,t.tag,daily): continue
		b["tryout"]=t
		preload("res://scripts/match_controller_rules.gd").milestone(free[t.id],"INVITE",w.day)
		booked[t.id]=true

static func _close(b: Dictionary,decision: String,day: int) -> void:
	b.tryout["closed"]=day
	b.tryout["decision"]=decision
	b["last_tryout"]=b.tryout
	b.erase("tryout")

static func review(c: Dictionary,s: Dictionary,b: Dictionary,w: Dictionary,pool: Array,index: Dictionary) -> bool:
	if not b.has("tryout"): return false
	var t: Dictionary=b.tryout
	var p: Dictionary=index.get(t.id,{})
	if p.is_empty() or not pool.has(p) or w.taken.has(t.id) or not _vacant(c,b,t,w.day):
		_close(b,"Вакансия закрыта",w.day)
		return false
	if t.maps.size()<MAPS:
		if int(w.day)>=int(t.expires): _close(b,"Недостаточно карт",w.day)
		return false
	var total:=0.0
	for m in t.maps: total+=float(m.rating)
	t["rating"]=total/MAPS
	if t.rating<1.0 or Vacancy.trial_shift(t.rating)<float(t.gap):
		preload("res://scripts/match_controller_rules.gd").milestone(p,"FAIL",w.day)
		_close(b,"Не прошёл просмотр",w.day)
		return false
	if Injuries.blocked(p,w.day):
		if w.day>=t.expires: _close(b,"Травма",w.day)
		return false
	var review:=preload("res://scripts/club_scout_review.gd")
	if not review.signing_standard(w,review.report(w,p),int(b.tier),str(b.tag)):
		_close(b,"Недостаточно сильные результаты на официальных картах",w.day)
		return false
	var signed: bool=load("res://scripts/club_market.gd")._sign_pick(c,s,b,{"person":p,"role":t.role},pool,w)
	_close(b,"Подписан" if signed else "Нет бюджета",w.day)
	return signed

static func valid(c: Dictionary,team: Dictionary,day: int) -> bool:
	var t: Dictionary=c.get("club_market",{}).get("clubs",{}).get(team.key,{}).get("tryout",{})
	if not t.is_empty() and preload("res://scripts/mix_commitment.gd").protected_ids(c,day).has(t.id): return false
	if t.is_empty() or t.maps.size()>=MAPS or day<int(t.issued) or day>=int(t.expires): return false
	if team.get("trial_id")!=t.id or team.get("issued")!=t.issued or team.roles.get(t.id)!=t.role: return false
	var p:=Accounts.owner(c,t.id)
	if p.is_empty() or p.has("retired_day") or Injuries.blocked(p,day): return false
	var life: Dictionary=p.get("career_life",{})
	return str(life.get("club","")).is_empty() and str(life.get("mix","")).is_empty()

static func visiting(c: Dictionary,base: Dictionary,day: int) -> Dictionary:
	var t: Dictionary=c.get("club_market",{}).get("clubs",{}).get(base.key,{}).get("tryout",{})
	if t.is_empty() or t.id in base.ids: return base
	for id in base.ids:
		if id=="you" or base.roles[id]!=t.role: continue
		var team:=base.duplicate(true)
		team["trial_id"]=t.id
		team["issued"]=t.issued
		team.ids[team.ids.find(id)]=t.id
		team.roles.erase(id)
		team.roles[t.id]=t.role
		if not valid(c,team,day): return base
		team["fallback"]=base
		return team
	return base

static func record(c: Dictionary,team: Dictionary,side: int,result: Dictionary,day: int) -> void:
	if not team.has("trial_id") or not valid(c,team,day): return
	var t: Dictionary=c.club_market.clubs[team.key].tryout
	var minute:=int(result.get("start_minute",-1))
	if minute<0 or t.maps.any(func(m):return m.day==day and m.minute==minute): return
	for row in result.scoreboard:
		if row.team!=side or row.id!=t.id or row.role!=t.role: continue
		t.maps.append({"day":day,"minute":minute,"map":result.map,"rating":row.rating,
			"kills":row.kills,"deaths":row.deaths,"won":bool(result.won)==(side==0)})
		return
