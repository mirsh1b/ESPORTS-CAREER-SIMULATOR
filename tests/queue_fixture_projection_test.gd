extends SceneTree
# Fixed in-memory comparisons; does not launch a match or read a career save.
const A = preload("res://scripts/npc_activity.gd")
const Q = preload("res://scripts/shared_faceit_queue.gd")
var checks:=0
var failures:=0

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",label)

func _old_work(p: Dictionary,day: int) -> Vector2i:
	if A.Athlete.is_athlete(p): return Vector2i.ZERO
	if not A.dota_occupation(p).is_empty():
		if not str(p.get("career_life",{}).get("club","")).is_empty(): return Vector2i.ZERO
		return A._performer_work_window(p,day)
	if str(p.get("npc_occupation",""))=="PERFORMER": return A._performer_work_window(p,day)
	if A.weekend(day): return Vector2i.ZERO
	var kind:=A.category(p,true)
	if day==1 and str(p.get("id","")) in A.STARTER_IDS: return Vector2i.ZERO
	var travel:=15+15*A.personal_roll(p,"commute-minutes",2)
	if kind=="STUDENT": return Vector2i(480-travel,900+travel)
	if kind=="CASUAL" and A.day_type(p,day)!="DAY LEAVE":
		var start:=((12 if A.chronotype(p)=="MORNING" else 8)+A.personal_roll(p,"work-shift",3))*60
		return Vector2i(start-travel,mini(1440,start+480+travel))
	return Vector2i.ZERO

func _commute() -> void:
	for id in ["npc_0000","npc_900151","fixture_casual","fixture_peer","", "玩家/A"]:
		for age in [17,21,31,34]:
			for occupation in ["","DOTA_PRO","DOTA_STREAMER","PERFORMER"]:
				for club in ["","red"]:
					var p: Dictionary={"id":id,"development":{"age":age},"npc_occupation":occupation,"career_life":{"club":club},"performer_schedule_profile":"MUSIC"}
					for day in [-5,1,2,5,6,7,9,15,365]:
						_check(A.work_window(p,day)==_old_work(p,day),"commute, performer, week and old-day exact")

func _roster(day: int) -> Array:
	var people: Array=[]
	for i in range(84):
		var life: Dictionary={}
		if i<24: life["club"]=["red","blue","green","unknown"][i%4]
		if i>=24 and i<72: life["mix"]=["fifth","second","third","first","fourth","missing"][i%6]
		var p: Dictionary={"id":"fixture_%02d"%i,"elo":1500+i,"npc_category":"GRINDER","development":{"age":24},"life_preferences":{"FACEIT":1.8},"life_rhythm_v2":{"day":day,"factors":{"FACEIT":1.0}},"career_life":life}
		if i%7==0: p["life_phase_v1"]={"day":day,"bench":true}
		if i%11==0: p["life_intervals"]=[{"start":A.LifeTime.stamp(day,960),"end":A.LifeTime.stamp(day,1035),"kind":"AIM DUEL"}]
		if i%13==0: p["faceit_no_account"]=true
		people.append(p)
	return people

func _career(day: int,mode: int) -> Dictionary:
	var mixes: Dictionary={"fifth":{},"second":{},"third":{},"first":{},"fourth":{}}
	var cups: Dictionary={"last_day":day-1,"events":[{"start":day,"teams":["red","blue","green"]}]}
	var amateur: Dictionary={"day":day,"reserved":{"fixture_25":"second","fixture_26":"third"},"round":1,"final_bo":3}
	match mode:
		1: cups["last_day"]=day
		2: cups["events"][0]["recovery_blocked"]=true
		3:
			cups["events"]=[{"format":A.CupSchedule.FORMAT,"tier":"T3","days":[day-3,day-2,day],"teams":["red","blue","green"],"matches":[{"stage":"SF","winner":"green"}]}]
		4:
			mixes[17]={}
			mixes[&"other"]={}
			amateur["reserved"]={"fixture_29":"third","fixture_31":17}
	return {"day":day,"faceit_players":_roster(day),"living_world":{"personal_clock_day":day,"mix_fixture_pending_day":day,"mixes":mixes},"tournaments":cups,"pro_career":{"amateur_circuit":{"event":amateur}}}

func _admission(c: Dictionary,day: int,minute: int,reverse: bool) -> void:
	if reverse: c["faceit_players"].reverse()
	var baseline:=c.duplicate(true)
	var expected: Dictionary={}
	var now:=Q.stamp(day,minute)
	var tick:=floori(float(now)/Q.STEP)
	var window:=A.ranked_window(day,minute)
	for p in baseline["faceit_players"]:
		if bool(p.get("faceit_no_account",false)) or not A._wants_ranked_in_window(p,window) or not A.can_play(baseline,p,day,minute): continue
		var id:=str(p["id"])
		expected[id]={"since":now,"until":now+mini(Q.MAX_WAIT_MINUTES,18+posmod(("%s/%d/patience"%[id,tick]).hash(),43))}
	Q.refresh(c,day,minute)
	_check(Q.entries_of(c)==expected and Q.entries_of(c).keys()==expected.keys(),"admission and insertion order")
	_check(int(Q.state(c)["joined"])==expected.size(),"individual queue counters")

func _fixtures() -> void:
	for day in [2,5,6]:
		for mode in range(5):
			for minute in [959,960,1035,1079,1080,1179,1180,1379,1380,1439,1440]:
				var c:=_career(day,mode)
				var old:=c.duplicate(true)
				var view:=A.fixture_view(minute)
				for i in range(c["faceit_players"].size()):
					var p: Dictionary=c["faceit_players"][i]
					var prior: Dictionary=old["faceit_players"][i]
					var expected:=A.ranked_status(old,prior,day,minute)
					_check(A.ranked_status(c,p,day,minute,view)==expected,"modern/legacy status and half-open boundary")
					_check(A.can_play(c,p,day,minute,false,view)==A.can_play(old,prior,day,minute),"actual availability")
					_check(p==prior,"identical authoritative ledgers")
				_check(c==old,"no extra fixture or tournament mutation")
			for reverse in [false,true]: _admission(_career(day,mode),day,1080,reverse)
	var first:=_career(5,0)
	var p: Dictionary=first["faceit_players"][4]
	var f:=A.fixture_view(1080)
	_check(A._projected_club(first,p,5,f).get("kind","")=="IN TOURNAMENT","positive club fixture")
	p["life_phase_v1"]={"day":5,"bench":true}
	_check(A._pending_status(first,p,5,1080,false,false,f)!="IN TOURNAMENT","bench read live within slice")
	p["career_life"]["club"]="green"
	_check(A._projected_club(first,p,5,f).is_empty(),"changed club read live within slice")
	first["tournaments"]["last_day"]=5
	p["career_life"]["club"]="red"
	_check(A._projected_club(first,p,5,A.fixture_view(1080)).is_empty(),"fresh slice sees in-place cup completion")
	var player: Dictionary={"id":"odd","career_life":{"mix":"fourth"}}
	_check(not A._projected_mix(first,player,5,A.fixture_view(1080)),"odd final mix gets no fixture")
	first["living_world"]["mixes"]["sixth"]={}
	_check(A._projected_mix(first,player,5,A.fixture_view(1080)),"fresh slice preserves actual pair after roster change")

func _ban_views() -> void:
	for observed in [-4,0,2,7]:
		for current in [-9,1,7]:
			for rows in [{},{"npc_0001":-2,"npc_0002":0,"npc_0003":2,"you":7},{"npc_0001":8,"you":1},"unmigrated"]:
				var c: Dictionary={"day":current,"faceit_moderation":{"bans":rows}}
				var view:=Q._scan_inputs(c,observed,1020,true)
				for id in ["npc_0001","npc_0002","npc_0003","npc_alt_0001_2","npc_alt_0003_9","you","you:main","unknown"]:
					_check(Q._scan_banned(c,id,observed,view)==Q.Moderation.banned(c,id,observed),"same ban expiry and physical owner identity")

func _booked_trial() -> void:
	var original_mode:=Q._probe_booked_before_intent
	var available:=0
	for day in [1,2,5,6,20]:
		for minute in [480,960,1035,1179,1180,1215,1380]:
			for legacy in [false,true]:
				var c:=_career(day,0 if not legacy else 4)
				c["clock_faceit_v2"]=true
				var plan: Dictionary={"day":day,"sessions":[{"start":minute+15,"kind":"TRAIN","duration":60,"teams":[{"ids":["fixture_41","fixture_44"]}]}]}
				if not legacy: plan["by_person"]={"fixture_41":[0],"fixture_44":[0]}
				c["team_life"]={"plan":plan}
				var now:=A.LifeTime.stamp(day,minute)
				for i in [3,20,43,59,80]:
					c["faceit_players"][i]["life_intervals"]=[{"kind":"ONLINE" if i%2==1 else "TRAINING","start":now-2,"end":now+7}]
				var control:=c.duplicate(true)
				Q._probe_booked_before_intent=false
				Q.refresh(control,day,minute)
				Q._probe_booked_before_intent=true
				Q.refresh(c,day,minute)
				var actual:=Q.entries_of(c)
				available+=actual.size()
				_check(c==control and actual.keys()==Q.entries_of(control).keys(),"early booking gate preserves whole roster and exact queue order")
				_check(not actual.has("fixture_20") and not actual.has("fixture_80"),"real TRAINING reservations cannot enter")
	Q._probe_booked_before_intent=original_mode
	_check(available>0,"positive actual queue supply in A/B")

class FirstFrame:
	var calls:=0
	func scan_deadline() -> int:
		calls+=1
		return Time.get_ticks_usec()-1 if calls==1 else Time.get_ticks_usec()+10000000

class FirstPoll:
	var frame:=FirstFrame.new()
	func prepare(_career: Dictionary) -> bool:
		return false

func _update_inputs(c: Dictionary,blocked: String,worker: String,day: int,minute: int) -> void:
	c["faceit_moderation"]={"bans":{blocked:day+2}}
	# Real old unlabelled job: wants_work accepts it; observation eligibility
	# remains unchanged (the tracked job ledger requires kind == BOOST).
	c["darknet_service"]={"npc_active":{worker:{"id":"legacy","accepted":day,"deadline":day+2,"work_shift":{"day":day,"windows":[{"start":minute,"end":minute+90}]}}}}

func _discard_at_yield() -> void:
	var day:=20
	var minute:=1215
	var c: Dictionary={"day":day,"faceit_players":_roster(day),"living_world":{"personal_clock_day":day}}
	var window:=A.ranked_window(day,minute)
	var blocked: String=""
	var worker: String=""
	for p in c["faceit_players"]:
		if not A.can_play(c,p.duplicate(true),day,minute): continue
		var id:=str(p["id"])
		if A._wants_ranked_in_window(p,window):
			if blocked.is_empty(): blocked=id
		elif worker.is_empty(): worker=id
		if not blocked.is_empty() and not worker.is_empty(): break
	_check(not blocked.is_empty() and not worker.is_empty(),"fixture has genuine arrival and non-voluntary worker")
	if blocked.is_empty() or worker.is_empty(): return
	var expected:=c.duplicate(true)
	_update_inputs(expected,blocked,worker,day,minute)
	_check(Q.DarknetWork.wants_work(expected,worker,day,minute),"control contract has one legal 90-minute work shift")
	Q.refresh(expected,day,minute)
	_check(not Q.entries_of(expected).has(blocked) and Q.entries_of(expected).has(worker),"fresh synchronous control denies ban and admits work")
	var dispatch:=FirstPoll.new()
	process_frame.connect(_update_inputs.bind(c,blocked,worker,day,minute),CONNECT_ONE_SHOT)
	await Q.refresh(c,day,minute,[],[],self,{},dispatch)
	_check(dispatch.frame.calls==2,"forced first cooperative yield")
	var actual:=Q.entries_of(c)
	_check(not actual.has(blocked) and actual.has(worker),"re-read changed ban and worker source after frame")
	_check(c==expected and actual.keys()==Q.entries_of(expected).keys(),"same authoritative state/order as fresh post-frame inputs")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_commute()
	_fixtures()
	_ban_views()
	_booked_trial()
	await _discard_at_yield()
	print("QUEUE FIXTURE PROJECTION: ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
