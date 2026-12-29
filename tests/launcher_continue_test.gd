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
	await preload("res://tests/career_computer.gd").enter(self)
	assert(current_scene.get("career")["player_name"]=="ResumeProbe")
	# The menu must retain input until every staged section is visible.
	var home:=current_scene.find_child("BrowserStartPage",true,false) as Control
	assert(is_instance_valid(home) and not home.get("first_paint_pending"))
	for id in ["StartPageHero","StartCondition","StartSite_faceit","StartSite_mail","StartSite_pc-store"]:
		var section:=home.find_child(id,true,false) as Control
		assert(is_instance_valid(section) and section.is_visible_in_tree(),"Incomplete overview: "+id)
	assert(current_scene.can_process())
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
	# Release a menu with a live request. The next menu must be able to
	# collect the same scene without waiting in the old menu's _exit_tree().
	assert(returned._claim_scene_request()==OK)
	returned._collect_scene()
	assert(change_scene_to_packed(packed)==OK)
	await scene_changed
	var replacement:=current_scene
	deadline=Time.get_ticks_msec()+30000
	while not replacement.get("menu_boot_complete") and Time.get_ticks_msec()<deadline: await process_frame
	assert(replacement.get("menu_boot_complete"))
	assert(replacement._claim_scene_request()==OK)
	var resource: PackedScene=await replacement._collect_scene()
	assert(is_instance_valid(resource) and resource.can_instantiate())
	assert(not replacement.get("_scene_requested") and saves.get("active_slot")==0)
	print("PASS: interrupted scene collection and reuse")
	quit()
