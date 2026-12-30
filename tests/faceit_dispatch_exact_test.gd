extends SceneTree

const Queue=preload("res://scripts/shared_faceit_queue.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Batch=preload("res://scripts/simulation_batches.gd")
const Policy=preload("res://scripts/ranked_search_policy.gd")

var checked:=0
var failed:=0
var resolved:=0

func check(ok: bool,label: String) -> void:
	checked+=1
	if not ok:
		failed+=1
		if failed<10: printerr("FAIL ",label)

func presence() -> void:
	for day in [1,2,5,6,7,8]:
		var c:={"day":day,"clock_faceit_v2":true,"living_world":{"personal_clock_day":day}}
		var rows: Array=[]
		var people: Dictionary={}
		for i in 48:
			var id:="npc_%04d"%i if i!=47 else "npc_900130"
			var p:={"id":id,"career_life":{},"development":{"age":16+i%20},"skill":float(30+i),"life_rhythm_v2":{"day":day,"event":{}}}
			if i%7==0: p["npc_category"]="STREAMER"
			if i%5==1: p["ranked_psychology"]={"reaction":"CHASE","until":day-i%2}
			if i%5==2: p["generation_v2"]={"direction":"COMPETITIVE"}
			if i%5==3: p.life_rhythm_v2.event={"start":1110,"end":1180}
			if i%5==4: p["life_intervals"]=[{"kind":"TRAINING","start":Queue.stamp(day,1060),"end":Queue.stamp(day,1140)}]
			Activity.Form.ensure(p)
			Activity.ledger(p)
			rows.append(p)
			people[id]=p
		for minute in [0,239,420,479,610,720,745,850,919,1030,1080,1109,1110,1139,1140,1155,1180,1240,1319,1320,1439]:
			var inputs:=Queue._scan_inputs(c,day,minute,true)
			var answers:=Queue._online_batch(rows,0,day,minute,inputs)
			var ids:=people.keys()
			check(answers.size()==rows.size() and answers.slice(3)==Queue._online_batch(ids,3,day,minute,inputs,people),"owner lookup")
			if answers.size()!=rows.size(): return
			for i in rows.size():
				var p: Dictionary=rows[i]
				var clone:=p.duplicate(true)
				var expected:=Activity.can_play(c,clone,day,minute)
				var actual:=Queue._online(c,p,day,minute,inputs,answers[i])
				if answers[i]>=0: resolved+=1
				check(expected==actual and clone==p,"%s day %d minute %d"%[p.id,day,minute])
		var probe:=Queue._scan_inputs(c,day,1270,false)
		for guard in probe.guards.size():
			var original: Dictionary=probe.guards[guard]
			probe.guards[guard]={rows[0].id:true}
			check(Queue._online_batch(rows,0,day,1270,probe)[0]==-1,"reservation %d"%guard)
			probe.guards[guard]=original
		# Change the plan inputs without changing the owner or the date.
		for phase in 3:
			for p in rows:
				p.development.age=[19,29,44][phase]
				p.ranked_psychology={"reaction":"CHASE","until":day-phase}
				p.life_rhythm_v2.event={"start":1200,"end":1300} if phase==1 else {}
			for minute in [15,810,1270]:
				var answers:=Queue._online_batch(rows,0,day,minute,Queue._scan_inputs(c,day,minute,true))
				for i in rows.size():
					var clone: Dictionary=rows[i].duplicate(true)
					var expected:=Activity.can_play(c,clone,day,minute)
					check(answers[i]<0 or (answers[i]==1)==expected,"updated schedule %d/%d/%d"%[day,phase,minute])
		rows[0].condition.fatigue=60.0
		rows[1].npc_activity.until=Queue.stamp(day,1271)
		rows[2].erase("npc_activity")
		rows[3].career_life.club="Club"
		check(Queue._online_batch(rows,0,day,1270,probe).slice(0,4)==PackedFloat64Array([-1,-1,-1,-1]),"live restrictions")
	check(resolved>5000,"coverage")

func club_presence() -> void:
	Activity._load_clubs()
	var online:=0
	var blocked:=0
	for day in [1,2,6]:
		var c:={"day":day,"clock_faceit_v2":true,"living_world":{"personal_clock_day":day}}
		var rows: Array=[]
		var slots: Dictionary={}
		for i in 36:
			var tier: String=["T1","T2","T3"][i%3]
			var p:={"id":"npc_%04d"%(100+i),"career_life":{"club":Activity.division_tags[tier][0]},"life_rhythm_v2":{"day":day,"event":{}}}
			if i%2==0: p.career_life.club_tier=tier
			if i%5==0: p.life_phase_v1={"day":day,"bench":true}
			Activity.Form.ensure(p)
			Activity.ledger(p)
			slots[p.id]=i
			rows.append(p)
		for minute in [180,840,960,1030,1140,1260,1410]:
			var inputs:=Queue._scan_inputs(c,day,minute,true)
			if inputs.fixtures!=null:
				for p in rows: inputs.fixtures.clubs[p.career_life.club]={"kind":"IN TOURNAMENT","maps":3}
			var answers:=Queue._online_batch(rows,0,day,minute,inputs)
			var packed:=Batch.run(slots.keys(),[Batch.QUEUE_SLOTS,day,minute,inputs.guards+[Activity.tiers],0,rows.size(),rows,slots])
			check(answers.size()==rows.size() and packed.size()==rows.size(),"club packets")
			if answers.size()!=rows.size() or packed.size()!=rows.size(): return
			for i in rows.size():
				var p: Dictionary=rows[i]
				var clone:=p.duplicate(true)
				var expected:=Activity.can_play(c,clone,day,minute,false,inputs.fixtures)
				var actual:=Queue._online(c,p,day,minute,inputs,answers[i])
				check(expected==actual and clone==p,"club %s day %d minute %d"%[p.id,day,minute])
				check(packed[i]==(i+1 if answers[i]==1 else (-i-1 if answers[i]==0 else 0)),"club slot")
				if answers[i]==1:
					if actual: online+=1
					else: blocked+=1
	check(online>0 and blocked>0,"club hours and bookings")

func arrivals() -> void:
	# Two distinct Godot strings with the same DJB2 hash.
	var ids:=[{"id":"ab"},{"id":"bA"}]
	var query:=[Batch.QUEUE,0,2,1,0,{},{},{},{},{}]
	check("ab".hash()=="bA".hash() and Batch.run(ids,query).size()==5,"queue hash collision")
	ids[1].id="ab"
	check(Batch.run(ids,query).is_empty(),"duplicate ID must replay")
	var rows: Array=[]
	for i in 128:
		var p:={"id":"npc_%04d"%i,"career_life":{},"development":{"age":16+i%28},"skill":float(30+i%60)}
		if i%6==0: p["ranked_psychology"]={"reaction":"CHASE","until":1}
		if i%6==1: p["npc_category"]="STREAMER"
		if i%6==2: p["generation_v2"]={"direction":"CASUAL"}
		if i%6==3: p["pro_retired_day_v1"]=1
		if i%6==4: p.career_life.mix="team"
		rows.append(p)
	var busy:={rows[11].id:true}
	var entries:={rows[13].id:{"since":0}}
	for minute in [0,419,720,1035,1200,1439]:
		var args:=[Batch.QUEUE,0,128,1,minute,busy,{},entries,{},{}]
		var reference:=Batch.run(rows,args)
		var window:=Activity.ranked_window(1,minute)
		var expected: Array=[]
		for i in range(1,reference.size(),2):
			var code:=int(reference[i])
			if code>=0 or Activity._wants_ranked_in_window(rows[-1-code],window,"",null,int(reference[i+1])):
				expected.append(code)
		args[0]=Batch.ARRIVALS
		args.append({})
		args.append(Activity.Athlete.DATA)
		Activity._load_clubs()
		for use_tiers in [false,true]:
			if use_tiers: args.append(Activity.tiers)
			var fused:=Batch.run(rows,args)
			var actual: Array=[]
			var positives:=0
			for i in range(1,fused.size(),2):
				var code:=int(fused[i])
				if fused[i+1]==-2: positives+=1
				if code>=0 or fused[i+1]==-2 or Activity._wants_ranked_in_window(rows[-1-code],window,"",null,int(fused[i+1])):
					actual.append(code)
			check(positives>0 and actual==expected and fused[0]==128,"arrival order %d"%minute)

func worker_arrivals() -> void:
	var day:=223
	var minute:=1215
	var c:={"day":day,"clock_faceit_v2":true,"living_world":{"personal_clock_day":day},
		"faceit_players":[],"population_schema_v4":true,"catalog_media_removed_v2":true,
		"npc_generations":{"newcomers":1},"_world_generation_active":true}
	var workers: Array=[]
	for i in 160:
		var p:={"id":"npc_%04d"%i,"career_life":{},"development":{"age":23},"skill":50.0,"elo":1500,
			"life_rhythm_v2":{"day":day,"factors":{"FACEIT":1.1},"event":{}}}
		if i%13==0: p.staff_start=9
		Activity.Form.ensure(p)
		Activity.ledger(p)
		c.faceit_players.append(p)
		if not p.has("staff_start") and not Activity.wants_ranked(p,day,minute) and Activity.can_play(c,p,day,minute):
			workers.append(p.id)
	check(workers.size()>=4,"working non-volunteers")
	if workers.size()<4: return
	# The unlabelled job and its indexed helper are absent from telemetry.
	# Both must still get their paid shift even after a lost voluntary roll.
	var shift:={"day":day,"start":minute,"end":minute+90}
	c.darknet_service={"npc_active":{
			workers[0]:{"id":"legacy","deadline":day,"work_shift":shift},
			workers[2]:{"kind":"BOOST","start":900,"target":1100,"deadline":day,"work_shift":shift,"helper":workers[3]}},
		"npc_helpers":{workers[1]:workers[0],workers[3]:workers[2]}}
	c.faceit_moderation={"bans":{workers[3]:day+1}}
	var reference:=c.duplicate(true)
	Queue.refresh(reference,day,minute)
	var dispatch:=preload("res://scripts/career_calendar.gd").DispatchIndex.new()
	dispatch.generation=true
	var calls:=Batch.receipts[Batch.VOLUNTEERS]
	Queue.refresh(c,day,minute,[],[],null,{},dispatch)
	check(Batch.receipts[Batch.VOLUNTEERS]>calls,"mixed volunteer and paid arrival packet")
	for i in workers.slice(0,3): check(Queue.queued(c,i),"paid admission "+i)
	check(not Queue.queued(c,workers[3]),"banned helper")
	check(var_to_bytes(c)==var_to_bytes(reference),"paid shifts, samples, exact insertion order and roster")
	for career in [c,reference]:
		career.faceit_moderation.bans[workers[0]]=day+1
		career.faceit_moderation.bans[workers[1]]=day
	Queue.refresh(reference,day,minute+3)
	Queue.refresh(c,day,minute+3,[],[],null,{},dispatch)
	check(not Queue.queued(c,workers[0]) and Queue.queued(c,workers[1]),"live and expired bans")
	check(var_to_bytes(c)==var_to_bytes(reference),"mixed queue cleanup and unrelated bans")

func assembly() -> void:
	var players: Array=[]
	var entries: Dictionary={}
	for i in 32:
		var id:="npc_%04d"%i
		players.append({"id":id,"elo":1300.0+i*27.5,"preferred_role":["ENTRY","AWP","SUPPORT"][i%3]})
		entries[id]={"since":980+i%4}
	var waiting:=func(id: String) -> int: return Queue.waiting_in(entries,id,1000)
	var rng:=RandomNumberGenerator.new()
	for seed_value in 180:
		rng.seed=seed_value
		var state:=rng.state
		var a:=1+seed_value%5
		var b:=(seed_value/5)%6
		var wide:=bool(seed_value%2)
		var allies:=players.slice(0,a)
		var enemies:=players.slice(a,a+b)
		var start:=mini(10,a+b+seed_value%3)
		var picked:=players.slice(a+b,start)
		var pool:=players.slice(start,10 if seed_value%4==0 else 32)
		var reference:=picked.duplicate()
		var left:=pool.duplicate()
		while reference.size()<10-a-b:
			reference.append(left.pop_at(Policy.pick_index(left,rng,waiting,allies+enemies+reference)))
		var expected:=Policy.partition(allies,enemies,reference,rng,wide)
		var end:=rng.state
		rng.state=state
		var actual:=Batch.assemble(pool,entries,1000,allies,enemies,picked,rng,wide)
		check(rng.state==end and actual==expected and picked==reference,"roster %d"%seed_value)
	players[9].rival_targets=["npc_0001"]
	var before:=rng.state
	var picked: Array=[]
	check(Batch.assemble(players.slice(1),entries,1000,[players[0]],[],picked,rng,false).is_empty() and picked.is_empty() and rng.state==before,"rival replay")

func dm_forecasts() -> void:
	var ids: Array=["npc_изменённый"]
	for i in 256: ids.append("npc_%04d"%i)
	var slots:=range(ids.size())
	var hours:=preload("res://scripts/calendar/arrival_rolls.gd")._build(23,25,ids,true,true)
	for hour in [23,24]:
		var day: int=hour/24+1
		var fast:=Batch.run(ids,[Batch.DM_HOUR,day,hour*4])
		check(fast.size()==4*ids.size(),"hour size")
		for q in 4:
			var oracle:=Batch.run(ids,[Batch.DRAWS,slots,day,hour*4+q])
			check(oracle==fast.slice(q*ids.size(),(q+1)*ids.size()) and oracle==hours[hour].dm[q],"hour minute %d"%q)
	check(Batch.run([{}],[Batch.DM_HOUR,1,0]).is_empty(),"malformed hour")
	print("CHECK DM hour slots=",ids.size()*8)

func _initialize() -> void:
	Batch.trace=true
	presence()
	club_presence()
	worker_arrivals()
	dm_forecasts()
	arrivals()
	assembly()
	check(Batch.receipts[Batch.ASSEMBLE]==180 and Batch.receipts[Batch.ONLINE]>0,"native receipts")
	if failed==0: print("PASS FACEIT dispatch checks=",checked," resolved=",resolved)
	quit(0 if failed==0 else 1)
