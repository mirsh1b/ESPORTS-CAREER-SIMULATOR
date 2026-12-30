extends "res://tests/rest_speed_test.gd"

const Orders=preload("res://scripts/delivery/orders.gd")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://rest_validation_%d" % Time.get_ticks_usec()
	if not require(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) == OK,"isolated synthetic folder"): return
	var path := folder.path_join("career.json")
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("never_import.json"))
	saves.set("save_path",path)
	var seed_file := FileAccess.open(path,FileAccess.WRITE)
	if not require(seed_file != null,"synthetic file"): return
	seed_file.store_string(JSON.stringify({"player_name":PROBE,"elo":1550,"day":12}))
	seed_file.close()
	seed(714735201)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",folder.path_join("settings.cfg"))
	root.add_child(game)
	current_scene = game
	var deadline := Time.get_ticks_msec() + 80000
	while not bool(game.get("startup_complete")) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not require(bool(game.get("startup_complete")),"career startup completed on a valid synthetic save"): return
	var c: Dictionary = game.get("career")
	game.call("_calendar_rest")
	if not require(c.get("player_name") == PROBE and Choice.needs_choice(c) and game.get_node_or_null("RestOptions") == null,"required role must block rest"): return
	await process_frame
	var role := game.get_node_or_null("PlayerRoleChoice") as Window
	if not require(role != null and press(role,"PlayerRoleConfirm"),"confirm required role"): return
	await process_frame
	await process_frame
	if not require(not Choice.needs_choice(c),"role persisted"): return
	game.call("_pause_clock",false)
	c.calendar.minute=1380
	c.calendar.energy=10
	c.calendar.awake_minutes=1080
	Clock.sync_sleep_debt(c)
	var debt:float=c.condition.sleep_debt
	Orders.apply_effect(c,"orange")
	assert(c.calendar.energy==35 and c.condition.sleep_debt<debt)
	for i in 6: Orders.apply_effect(c,"beer")
	assert(Orders.alcohol_level(c)==6)
	var before:=stamp(c)
	print("CLOCK START ",before)
	await game.call("_blackout_sleep")
	assert(stamp(c)==before+480 and c.calendar.minute==420)
	assert(c.calendar.last_sleep_minutes==480 and not c.calendar.has("alert_minutes"))
	assert(Orders.alcohol_level(c)==0 and not game.activity_busy)
	print("PASS blackout across midnight ",stamp(c))
	quit()
