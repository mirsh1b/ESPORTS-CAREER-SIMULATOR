extends SceneTree
const DM = preload("res://scripts/cybershoke.gd")
const DMUI = preload("res://scripts/cybershoke_ui.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const World = preload("res://scripts/faceit_world.gd")

func _initialize() -> void:
	call_deferred("_run")

func link_in(parent: Control) -> Button:
	for node in parent.find_children("NicknameLink*","Button",true,false):
		if not node.disabled and node.get_meta("profile_id","")!="you":
			return node
	return null

func shot(path: String) -> void:
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(path)==OK)

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://nickname_probe_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"NicknameQA","elo":1550,"day":12}))
	file.close()
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1280,720)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	# Career boot now yields between restoration stages. Wait for the
	# actual terminal startup state, not just scene insertion.
	var boot_deadline := Time.get_ticks_msec()+90000
	while not bool(game.get("startup_finished")) and Time.get_ticks_msec()<boot_deadline:
		await process_frame
	if not bool(game.get("startup_complete")):
		push_error("Career startup failed: "+str(game.get("startup_stage")))
		game.queue_free()
		await process_frame
		quit(1)
		return
	await process_frame
	game.call("_set_ui_preferences","ru",1.0,false,false)
	await process_frame
	var c: Dictionary=game.get("career")
	# The old-save fixture must complete the real mandatory role dialog first.
	var role_window := game.get_node_or_null("PlayerRoleChoice") as Window
	assert(is_instance_valid(role_window) and role_window.visible)
	var role_confirm := role_window.find_child("PlayerRoleConfirm",true,false) as Button
	assert(is_instance_valid(role_confirm))
	var first_person: Dictionary=c["faceit_players"][0]
	game.call("_preview_profile",str(first_person["id"]))
	assert(game.get_node_or_null("QuickPlayerProfile")==null,"Do not stack an exclusive profile over role selection")
	role_confirm.pressed.emit()
	await process_frame
	await process_frame
	assert(bool(c["role_choice_confirmed"]) and not is_instance_valid(game.get_node_or_null("PlayerRoleChoice")))
	var browser: Control=game.get("browser_shell")
	var body: Control=game.get("page_container")
	var original_day:=int(c["day"])
	browser.call("open_site","aim")
	game.set("aim_tab","CUPS")
	game.call("_show_page","AIM")
	await process_frame
	await process_frame
	var bracket:=body.find_child("AimCupBracket",true,false) as Control
	assert(is_instance_valid(bracket))
	var link:=link_in(bracket)
	assert(is_instance_valid(link),"Expected NPC link in cup bracket")
	var id:=str(link.get_meta("profile_id"))
	var cup_id:=str(game.get("aim_cup_id"))
	assert(not World.profile(c,id).is_empty())
	var before_cup:=JSON.stringify(Aim.state(c)["cup"])
	var before_energy:=int(c["calendar"]["energy"])
	await shot("res://test-output/aim-clickable-bracket.png")
	link.pressed.emit()
	assert(game.get("active_page")=="AIM" and game.get("aim_tab")=="PROFILES")
	var aim_profile:=body.find_child("AimPlatformProfile",true,false) as Control
	assert(is_instance_valid(aim_profile) and str(aim_profile.get_meta("profile_id"))==id)
	await process_frame
	await shot("res://test-output/aim-clicked-player.png")
	var back:=body.find_child("AimProfileBack",true,false) as Button
	assert(is_instance_valid(back))
	back.pressed.emit()
	assert(game.get("active_page")=="AIM" and game.get("aim_tab")=="CUPS" and game.get("aim_cup_id")==cup_id)
	assert(JSON.stringify(Aim.state(c)["cup"])==before_cup)
	assert(int(c["day"])==original_day and int(c["calendar"]["energy"])==before_energy)
	var inactive: Button=game.call("_nickname_button","","—")
	assert(inactive.disabled)
	inactive.free()
	game.set("match_busy",true)
	game.call("_open_profile",id)
	var quick:=game.get_node_or_null("QuickPlayerProfile") as AcceptDialog
	assert(is_instance_valid(quick) and quick.title==str(World.profile(c,id)["name"]))
	assert(game.get("active_page")=="AIM" and game.get("match_busy"))
	quick.queue_free()
	await process_frame
	game.set("match_busy",false)
	browser.call("open_site","cybershoke")
	game.set("dm_tab","SERVERS")
	game.call("_show_page","CYBERSHOKE")
	var s:=DM.state(c)
	var server_index:=int(game.get("dm_server"))
	s["servers"][server_index]["rows"]=[DM.row(World.profile(c,id),"AK-47")]
	DMUI.refresh(game)
	var tree:=body.find_child("DMScoreboard",true,false) as Tree
	assert(is_instance_valid(tree))
	var item:=tree.get_root().get_first_child()
	assert(item!=null and item.get_metadata(0)==id and item.is_selectable(0))
	item.select(0)
	tree.item_mouse_selected.emit(Vector2.ZERO,MOUSE_BUTTON_LEFT)
	await process_frame
	await process_frame
	# The scoreboard now opens a platform dossier first, then offers the full profile.
	assert(game.get("active_page")=="CYBERSHOKE" and game.get("dm_tab")=="PROFILES")
	assert(str(game.get_meta("dm_platform_profile",""))==id)
	var full_profile := body.find_child("DMGlobalProfile",true,false) as Button
	assert(is_instance_valid(full_profile) and not full_profile.disabled)
	full_profile.pressed.emit()
	assert(game.get("active_page")=="SOCIAL" and game.get("social_tab")=="LINK_PROFILE")
	assert(str(game.get_meta("link_public_identity",""))==id)
	var link_back := body.find_child("LinkIdentityBack",true,false) as Button
	assert(is_instance_valid(link_back) and link_back.is_visible_in_tree())
	link_back.pressed.emit()
	assert(game.get("active_page")=="CYBERSHOKE" and game.get("dm_tab")=="PROFILES")
	assert(str(game.get_meta("dm_platform_profile",""))==id)
	var dm_back := body.find_child("DMProfileBack",true,false) as Button
	assert(is_instance_valid(dm_back))
	dm_back.pressed.emit()
	assert(game.get("dm_tab")=="SERVERS" and int(game.get("dm_server"))==server_index)
	assert(int(c["day"])==original_day and int(c["calendar"]["energy"])==before_energy)
	# Isolated UI fixture: no played matches, no world generation.
	var month := int(preload("res://scripts/career_dates.gd").month_bounds(int(c["day"])).x)
	var season: Dictionary = {}
	season[id] = {"name":str(World.profile(c,id)["name"]),"total":[120,100,50,45],"weighted_k":100.0,"weighted_d":50.0}
	s["career_seasons"] = {str(month):season}
	game.call("_dm_tab","SEASON")
	var ranking := body.find_child("DMSeasonBoard",true,false) as Tree
	assert(is_instance_valid(ranking))
	var ranked := ranking.get_root().get_first_child()
	assert(ranked!=null and str(ranked.get_metadata(0))==id)
	ranked.select(0)
	ranking.item_mouse_selected.emit(Vector2.ZERO,MOUSE_BUTTON_LEFT)
	await process_frame
	await process_frame
	assert(game.get("dm_tab")=="PROFILES" and str(game.get_meta("dm_platform_profile"))==id)
	(body.find_child("DMProfileBack",true,false) as Button).pressed.emit()
	assert(game.get("dm_tab")=="SEASON" and int(game.get_meta("dm_season_month"))==month)
	var leader := body.find_child("DMSeasonLeader0",true,false) as Button
	assert(is_instance_valid(leader) and not leader.disabled)
	leader.pressed.emit()
	await process_frame
	await process_frame
	assert(game.get("dm_tab")=="PROFILES" and str(game.get_meta("dm_platform_profile"))==id)
	game.call("_dm_tab","SERVERS")
	# Exercise the read-only route with a real DM session object. It must not
	# navigate away, alter the session, or consume energy.
	s["servers"][server_index]["rows"]=[DM.row(World.profile(c,id),"AK-47")]
	assert(DM.join(c,server_index,"AK-47","SPRAY"))
	game.set("activity_busy",true)
	game.set("activity_name","DEATHMATCH")
	var session_before:=JSON.stringify(s["session"])
	game.call("_dm_open_platform_profile",id)
	var dm_quick := game.get_node_or_null("QuickPlayerProfile") as AcceptDialog
	assert(is_instance_valid(dm_quick) and dm_quick.title.ends_with("CYBERSHOKE"))
	assert(game.get("active_page")=="CYBERSHOKE" and JSON.stringify(s["session"])==session_before)
	assert(int(c["calendar"]["energy"])==before_energy)
	game.get_node("QuickPlayerProfile").queue_free()
	await process_frame
	game.set("activity_busy",false)
	DM.finish(c)
	game.set("clock_running",false)
	# Exercise the real team route from a professional player's profile.
	var club_player: Dictionary = {}
	for person in c["faceit_players"]:
		if not str(person.get("career_life",{}).get("club","")).is_empty() and c.get("club_market",{}).get("clubs",{}).has(str(person["career_life"]["club"])):
			club_player=person
			break
	assert(not club_player.is_empty(),"Fixture must contain a contracted NPC")
	var club_tag := str(club_player["career_life"]["club"])
	var day_before := int(c["day"])
	game.call("_open_career_page","OVERVIEW")
	game.call("_open_profile",str(club_player["id"]))
	await process_frame
	await process_frame
	var team_link := body.find_child("ProfileTeamLink",true,false) as Button
	assert(is_instance_valid(team_link) and team_link.is_visible_in_tree() and not team_link.disabled)
	team_link.pressed.emit()
	assert(game.get("active_page")=="CLUBS" and game.get_meta("club_focus_tag")==club_tag)
	for tab in range(5):
		var button := body.find_child("ClubHubTab%d"%tab,true,false) as Button
		assert(is_instance_valid(button) and button.is_visible_in_tree())
		button.pressed.emit()
		for frame in range(5): await process_frame
		assert(int(game.get_meta("ClubHubView"))==tab)
		assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	var picker:=body.find_child("ClubHubPicker",true,false) as Button
	assert(is_instance_valid(picker) and picker.is_visible_in_tree() and not picker.disabled)
	picker.pressed.emit()
	await process_frame
	var picker_dialog:=game.get_node_or_null("ClubHubPickerDialog") as Window
	assert(is_instance_valid(picker_dialog) and picker_dialog.visible)
	var search:=picker_dialog.find_child("ClubHubPickerSearch",true,false) as LineEdit
	assert(is_instance_valid(search))
	search.text="no_such_club_qa"
	search.text_changed.emit(search.text)
	assert(picker_dialog.find_children("ClubHubChoice_*","Button",true,false).is_empty())
	search.text=""
	search.text_changed.emit("")
	var choices:=picker_dialog.find_children("ClubHubChoice_*","Button",true,false)
	assert(choices.size()>1)
	var target: Button
	for button in choices:
		if str(button.get_meta("club_tag",""))!=club_tag:
			target=button
			break
	assert(is_instance_valid(target),"The picker only showed the current club")
	var expected:=str(target.get_meta("club_tag"))
	target.pressed.emit()
	await process_frame
	await process_frame
	assert(not is_instance_valid(game.get_node_or_null("ClubHubPickerDialog")))
	assert(str(game.get_meta("club_focus_tag"))==expected and int(game.get_meta("ClubHubView"))==4)
	assert(int(c["day"])==day_before)
	print("PASS: real profile-to-club navigation, five club tabs, switching and no horizontal overflow")
	print("PASS: AIM bracket profile, return to selected cup, unknown slot disabled, DM nickname click and live-session player card")
	game.queue_free()
	await process_frame
	var music:=root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	quit()
