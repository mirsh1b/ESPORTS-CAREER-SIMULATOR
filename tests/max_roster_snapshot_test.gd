extends SceneTree

const History=preload("res://scripts/profile_history_snapshot.gd")

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var players: Array=[]
	for i in 513:
		players.append({"id":"npc_%d"%i,"elo":1500,"stats":{"wins":0,"maps":[1,2,3]},
			"development":{"history_v1":[{"day":1,"aim":0.123456789012345}]},"condition":{"history":[]}})
	var cache:=History.Roster.new()
	var old:=History.capture(cache,players)
	assert(cache.reused==0 and old==players)
	var same:=History.capture(cache,players)
	assert(cache.reused==players.size() and is_same(old[32],same[32]))
	print("MAX roster unchanged=",cache.reused," helpers=",cache.helpers)
	players[0].elo=1500.0
	players[70].stats.maps[1]=7
	players[130].development.history_v1[0].aim+=0.000000000000001
	players[260]=players[260].duplicate(true)
	players[260].stats.wins=4
	players[390].condition.history.append({"form":2})
	players[512]={"id":"replacement"}
	var current:=History.capture(cache,players)
	assert(cache.reused==507 and current==players)
	assert(typeof(current[0].elo)==TYPE_FLOAT and typeof(old[0].elo)==TYPE_INT)
	assert(old[70].stats.maps==[1,2,3] and old[260].stats.wins==0 and old[390].condition.history.is_empty())
	assert(JSON.stringify(current,"",true,true)==JSON.stringify(players,"",true,true))
	print("MAX roster corrected=",players.size()-cache.reused)
	# Duplicate(), followed by concurrent indexed writes into one array,
	# can leave live references in an otherwise equal-looking snapshot.
	for step in 8:
		var changed:=0
		for i in range(step,players.size()-1,10):
			players[i].stats.wins+=1
			changed+=1
		var copy:=History.capture(cache,players)
		assert(cache.reused==players.size()-changed)
		var matches:=0
		for i in players.size():
			assert(not is_same(copy[i],players[i]))
			if i<players.size()-1: assert(not is_same(copy[i].stats,players[i].stats))
			if is_same(copy[i],current[i]): matches+=1
		assert(matches==cache.reused and copy==players)
		current=copy
	print("MAX roster isolated repeat batches=8")
	players.reverse()
	players.pop_back()
	players.append(["legacy",{"a":1}])
	var serial:=History.capture(cache,players,false)
	assert(cache.helpers==0 and serial==players)
	players.back()[1].a=9
	assert(serial.back()[1].a==1)
	var c:={"faceit_players":players,"npc_generations":{"retired":{"other":players[1]}}}
	var snapshot:=History.career(c,cache)
	assert(snapshot==History.career(c))
	players[1].stats.maps[0]=42
	assert(snapshot.faceit_players[1].stats.maps[0]==1 and snapshot.npc_generations.retired.other.stats.maps[0]==1)
	var typed: Array[Dictionary]=[{"id":"npc_test","history":[1]}]
	var detached:=History.capture(cache,typed)
	assert(detached.is_same_typed(typed) and detached==typed and not is_same(typed[0],detached[0]))
	cache.clear()
	assert(cache.previous.is_empty() and cache.reused==0)
	print("PASS MAX roster snapshot")
	quit()
