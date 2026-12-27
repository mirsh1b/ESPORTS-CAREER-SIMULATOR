extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	var folder:="user://menu_memory_%d"%Time.get_ticks_usec()
	var saves:=root.get_node("SaveManager")
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("none.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var menu: Control=load("res://scenes/menu.tscn").instantiate()
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene=menu
	var deadline:=Time.get_ticks_msec()+60000
	while not menu.get("menu_boot_complete"):
		if menu.get("menu_boot_failed") or Time.get_ticks_msec()>=deadline:
			push_error("Menu did not start")
			quit(1)
			return
		await process_frame
	await process_frame
	if menu.get("_scene_requested") or ResourceLoader.has_cached("res://scenes/main.tscn"):
		push_error("Idle headless menu loaded the career scene")
		quit(1)
		return
	print("PASS headless menu without career prefetch, bytes=",OS.get_static_memory_usage())
	menu.queue_free()
	await process_frame
	quit(0)
