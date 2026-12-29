extends SceneTree
const M = preload("res://scripts/career_memories.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const World = preload("res://scripts/faceit_world.gd")
const Sim = preload("res://scripts/match_simulator.gd")
const Progress = preload("res://scripts/career_progress.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Registration = preload("res://scripts/faceit_registration.gd")
var game: Control

func _initialize() -> void:
	call_deferred("_run")

func settle() -> void:
	for i in range(6): await process_frame
	await create_timer(0.06).timeout

func press(id: String) -> void:
	var b := game.find_child(id,true,false) as Button
	assert(is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled,"Unavailable button: "+id)
	b.pressed.emit()
	await settle()

func shot(name: String) -> void:
	var scroll := game.get("page_scroll") as ScrollContainer
	assert(not scroll.get_h_scroll_bar().visible,"Horizontal overflow: "+name)
	print("MEMORIES LAYOUT ",root.size," ",name," vertical=",scroll.get_v_scroll_bar().visible," extra=",maxf(0,scroll.get_v_scroll_bar().max_value-scroll.get_v_scroll_bar().page))
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/memories-%d-%s.png"%[root.size.x,name])==OK)

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://memories_ui_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var file := FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"RivalQA","elo":1550,"day":12}))
	file.close()
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as Control
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene=menu
	var deadline := Time.get_ticks_msec()+30000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline: await process_frame
	assert(bool(menu.get("menu_boot_complete")))
	menu.call("_open_slot",1)
	deadline=Time.get_ticks_msec()+120000
	while current_scene==menu and Time.get_ticks_msec()<deadline: await process_frame
	assert(current_scene!=menu and current_scene!=null)
	game=current_scene as Control
	assert(bool(game.get("startup_complete")))
	await preload("res://tests/career_computer.gd").enter(self)
	game.set("clock_running",false)
	var c: Dictionary=game.get("career")
	var lobby := World.make_lobby(c,[],"MIRAGE",731,-1)
	assert(not lobby.is_empty())
	var rival := ""
	for opponent in lobby["theirs"]:
		var candidate := str(opponent.get("id",""))
		if candidate.begins_with("npc_alt_") or World.profile(c,candidate).is_empty(): continue
		rival=candidate
		break
	assert(not rival.is_empty(),"Lobby must include a primary rival with a resolvable profile")
	var total_kills := 0
	var total_deaths := 0
	var wins := 0
	var start_matches := int(c["matches"])
	var max_rating := -1.0
	for i in range(3):
		# Three real engine matches, same ten accounts, as a controlled rematch.
		var result := Sim.new().simulate_match(c,"MIRAGE",731+i,lobby.duplicate(true))
		var own := -1
		var other := -1
		var board: Array=result["scoreboard"]
		for j in range(board.size()):
			if board[j]["id"]=="you": own=j
			if board[j]["id"]==rival: other=j
		assert(own>=0 and other>=0)
		for round_data in result["rounds"]:
			for event in round_data["events"]:
				if event["type"]!="kill": continue
				total_kills+=int(int(event["actor"])==own and int(event["target"])==other)
				total_deaths+=int(int(event["actor"])==other and int(event["target"])==own)
		wins+=int(result["won"])
		max_rating=maxf(max_rating,float(board[own]["rating"]))
		Progress.apply_faceit_result(c,lobby,result)
		assert(M.array(result.get("rival_notes")).size()<=1)
	var record: Dictionary=Rules.social(c)["rivals"][rival]
	assert(int(c["matches"])==start_matches+3)
	assert(int(record["played"])==3 and int(record["wins"])==wins)
	assert(int(record["kills"])==total_kills and int(record["deaths"])==total_deaths and int(record["tracked"])==3)
	assert(is_equal_approx(float(M.museum(c)["best"]["rating"]),max_rating))
	# The paid registration policy is part of production gameplay. Fund only
	# this QA fixture, and verify the actual debit instead of bypassing it.
	var wallet := Registration.wallet(c)
	wallet["balance"]=Registration.FEE
	assert(Accounts.create(c,"RivalQAAlt"))
	assert(int(wallet["balance"])==0)
	assert(Rules.social(c)["rivals"].is_empty(),"Rival records leaked into alternate account")
	assert(Accounts.switch(c,"main"))
	assert(int(Rules.social(c)["rivals"][rival]["played"])==3)
	assert(is_equal_approx(float(M.museum(c)["best"]["rating"]),max_rating))
	# The test mutates an isolated career dictionary; publish it to the live UI
	# before exercising the account-scoped rival projection.
	game.set("career",c)
	print("PASS: three actual match settlements, event ledger, account isolation and museum record")
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED
	root.content_scale_size=Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
	for size in [Vector2i(1280,720),Vector2i(1600,900)]:
		root.size=size
		await settle()
		game.call("_open_career_page","TRAINING")
		await settle()
		await press("PageSection_SESSIONS")
		assert(game.find_child("TrainingAvailabilityReason",true,false)!=null)
		var focus_tabs := game.find_child("TrainingFocusTabs",true,false) as TabContainer
		for focus in ["AIM","UTILITY","MOVEMENT","GAME_SENSE","CLUTCH","TEAM_PLAY"]:
			if focus_tabs!=null:
				focus_tabs.current_tab=0 if focus in ["AIM","UTILITY","MOVEMENT"] else 1
				await settle()
			var action := game.find_child("TrainingStart_"+focus,true,false) as Button
			assert(action!=null and action.is_visible_in_tree(),"Training button missing "+focus)
		if focus_tabs!=null:
			focus_tabs.current_tab=0
			await settle()
		await shot("training")
		game.call("_open_career_page","CAREER")
		await settle()
		await press("CareerTabMUSEUM")
		var museum := game.find_child("CareerMuseumGroup",true,false) as Control
		assert(museum!=null and museum.is_visible_in_tree())
		for key in M.MILESTONES:
			var tile := game.find_child("Museum_"+key,true,false) as Control
			assert(tile!=null and tile.is_visible_in_tree(),"Milestone missing "+key)
		assert(game.find_child("MuseumBestMatch",true,false)!=null)
		await shot("museum")
		game.call("_open_career_page","FACEIT")
		await settle()
		if bool(game.get("faceit_login_required")):
			await press("FaceitLogin_main")
			await settle()
			assert(not bool(game.get("faceit_login_required")),"FACEIT login required before account-scoped rival list")
		game.call("_set_social_tab","FRIENDS")
		await settle()
		await press("SocialTabRIVALS")
		var panel := game.find_child("PersonalRivals",true,false) as Control
		assert(panel!=null and panel.is_visible_in_tree())
		await shot("rivals")
		await press("RivalProfile_"+rival)
		assert(game.get("profile_id")==rival and game.get("profile_tab")=="FACEIT")
		var history := game.find_child("RivalHistory",true,false) as Control
		assert(history!=null and history.is_visible_in_tree(),"Rival list must open the head-to-head tab directly")
		var views := game.find_child("ProfileFACEITViewTabs",true,false) as TabContainer
		assert(views!=null and views.current_tab==5)
		var parent := history.get_parent()
		while parent!=null and not parent is ScrollContainer:
			parent=parent.get_parent()
		if parent is ScrollContainer:
			parent.ensure_control_visible(history)
			await settle()
		await shot("profile")
	# Long-career fixture: all rivals reachable without creating all avatars at once.
	var state := Rules.social(c)
	var existing: Dictionary = state["rivals"].duplicate(true)
	for p in c["faceit_players"].slice(0,24):
		var id := str(p["id"])
		if not state["rivals"].has(id): state["rivals"][id]={"played":3,"wins":1,"name":p["name"]}
	game.call("_set_social_tab","RIVALS")
	await settle()
	var list := game.find_child("RivalList",true,false) as VBoxContainer
	var next := game.find_child("RivalNext",true,false) as Button
	assert(list!=null and next!=null)
	var seen := {}
	while true:
		assert(list.get_child_count()<=10)
		for row in list.get_children():
			for button in row.find_children("RivalProfile_*","Button",true,false):
				assert(not seen.has(button.name))
				seen[button.name]=true
		if next.disabled: break
		next.pressed.emit()
		await settle()
	var expected := 0
	for row in state["rivals"].values():
		if int(row.get("played",0))>=3: expected+=1
	assert(seen.size()==expected,"Every rival must be reachable")
	state["rivals"]=existing
	print("PASS: bounded rival list, every profile reachable; ",seen.size()," entries")
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot",1))
	print("PASS: actual rival list, clickable profile and museum at 1280x720 and 1600x900")
	quit()
