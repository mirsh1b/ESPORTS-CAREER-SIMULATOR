extends SceneTree
var game: Control
func _initialize() -> void:
	call_deferred("_run")
func settle() -> void:
	for i in range(4): await process_frame
	await create_timer(0.45).timeout
func visit(page: String) -> void:
	game.call("_open_career_page",page)
	await settle()
	assert(game.get("active_page")==page)
func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://reliability_ui_%d" % Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var file := FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"ReliabilityProbe","elo":1550,"day":100}))
	file.close()
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as Control
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene=menu
	var deadline := Time.get_ticks_msec()+30000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline: await process_frame
	assert(bool(menu.get("menu_boot_complete")))
	menu.call("_open_slot",1)
	deadline=Time.get_ticks_msec()+120000
	while current_scene==menu and Time.get_ticks_msec()<deadline: await process_frame
	assert(current_scene!=menu and current_scene!=null)
	game=current_scene as Control
	assert(bool(game.get("startup_complete")))
	await preload("res://tests/career_computer.gd").enter(self)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1280,720)
	var c: Dictionary=game.get("career")
	game.set("clock_running",false)
	await visit("OVERVIEW")
	# The browser start page replaced the old CyberOverview dashboard.
	# Check the actual persistent clock and site controls, not retired widgets.
	var start_page := game.find_child("BrowserStartPage",true,false) as Control
	assert(is_instance_valid(start_page),"Browser start page missing")
	var faceit_tile := start_page.find_child("StartSite_faceit",true,false) as Button
	var stamp := game.get("global_clock_status") as Label
	assert(is_instance_valid(faceit_tile) and is_instance_valid(stamp),"Browser shortcut or global clock missing")
	var initial_stamp := stamp.text
	c["calendar"]["minute"] = int(c["calendar"]["minute"])+3
	game.call("_refresh_clock")
	assert(stamp.text!=initial_stamp,"Global clock did not update")
	var started := Time.get_ticks_usec()
	for n in range(10): game.call("_show_page","OVERVIEW")
	print("UI full browser start rebuild 10 calls ms=",(Time.get_ticks_usec()-started)/1000.0)
	await settle()
	start_page=game.find_child("BrowserStartPage",true,false) as Control
	assert(is_instance_valid(start_page),"Browser start page missing after rebuild")
	faceit_tile=start_page.find_child("StartSite_faceit",true,false) as Button
	assert(is_instance_valid(faceit_tile),"FACEIT shortcut missing after rebuild")
	var tile_id := faceit_tile.get_instance_id()
	var clock_widget_id := stamp.get_instance_id()
	started=Time.get_ticks_usec()
	for n in range(10): game.call("_refresh_clock")
	print("UI incremental global clock refresh 10 calls ms=",(Time.get_ticks_usec()-started)/1000.0)
	assert(is_instance_valid(faceit_tile) and game.find_child("StartSite_faceit",true,false)==faceit_tile and faceit_tile.get_instance_id()==tile_id)
	game.set("clock_running",true)
	game.set("clock_refresh_due",true)
	game.set("clock_refresh_not_before",0)
	game.call("_process",0.0)
	game.set("clock_running",false)
	assert(is_instance_valid(faceit_tile) and game.find_child("StartSite_faceit",true,false)==faceit_tile and faceit_tile.get_instance_id()==tile_id)
	assert(is_instance_valid(stamp) and game.get("global_clock_status")==stamp and stamp.get_instance_id()==clock_widget_id)
	await settle()
	var scroll := game.get("page_scroll") as ScrollContainer
	assert(is_instance_valid(scroll) and not scroll.get_h_scroll_bar().visible)
	await visit("TRAINING")
	var train_button := game.find_child("TrainingStart_AIM",true,false) as Button
	assert(is_instance_valid(train_button),"Training start action missing")
	var train_id := train_button.get_instance_id()
	game.set("clock_running",true)
	game.set("clock_refresh_due",true)
	game.set("clock_refresh_not_before",0)
	game.call("_process",0.0)
	game.set("clock_running",false)
	assert(is_instance_valid(train_button) and game.find_child("TrainingStart_AIM",true,false)==train_button and train_button.get_instance_id()==train_id)
	print("PASS real overview and training controls retained through clock refresh")
	await visit("OVERVIEW")
	# Exercise the persistent morning controls through the actual career UI.
	var morning_one := game.find_child("GlobalMorningSpeed1",true,false) as Button
	var morning_max := game.find_child("GlobalMorningSpeedMax",true,false) as Button
	var morning_three := game.find_child("GlobalMorningSpeed3",true,false) as Button
	var morning := game.find_child("GlobalNextMorning",true,false) as Button
	var normal_four := game.find_child("GlobalTimeSpeed4",true,false) as Button
	assert(is_instance_valid(morning_one) and is_instance_valid(morning_max) and is_instance_valid(morning_three) and is_instance_valid(morning) and is_instance_valid(normal_four))
	assert(morning_one.button_pressed and not morning_one.disabled)
	normal_four.pressed.emit()
	morning_max.pressed.emit()
	assert(morning_max.button_pressed and not morning_one.button_pressed and float(game.get("morning_speed"))==0.0)
	assert(float(game.get("clock_speed"))==4.0)
	morning_one.pressed.emit()
	assert(morning_one.button_pressed)
	# Start just before morning to exercise real advancement without a
	# second expensive world rollover in the reliability UI suite.
	c["calendar"]["minute"]=478
	var morning_day := int(c["day"])
	game.call("_refresh_clock")
	if DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/morning-speed-ready.png")==OK)
	morning.pressed.emit()
	assert(bool(game.get("activity_busy")) and morning.disabled and normal_four.disabled)
	assert(not morning_three.disabled)
	morning_three.pressed.emit()
	assert(morning_three.button_pressed and float(game.get("morning_speed"))==3.0)
	assert(float(game.get("clock_speed"))==4.0)
	# A second skip request cannot start a second coroutine.
	game.call("_calendar_sleep")
	var morning_deadline := Time.get_ticks_msec()+30000
	while bool(game.get("activity_busy")) and Time.get_ticks_msec()<morning_deadline: await process_frame
	assert(not bool(game.get("activity_busy")))
	assert(int(c["day"])==morning_day and int(c["calendar"]["minute"])==480)
	assert(int(c["calendar"]["last_sleep_minutes"])==2)
	assert(not morning.disabled and morning_three.button_pressed and not normal_four.disabled)
	assert(not bool(game.get("clock_running")))
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/morning-speed-complete.png")==OK)
	game.call("_set_clock_speed",1.0)
	print("PASS independent morning speed controls, live change, exact 08:00, no duplicate sleep")
	await visit("OVERVIEW")
	var original_path: String = saves.save_path
	var base := folder.path_join("blocker")
	var blocker := FileAccess.open(base, FileAccess.WRITE)
	assert(blocker!=null)
	blocker.store_string("not a directory")
	blocker.close()
	saves.save_path = base.path_join("save.json")
	game.set("next_autosave_ms",Time.get_ticks_msec()-1)
	game.call("_periodic_checkpoint")
	assert(not saves._finish_autosave(true),"Blocked checkpoint must report failure")
	assert(saves.has_save_failure())
	assert(str(game.get("global_clock_status").text).contains("СБОЙ СОХР."))
	var failed_deadline := int(game.get("next_autosave_ms"))
	assert(failed_deadline>Time.get_ticks_msec()+590000)
	# A pending role-choice dialog must still allow the next normal save.
	var role_dialog: Window=game.get("role_choice_window")
	if not is_instance_valid(role_dialog):
		role_dialog=Window.new()
		game.add_child(role_dialog)
		game.set("role_choice_window",role_dialog)
	assert(not bool(game.get("clock_running")))
	await settle()
	if DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/save-error.png")==OK)
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(base))==OK)
	await create_timer(3.2).timeout
	assert(saves.has_save_failure() and saves.retry_due())
	assert(not FileAccess.file_exists(saves.save_path),"Disk failure must not trigger an early autosave")
	assert(int(game.get("next_autosave_ms"))==failed_deadline)
	# Move the stored monotonic deadline instead of sleeping ten minutes.
	game.set("next_autosave_ms",Time.get_ticks_msec()-1)
	var until := Time.get_ticks_msec()+15000
	while saves.has_save_failure() and Time.get_ticks_msec()<until: await process_frame
	assert(not saves.has_save_failure())
	assert(int(game.get("next_autosave_ms"))>Time.get_ticks_msec())
	assert(FileAccess.file_exists(saves.save_path))
	var recovered: Dictionary=saves.call("_read",saves.save_path)
	assert(int(recovered.get("day",-1))==int(c["day"]) and int(recovered.get("elo",-1))==int(c["elo"]))
	assert(is_instance_valid(role_dialog))
	print("PASS retry while role dialog remains open")
	print("PASS real career retry while paused at the next 10-minute deadline; no immediate retry")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base))
	saves.save_path = original_path
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot",1))
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	quit(0)
