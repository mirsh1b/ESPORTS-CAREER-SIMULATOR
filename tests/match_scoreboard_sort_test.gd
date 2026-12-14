extends SceneTree
const StatsUI = preload("res://scripts/stats_ui.gd")
const World = preload("res://scripts/faceit_world.gd")
const Sim = preload("res://scripts/match_simulator.gd")

func _initialize() -> void:
	call_deferred("_run")

func _check(game: Control, result: Dictionary, rounds: int) -> void:
	var board: Array = result["scoreboard"]
	var cells: Array = game.get("room_cells")
	var rows: Array = game.get("room_rows")
	assert(board.size() == 10 and rows.size() == 10 and cells.size() == 10)
	var table_size: int = cells[0][0].get_theme_font_size("font_size")
	for side in range(2):
		var headers := rows[side*5].get_parent().get_child(1) as HBoxContainer
		assert(headers != null and headers.get_child_count() == 9)
		var captions := PackedStringArray()
		for node in headers.get_children():
			var header := node as Label
			assert(header != null)
			captions.append(header.text)
			assert(header.get_theme_font_size("font_size") == table_size)
		assert(captions[2] == "K" and captions[6] == "HS%" and captions[7] == "RTG")
		var expected := StatsUI.sorted_team(board, side, "KILLS", false, rounds)
		assert(expected.size() == 5)
		for i in range(side*5,side*5+5):
			var rank := expected.find(board[i])
			assert(rows[i].get_index() == rank+2)
			assert(rows[i].is_ancestor_of(cells[i][0]))
			assert(str(cells[i][0].text).contains(str(board[i]["name"])))
			assert(cells[i].size() == headers.get_child_count())
			for cell in cells[i]:
				assert(cell.get_theme_font_size("font_size") == table_size)
			var kills := int(board[i]["kills"])
			var hs := int(board[i]["headshots"])
			assert(cells[i][2].text == str(kills))
			assert(cells[i][5].text == "%.0f" % (float(board[i]["damage"])/maxf(1.0,rounds)))
			assert(cells[i][6].text == ("%.0f%%" % (100.0*hs/kills) if kills > 0 else "—"))
			assert(cells[i][7].text == "%.2f" % float(board[i]["rating"]))
			if rounds > 0:
				var buy: Dictionary = result["rounds"][rounds-1]["purchases"][i]
				assert(cells[i][8].text == "%s · $%d%s" % [buy.get("weapon","—"),int(buy.get("cash_end",0))," · S" if bool(buy.get("saved",false)) else ""])
		for j in range(1,expected.size()):
			var a: Dictionary = expected[j-1]
			var b: Dictionary = expected[j]
			assert(int(a["kills"]) >= int(b["kills"]))
			if int(a["kills"]) == int(b["kills"]):
				assert(int(a["damage"]) >= int(b["damage"]))

func _run() -> void:
	var fixture := [{"id":"a","team":0,"kills":7,"damage":400,"deaths":4,"assists":1},{"id":"b","team":0,"kills":7,"damage":500,"deaths":4,"assists":1},{"id":"c","team":0,"kills":7,"damage":500,"deaths":2,"assists":1},{"id":"d","team":0,"kills":6,"damage":900,"deaths":1,"assists":1}]
	var fixture_copy := fixture.duplicate(true)
	var tie_order := StatsUI.sorted_team(fixture,0,"KILLS",false,10)
	assert(tie_order.map(func(p): return p["id"]) == ["c","b","a","d"])
	assert(StatsUI.sorted_team(fixture,0,"ADR",false,10)[0]["id"] == "d")
	assert(fixture == fixture_copy)
	var saves := root.get_node("SaveManager")
	var path := "user://qa_board_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"BoardQA","elo":1550,"day":12}))
	file.close()
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1280,720)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	# Career boot now yields between restoration stages. Wait for the
	# actual terminal startup state, not just scene insertion.
	var boot_deadline := Time.get_ticks_msec()+90000
	while not bool(game.get("startup_finished")) and Time.get_ticks_msec()<boot_deadline:
		await process_frame
	if not bool(game.get("startup_complete")):
		push_error("Career startup failed: "+str(game.get("startup_stage")))
		game.queue_free()
		await process_frame
		quit(1)
		return
	await process_frame
	game.call("_set_ui_preferences","ru",1.0,false,false)
	assert(game.get("scoreboard_sort") == "KILLS")
	var career: Dictionary = game.get("career")
	var lobby: Dictionary = World.make_lobby(career,[],"MIRAGE",4242)
	assert(not lobby.is_empty())
	var sim := Sim.new()
	var result: Dictionary = sim.start_match(career,"MIRAGE",4242,lobby)
	game.set("room_result",result)
	game.set("room_round",0)
	game.set("room_open",true)
	game.set("match_busy",true)
	game.set("room_stage","LIVE")
	game.call("_show_page","FACEIT")
	var canonical: Array = result["scoreboard"].map(func(p): return p["id"])
	var previous: Array = []
	var changes := 0
	while not sim.finished:
		sim.play_round()
		var rounds: int = result["rounds"].size()
		game.set("room_round",rounds)
		var original := result.duplicate(true)
		game.call("_update_room_score")
		_check(game,result,rounds)
		assert(result == original and result["scoreboard"].map(func(p): return p["id"]) == canonical)
		var positions: Array = game.get("room_rows").map(func(row): return row.get_index())
		if not previous.is_empty() and positions != previous: changes += 1
		previous = positions
		if rounds == 3:
			game.call("_show_page","FACEIT")
			_check(game,result,rounds)
	assert(changes > 0)
	game.set("match_busy",false)
	career["last_match"] = result
	game.call("_open_previous_room")
	_check(game,result,result["rounds"].size())
	var mvp: int = result["mvp_index"]
	assert(str(game.get("room_cells")[mvp][0].text).ends_with("★"))
	print("PASS: live scoreboard order every round, ADR ties, identity and purchases, immutable ledger, reopened result; %d rounds, %d reorderings" % [result["rounds"].size(),changes])
	game.queue_free()
	await process_frame
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	quit()
