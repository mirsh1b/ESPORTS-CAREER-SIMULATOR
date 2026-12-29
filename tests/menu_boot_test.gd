extends SceneTree

const MENU_PATH := "res://scenes/menu.tscn"
const InterfaceUI = preload("res://scripts/interface_ui.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://menu_boot_probe_%d" % Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	# A minimal existing career avoids generating the full match history.
	var path: String = saves.call("slot_path",1)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"BootProbe","elo":1550,"day":12}))
	file.close()
	var original:=FileAccess.get_sha256(path)
	var backups:=[".bak",".pre_combat_history_v1.bak",".pre_earned_world_v1.bak",".pre_identity_uid_v1.bak"]
	for suffix: String in backups:
		var old:=FileAccess.open(path+suffix,FileAccess.WRITE)
		assert(old!=null)
		old.store_string("legacy")
		old.close()
	var packed := load(MENU_PATH) as PackedScene
	assert(packed!=null)
	var menu := packed.instantiate() as Control
	var settings_path := folder.path_join("settings.cfg")
	var damaged_settings := ConfigFile.new()
	damaged_settings.set_value("settings", "mode", {"invalid": true})
	damaged_settings.set_value("settings", "fps", [1, 2])
	damaged_settings.set_value("settings", "vsync", "false")
	damaged_settings.set_value("settings", "resolution", 1)
	damaged_settings.set_value("settings", "volume", 35)
	assert(damaged_settings.save(settings_path) == OK)
	menu.set("settings_path",settings_path)
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.content_scale_factor = 1.0
	root.add_child(menu)
	assert(root.content_scale_size == InterfaceUI.LOGICAL_VIEWPORT)
	assert(InterfaceUI.LOGICAL_VIEWPORT == Vector2i(2133,1200))
	assert(InterfaceUI.SCALE_LABELS == ["100%"])
	assert(is_equal_approx(InterfaceUI.SCALE_DEFAULT,1.0))
	assert(is_equal_approx(root.content_scale_factor,InterfaceUI.SCALE_DEFAULT),"Масштаб 100% должен применяться в _ready до первого кадра меню.")
	assert(menu.find_child("MenuBootNotice",true,false)!=null)
	var deadline := Time.get_ticks_msec()+15000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline:
		await process_frame
	if not bool(menu.get("menu_boot_complete")):
		push_error("Menu failed to recover malformed settings at: " + str(menu.get("menu_boot_stage")))
		quit(1)
		return
	assert(FileAccess.get_sha256(path)==original)
	for suffix: String in backups: assert(not FileAccess.file_exists(path+suffix))
	print("PASS: menu removed four legacy backups before opening a career")
	var slots: Array=saves.call("browser_slots")
	assert(slots.size()==3 and saves.call("browser_latest_slot",slots)==1)
	var current:=int(slots[0].modified)
	slots[1]={"occupied":true,"modified":current+1,"unverified":true}
	slots[2]={"occupied":true,"modified":current+2,"damaged":true}
	assert(saves.call("browser_latest_slot",slots)==2)
	slots[1].modified=current
	assert(saves.call("browser_latest_slot",slots)==1)
	assert(not saves.call("browser_slots")[1].occupied and FileAccess.get_sha256(path)==original)
	var title_art:=root.get_node("TitleArt")
	var stage: Texture2D=title_art.call("texture")
	assert(stage!=null and stage==title_art.call("texture"))
	var stage_ref: WeakRef=weakref(stage)
	stage=null
	print("PASS: shared title texture, independent slot snapshots, newest usable slot and stable ties")
	var settings: Dictionary = menu.get("settings_values")
	if settings != {"mode": 1, "resolution": 1, "vsync": false, "fps": 4, "volume": 35, "autosave_interval_minutes": 10}:
		push_error("Malformed settings were not recovered: " + str(settings))
		quit(1)
		return
	print("PASS: malformed settings recovered; valid resolution and volume preserved.")
	await process_frame
	var shell := menu.find_child("MainMenuShell",true,false) as Control
	var action := menu.find_child("PrimaryCareerAction",true,false) as Button
	assert(shell!=null and shell.is_visible_in_tree() and shell.size.x>0.0 and shell.size.y>0.0)
	assert(action!=null and action.is_visible_in_tree() and not action.disabled)
	assert(root.title == "ESPORTS CAREER SIMULATOR")
	assert(ProjectSettings.get_setting("application/config/name") == root.title)
	assert(menu.find_child("HomeSettings",true,false)!=null)
	assert(menu.find_child("HomeAbout",true,false)!=null)
	assert(menu.find_child("HomeNewCareer",true,false)!=null)
	assert(menu.find_child("HomeSaveSlots",true,false)!=null)
	# Continue now resumes the latest save; use the explicit slots action here.
	(menu.find_child("HomeSaveSlots",true,false) as Button).pressed.emit()
	assert(menu.get("current_view")=="SLOTS")
	# Inspect creation without submitting a nickname or generating a world.
	menu.call("_start_create",2)
	await process_frame
	var choices := menu.find_child("MenuWorldDays",true,false) as GridContainer
	var gallery := menu.find_child("PlayerPortraitGallery",true,false) as Control
	assert(choices!=null and gallery!=null)
	assert(choices.get_global_rect().position.x<gallery.get_global_rect().position.x,"History choice must be in the left creation column")
	assert(menu.get("creation_world_days")==1)
	assert(choices.get_child_count()==6)
	var start_day := menu.find_child("MenuWorldStartDay",true,false) as Label
	assert(start_day!=null)
	for days in [7,14,30,90,360,1]:
		var option := choices.find_child("WorldDays%d"%days,true,false) as Button
		assert(option!=null and not option.disabled)
		option.button_pressed = true
		option.pressed.emit()
		assert(menu.get("creation_world_days")==days)
		assert(start_day.text.ends_with(str(days+1)))
		assert(option.button_pressed)
		var selected := 0
		for item in choices.get_children(): selected+=int(item.button_pressed)
		assert(selected==1)
	var birth := menu.find_child("MenuBirthDate",true,false) as Control
	var birth_status := birth.find_child("MenuBirthStatus",true,false) as Label
	var year := birth.find_child("MenuBirthYear",true,false) as OptionButton
	var ages := birth.find_child("MenuStartAge",true,false) as OptionButton
	var month := birth.find_child("MenuBirthMonth",true,false) as OptionButton
	var date := birth.find_child("MenuBirthDay",true,false) as OptionButton
	var confirm := menu.find_child("MenuCreateConfirm",true,false) as Button
	var name_input := menu.get("name_input") as LineEdit
	assert(birth.is_visible_in_tree() and birth.get_global_rect().position.x<gallery.get_global_rect().position.x)
	assert(birth_status.text.contains("02.12.2026") and confirm.disabled)
	assert(ages.item_count==6 and ages.get_selected_id()==18)
	assert(year.get_selected_id()==2008 and month.get_selected_id()==12 and date.get_selected_id()==2)
	name_input.text="ДатаРождения"
	name_input.text_changed.emit(name_input.text)
	assert(not confirm.disabled)
	var choose := func(picker: OptionButton,id: int):
		var index := picker.get_item_index(id)
		assert(index>=0 and not picker.is_item_disabled(index))
		picker.select(index)
		picker.item_selected.emit(index)
	for age in range(18,24):
		choose.call(ages,age)
		assert(ages.get_selected_id()==age and year.get_selected_id()==2026-age and not confirm.disabled)
		assert(menu.get("creation_birth_date")==Vector3i(2026-age,12,2))
	menu.call("_update_creation_history",360)
	assert(ages.get_selected_id()==23 and menu.get("creation_birth_date")==Vector3i(2004,11,26))
	menu.call("_update_creation_history",1)
	choose.call(year,2003)
	choose.call(month,1)
	assert(not confirm.disabled and birth_status.text.contains("23 года"))
	var long_history := choices.find_child("WorldDays360",true,false) as Button
	long_history.button_pressed=true
	long_history.pressed.emit()
	assert(year.get_selected_id()==2003 and confirm.disabled and birth_status.text.contains("26.11.2027"))
	confirm.pressed.emit() # Even a direct signal must not start world generation.
	assert(not menu.get("transitioning") and menu.get("generation_task")==null)
	choose.call(year,2004)
	choose.call(month,2)
	choose.call(date,29)
	assert(not confirm.disabled)
	assert(date.is_item_disabled(date.get_item_index(30)))
	choose.call(year,2005)
	assert(confirm.disabled and date.get_selected_id()==29 and birth_status.text.contains("Такой даты нет"))
	choose.call(date,28)
	assert(not confirm.disabled)
	assert(not menu.get("transitioning") and menu.get("generation_task")==null)
	print("PASS: six world lengths, one-day default, visible birth choices and age validation without simulation")
	menu.call("_show_view","HOME")
	var nav: Dictionary = menu.get("nav")
	assert(nav.size()==4)
	for view in ["SLOTS","SETTINGS","ABOUT","HOME"]:
		menu.call("_show_view",view)
		await process_frame
		var content := menu.get("content") as Control
		assert(content.get_child_count()>0 and content.is_visible_in_tree(),"Blank view: "+view)
	# Restore directly into the overlay and exercise sample interpolation
	# without relying on host-specific frame timings.
	menu.call("_show_loading","",false)
	var restore:=menu.find_child("CareerRestoreView",true,false) as Control
	var transfer:=restore.find_child("VerifiedByteProgress",true,false) as ProgressBar
	assert(restore.is_visible_in_tree() and not transfer.visible)
	assert(menu.get("loading_bar").get_parent()==restore)
	menu.emit_signal("restore_bytes_progress",10,100)
	assert(transfer.visible and transfer.value==10.0)
	menu.emit_signal("restore_bytes_progress",50,100)
	restore.call("_process",0.016)
	assert(transfer.value>10.0 and transfer.value<50.0)
	menu.emit_signal("restore_bytes_progress",5,100)
	assert(transfer.value==5.0)
	menu.emit_signal("restore_bytes_progress",50,50)
	assert(transfer.value==100.0 and not restore.is_processing())
	menu.call("_loading_phase","compile","Этап","","")
	assert(not transfer.visible and transfer.value==0.0)
	var rows: Array=restore.get("_rows")
	assert(rows.size()==14 and restore.get("completed")==1)
	# Count canvas draw signals when the renderer is active. Headless
	# backends can omit a draw, so also check the state independently.
	var redrawn: Array[int]=[]
	for i in rows.size(): rows[i].draw.connect(func(): redrawn.append(i))
	await process_frame
	await process_frame
	var renders:=not redrawn.is_empty()
	redrawn.clear()
	menu.call("_loading_phase","scene","Сцена","","")
	await process_frame
	await process_frame
	redrawn.sort()
	if renders: assert(redrawn==[1,2],str(redrawn))
	assert(restore.get("completed")==2)
	menu.call("_loading_phase","startup_3","Мир","","")
	assert(restore.get("completed")==6)
	var start: int=menu.get("loading_started")
	var phase_start: int=menu.get("loading_phase_started")
	menu.set("loading_phase_started",start+62000)
	menu.call("_update_loading_clock",start+65000)
	assert(menu.get("loading_elapsed").text.ends_with("01:05"))
	assert(menu.get("loading_phase_elapsed").text.ends_with("00:03"))
	menu.set("loading_phase_started",phase_start)
	menu.call("_update_loading",{"stage":"ready"})
	menu.call("_process",0.016)
	assert(restore.get("completed")==14 and menu.get("loading_phase_elapsed").text.is_empty())
	menu.call("_hide_loading")
	await process_frame
	assert(not is_instance_valid(restore) and menu.get("menu_shell").visible)
	menu.call("_show_loading","",false)
	menu.call("_process",0.016)
	assert(menu.get("loading_elapsed").text.begins_with("Прошло"))
	assert(menu.get("loading_phase_elapsed").text.begins_with("Текущий этап"))
	menu.call("_hide_loading")
	await process_frame
	print("PASS: restore bar, stage changes and clocks reset on reentry, draw signals ",renders)
	assert(FileAccess.file_exists(path),"Menu boot must not remove saves.")
	menu.queue_free()
	await process_frame
	assert(stage_ref.get_ref()==null,"The title autoload must release the backdrop after the menu closes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("PASS: main menu boot, visible shell, career action and all menu pages without world simulation.")
	quit()
