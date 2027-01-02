extends SceneTree
const G=preload("res://scripts/link_group_store.gd")
const C=preload("res://scripts/link_channel_store.gd")
const A=preload("res://scripts/faceit_accounts.gd")
const Inbox=preload("res://scripts/link_private_inbox.gd")

func _initialize() -> void: call_deferred("_run")

func screenshot(path: String) -> void:
	await process_frame
	await process_frame
	await create_timer(0.25).timeout
	if DisplayServer.get_name()!="headless" and OS.has_environment("LINK_SHOT_DIR"):
		root.get_texture().get_image().save_png(OS.get_environment("LINK_SHOT_DIR").path_join(path.get_file()))

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://link_group_probe_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"GroupProbe","elo":1550,"day":12,"role_choice_confirmed":true,"preferred_role":"ENTRY"}))
	file.close()
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1600,900)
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
	var browser := game.get("browser_shell") as Control
	var c: Dictionary=game.get("career")
	assert(C.register(c,"LinkProbe"))
	# An actual reciprocal LINK relationship, not an imported FACEIT friend.
	game.set("clock_running",false)
	var peer := ""
	for person in c["faceit_players"]:
		var id := str(person.get("id",""))
		if not Inbox.author(c,id).is_empty():
			peer=id
			break
	assert(not peer.is_empty())
	assert(Inbox.send(c,"you","Hello from LINK",peer))
	Inbox.mark_read(c,peer)
	assert(Inbox.send(c,peer,"Hello from the player"))
	Inbox.mark_read(c,"you",peer)
	assert(Inbox.reciprocal(c,"you",peer))
	Inbox.state(c)["bonds"][peer]={"trust":50,"tension":0}
	browser.call("_address_entered","next-round.local/link")
	if not A.signed_in(c):
		browser.call("open_site","faceit")
		game.call("_faceit_transition","switch","main")
		browser.call("_address_entered","next-round.local/link")
	(game.find_child("LinkGroupsNav",true,false) as Button).pressed.emit()
	assert(game.find_child("LinkGroupsWorkspace",true,false)!=null)
	assert(game.find_child("LinkGroupInput",true,false)==null)
	await screenshot("/mnt/data/link_groups_locked.png")
	(game.find_child("LinkCreateGroup",true,false) as Button).pressed.emit()
	await process_frame
	var name := game.find_child("LinkGroupName",true,false) as LineEdit
	assert(name!=null)
	var hint:=name.get_parent().find_child("LinkGroupNameHint",true,false) as Label
	var submit:Button=name.get_parent().get_parent().get_ok_button()
	name.text="Д"
	name.text_changed.emit(name.text)
	await process_frame
	assert(submit.disabled and hint.size.y>1 and hint.text.contains("32"))
	name.text="Вечерняя пати"
	name.text_changed.emit(name.text)
	var dialog := name.get_parent().get_parent() as ConfirmationDialog
	assert(not dialog.get_ok_button().disabled)
	dialog.confirmed.emit()
	await process_frame
	var key := str(game.get_meta("LinkGroupRoom"))
	assert(key.begins_with("group:") and G.allowed(c,key))
	assert(not G.name_problem(G.state(c)["groups"],"  вечерняя ПАТИ ").is_empty())
	var invite := game.find_child("LinkGroupInvite",true,false) as Button
	assert(invite!=null and not invite.disabled)
	invite.pressed.emit()
	await process_frame
	assert(G.state(c)["groups"][key]["members"].size()==1)
	var input := game.find_child("LinkGroupInput",true,false) as LineEdit
	assert(input!=null and input.editable)
	input.text="Привет! Кто сегодня готов сыграть?"
	input.text_changed.emit(input.text)
	(game.find_child("LinkGroupSend",true,false) as Button).pressed.emit()
	await process_frame
	assert(G.messages(c,key).back()["text"]=="Привет! Кто сегодня готов сыграть?")
	await screenshot("/mnt/data/link_groups_private.png")
	var saved_minute:int=c.calendar.minute
	c.calendar.minute=1015
	var schedule:=game.find_child("LinkGroupSchedule",true,false) as Button
	assert(schedule!=null and not schedule.disabled)
	schedule.pressed.emit()
	await process_frame
	var booking:=game.find_child("LinkAppointment",true,false) as ConfirmationDialog
	assert(booking!=null and booking.visible)
	var fields:=booking.find_children("*","OptionButton",true,false)
	var day:=fields[1] as OptionButton
	var time:=fields[2] as OptionButton
	assert(time.get_item_id(0)==1020 and not booking.get_ok_button().disabled)
	var summary:=booking.find_child("LinkBookingSummary",true,false) as Label
	var today:=summary.text
	assert(today.contains(time.get_item_text(time.selected)))
	day.select(1)
	day.item_selected.emit(1)
	assert(time.item_count==32 and time.get_item_id(0)==480)
	assert(summary.text!=today)
	time.select(0)
	time.item_selected.emit(0)
	assert(summary.text.contains("08:00"))
	day.select(0)
	day.item_selected.emit(0)
	time.select(0)
	var original_count:=G.messages(c,key).size()
	for minute in [1020,1410]:
		c.calendar.minute=minute
		booking.get_ok_button().pressed.emit()
		await process_frame
		assert(booking.visible and G.messages(c,key).size()==original_count)
		if minute==1020: assert(time.get_selected_id()==1050)
		else: assert(day.selected==1 and day.is_item_disabled(0))
	booking.get_cancel_button().pressed.emit()
	await process_frame
	c.calendar.minute=saved_minute
	(game.find_child("LinkRoom_elo_3000",true,false) as Button).pressed.emit()
	assert(game.find_child("LinkGroupInput",true,false)==null)
	c["elo"]=3000
	game.call("_set_social_tab","GROUPS")
	assert(game.find_child("LinkGroupInput",true,false)!=null)
	await screenshot("/mnt/data/link_groups_ranked.png")
	var hq := game.find_child("LinkSection_HQ",true,false) as Button
	assert(is_instance_valid(hq))
	hq.pressed.emit()
	await process_frame
	(game.find_child("LinkHQChat",true,false) as Button).pressed.emit()
	assert(game.get("social_tab")=="GROUPS" and game.get_meta("LinkGroupRoom")=="team:none")
	assert(game.find_child("LinkGroupInput",true,false)==null)
	assert(int(c["day"])==12)
	print("PASS: LINK group UI creation, friend invitation, send, ranked lock, unlock, HQ route, unchanged day")
	game.queue_free()
	await process_frame
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	quit()
