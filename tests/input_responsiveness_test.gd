extends SceneTree
const Clock = preload("res://scripts/career_calendar.gd")
const Data = preload("res://scripts/game_data.gd")
const Choice = preload("res://scripts/role_choice.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://qa_input_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	var fresh := Data.fresh_career()
	Choice.choose(fresh,"RIFLER")
	fresh["player_name"] = "InputQA"
	fresh["day"] = 7
	Clock.state(fresh)["minute"] = 600
	assert(saves.call("save_career",fresh))
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	root.add_child(game)
	await process_frame
	var boot_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=boot_deadline:
			push_error("Career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
	assert(game.get("startup_complete"))
	game.call("_set_ui_preferences","ru",1.0,false,false)
	var c: Dictionary = game.get("career")
	var toggle := game.find_child("GlobalTimeToggle",true,false) as Button
	assert(is_instance_valid(toggle) and not toggle.disabled)
	# Ordinary clicks must not write or queue a career checkpoint.
	var digest := FileAccess.get_sha256(path)
	var deadline := int(game.get("next_autosave_ms"))
	assert(deadline-Time.get_ticks_msec()>590000 and deadline-Time.get_ticks_msec()<=600000)
	toggle.pressed.emit()
	assert(game.get("clock_running"))
	Clock.state(c)["minute"] = 603
	var start := Time.get_ticks_usec()
	toggle.pressed.emit()
	print("Pause handler ms: ",(Time.get_ticks_usec()-start)/1000.0)
	assert(not game.get("clock_running"))
	toggle.pressed.emit()
	assert(game.get("clock_running"))
	Clock.state(c)["minute"] = 606
	toggle.pressed.emit()
	assert(not game.get("clock_running"))
	for frame in range(5): await process_frame
	assert(int(game.get("next_autosave_ms"))==deadline)
	assert(saves.call("_finish_autosave",true))
	assert(FileAccess.get_sha256(path)==digest,"Pause must not save")
	assert(not FileAccess.file_exists(path+".browser.json"),"Browser actions must not create a save before checkpoint")
	# Model the real deadline arriving without sleeping ten minutes in CI.
	game.set("next_autosave_ms",maxi(1,Time.get_ticks_msec()-1))
	await process_frame
	await process_frame
	assert(int(game.get("next_autosave_ms"))>Time.get_ticks_msec()+590000)
	assert(saves.call("_finish_autosave",true))
	assert(int(saves.call("_read",path)["calendar"]["minute"])==606)
	assert(not FileAccess.file_exists(path+".bak"))
	assert(FileAccess.file_exists(path+".browser.json"))
	var browser := game.get("browser_shell") as Control
	var page := game.get("page_container") as Control
	browser.call("open_site","cybershoke")
	assert(game.get("active_page")=="CYBERSHOKE")
	var retained := page.get_child(0)
	browser.call("open_site","cybershoke")
	assert(page.get_child(0)==retained,"Selected tab should not destroy controls")
	browser.call("refresh")
	assert(page.get_child(0)!=retained,"Explicit reload must still rebuild")
	browser.call("open_site","home")
	assert(game.get("active_page")=="OVERVIEW")
	# Closing before the next periodic checkpoint must still save.
	toggle.pressed.emit()
	Clock.state(c)["minute"] = 609
	toggle.pressed.emit()
	assert(await game.call("prepare_close"))
	assert(int(saves.call("_read",path)["calendar"]["minute"])==609)
	game.queue_free()
	await process_frame
	assert(saves.call("_finish_autosave",true))
	print("PASS: pause without writing, real-time autosave while paused, single checkpoint, repeated tab, explicit reload, immediate close")
	quit()
