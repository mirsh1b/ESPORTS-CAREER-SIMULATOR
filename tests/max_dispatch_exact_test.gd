extends SceneTree

const Batch=preload("res://scripts/simulation_batches.gd")
const Queue=preload("res://scripts/shared_faceit_queue.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Aim=preload("res://scripts/aim_hub.gd")
const DM=preload("res://scripts/cybershoke.gd")
const Scheduler=preload("res://scripts/compute_scheduler.gd")
const Roles=preload("res://scripts/role_system.gd")
const World=preload("res://scripts/faceit_world.gd")
const Band=preload("res://scripts/ranked_live_band.gd")

var checked:=0
var failures:=0

func check(ok: bool,label: String) -> void:
	checked+=1
	if not ok:
		if failures<8: printerr("FAIL ",label)
		failures+=1

func _initialize() -> void:
	call_deferred("_run")

func people(day: int) -> Array:
	var result: Array=[]
	for i in 64:
		var p:={"id":"npc_%04d"%i,"career_life":{},"elo":1300+i*13,"matches":i,
			"development":{"age":16+i%22,"potential":82.0,"talent_class":"ORDINARY"},
			"skill":44.0+i%20,"life_rhythm_v2":{"day":day,"event":{},"factors":{"AIM":1.3,"FACEIT":1.1}}}
		if i<24:
			p.id="npc_%06d"%(900300+i)
			p.npc_category="STREAMER"
			p.streamer_pack=true
		if i%3==0: p.adaptive_training={"plan":{"start":day,"until":day+2}}
		if i%6==1: p.life_phase_v1={"day":day,"mode":"BENCH"}
		if i%6==2: p.life_preferences={"FACEIT":1.23,"AIM":0.74}
		if i%6==3: p.life_rhythm_v2.event={"start":1110,"end":1180}
		if i%6==4: p.ranked_psychology={"until":day,"reaction":"CHASE"}
		Activity.Form.ensure(p)
		Activity.ledger(p)
		result.append(p)
	return result

func admissions(day: int) -> void:
	var rows:=people(day)
	var c:={"day":day,"living_world":{"personal_clock_day":day},"clock_faceit_v2":true}
	var aim_checks:=0
	var streamers:=0
	var dm_checks:=0
	for minute in range(1023,1080,3):
		var now:=Queue.stamp(day,minute)
		var scan:=Queue._scan_inputs(c,day,minute,false)
		var times:=Batch.run(rows,[Batch.DUELS,day,minute,scan.guards,0,64,{},{},now-3])
		check(times.size()==64,"duel packet")
		if times.size()!=64: return
		for i in rows.size():
			var p: Dictionary=rows[i]
			if times[i]<0: continue
			var window:=Aim._arrival(c,p,now,now-3)
			var joins:=window.y>now and Activity.can_train_aim(c,p,day,minute,{},Aim.NPC_DUEL_RESERVE)
			check(times[i]==(window.x+1 if joins else 0),"duel "+str([day,minute,p.id]))
			if joins:
				aim_checks+=1
				if i<24: streamers+=1
	for minute in [15,480,750,1065,1110,1190,1380]:
		var scan:=Queue._scan_inputs(c,day,minute,true)
		var now:=Queue.stamp(day,minute)
		var route:=range(64)
		var decisions:=Batch.run(rows,[Batch.DM_ROUTE,route,33,64,day,now/15,90,0,{},{},{},{},{},now,scan.guards])
		check(decisions.size()==65,"dm route")
		for i in range(1,decisions.size()):
			var slot:=(33+i-1)%64
			var code:=int(decisions[i])
			check((code&127)==i-1,"wrapped DM order")
			if code<128: continue
			var p: Dictionary=rows[slot]
			var expected:=DM.dm_available(c,p,day,minute,{},true,scan.fixtures,Activity.category(p),scan)
			check((code>=256)==expected,"DM "+str([p.id,day,minute]))
			if code>=384:
				check((code<512)==DM.daily_dm_intent(p,day,Activity.category(p)),"DM daily "+str([p.id,day,minute]))
			dm_checks+=1
		if day<=1: continue
		var window:=Activity.ranked_window(day,minute)
		var candidates:=Batch.run(rows,[Batch.VOLUNTEERS,0,64,day,minute,{},{},{},{},{},{},Activity.Athlete.DATA,window.time_factor,Activity.LifeTime.map_minutes(25)])
		var actual: Array=[]
		var expected: Array=[]
		for i in rows.size():
			if Activity._wants_ranked_in_window(rows[i],window): expected.append(i)
		for j in range(1,candidates.size(),2):
			var i:=-int(candidates[j])-1
			if candidates[j+1]==-2 or Activity._wants_ranked_in_window(rows[i],window): actual.append(i)
		check(actual==expected,"volunteers "+str([day,minute]))
	check(aim_checks>0 and streamers>0 and dm_checks>100,"admission coverage")

func payouts() -> void:
	var rows:=people(5).slice(0,10)
	var board: Array=[]
	var deltas: Dictionary={}
	var owners: Dictionary={}
	for i in 10:
		var p: Dictionary=rows[i]
		Roles.init_profile(p)
		p.role_skills.ENTRY=98.0
		owners[p.id]=p
		deltas[p.id]=20 if i<5 else -20
		board.append({"id":p.id,"role":Roles.ROLES[i%5],"team":i/5,"rating":0.75+i*.07})
	var progress:=Batch.run(rows,[Batch.PROGRESS,board,deltas,Roles.ROLES,1,25,World.FLOOR])
	check(progress.size()==110,"prepared results")
	if progress.size()!=110: return
	for i in 10:
		var a: Dictionary=rows[i].duplicate(true)
		var b: Dictionary=rows[i].duplicate(true)
		var role: String=board[i].role
		Roles.experience(a,role,.45 if i<5 else .30)
		for j in 5: b.role_skills[Roles.ROLES[j]]=progress[11*i+2+j]
		b.role_skills[role]=snappedf(b.role_skills[role],.001)
		b.role_matches[role]=int(b.role_matches.get(role,0))+1
		World._finish_live_player(a,board[i],5,i<5,25)
		World._finish_live_player(b,board[i],5,i<5,25,progress,11*i+7)
		check(var_to_bytes(a)==var_to_bytes(b) and progress[11*i+1]==maxi(World.FLOOR,a.elo+deltas[a.id]),"role and form")
	rows[2].role_skills.LURK=30
	check(Batch.run(rows,[Batch.PROGRESS,board,deltas,Roles.ROLES,1,25,World.FLOOR]).is_empty(),"legacy role replay")
	var loads:=Batch.run(rows,[Batch.DM_LOAD,owners,5,15,90])
	check(loads.size()==140,"DM step packet")
	if loads.size()==140:
		for i in 10:
			var form: Dictionary=rows[i].condition.duplicate()
			for j in 5:
				DM._dm_condition_load(form,3)
				check(form.fatigue==loads[i*14+4+j*2] and form.strain==loads[i*14+5+j*2],"DM step")
	var history: Dictionary={}
	var counts: Dictionary={}
	var sample: Array=[]
	for i in 10:
		var id: String=rows[i].id
		counts[id]=[i,4,1]
		sample.append({"id":id,"weapon":"AK","power":15,"sample_minutes":0,"k":0,"d":0,"hs":0,"sample_k":0,"sample_d":0,"sample_hs":0})
		if i<9: DM.DailyProfile.dm(history,id,5,"AK",[1,2,3],12)
	var ledger:=Batch.run(sample,[Batch.SETTLE,counts,15,15,150,{},history.profile_days,"5"])
	check(ledger.size()==220,"DM weapon packet")
	if ledger.size()==220:
		for i in 10:
			var id: String=rows[i].id
			DM.DailyProfile.dm(history,id,5,"AK",counts[id],15)
			var entry:=DM.DailyProfile.bucket(history,id,5)
			if i==9: check(ledger[22*i+18]==-1,"DM new weapon replay")
			else: check(ledger.slice(22*i+18,22*i+22)==PackedFloat64Array(entry.weapons.AK),"DM daily totals")
	var flags:=Batch.run(owners.keys(),[Batch.PROFILES,owners,{rows[0].id:true},{rows[1].id:true},{rows[2].id:true},0,10])
	check(flags==PackedFloat64Array([0,0,0,1,1,1,1,1,1,1]),"job and alias guard")

func _run() -> void:
	Batch.trace=true
	for day in [1,2,5,7]: admissions(day)
	payouts()
	var rows:=people(5)
	var entries: Dictionary={}
	for p in rows: entries[p.id]={"since":1110,"until":1160}
	var index:=Band.prepare(rows,entries,1140,World.Accounts.owner_id)
	check(index!=null and not index.neighbours.is_empty(),"native Elo index")
	if index!=null:
		for row in rows:
			var expected:=Queue.compatible_pool(entries,rows.filter(func(p): return p.id!=row.id),row.elo,250,1140)
			check(index.pool(row,250,0)==expected,"mutual radius")
	for op in range(Batch.VOLUNTEERS,Batch.DM_LOAD+1):
		check(Batch.receipts[op]>0,"missing native operation %d"%op)
		check(Batch.run([],[op]).is_empty(),"malformed packet")
	for limit in [1,4]:
		var calls: Array=[]
		calls.resize(13)
		calls.fill(0)
		var lock:=Mutex.new()
		var job:=func(index_id: int):
			lock.lock()
			calls[index_id]+=1
			lock.unlock()
		var handle:=Scheduler.begin_cooperative(job,calls.size(),limit)
		await Scheduler.finish_cooperative(handle,self)
		await Scheduler.finish_cooperative(handle,self)
		check(handle.joined and calls.count(1)==calls.size(),"wake and join exactly once")
	if failures==0: print("PASS MAX dispatch checks=",checked)
	quit(0 if failures==0 else 1)
