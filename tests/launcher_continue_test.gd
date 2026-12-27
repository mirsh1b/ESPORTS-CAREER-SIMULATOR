extends SceneTree

# Run with --script res://tests/launcher_continue_test.gd -- --ecs-continue-last
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	assert("--ecs-continue-last" in OS.get_cmdline_user_args())
	var saves:=root.get_node("SaveManager")
	var folder:="user://continue_test_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var path: String=saves.call("slot_path",2)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"ResumeProbe","elo":1550,"day":12}))
	file.close()
	var packed:=load("res://scenes/menu.tscn") as PackedScene
	var menu:=packed.instantiate()
	root.add_child(menu)
	current_scene=menu
	var deadline:=Time.get_ticks_msec()+120000
	while current_scene==menu and Time.get_ticks_msec()<deadline: await process_frame
	assert(current_scene!=menu and current_scene!=null)
	assert(current_scene.get("startup_complete")==true and saves.get("active_slot")==2)
	assert(current_scene.get("career")["player_name"]=="ResumeProbe")
	print("PASS: launcher entered the saved career via the verified slot reader")
	current_scene.set("clock_running",false)
	assert(change_scene_to_packed(packed)==OK)
	await scene_changed
	var returned:=current_scene
	deadline=Time.get_ticks_msec()+30000
	while not returned.get("menu_boot_complete") and Time.get_ticks_msec()<deadline: await process_frame
	assert(returned.get("menu_boot_complete") and not returned.get("transitioning"))
	assert(saves.get("active_slot")==0)
	print("PASS: returning to the main menu consumed the one-shot continue request")
	quit()
