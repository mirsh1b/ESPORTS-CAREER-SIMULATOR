extends SceneTree

const Aim=preload("res://scripts/aim_hub.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Data=preload("res://scripts/game_data.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fixture(roster: Array,index: int=2) -> Dictionary:
	var c:=Data.fresh_career()
	c["faceit_players"]=[]
	c["skin_market"]={"npc":{}}
	for i in range(64):
		var id:="npc_%04d"%i
		c["skin_market"]["npc"][id]={"balance":100,"goals_spent":0}
		c["faceit_players"].append({"id":id,"name":id,"elo":800,"skill":48.0+i,"matches":10,"career_life":{"club":""},"condition":{"fatigue":0.0}})
	c["day"]=1
	var reg:=Aim._new_registration(c,1,index)
	reg.merge({"interest_version":6,"queue_ready":true,"status":"OPEN","roster":roster,"seed":9123},true)
	var hub:=Aim.state(c)
	hub["daily_cups"]=[reg]
	hub["daily_cup_day"]=1
	hub["played"]=5
	for id in roster:
		Aim._cup_wallet(c,id)["balance"]=100
		assert(Aim._charge_entry(c,reg,id))
	_at(c,reg["close"])
	return c

func _at(c: Dictionary,stamp: int) -> void:
	c["day"]=stamp/1440+1
	Calendar.state(c)["minute"]=stamp%1440

func _reg(c: Dictionary) -> Dictionary:
	return c["aim_hub"]["daily_cups"][0]

func _reload(c: Dictionary) -> Dictionary:
	var result: Dictionary=JSON.parse_string(JSON.stringify(c))
	Aim.state(result)
	return result

func _one_human_map(c: Dictionary) -> Dictionary:
	var cup: Dictionary=Aim.state(c)["cup"]
	assert(Aim.cup_start_block(c,cup).is_empty())
	var session:=Aim.prepare_cup_session(c)
	assert(session.get("session_kind")=="CUP")
	var raw:=Aim._play_session_to_end(session)
	var start:=Aim._stamp(c)
	var length:=Calendar.aim_duration(raw["rounds"].size())
	var person: Dictionary=Aim.Accounts.owner(c,Aim.next_opponent(cup))
	assert(Calendar.begin(c,"AIM_DUEL",true))
	Activity.reserve_aim(person,c["day"],start%1440,Calendar.AIM_MAX_MINUTES)
	Aim.begin_cup_map(c)
	_at(c,start+length)
	Aim.sync_cups(c)
	Activity.finish_aim(person,start/1440+1,start%1440,Calendar.AIM_MAX_MINUTES,length)
	var own:=Aim.cup_match(c,raw)
	Aim.set_cup_match_in_progress(false)
	Aim.expire(c)
	assert(not own.is_empty())
	assert(own["start_stamp"]==start and own["end_stamp"]==start+length)
	assert(Aim.cup_match(c,raw).is_empty(),"Duplicate completion was accepted")
	return own

func _human_final() -> void:
	var c:=_fixture(["you","npc_0000"])
	Aim._start_registered_cup(c,_reg(c))
	_at(c,1379)
	var played:=0
	while c["aim_hub"]["cup"]["status"]=="ACTIVE":
		assert(played<3)
		_one_human_map(c)
		played+=1
		c=_reload(c)
		if played==1: assert(Aim._stamp(c)>1380 and Aim.deadline_stamp(c["aim_hub"]["cup"])==Aim._stamp(c)+Aim.NEXT_MAP_WINDOW)
	assert(played>=2 and c["day"]==2)
	var s:=Aim.state(c)
	assert(s["cup"]["status"] in ["CHAMPION","ELIMINATED"] and s["cup"]["results"][0]["maps"].size()==played)
	assert(s["npc_stats"]["npc_0000"]["played"]==played and s["played"]==5+played)
	assert(s["npc_stats"]["npc_0000"].get("ranked_played",0)==0)
	assert(int(Aim._cup_wallet(c,"you")["balance"])+int(Aim._cup_wallet(c,"npc_0000")["balance"])==200)
	var old: Dictionary=s["npc_stats"].duplicate(true)
	Aim.expire(c)
	Aim.sync_cups(c)
	assert(s["npc_stats"]==old and s["cups"].size()==1)
	print("PASS human BO3, ",played," maps, 22:59 -> day 2 +",Aim._stamp(c)-1440," minutes; actual clock, reload, exact payout")

func _npc_final() -> void:
	var c:=_fixture(["npc_0000","npc_0001"])
	Aim._start_registered_cup(c,_reg(c))
	var played:=0
	var tick:=1260
	while _reg(c)["status"]=="STARTED":
		assert(played<3)
		var cup: Dictionary=_reg(c)["bracket"]
		var due:=int(cup["next_round_at"])
		assert(due>=tick+49 and due<=tick+85)
		_at(c,due-1)
		Aim.sync_cups(c)
		assert(c["aim_hub"]["npc_stats"].get("npc_0000",{}).get("played",0)==played)
		c=_reload(c)
		_at(c,due)
		Aim.sync_cups(c)
		Aim.sync_cups(c)
		played+=1
		tick=due
		assert(c["aim_hub"]["npc_stats"]["npc_0000"]["played"]==played)
	assert(played>=2 and _reg(c)["bracket"]["npc_prizes_paid"])
	var ledger: Dictionary=c["aim_hub"]["npc_stats"].duplicate(true)
	Aim._award_npc_cup(c,_reg(c)["bracket"])
	assert(c["aim_hub"]["npc_stats"]==ledger and c["aim_hub"]["npc_cups"].size()==1)
	assert(int(Aim._cup_wallet(c,"npc_0000")["balance"])+int(Aim._cup_wallet(c,"npc_0001")["balance"])==200)
	print("PASS NPC BO3, ",played," real map timers and unique payouts")

func _withdraw() -> void:
	var c:=_fixture(["you","npc_0001"])
	_at(c,1180)
	assert(not Calendar.reason(c,"FACEIT").is_empty() and not Aim.booking_reason(c,85).is_empty())
	assert(Aim.booking_reason(c,79).is_empty() and Aim.leave_cup(c))
	assert(not Aim.leave_cup(c) and Aim._cup_wallet(c,"you")["balance"]==100)
	_at(c,1260)
	Aim.sync_cups(c)
	assert(_reg(c)["status"]=="CANCELLED" and Aim._cup_wallet(c,"npc_0001")["balance"]==100)
	c=_fixture(["you","npc_0000"])
	c["live_faceit"]={"active":[{"lobby":{"ours":[{"id":"you"}],"theirs":[{"id":"npc_0000"}]}}]}
	Aim.sync_cups(c)
	assert(_reg(c)["status"]=="CANCELLED" and _reg(c)["roster"].is_empty() and Activity.faceit_busy(c,"npc_0000"))
	assert(Aim._cup_wallet(c,"you")["balance"]==100 and Aim._cup_wallet(c,"npc_0000")["balance"]==100)
	print("PASS reciprocal booking, single refund, active FACEIT remains untouched")

func _late_candidate() -> void:
	var c:=_fixture(["you"])
	var reg:=_reg(c)
	_at(c,1254)
	var id:=""
	for p in c["faceit_players"]:
		if not Activity.can_train_aim(c,p,1,1259,{},0) or not Activity.can_train_aim(c,p,1,1260,{},0): continue
		if not Aim._wants_evening_cup(c,p,reg,1,1254): continue
		if Aim._map_conflict(c,p["id"],1260): continue
		id=p["id"]
		break
	assert(not id.is_empty(),"Fixture needs a naturally willing candidate")
	reg["queue"]=[id]
	reg["slots"]=[1254]
	c["shared_faceit_queue"]={"entries":{id:{}}}
	Aim.sync_cups(c)
	assert(reg["roster"].size()==1 and reg["waiting"]==[0])
	c=_reload(c)
	reg=_reg(c)
	c["shared_faceit_queue"]["entries"].clear()
	_at(c,1259)
	Aim.sync_cups(c)
	Aim.sync_cups(c)
	var person:=Aim.Accounts.owner(c,id)
	assert(reg["roster"].size()==2 and reg["waiting"].is_empty())
	assert(Activity.cup_overlaps(person,1,1259,1) and not Activity.can_train_aim(c,person,1,1259))
	assert(Aim._cup_wallet(c,id)["balance"]==95)
	_at(c,1260)
	Aim.sync_cups(c)
	assert(reg["status"]=="STARTED" and reg["roster"].size()==2 and Aim._cup_wallet(c,id)["balance"]==95)
	print("PASS one valid registration + busy intent → two seated, one fee, no auto-fill")

func _handoff() -> void:
	var c:=_fixture(["you","npc_0000","npc_0001","npc_0002"])
	var reg:=_reg(c)
	Aim._start_registered_cup(c,reg)
	var due:=Aim.next_event_boundary(c,1260)
	assert(due>=1309 and due<=1345)
	_at(c,due)
	Aim.sync_cups(c)
	assert(reg["status"]=="STARTED" and c["aim_hub"]["cup"]["results"].is_empty())
	assert(Aim.next_event_boundary(c,due)==1380)
	_at(c,1380)
	Aim.sync_cups(c)
	assert(c["aim_hub"]["cup"]["status"]=="EXPIRED")
	assert(reg["status"]=="STARTED" and reg["bracket"]["stage"]==1)
	assert(Aim.next_event_boundary(c,1380)>=1429)
	c=_reload(c)
	_at(c,1700)
	Aim.sync_cups(c)
	for saved in c["aim_hub"]["cups"]:
		assert(saved["status"]=="EXPIRED" and not saved["champion"].is_empty() and saved["npc_prizes_paid"])
		assert(saved["results"].size()==3 and saved["results"].back()["maps"].size()>=2)
	assert(c["aim_hub"]["cups"].size()==1 and c["aim_hub"]["played"]==5)
	print("PASS no-show, paired map, bracket handoff across midnight, one history")

func _preserve_busy_and_legacy() -> void:
	var c:=_fixture(["you","npc_0000"])
	var booked:=Aim.Accounts.owner(c,"npc_0000")
	Activity.LifeTime.record_elapsed(booked,1290,1340,"TEAM MATCH DAY")
	assert(Aim._map_conflict(c,"npc_0000",1260))
	Aim.sync_cups(c)
	assert(_reg(c)["status"]=="CANCELLED" and Activity.LifeTime.status(booked,1,1290)=="TEAM MATCH DAY")
	c=_fixture(["npc_0000","npc_0001"])
	var reg:=_reg(c)
	reg["status"]="STARTED"
	reg["bracket"]={"id":reg["id"],"format_version":Aim.EVENING_VERSION,"status":"ACTIVE","capacity":2,"mode":reg["mode"],"deadline":5,"deadline_stamp":1380,"next_round_at":1275,"seed":9123,"roster":reg["roster"].duplicate(),"remaining":reg["roster"].duplicate(),"results":[],"stage":0}
	c=_reload(c)
	_at(c,1275)
	reg=Aim.sync_cups(c,reg["id"])
	assert(not reg["bracket"].has("clocked"))
	assert(reg["bracket"]["final_series"]["maps"].size()==1 and int(reg["bracket"]["next_round_at"])==1290)
	assert(int(reg["bracket"]["deadline_stamp"])==1380)
	c=_reload(c)
	_at(c,1335)
	reg=Aim.sync_cups(c,reg["id"])
	assert(reg["status"]=="FINISHED" and reg["bracket"]["npc_prizes_paid"])
	print("PASS prior obligation retained; legacy active bracket keeps its times and finishes once")

func _dm_and_cleanup() -> void:
	var c:=_fixture(["you","npc_0001"])
	var reg:=_reg(c)
	_at(c,1259)
	var person:=Aim.Accounts.owner(c,"npc_0001")
	Activity.ledger(person)["cup_checkin"]=1260
	assert(not Calendar.DM.dm_available(c,person,1,1259))
	assert(Calendar.DM.reason(c)=="AIM_CUP")
	c["cybershoke"]={"session":{"server":2,"minutes":9},"ids":{"npc_0001":true},"roster_until":1270}
	var original: Dictionary=c["cybershoke"].duplicate(true)
	reg["queue"]=["npc_0002"]
	reg["slots"]=[1259]
	reg["waiting"]=[0]
	reg["cursor"]=1
	_at(c,1260)
	Aim.sync_cups(c)
	assert(reg["status"]=="CANCELLED" and reg["roster"].is_empty() and not reg.has("waiting"))
	assert(c["cybershoke"]==original and not Aim.enter_cup(c,reg["mode"],1,reg["id"]))
	assert(Aim._cup_wallet(c,"npc_0001")["balance"]==100)
	reg["interest_version"]=5
	for tick in [1261,1265,1275]:
		_at(c,tick)
		Aim.sync_cups(c)
		assert(reg["status"]=="CANCELLED" and reg["roster"].is_empty())
	_at(c,1441)
	for i in range(2):
		var fresh:=Aim.daily_events(c)
		assert(fresh.size()==3 and fresh.all(func(e): return e["status"]=="PENDING" and e["roster"].is_empty()))
	assert(Aim._cup_wallet(c,"you")["balance"]==100)
	print("PASS busy DM protected; no seat after close or repeat on next day")

func _run() -> void:
	_human_final()
	_npc_final()
	_withdraw()
	_late_candidate()
	_handoff()
	_preserve_busy_and_legacy()
	_dm_and_cleanup()
	print("PASS: AIM cup registration and timed maps")
	quit()
