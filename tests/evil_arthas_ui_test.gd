extends SceneTree
const World=preload("res://scripts/faceit_world.gd")
const Special=preload("res://scripts/special_npc.gd")
const Rules=preload("res://scripts/faceit_rules.gd")
const Progress=preload("res://scripts/career_progress.gd")
const Sim=preload("res://scripts/match_simulator.gd")
var game: Control

func _initialize() -> void: call_deferred("_run")

func settle() -> void:
	for i in range(5): await process_frame
	await create_timer(0.06).timeout

func _run() -> void:
	var saves:=root.get_node("SaveManager")
	var folder:="user://evil_arthas_ui_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var file:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"ArthasQA","elo":650,"day":12}))
	file.close()
	var menu: Control=(load("res://scenes/menu.tscn") as PackedScene).instantiate()
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene=menu
	var deadline:=Time.get_ticks_msec()+30000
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
	game.set("faceit_workspace",false)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED
	root.content_scale_size=Vector2i.ZERO
	var c: Dictionary=game.get("career")
	var p:=World.profile(c,Special.ID)
	assert(not p.is_empty() and int(p["elo"])==650)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
	for size in [Vector2i(1280,720),Vector2i(1600,900)]:
		root.size=size
		await settle()
		game.call("_open_profile",Special.ID)
		await settle()
		var badge:=game.find_child("ProfileTalentBadge",true,false) as Label
		assert(badge!=null and badge.is_visible_in_tree() and badge.text=="Гений")
		var signature:=game.find_child("EvilArthasStatus",true,false) as Label
		assert(is_instance_valid(signature) and signature.is_visible_in_tree())
		assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/arthas-profile-%d.png"%size.x)==OK)
	game.call("_open_career_page","FACEIT")
	var login:=game.find_child("FaceitLogin_main",true,false) as Button
	assert(is_instance_valid(login) and not login.disabled)
	login.pressed.emit()
	assert(not game.get("faceit_login_required"))
	for size in [Vector2i(1280,720),Vector2i(1600,900)]:
		root.size=size
		await settle()
		game.call("_open_profile",Special.ID)
		await settle()
		var avatar:=game.find_child("EvilArthasAvatar",true,false) as TextureRect
		var signature:=game.find_child("EvilArthasStatus",true,false) as Label
		assert(is_instance_valid(avatar) and avatar.is_visible_in_tree() and avatar.texture.get_width()==200)
		assert(is_instance_valid(signature) and signature.is_visible_in_tree())
		assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/arthas-faceit-%d.png"%size.x)==OK)
	var lobby:=World.make_lobby(c,[],"MIRAGE",731,-1)
	assert(not lobby.is_empty())
	var found:=false
	for i in range(lobby["ours"].size()):
		if str(lobby["ours"][i]["id"])==Special.ID:
			var replacement: Dictionary=lobby["theirs"][0]
			lobby["theirs"][0]=lobby["ours"][i]
			lobby["ours"][i]=replacement
	for row in lobby["theirs"]:
		if str(row["id"])==Special.ID: found=true
	if not found:
		lobby["theirs"][0]=World.live_snapshot(p)
	# Test-only fixture, no forced production win/loss or opponent selection.
	for key in ["role_plan_ours","role_plan_theirs","chemistry"]: lobby.erase(key)
	var result: Dictionary={}
	for seed_value in range(731,771):
		result=Sim.new().simulate_match(c,"MIRAGE",seed_value,lobby)
		if not bool(result["won"]): break
	assert(not result.is_empty() and not bool(result["won"]))
	var before:=int(c["matches"])
	Progress.apply_faceit_result(c,lobby,result)
	assert(int(c["matches"])==before+1)
	var notes: Array=result.get("rival_notes",[])
	assert(notes.any(func(note: Dictionary)->bool: return note.get("kind","")==Special.REMARK))
	game.set("faceit_login_required",false)
	game.set("faceit_workspace",true)
	game.set("room_open",true)
	game.set("room_result",result)
	game.set("room_round",result["rounds"].size())
	var pref: Dictionary=game.get("section_preferences")
	pref["MATCH"]="SOCIAL"
	for size in [Vector2i(1280,720),Vector2i(1600,900)]:
		root.size=size
		game.call("_show_page","FACEIT")
		await settle()
		var quote:=game.find_child("EvilArthasWinRemark",true,false) as Label
		assert(quote!=null and quote.is_visible_in_tree() and quote.text==Special.NAME+": "+Special.remark("ru"))
		assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/arthas-postmatch-%d.png"%size.x)==OK)
	Rules.set_restriction(c,Special.ID,"muted",true)
	game.call("_show_page","FACEIT")
	await settle()
	assert(game.find_child("EvilArthasWinRemark",true,false)==null)
	print("PASS: actual game profile, real simulated FACEIT loss and visible exact quote at 1280x720 and 1600x900; mute respected")
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot",1))
	var music:=root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	quit()
