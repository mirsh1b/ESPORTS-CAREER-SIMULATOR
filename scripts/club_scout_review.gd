extends RefCounted

# A review lives only for the current recruitment decision. It does not own
# matches, reroll results, or save pointers to account, club or LINK ledgers.
# The same report and grade are used for applicants and incumbents.
const Dossier = preload("res://scripts/identity_pro_dossier.gd")
const Staff = preload("res://scripts/club_scout_staff.gd")
const Roles = preload("res://scripts/role_system.gd")
const Plan = preload("res://scripts/club_role_plan.gd")
const TIERS := ["T3","T2","T1"]
const DAYS := 56
const OFFICIAL_WINDOW := 288
const RANKED_WINDOW := 20
const TARGETS := [1500.0,2250.0,3100.0]

static func _number(x: Variant) -> bool:
	return (x is int or x is float) and is_finite(float(x))

# One bounded pass over the already settled official archive. The standard
# identity validator rejects duplicate participants, broken scores and rows.
# No prehistory, scheduled fixture, trial, training session or cold-page load.
static func window(c: Dictionary,day: int) -> Dictionary:
	var pro: Dictionary={}
	var maps: Variant=c["pro_stats"].get("maps",[]) if c.get("pro_stats") is Dictionary else []
	if maps is Array and not maps.is_empty():
		var recent: Array=maps.slice(maxi(0,maps.size()-OFFICIAL_WINDOW))
		var settled:=Dossier.valid_maps({"day":day,"pro_stats":{"maps":recent}})
		settled.reverse()
		for event in settled:
			if event.has("prehistory_id") or bool(event.get("trial",false)) or str(event["event"]).to_upper() in ["TRIAL","TRAINING","PRACTICE"]: continue
			if int(event["day"])<maxi(1,day-DAYS+1): continue
			var division:=TIERS.find(str(event["tier"]))
			var elo: Dictionary=event.get("faceit_elo",{}) if event.get("faceit_elo") is Dictionary else {}
			var opposition:=[0.0,0.0]
			var count:=[0,0]
			for line in event["rows"]:
				var value: Variant=elo.get(str(line[0]))
				if not _number(value) or float(value)<100.0: continue
				var side:=int(line[2])
				opposition[side]+=float(value)
				count[side]+=1
			for line in event["rows"]:
				var id:=str(line[0])
				if not pro.has(id): pro[id]=[]
				var records: Array=pro[id]
				if records.size()>=16: continue
				var other:=1-int(line[2])
				var strength:=float(opposition[other])/float(count[other]) if int(count[other])>=3 else 0.0
				records.append([int(event["day"]),float(line[9]),str(line[10]),strength,division])
	var archive: Dictionary=c.get("profile_match_archive",{}) if c.get("profile_match_archive") is Dictionary else {}
	var cards: Variant=archive.get("maps",{})
	var stamps: Variant=archive.get("identity_by_match",{})
	return {"day":day,"official":pro,"cards":cards if cards is Dictionary else {},
		"stamps":stamps if stamps is Dictionary else {},"sides":{},"reports":{}}

# Validate each hot FACEIT card once. Keep references to its own rows only
# in this pass; private owner stamps never become a public card or a report.
static func _ranked_card(w: Dictionary,key: String) -> Dictionary:
	var known: Dictionary=w["sides"]
	if known.has(key): return known[key]
	known[key]={}
	var card: Variant=w["cards"].get(key)
	if not card is Dictionary or not card.get("scoreboard") is Array or card["scoreboard"].size()!=10: return {}
	if not _number(card.get("day")) or not _number(card.get("our_score")) or not _number(card.get("enemy_score")): return {}
	var a:=int(card["our_score"])
	var b:=int(card["enemy_score"])
	if a<0 or b<0 or a==b: return {}
	var members: Dictionary={}
	var sides:=[0,0]
	var sums:=[0.0,0.0]
	var count:=[0,0]
	for row in card["scoreboard"]:
		if not row is Dictionary or row.get("team") not in [0,1] or not _number(row.get("rating")): return {}
		var id:=str(row.get("id",""))
		if id.is_empty() or members.has(id) or float(row["rating"])<0.0: return {}
		var team:=int(row["team"])
		members[id]=row
		sides[team]+=1
		if _number(row.get("elo_before")) and float(row["elo_before"])>=100.0:
			sums[team]+=float(row["elo_before"])
			count[team]+=1
	if sides!=[5,5]: return {}
	for i in range(2):
		sums[i]=float(sums[i])/float(count[i]) if int(count[i])>=3 else 0.0
	known[key]={"day":int(card["day"]),"members":members,"strength":sums,
		"rounds":a+b,"winner":0 if a>b else 1}
	return known[key]

# FACEIT is oldest-first, while official reports are newest-first. Weights
# shrink towards neutral for sparse samples, and form uses the actual dates.
static func report(w: Dictionary,p: Dictionary) -> Dictionary:
	var id:=str(p.get("id",""))
	if w["reports"].has(id): return w["reports"][id]
	var day:=int(w["day"])
	var official: Array=w["official"].get(id,[])
	var history: Array=p.get("history",[]) if p.get("history") is Array else []
	var sum:=0.0
	var sum_sq:=0.0
	var weight:=0.0
	var hot:=0.0
	var recent:=0.0
	var context_sum:=0.0
	var context_n:=0.0
	var by_role: Dictionary={}
	var role_sum: Dictionary={}
	var seen: Dictionary={}
	var ranked:=0
	var cutoff:=maxi(1,day-DAYS+1)
	for i in range(history.size()-1,maxi(-1,history.size()-RANKED_WINDOW-1),-1):
		var row: Variant=history[i]
		if not row is Dictionary or row.has("prehistory_id") or bool(row.get("trial",false)): continue
		if not _number(row.get("day")) or not _number(row.get("rating")) or float(row["rating"])<0.0: continue
		var at:=int(row["day"])
		if at<cutoff or at>day or not _number(row.get("rounds")) or int(row["rounds"])<=0 or not row.has("won"): continue
		# A bought or reassigned account must not make its previous matches
		# evidence for the new person. Never expose ownership or any stamp.
		var key:=str(row.get("profile_match_id",""))
		if key.is_empty() or seen.has(key) or str(row.get("id",""))!=id or row.get("team") not in [0,1]: continue
		var card:=_ranked_card(w,key)
		if card.is_empty() or int(card["day"])!=at or int(card["rounds"])!=int(row["rounds"]): continue
		var stamp: Variant=w["stamps"].get(key)
		if stamp is Dictionary and not stamp.is_empty():
			var person: Variant=stamp.get(id)
			if not person is Dictionary or person.get("operator_id")!=id or person.get("owner_id",id) not in [id,""]: continue
		var side:=int(row["team"])
		var member: Dictionary=card["members"].get(id,{})
		if member.is_empty() or int(member["team"])!=side or bool(row["won"])!=(int(card["winner"])==side): continue
		if absf(float(member["rating"])-float(row["rating"]))>0.01: continue
		seen[key]=true
		var opp:=float(card["strength"][1-side])
		if opp>0.0:
			context_sum+=opp
			context_n+=1.0
		var role:=str(row.get("role",""))
		var value:=clampf(float(row["rating"]),0.0,2.0)
		if role in Roles.ROLES:
			by_role[role]=int(by_role.get(role,0))+1
			role_sum[role]=float(role_sum.get(role,0.0))+value
		sum+=value
		sum_sq+=value*value
		weight+=1.0
		ranked+=1
		if at>=day-9 and ranked<=5:
			hot+=value
			recent+=1.0
	var tier_sum:=0
	var tiers:=0
	var recent_pro:=0
	for entry in official:
		var value:=clampf(float(entry[1]),0.0,2.0)
		sum+=value*1.6
		sum_sq+=value*value*1.6
		weight+=1.6
		if int(entry[0])>=day-9 and recent_pro<3:
			recent_pro+=1
			hot+=value*1.6
			recent+=1.6
		var role:=str(entry[2])
		if role in Roles.ROLES:
			by_role[role]=int(by_role.get(role,0))+1
			role_sum[role]=float(role_sum.get(role,0.0))+value
		if float(entry[3])>0.0:
			context_sum+=float(entry[3])*1.6
			context_n+=1.6
		if int(entry[4])>=0:
			tier_sum+=int(entry[4])
			tiers+=1
	var mean:=sum/weight if weight>0.0 else 1.0
	var spread:=sqrt(maxf(0.0,sum_sq/weight-mean*mean)) if weight>0.0 else 0.0
	var trend:=(hot/recent-mean)*minf(1.0,recent/5.0) if recent>0.0 else 0.0
	var summary:={"samples":ranked+official.size(),"pro":official.size(),"ranked":ranked,
		"mean":mean,"spread":spread,"trend":trend,"confidence":weight/(weight+8.0),
		"opposition":context_sum/context_n if context_n>0.0 else 0.0,
		"context_n":context_n,"division":float(tier_sum)/float(tiers) if tiers>0 else -1.0,
		"by_role":by_role,"role_sum":role_sum,"preferred":Plan.preferred(p),"grades":{}}
	w["reports"][id]=summary
	return summary

# ELO is a smooth, bounded piece of evidence, never a pass/fail condition.
# Confirmed team play can outweigh it. A specialty shifts how a scout reads
# the SAME evidence, not the applicant's stats, account or competitive skill.
static func grade(w: Dictionary,p: Dictionary,role: String,tier: int,tag: String="") -> float:
	var r:=report(w,p)
	# Cache the common evaluation and the four specialists' interpretations.
	# Several clubs may compare the same free agent during a market window.
	var style:=int(Staff.STAFF[tag][1])+1 if Staff.STAFF.has(tag) else 0
	var grades: Dictionary=r["grades"]
	if not grades.has(role): grades[role]={}
	if grades[role].has(tier): return float(grades[role][tier][style])
	var skills: Dictionary=p["role_skills"] if p.get("role_skills") is Dictionary else {}
	var mastery:=float(skills.get(role,p.get("skill",0.0)))
	var skill:=float(p.get("skill",mastery))
	var base:=mastery*0.52+skill*0.23
	var target:=float(TARGETS[tier])
	var ladder:=tanh((float(p.get("elo",0))-target)/850.0)
	var confidence:=float(r["confidence"])
	var form:=clampf((float(r["mean"])-1.0)*28.0,-11.0,11.0)
	var consistency:=clampf((0.23-float(r["spread"]))*14.0,-5.0,2.5)
	var trend:=clampf(float(r["trend"])*19.0,-4.0,4.0)
	var pressure:=tanh((float(r["opposition"])-target)/800.0)*minf(1.0,float(r["context_n"])/8.0)
	var official:=minf(1.0,float(r["pro"])/10.0)
	var level:=clampf(float(r["division"])-float(tier)+0.75,-1.0,1.0) if float(r["division"])>=0.0 else 0.0
	var played:=int(r["by_role"].get(role,0))
	var practiced:=minf(1.0,float(played)/8.0)
	var average:=float(r["role_sum"].get(role,0.0))/float(maxi(1,played))
	var on_role:=clampf((average-float(r["mean"]))*16.0,-3.0,3.0)*practiced
	var fit:=1.0 if r["preferred"]==role else (-1.0 if Plan.qualified(p,role) else -5.0)
	var proof:=confidence*(form+consistency+trend+pressure*5.0+practiced*2.0+on_role)
	# Top teams take more convincing: an unverified skill estimate must
	# not routinely displace a player with a long, strong match record.
	var uncertainty:=(1.0-confidence)*(6.0+float(tier)*4.0)
	var experience:=official*(2.0+level*3.0)-(1.0-official)*float(tier)*1.5
	var estimate:=base+14.0+ladder*8.0+proof+experience+fit-uncertainty
	var grades_for_tier:=[0.0,consistency*0.75,practiced*2.0+clampf((mastery-skill)*0.2,-2.0,2.0),
		trend*0.85,pressure*1.8+official*level]
	for i in range(grades_for_tier.size()):
		grades_for_tier[i]=clampf(estimate+confidence*float(grades_for_tier[i]),0.0,100.0)
	grades[role][tier]=grades_for_tier
	return float(grades_for_tier[style])

# Keep a recap of the actual weekly search. Count a person once per club,
# even if the club compared them for more than one role. No shortlist,
# account IDs or individual scores are published in LINK.
static func observe(w: Dictionary,p: Dictionary,role: String) -> void:
	if not w.has("work"): return
	var work: Dictionary=w["work"]
	if not role in work["roles"]: work["roles"].append(role)
	var id:=str(p.get("id",""))
	if id.is_empty() or work["ids"].has(id): return
	work["ids"][id]=true
	var r:=report(w,p)
	if int(r["samples"])>0: work["with_maps"]+=1
	if int(r["pro"])>0: work["with_official"]+=1

static func finish_club(w: Dictionary,b: Dictionary) -> void:
	var work: Dictionary=w["work"]
	b["scout_activity_v1"]={"day":w["day"],"roles":work["roles"].duplicate(),
		"candidates":work["ids"].size(),"with_maps":work["with_maps"],"with_official":work["with_official"]}
	w.erase("work")

static func squad(w: Dictionary,b: Dictionary,index: Dictionary) -> Dictionary:
	var best: Dictionary={}
	var count: Dictionary={}
	var total:=0.0
	var n:=0
	var roster: Array=b.get("roster",[])
	var signed: Dictionary=w.get("signed",{})
	if not signed.is_empty() and signed.get("tag")==b.get("tag") and not roster.any(func(d): return d.get("id")=="you"):
		roster=roster.duplicate()
		roster.append(signed)
	for deal in roster:
		var role:=str(deal.get("role",""))
		var p: Dictionary=deal.get("member",{}) if deal.get("id")=="you" else index.get(str(deal.get("id","")),{})
		if p.is_empty() or role not in Roles.ROLES: continue
		var value:=grade(w,p,role,int(b["tier"]),str(b["tag"]))
		best[role]=maxf(float(best.get(role,0.0)),value)
		count[role]=int(count.get(role,0))+1
		total+=value
		n+=1
	return {"best":best,"count":count,"mean":total/float(n) if n>0 else 0.0,"size":n}

# A real gap lowers the reference level; the team can still field emergency
# cover below it. A third player for an already covered role needs to improve it.
static func reference(squad_report: Dictionary,role: String) -> float:
	var count:=int(squad_report["count"].get(role,0))
	if int(squad_report["size"])<5 and count==0: return 0.0
	var baseline:=float(squad_report["mean"])-(10.0 if count==0 else 6.0)
	var rival:=float(squad_report["best"].get(role,0.0))
	return maxf(baseline,rival+(2.0 if count>=2 else -7.0))

# A dated, private explanation for the applicant, never an agreement to sign.
# The same staff member also compares NPC applicants with the same squad.
static func decision(w: Dictionary,b: Dictionary,index: Dictionary,p: Dictionary,alternative: Dictionary={},trial_mean: float=-1.0,fixed_role: String="") -> Dictionary:
	var tag:=str(b.get("tag",""))
	var scout:=Staff.for_club(tag)
	var tier:=int(b.get("tier",-1))
	var role:=fixed_role if not fixed_role.is_empty() else str(p.get("preferred_role",""))
	if scout.is_empty() or tier<0 or tier>=TIERS.size() or role not in Roles.ROLES: return {}
	var team:=squad(w,b,index)
	var own:=grade(w,p,role,tier,tag)
	var rival:=float(team["best"].get(role,0.0))
	var other:=grade(w,alternative,role,tier,tag) if not alternative.is_empty() else 0.0
	var coverage:=int(team["count"].get(role,0))
	var baseline:=reference(team,role)
	if coverage>0 and other>0.0: baseline=maxf(baseline,other-12.0)
	var confirmed:=report(w,p)
	var delta:=clampf((trial_mean-1.0)*25.0,-8.0,8.0) if trial_mean>=0.0 else 0.0
	var margin:=own+delta-baseline
	var approved:=Plan.qualified(p,role) and margin>=0.0
	var reason:="По нашей оценке, ты подходишь на эту роль."
	if not Plan.qualified(p,role): reason="Роль изменилась, а опыта на прежней позиции пока не хватает."
	elif not approved:
		if int(confirmed["samples"])<8: reason="Пока мало свежих карт, чтобы уверенно сравнить тебя с составом."
		elif float(confirmed["spread"])>0.32: reason="Сильные карты есть, но от матча к матчу результат слишком скачет."
		elif float(confirmed["trend"])< -0.08: reason="Последние результаты слабее, чем в начале серии."
		elif coverage>=2: reason="На позиции уже есть конкуренция, пока не видим усиления."
		elif tier>0 and int(confirmed["pro"])<4: reason="Хотим увидеть больше официальных карт против сильных соперников."
		else: reason="По текущей форме и опыту на роли ты пока уступаешь другим кандидатам."
	elif coverage==0: reason="В составе есть пробел на твоей позиции. Твой профиль подходит."
	elif float(confirmed["trend"])>0.08: reason="У тебя заметно выросла форма на последних картах."
	elif float(confirmed["spread"])<0.20 and int(confirmed["samples"])>=8:
		reason="Результаты держатся на дистанции. Это хороший аргумент в твою пользу."
	return {"version":2,"day":int(w["day"]),"role":role,"scout_id":scout["id"],"scout_name":scout["name"],
		"coverage":coverage,"samples":int(confirmed["samples"]),"pro":int(confirmed["pro"]),
		"rating":snappedf(float(confirmed["mean"]),0.01),"reason":reason,"approved":approved,
		"gap":snappedf(own-rival,0.1),"margin":snappedf(margin,0.1),
		"need":margin+(10.0 if coverage==0 else -2.0*float(coverage)),
		"direct":approved and margin>=2.0 and int(confirmed["samples"])>=8 and (tier==0 or int(confirmed["pro"])>0)}

static func remember(s: Dictionary,tag: String,fit: Dictionary) -> void:
	if fit.is_empty() or not Staff.STAFF.has(tag): return
	if not s.get("club_scout_notes_v1") is Dictionary: s["club_scout_notes_v1"]={}
	# One latest assessment per current club; no history growth per match.
	s["club_scout_notes_v1"][tag]=fit.duplicate()
