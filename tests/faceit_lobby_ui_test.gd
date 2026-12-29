extends SceneTree
const Strip=preload("res://scripts/faceit_form_strip.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	assert(Strip.ink("K/D","1.15",Color.WHITE)==Strip.HIGH)
	assert(Strip.ink("K/D","0.95",Color.WHITE)==Color.WHITE)
	assert(Strip.ink("K/D","0.94",Color.WHITE)==Strip.LOW)
	assert(Strip.ink("K/D","—",Color.WHITE)==Strip.MUTED)
	var saves := root.get_node("SaveManager")
	var path := "user://lobby_probe_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"LobbyProbe","elo":1550,"day":12}))
	file.close()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var boot_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=boot_deadline:
			push_error("Career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
	assert(game.get("startup_complete"))
	game.call("_set_ui_preferences","ru",1.0,false,false)
	await process_frame
	await process_frame
	var role = game.find_child("PlayerRoleChoice",true,false)
	if is_instance_valid(role):
		role.find_child("PlayerRoleConfirm",true,false).pressed.emit()
		await process_frame
	var c: Dictionary=game.career
	var a=preload("res://scripts/faceit_accounts.gd")
	var s=a.state(c)
	c.player_portrait=24
	c.elo=903
	c.matches=48
	c.faceit_history = [{"kills":99,"deaths":1,"won":true,"rounds":21,"damage":5000}]
	for n in 20:
		c.faceit_history.append({"kills":18,"deaths":15,"won":n%5 in [0,2,3],"rounds":20,"damage":1640,"headshots":9,"rating":1.14})
	c.stats_totals={"kills":86,"deaths":100}
	s.own.main.name="LobbyProbe"
	s.own.main.avatar_portrait=24
	s.own.main.avatar_choice=-1
	c.pro_career.balance=0
	game.faceit_login_required=true
	game.browser_shell.open_site("faceit")
	for i in 10: await process_frame
	game.find_child("FaceitLogin_main",true,false).pressed.emit()
	for i in 8: await process_frame
	c.last_match={"lobby":{"map":"MIRAGE"},"our_score":16,"enemy_score":11}
	game._show_page("FACEIT")
	await check_layout(game,"solo")
	assert(game.find_child("FaceitPartySlots",true,false).get_child_count()==5)
	var seats := game.find_child("FaceitPartySlots",true,false)
	var last_right:=0.0
	for index in range(5):
		var tile:=seats.get_child(index) as Control
		assert(tile.name=="FaceitPartySlot%d"%index and tile.is_visible_in_tree())
		assert(tile.global_position.x>=last_right)
		last_right=tile.get_global_rect().end.x
		if index in [0,4]:
			assert(tile.find_child("FaceitLockedSlot%d"%index,true,false).is_visible_in_tree())
			assert(tile.find_children("*","BaseButton",true,false).is_empty())
	var kd:=seats.find_child("FaceitPartyKD",true,false) as Label
	assert(kd.text=="1.20" and kd.get_theme_color("font_color")==Strip.HIGH)
	var avg:=seats.find_child("FaceitPartyAVG",true,false) as Label
	assert(avg.is_visible_in_tree() and avg.text=="18.0")
	assert(avg.tooltip_text.contains("20 из 20"))
	var recent:=seats.find_child("FaceitFormStrip",true,false)
	assert(recent.entries.size()==20 and recent.entries[0].kills==18)
	print("PASS five visible seats, two locks and last 20")
	var quick := game.find_child("FaceitQuickInvites",true,false) as Button
	if quick:
		var list := game.find_child("FaceitQuickList",true,false) as Control
		assert(not list.visible)
		quick.button_pressed=true
		assert(list.is_visible_in_tree() and list.get_child_count()>0)
		quick.button_pressed=false
		assert(not list.visible)
	assert(game.find_child("FaceitMapPool",true,false).is_ancestor_of(game.find_child("FaceitPreferredMap",true,false)))
	assert(game.find_children("FindMatch","Button",true,false).size()==1)
	assert(game.fixed_page_bar.is_ancestor_of(game.find_match_button))
	for target in ["FaceitEmptySlot1","FaceitEmptySlot3","FaceitPartyInvitations"]:
		game.find_child(target,true,false).pressed.emit()
		for i in 6: await process_frame
		assert(game.active_page=="SOCIAL")
		game.find_child("FaceitNavPLAY",true,false).pressed.emit()
		for i in 6: await process_frame
		assert(game.active_page=="FACEIT")
	print("PASS invitations and return")
	for card in game.map_cards:
		card.pressed.emit()
		assert(card.button_pressed and card.get_node("SelectedMapCheck").visible)
		assert(game.selected_map==card.get_meta("map_name"))
		assert(game.find_child("FaceitLobbyArtwork",true,false).texture==card.get_meta("picture").texture)
	print("PASS all map choices")
	root.size=Vector2i(1920,1080)
	game.map_cards[2].pressed.emit()
	await check_layout(game,"hd")
	assert(game.selected_map=="ANCIENT")
	assert(game.find_child("FaceitPreferredMap",true,false).text=="ANCIENT")
	var ids=game.career.faceit_social.friends
	print("friends ",ids)
	for id in ids.slice(0,4): game.party_ids.append(id)
	game._show_page("FACEIT")
	await check_layout(game,"party")
	var party_slots:=game.find_child("FaceitPartySlots",true,false)
	for id in [1,2,3]:
		var member:=party_slots.get_node("FaceitPartySlot%d"%id)
		var member_avg:=member.find_child("FaceitPartyAVG",true,false) as Label
		assert(member_avg.is_visible_in_tree() and member.get_global_rect().encloses(member_avg.get_global_rect()))
	assert(game.find_child("FaceitRemoveParty_"+str(ids[0]),true,false)!=null)
	game.find_child("FaceitRemoveParty_"+str(ids[0]),true,false).pressed.emit()
	for i in 8: await process_frame
	assert(not ids[0] in game.party_ids)
	game.party_ids.clear()
	game._show_page("FACEIT")
	for i in 8: await process_frame
	var portrait_size := own_portrait_size(game)
	game.find_match_button.pressed.emit()
	await check_layout(game,"search")
	assert(game.match_busy and game.pending_lobby.is_empty())
	assert(own_portrait_size(game).is_equal_approx(portrait_size))
	assert(game.find_child("FaceitSearchConsole",true,false).is_visible_in_tree())
	assert(game.map_cards[0].disabled)
	if game.match_busy and game.pending_lobby.is_empty():
		game.find_match_button.pressed.emit()
		var deadline := Time.get_ticks_msec()+30000
		while game.queue_cancel_pending and Time.get_ticks_msec()<deadline:
			await process_frame
		await check_layout(game,"cancel")
	assert(not game.match_busy and not game.map_cards[0].disabled)
	assert(own_portrait_size(game).is_equal_approx(portrait_size))
	assert(game.selected_map=="ANCIENT")
	print("PASS lobby end")
	game.queue_free()
	await process_frame
	root.get_node("Soundtrack").shutdown()
	await create_timer(0.3).timeout
	quit()

func own_portrait_size(game: Control) -> Vector2:
	var slot := game.find_child("FaceitPartySlot2",true,false)
	var portrait := slot.find_child("FaceitPartyPortrait",true,false) as Button
	assert(portrait.is_visible_in_tree() and portrait.get_meta("profile_id")=="you")
	return portrait.size

func check_layout(game,tag):
	for i in 10: await process_frame
	print(tag," ",game.active_page," ",game.page_container.size," ",game.page_scroll.size," ",game.find_match_button.text)
	assert(preload("res://scripts/interface_ui.gd").layout_defects(game.page_container).is_empty())
	assert(not game.page_scroll.get_h_scroll_bar().visible)
