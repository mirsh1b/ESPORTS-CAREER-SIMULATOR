extends SceneTree

# Close while the creation form is still validating scripts. The pending
# request must not start a world generation job or occupy an empty slot.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var saves:=root.get_node("SaveManager")
	var folder:="user://menu_creation_cancel_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("none.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var menu: Control=load("res://scenes/menu.tscn").instantiate()
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene=menu
	var deadline:=Time.get_ticks_msec()+30000
	while not menu.get("menu_boot_complete"):
		if menu.get("menu_boot_failed") or Time.get_ticks_msec()>=deadline:
			push_error("Menu did not start")
			quit(1)
			return
		await process_frame
	await menu.call("_start_create",1)
	var nickname:=menu.get("name_input") as LineEdit
	nickname.text="CancelProbe"
	nickname.text_changed.emit(nickname.text)
	menu.call("_create_from_input")
	assert(menu.get("transitioning") and menu.get("loading_overlay").visible)
	# The first frame displays the overlay before inspecting the modules.
	await process_frame
	assert(menu.get("generation_task")==null)
	await menu.call("prepare_close")
	await process_frame
	assert(menu.get("_compile_thread")==null and menu.get("generation_task")==null)
	assert(not FileAccess.file_exists(saves.call("slot_path",1)))
	menu.queue_free()
	await process_frame
	print("PASS: closing during career preparation left the slot empty")
	quit(0)
