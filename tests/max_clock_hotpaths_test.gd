extends SceneTree

# Fixed snapshots. No calendar transitions, generation or user saves.
const Clock=preload("res://scripts/career_calendar.gd")
const Queue=preload("res://scripts/shared_faceit_queue.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Batch=preload("res://scripts/simulation_batches.gd")
const DM=preload("res://scripts/cybershoke.gd")
const Roster=preload("res://scripts/cybershoke/roster.gd")

var failures:=0

func check(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize() -> void:
	call_deferred("_run")

func _queue(day: int) -> void:
	var people: Array=[]
	var modes:=["NORMAL","RECOVERY","VACATION","OFFSEASON","FREE_AGENT","BENCH","COMPETITION"]
	for i in 145:
		var p:={"id":"npc_%04d"%i,"skill":55.0,"elo":1300,"career_life":{},
			"development":{"age":17+i%37},"life_phase_v1":{"day":day,"mode":modes[i%modes.size()]},
			"life_rhythm_v2":{"day":day,"event":{},"factors":{"FACEIT":0.5+float(i%11)/10.0}}}
		if i%6==1: p["life_preferences"]={"FACEIT":float(i%9)/3.0}
		if i%6==2: p["ranked_psychology"]={"reaction":"CHASE","until":day}
		if i%6==3: p["ranked_psychology"]={"reaction":"REST","until":day}
		if i%6==4: p.erase("life_rhythm_v2")
		Activity.Form.ensure(p)
		Activity.ledger(p)
		people.append(p)
	var c:={"day":day,"faceit_players":people,"world_seed":"test","clock_faceit_v2":true,
		"living_world":{"personal_clock_day":day},"npc_generations":{"newcomers":0},
		"_calendar_checkpoint_inflight":true,"population_schema_v4":true,"catalog_media_removed_v1":true}
	var index:=Clock.DispatchIndex.new()
	index.idle_dm=true
	index.max_profile={"trace_max":true}
	for minute in [15,720,1080,1155,1320]:
		var expected:=c.duplicate(true)
		Queue.refresh(expected,day,minute)
		await Queue.refresh(c,day,minute,[],[],self,{},index)
		check(c==expected and Queue.entries_of(c).keys()==Queue.entries_of(expected).keys(),"arrival %d/%d"%[day,minute])
		var entries:=Queue.entries_of(c)
		var now:=Queue.stamp(day,minute)
		for i in 100:
			entries[people[i].id]={"since":now-2,"until":now if i%7==0 else now+30}
		people[3].npc_activity.until=now+15
		expected=c.duplicate(true)
		Queue.refresh(expected,day,minute,[],[people[1].id])
		await Queue.refresh(c,day,minute,[],[people[1].id],self,{},index)
		check(c==expected and Queue.entries_of(c).keys()==Queue.entries_of(expected).keys(),"cleanup %d/%d"%[day,minute])
	if Batch.world: check(index.max_profile.get("queue_later_native",0)>0,"later native")
	check(index.max_profile.get("queue_journal_polls",0)==5,"journal polls")
	print("MAX queue fixture ",day," native rows=",index.max_profile.get("queue_later_native",0))

func _rooms() -> void:
	var index:=Clock.DispatchIndex.new()
	index.idle_dm=true
	var players: Array=[]
	for i in 10: players.append({"id":"npc_%04d"%i})
	var lobby:={"ours":players.slice(0,5),"theirs":players.slice(5,10)}
	var c:={"_calendar_checkpoint_inflight":true,"live_faceit":{"active":[{"lobby":lobby}]}}
	var members: Variant=index.room_members(c)
	if not Batch.world:
		check(members==null,"disabled index")
		return
	check(members is Dictionary and members.size()==10,"build rooms")
	if not members is Dictionary: return
	members.clear()
	check(index.room_members(c).size()==10,"isolated room consumers")
	players[4].id="npc_8000"
	members=index.room_members(c)
	check(members.has("npc_8000") and not members.has("npc_0004"),"changed slot")
	players[4].id="npc_alt_8000_1"
	var sets:=index.room_snapshot(c)
	check(sets.owners.has("npc_8000") and not sets.owners.has("npc_alt_8000_1"),"aliases occupy one physical seat")
	check(sets.busy.has("npc_8000") and sets.busy.has("npc_alt_8000_1") and sets.ids[4]=="npc_alt_8000_1","matchmaking sees both IDs")
	check(sets.owners.is_read_only() and sets.busy.is_read_only() and sets.ids.is_read_only(),"immutable membership snapshot")
	# A different alias of the same owner invalidates the slot vector.
	index.idle_dm=false
	players[4].id="npc_alt_8000_2"
	sets=index.room_snapshot(c)
	check(sets.busy.has("npc_alt_8000_2") and not sets.busy.has("npc_alt_8000_1"),"active clock catches another account of the same owner")
	var private_ids: Dictionary=index.room_members(c)
	private_ids["excluded"]=true
	check(not index.room_members(c).has("excluded"),"roster exclusions stay private")
	lobby.ours.pop_back()
	check(index.room_members(c)==null,"incomplete restored rooms use the original scan")
	check(Batch.receipts[Batch.SAME_ROOMS]>0,"room cache hit")

func _dm() -> void:
	var ids: Dictionary={}
	var routes: Array=[[],[],[]]
	var expected: Array=[[],[],[]]
	var overrides: Dictionary={}
	for i in 120:
		var id:="npc_%04d"%i
		ids[id]=i
		var dest:=posmod((id+"/dm-server").hash(),3)
		routes[dest].append(i)
		if i%5==1: overrides[id]=(dest+1)%3
		expected[overrides.get(id,dest)].append(i)
	var original:=routes.duplicate(true)
	check(DM._camp_routes(routes,overrides,ids)==expected and routes==original,"camp order")
	var index:=Clock.DispatchIndex.new()
	index.slot_of=ids
	var club:={"roster":[{"id":"npc_0050"},{"id":"absent"},{"id":"npc_0003"},{"id":"npc_0050"}]}
	var world:={"club_market":{"clubs":{"test":club}}}
	var camp_day:=0
	for day in range(1,36):
		if DM.TrainingPlan.camp_day("test",day): camp_day=day
	check(camp_day>0 and DM._camp_slots(world,camp_day,index)==[3,50],"camp physical order")
	check(DM._camp_slots(world,1+camp_day%35,index).is_empty(),"non-camp day")
	if not Batch.world: return
	var distances:=PackedFloat64Array()
	distances.resize(721)
	distances.fill(1.0)
	var packet:=PackedFloat64Array()
	var scalar:=PackedFloat64Array()
	for i in 64:
		var input:=PackedFloat64Array([(i<<27)+(i*129<<34),i*20,42,1.1,930,390,i%2,i,1.2,0.9,1,1.1,1,i%2,90])
		packet.append_array(input)
		scalar.append_array(Batch.run([input,distances],[Batch.INTEREST]))
	check(scalar.size()==64 and scalar.has(0.0) and scalar.has(1.0) and scalar==Batch.run([packet,distances],[Batch.DM_INTEREST]),"DM packet vs scalar")
	packet.append(0)
	check(Batch.run([packet,distances],[Batch.DM_INTEREST]).is_empty(),"partial packet")

func _dm_boundaries() -> void:
	if not Batch.world: return
	var c:={"day":2,"living_world":{"personal_clock_day":2}}
	for age in [25,47]:
		var p:={"id":"npc_0108","skill":60.0,"elo":1500,"development":{"age":age},"career_life":{}}
		Activity.LifePhase.update(p,2,"",false,false)
		Activity.ledger(p)
		check(DM._can_quote_arrival_before_presence(c,p,2),"DM modern ledger")
		for high in [89,90]:
			for low in [8999,9000]:
				var draws: int=(high<<27)+(low<<34)
				var reference:=p.duplicate(true)
				var expected:=DM.wants(c,reference,2,1110,170,{}, {},-1,-1.0,null,true,false,null,draws)
				var packet:=PackedFloat64Array()
				var actual:=DM.wants(c,p,2,1110,170,{}, {},-1,-1.0,null,true,false,null,draws,null,packet)
				if actual:
					var decision:=Batch.run([packet,DM._preferred_distance],[Batch.DM_INTEREST])
					check(decision.size()==1,"DM one pending row")
					actual=decision.size()==1 and decision[0]==1
				check(expected==actual and reference==p,"DM capped draw %d/%d/%d"%[age,high,low])

func _dm_route_order() -> void:
	if not Batch.world: return
	# Force full rejected blocks, sparse survivors and wrap-around. Compare
	# all player mutations and the actual server order with a scalar scan.
	var players: Array=[]
	var excluded: Array=[]
	for i in 540:
		var id:="npc_%04d"%(i+100)
		var p:={"id":id,"name":id,"elo":1250,"skill":55.0,"career_life":{}}
		Activity.Form.ensure(p)
		Activity.ledger(p)
		if i<210 or i%7==0: excluded.append(id)
		players.append(p)
	var world:={"day":2,"faceit_players":players,"world_seed":"test","clock_faceit_v2":true,
		"living_world":{"personal_clock_day":2},"npc_generations":{"newcomers":0},
		"_calendar_checkpoint_inflight":true,"population_schema_v4":true,"catalog_media_removed_v1":true}
	var index:=Clock.DispatchIndex.new()
	index.idle_dm=true
	var admissions:=Batch.receipts[Batch.ADMISSION]+Batch.receipts[Batch.DM_ROUTE]
	for minute in [825,1140,1395]:
		var expected:=world.duplicate(true)
		var enabled:=Batch.enabled
		Batch.enabled=false
		await Roster._sync_roster(expected,1440+minute,excluded,true,Clock.DispatchIndex.new(),self)
		Batch.enabled=enabled
		await Roster._sync_roster(world,1440+minute,excluded,true,index,self)
		check(world==expected,"DM wrapped order and state at %d"%minute)
		excluded.reverse()
	if Batch.enabled:
		check(Batch.receipts[Batch.ADMISSION]+Batch.receipts[Batch.DM_ROUTE]>admissions,"DM route packets")

func _run() -> void:
	Batch.trace=true
	check(Batch.world==(OS.get_environment("NR_DISABLE_NATIVE")!="1"),"native configuration")
	_rooms()
	_dm()
	_dm_boundaries()
	await _dm_route_order()
	for day in [2,5,365]:
		await _queue(day)
	if failures==0: print("PASS MAX clock decisions native=",Batch.world)
	quit(0 if failures==0 else 1)
