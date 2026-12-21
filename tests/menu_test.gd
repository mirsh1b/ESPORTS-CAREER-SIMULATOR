extends SceneTree

const SaveScript = preload("res://scripts/save_manager.gd")
const Settings = preload("res://scripts/game_settings.gd")
const UI = preload("res://scripts/interface_ui.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_button_hints()
	_test_native_control_finish()
	_test_native_icon_geometry()
	var saves := root.get_node("SaveManager")
	var folder := "user://menu_test_%d" % Time.get_ticks_usec()
	saves.set("slot_directory", folder)
	saves.set("legacy_path", folder.path_join("legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) == OK)
	var old := SaveScript.new()
	old.save_path = folder.path_join("legacy.json")
	var legacy := {"player_name": "legacy", "elo": 1550, "matches": 42, "day": 7, "future_field": "keep"}
	assert(old.save_career(legacy))
	old.free()
	saves.call("migrate_legacy")
	assert(saves.call("slot_info", 1)["elo"] == 1550)
	assert(FileAccess.file_exists(folder.path_join("legacy.json")))
	assert(not saves.call("create_slot", 1, "overwrite"))
	assert(not saves.call("create_slot", 2, " "))
	assert(saves.call("create_slot", 2, "  alpha  "))
	var first: Dictionary = saves.call("load_career")
	assert(first["player_name"] == "alpha")
	var legacy_bytes:=FileAccess.get_file_as_bytes(saves.call("slot_path",2))
	first["elo"] = 1200
	assert(saves.call("save_career", first))
	assert(saves.call("create_slot", 3, "beta"))
	assert(saves.call("load_career")["elo"] == 650)
	assert(saves.call("open_slot", 2))
	assert(saves.call("load_career")["elo"] == 1200)
	var slot2_path: String = saves.call("slot_path", 2)
	assert(not FileAccess.file_exists(slot2_path+".bak"))
	var old_copy:=FileAccess.open(slot2_path+".bak",FileAccess.WRITE)
	old_copy.store_buffer(legacy_bytes)
	old_copy.close()
	var damaged := FileAccess.open(slot2_path, FileAccess.WRITE)
	damaged.store_string("broken")
	damaged.close()
	assert(saves.call("load_career")["elo"] == 650, "Backup should recover prior save.")
	assert(saves.call("open_slot", 1))
	assert(saves.call("load_career")["future_field"] == "keep")
	assert(not saves.call("delete_slot", 1))
	saves.call("leave_slot")
	assert(saves.call("delete_slot", 1))
	saves.call("migrate_legacy")
	assert(not saves.call("slot_info", 1)["occupied"])
	var settings_file := folder.path_join("settings.cfg")
	var prefs := Settings.defaults()
	prefs["mode"] = 0
	prefs["fps"] = 3
	prefs["volume"] = 35
	assert(Settings.save_settings(prefs, settings_file))
	assert(Settings.load_settings(settings_file) == prefs)
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as Control
	menu.set("settings_path", settings_file)
	var ui_prefs_file := folder.path_join("ui.cfg")
	var legacy_prefs := ConfigFile.new()
	legacy_prefs.set_value("interface","language","en")
	legacy_prefs.set_value("interface","animations",true)
	assert(legacy_prefs.save(ui_prefs_file)==OK)
	assert(UI.load_preferences(ui_prefs_file)["language"]=="ru","Old English preference must load Russian")
	menu.set("preferences_path", ui_prefs_file)
	root.add_child(menu)
	var menu_deadline := Time.get_ticks_msec()+30000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<menu_deadline:
		await process_frame
	assert(bool(menu.get("menu_boot_complete")), "Main menu startup failed: "+str(menu.get("menu_boot_stage")))
	assert(menu.find_child("MainMenuShell",true,false)!=null)
	assert(menu.find_child("PrimaryCareerAction",true,false)!=null)
	await process_frame
	await process_frame
	var initial_shell := menu.get("menu_shell") as ScrollContainer
	var initial_header := menu.find_child("MenuHeaderBrand",true,false) as Control
	var initial_home_nav := menu.find_child("MenuNavHOME",true,false) as Button
	assert(initial_shell!=null and initial_shell.scroll_vertical==0,"Fresh home menu must start at the top after display settings are applied")
	assert(initial_header!=null and initial_header.get_global_rect().position.y>=initial_shell.get_global_rect().position.y-1.0,"Main menu header must remain visible after display settings are applied")
	assert(initial_home_nav!=null and initial_home_nav.get_global_rect().position.y>=initial_shell.get_global_rect().position.y-1.0,"First navigation item must remain visible after display settings are applied")
	for window_size in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.mode = Window.MODE_WINDOWED
		root.size = window_size
		for view in ["HOME", "SLOTS", "SETTINGS", "ABOUT"]:
			_press_named(menu,"MenuNav"+view)
			assert(menu.get("current_view")==view)
			await process_frame
			await process_frame
			var body := menu.get("content") as Control
			if window_size == Vector2i(1280, 720) and view == "HOME":
				assert(initial_shell.scroll_vertical==0,"720p home must remain anchored at the top")
				assert(initial_header.get_global_rect().position.y>=initial_shell.get_global_rect().position.y-1.0,"720p home header is clipped")
				assert(initial_home_nav.get_global_rect().position.y>=initial_shell.get_global_rect().position.y-1.0,"720p first navigation item is clipped")
			_assert_buttons(body)
			if view == "SLOTS":
				_assert_slot_action_text(body)
			assert(body.size.x > 0 and body.get_global_rect().end.x <= menu.size.x + 1.0, "Menu layout overflow: " + view)
			var layout: Script = load("res://scripts/interface_ui.gd") as Script
			var defects: PackedStringArray = layout.call("layout_defects",body)
			assert(defects.is_empty(),"Collapsed menu text: "+"; ".join(defects))
	if DisplayServer.get_name() != "headless":
		var previous_scale := root.content_scale_factor
		root.size = Vector2i(1280,720)
		menu.call("_show_view","SETTINGS")
		# Verify the actual shipping scale rather than removed scale options.
		for factor in [menu.get("ui_scale")]:
			root.content_scale_factor = factor
			await process_frame
			await process_frame
			var shell := menu.get("menu_shell") as ScrollContainer
			assert(not shell.get_h_scroll_bar().visible and not shell.get_v_scroll_bar().visible, "Settings must fit at 720p / " + str(factor))
			var apply_button := menu.find_child("MenuApplySettings",true,false) as Button
			assert(apply_button.get_global_rect().end.y <= menu.size.y+1.0)
		root.content_scale_factor = previous_scale
		print("PASS: settings fit without scrolling at 720p at the shipping scale.")
	root.size = Vector2i(1920, 1080)
	menu.call("_show_view", "HOME")
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/main-menu-1920x1080.png") == OK)
	menu.call("_show_view", "SLOTS")
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/save-slots-1920x1080.png") == OK)
	_press_named(menu,"MenuCreateSlot1")
	await process_frame
	var input := menu.get("name_input") as LineEdit
	assert(input != null and input.max_length == 20)
	var create := menu.find_child("MenuCreateConfirm",true,false) as Button
	assert(create!=null and create.disabled)
	assert(create.tooltip_text.contains("\n") and create.tooltip_text.begins_with(create.text))
	input.text = "a"
	input.text_changed.emit(input.text)
	assert(create.disabled)
	input.text = "ui_test_player"
	input.text_changed.emit(input.text)
	assert(not create.disabled)
	assert(create.tooltip_text==create.text,"Enabled button must not retain an invalid-nickname hint")
	var role_picker := menu.find_child("MenuRolePicker",true,false) as OptionButton
	assert(role_picker!=null and role_picker.item_count==5)
	role_picker.select(2)
	role_picker.item_selected.emit(2)
	assert(menu.get("creation_role")=="SUPPORT")
	assert(not (menu.find_child("MenuRoleDescription",true,false) as Label).text.is_empty())
	_press_named(menu,"MenuCreateBack")
	assert(menu.get("current_view")=="SLOTS")
	_press_named(menu,"MenuDeleteSlot2")
	var confirm := menu.find_child("MenuConfirmation",true,false) as CanvasLayer
	assert(confirm!=null and confirm.visible)
	var cancel := confirm.find_child("ModalCancel",true,false) as Button
	var accept := confirm.find_child("ModalConfirm",true,false) as Button
	assert(cancel!=null and accept!=null and not cancel.disabled and not accept.disabled)
	cancel.pressed.emit()
	await process_frame
	assert(not is_instance_valid(confirm),"Cancel must release the modal")
	assert(saves.call("slot_info",2)["occupied"],"Cancel must preserve the slot")
	_press_named(menu,"MenuNavSETTINGS")
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/settings-1920x1080.png") == OK)
	_press_named(menu,"MenuRestoreDefaults")
	var mode := menu.get("display_options") as OptionButton
	mode.select(2)
	mode.item_selected.emit(2)
	assert((menu.get("resolution_options") as OptionButton).disabled)
	assert((menu.get("resolution_options") as OptionButton).tooltip_text.contains("\n"))
	mode.select(0)
	mode.item_selected.emit(0)
	assert(not (menu.get("resolution_options") as OptionButton).disabled)
	assert(not (menu.get("resolution_options") as OptionButton).tooltip_text.contains("\n"))
	var volume := menu.get("volume_slider") as HSlider
	volume.value = 42
	_press_named(menu,"MenuNavSETTINGS")
	assert(is_instance_valid(volume) and volume.value==42,"Reopening active settings lost draft")
	for choice in menu.find_children("*","OptionButton",true,false):
		for i in range(choice.item_count):
			assert(choice.get_item_text(i)!="English","English selector still available")
	(menu.get("animation_toggle") as CheckButton).set_pressed_no_signal(false)
	_press_named(menu,"MenuApplySettings")
	await process_frame
	assert(int(Settings.load_settings(settings_file)["volume"])==42)
	assert(menu.get("ui_language") == "ru" and is_equal_approx(float(menu.get("ui_scale")), float(load("res://scripts/interface_ui.gd").SCALE_DEFAULT)))
	assert(menu.call("_t", "MAIN MENU") == "ГЛАВНОЕ МЕНЮ")
	assert(UI.save_preferences("en",UI.SCALE_DEFAULT,false,ui_prefs_file)==OK)
	var saved_prefs := ConfigFile.new()
	assert(saved_prefs.load(ui_prefs_file)==OK and saved_prefs.get_value("interface","language")=="ru","English cannot be persisted")
	menu.call("_show_view", "HOME")
	await process_frame
	var home := menu.get("content") as Control
	assert(is_equal_approx(home.modulate.a, 1.0), "Disabled transitions must not fade the menu.")
	var primary := home.find_child("PrimaryCareerAction", true, false) as Button
	assert(primary != null and not primary.disabled, "Home must offer an actionable career button.")
	menu.queue_free()
	await process_frame
	saves.call("leave_slot")
	for slot in range(1, 4):
		assert(saves.call("delete_slot", slot))
	for filename in ["legacy.json", "legacy.json.bak", ".legacy_imported", "settings.cfg", "ui.cfg"]:
		var path := ProjectSettings.globalize_path(folder.path_join(filename))
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("PASS: legacy migration, three isolated slots, nickname validation, deletion, settings round trip and menu navigation.")
	quit()

func _test_button_hints() -> void:
	var button := Button.new()
	button.text = "Зарегистрировать аккаунт"
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.size = Vector2(110,40)
	assert(button.tooltip_text.is_empty())
	UI.ensure_button_caption(button)
	assert(button.tooltip_text==button.text)
	button.disabled = true
	UI.set_button_hint(button,"Нет свободных слотов")
	assert(button.tooltip_text==button.text+"\nНет свободных слотов")
	UI.ensure_button_caption(button)
	assert(button.tooltip_text.ends_with("Нет свободных слотов"))
	button.disabled = false
	UI.set_button_hint(button,"Нет свободных слотов")
	assert(button.tooltip_text==button.text)
	button.free()
	var option := OptionButton.new()
	option.disabled = true
	UI.set_button_hint(option,"Только в оконном режиме","Разрешение окна")
	assert(option.tooltip_text=="Разрешение окна\nТолько в оконном режиме")
	option.disabled = false
	UI.set_button_hint(option,"Только в оконном режиме","Разрешение окна")
	assert(option.tooltip_text=="Разрешение окна")
	option.free()
	for key in ["TRAIN ROLE","WINS","OFFICIAL MAPS","Finish the current activity first.","No free account slots."]:
		assert(UI.translate(key,"ru")!=key,"Missing Russian translation: "+key)
		assert(UI.translate(key,"en")==UI.translate(key,"ru"),"Legacy language argument bypassed Russian release: "+key)

func _test_native_control_finish() -> void:
	var source := ThemeDB.get_default_theme()
	var original := source.get_stylebox("title_button_normal","Tree")
	var margin := original.get_minimum_size()
	for accent in [Color("#8cb3d7"),Color("#ff641d"),Color("#ff922f"),Color("#b39aff"),Color("#ff514b")]:
		var theme := Theme.new()
		UI.apply_control_skin(theme,Color("#171e27"),Color("#2a3746"),Color("#3b4858"),accent,Color("#e9edf2"),Color("#a4b1bf"))
		var header := theme.get_stylebox("title_button_normal","Tree") as StyleBoxFlat
		assert(header!=null and header.get_minimum_size()==margin)
		assert(header.border_width_bottom==2)
		assert(theme.get_color("font_readonly_color","TextEdit")==Color("#a4b1bf"))
		assert((theme.get_stylebox("grabber_area_highlight","HSlider") as StyleBoxFlat).bg_color==accent)
		assert(source.get_stylebox("title_button_normal","Tree")==original)
		assert(original.get_minimum_size()==margin)
		UI.apply_control_skin(theme,Color("#171e27"),Color("#2a3746"),Color("#3b4858"),accent,Color("#e9edf2"),Color("#a4b1bf"))
		assert(theme.get_stylebox("title_button_normal","Tree")!=header)
		assert(theme.get_stylebox("title_button_normal","Tree").get_minimum_size()==margin)
	print("PASS: native control finish preserves header metrics and workspace accents")

func _test_native_icon_geometry() -> void:
	var original := ThemeDB.get_default_theme()
	for accent in [Color("#8cb3d7"),Color("#ff641d"),Color("#ff922f"),Color("#b39aff"),Color("#ff514b"),Color("#b9f447")]:
		var theme := Theme.new()
		UI.apply_control_skin(theme,Color("#171e27"),Color("#2a3746"),Color("#3b4858"),accent,Color("#e9edf2"),Color("#a4b1bf"))
		for kind in ["CheckBox","CheckButton","PopupMenu","Tree","OptionButton","TabBar","TabContainer","SpinBox"]:
			var expected: int = {"CheckBox":8,"CheckButton":8,"PopupMenu":8,"Tree":5,"OptionButton":1,"TabBar":4,"TabContainer":4,"SpinBox":8}[kind]
			assert(theme.get_icon_list(kind).size()==expected,"Incomplete themed icons: "+kind)
			for key in theme.get_icon_list(kind):
				assert(original.has_icon(key,kind))
				assert(theme.get_icon(key,kind)!=null)
				assert(theme.get_icon(key,kind).get_size()==original.get_icon(key,kind).get_size())
		var checked := theme.get_icon("checked","CheckBox")
		UI.apply_control_skin(theme,Color("#171e27"),Color("#2a3746"),Color("#3b4858"),accent,Color("#e9edf2"),Color("#a4b1bf"))
		assert(theme.get_icon("checked","CheckBox")==checked,"Native textures must be reused")
	print("PASS: native icons preserve dimensions in six palettes")

func _press_named(parent: Node, name: String) -> void:
	var button := parent.find_child(name,true,false) as Button
	assert(is_instance_valid(button) and not button.disabled,"Missing or disabled menu action: "+name)
	assert(not button.get_signal_connection_list("pressed").is_empty(),"Disconnected menu action: "+name)
	button.pressed.emit()

func _assert_buttons(parent: Node) -> void:
	for node in parent.find_children("*","Button",true,false):
		var button := node as Button
		# Settings checkboxes and pickers are read by Apply rather than applying immediately.
		if button.disabled or button is OptionButton or button is CheckButton or button is CheckBox or button is MenuButton or not button.is_visible_in_tree():
			continue
		assert(not button.get_signal_connection_list("pressed").is_empty() or not button.get_signal_connection_list("toggled").is_empty(),"Disconnected menu action: "+button.text)


func _assert_slot_action_text(parent: Node) -> void:
	for prefix in ["MenuCreateSlot*", "MenuLoadSlot*", "MenuDeleteSlot*"]:
		for node in parent.find_children(prefix, "Button", true, false):
			var button := node as Button
			var font := button.get_theme_font("font")
			var needed := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
			needed += button.get_theme_stylebox("normal").get_minimum_size().x
			assert(button.size.x + 0.1 >= needed, "Truncated career action: " + button.text)
