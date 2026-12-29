extends SceneTree

const Planner = preload("res://scripts/career_planner.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const World = preload("res://scripts/faceit_world.gd")
const Sim = preload("res://scripts/match_simulator.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const Parties = preload("res://scripts/npc_parties.gd")

# The real menu-to-career path, without generating thousands of prehistory maps.
# Uses only a temporary save directory, not the user's career slots.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://fast_career_probe_%d" % Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var path: String = saves.call("slot_path",1)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"RecoveryProbe","elo":1550,"day":12,"role_choice_confirmed":true,"preferred_role":"ENTRY"}))
	file.close()
	var packed := load("res://scenes/menu.tscn") as PackedScene
	assert(packed!=null)
	var menu := packed.instantiate() as Control
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene = menu
	var deadline := Time.get_ticks_msec()+30000
	while menu.get("menu_boot_complete") != true and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(menu.get("menu_boot_complete") == true)
	menu.call("_open_slot",1)
	deadline = Time.get_ticks_msec()+120000
	while current_scene==menu and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(current_scene!=menu and current_scene!=null)
	var game := current_scene
	assert(game.get("startup_complete") == true)
	await preload("res://tests/career_computer.gd").enter(self)
	assert(game.can_process() and game.is_visible_in_tree())
	assert(game.find_child("StartSite_pc-store",true,false)!=null)
	assert(int(game.get("career")["elo"])==1550)
	game.set("clock_running",false)
	var body := game.get("page_container") as Control
	assert(body!=null and body.get_child_count()>0)
	game.call("_show_page","AIM")
	for tab in ["DUELS","CUPS","HISTORY","LADDER"]:
		game.call("_aim_switch_tab",tab)
		await process_frame
		await process_frame
		assert(game.get("active_page")=="AIM")
		assert(body.find_child("AimTab"+tab,true,false)!=null,"Missing AIM tab "+tab)
		assert(body.get_child_count()>0)
	game.call("_aim_close")
	await process_frame
	assert(game.get("active_page")!="AIM")
	# Actual career scene and text controls, using the temporary save above.
	var c: Dictionary = game.get("career")
	# Both private messages and the follower graph require a confirmed
	# FACEIT session. Enter through the actual login UI before either check.
	var faceit_browser: Control=game.get("browser_shell")
	faceit_browser.call("open_site","faceit")
	for i in range(4): await process_frame
	var faceit_login := body.find_child("FaceitLogin_main",true,false) as Button
	assert(faceit_login!=null and not faceit_login.disabled,"FACEIT account gate must be actionable")
	faceit_login.pressed.emit()
	for i in range(4): await process_frame
	assert(game.get("faceit_login_required") != true,"FACEIT local session must be confirmed")
	c["elo"]=600
	var star := Rules.contact_profile(c,"npc_0031")
	assert(not star.is_empty())
	c["faceit_social"] = {}
	game.set("party_ids",[])
	game.call("_open_social_contact","npc_0031")
	await process_frame
	await process_frame
	var input := body.find_child("SocialMessageInput",true,false) as LineEdit
	assert(input!=null and input.editable)
	for i in range(3):
		assert(body.find_child("SocialSuggestedMessage%d" % i,true,false)!=null)
	input.text="го фейсит?"
	input.text_changed.emit(input.text)
	input.text_submitted.emit(input.text)
	var thread: Array = []
	var message_deadline := Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<message_deadline:
		await process_frame
		var dm_threads: Dictionary = Rules.social(c).get("dm_threads",{})
		thread = dm_threads.get("npc_0031",[])
		if thread.size()==1:
			break
	assert(thread.size()==1 and thread[0]["delivery"]=="UNREAD")
	assert((game.get("party_ids") as Array).is_empty())
	# Unread outgoing messages stay quiet; only a read receipt gets a delivery label.
	assert(body.find_child("SocialMessageDelivery",true,false)==null)
	print("PASS: actual career chat UI: rookie message to m0NESY remains unread")
	assert(Rules.request_friend(c,"npc_0031")=="FRIEND REQUEST SENT")
	var social := Rules.social(c)
	social["friend_requests"]["npc_0039"]={"status":"INCOMING","direction":"IN","sent":int(c["day"]),"due":int(c["day"])+3}
	game.call("_set_social_tab","OUTGOING")
	await process_frame
	await process_frame
	assert(body.find_child("SocialOutgoingRequests",true,false)!=null)
	assert(body.find_child("RequestStatus_npc_0031",true,false)!=null)
	assert(body.find_child("RequestStatus_npc_0039",true,false)==null)
	game.call("_set_social_tab","INCOMING")
	await process_frame
	await process_frame
	assert(body.find_child("SocialIncomingRequests",true,false)!=null)
	assert(body.find_child("RequestStatus_npc_0039",true,false)!=null)
	assert(body.find_child("RequestStatus_npc_0031",true,false)==null)
	game.call("_open_profile","npc_0031","FACEIT")
	await process_frame
	await process_frame
	assert(body.find_child("ProfileFollowers",true,false)!=null)
	var follow := body.find_child("ProfileFollowButton",true,false) as Button
	assert(follow!=null and not follow.disabled)
	follow.pressed.emit()
	await process_frame
	assert(Rules.Followers.follows(c,"npc_0031",Rules.Followers.key(c,"you")))
	print("PASS: actual career incoming/outgoing tabs and profile follow button")
	var first := World.profile(c,"npc_0031")
	var second := World.profile(c,"npc_0039")
	for i in range(10): Parties.interact(first,second,int(c["day"]),2,true,true)
	game.call("_open_profile","npc_0031","CAREER")
	await process_frame
	await process_frame
	var details := body.find_child("ChronicleDetailsToggle",true,false) as Button
	assert(details!=null and details.is_visible_in_tree() and not details.disabled)
	assert(not details.button_pressed,"Career details must start collapsed")
	details.button_pressed=true
	await process_frame
	await process_frame
	var bond_link := body.find_child("NPCBond_npc_0039",true,false) as Button
	assert(bond_link!=null and bond_link.is_visible_in_tree() and not bond_link.disabled)
	bond_link.pressed.emit()
	await process_frame
	await process_frame
	assert(game.get("profile_id")=="npc_0039" and game.get("profile_tab")=="CAREER")
	details=body.find_child("ChronicleDetailsToggle",true,false) as Button
	assert(details!=null and details.is_visible_in_tree() and not details.disabled)
	details.button_pressed=true
	await process_frame
	await process_frame
	var reciprocal := body.find_child("NPCBond_npc_0031",true,false) as Button
	assert(reciprocal!=null and reciprocal.is_visible_in_tree() and not reciprocal.disabled)
	reciprocal.pressed.emit()
	await process_frame
	await process_frame
	assert(game.get("profile_id")=="npc_0031" and game.get("profile_tab")=="CAREER")
	print("PASS: clickable reciprocal NPC career relationships")
	# Real engine result rendered through the live matchroom, without settling
	# a match into the test save. Verify geometry, not only node existence.
	game.set("clock_running",false)
	var lobby := World.make_lobby(c,[],"MIRAGE",731,-1)
	assert(not lobby.is_empty())
	var sim := Sim.new()
	var result := sim.start_match(c,"MIRAGE",731,lobby)
	sim.play_round("BALANCED","AUTO")
	game.set("room_result",result)
	game.set("room_open",true)
	game.set("match_busy",true)
	game.set("room_round",1)
	game.set("room_stage","LIVE")
	game.set("section_preferences",{"MATCH":"BOARD"})
	var scroll := game.get("page_scroll") as ScrollContainer
	root.mode = Window.MODE_WINDOWED
	# Test actual logical viewport dimensions, even in the headless driver.
	# The shipping canvas stretch normally retains a 1600x900 base canvas.
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_factor = 1.0
	for resolution in [Vector2i(1920,1080),Vector2i(1280,720)]:
		root.size=resolution
		await process_frame
		game.call("_show_page","FACEIT")
		for frame in range(4):
			await process_frame
		var viewport_size := root.get_visible_rect().size
		assert(absf(viewport_size.y-resolution.y)<2.0,"Test did not resize actual logical viewport: "+str(viewport_size))
		var fixed := game.get("fixed_page_bar") as Control
		assert(fixed.is_visible_in_tree() and not scroll.is_ancestor_of(fixed))
		assert(scroll.size.y>180.0,"Pinned controls collapsed content at "+str(resolution))
		for name in ["RoomTimeSpeed","RoomPause","RoomSimulateRemaining","PageSection_BOARD","PageSection_EVENTS"]:
			var action := fixed.find_child(name,true,false) as Control
			assert(action!=null and action.is_visible_in_tree())
			assert(action.get_global_rect().end.y<=scroll.get_global_rect().position.y+1.0,"Action not pinned: "+name)
		var board := body.find_child("FaceitLiveBoard",true,false) as Control
		assert(board!=null and board.is_visible_in_tree())
		assert(not scroll.get_h_scroll_bar().visible)
		var cells: Array = game.get("room_cells")
		assert(cells.size()==10)
		var bottom := 0.0
		for row in cells:
			var player: Control = row[0]
			assert(player.is_visible_in_tree())
			var badge := player.get_parent().find_child("FaceitLevelBadge",true,false) as TextureRect
			assert(badge!=null,"Missing FACEIT rank badge at "+str(resolution))
			var expected_badge_size := LevelBadge.COMPACT_MATCH_SIZE if resolution.y<=800 else LevelBadge.MIN_DISPLAY_SIZE
			assert(is_equal_approx(badge.custom_minimum_size.y,expected_badge_size),"Incorrect FACEIT rank badge size at "+str(resolution))
			bottom=maxf(bottom,player.get_global_rect().end.y)
		print("MATCH GEOMETRY ",resolution," viewport=",viewport_size," board_bottom=",bottom," viewport_bottom=",scroll.get_global_rect().end.y," board_height=",board.size.y," viewport_height=",scroll.size.y)
		if resolution.y<=800:
			var compact_hint := game.find_child("RoomPositionHint",true,false) as Label
			assert(compact_hint!=null and not compact_hint.visible,"Compact matchroom must not reserve a separate line for the round-side hint")
		assert(bottom<=scroll.get_global_rect().end.y+2.0,"Scoreboard extends below visible viewport at "+str(resolution))
		var timeline := game.get("room_timeline") as GridContainer
		var journal := game.get("room_journal") as TextEdit
		assert(not timeline.is_visible_in_tree() and not journal.is_visible_in_tree())
		(fixed.find_child("PageSection_EVENTS",true,false) as Button).pressed.emit()
		await process_frame
		await process_frame
		assert(not board.is_visible_in_tree())
		assert(timeline.is_visible_in_tree() and journal.is_visible_in_tree())
		assert(timeline.get_global_rect().end.y<=journal.get_global_rect().position.y)
		assert(journal.text.contains("R01"))
		var picker := body.find_child("RoundEventPicker",true,false) as OptionButton
		assert(picker.selected==0)
		(timeline.get_child(0) as BaseButton).pressed.emit()
		await process_frame
		assert(picker.selected==1)
		assert(journal.is_visible_in_tree() and not board.is_visible_in_tree())
		(fixed.find_child("PageSection_BOARD",true,false) as Button).pressed.emit()
		await process_frame
		assert(board.is_visible_in_tree() and not timeline.is_visible_in_tree() and not journal.is_visible_in_tree())
		if DisplayServer.get_name()!="headless":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png("res://test-output/compact-match-%dx%d.png" % [resolution.x,resolution.y])==OK)
	game.set("match_busy",false)
	game.set("room_open",false)
	# Exercise the actual authenticated matchmaking route, not the login gate
	# or a tab left selected by an earlier scenario.
	assert(Rules.Accounts.signed_in(c))
	game.set("faceit_session_confirmed",true)
	game.set("faceit_login_required",false)
	game.set("faceit_tab","PLAY")
	game.call("_show_page","FACEIT")
	await process_frame
	await process_frame
	# The matchmaking CTA is deliberately pinned outside the scroll area.
	var queue_bar := game.get("fixed_page_bar") as Control
	var find := queue_bar.find_child("FindMatch",true,false) as Button
	assert(find!=null and find.is_visible_in_tree(),"Pinned matchmaking action missing")
	assert(body.find_child("FindMatch",true,false)==null,"Duplicate matchmaking action in scrolling content")
	assert(not scroll.is_ancestor_of(find),"Matchmaking action must remain pinned")
	assert(find.get_global_rect().end.y<=scroll.get_global_rect().position.y+1.0,"Pinned matchmaking action overlaps scroll content")
	game.call("_open_career_page","TRAINING")
	await process_frame
	await process_frame
	assert((body.find_child("TrainingStart_AIM",true,false) as Button).is_visible_in_tree())
	game.call("_open_career_page","CALENDAR")
	await process_frame
	await process_frame
	assert((body.find_child("CalendarCoachTariffs",true,false) as Button).is_visible_in_tree())
	assert(body.find_child("CalendarStartSimulation",true,false)==null)
	var account: Dictionary=game.get("career")
	Planner.Contract.state(account)["dm_coach_until"]=Planner.DM.stamp(account)+Planner.Coach.TERM
	game.call("_show_page","CALENDAR")
	await process_frame
	await process_frame
	assert((body.find_child("CalendarStartSimulation",true,false) as Button).is_visible_in_tree())
	print("PASS: fixed match controls, all ten visible players at 1920x1080 and 1280x720, live tab updates, queue and career sections")
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot",1))
	print("PASS: fast saved-career boot and four AIM tabs")
	quit(0)
