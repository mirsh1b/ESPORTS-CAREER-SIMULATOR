extends RefCounted
const Mail = preload("res://scripts/player_mail.gd")

const Ledger = preload("res://scripts/career_contract_data.gd")
const ConditionModel = preload("res://scripts/player_form.gd")
const ControllerRules = preload("res://scripts/match_controller_rules.gd")
const GOALS = ["DEVELOPMENT", "FACEIT FORM", "PRO FORM", "COMEBACK"]
const TARGETS = {"DEVELOPMENT": 5, "FACEIT FORM": 4, "PRO FORM": 3, "COMEBACK": 4}
const GOAL_DESCRIPTIONS = {"DEVELOPMENT": "Complete 5 training sessions", "FACEIT FORM": "4 FACEIT matches with rating 1.05+", "PRO FORM": "3 trial or official maps with rating 1.00+", "COMEBACK": "4 competitive maps with rating 1.05+"}

static func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("dynamic_career", {}) if c.get("dynamic_career", {}) is Dictionary else {}
	var day := int(c.get("day", 1))
	var defaults := {"motivation":70.0,"phase":"STEADY CAREER","last_day":day,"last_action":day,"last_recovery":-1,"recovery_count":0,"recent":[],"goal":{},"completed":0,"failed":0,"events":[],"request":{},"request_cooldown":0,"released_day":0,"comebacks":0,"breakthroughs":0,"crises":0}
	for key in defaults:
		var old = s.get(key)
		var fallback = defaults[key]
		if not s.has(key) or (not _finite_number(old) if fallback is int or fallback is float else typeof(old) != typeof(fallback)):
			s[key] = fallback
	s["motivation"] = clampf(float(s["motivation"]),0.0,100.0)
	if not s["phase"] in ["STEADY CAREER","CAREER CRISIS","BREAKTHROUGH","RECOVERING"]:
		s["phase"] = "STEADY CAREER"
	for key in ["completed","failed","comebacks","breakthroughs","crises","recovery_count"]:
		s[key] = maxi(0,int(s[key]))
	var events: Array = s["events"]
	for i in range(events.size()-1,-1,-1):
		var entry: Variant = events[i]
		if not entry is Dictionary or not _finite_number(entry.get("day")) or not entry.get("kind") is String:
			events.remove_at(i)
	while events.size()>60:
		events.pop_back()
	var recent: Array = s["recent"]
	for i in range(recent.size()-1,-1,-1):
		var entry: Variant = recent[i]
		if not entry is Dictionary or not _finite_number(entry.get("rating")):
			recent.remove_at(i)
	while recent.size()>5:
		recent.pop_back()
	var goal: Dictionary = s["goal"]
	if goal.get("status", "") == "ACTIVE":
		if not str(goal.get("kind","")) in GOALS or not _finite_number(goal.get("target")) or not _finite_number(goal.get("progress")) or not _finite_number(goal.get("deadline")):
			s["goal"] = {}
		else:
			goal["target"] = int(TARGETS[str(goal["kind"])])
			goal["progress"] = clampi(int(goal["progress"]),0,int(goal["target"]))
	var request: Dictionary = s["request"]
	if request.get("status","") in ["PENDING","APPROVED"] and (not request.get("club") is String or not _finite_number(request.get("expires")) or not _finite_number(request.get("decision_day"))):
		s["request"] = {}
	c["dynamic_career"] = s
	return s

static func event(c: Dictionary, kind: String, detail: String = "") -> void:
	var log: Array = state(c)["events"]
	log.push_front({"day":int(c.get("day",1)),"kind":kind,"detail":detail})
	while log.size() > 60:
		log.pop_back()
	Mail.dynamic_note(c,kind,detail)

static func _motivate(s: Dictionary, delta: float) -> void:
	s["motivation"] = snappedf(clampf(float(s["motivation"])+delta,0.0,100.0),0.1)

static func _phase(c: Dictionary, next_phase: String) -> void:
	var s := state(c)
	if s["phase"] == next_phase:
		return
	s["phase"] = next_phase
	if next_phase == "CAREER CRISIS":
		s["crises"] = int(s["crises"])+1
	elif next_phase == "BREAKTHROUGH":
		s["breakthroughs"] = int(s["breakthroughs"])+1
		# Scouts may review an emerging player earlier, but normal eligibility still applies.
		var ps := Ledger.state(c)
		ps["next_scout"] = mini(int(ps["next_scout"]), int(c.get("day", 1)) + 1)
	event(c,next_phase)

static func modifier(c: Dictionary) -> float:
	# Simulation is a read-only consumer, including spectator replay.
	var raw = c.get("dynamic_career", {})
	var motivation: float = 70.0
	if raw is Dictionary and _finite_number(raw.get("motivation")):
		motivation = float(raw["motivation"])
	return clampf((motivation-70.0)*0.10,-7.0,3.0)

static func training_factor(c: Dictionary) -> float:
	return ControllerRules.training_factor(c)

static func _evaluate(c: Dictionary) -> void:
	var s := state(c)
	var recent: Array = s["recent"]
	var good := 0
	var bad := 0
	for entry in recent:
		if not entry is Dictionary:
			continue
		var rating := float(entry.get("rating",1.0))
		good += int(rating>=1.15)
		bad += int(rating<0.85)
	var motivation := float(s["motivation"])
	if motivation<=30.0 or (recent.size()>=5 and bad>=4 and motivation<55.0):
		_phase(c,"CAREER CRISIS")
	elif recent.size()>=5 and good>=4 and motivation>=72.0:
		_phase(c,"BREAKTHROUGH")
	elif s["phase"]=="CAREER CRISIS" and motivation>=55.0 and bad<=2:
		_phase(c,"RECOVERING")
	elif s["phase"]=="BREAKTHROUGH" and (good<3 or motivation<60.0):
		_phase(c,"STEADY CAREER")
	elif s["phase"]=="RECOVERING" and motivation>=68.0:
		_phase(c,"STEADY CAREER")

static func tick(c: Dictionary) -> void:
	var s := state(c)
	var day := int(c.get("day",1))
	var elapsed := maxi(0,day-int(s["last_day"]))
	if elapsed<=0:
		return
	s["last_day"]=day
	var ps := Ledger.state(c)
	var penalty := 1.5 if float(ConditionModel.ensure(c)["fatigue"])>=60.0 else 0.0
	if int(ps["bench_since"])>0:
		penalty+=1.3
	if day-int(s["last_action"])>3:
		penalty+=1.0
	_motivate(s,clampf(1.0-penalty+(70.0-float(s["motivation"]))*0.025,-3.0,2.0)*mini(elapsed,14))
	var goal: Dictionary = s["goal"]
	if goal.get("status","")=="ACTIVE" and day>int(goal.get("deadline",day)):
		goal["status"]="FAILED"
		s["failed"]=int(s["failed"])+1
		_motivate(s,-5.0)
		event(c,"GOAL MISSED",str(goal.get("kind","")))
	var request: Dictionary = s["request"]
	if request.get("status","") in ["PENDING","APPROVED"]:
		if ps["contract"].is_empty() or str(ps["contract"].get("tag",""))!=str(request.get("club","")) or not ps["loan"].is_empty():
			s["request"]={}
		elif day>int(request.get("expires",day)):
			request["status"]="EXPIRED"
			event(c,"TRANSFER REQUEST EXPIRED")
		elif request["status"]=="PENDING" and day>=int(request["decision_day"]):
			var approved: bool = int(ps["bench_since"])>0 or int(ps["confidence"])<48 or int(ps["coach_relation"])>=75 or float(s["motivation"])<40.0
			request["status"]="APPROVED" if approved else "REJECTED"
			if approved:
				ps["next_scout"]=day
			else:
				ps["coach_relation"]=maxi(0,int(ps["coach_relation"])-5)
			event(c,"TRANSFER REQUEST APPROVED" if approved else "TRANSFER REQUEST REJECTED")
	_evaluate(c)

static func choose_goal(c: Dictionary, kind: String) -> bool:
	var s := state(c)
	var day := int(c.get("day",1))
	var ps := Ledger.state(c)
	if not kind in GOALS or s["goal"].get("status","")=="ACTIVE":
		return false
	if kind=="PRO FORM" and ps["contract"].is_empty() and ps["trial"].is_empty():
		return false
	if kind=="COMEBACK" and s["phase"]!="CAREER CRISIS" and int(ps["bench_since"])==0 and int(s["released_day"])==0:
		return false
	s["goal"]={"kind":kind,"target":int(TARGETS[kind]),"progress":0,"deadline":day+14,"status":"ACTIVE"}
	event(c,"GOAL SET",kind)
	return true

static func _goal_step(c: Dictionary, kind: String) -> void:
	var s := state(c)
	var goal: Dictionary = s["goal"]
	if goal.get("status","")!="ACTIVE" or goal.get("kind","")!=kind or int(c.get("day",1))>int(goal.get("deadline",0)):
		return
	goal["progress"]=mini(int(goal["target"]),int(goal["progress"])+1)
	if int(goal["progress"])>=int(goal["target"]):
		goal["status"]="COMPLETED"
		s["completed"]=int(s["completed"])+1
		_motivate(s,9.0)
		event(c,"GOAL COMPLETED",kind)

static func match_result(c: Dictionary, source: String, rating: float, won: bool) -> void:
	if not is_finite(rating):
		return
	var s := state(c)
	var day := int(c.get("day",1))
	s["last_action"]=day
	var recent: Array = s["recent"]
	recent.push_front({"day":day,"source":source,"rating":rating,"won":won})
	while recent.size()>5:
		recent.pop_back()
	ControllerRules.record_match(c,day,rating,won)
	if source=="FACEIT" and rating>=1.05:
		_goal_step(c,"FACEIT FORM")
	if source in ["OFFICIAL","TRIAL"] and rating>=1.0:
		_goal_step(c,"PRO FORM")
	if rating>=1.05:
		_goal_step(c,"COMEBACK")
	_evaluate(c)

static func activity(c: Dictionary, kind: String) -> void:
	var s := state(c)
	var day := int(c.get("day",1))
	s["last_action"]=day
	if kind=="TRAINING":
		_goal_step(c,"DEVELOPMENT")
		ControllerRules.record_training(c,day,float(ConditionModel.ensure(c)["fatigue"]))
	elif kind in ["REST","SLEEP"]:
		ControllerRules.record_recovery(c,day,kind)
	_evaluate(c)

static func released(c: Dictionary, tag: String, reason: String) -> void:
	var s := state(c)
	s["released_day"]=int(c.get("day",1))
	s["request"]={}
	_motivate(s,-12.0)
	event(c,"CONTRACT LOST",tag+" · "+reason)
	_evaluate(c)

static func signed(c: Dictionary, tag: String, previous: String) -> void:
	var s := state(c)
	s["request"]={}
	if int(s["released_day"])>0:
		s["released_day"]=0
		s["comebacks"]=int(s["comebacks"])+1
		_motivate(s,12.0)
		event(c,"CAREER COMEBACK",tag)
		_phase(c,"RECOVERING")
	else:
		_motivate(s,7.0)
		event(c,"NEW CONTRACT" if previous.is_empty() else "CAREER TRANSFER",tag)
	_evaluate(c)

static func request_transfer(c: Dictionary) -> bool:
	var s := state(c)
	var ps := Ledger.state(c)
	var day := int(c.get("day",1))
	if ps["contract"].is_empty() or not ps["loan"].is_empty() or day<int(s["request_cooldown"]) or s["request"].get("status","") in ["PENDING","APPROVED"]:
		return false
	s["request"]={"club":str(ps["contract"]["tag"]),"status":"PENDING","decision_day":day+3,"expires":day+21}
	s["request_cooldown"]=day+21
	event(c,"TRANSFER REQUEST SUBMITTED",str(ps["contract"]["tag"]))
	return true

static func withdraw_request(c: Dictionary) -> bool:
	var s := state(c)
	if not s["request"].get("status","") in ["PENDING","APPROVED"]:
		return false
	s["request"]["status"]="WITHDRAWN"
	event(c,"TRANSFER REQUEST WITHDRAWN")
	return true

static func transfer_approved(c: Dictionary) -> bool:
	var request: Dictionary = state(c)["request"]
	var ps := Ledger.state(c)
	return request.get("status","")=="APPROVED" and int(c.get("day",1))<=int(request.get("expires",0)) and not ps["contract"].is_empty() and ps["loan"].is_empty() and str(request.get("club",""))==str(ps["contract"].get("tag",""))

static func transfer_fee(c: Dictionary) -> int:
	var deal: Dictionary=Ledger.state(c)["contract"]
	var base := maxi(0,int(deal.get("buyout",0)))
	# Only club-to-club negotiations are discounted. Self-release still
	# uses the written clause and cannot lock in an old market quote.
	var factor:=0.65 if transfer_approved(c) else 1.0
	if deal.has("end"):
		var remaining:=int(deal.end)-int(c.get("day",1))
		if remaining<=0: return 0
		factor*=lerpf(0.40,1.0,minf(1.0,float(remaining)/14.0))
	return roundi(float(base)*factor)
