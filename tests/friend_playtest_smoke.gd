extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func fail(msg: String) -> void:
	printerr("FAIL: ",msg)
	quit(1)
func _run() -> void:
	var saves := root.get_node_or_null("SaveManager")
	if saves==null: fail("no SaveManager"); return
	var folder := "user://friend_smoke_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var path: String=saves.call("slot_path",1)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null: fail("cannot write fixture"); return
	file.store_string(JSON.stringify({"player_name":"FriendSmoke","elo":1550,"day":12,"role_choice_confirmed":true}))
	file.close()
	var scene:=load("res://scenes/menu.tscn") as PackedScene
	var menu:=scene.instantiate()
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene=menu
	var deadline:=Time.get_ticks_msec()+30000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline:
		await process_frame
	if not bool(menu.get("menu_boot_complete")): fail("menu boot"); return
	print("PASS: menu boot")
	menu.call("_open_slot",1)
	deadline=Time.get_ticks_msec()+120000
	while current_scene==menu and Time.get_ticks_msec()<deadline:
		await process_frame
	if current_scene==menu or current_scene==null: fail("career transition"); return
	var game:=current_scene
	if not bool(game.get("startup_complete")): fail("career boot"); return
	await preload("res://tests/career_computer.gd").enter(self)
	game.set("clock_running",false)
	var c: Dictionary=game.get("career")
	if int(c.get("elo",-1))!=1550: fail("save Elo changed"); return
	print("PASS: existing career loaded, Elo retained, NPCs=",c.get("faceit_players",[]).size())
	var body:=game.get("page_container") as Control
	var apartment_sites:={"HOUSING":"HousingPage","PC_STORE":"PCStorePage"}
	for site in apartment_sites:
		game.call("_open_career_page",site)
		await process_frame
		await process_frame
		if game.get("active_page")!=site or body.find_child(apartment_sites[site],true,false)==null:
			fail("missing apartment site "+site); return
	print("PASS: housing and PC store after waking up")
	var visited := 0
	# Use the actual career navigation, then sign into FACEIT through its
	# visible account action. A login chooser is not a successful queue test.
	for tab in ["OVERVIEW","TRAINING","CAREER","SOCIAL","INBOX","NEWS","CS_UPDATES","PRO_STATS","CALENDAR","TOURNAMENTS","CLUBS","MARKET","SCENE","AWARDS","ACHIEVEMENTS","ROSTER","MENU","AIM","CYBERSHOKE","DARKNET","SKIN_MARKET","FACEIT"]:
		# The old Teams link redirects to CLUBS. Use the live news section
		# to exercise SCENE as a distinct workspace.
		if tab=="SCENE":game.get("section_preferences")["PRO_SCENE"]="NEWS"
		game.call("_open_career_page",tab)
		await process_frame
		await process_frame
		if tab=="FACEIT" and bool(game.get("faceit_login_required")):
			var login := game.find_child("FaceitLogin_main",true,false) as Button
			if login==null or login.disabled: fail("FACEIT account login unavailable"); return
			login.pressed.emit()
			await process_frame
			await process_frame
			if bool(game.get("faceit_login_required")): fail("FACEIT account login failed"); return
		if game.get("active_page")!=tab or not is_instance_valid(body) or body.get_child_count()==0: fail("empty page "+tab); return
		visited+=1
		print("PASS: page ",tab)
	for tab in ["LADDER","STATS","FACEIT_SEASON","FACEIT_MONTHLY","LIVE"]:
		game.call("_show_page",tab)
		await process_frame
		await process_frame
		if game.get("active_page")!=tab or not is_instance_valid(body) or body.get_child_count()==0: fail("empty FACEIT page "+tab); return
		visited+=1
		print("PASS: page ",tab)
	if visited!=27: fail("incomplete workspace audit"); return
	print("PASS: all 27 release workspaces")
	game.call("_show_page","FACEIT")
	await process_frame
	await process_frame
	if game.find_child("FindMatch",true,false)==null: fail("FACEIT queue controls unavailable after login"); return
	var world: Script=load("res://scripts/faceit_world.gd")
	var simulator: Script=load("res://scripts/match_simulator.gd")
	var progress: Script=load("res://scripts/career_progress.gd")
	var accounts: Script=load("res://scripts/faceit_accounts.gd")
	var lobby: Dictionary=world.call("make_lobby",c,[],"MIRAGE",731,-1)
	if lobby.is_empty() or not accounts.call("matches_session",c,lobby): fail("first lobby or account session"); return
	var result: Dictionary=simulator.new().simulate_match(c,"MIRAGE",731,lobby)
	if result.get("scoreboard",[]).size()!=10 or result.get("rounds",[]).is_empty(): fail("match simulation"); return
	var old_matches := int(c.get("matches",0))
	progress.call("apply_faceit_result",c,lobby,result)
	if int(c.get("matches",0))!=old_matches+1 or c.get("faceit_history",[]).is_empty(): fail("settlement"); return
	var expected_elo := int(c["elo"])
	print("PASS: match settled, score=",result["our_score"],":",result["enemy_score"]," Elo=",expected_elo)
	if not bool(await game.call("prepare_close")): fail("exit save"); return
	var loaded: Dictionary=saves.call("load_career")
	if loaded.get("player_name")!="FriendSmoke" or int(loaded.get("elo",-1))!=expected_elo or int(loaded.get("matches",-1))!=old_matches+1: fail("disk reload"); return
	print("PASS: save and reload")
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	saves.call("delete_slot",1)
	print("PASS: minimal friend smoke")
	quit(0)
