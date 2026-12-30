extends SceneTree
const Schema=preload("res://scripts/save_schema.gd")
const Release=preload("res://scripts/save_manager/exit_release.gd")
const Codec=preload("res://scripts/career_save_codec.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var queue:=Codec.TableQueue.new()
	queue.background=true
	queue.parallel_cap=6
	queue.set_budget({"free":12000*1024*1024},12)
	assert(queue.limit==6 and queue.field_limit==5)
	queue.set_budget({"free":1200*1024*1024},12)
	assert(queue.limit==3 and queue.field_limit==2)
	# Hand-built detached JSON-shaped rows: no real career, match, or time advance.
	var seed: Dictionary={"player_name":"PerfQA","elo":850,"day":120,
		"faceit_players":[],"identity_knowledge_v1":{},"team_chemistry":{}}
	for i in 160:
		seed.faceit_players.append({"id":"npc_%04d"%i,
			"elo":399+i%20,"history":[{"day":1,"id":"match_%d"%i},null,"bad"],
			"career_chronicle":{"version":1,"samples":[1,650+i,0,2,660+i,1]}})
	seed.faceit_players.append({"id":"npc_0000","elo":9999})
	seed.faceit_players.append({"id":"you","elo":9999})
	seed.faceit_players.append(null)
	var preserved:=seed.duplicate(true)
	var serial:=Schema.normalize(seed,false,false)
	assert(seed==preserved,"Public normalization must not mutate the caller")
	var detached:=Schema.normalize(seed.duplicate(true),true,true,true)
	assert(var_to_bytes(serial)==var_to_bytes(detached),"Private roster normalization must match the serial route exactly")
	assert(detached.faceit_players.size()==160)
	assert(detached.faceit_players[0].elo==400)
	assert(detached.faceit_players[0].history.size()==1)
	assert(detached.faceit_players[0].career_chronicle.samples is PackedInt32Array)
	# Teardown owns the root reference only. Other holders must retain
	# every nested row and collection, even when jobs run in parallel.
	var shared: Dictionary={"payload":[{"count":7,"tag":"fixture"}]}
	var world: Dictionary={"faceit_players":[],"identity_knowledge_v1":{},"team_chemistry":{}}
	for i in 160: world.faceit_players.append({"id":"npc_%04d"%i,"shared":shared})
	if not OS.has_feature("web") and OS.get_processor_count()>=4:
		Release.new().run(world)
		assert(world.is_empty())
		assert(shared.payload[0].count==7 and shared.payload[0].tag=="fixture")
	print("PASS: private roster equals serial normalization, duplicate/invalid rows handled, shared teardown references intact")
	quit(0)
