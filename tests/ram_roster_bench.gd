extends SceneTree
# Fixed records, no simulation or file IO. Run each revision in a fresh
# process with SAVE_BENCH_PHASE=before or after for independent peaks.
const History=preload("res://scripts/profile_history_snapshot.gd")
const COUNT:=513
const ROWS:=64

func _initialize() -> void:
	_run.call_deferred()

func _measure(stage: String,started: int,cache: History.Roster) -> int:
	var now:=Time.get_ticks_usec()
	print("RAM_ROSTER ",JSON.stringify({"phase":OS.get_environment("SAVE_BENCH_PHASE"),
		"stage":stage,"profiles":COUNT,"rows_per_profile":ROWS,"reused":cache.reused,
		"helpers":cache.helpers,"elapsed_us":now-started,"memory_bytes":OS.get_static_memory_usage(),
		"peak_bytes":OS.get_static_memory_peak_usage()}))
	return now

func _run() -> void:
	var cache:=History.Roster.new()
	var players: Array[Dictionary]=[]
	var start:=_measure("start",Time.get_ticks_usec(),cache)
	for i in COUNT:
		var matches: Array=[]
		for j in ROWS:
			matches.append({"id":str(i*ROWS+j+1),"day":j+1,"won":j%2==0,"rating":1.25,
				"k":i%20,"d":j%16,"ow":1,"ol":2,"opening_known":true})
		players.append({"id":"npc_%04d"%i,"adaptive_training":{"matches":matches}})
	start=_measure("fixture",start,cache)
	var first:=History.capture(cache,players)
	_measure("first",start,cache)
	assert(first.is_same_typed(players) and first==players and cache.reused==0)
	# After the writer joins, only the roster cache owns the old profiles.
	# Keep just two witnesses for reuse and isolation checks.
	var unchanged: Dictionary=first.front()
	var original: Dictionary=first.back()
	first.clear()
	for i in range(1,COUNT):
		players[i].adaptive_training.matches[-1].k+=1
	start=_measure("changed",Time.get_ticks_usec(),cache)
	var second:=History.capture(cache,players)
	_measure("second",start,cache)
	assert(second.is_same_typed(players) and second==players and cache.reused==1)
	assert(is_same(second.front(),unchanged) and not is_same(second.back(),original))
	assert(original.adaptive_training.matches[-1].k==(COUNT-1)%20)
	players.back().adaptive_training.matches[-1].k+=1
	assert(second.back().adaptive_training.matches[-1].k==(COUNT-1)%20+1)
	players.pop_back()
	var shorter:=History.capture(cache,players,false)
	assert(shorter.is_same_typed(players) and shorter==players and cache.reused==players.size())
	assert(is_same(shorter.back(),second[COUNT-2]))
	print("PASS RAM_ROSTER")
	quit()
