extends SceneTree
# One server window. Compare the full settlement against the original
# per-slice pruning path, including the unstable order of equal scores.
const DM=preload("res://scripts/cybershoke.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for tied in [false,true]:
		var career:={"day":1,"faceit_players":[]}
		var state:=DM.state(career)
		for i in 12:
			var person:={"id":"npc_%04d"%i,"population_slot":i,"elo":800,"skill":55.0}
			career.faceit_players.append(person)
			var row:=DM.row(person,"AK-47")
			row.sample_minutes=5 if i%2 else 0
			row.sample_density=row.sample_minutes*12
			state.servers[0].rows.append(row)
		for i in DM.RECORD_SCOPE_CAP:
			state.record_scopes[str(i)]={"id":"you" if i==0 else "old_"+str(i),"k":0 if tied else i,"d":1}
		var reference:=career.duplicate(true)
		var started:=Time.get_ticks_usec()
		DM._simulate_slice(reference,0,10,25,reference.cybershoke)
		DM._simulate_slice(reference,0,5,30,reference.cybershoke)
		var baseline:=Time.get_ticks_usec()-started
		DM.set_dm_route_measurement(true)
		started=Time.get_ticks_usec()
		DM._simulate(career,0,15,30,state)
		var elapsed:=Time.get_ticks_usec()-started
		var metrics:=DM.dm_route_metrics()
		DM.set_dm_route_measurement(false)
		assert(metrics.get("scope_prunes",0)==11)
		var route: String="scope_frontier_fallback" if tied else "scope_frontier_selected"
		assert(metrics.get(route,0)>0)
		assert(state.record_scopes.has("0"))
		assert(var_to_bytes(career)==var_to_bytes(reference))
		print("DM_SCOPE_WINDOW tied=",tied," before_us=",baseline," after_us=",elapsed," prunes=",metrics.scope_prunes)
	print("PASS DM_SCOPE_WINDOW")
	quit()
