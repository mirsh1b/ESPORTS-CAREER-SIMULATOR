extends SceneTree

const Live=preload("res://scripts/live_faceit.gd")
const Batch=preload("res://scripts/npc_match_batch.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var people: Array=[]
	for i in 10:
		people.append({"id":"npc_%04d"%i,"name":"Игрок %d"%i,"elo":1300+i*10,"skill":45.0+i})
	var live:=Live.new()
	var room:=Batch.job(people.slice(0,5),people.slice(5,10),"MIRAGE",7120)
	room["id"]="recent"
	room["lobby"]["map"]="MIRAGE"
	room["lobby"]["round_balance_model"]=Live.Simulator.ROUND_BALANCE_VERSION
	room["lobby"]["rating_model_version"]=Live.Simulator.RatingV2.CURRENT
	room["lobby"]["overtime_rules_version"]=Live.Simulator.ScoreRules.CURRENT
	room["rounds"]=3
	var sim:=live.engine(room)
	sim.pack_settled_rounds(live.score_summary(room))
	if not sim.settled_summary.is_empty():
		push_error("Active game packed")
		quit(1)
		return
	print("LIVE active rounds=",sim.result.rounds.size())
	while not sim.finished: sim.play_round()
	var published:=sim.result
	var expected:=var_to_bytes(published)
	var original_size:=var_to_bytes(published.rounds).size()
	var state:=sim.rng.state
	var summary:=live.score_summary(room)
	sim.pack_settled_rounds(summary.duplicate())
	if sim._uncompressed_size!=original_size or sim._packed_rounds.size()>=original_size:
		push_error("Recent rounds did not compress")
		quit(1)
		return
	print("LIVE recent ledger before_bytes=",original_size," after_bytes=",sim._packed_rounds.size())
	if sim.settled_summary.is_empty() or var_to_bytes(published)!=expected or live.cached_score_summary(room)!=summary:
		push_error("Recent summary or previously published history changed")
		quit(1)
		return
	var detail:=live.match_result(room)
	if var_to_bytes(detail)!=expected:
		push_error("Recent detail lost round data")
		quit(1)
		return
	detail.rounds[0].events.clear()
	detail.lobby.ours.clear()
	live.cached_score_summary(room).clear()
	if var_to_bytes(live.cached_match_result(room))!=expected or live.score_summary(room)!=summary or sim.settled_summary.is_empty():
		push_error("A UI read changed or retained the unpacked history")
		quit(1)
		return
	if not is_same(live.engine(room),sim) or var_to_bytes(sim.result)!=expected or sim.rng.state!=state:
		push_error("Raw engine or RNG changed")
		quit(1)
		return
	sim.result.rounds[0].note="проверка"
	if live.match_result(room).rounds[0].note!="проверка":
		push_error("Direct engine access lost its mutable result")
		quit(1)
		return
	# Starting the next match must discard all previous packing metadata.
	sim.pack_settled_rounds(summary.duplicate())
	sim.result={"rounds":[{"note":"другой матч"}]}
	if sim._uncompressed_size!=0 or not sim._packed_rounds.is_empty() or sim.detached_result()!=sim.result:
		push_error("Replacing the result retained the previous ledger")
		quit(1)
		return
	print("PASS LIVE recent rounds=",summary.round_count," bytes=",expected.size())
	quit(0)
