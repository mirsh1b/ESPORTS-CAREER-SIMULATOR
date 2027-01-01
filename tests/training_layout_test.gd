extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://training_layout_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"TrainingProbe","role_choice_confirmed":true,"preferred_role":"ENTRY","elo":1550,"day":12}))
	file.close()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var boot_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=boot_deadline:
			push_error("Career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
	assert(game.get("startup_complete"))
	game.call("_set_ui_preferences","ru",1.0,false,false)
	await process_frame
	game.set("clock_running",false)
	# Overflowing tabs add a scrollbar. With the calendar header visible
	# during training, only the temporary workspace needs compact mode.
	var browser := game.get("browser_shell") as Control
	for site in ["faceit","skins","aim","cybershoke","cs-updates","messages","mail","darknet","scene","settings"]:
		browser.call("_ensure",site)
		browser.call("set_tab_width",site,240)
	browser.call("_update")
	game.call("_open_career_page","TRAINING")
	for i in range(5): await process_frame
	assert(browser.tab_scroll.get_h_scroll_bar().visible)
	var board := game.find_child("AimTrainingBoard",true,false) as Control
	assert(board!=null and not board.compact)
	var height := board.size.y
	var sessions := int(board.snapshot.week_total)
	game.find_child("TrainingSelect_TEAM_PLAY",true,false).pressed.emit()
	assert(not game.find_child("TrainingSelectedStart",true,false).disabled)
	print("TRAINING before session: height=",height)
	await game.call("_train","TEAM PLAY")
	for i in range(5): await process_frame
	board=game.find_child("AimTrainingBoard",true,false) as Control
	assert(board!=null and board.snapshot.week_total==sessions+1)
	assert(board.snapshot.selected_kind=="TEAM PLAY")
	assert(not board.compact and board.size.y>=height-1.0,"Training retained the calendar's compact layout")
	print("TRAINING after session: height=",board.size.y)
	# Exercise a genuinely short workspace without the shipping canvas stretch.
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,960)
	for i in range(5): await process_frame
	board=game.find_child("AimTrainingBoard",true,false) as Control
	assert(board!=null and board.compact)
	print("PASS: training returns to full height and still fits a short workspace")
	game.queue_free()
	await process_frame
	quit(0)
