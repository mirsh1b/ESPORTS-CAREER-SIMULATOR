extends SceneTree
# Exact pre-change social roster comparator. No live career, UI or match.
const W = preload("res://scripts/living_world.gd")
var checks:=0
var failures:=0

func _control(by_id: Dictionary) -> Array:
	var order:=by_id.values()
	order.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return int(a["elo"])<int(b["elo"]) if int(a["elo"])!=int(b["elo"]) else str(a["id"])<str(b["id"]))
	return order

func _roster(size: int,seed: int,mode: int) -> Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed
	var by_id: Dictionary={}
	for i in range(size):
		var id:="%s/%04d"%[["z","A","m","a","玩家","é","🧊","ss","ß"][i%9],posmod(i*719,size)]
		# Include equal truncated ratings, negatives and boundary-safe keys
		# without imposing the real ladder's save validation in the fixture.
		var elo: Variant=1300+float(i%7)*0.1 if mode==1 else rng.randi_range(-12,4000)
		if mode==2: elo=-1e9+float(i%3)*0.25 if i%2 else 1e9-float(i%3)*0.25
		by_id[id]={"id":id,"elo":elo,"slot":i}
	return by_id

func _assert_order(by_id: Dictionary,seed: int) -> void:
	var expected:=_control(by_id)
	var actual:=W._social_order(by_id)
	checks+=1
	if expected.size()!=actual.size():
		failures+=1
		return
	var old_rng:=RandomNumberGenerator.new()
	var new_rng:=RandomNumberGenerator.new()
	old_rng.seed=seed
	new_rng.seed=seed
	for i in range(expected.size()):
		checks+=1
		if not is_same(expected[i],actual[i]): failures+=1
		if old_rng.randf()>=0.045:
			if new_rng.randf()<0.045: failures+=1
			continue
		if new_rng.randf()>=0.045: failures+=1
		var first:=maxi(0,i-35)
		var last:=mini(i+35,expected.size()-1)
		checks+=1
		if not is_same(expected[old_rng.randi_range(first,last)],actual[new_rng.randi_range(first,last)]): failures+=1
	checks+=1
	if old_rng.state!=new_rng.state: failures+=1

func _bench() -> void:
	var by_id:=_roster(1495,135,0)
	for legacy in [true,false,false,true]:
		var start:=Time.get_ticks_usec()
		for i in range(120):
			var _order:=_control(by_id) if legacy else W._social_order(by_id)
		print("SOCIAL ORDER BUILDS legacy=",legacy," usec=",Time.get_ticks_usec()-start)

func _initialize() -> void:
	for seed in [115,141,1001]:
		for mode in range(3):
			for size in [0,1,7,67,1495]:
				_assert_order(_roster(size,seed,mode),seed)
	# More than 8192 people may accumulate in a long-lived social world.
	# Exercise the exact signed key range and both truncated-Elo extremes.
	for mode in [0,1,2]: _assert_order(_roster(9001,219,mode),616+mode)
	var legacy:=_roster(73,219,0)
	legacy[16]={"id":"old/import","elo":"1001"}
	legacy["duplicate"]={"id":legacy[legacy.keys()[0]]["id"],"elo":legacy[legacy.keys()[0]]["elo"]}
	_assert_order(legacy,616)
	var crossing:=_roster(71,219,0)
	crossing[crossing.keys()[0]]["elo"]=123456789012
	_assert_order(crossing,28)
	print("SOCIAL ORDER EXACT: ",checks," checks, ",failures," failures")
	if "--bench" in OS.get_cmdline_user_args(): _bench()
	quit(0 if failures==0 else 1)
