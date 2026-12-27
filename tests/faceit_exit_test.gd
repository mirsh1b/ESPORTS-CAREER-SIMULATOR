extends SceneTree

# Close during the real warmup. No pacing override or manual quick sim.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	seed(123456)
	var saves:=root.get_node("SaveManager")
	var path:="user://faceit_exit_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"player_name":"Проверка","elo":1550,"day":12,"calendar":{"minute":1140,"energy":100}}))
	file.close()
	var game: Control=load("res://scenes/main.tscn").instantiate()
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	current_scene=game
	var deadline:=Time.get_ticks_msec()+120000
	while not game.get("startup_finished") and Time.get_ticks_msec()<deadline:
		await process_frame
	if not game.get("startup_complete"):
		push_error("Career startup failed")
		quit(1)
		return
	var career: Dictionary=game.get("career")
	var prior:=int(career.matches)
	game.call("_open_career_page","FACEIT")
	game.call("_faceit_transition","switch","main")
	game.call("_run_match")
	deadline=Time.get_ticks_msec()+60000
	while game.get("pending_lobby").is_empty() and Time.get_ticks_msec()<deadline:
		await process_frame
	if game.get("pending_lobby").is_empty():
		push_error("No lobby")
		quit(1)
		return
	game.call("_accept_match")
	game.call("_confirm_roles")
	while game.get("room_simulator")==null and Time.get_ticks_msec()<deadline:
		await process_frame
	if game.get("room_simulator")==null or not game.get("match_busy") or game.get("room_quick_sim"):
		push_error("Expected active match")
		quit(1)
		return
	# Force a pending decision on round one so the test cannot pass just
	# because the randomly drawn lobby never confronts the player.
	var board: Array=game.get("room_result").scoreboard
	var target:=board.find_custom(func(p: Dictionary) -> bool: return p.id=="you")
	if target<0:
		push_error("Missing human player")
		quit(1)
		return
	var speaker:=board.find_custom(func(p: Dictionary) -> bool: return p.id!="you" and p.team==board[target].team)
	if speaker<0:
		push_error("Missing teammate")
		quit(1)
		return
	game.get("room_simulator").incident_pending={
		"round":1,"speaker_index":speaker,"target_index":target,"speaker":board[speaker].id,
		"target":"you","side":board[target].team,"speaker_kd":"0/0","variant":0}
	print("EXIT_START FACEIT warmup")
	var started:=Time.get_ticks_msec()
	root.get_node("Soundtrack").call("request_quit")
	var replies:=0
	var warmup_frames:=0
	while not root.gui_disable_input and Time.get_ticks_msec()-started<120000:
		await process_frame
		if str(game.get("room_stage")).begins_with("WARMUP"):
			warmup_frames+=1
		# Respond as the test player. Production must still wait for input.
		if game.get("incident_waiting"):
			if game.get("exit_dialog").visible or not game.get("incident_window").is_visible_in_tree():
				push_error("Exit dialog blocks the player's decision")
				quit(1)
				return
			game.call("_choose_incident","FOCUS")
			replies+=1
	if replies==0 or warmup_frames>load("res://scripts/main/state.gd").WARMUP_SECONDS+1:
		push_error("Missing decision or unexpected presentation delays")
		quit(1)
		return
	if not paused or not root.gui_disable_input or int(career.matches)!=prior+1 or game.get("room_quick_sim"):
		push_error("Failed to finish exactly one match before closing")
		quit(1)
		return
	var elapsed:=Time.get_ticks_msec()-started
	var disk: Dictionary=saves.call("_read",path)
	var rounds: Array=career.last_match.rounds
	if rounds.is_empty() or disk.get("matches")!=prior+1 or disk.get("elo")!=career.elo or disk.get("last_match",{}).get("rounds")!=JSON.parse_string(JSON.stringify(rounds,"",true,true)):
		push_error("Incomplete match checkpoint")
		quit(1)
		return
	print("PASS FACEIT close_ms=",elapsed," rounds=",rounds.size()," replies=",replies," elo=",career.elo)
