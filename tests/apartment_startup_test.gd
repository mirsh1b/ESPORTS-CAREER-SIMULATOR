extends SceneTree

const Data = preload("res://scripts/game_data.gd")
const Choice = preload("res://scripts/role_choice.gd")
const Clock = preload("res://scripts/career_calendar.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	create_timer(110.).timeout.connect(func(): quit(1))
	var saves := root.get_node("SaveManager")
	var folder := "user://apartment_startup_%d" % Time.get_ticks_usec()
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	var path := folder.path_join("resume.json")
	saves.set("save_path",path)
	seed(714735201)
	var fresh := Data.fresh_career()
	Choice.choose(fresh,"RIFLER")
	fresh["player_name"]="RoomClockQA"
	fresh["day"]=7
	Clock.state(fresh)["minute"]=1140
	assert(saves.call("save_career",fresh))
	var menu=(load("res://scenes/menu.tscn") as PackedScene).instantiate()
	menu.settings_path=folder.path_join("settings.cfg")
	menu.preferences_path=folder.path_join("ui.cfg")
	root.add_child(menu)
	while not menu.menu_boot_complete: await process_frame
	saves.set("save_path",path)
	var warm:="--warm-room" in OS.get_cmdline_user_args()
	if warm:
		assert(not OS.has_feature("web") and OS.get_processor_count()>=4)
		if DisplayServer.get_name()=="headless": menu._warm_menu_routes()
		while not menu._apartment_script: await process_frame
		assert(menu._apartment_script.can_instantiate())
		assert(not menu._apartment_loading)
		print("PASS apartment resources ready in menu")
	# Measure the transition from a prepared career scene through room mount.
	var packed:PackedScene
	menu.transitioning=true
	if menu._claim_scene_request()==OK: packed=await menu._collect_scene()
	else: packed=load("res://scenes/main.tscn")
	menu.transitioning=false
	var started:=Time.get_ticks_msec()
	menu._enter_game(packed,true)
	while is_instance_valid(menu) and not menu.is_queued_for_deletion():
		await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	var elapsed:=Time.get_ticks_msec()-started
	var host=current_scene.get_node("ApartmentLayer").get_child(0)
	assert(host.actor and host.apartment and host.current_tier==&"starter")
	assert(host.apartment.has_node("Lighting/Street/StreetTraffic"))
	assert(current_scene.career.player_name=="RoomClockQA")
	print("PASS apartment resume warm=",warm," elapsed_ms=",elapsed)
	await host._stop_room_clock()
	current_scene.queue_free()
	await process_frame
	quit()
