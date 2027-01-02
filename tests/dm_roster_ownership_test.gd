extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Daily = preload("res://scripts/mode_daily_stats.gd")
const DM = preload("res://scripts/cybershoke.gd")

class Borrowed:
	var owners: Dictionary
	func room_snapshot(_c: Dictionary) -> Dictionary:
		return {"owners":owners}

func _initialize() -> void:
	call_deferred("_run")

# Exercise the exact pair of ledger writes from one published DM window.
# Alternate which path goes first. No clock, RNG or combat is advanced.
func _check_daily_rows(players: Array) -> void:
	var totals: Array[int]=[0,0]
	var sample:=[9,5,4]
	for step in 12:
		var pair: Array=[{},{}]
		for variant in [step%2,1-step%2]:
			var state: Dictionary=pair[variant]
			var started:=Time.get_ticks_usec()
			for i in 60:
				var id: String=players[i].id
				var record:={"id":id,"k":9,"d":5,"hs":4}
				if variant==0:
					Daily.dm(state,id,1,"AK-47",sample,15)
					Daily.dm_best(state,id,1,record)
				else:
					var entry:=Daily.bucket(state,id,1)
					Daily.add_dm(entry,"AK-47",sample,15)
					Daily.update_dm_best(entry,record)
			totals[variant]+=Time.get_ticks_usec()-started
		assert(var_to_bytes(pair[0])==var_to_bytes(pair[1]))
		if step%4==3: print("DM_LEDGER rows=",(step+1)*60," before_us=",totals[0]," after_us=",totals[1])

func _run() -> void:
	seed(123456)
	var c := Data.fresh_career()
	World.ensure_world(c,Callable(),false)
	var players: Array = c["faceit_players"]
	assert(players.size()>=60)
	_check_daily_rows(players)
	var live_id:=str(players[3]["id"])
	c["live_faceit"]={"active":[{"lobby":{"ours":[{"id":live_id}],"theirs":[]}}]}
	var stamp:=18*60
	DM.sync(c,stamp,[],true)
	var old: Dictionary=c.duplicate(true)
	var fast: Dictionary=c.duplicate(true)
	var shared:=Borrowed.new()
	shared.owners={live_id:true}
	shared.owners.make_read_only()
	stamp+=3
	var removed: Array=fast.cybershoke.ids.keys().slice(0,2)
	assert(not removed.is_empty())
	DM.Roster._sync_roster(old,stamp,removed,true,null,null)
	DM.Roster._sync_roster(fast,stamp,removed,true,shared,null,{},fast.cybershoke)
	assert(old==fast and shared.owners=={live_id:true})
	for id in removed: assert(not fast.cybershoke.ids.has(id))
	print("PASS DM same-window owner reservations and isolated exclusions")
	quit(0)
