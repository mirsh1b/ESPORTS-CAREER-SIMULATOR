extends SceneTree
# Fixed, non-generated snapshots; no career save file or simulated days.
const QA=preload("res://tests/aim_ranked_offers_test.gd")
const Aim=preload("res://scripts/aim_hub.gd")
const Calendar=preload("res://scripts/career_calendar.gd")

func _initialize() -> void:
	create_timer(8).timeout.connect(func(): quit(1))
	call_deferred("_run")

static func _crowd(day: int) -> Dictionary:
	var c:=QA.fixture()
	c.day=day
	c.calendar.minute=1170
	c.faceit_players=[]
	for i in range(1493):
		c.faceit_players.append({"id":"npc_%04d"%i,"name":"Probe%d"%i,"elo":1500+(i%11)*40,"npc_category":["GRINDER","CASUAL","VETERAN","STUDENT","SEMI_PRO","TALENT","STREAMER"][i%7],"skill":45.0,"career_life":{"club":""}})
	# A legacy save already hit the old global cap today.
	c.aim_hub.npc_last_day=day
	c.aim_hub.npc_duel_windows=[900]
	c.aim_hub.npc_duel_day_count=40 if Aim.Activity.weekend(day) else 20
	return c

func _capacity(day: int) -> bool:
	var c:=_crowd(day)
	var s: Dictionary=c.aim_hub
	var old_count:=int(s.npc_duel_day_count)
	var available:=Aim.ranked_pool(c)
	var parallel:=c.duplicate(true)
	var started:=Time.get_ticks_usec()
	var n:=Aim.advance_npc_duels(c,day)
	var cost:=Time.get_ticks_usec()-started
	assert(n>8 and n==floori(float(available.size())/2.0))
	assert(int(s.npc_duel_day_count)==old_count+n and s.npc_stats.size()==2*n)
	assert(s.npc_waiting.size()==available.size()%2 and s.npc_history.size()==mini(n,Aim.NPC_HISTORY_LIMIT))
	var ids:={}
	for row in s.npc_history:
		assert(int(row.minute)==1170 and row.a!=row.b and not ids.has(row.a) and not ids.has(row.b))
		ids[row.a]=true
		ids[row.b]=true
	for p in available:
		if not s.npc_stats.has(p.id): continue
		assert(int(s.npc_stats[p.id].played)==1)
		assert(int(p.npc_activity.aim_until)==Aim._stamp(c)+15 and int(p.npc_activity.until)==Aim._stamp(c)+30)
	assert(int(s.played)==0 and int(s.elo)==110 and int(c.calendar.energy)==100)
	parallel["_calendar_checkpoint_inflight"]=true
	var frame:=Engine.get_process_frames()
	var count:=await Aim.advance_npc_duels_cooperative(parallel,day,[],1170,self)
	var frames:=Engine.get_process_frames()-frame
	assert(count==n and int(parallel.calendar.minute)==1170 and parallel.aim_hub==s)
	assert(parallel.aim_monthly==c.aim_monthly and parallel.faceit_players==c.faceit_players)
	assert(Aim.advance_npc_duels(c,day)==0)
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(Aim.advance_npc_duels(restored,day)==0 and int(restored.aim_hub.npc_duel_day_count)==old_count+n)
	print("AIM point day=",day," eligible=",available.size()," pairs=",n," synchronous_us=",cost," cooperative_frames=",frames)
	return true

static func _intent(c: Dictionary,age: int,active: bool=true) -> Dictionary:
	return {"since":Aim._stamp(c)-age,"active":func():return active,"seed":1819}

static func _pair() -> Dictionary:
	var c:=QA.fixture()
	var pool:=Aim.ranked_pool(c)
	assert(pool.size()>=2)
	c.faceit_players=[pool[0],pool[1]]
	c.aim_hub.elo=500
	c.aim_hub.npc_delta[pool[0].id]=110
	c.aim_hub.npc_delta[pool[1].id]=115
	return c

static func _competition() -> bool:
	var c:=_pair()
	var peer:=str(c.faceit_players[1].id)
	assert(Aim.advance_npc_duels(c,2,[],-1,{},_intent(c,15))==0)
	var offer:=Aim.ranked_offer(c)
	assert(offer.id==peer and c.aim_hub.npc_stats.is_empty())
	var loaded: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(Aim.ranked_offer(loaded)==JSON.parse_string(JSON.stringify(offer)) and Aim.advance_npc_duels(loaded,2)==0)
	assert(int(Aim.decline_ranked(loaded,offer.ticket).delta)==-5 and Aim.ranked_wait(loaded)==30)
	assert(Aim.decline_ranked(loaded,offer.ticket).is_empty() and Aim.ranked_pool(loaded).size()==2)
	var young:=_pair()
	assert(Aim.advance_npc_duels(young,2,[],-1,{},_intent(young,0))==1)
	assert(Aim.ranked_offer(young).is_empty() and int(young.aim_hub.elo)==500)
	var cancelled:=_pair()
	assert(Aim.advance_npc_duels(cancelled,2,[],-1,{},_intent(cancelled,15,false))==1)
	assert(Aim.ranked_offer(cancelled).is_empty() and Aim.ranked_wait(cancelled)==0)
	var held:=_pair()
	var initial:=Aim.find_ranked(held,581)
	assert(Aim.advance_npc_duels(held,2)==0 and Aim.ranked_offer(held)==initial)
	var blocked:=_pair()
	Aim.Rules.social(blocked).blocked=[peer]
	assert(Aim.advance_npc_duels(blocked,2,[],-1,{},_intent(blocked,15))==0)
	assert(Aim.ranked_offer(blocked).id!=peer)
	var legacy:=_pair()
	legacy.aim_hub.npc_last_day=2
	assert(Aim.advance_npc_duels(legacy,2)==0 and Aim.advance_npc_duels(legacy,2)==0)
	return true

static func _busy() -> bool:
	for reason in ["party","excluded","queue","live","dm","fatigue","limit","pause","refusal","retired","ban"]:
		var c:=_pair()
		var p: Dictionary=c.faceit_players[0]
		var at:=Aim._stamp(c)
		var excluded: Array=[]
		match reason:
			"party": c.shared_faceit_queue={"human":{"party":[p.id]}}
			"excluded": excluded=[p.id]
			"queue": c.shared_faceit_queue={"entries":{p.id:{"since":at-1}}}
			"live": c.live_faceit={"active":[{"lobby":{"ours":[p]}}]}
			"dm": c.cybershoke={"ids":{p.id:true},"roster_until":at+12}
			"fatigue": Aim.Form.ensure(p).fatigue=69
			"limit": p.npc_activity.merge({"aim_count":6,"aim_day":2},true)
			"pause": p.npc_activity.until=at+1
			"refusal": c.aim_hub.ranked_suspensions={p.id:at+10}
			"retired": p.retired_day=2
			"ban": c.faceit_moderation={"bans":{p.id:3}}
		assert(Aim.advance_npc_duels(c,2,excluded)==0,reason)
		assert(not c.aim_hub.npc_waiting.has(p.id) and c.aim_hub.npc_stats.is_empty(),reason)
		assert(not Aim.ranked_pool(c).any(func(candidate):return candidate.id==p.id),reason)
	return true

static func _reservations() -> bool:
	# Active play lasts 15 minutes; the following rest is not a free gap.
	for offset in [10,20,45]:
		var c:=_pair()
		for p in c.faceit_players: p.npc_activity.cup_checkin=Aim._stamp(c)+offset
		assert(Aim.ranked_pool(c).is_empty())
		var matched:=Aim.advance_npc_duels(c,2,[],-1,{},_intent(c,15))
		assert(Aim.ranked_offer(c).is_empty())
		assert(matched==(1 if offset==45 else 0))
		for p in c.faceit_players: assert(int(p.npc_activity.cup_checkin)==Aim._stamp(c)+offset)
	return true

static func _midnight() -> bool:
	var c:=QA._window_fixture(5,23,59)
	assert(not c.is_empty() and Aim.advance_npc_duels(c,5)==0)
	var deadline:=Aim._arrival_end(c,c.faceit_players[0],5,1439)
	var loaded: Dictionary=JSON.parse_string(JSON.stringify(c))
	loaded.day=6
	loaded.calendar.minute=0
	assert(Aim.ranked_pool(loaded).size()==1)
	assert(Aim.advance_npc_duels(loaded,6,[],-1,{},_intent(loaded,1))==0)
	assert(int(Aim.ranked_offer(loaded).until)==deadline)
	loaded.calendar.minute=1
	assert(int(Aim.ranked_offer(loaded).until)==deadline)
	loaded.calendar.minute=deadline%1440
	assert(Aim.ranked_offer(loaded).is_empty())
	return true

func _calendar() -> bool:
	# Two genuine three-minute boundaries inside a single four-minute call.
	for seek in [false,true]:
		var c:=_pair()
		c.calendar.minute=1163
		# This snapshot is mid-window; no DM server has admitted either ID.
		var dm:=Calendar.DM.state(c)
		dm.bucket=floori(float(Aim._stamp(c))/15.0)
		dm.roster_until=(dm.bucket+1)*15
		var search:=_intent(c,15) if seek else {}
		var watch:=[]
		await Calendar.advance(c,4,true,[],self,Callable(),{},func(at:int):watch.append(at),Callable(),Callable(),search)
		assert(watch==[2604,2607] and Aim._stamp(c)==2607 and int(c.aim_hub.npc_duel_stamp)==2607)
		assert(not c.has("_calendar_checkpoint_inflight") and c.faceit_players.size()==2)
		if seek:
			assert(Aim.ranked_offer(c).created==2604 and c.aim_hub.npc_stats.is_empty())
		else:
			assert(c.aim_hub.npc_history.size()==1 and int(c.aim_hub.npc_history[0].minute)==1164)
	return true

func _run() -> void:
	assert(_competition() and _busy() and _midnight() and _reservations())
	assert(await _calendar())
	assert(await _capacity(2))
	assert(await _capacity(5))
	print("PASS: live demand, chronology, no world quotas, common queue, conflicts, JSON, ticket, refusal, daily rest, synchronous/cooperative parity")
	quit()
