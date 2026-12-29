extends SceneTree

const MENU_PATH := "res://scenes/menu.tscn"
const BuildInfo = preload("res://scripts/build_info.gd")
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Market = preload("res://scripts/club_market.gd")
const Pro = preload("res://scripts/pro_career.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")

const ProfileLayout = preload("res://scripts/profile_layout.gd")
const ProfileCharts = preload("res://scripts/profile_charts.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# Explicitly load the four scripts implicated in the R4 startup report.
	for path in ["role_system", "match_simulator", "aim_hub_ui", "profile_layout", "profile_charts", "faceit_ui", "main"]:
		var dependency := load("res://scripts/" + path + ".gd") as Script
		assert(dependency != null and dependency.can_instantiate(), "Cannot compile " + path)
	print("STARTUP REGRESSION: ", BuildInfo.diagnostic())
	var professional_script: Script = ResourceLoader.load("res://scripts/pro_career.gd", "Script") as Script
	assert(professional_script != null and professional_script.can_instantiate(), "Professional operations script failed to compile.")
	var contract_probe := {"day": 7, "pro_career": {"balance": 777, "contract": {"tag": "POL"}}}
	assert(int(Pro.state(contract_probe)["balance"]) == 777)
	assert(ContractData.status(contract_probe) == "POL / STARTER")
	assert(int(Pro.state(contract_probe)["contract"]["end"]) > 7)
	# Check every dependency before touching even the isolated test saves.
	var directory := DirAccess.open("res://scripts")
	assert(directory != null)
	for filename in directory.get_files():
		if filename.ends_with(".gd"):
			var script := load("res://scripts/" + filename) as Script
			assert(script != null and script.can_instantiate(), "Script cannot compile: " + filename)
	var saves := root.get_node("SaveManager")
	var folder := "user://startup_regression_%d" % Time.get_ticks_usec()
	saves.set("slot_directory", folder)
	saves.set("legacy_path", folder.path_join("no_legacy.json"))
	var legacy_fixture: Dictionary=saves.call("prepare_new_slot",1,"StartupProbe","ENTRY")
	assert(not legacy_fixture.is_empty())
	World.ensure_world(legacy_fixture)
	assert(saves.call("commit_new_slot",1,legacy_fixture))
	var existing: Dictionary = saves.call("load_career")
	existing.erase("role_choice_confirmed")
	existing["elo"] = 1777
	existing["day"] = 42
	existing["matches"] = 3
	World.ensure_world(existing)
	var saved_npc: Dictionary = existing["faceit_players"][0]
	saved_npc["elo"] = 2345
	saved_npc["matches"] = 987
	# Simulate a pre-expansion save with a missing base identity.
	existing["faceit_players"]=existing["faceit_players"].slice(0,World.BASE_POPULATION)
	var removed_id := str(existing["faceit_players"].back()["id"])
	existing["faceit_players"].pop_back()
	existing["faceit_accounts"] = {"own": {"main": {"name": "StartupProbe"}, "alt_1": {"name": "OldAlt", "data": {"elo": 1111, "matches": 7, "history": null}}}, "active": "main", "npc": {"npc_alt_0100_1": {"name": "OldAlias", "elo": 888, "history": null}}}
	existing["faceit_season"] = {"number": 1}
	existing["condition"] = {"form": 73.0, "history": [null, {"form": 70.0}]}
	existing["faceit_social"] = {"friends": ["npc_0000"], "invites": null}
	existing["faceit_moderation"] = {"bans": null, "cases": {}}
	existing["faceit_season_clock"] = {"offset": 1}
	existing["last_match"] = {"lobby": {"map": "MIRAGE"}, "won": true}
	existing["development"].erase("age_exact")
	existing["pro_career"] = {"balance": 4200, "appearances": {"T3": 3}, "contract": {}}
	existing["tournaments"] = {"player_titles": 2, "archive": []}
	existing["club_market"] = {"clubs": {"POL": {"cash": 12345, "roster": []}}, "last_day": 42}
	existing["living_world"].erase("events")
	existing["faceit_players"][0]["career_life"].erase("events")
	existing["match_archive"] = [{"number": 1, "score": "13:10"}]
	assert(saves.call("save_career", existing))
	saves.call("leave_slot")
	var menu_scene := load(MENU_PATH) as PackedScene
	assert(menu_scene != null)
	var menu := menu_scene.instantiate() as Control
	menu.set("settings_path", folder.path_join("settings.cfg"))
	menu.set("preferences_path", folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene = menu
	var boot_deadline := Time.get_ticks_msec()+30000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<boot_deadline:
		await process_frame
	assert(bool(menu.get("menu_boot_complete")), "Main menu did not initialize.")
	_press_named(menu,"MenuNavSLOTS")
	_press_named(menu,"MenuLoadSlot1")
	for i in range(120):
		await process_frame
		if current_scene != menu:
			break
	assert(current_scene != menu, "Existing save did not enter the career scene.")
	assert(bool(current_scene.get("startup_complete")), "Career startup did not finish.")
	await preload("res://tests/career_computer.gd").enter(self)
	assert(current_scene.visible)
	assert(current_scene.get("career")["player_name"] == "StartupProbe")
	assert(int(current_scene.get("career")["elo"]) == 1777)
	assert(int(current_scene.get("career")["day"]) == 42)
	await process_frame
	var role_window := current_scene.find_child("PlayerRoleChoice",true,false) as Window
	assert(is_instance_valid(role_window) and role_window.visible)
	var role_picker := role_window.find_child("PlayerRolePicker",true,false) as OptionButton
	assert(role_picker.item_count==5)
	var old_mastery: Dictionary = current_scene.get("career")["role_skills"].duplicate(true)
	var disk_before: Dictionary = saves.call("_read",saves.get("save_path"))
	assert(not disk_before.is_empty(),"Missing original checkpoint")
	role_picker.select(1)
	(role_window.find_child("PlayerRoleConfirm",true,false) as Button).pressed.emit()
	await process_frame
	assert(current_scene.get("career")["preferred_role"]=="AWP")
	assert(current_scene.get("career")["role_skills"]==old_mastery)
	assert(current_scene.get("career")["role_choice_confirmed"])
	# Role changes are staged in memory. An ordinary click must not write a save.
	assert(saves.call("_read",saves.get("save_path"))==disk_before,"Role confirmation wrote to disk before the checkpoint")
	# Exercise the real periodic checkpoint while paused without waiting five minutes.
	current_scene.set("next_autosave_ms",Time.get_ticks_msec()-1)
	current_scene.call("_periodic_checkpoint")
	assert(await saves.call("flush_queued_saves"),"Periodic checkpoint failed")
	var saved_role: Dictionary = saves.call("load_career")
	assert(saved_role["role_choice_confirmed"] and saved_role["preferred_role"]=="AWP","Periodic checkpoint lost the selected role")
	var restored: Dictionary = current_scene.get("career")
	assert(World.roster_complete(restored["faceit_players"],restored),"Current catalog incomplete after old-save load")
	assert(World.roster_complete(saved_role["faceit_players"],saved_role),"Expanded roster not persisted")
	assert(int(Pro.state(restored)["balance"]) == 4200)
	assert(int(restored["tournaments"]["player_titles"]) == 2)
	assert(int(restored["faceit_players"][0]["elo"]) == 2345)
	assert(int(restored["faceit_players"][0]["matches"]) == 987)
	assert(not World.profile(restored,removed_id).is_empty(),"Missing historical identity was not repaired")
	assert(float(restored["condition"]["form"]) == 73.0)
	assert(restored["faceit_accounts"]["own"]["main"]["name"] == "StartupProbe")
	assert(restored["faceit_season"].has("npc_start"))
	assert(int(restored["faceit_accounts"]["own"]["alt_1"]["data"]["elo"]) == 1111)
	assert(int(restored["faceit_accounts"]["own"]["alt_1"]["data"]["matches"]) == 7)
	assert(restored["faceit_accounts"]["own"]["alt_1"]["data"]["history"].is_empty())
	assert(restored["faceit_accounts"]["npc"]["npc_alt_0100_1"]["history"].is_empty())
	assert(restored["last_match"].is_empty() and restored["legacy_last_match"]["won"])
	assert(restored["faceit_social"]["friends"].has("npc_0000") or restored["faceit_social"]["legacy_contacts"].has("npc_0000"))
	assert(restored["development"].has("age_exact"))
	var market := Market.state(restored)
	for tag in Data.club_tags():
		assert(market["clubs"].has(tag), "Missing expanded market club: "+tag)
	assert(int(market["clubs"]["POL"]["cash"]) == 12345)
	assert(market["clubs"]["POL"]["roster"].size() >= 5)
	var page := current_scene.get("page_container") as Control
	assert(page != null and page.get_child_count() > 0 and page.is_visible_in_tree())
	assert(page.find_child("CyberIdentity",true,false)!=null,"NEON dashboard failed; recovery view is not sufficient for regression.")
	for tab in ["SOCIAL", "FACEIT", "CALENDAR", "CAREER", "MARKET", "AIM", "OVERVIEW"]:
		if current_scene.get("faceit_workspace") and tab not in ["FACEIT","PROFILE","LADDER","STATS","SOCIAL","LIVE","FACEIT_SEASON"]:
			current_scene.call("_exit_faceit_workspace")
		current_scene.call("_show_page", tab)
		await process_frame
		assert(current_scene.get("active_page")==tab)
		assert(page.get_child_count() > 0, "Empty career page: " + tab)
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/loaded-career.png") == OK)
	current_scene.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot", 1))
	var new_menu := menu_scene.instantiate() as Control
	new_menu.set("settings_path", folder.path_join("settings.cfg"))
	new_menu.set("preferences_path", folder.path_join("ui.cfg"))
	root.add_child(new_menu)
	current_scene = new_menu
	var new_boot_deadline := Time.get_ticks_msec()+30000
	while not bool(new_menu.get("menu_boot_complete")) and Time.get_ticks_msec()<new_boot_deadline:
		await process_frame
	assert(bool(new_menu.get("menu_boot_complete")), "New-career menu did not initialize.")
	_press_named(new_menu,"MenuNavSLOTS")
	_press_named(new_menu,"MenuCreateSlot2")
	await process_frame
	var input := new_menu.get("name_input") as LineEdit
	assert(input != null)
	input.text = "NewProbe"
	input.text_changed.emit(input.text)
	var new_role := new_menu.find_child("MenuRolePicker",true,false) as OptionButton
	assert(new_role!=null)
	new_role.select(2)
	new_role.item_selected.emit(2)
	_press_named(new_menu,"MenuCreateConfirm")
	await process_frame
	var overlay := new_menu.find_child("WorldLoadingOverlay", true, false) as Control
	assert(overlay != null and overlay.is_visible_in_tree())
	var bar := overlay.find_child("GenerationProgress", true, false) as ProgressBar
	assert(bar != null and bar.value >= 0.0 and bar.value < 100.0)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/world-loading.png") == OK)
	# Real world generation must finish even on a slow persistent runner.
	# Keep a generous hard cap so a genuinely hung process cannot occupy it forever.
	var deadline := Time.get_ticks_msec() + 60 * 60 * 1000
	var previous_progress := 0.0
	while current_scene == new_menu and Time.get_ticks_msec() < deadline:
		if is_instance_valid(bar):
			assert(bar.value >= previous_progress and bar.value <= 100.0)
			previous_progress = bar.value
		await process_frame
	assert(current_scene != new_menu, "World generation did not finish within 60 minutes; last progress %.1f%%" % previous_progress)
	assert(bool(current_scene.get("startup_complete")))
	assert(current_scene.get("career")["player_name"] == "NewProbe")
	assert(int(current_scene.get("career")["day"])==15)
	assert(int(current_scene.get("career")["world_prehistory"]["days"])==14)
	assert(int(current_scene.get("career")["matches"])==0)
	assert(int(current_scene.get("career")["elo"]) == 650)
	assert(current_scene.get("career")["preferred_role"]=="SUPPORT")
	assert(current_scene.get("career")["role_choice_confirmed"])
	assert(World.roster_complete(current_scene.get("career")["faceit_players"],current_scene.get("career")))
	await process_frame
	assert(not is_instance_valid(current_scene.find_child("PlayerRoleChoice",true,false)))
	current_scene.call("_open_profile","you")
	await process_frame
	var change := current_scene.find_child("CharacterChangeRole",true,false) as Button
	assert(is_instance_valid(change) and not change.disabled)
	change.pressed.emit()
	await process_frame
	var change_window := current_scene.find_child("PlayerRoleChoice",true,false) as Window
	assert(is_instance_valid(change_window))
	var change_picker := change_window.find_child("PlayerRolePicker",true,false) as OptionButton
	change_picker.select(4)
	var mastery: Dictionary = current_scene.get("career")["role_skills"].duplicate(true)
	var disk_before_change: Dictionary = saves.call("_read",saves.get("save_path"))
	assert(disk_before_change.get("preferred_role")=="SUPPORT")
	(change_window.find_child("PlayerRoleConfirm",true,false) as Button).pressed.emit()
	await process_frame
	assert(current_scene.get("career")["preferred_role"]=="IGL")
	assert(current_scene.get("career")["role_skills"]==mastery)
	assert(saves.call("_read",saves.get("save_path"))==disk_before_change,"Role change wrote before the scheduled checkpoint")
	# The real close handler must persist staged changes before the scene is freed.
	assert(await current_scene.call("prepare_close"),"Career exit failed to save")
	var persisted: Dictionary = saves.call("load_career")
	assert(persisted["preferred_role"]=="IGL" and persisted["role_choice_confirmed"],"Exit checkpoint lost the selected role")
	print("PASS: role changes stay in memory until the periodic or exit checkpoint.")
	current_scene.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot", 2))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("PASS: actual menu-to-career transition for existing and new saves.")
	quit()

func _press_named(parent: Node, name: String) -> void:
	var button := parent.find_child(name,true,false) as Button
	assert(is_instance_valid(button) and not button.disabled,"Startup action unavailable: "+name)
	button.pressed.emit()
