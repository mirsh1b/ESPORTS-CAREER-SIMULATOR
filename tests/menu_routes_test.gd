extends SceneTree
## Navigation regression using a disposable slot, without generation of a world.
var game: Control
func _initialize() -> void:
	call_deferred("_run")

func settle() -> void:
	for i in range(4):
		await process_frame
	await create_timer(0.06).timeout

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://menu_routes_%d" % Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var file := FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"Falcon","elo":1550,"day":100}))
	file.close()
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as Control
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene=menu
	var deadline := Time.get_ticks_msec()+30000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline: await process_frame
	assert(bool(menu.get("menu_boot_complete")))
	game=menu
	root.mode=Window.MODE_WINDOWED
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=size
		await settle()
		for item in ["HomeAbout","HomeSaveSlots","HomeNewCareer"]:
			await press_named(item)
			assert(menu.nav["HOME"].is_visible_in_tree())
			assert(not menu.menu_shell.get_h_scroll_bar().visible)
			assert(menu.content.get_global_rect().end.x<=menu.size.x+1)
			if item=="HomeAbout":
				await press_named("MenuAboutSlots")
				assert(menu.current_view=="SLOTS")
			elif item=="HomeSaveSlots":
				await press_named("MenuDeleteSlot1")
				await press_named("ModalCancel")
				assert(saves.slot_info(1).occupied)
			else:
				var entry=menu.name_input
				entry.text="FalconTwo"
				entry.text_changed.emit(entry.text)
				assert(not menu.find_child("MenuCreateConfirm",true,false).disabled)
				await press_named("WorldDays7")
				assert(menu.creation_world_days==7)
				await press_named("MenuCreateBack")
				assert(menu.current_view=="SLOTS")
			await press_named("MenuNavHOME")
			assert(menu.current_view=="HOME")
	print("MENU_FLOW_PASS")
	quit()

func press_named(id:String) -> void:
	var b:=game.find_child(id,true,false) as Button
	assert(b!=null and b.is_visible_in_tree() and not b.disabled,id)
	b.pressed.emit()
	await settle()
