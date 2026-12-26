extends SceneTree
const Batch=preload("res://scripts/simulation_batches.gd")
const DM=preload("res://scripts/cybershoke.gd")
const Data=preload("res://scripts/game_data.gd")
const World=preload("res://scripts/faceit_world.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Scheduler=preload("res://scripts/compute_scheduler.gd")
var initial: Dictionary
var failures:=0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,msg: String) -> void:
	if not ok:
		failures+=1
		push_error(msg)

func _owners() -> void:
	var schedule:=Calendar.AimSchedule.new()
	var people: Array=[{"id":"npc_a"},{"id":"npc_b"}]
	var c:={"_calendar_checkpoint_inflight":true,"population_schema_v4":true,"catalog_media_removed_v3":true,"npc_generations":{"newcomers":0},"faceit_players":people}
	for step in 7:
		var index:=Calendar.DispatchIndex.new()
		index.aim=schedule
		match step:
			1: people[0]=people[0].duplicate(true)
			2: people.append({"id":"npc_c"})
			3: people.reverse()
			4: people[1].id="npc_d"
			5: people.pop_back()
			6: people.append(people[0])
		check(index.prepare(c)==(step!=6),"owner validation")
		if step!=6:
			for i in people.size():
				check(is_same(index.by_id[people[i].id],people[i]) and index.slot_of[people[i].id]==i,"stale profile")

func _draws() -> void:
	var people: Array=initial.faceit_players
	var checks:=0
	for day in [1,6,3650]:
		var bucket: int=(day-1)*96+74
		var results:=Batch.run(people,[Batch.DRAWS,range(people.size()),day,bucket])
		check(results.size()==people.size(),"draw count")
		for i in people.size():
			var p: Dictionary=people[i]
			var bits:=int(results[i])
			for spec in [["dm-day/%d"%day,100,0,127],["dm-pro-public-day-v2/%d"%day,100,7,127],["dm-preferred-time/%d"%day,101,14,127],["dm-affinity-v3",41,21,63],["dm-arrival/%d"%bucket,100,27,127],["dm-arrival/%d"%bucket,10000,34,16383]]:
				check(((bits>>spec[2])&spec[3])==DM._personal_choice(p,spec[0],spec[1]),"choice mismatch")
				checks+=1
	print("WORLD_DRAWS checks=",checks," failures=",failures)

func _case(mode: int,verify: bool) -> Array:
	Batch.world=mode in [1,2,4]
	var c:=initial.duplicate(true)
	var start:=Time.get_ticks_usec()
	DM.sync(c,1080)
	var sync:=Time.get_ticks_usec()-start
	var s:=DM.state(c)
	start=Time.get_ticks_usec()
	var wave:=DM._prepare_independent_dm_wave(c,s,1095,true)
	var prepare:=Time.get_ticks_usec()-start
	check(not wave.is_empty(),"no independent wave")
	var packets: Array=wave.packets
	var contexts: Array=[]
	for i in packets.size(): contexts.append({"measure_route":true})
	var execute:=func(i: int): DM._roll_slice_packet(packets[i],contexts[i])
	start=Time.get_ticks_usec()
	if mode>=2:
		var generation:=mode in [4,5]
		var priority:=Scheduler.GENERATION if generation else Scheduler.WORLD
		Scheduler.run_sync(execute,packets.size(),packets.size(),priority,"DM parity",generation and Batch.world)
	else:
		for i in packets.size(): execute.call(i)
	var combat:=Time.get_ticks_usec()-start
	var states: Array=[]
	for i in packets.size():
		if verify:
			check(contexts[i].backend==("script" if mode in [0,3,5] else "native"),"unexpected backend")
			if mode>=2 and Scheduler.capacity()>1: check(contexts[i].worker,"missing worker")
			states.append([packets[i].rng.state,packets[i].counts,packets[i].fluctuating,packets[i].prefix,packets[i].weights,packets[i].ranking])
	start=Time.get_ticks_usec()
	DM._publish_independent_dm_wave(c,s,1095,wave)
	var publish:=Time.get_ticks_usec()-start
	if verify:
		states.append(c)
		DM.sync(c,1095)
		DM.advance(c,1095,8)
		DM.advance(c,1103,7)
		DM.sync(c,1140)
	return [[sync,prepare,combat,publish],states]

func _difference(a: Variant,b: Variant,path: String) -> void:
	if a is Dictionary and b is Dictionary:
		for key in a:
			if not b.has(key) or a[key]!=b[key]:
				_difference(a[key],b.get(key),path+"/"+str(key))
				return
	elif a is Array and b is Array:
		for i in mini(a.size(),b.size()):
			if a[i]!=b[i]:
				_difference(a[i],b[i],path+"/"+str(i))
				return
	print("FIRST_DIFF ",path," types=",typeof(a),"/",typeof(b))
	if typeof(a)<TYPE_DICTIONARY: print("VALUES ",a," ",b," bytes ",var_to_bytes(a).hex_encode()," ",var_to_bytes(b).hex_encode())

func _completion() -> void:
	for priority in [Scheduler.GENERATION,Scheduler.WORLD]:
		for limit in [1,3]:
			for trial in 20:
				var calls: Array=[0,0,0]
				var job:=func(i: int): calls[i]+=1
				Scheduler.run_sync(job,3,limit,priority,"DM completion",true)
				check(calls==[1,1,1],"completion missing or repeated")
	check(Scheduler.metrics().running_groups==0,"unjoined group")

func _run() -> void:
	if not Batch.world:
		push_error("Missing native world backend")
		quit(1)
		return
	seed(123456)
	initial=Data.fresh_career()
	initial["injury_seed"]=123456
	initial["npc_generations"]={"birth_seed_v2":"max-probe-v1"}
	World.ensure_world(initial,Callable(),false)
	Scheduler.start_dispatcher()
	_completion()
	Batch.trace=true
	_owners()
	_draws()
	var serial:=_case(0,true)
	var threaded:=_case(3,true)
	var generation:=_case(5,true)
	# Godot's exp can differ at the last bit on a pool thread even
	# without the extension. Compare every field on its original route.
	for mode in [1,2,4]:
		var reference:=serial if mode==1 else (threaded if mode==2 else generation)
		var receipt:=_case(mode,true)
		if receipt[1]!=reference[1]: _difference(receipt[1],reference[1],"case")
		check(receipt[1]==reference[1],"world parity %d"%mode)
		for i in range(receipt[1].size()-1):
			check(receipt[1][i].slice(0,5)==serial[1][i].slice(0,5),"cross-thread RNG, events or inputs")
		print("WORLD_PHASE mode=",mode," failures=",failures)
	print("ORIGINAL_SERIAL_POOL_EQUAL ",serial[1]==threaded[1])
	print("WORLD_BATCHES ",Batch.receipts)
	for i in range(8,13): check(Batch.receipts[i]>0,"missing operation %d"%i)
	Batch.trace=false
	if failures==0:
		# Script/native serial 0/1, pooled native/script 2/3,
		# grouped world generation native/script 4/5.
		var results: Array=[[],[],[],[],[],[]]
		for trial in 9:
			for offset in results.size():
				var mode: int=(trial+offset)%results.size()
				results[mode].append(_case(mode,false)[0])
			print("WORLD_BENCH sample=",trial+1,"/9")
		for mode in results.size():
			var medians: Array=[]
			for i in 4:
				var times: Array=[]
				for sample in results[mode]: times.append(sample[i])
				times.sort()
				medians.append(times[4])
			print("DM_MEDIAN_US mode=",mode," sync/prepare/combat/publish=",medians)
	Scheduler.stop_dispatcher()
	if failures==0: print("PASS world batches")
	quit(int(failures!=0))
