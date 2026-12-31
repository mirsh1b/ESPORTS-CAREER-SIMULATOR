extends RefCounted
const EvidenceRules=preload("res://scripts/ranked_match_rules.gd")

# A review lives only for the current recruitment decision. It does not own
# matches, reroll results, or save pointers to account, club or LINK ledgers.
# The same report and grade are used for applicants and incumbents.
const Dossier = preload("res://scripts/identity_pro_dossier.gd")
const Staff = preload("res://scripts/club_scout_staff.gd")
const Method = preload("res://scripts/club_scout_method.gd")
const Desk = preload("res://scripts/club_scout_record.gd")
const Roles = preload("res://scripts/role_system.gd")
const Plan = preload("res://scripts/club_role_plan.gd")
const Vacancy = preload("res://scripts/club_scout_vacancy.gd")
const Board = preload("res://scripts/club_scout_board.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const RosterLookup = preload("res://scripts/roster_lookup.gd")
const T2_RANK_LIMIT := 100
const TIERS := ["T3","T2","T1"]
const DAYS := 56
const OFFICIAL_WINDOW := 288
const RANKED_WINDOW := 20
const TARGETS := [1500.0,2250.0,3100.0]

static func _number(x: Variant) -> bool:
	return (x is int or x is float) and is_finite(float(x))

static func _integer(x: Variant) -> bool:
	if x is int: return x>=-9007199254740991 and x<=9007199254740991
	return x is float and is_finite(x) and absf(x)<=9007199254740991.0 and x==floorf(x)

# One snapshot per scouting pass. Use the same Elo order and NPC accounts
# as the global ladder, but always judge the human on the main account
# whose match cards are checked below, even while playing on an alt.
static func _top_faceit(c: Dictionary,main: Dictionary) -> Dictionary:
	var entries: Array=[]
	for p in Desk._list(c.get("faceit_players")):
		if p is Dictionary and not p.get("faceit_no_account",false) and p.has("id") and _number(p.get("elo")):
			entries.append(p)
	if entries.is_empty(): return {}
	var accounts:=Desk._dict(c.get("faceit_accounts"))
	if not Desk._dict(accounts.get("npc")).is_empty():
		entries.append_array(Accounts.npc_profiles(c))
	if not main.is_empty() and main.get("owner")=="you":
		var elo: Variant=c.get("elo") if accounts.get("active")=="main" else Desk._dict(main.get("data")).get("elo")
		if _number(elo): entries.append({"id":"you","elo":elo})
	entries.sort_custom(RosterLookup.precedes)
	var top: Dictionary={}
	for i in range(mini(T2_RANK_LIMIT,entries.size())):
		top[entries[i].id]=true
	return top

# One bounded pass over the already settled official archive. The standard
# identity validator rejects duplicate participants, broken scores and rows.
# No prehistory, scheduled fixture, trial, training session or cold-page load.
static func window(c: Dictionary,day: int,personal: bool=false) -> Dictionary:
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
				var own: Variant=elo.get(id)
				# Keep one short-lived reference, never copy a full scoreboard.
				records.append([int(event["day"]),float(line[9]),str(line[10]),strength,division,
					event,int(line[2]),float(own) if _number(own) and float(own)>=100.0 else 0.0,line])
	var archive: Dictionary=c.get("profile_match_archive",{}) if c.get("profile_match_archive") is Dictionary else {}
	var cards: Variant=archive.get("maps",{})
	var stamps: Variant=archive.get("identity_by_match",{})
	var main:=Desk.account(c)
	var career:=Desk._dict(c.get("pro_career"))
	var appearances:=Desk._dict(career.get("appearances"))
	var played:=int(career.get("matches",0))>0
	for division in TIERS:
		if int(appearances.get(division,0))>0: played=true
	var titles:={}
	for tag in Desk._dict(Desk._dict(c.get("tournaments")).get("clubs")):
		titles[tag]=int(c.tournaments.clubs[tag].get("titles",0))
	return {"top_faceit":_top_faceit(c,main),"played_pro":played,"titles":titles,
		"day":day,"official":pro,"personal":personal,"main":main,"cards":cards if cards is Dictionary else {},
		"stamps":stamps if stamps is Dictionary else {},"sides":{},"reports":{}}

# Validate each hot FACEIT card once. Keep references to its own rows only
# in this pass; private owner stamps never become a public card or a report.
static func _ranked_card(w: Dictionary,key: String) -> Dictionary:
	var known: Dictionary=w["sides"]
	if known.has(key): return known[key]
	known[key]={}
	var card: Variant=w["cards"].get(key)
	if not card is Dictionary or not card.get("scoreboard") is Array or card["scoreboard"].size()!=10: return {}
	if EvidenceRules.invalid_legacy(card): return {}
	if not _integer(card.get("day")) or not _integer(card.get("our_score")) or not _integer(card.get("enemy_score")): return {}
	if not key.is_valid_int() or int(key)<1 or str(int(key))!=key or card.has("prehistory_id") or bool(card.get("trial",false)): return {}
	if not card.get("map") is String or str(card["map"]).is_empty(): return {}
	var a:=int(card["our_score"])
	var b:=int(card["enemy_score"])
	if a<0 or b<0 or a==b: return {}
	var members: Dictionary={}
	var owners: Dictionary={}
	var accounts: Dictionary={}
	var excluded: Array=[]
	var stamp: Variant=w["stamps"].get(key)
	# Legacy or partially stamped cards cannot prove who played on a
	# transferred account. They remain in history, not in new shortlists.
	if not stamp is Dictionary or stamp.size()!=10: return {}
	var sides:=[0,0]
	var sums:=[0.0,0.0]
	var count:=[0,0]
	for row in card["scoreboard"]:
		if not row is Dictionary or not _integer(row.get("team")) or int(row["team"]) not in [0,1] or not _number(row.get("rating")): return {}
		if not row.get("id") is String: return {}
		var id:=str(row["id"])
		if id.is_empty() or members.has(id) or float(row["rating"])<0.0: return {}
		# Missing values still mean settlement may be in progress. A complete
		# legacy row with conflicting arithmetic only disqualifies that row.
		# Verify all ten identities and both teams before dropping it.
		if not _integer(row.get("elo_before")) or not _integer(row.get("elo_after")) or not _integer(row.get("elo_delta_actual")): return {}
		if int(row["elo_before"])<0 or int(row["elo_after"])<0: return {}
		var receipt: Variant=stamp.get(id)
		if not receipt is Dictionary: return {}
		var actor:=str(receipt.get("operator_id",""))
		var uid:=str(receipt.get("account_uid",""))
		if actor.is_empty() or uid.is_empty() or owners.has(actor) or accounts.has(uid): return {}
		if not Dossier.Evidence.person_id(receipt.get("operator_id")) or not receipt.get("account_uid") is String: return {}
		if not receipt.get("owner_id") is String or not receipt.get("nick") is String or str(receipt["nick"]).strip_edges().is_empty(): return {}
		if not receipt.get("slot") is String or str(receipt["slot"]).is_empty(): return {}
		if id=="you":
			if actor!=id: return {}
		elif id.begins_with("npc_alt_"):
			var parts:=id.split("_")
			if parts.size()!=4 or actor!="npc_"+parts[2] or receipt["slot"]!=id: return {}
		elif actor!=id or receipt["slot"]!=id: return {}
		owners[actor]=true
		accounts[uid]=true
		var team:=int(row["team"])
		members[id]=row
		sides[team]+=1
		if not EvidenceRules.settled(row):
			excluded.append(id)
			continue
		var kickoff:=float(row.get("elo_at_start",row["elo_before"]))
		if kickoff>=100.0:
			sums[team]+=kickoff
			count[team]+=1
	if sides!=[5,5]: return {}
	for id in excluded: members.erase(id)
	for i in range(2):
		sums[i]=float(sums[i])/float(count[i]) if int(count[i])>=3 else 0.0
	known[key]={"day":int(card["day"]),"members":members,"strength":sums,
		"map":str(card["map"]).left(40),"scores":[a,b],"rounds":a+b,"winner":0 if a>b else 1,
		"started_at":card.get("started_at")}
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
	var performances: Dictionary={}
	var weekly:=w.has("observed")
	var seen: Dictionary={}
	var ranked:=0
	var signals:=Method.start()
	var collect:=id=="you" and bool(w.get("personal",false))
	var samples: Array=[]
	var slot:="main" if id=="you" else id
	var account:=str(w["main"].get("account_uid","")) if id=="you" else str(p.get("faceit_account_uid","faceit_primary_"+id))
	if id=="you" and (w["main"].get("owner")!="you" or bool(w["main"].get("locked",false)) or bool(w["main"].get("darknet_contract",false))): account=""
	var cutoff:=maxi(1,day-DAYS+1)
	for i in range(history.size()-1,maxi(-1,history.size()-RANKED_WINDOW-1),-1):
		var row: Variant=history[i]
		if not row is Dictionary or row.has("prehistory_id") or bool(row.get("generated_history",false)) or bool(row.get("trial",false)): continue
		if not _integer(row.get("day")) or not _number(row.get("rating")) or float(row["rating"])<0.0: continue
		var at:=int(row["day"])
		if at<cutoff or at>day or not _integer(row.get("rounds")) or int(row["rounds"])<=0 or not row.get("won") is bool: continue
		# A bought or reassigned account must not make its previous matches
		# evidence for the new person. Never expose ownership or any stamp.
		var key:=str(row.get("profile_match_id",""))
		if key.is_empty() or seen.has(key) or str(row.get("id",""))!=id or not _integer(row.get("team")) or int(row["team"]) not in [0,1]: continue
		var card:=_ranked_card(w,key)
		if card.is_empty() or int(card["day"])!=at or int(card["rounds"])!=int(row["rounds"]): continue
		var person: Dictionary=w["stamps"][key][id] if w["stamps"][key].get(id) is Dictionary else {}
		if person.get("operator_id")!=id or person.get("owner_id")!=id or person.get("slot")!=slot or person.get("account_uid")!=account: continue
		var side:=int(row["team"])
		var member: Dictionary=card["members"].get(id,{})
		if member.is_empty() or int(member["team"])!=side or bool(row["won"])!=(int(card["winner"])==side): continue
		if row.get("map")!=card["map"] or absf(float(member["rating"])-float(row["rating"]))>0.01: continue
		if row.has("score") and row["score"]!="%d:%d"%[int(card["scores"][side]),int(card["scores"][1-side])]: continue
		if row.has("role") and row["role"]!=member.get("role",""): continue
		seen[key]=true
		var opp:=float(card["strength"][1-side])
		if opp>0.0:
			context_sum+=opp
			context_n+=1.0
		var role:=str(member.get("role",""))
		var value:=clampf(float(member["rating"]),0.0,2.0)
		var a:=int(card["scores"][side])
		var b:=int(card["scores"][1-side])
		var mask:=Method.observe(signals,day,at,value,str(card["map"]),a,b,false,opp,float(member.get("elo_at_start",member["elo_before"])))
		if collect:
			var evidence:=Desk.sample(at,str(card["map"]),role,float(member["rating"]),a,b,opp)
			Desk.personal_stats(evidence,member,a+b,card.get("started_at"))
			Method.remember(samples,evidence,mask)
		if role in Roles.ROLES:
			by_role[role]=int(by_role.get(role,0))+1
			role_sum[role]=float(role_sum.get(role,0.0))+value
			Board.record(performances,role,at,value,false,weekly)
			if opp>0.0:
				var lane: Dictionary=performances[role]
				lane["opponents"]=int(lane.get("opponents",0))+1
				lane["opponent_sum"]=float(lane.get("opponent_sum",0.0))+opp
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
	var pro_sum:=0.0
	signals["after"]=-1.0
	for entry in official:
		var value:=clampf(float(entry[1]),0.0,2.0)
		pro_sum+=value
		var event: Dictionary=entry[5]
		var side:=int(entry[6])
		var a:=int(event["score_a"] if side==0 else event["score_b"])
		var b:=int(event["score_b"] if side==0 else event["score_a"])
		var mask:=Method.observe(signals,day,int(entry[0]),value,str(event["map"]),a,b,true,float(entry[3]),float(entry[7]))
		if collect: Method.remember(samples,Desk.official(entry),mask)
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
			Board.record(performances,role,int(entry[0]),value,true,weekly)
		if float(entry[3])>0.0:
			context_sum+=float(entry[3])*1.6
			context_n+=1.6
		if int(entry[4])>=0:
			tier_sum+=int(entry[4])
			tiers+=1
	var mean:=sum/weight if weight>0.0 else 1.0
	var spread:=sqrt(maxf(0.0,sum_sq/weight-mean*mean)) if weight>0.0 else 0.0
	var trend:=(hot/recent-mean)*minf(1.0,recent/5.0) if recent>0.0 else 0.0
	Method.finish(signals)
	if collect:
		# Preserve the recorded order within each source when a legacy map
		# has a day but no clock. Never infer a time or join two sessions.
		samples.sort_custom(func(a,b):
			if a["day"]!=b["day"]: return int(a["day"])>int(b["day"])
			return int(a["order"])<int(b["order"]))
		w["trace"]=samples
	var fresh:=clampf(float(DAYS-(day-int(signals["last"])))/float(DAYS-14),0.0,1.0)
	# The recent evidence window may omit an experienced player's older maps.
	var played:=bool(w.get("played_pro",false)) if id=="you" else int(Desk._dict(p.get("career_life")).get("pro_maps",0))>0
	var t2_access: bool=not official.is_empty() or played or w.get("top_faceit",{}).has(id)
	var summary:={"t2_access":t2_access,"samples":ranked+official.size(),"pro":official.size(),"ranked":ranked,
		"signals":signals,"pro_mean":pro_sum/maxi(1,official.size()),
		"mean":mean,"spread":spread,"trend":trend,"confidence":fresh*weight/(weight+8.0),
		"opposition":context_sum/context_n if context_n>0.0 else 0.0,
		"context_n":context_n,"division":float(tier_sum)/float(tiers) if tiers>0 else -1.0,
		"performances":performances,"role_proof":{},
		"by_role":by_role,"role_sum":role_sum,"preferred":Plan.preferred(p),"grades":{}}
	w["reports"][id]=summary
	return summary

## Sporting minimum for new signings, independent of how weak the incumbent is.
## A small sample still goes through the usual role and trial checks.
static func signing_standard(w:Dictionary,r:Dictionary,tier:int,tag:String)->bool:
	if int(r.get("pro",0))<4 or not r.has("pro_mean"): return true
	var honours:=clampi(int(w.get("titles",{}).get(tag,0)),0,3)
	var minimum:=float([0.78,0.87,0.94][tier])+0.02*honours
	var step_up:=maxf(0.0,tier-float(r.division)) if float(r.division)>=0.0 else 0.0
	return float(r.pro_mean)+0.000001>=minimum+0.05*step_up

# ELO is a smooth, bounded piece of evidence, never a pass/fail condition.
# Confirmed team play can outweigh it. A specialty shifts how a scout reads
# the SAME evidence, not the applicant's stats, account or competitive skill.
static func grade(w: Dictionary,p: Dictionary,role: String,tier: int,tag: String="") -> float:
	var r:=report(w,p)
	var staff: Array=Staff.STAFF.get(tag,[])
	var style:=int(staff[1])+1 if not staff.is_empty() else 0
	var core:=_base(r,p,role,tier,style)
	if staff.is_empty(): return core
	return clampf(core+Method.shift(r,role,int(staff[4])),0.0,100.0)

# Cache the common evaluation and four specialties. A second question is
# applied per scout, not cached under the first scout's tag.
static func _base(r: Dictionary,p: Dictionary,role: String,tier: int,style: int) -> float:
	var grades: Dictionary=r["grades"]
	if not grades.has(role): grades[role]={}
	if grades[role].has(tier): return float(grades[role][tier][style])
	# Neutral prior for an unknown candidate. Only verified games can lift it.
	var base:=63.0
	var target:=float(TARGETS[tier])
	var ladder:=tanh((float(p["elo"])-target)/850.0) if _number(p.get("elo")) and float(p["elo"])>0.0 else 0.0
	var confidence:=float(r["confidence"])
	var mean:=float(r["mean"])
	if tier>0 and int(r.pro)>0 and r.has("pro_mean"):
		# Four verified maps carry at least 70% (T2) or 80% (T1) of form.
		var share:=minf(1.0,float(r.pro)/4.0)*(0.8 if tier==2 else 0.7)
		mean=lerpf(mean,float(r.pro_mean),share)
		ladder*=1.0-share
	var form:=clampf((mean-1.0)*28.0,-11.0,11.0)
	var consistency:=clampf((0.23-float(r["spread"]))*14.0,-5.0,2.5)
	var trend:=clampf(float(r["trend"])*19.0,-4.0,4.0)
	var pressure:=tanh((float(r["opposition"])-target)/800.0)*minf(1.0,float(r["context_n"])/8.0)
	var official:=minf(1.0,float(r["pro"])/10.0)*clampf(confidence*2.0,0.0,1.0)
	var level:=clampf(float(r["division"])-float(tier)+0.75,-1.0,1.0) if float(r["division"])>=0.0 else 0.0
	var played:=int(r["by_role"].get(role,0))
	var practiced:=minf(1.0,float(played)/8.0)
	var average:=float(r["role_sum"].get(role,0.0))/float(maxi(1,played))
	var on_role:=clampf((average-float(r["mean"]))*16.0,-3.0,3.0)*practiced
	var fit:=1.0 if r["preferred"]==role else (-1.0 if played>=4 else -5.0)
	var proof:=confidence*(form+consistency+trend+pressure*5.0+practiced*2.0+on_role)
	# Top teams take more convincing: an unverified skill estimate must
	# not routinely displace a player with a long, strong match record.
	var uncertainty:=(1.0-confidence)*(6.0+float(tier)*4.0)
	var experience:=official*(2.0+level*3.0)-(1.0-official)*float(tier)*1.5
	var estimate:=base+ladder*8.0+proof+experience+fit-uncertainty
	var grades_for_tier:=[0.0,consistency*0.75,practiced*2.0+on_role*0.6,
		trend*0.85,pressure*1.8+official*level]
	for i in range(grades_for_tier.size()):
		# Preserve separation for a genuinely exceptional field instead of
		# resolving a pile of 100s by dictionary or catalogue order.
		var score:=estimate+confidence*float(grades_for_tier[i])
		grades_for_tier[i]=maxf(0.0,score if score<=90.0 else 90.0+9.0*tanh((score-90.0)/9.0))
	grades[role][tier]=grades_for_tier
	return float(grades_for_tier[style])

# An alternative to the career ladder for unsigned ranked players.
# Only validated cards belonging to the current player enter this report.
static func ranked_trial(r: Dictionary,role: String,tier: int,day: int) -> bool:
	if tier not in [0,1] or int(r["pro"])!=0: return false
	var games:=int(r["by_role"].get(role,0))
	var line: Dictionary=r["performances"].get(role,{})
	if int(r["ranked"])<(8 if tier==0 else 15) or games<(5 if tier==0 else 10): return false
	if day-int(line.get("last",0))>14: return false
	var avg:=float(r["role_sum"].get(role,0.0))/float(games)
	if tier==0: return avg+0.000001>=1.08
	if not r.get("t2_access",false): return false
	var known:=int(line.get("opponents",0))
	return line["days"].size()>=5 and avg+0.000001>=1.20 and known>=10 and float(line["opponent_sum"])>=2000.0*known

# Keep the existing entry-level search and referrals in T3. Both the
# weekly market and personal comparisons use the same T2 prospect pool.
static func in_field(r: Dictionary,role: String,day: int,tier: int,style: int) -> bool:
	if tier>0 and int(r.pro)==0 and not ranked_trial(r,role,tier,day): return false
	return Board.readiness(r,role,day,tier,style)!=Board.WAIT

# The weekly market report is a fixed evidence window. Cache only its pure
# position gate, not candidates' live visiting/availability/moved status or
# scout observation counts. Each combination is populated lazily so unvisited
# reports keep the same role_proof initialization order as before.
static func market_field_cache(w: Dictionary,role: String,tier: int,style: int) -> Variant:
	if not w.has("observed") or bool(w.get("personal",false)) or tier<0 or tier>2 or style<0 or style>3: return null
	if not w.has("market_field_v1"): w["market_field_v1"]={}
	var by_role: Dictionary=w["market_field_v1"]
	if not by_role.has(role): by_role[role]={}
	var by_level: Dictionary=by_role[role]
	var key:=tier*4+style
	if not by_level.has(key): by_level[key]={}
	return by_level[key]

static func market_in_field(cache: Variant,id: String,r: Dictionary,role: String,day: int,tier: int,style: int) -> bool:
	if not cache is Dictionary: return in_field(r,role,day,tier,style)
	if cache.has(id): return bool(cache[id])
	var result:=in_field(r,role,day,tier,style)
	cache[id]=result
	return result

static func role_seen(r: Dictionary,role: String) -> bool:
	return role==r["preferred"] or int(r["by_role"].get(role,0))>=4

static func current(r: Dictionary,day: int) -> bool:
	return int(r["samples"])>0 and day-int(r["signals"]["last"])<=Desk.MAX_AGE

# The weekly job has moving rosters, so it always uses the live pool. An
# applicant review has a fixed pool: discard only players who mathematically
# cannot enter the top three even with opposite maximum method adjustments.
static func contenders(w: Dictionary,role: String,tier: int,tag: String,positioned: bool=false) -> Array:
	var pool: Array=w["eligible"][role]
	if positioned and w.has("observed"): return w["observed"][role]
	if not bool(w.get("personal",false)) or not Staff.STAFF.has(tag): return pool
	var style:=int(Staff.STAFF[tag][1])+1
	var key:="%s:%d:%d:%d:%d"%[role,tier,style,int(positioned),clampi(int(w.get("titles",{}).get(tag,0)),0,3)]
	if not w.has("front"): w["front"]={}
	if w["front"].has(key): return w["front"][key]
	var leaders: Array=[]
	var candidates: Array=[]
	for p in pool:
		var r:=report(w,p)
		if not current(r,int(w["day"])): continue
		if positioned and not in_field(r,role,int(w.day),tier,style-1): continue
		if positioned and not signing_standard(w,r,tier,tag): continue
		var score:=_base(r,p,role,tier,style)
		if leaders.size()==3 and score<float(leaders[0])-2.0*Method.MAX_SHIFT: continue
		candidates.append([score,p])
		if leaders.size()<3 or score>float(leaders[0]):
			leaders.append(score)
			leaders.sort()
			if leaders.size()>3: leaders.pop_front()
	var result: Array=[]
	for pair in candidates:
		if leaders.size()<3 or float(pair[0])>=float(leaders[0])-2.0*Method.MAX_SHIFT: result.append(pair[1])
	w["front"][key]=result
	return result

# The same deterministic draw resolves exact ties for everyone. Comparing
# raw IDs first would always put 'you' after every 'npc_' with equal merit.
static func ahead(first: String,second: String,tag: String) -> bool:
	var a:=(tag+"/"+first).hash()
	var b:=(tag+"/"+second).hash()
	return a<b if a!=b else first<second

# Rank only live contenders on the same role. No saved row contains a person.
static func nominate(list: Array,p: Dictionary,value: float,tag: String="") -> void:
	var pos:=list.size()
	while pos>0:
		var old: Array=list[pos-1]
		if value<float(old[0]) or (value==float(old[0]) and not ahead(str(p["id"]),str(old[1]["id"]),tag)): break
		pos-=1
	if pos>=3: return
	list.insert(pos,[value,p])
	if list.size()>3: list.pop_back()

# The public recap counts unique people, never reveals unsuccessful names.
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
	Board.publish(w,b)
	var work: Dictionary=w["work"]
	b["scout_activity_v1"]={"day":w["day"],"roles":work["roles"].duplicate(),
		"candidates":work["ids"].size(),"with_maps":work["with_maps"],"with_official":work["with_official"],
		"shortlist":work.get("shortlist",{}).size()}
	w.erase("work")

# A public explanation is allowed only after an actual signing/transfer.
# Only the public club name and official map records are visible. Never
# expose a rejected candidate, private FACEIT row or a link/account handle.
static func hired(w: Dictionary,b: Dictionary,p: Dictionary,role: String,route: String) -> void:
	var id:=str(p.get("id",""))
	if id.is_empty() or id=="you" or not Staff.STAFF.has(str(b.get("tag",""))): return
	if not w["work"].has("shortlist"): w["work"]["shortlist"]={}
	w["work"]["shortlist"][id]=true
	Board.stage(w,role,"SIGNED")
	var maps: Array=[]
	for entry in w["official"].get(id,[]):
		var card:=Desk.official(entry)
		if card["role"]!=role: continue
		card.erase("opposition")
		maps.append(card)
		if maps.size()==3: break
	var name:=preload("res://scripts/identity_link.gd").npc_name(p)
	if name.is_empty(): return
	b["scout_last_signing_v1"]={"day":int(w["day"]),"tier":TIERS[int(b["tier"])],
		"player":name,"role":role,"official":maps,"route":route}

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
static func role_baseline(squad_report: Dictionary,role: String) -> float:
	var count:=int(squad_report["count"].get(role,0))
	if int(squad_report["size"])<5 and count==0: return 0.0
	var baseline:=float(squad_report["mean"])-(10.0 if count==0 else 6.0)
	var rival:=float(squad_report["best"].get(role,0.0))
	return maxf(baseline,rival+(2.0 if count>=2 else -7.0))

# Do not scan a free-agent pool for a candidate the club cannot even
# shortlist yet. The owner's evidence and the roster are sufficient to
# explain why this is only an observation, not a head-to-head ranking.
static func observation(w: Dictionary,p: Dictionary,tag: String,position: Dictionary) -> Dictionary:
	var role:=str(position.get("role",""))
	var scout:=Staff.for_club(tag)
	var tier:=TIERS.find(str(position.get("division","")))
	if scout.is_empty() or tier<0 or role not in Roles.ROLES: return {}
	var r:=report(w,p)
	var style:=int(scout["style"])
	if position["kind"]!="RENEW" and Board.readiness(r,role,int(w["day"]),tier,style)!=Board.WAIT: return {}
	var fit:={"version":2,"day":int(w["day"]),"role":role,"scout_id":scout["id"],"scout_name":scout["name"],
		"tier":TIERS[tier],"coverage":int(position["coverage"]),"samples":int(r["samples"]),"pro":int(r["pro"]),
		"rating":snappedf(float(r["mean"]),0.01),"reason":"","approved":false,"field":0,"place":0,"need":0.0,"direct":false}
	Desk.document(fit,r,int(scout["method"]))
	Board.annotate(fit,r,position,style,false)
	return fit

# Scouting interest only. Never change skill, match ratings or signing grades.
static func youth_interest(p: Dictionary,tier: int,official: int) -> float:
	if tier!=0 or official>0: return 0.0
	var age:=int(p.get("development",{}).get("age",0))
	return clampf((22-age)*0.6,0.0,3.0) if age>=14 and age<=21 else 0.0

# A dated, private explanation for the applicant, never an agreement to sign.
# The same staff member also compares NPC applicants with the same squad.
static func decision(w: Dictionary,b: Dictionary,index: Dictionary,p: Dictionary,alternative: Dictionary={},trial_mean: float=-1.0,fixed_role: String="",position: Dictionary={}) -> Dictionary:
	var tag:=str(b.get("tag",""))
	var scout:=Staff.for_club(tag)
	var tier:=int(b.get("tier",-1))
	var role:=fixed_role if not fixed_role.is_empty() else str(p.get("preferred_role",""))
	if scout.is_empty() or tier<0 or tier>=TIERS.size() or role not in Roles.ROLES: return {}
	var team:=squad(w,b,index)
	var own:=grade(w,p,role,tier,tag)
	if tier==0 and trial_mean<0.0:
		own+=clampf(float(p.get("cup_bonus",0.0)),0.0,3.0)
		# Only the invitation benefits. The final comparison still uses actual trial maps.
		if p.get("unsigned_rookie",false) and int(report(w,p).pro)==0: own+=youth_interest(p,tier,0)
	var rival:=float(team["best"].get(role,0.0))
	var other:=grade(w,alternative,role,tier,tag) if not alternative.is_empty() else 0.0
	var coverage:=int(team["count"].get(role,0))
	var baseline:=role_baseline(team,role)
	var sporting_floor:=Vacancy.floor_grade(position,rival,baseline)
	# The trial can demonstrate an upgrade, not promise it. At the final
	# comparison the club requires the full improvement on its incumbent.
	baseline=Vacancy.invite_floor(baseline,sporting_floor) if trial_mean<0.0 else sporting_floor
	if coverage>0 and other>0.0: baseline=maxf(baseline,other-12.0)
	var confirmed:=report(w,p)
	var delta:=Vacancy.trial_shift(trial_mean)
	var place:=1
	var list: Array=w.get("shortlist",[])
	for row in list:
		if float(row[0])>own+delta or (float(row[0])==own+delta and ahead(str(row[1]["id"]),str(p["id"]),tag)): place+=1
	# A trial is a chance to prove the assessment wrong. It must not be a
	# way to bypass role fit, an incumbent or a much better available field.
	if list.size()==3:
		# Before a trial, allow the full improvement a trial can produce.
		# After it, apply the observed result once: no second allowance.
		baseline=maxf(baseline,float(list[2][0])-(Vacancy.TRIAL_RANGE if trial_mean<0.0 else 0.0))
	var margin:=own+delta-baseline
	var proven:=current(confirmed,int(w["day"])) or trial_mean>=0.0
	var meets_standard:=signing_standard(w,confirmed,tier,tag)
	var approved:=meets_standard and role_seen(confirmed,role) and proven and margin>=0.0 and (trial_mean<0.0 or place<=3)
	var reason:="По нашей оценке, ты подходишь на эту роль."
	if not role_seen(confirmed,role): reason="Роль изменилась, а опыта на прежней позиции пока не хватает."
	elif not proven:
		reason="Для решения нужны недавние подтверждённые матчи. Счётчик игр без протоколов не заменяет просмотр."
	elif not meets_standard:
		reason="Результаты на последних официальных картах ниже требований клуба с учётом уровня соперников."
	elif trial_mean>=0.0 and place>3:
		reason="Даже с учётом просмотра три других кандидата на эту роль оказались сильнее."
	elif not approved:
		if int(confirmed["samples"])<8: reason="Пока мало свежих карт, чтобы уверенно сравнить тебя с составом."
		elif float(confirmed["spread"])>0.32: reason="Сильные карты есть, но от матча к матчу результат слишком скачет."
		elif float(confirmed["trend"])< -0.08: reason="Последние результаты слабее, чем в начале серии."
		elif coverage>=2: reason="На позиции уже есть конкуренция, пока не видим усиления."
		elif tier>0 and int(confirmed["pro"])<4: reason="Хотим увидеть больше официальных карт против сильных соперников."
		else: reason="По текущей форме и опыту на роли ты пока уступаешь другим кандидатам."
	elif place>3 and trial_mean<0.0:
		reason="Три других кандидата оценены выше. Сравнить игру в составе нам поможет просмотр."
	elif coverage==0: reason="В составе есть пробел на твоей позиции. Твой профиль подходит."
	elif float(confirmed["trend"])>0.08: reason="У тебя заметно выросла форма на последних картах."
	elif float(confirmed["spread"])<0.20 and int(confirmed["samples"])>=8:
		reason="Результаты держатся на дистанции. Это хороший аргумент в твою пользу."
	var fit:={"version":2,"day":int(w["day"]),"role":role,"scout_id":scout["id"],"scout_name":scout["name"],
		"tier":TIERS[tier],"coverage":coverage,"samples":int(confirmed["samples"]),"pro":int(confirmed["pro"]),
		"rating":snappedf(float(confirmed["mean"]),0.01),"reason":reason,"approved":approved,
		"place":place,"field":list.size(),"gap":snappedf(own-rival,0.1),"margin":snappedf(margin,0.1),
		"need":margin+(10.0 if coverage==0 else -2.0*float(coverage))-float(place-1)*1.5,
		"direct":approved and place==1 and margin>=2.0 and int(confirmed["samples"])>=8 and (tier==0 or int(confirmed["pro"])>0)}
	Desk.document(fit,confirmed,int(scout["method"]))
	if not position.is_empty():
		fit["needs_gain"]=Vacancy.ambition(position)>0.0 and own+delta<sporting_floor
		if Vacancy.ambition(position)>0.0:
			fit["direct"]=bool(fit["direct"]) and own-sporting_floor>=2.0
			fit["need"]=float(fit["need"])-maxf(0.0,sporting_floor-baseline)
			if bool(fit["needs_gain"]) and approved: fit["reason"]="Место для усиления есть. Нужно показать на просмотре, что ты сможешь конкурировать с основой."
		Board.annotate(fit,confirmed,position,int(scout["style"]),trial_mean>=0.0)
	return fit

static func remember(s: Dictionary,tag: String,fit: Dictionary,w: Dictionary={}) -> void:
	Desk.save(s,tag,fit,w)
