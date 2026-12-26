extends SceneTree
# Synthetic private rooms only. Exercise a real forced multi-wave scheduler
# comparison without a persistent save, clock, eligibility or config edit.
const Live := preload("res://scripts/live_faceit.gd")
const Match := preload("res://scripts/match_simulator.gd")
const Batch := preload("res://scripts/npc_match_batch.gd")
const WORKERS := 5
const ROOMS := 13
var checks:=0
var failures:=0

func _initialize()->void:call_deferred("_run")
func _check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("LIVE CPU SHARDS FAIL ",what)
func _room(number:int,alias_first:bool=false)->Dictionary:
	var roster:Array=[]
	for i in range(10):
		var id: String="npc_alt_0000_7" if alias_first and i==0 else "npc_%04d"%(number*10+i)
		roster.append({"id":id,"name":"Probe %d/%d"%[number,i],"skill":42.0+float(i)*2.1,"elo":1070+i*41,
			"preferred_role":["RIFLER","AWP","SUPPORT","ENTRY","IGL"][i%5]})
	var job:=Batch.job(roster.slice(0,5),roster.slice(5,10),["MIRAGE","ANUBIS","NUKE"][number%3],515100+number)
	job["id"]="cpu-shard/%d"%number
	job["rounds"]=3
	job["lobby"]["map"]=job["map"]
	job["lobby"]["round_balance_model"]=Match.ROUND_BALANCE_VERSION
	job["lobby"]["rating_model_version"]=Match.RatingV2.CURRENT
	job["lobby"]["overtime_rules_version"]=Match.ScoreRules.CURRENT
	return job

func _state(sim: Match)->Array:
	return [sim.result,sim.players,sim.score,sim.morale,sim.cohesion,sim.rng.state,
		sim.starts_ct,sim.finished,sim.pair_opportunities,sim.pair_assists,sim.pair_trades]

func _run()->void:
	var old_mode:int=Live.Cuda.mode
	Live.Cuda.mode=0
	var tasks:=0
	for slots in range(2,65):
		for n in range(slots+1,3*slots+1):
			var cursor:=0
			for i in range(slots):
				var span:=Live._cpu_shard_span(i,n,slots)
				_check(span.x==cursor and span.y>=1 and span.y<=3,"one bounded contiguous range per slot")
				cursor+=span.y
			_check(cursor==n,"every ordered index covered")
			tasks+=1
	var rooms:Array=[]
	var left:Array=[]
	var right:Array=[]
	var reference:=Live.new()
	var candidate:=Live.new()
	reference.coalesce_cpu_rounds=false
	candidate.coalesce_cpu_rounds=true
	for i in range(ROOMS):
		var room:=_room(i)
		rooms.append(room)
		left.append(reference.engine(room))
		right.append(candidate.engine(room))
	_check(Live._cpu_shard_count(rooms,right,WORKERS)==WORKERS,"known disjoint modern CPU rooms are eligible")
	var same_engines:Array=right.duplicate()
	same_engines[-1]=same_engines[0]
	_check(Live._cpu_shard_count(rooms,same_engines,WORKERS)==ROOMS,"aliased mutable engine remains ordinary")
	var overlap:Array=rooms.duplicate()
	var same_owner:=_room(22,true)
	overlap[-1]=same_owner
	if Live.SimBatch.enabled and Live.SimBatch.clock_batches:
		var old_world: bool=Live.SimBatch.world
		Live.SimBatch.world=true
		var boards:=right.map(func(sim): return sim.result.scoreboard)
		_check(Live._verified_rosters(rooms,[],false),"cold room ownership proof")
		_check(Live._verified_rosters(rooms,boards,false),"warm roster and scoreboard order")
		_check(not Live._verified_rosters(overlap,[],false),"alias requires owner resolution")
		boards[0]=boards[1]
		_check(not Live._verified_rosters(rooms,boards,true),"checked owners do not bypass board order")
		var repeated:=rooms.duplicate()
		repeated[-1]=rooms[0]
		_check(not Live._verified_rosters(repeated,[],false),"duplicate room rejected")
		Live.SimBatch.world=old_world
	var alias_engines:Array=right.duplicate()
	alias_engines[-1]=candidate.engine(same_owner)
	_check(Live._cpu_shard_count(overlap,alias_engines,WORKERS)==ROOMS,"different account of a reserved physical owner does not enter a chunk")
	var prior_roster:=var_to_bytes(rooms)
	for step in range(3):
		await reference._play_round_group_cooperative(rooms,0,left,WORKERS,self)
		await candidate._play_round_group_cooperative(rooms,0,right,WORKERS,self)
		for index in range(ROOMS):
			_check(var_to_bytes(_state(left[index]))==var_to_bytes(_state(right[index])),
				"exact independent RNG, full event order, gear/ledger/evidence and final state at room %d, step %d"%[index,step])
			var match_sim:Match=right[index]
			_check(match_sim.result["rounds"].size()==4+step,"one new round per admitted room")
			var copy:=candidate.match_result(rooms[index])
			copy["rounds"][0]["events"].clear()
			copy["lobby"]["ours"].clear()
			_check(candidate.match_result(rooms[index])==reference.match_result(rooms[index]),"readers never receive backing containers")
		var stats:=candidate.cpu_round_dispatch_counts()
		_check(stats=={"groups":step+1,"round_calls":ROOMS*(step+1),"worker_slots":WORKERS*(step+1)},
			"all calls ran while separately counting submitted slots")
	_check(reference.cpu_round_dispatch_counts()=={"groups":0,"round_calls":0,"worker_slots":0},"ordinary per-room baseline chosen")
	_check(candidate._round_views.is_empty() and reference._round_views.is_empty() and var_to_bytes(rooms)==prior_roster,"no unpublished view or saved slot changed")
	# 13 rooms exceed the former 3 x 4 ceiling. Force the shared cursor
	# even on a larger machine and compare every engine after publication.
	candidate.wide_cpu_shards=true
	candidate.balance_cpu_jobs=true
	await reference._play_round_group_cooperative(rooms,0,left,4,self)
	await candidate._play_round_group_cooperative(rooms,0,right,4,self)
	_check(candidate.cpu_round_dispatch_counts()=={"groups":4,"round_calls":52,"worker_slots":19},"wide dispatch occupied four slots")
	for index in ROOMS:
		_check(var_to_bytes(_state(left[index]))==var_to_bytes(_state(right[index])),"exact wide round %d"%index)
	_check(candidate._round_views.is_empty() and var_to_bytes(rooms)==prior_roster,"wide dispatch cleaned up")
	Live.Cuda.mode=old_mode
	print("LIVE CPU SHARDS ",JSON.stringify({"layouts":tasks,"rooms":ROOMS,"rounds":52,"submitted_slots":19,"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
