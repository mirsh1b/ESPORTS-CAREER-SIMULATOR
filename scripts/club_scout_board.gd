extends RefCounted

# Recruitment evidence belongs to the candidate on the requested position.
# No friendship, account, exposure counter, simulated match or ELO condition.
const Vacancy=preload("res://scripts/club_scout_vacancy.gd")
const WAIT:=0
const TRY:=1
const PROVEN:=2
const DAYS_BETWEEN:=7

# Keep only references to compact, validated results for this one decision.
# A week of ten maps on another position is not ten games on this one.
static func record(by_role: Dictionary,role: String,at: int,value: float,official: bool,track: bool=true) -> void:
	if not by_role.has(role): by_role[role]={"last":at,"days":{},"official":0}
	var line: Dictionary=by_role[role]
	line["last"]=maxi(at,int(line["last"]))
	line["days"][at]=true
	if official: line["official"]+=1
	# Dates and ratings are needed only in a weekly follow-up. One flat
	# buffer per role instead of allocating an object for every map.
	if track:
		if not line.has("maps"): line["maps"]=[]
		line["maps"].append(at)
		line["maps"].append(value)

# Cache the shared sample once per position. A report never leaves the pass.
static func sample(report: Dictionary,role: String,day: int) -> Dictionary:
	var proof: Dictionary=report["role_proof"]
	if proof.has(role): return proof[role]
	var role_data: Dictionary=report["performances"].get(role,{})
	var latest:=int(role_data.get("last",0))
	var games:=int(report["by_role"].get(role,0))
	var days:=int(role_data.get("days",{}).size())
	var official:=int(role_data.get("official",0))
	var amount:=int(report["samples"])
	var weight:=0.40*minf(1.0,float(amount)/12.0)+0.32*minf(1.0,float(games)/5.0)
	weight+=0.10*minf(1.0,float(days)/4.0)+0.18*minf(1.0,float(official)/4.0)
	var age:=day-latest
	var confidence:=weight*clampf(1.0-float(maxi(0,age-10))/36.0,0.0,1.0)
	var data:={"count":games,"last":latest,"days":days,"official":official,
		"weight":confidence,"span":amount}
	proof[role]=data
	return data

static func standard(tier: int,style: int,immediate: bool=false) -> float:
	var need:=float([0.48,0.57,0.66][tier]) if immediate else float([0.17,0.26,0.36][tier])
	# Development scouts tolerate shorter records. Tournament scouts
	# favour a longer series. No one can waive proof of the actual role.
	return need+float([0.02,0.0,-0.025,0.025][style])

static func level(data: Dictionary,day: int,tier: int,style: int) -> int:
	if int(data["span"])<2 or int(data["count"])<=0 or int(data["last"])<1 or int(data["last"])>day or day-int(data["last"])>Vacancy.MAX_AGE: return WAIT
	if int(data["count"])==1 and (tier>0 or day-int(data["last"])>DAYS_BETWEEN): return WAIT
	if float(data["weight"])<standard(tier,style): return WAIT
	if int(data["span"])<8 or int(data["count"])<2 or int(data["official"])<tier: return TRY
	return PROVEN if float(data["weight"])>=standard(tier,style,true) else TRY

static func readiness(report: Dictionary,role: String,day: int,tier: int,style: int) -> int:
	return level(sample(report,role,day),day,tier,style)

# A speculative seventh place is not routine recruitment. Directly
# replacing the first choice needs evidence across dates on stage. Others
# must confirm the role: three trial maps or a later follow-up observation.
static func direct(data: Dictionary,position: Dictionary,depth: int) -> bool:
	if depth!=PROVEN: return false
	if position["kind"]!="UPGRADE": return true
	return int(data["official"])>=3 and int(data["days"])>=2

static func annotate(fit: Dictionary,report: Dictionary,position: Dictionary,style: int,after_trial: bool) -> void:
	if position.is_empty(): return
	var role:=str(fit["role"])
	var day:=int(fit["day"])
	var tier:=Vacancy.DIVISIONS.find(str(fit["tier"]))
	var data:=sample(report,role,day)
	var depth:=level(data,day,tier,style)
	fit["position"]=position.duplicate()
	fit["role_days"]=int(data["days"])
	fit["role_last"]=int(data["last"])
	fit["role_official"]=int(data["official"])
	fit["role_evidence"]=depth
	fit["need"]=float(fit["need"])+Vacancy.priority(position)
	if after_trial: return
	if not direct(data,position,depth): fit["direct"]=false
	if position["kind"]=="RENEW":
		fit["approved"]=false
		fit["direct"]=false
		fit["stage"]="RENEW"
		fit["reason"]="Места пока нет: изучаем варианты на случай, если договор не продлят."
	elif depth==WAIT:
		fit["approved"]=false
		fit["stage"]="FOLLOW"
		if int(data["span"])<2: fit["reason"]="По одной карте не даём приглашений. Нужна серия на позиции «%s»."%Vacancy.ROLES[role]
		elif int(data["count"])==0: fit["reason"]="На позиции «%s» пока нет подтверждённых карт. Игры на других ролях их не заменят."%Vacancy.ROLES[role]
		elif day-int(data["last"])>Vacancy.MAX_AGE: fit["reason"]="Последняя карта на нужной позиции устарела. Нужна свежая игра именно на ней."
		else: fit["reason"]="Карты есть, но пока мало подтверждений на роли «%s» для %s. Ждём новую серию."%[Vacancy.ROLES[role],fit["tier"]]
	elif not bool(fit["approved"]) and bool(fit.get("needs_gain",false)):
		fit["reason"]="На роли уже есть основной игрок. Сейчас клуб ищет усиление, а не ещё одного сменщика."
	elif bool(fit["approved"]) and int(fit["place"])>3:
		fit["approved"]=false
		fit["direct"]=false
		fit["stage"]="WATCH"
		fit["reason"]="На эту позицию выше оценены три свободных кандидата. Если состав списка изменится, сверим новые результаты."

# A round stores at most three search-scoped keys per position. No
# FACEIT IDs, account data, profile references, rivals' grades or results.
# Keys can only be used to find the SAME applicant in the next live pool.
static func begin(w: Dictionary,b: Dictionary,position: Dictionary) -> Dictionary:
	var day:=int(w["day"])
	var role:=str(position["role"])
	var saved:=Vacancy._dict(Vacancy._dict(b.get(Vacancy.SEARCH)).get(role))
	var then:=Vacancy._whole(saved.get("day"))
	var opened:=Vacancy._whole(saved.get("opened"))
	var fresh:=then>0 and then<day and day-then<=DAYS_BETWEEN and opened>0 and opened<=then
	fresh=fresh and saved.get("kind")==position["kind"] and saved.get("appointed",0)==position.get("appointed",0)
	fresh=fresh and saved.get("division")==position["division"] and saved.get("coverage")==position["coverage"]
	fresh=fresh and saved.get("state") in ["FOLLOW","BUDGET","FIELD"] and saved.get("role")==role
	var current:={"day":day,"opened":opened if fresh else day,"role":role,"division":position["division"],
		"coverage":position["coverage"],"kind":position["kind"],"appointed":position.get("appointed",0),
		"count":0,"repeat":0,"state":"EMPTY","pending":{}}
	var work: Dictionary=w["work"]
	if not work.has("positions"): work["positions"]={}
	work["positions"][role]=current
	return {"line":current,"older":Vacancy._dict(saved.get("pending")) if fresh else {}}

# Unlike the human's interactive trial, an NPC follow-up is observation of
# ACTUAL later matches. Never create three substitute maps or award rewards.
# When the oldest sample has rolled out, the decision still needs three
# confirmed new games on the same position in the current review window.
static func consider(round_data: Dictionary,report: Dictionary,tag: String,id: String,can_sign: bool,shortfall: float=0.0) -> bool:
	var line: Dictionary=round_data["line"]
	var role:=str(line["role"])
	var at:=int(line["day"])
	var key:=("scout/%s/%s/%d/%s"%[tag,role,int(line["opened"]),id]).sha256_text()
	var first:=Vacancy._whole(round_data["older"].get(key))
	var known:=first>=int(line["opened"]) and first<at and at-first<=21
	line["count"]+=1
	line["pending"][key]=first if known else at
	if known: line["repeat"]+=1
	if can_sign and shortfall<=0.0: return true
	if not known: return false
	var series: Array=report["performances"].get(role,{}).get("maps",[])
	# Compare the entire new series. Do not select three arbitrary rows
	# when several official and ranked games share one calendar date.
	var count:=0
	var total:=0.0
	for i in range(0,series.size()-1,2):
		if int(series[i])<=first or int(series[i])>at: continue
		count+=1
		total+=float(series[i+1])
	if count<3: return false
	var mean:=total/float(count)
	# The new results already contribute to the current grade: use their
	# trial value to check a shortfall, never to inflate the grade again.
	return mean>=1.0 and Vacancy.trial_shift(mean)>=shortfall

static func stage(w: Dictionary,role: String,phase: String) -> void:
	if phase=="SIGNED" and w.has("work"):
		if not w.work.has("filled"): w.work["filled"]=[]
		w.work.filled.append(role)
	var line: Dictionary=w.get("work",{}).get("positions",{}).get(role,{})
	if line.is_empty(): return
	line["state"]=phase
	if phase in ["SIGNED","RENEWED","RELEASED"]: line.erase("pending")

static func publish(w: Dictionary,b: Dictionary) -> void:
	var paid: Dictionary=w["work"].get("paid",{})
	for role in w["work"].get("filled",[]): paid.erase(role)
	if paid.is_empty(): b.erase(TRANSFERS)
	else: b[TRANSFERS]=paid
	var records: Dictionary=w["work"].get("positions",{})
	if records.is_empty(): b.erase(Vacancy.SEARCH)
	else: b[Vacancy.SEARCH]=records

# Only date, role and counts reach a public profile. Never join these to
# the FACEIT catalogue, even if a single contender was observed.
static func public_round(b: Dictionary,row: Dictionary,day: int) -> Dictionary:
	var role:=str(row.get("role",""))
	if not Vacancy.ROLES.has(role): return {}
	var data:=Vacancy._dict(Vacancy._dict(b.get(Vacancy.SEARCH)).get(role))
	var at:=Vacancy._whole(data.get("day"))
	if at<1 or at>day or day-at>DAYS_BETWEEN or data.get("division")!=row.get("division") or data.get("role")!=role: return {}
	if data.get("kind")!=row.get("kind") or data.get("appointed",0)!=row.get("appointed",0): return {}
	if data.get("coverage")!=row.get("coverage") or data.get("state") not in ["FOLLOW","FIELD","BUDGET","EMPTY"]: return {}
	var count:=Vacancy._whole(data.get("count"))
	var repeated:=Vacancy._whole(data.get("repeat"))
	if count<0 or count>3 or repeated<0 or repeated>count: return {}
	return {"day":at,"count":count,"repeat":repeated,"state":str(data["state"])}

# Paid transfers have a separate shortlist. A strong FACEIT streak can
# attract attention but cannot confirm a move against professional opposition.
const TRANSFERS:="club_transfer_watch_v1"

static func transfer_round(w: Dictionary,b: Dictionary,position: Dictionary) -> Dictionary:
	var work: Dictionary=w["work"]
	if not work.has("paid"): work["paid"]={}
	var desk:=begin({"day":w["day"],"work":{"positions":work["paid"]}},
		{Vacancy.SEARCH:b.get(TRANSFERS,{})},position)
	desk.line.state="FOLLOW"
	return desk

static func transfer_ready(desk: Dictionary,w: Dictionary,tag: String,id: String,tier: int) -> bool:
	var work: Dictionary=w["work"]
	if not work.has("shortlist"): work["shortlist"]={}
	work["shortlist"][id]=true
	var role:=str(desk.line.role)
	var day:=int(w.day)
	var key:=("scout/%s/%s/%d/%s"%[tag,role,int(desk.line.opened),id]).sha256_text()
	var first:=Vacancy._whole(desk.older.get(key))
	var known:=first>=int(desk.line.opened) and first<day and day-first<=21
	desk.line.count+=1
	desk.line.pending[key]=first if known else day
	if not known: return false
	desk.line.repeat+=1
	if day-first<DAYS_BETWEEN: return false
	var dates: Dictionary={}
	var count:=0
	var total:=0.0
	for entry in w.official.get(id,[]):
		var at:=int(entry[0])
		if at<=first or at>day or entry[2]!=role or int(entry[4])<0: continue
		dates[at]=true
		count+=1
		# A move up two divisions needs more than average performances.
		total+=clampf(float(entry[1]),0.0,2.0)-0.07*maxi(0,tier-int(entry[4]))
	return count>=3 and dates.size()>=2 and total/float(count)>=1.0
