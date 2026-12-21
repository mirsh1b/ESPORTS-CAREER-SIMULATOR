extends SceneTree
const Batch=preload("res://scripts/simulation_batches.gd")
const Policy=preload("res://scripts/ranked_search_policy.gd")
const World=preload("res://scripts/faceit_world.gd")
const Queue=preload("res://scripts/shared_faceit_queue.gd")
const Kernel=preload("res://scripts/dm_combat_kernel.gd")
const Route=preload("res://scripts/dm_view/cadence.gd")
const DM=preload("res://scripts/cybershoke.gd")
const Data=preload("res://scripts/game_data.gd")
var candidates: Array=[]
var entries: Dictionary={}
var initial: Dictionary
var roster: Array=[]
var powers: Dictionary={}
var failed:=false

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool,label: String) -> void:
	if not ok:
		failed=true
		push_error(label)
		quit(1)

func _run() -> void:
	if not Batch.available:
		push_error("Build the native payload first")
		quit(1)
		return
	for i in 200:
		var id:="npc_%04d"%i
		candidates.append({"id":id,"elo":800+(i*37%75)*50,"preferred_role":str(i%5),"rival_targets":["npc_0003"] if i%7==0 else []})
		entries[id]={"since":1080-i%61,"until":1079+i%9}
	for i in 20:
		var id:="you" if i==0 else "test_%02d"%i
		powers[id]=27.0+float(i%12)*6.0
		roster.append({"hs_rate":0.12+0.07*(i%7),"id":id,"name":id,"joined_at":981,"weapon":"AK-47","style":"BALANCED","habit":""})
	initial=Data.fresh_career()
	World.ensure_world(initial,Callable(),false)
	print("POPULATION ",initial.faceit_players.size())
	Batch.trace=true
	for op in 5:
		var before:=_case(op,false,true)
		var after:=_case(op,true,true)
		_require(Batch.receipts[op]>0,"missing native path %d"%op)
		_require(before[1]==after[1],"parity failed %d"%op)
		print("PARITY ",op," native batches ",Batch.receipts[op]," equal ",before[1]==after[1])
		if failed: return
	print("RECEIPTS ",Batch.receipts)
	for count in Batch.receipts.slice(0,8): _require(count>0,"unused module")
	if failed: return
	Batch.trace=false
	for op in 5:
		var times: Array=[[],[]]
		for trial in 12:
			for side in [trial%2,1-trial%2]:
				var record:=_case(op,side==1,false)
				if trial>0: times[side].append(record[0])
		for side in 2: times[side].sort()
		print("MEDIAN_US ",["pool_100","queue_refresh","dm_sync","partition_200","dm_120_ticks"][op]," before=",times[0][5]," after=",times[1][5])
	print("PASS five simulation paths")
	quit()

func _case(op: int,native: bool,compare: bool) -> Array:
	Batch.enabled=native
	Batch.world=false # isolate the original five paths
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	var c:=initial.duplicate(true) if op in [1,2] else {}
	var result: Array=[]
	var start:=Time.get_ticks_usec()
	match op:
		0:
			for i in (400 if compare else 100):
				var center:=float(candidates[i%200].elo)+float(i%2)*0.5
				var pool:=World.ranked_candidate_pool({},candidates,[],[candidates[i%200]],center,[100,400,2000,999999][i%4],1080,[],[],entries,i%10)
				if compare: result.append(pool)
		1:
			Queue.refresh(c,1,1080)
			if compare:
				Queue.refresh(c,1,1095)
				Queue.refresh(c,1,1110)
			if compare: result.append(c)
		2:
			DM.sync(c,1080)
			if compare:
				DM.sync(c,1095)
				DM.sync(c,1140)
			if compare: result.append(c)
		3:
			for i in 200:
				var a:=i%6
				var b:=(i/6)%6
				var teams:=Policy.partition(candidates.slice(0,a),candidates.slice(10-b,10),candidates.slice(a,10-b),rng,i%2==0)
				if compare: result.append([teams,rng.state])
		4:
			for map in (3 if compare else 1):
				var session:={"server":map}
				for packet in (40 if compare else 10):
					var roll:=Kernel.paced_roll(roster,powers,981+packet)
					var path:=Route.prepare_live(session,roster,[],12,982,{},func(a: int,b: int):return Kernel.paced_contact(a,b,roll))
					_require(Route.close_packet(session,path),"invalid packet")
					if compare:
						result.append([roll.rng.state,path.at,path.pairs,path.codes,path.fired_at,path.return_at,path.reply,path.due_at])
						for f in path.frames: result.append([f.pose,f.states,f.attention,f.audio])
					Route.settle(session,path)
				Route.stop(session)
	return [Time.get_ticks_usec()-start,result]
