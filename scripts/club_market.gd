extends "res://scripts/club_market/common.gd"

const Tryouts = preload("res://scripts/club_tryouts.gd")
const Lineup = preload("res://scripts/club_market/lineup.gd")
const Transfers = preload("res://scripts/club_market/transfers.gd")

# A normal paid move requires a meaningful spell at the current club.
# Renewals do not reset this clock. Legacy saves use the existing joined date.
static func transfer_eligible(p: Dictionary, deal: Dictionary, day: int, tier: int) -> bool:
	if not pro_age_eligible(p,day): return false
	var life: Dictionary = p.get("career_life",{})
	var joined := int(deal.get("signed_day",life.get("joined",day)))
	return day-joined >= CONTRACT_DAYS[clampi(tier,0,2)]

# An expiring first deal or a blocked path to the starting five can
# open talks early. Protect the full settling period after a paid move.
static func move_reason(p: Dictionary,d: Dictionary,day: int,source: int,target: int,other_maps: int) -> String:
	if source>target or not pro_age_eligible(p,day) or day>=int(d.end): return ""
	if day<int(p.get("paid_move_lock_until",0)): return ""
	var joined:=int(d.get("signed_day",p.get("career_life",{}).get("joined",day)))
	var short_term:=int(d.end)-day<=14
	var reserve:=other_maps>=6 and int(d.get("maps",0))*2<other_maps
	if not transfer_eligible(p,d,day,source):
		if (day-joined)*2<int(CONTRACT_DAYS[source]): return ""
		if not short_term and not (reserve and target>source): return ""
	if short_term: return "EXPIRING"
	if reserve: return "ROTATION"
	return "PROMOTION" if target>source else "UPGRADE"

# Resolve both sides in the weekly market pass. A bidder has a hard
# 14-day payroll reserve. The player can refuse the new wage, and a
# seller can reject the bid or counter up to the contractual buyout.
static func negotiate_move(d: Dictionary,day: int,source: int,target: int,reason: String,quote: int,available: int,gain: float) -> Dictionary:
	if reason.is_empty() or available<=0 or gain<=0.0: return {}
	var wage:=int(d.daily)
	var demand:=ceili(wage*(1.12 if source==target and reason!="ROTATION" else 1.03))
	var daily:=maxi(quote,demand)
	if daily>ceili(quote*1.25): return {}
	var cap:=int(d.buyout)
	if cap<=0: return {}
	var remaining:=clampf(float(int(d.end)-day)/float(CONTRACT_DAYS[source]),0.0,1.0)
	var floor_ratio:=0.40+0.60*remaining
	if reason=="ROTATION": floor_ratio*=0.80
	var minimum:=maxi(1,ceili(cap*floor_ratio))
	var budget:=mini(available-14*daily,roundi(daily*clampf(24.0+gain*2.0,24.0,45.0)))
	if budget<minimum: return {}
	var bid:=mini(budget,roundi(cap*(0.33+0.45*remaining)))
	var fee:=mini(cap,maxi(bid,minimum))
	return {"daily":daily,"fee":fee,"initial_bid":bid,"previous_daily":wage,"reason":reason,"role":d.role,
		"duration":CONTRACT_DAYS[target],"counter":fee>bid or daily>quote}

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
		var candidate:=Lineup._find_candidate(pool,role,tier,minimum,c,w,tag,0,row,Vacancy.invite_floor(anchor_grade,minimum))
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
	if Staff.is_staff(id) or w["taken"].has(id) or MixTerm.protected_ids(c,day).has(id): return false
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
	var pool := Lineup.free_agents(c,false)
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
		Lineup._consider_candidate(reports,p,"",true)
		Scout.observe(scouting,p,reports)
	scouting.erase("reports")
	s["scouting_v1"]=scouting
	# A player may change employer only once in this market pass.
	# The roster mutates while clubs are visited; without this guard a newly
	# signed reserve can be bought repeatedly by subsequent clubs on the same day.
	var moved_today := {}
	reports["taken"]=moved_today
	reports["tryout_offers"]=[]
	reports["visiting"]={}
	var by_uid:=Tryouts.Contacts.index(c)
	for club_data in s.clubs.values():
		if club_data.has("tryout"): reports.visiting[club_data.tryout.id]=true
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
			var candidate:=Lineup._find_candidate(pool,str(d["role"]),tier,threshold,c,reports,str(tag),int(d["daily"]),succession)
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
		reports["referrals"]=Tryouts.recommendations(c,b,by_uid,index,day)
		var added:=Tryouts.review(c,s,b,reports,pool,index)
		var squad:=Review.squad(reports,b,index)
		var openings:=Vacancy.plan(c,b,day)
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
				var p:=Lineup._find_candidate(pool,role,tier,Review.role_baseline(squad,role),c,reports,str(tag))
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
		elif roster.size()<6 and not added:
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
		var agreed: Dictionary={}
		var available:=int(b.cash)-14*(wage_bill(c,str(tag))+int(OPERATIONS[tier]))
		var targets: Dictionary={}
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
				var other_maps := 0
				for mate in seller["roster"]:
					if mate["role"] == d["role"]:
						same_role += 1
						if mate.id!=d.id: other_maps=maxi(other_maps,int(mate.get("maps",0)))
				if same_role < 2:
					continue
				var p: Dictionary = index.get(str(d["id"]),{})
				if Special.is_identity(str(d.get("id",""))) or (not pro_age_eligible(p,day) or not LinkConnections.npc_pro_linkable(p)) or c.get("tournaments",{}).get("pending_people",{}).has(str(d["id"])) or moved_today.has(str(d["id"])):
					continue
				var reason:=move_reason(p,d,day,int(seller.tier),tier,other_maps)
				if reason.is_empty(): continue
				var target_role:=str(d["role"])
				if Injuries.blocked(p,day) or Transfers._ac_excluded(p): continue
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
				if value<=minimum or gain<=best_value: continue
				if not targets.has(target_role): targets[target_role]=[]
				Review.nominate(targets[target_role],{"id":p.id,"person":p,"deal":d,"origin":other,
					"source":seller.tier,"reason":reason,"need":need},gain,str(tag))
		for target_role in targets:
			var picks: Array=targets[target_role]
			var desk:=Board.transfer_round(reports,b,picks[0][1].need)
			for pick in picks:
				var entry: Dictionary=pick[1]
				var gain:=float(pick[0])
				if not Board.transfer_ready(desk,reports,str(tag),str(entry.id),tier): continue
				if gain<=best_value: continue
				var d: Dictionary=entry.deal
				var quote:=salary_quote(entry.person,tier,target_role,int(b.cash),float(d.form),int(d.maps))
				var terms:=negotiate_move(d,day,int(entry.source),tier,entry.reason,quote,available,gain)
				if terms.is_empty(): continue
				best_value=gain
				best_deal=d
				best_origin=entry.origin
				agreed=terms
		if not best_deal.is_empty():
			var fee := int(agreed.fee)
			s["clubs"][best_origin]["roster"].erase(best_deal)
			outgoing[best_origin] = true
			var bought := best_deal.duplicate(true)
			bought["end"] = day+CONTRACT_DAYS[tier]
			bought["signed_day"] = day
			bought.daily=agreed.daily
			bought.buyout=int(agreed.daily)*35
			bought.maps=0
			bought.form=1.0
			index[bought.id]["paid_move_lock_until"]=bought.end
			roster.append(bought)
			Review.hired(reports,b,index[str(bought["id"])],str(bought["role"]),"TRANSFER")
			moved_today[str(bought["id"])] = true
			Transfers.transfer(c,best_origin,tag,fee)
			_event(s,day,"TRANSFER",str(bought["id"]),best_origin,tag,fee)
			s.news[0]["agreement"]=agreed
		elif not challenger.is_empty():
			_sign_pick(c,s,b,challenger,pool,reports)
		Review.finish_club(reports,b)

	Tryouts.invite(c,s,reports,pool)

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
	used.merge(MixTerm.protected_ids(c,day))
	for p in c.get("faceit_players", []):
		if used.has(p["id"]) or Transfers._ac_excluded(p) or Injuries.blocked(p,day) or (not pro_age_eligible(p,day) or not LinkConnections.npc_pro_linkable(p)) or p.has("retired_day") or str(p.get("npc_category",""))=="ATHLETE" or int(p.get("development", {}).get("age", 25)) >= 35:
			continue
		if Special.is_identity(str(p.get("id",""))) and not Special.accepts_team_offer(p,day,tag):
			continue
		# A future rookie cannot use an emergency vacancy to bypass the real
		# amateur/ranked route. Established pros still qualify as emergency cover.
		if p.has("debut_day") and int(p.get("career_life",{}).get("pro_maps",0))==0:
			if int(p.get("matches",0))<8: continue
		# Prefer a natural replacement; retain the emergency fallback if
		# nobody qualified is available and the club would lose its five.
		if int(b["tier"])==1 and not Review.report(reports,p).t2_access: continue
		var score:=Review.grade(reports,p,role,int(b["tier"]),tag)
		if Review.role_seen(Review.report(reports,p),role): score+=20.0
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
	return Academy.available(p,day) and not Transfers._ac_excluded(p) and not Special.is_identity(str(p["id"])) and str(p.get("npc_category",""))!="ATHLETE" and pro_age_eligible(p,day) and LinkConnections.npc_pro_linkable(p) and not Injuries.blocked(p,day) and Academy.willing(p,day)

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

static func transfer(c: Dictionary, origin: String, destination: String, fee: int) -> void:
	Transfers.transfer(c, origin, destination, fee)

static func competition(c: Dictionary, tag: String, invited_role: String = "") -> Dictionary:
	return Transfers.competition(c, tag, invited_role)

static func _ac_excluded(p: Dictionary) -> bool:
	return Transfers._ac_excluded(p)

static func lineup_context(c: Dictionary,read_only_indices: bool=false) -> Dictionary:
	return Transfers.lineup_context(c, read_only_indices)

static func lineup(c: Dictionary, tag: String, human: bool, unavailable: Callable=Callable(), context: Dictionary={}, planning_only: bool=false) -> Array:
	return Transfers.lineup(c, tag, human, unavailable, context, planning_only)

static func prepare_lobby(lobby: Dictionary, map_name: String) -> void:
	Lineup.prepare_lobby(lobby, map_name)

static func strength(c: Dictionary, tag: String) -> float:
	return Lineup.strength(c, tag)

static func record_map(c: Dictionary, tag: String, board: Array, won: bool, seed_value: int) -> void:
	Lineup.record_map(c, tag, board, won, seed_value)

static func free_agents(c: Dictionary,sort_by_skill: bool=true) -> Array:
	return Lineup.free_agents(c, sort_by_skill)

static func _consider_candidate(w: Dictionary,p: Dictionary,role: String="",from_pool: bool=false) -> void:
	Lineup._consider_candidate(w, p, role, from_pool)

static func _find_candidate(pool: Array,role: String,tier: int,minimum: float,c: Dictionary={},reports: Dictionary={},tag: String="",replacing_daily: int=0,opening: Dictionary={},entry_floor: float=-1.0) -> Dictionary:
	return Lineup._find_candidate(pool, role, tier, minimum, c, reports, tag, replacing_daily, opening, entry_floor)
