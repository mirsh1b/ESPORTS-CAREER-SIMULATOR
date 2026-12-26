extends SceneTree

const Browser = preload("res://scripts/browser_shell.gd")
const Data = preload("res://scripts/game_data.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fixture(path: String, nickname: String) -> Control:
	var saves := root.get_node("SaveManager")
	saves.set("save_path",path)
	if not FileAccess.file_exists(path):
		var file := FileAccess.open(path,FileAccess.WRITE)
		assert(file!=null)
		file.store_string(JSON.stringify({"player_name":nickname,"elo":1550,"day":12}))
		file.close()
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var boot_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=boot_deadline:
			push_error("Career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return null
		await process_frame
	assert(game.get("startup_complete"))
	game.call("_set_ui_preferences","ru",1.0,false,false)
	return game

func _assert_social_routes() -> void:
	for site in ["messages","faceit"]:
		for tab in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","COMMUNITY","FILTERS","RIVALS","INVALID"]:
			var routes := [{"page":"SOCIAL","workspace":site=="faceit","fields":{"social_tab":tab}}]
			var raw := {"version":Browser.MEMORY_VERSION,"order":[site],"tabs":{site:{"history":routes,"index":0}}}
			var parsed := Browser.sanitize_memory(raw)
			var restored: String = parsed["tabs"][site]["history"][0]["fields"].get("social_tab","FRIENDS")
			assert(restored==("FRIENDS" if tab=="INVALID" else tab),"Social route lost: "+site+"/"+tab)
	print("PASS all social subpages restored, invalid route rejected")

func _assert_monthly_routes() -> void:
	var fields: Dictionary={"monthly_ladder_global":true,"monthly_ladder_month":24323,"monthly_ladder_page":12,"monthly_ladder_search":"donk","monthly_ladder_order":"-WR"}
	var raw: Dictionary={"version":Browser.MEMORY_VERSION,"order":["faceit"],"tabs":{"faceit":{"history":[{"page":"FACEIT_MONTHLY","workspace":true,"fields":fields},{"page":"PROFILE","workspace":true,"fields":{"profile_return":"FACEIT_MONTHLY","profile_id":"npc_0030"}}],"index":1}}}
	var parsed:=Browser.sanitize_memory(raw)
	var routes: Array=parsed["tabs"]["faceit"]["history"]
	assert(routes.size()==2)
	assert(routes[0]["fields"]==fields)
	assert(routes[1]["fields"]["profile_return"]=="FACEIT_MONTHLY")
	fields["monthly_ladder_order"]="OPPONENT"
	fields["monthly_ladder_global"]="invalid"
	fields["monthly_ladder_month"]=-1
	fields["monthly_ladder_page"]=-50
	parsed=Browser.sanitize_memory(raw)
	var cleaned: Dictionary=parsed["tabs"]["faceit"]["history"][0]["fields"]
	assert(not cleaned.has("monthly_ladder_global") and not cleaned.has("monthly_ladder_order"))
	assert(cleaned["monthly_ladder_month"]==0 and cleaned["monthly_ladder_page"]==0)

func _run() -> void:
	_assert_social_routes()
	_assert_monthly_routes()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var folder := "user://browser_persistence_%d" % Time.get_ticks_usec()
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var path := folder.path_join("career_1.json")
	var game := await _fixture(path,"BrowserQA")
	if not is_instance_valid(game): return
	await process_frame
	var browser := game.get("browser_shell") as Control
	var mem: Dictionary = game.get("browser_state")
	var day := int(game.get("career")["day"])
	var elo := int(game.get("career")["elo"])
	browser.call("open_site","faceit")
	assert(game.get("faceit_login_required"))
	game.call("_faceit_transition","switch","main")
	game.call("_show_page","LADDER")
	game.set("ladder_search","deko")
	game.call("_show_page","LADDER")
	browser.call("open_site","aim")
	game.call("_aim_close")
	assert(game.get("active_page")=="LADDER" and game.get("faceit_workspace") and not game.get("faceit_login_required"))
	assert(game.get("ladder_search")=="deko")
	browser.call("_address_entered","https://faceit")
	assert(game.get("active_page")=="LADDER")
	assert(browser.get("hint").visible)
	browser.call("_address_entered","https://from-faceit-to-legend.local/faceit")
	assert(game.get("active_page")=="FACEIT")
	assert(not browser.get("hint").visible)
	assert(not game.get("faceit_login_required"))
	browser.call("go",-1)
	assert(game.get("active_page")=="LADDER" and game.get("ladder_search")=="deko")
	browser.call("open_site","aim")
	game.set("aim_tab","HISTORY")
	game.call("_show_page","AIM")
	browser.call("close_site","market")
	browser.call("open_inbox")
	assert(game.get("active_page")=="INBOX" and not game.get("faceit_workspace"))
	assert(mem["active"]=="mail")
	for busy in ["match_busy","activity_busy","planner_running"]:
		game.set(busy,true)
		await process_frame
		assert(browser.get("notification_button").disabled and browser.get("go_button").disabled)
		browser.call("open_site","faceit")
		browser.call("open_inbox")
		assert(game.get("active_page")=="INBOX")
		game.set(busy,false)
		await process_frame
		assert(not browser.get("notification_button").disabled)
	var c: Dictionary = game.get("career")
	var calendar: Dictionary = c.get("calendar",{}).duplicate(true)
	calendar["energy"] = 63
	c["calendar"] = calendar
	game.set("career",c)
	assert(int(game.get("career").get("calendar",{}).get("energy",-1))==63,"Energy fixture must update the active career")
	var saved_mail: Variant = c.get("player_mail",{})
	var saved_social: Dictionary = c.get("faceit_social",{}).duplicate(true)
	c["player_mail"] = {"messages":[{"read":false,"archived":false},{"read":true,"archived":false},{"read":false,"archived":true}]}
	c["faceit_social"]["invites"] = ["npc_0000"]
	c["faceit_social"]["friend_requests"] = {"npc_0001":{"status":"INCOMING"}}
	c["faceit_accounts"]["signed_in"] = true
	browser.call("refresh_status")
	assert(browser.get("notification_button").text.ends_with("(1)"))
	assert(browser.get("social_notification_button").visible and browser.get("social_notification_button").text.ends_with("(2)"))
	c["player_mail"]["messages"][0]["read"] = true
	browser.call("refresh_status")
	assert(not browser.get("notification_button").text.contains("("))
	assert(browser.get("social_notification_button").text.ends_with("(2)"))
	c["player_mail"] = saved_mail
	c["faceit_social"] = saved_social
	browser.call("refresh_status")
	var status_label := browser.find_child("BrowserCareerStatus",true,false) as Label
	assert(is_instance_valid(status_label) and status_label.text.contains("63%"),"Browser status must reflect the current career energy")
	assert(int(c["day"])==day and int(c["elo"])==elo)
	# A clean browser session opens only Home; create the tabs this scenario reorders.
	browser.call("_ensure","skins")
	browser.call("_ensure","cs-updates")
	browser.call("_update")
	assert(browser.call("move_tab","skins","faceit",false))
	assert(browser.call("toggle_pin","faceit"))
	assert(browser.call("toggle_pin","cs-updates"))
	assert(browser.call("move_tab","cs-updates","skins",false))
	assert(browser.call("set_tab_width","faceit",164))
	var custom_order: Array = mem["order"].duplicate()
	browser.call("flush_memory")
	assert(FileAccess.file_exists(path+Browser.MEMORY_SUFFIX))
	assert(not FileAccess.file_exists(path+Browser.MEMORY_SUFFIX+".tmp"))
	var loaded := Browser.read_memory(path+Browser.MEMORY_SUFFIX)
	assert(not loaded["tabs"].has("market"))
	assert(loaded["order"]==custom_order)
	assert(loaded["tabs"].has("skins"))
	var aim_history: Dictionary = loaded["tabs"]["aim"]
	assert(aim_history["history"][aim_history["index"]]["fields"]["aim_tab"]=="HISTORY")
	assert(loaded["pinned"]==["faceit","cs-updates"])
	assert(loaded["tab_widths"]["faceit"]==164)
	var corrupted := {"version":1,"order":["aim","faceit","faceit","unknown"],"tabs":{"aim":{"history":[{"page":"AIM","workspace":false,"fields":{"aim_mode":"BOGUS","match_busy":true,"aim_history_page":-10}}],"index":9999},"faceit":{"history":[{"page":"TRAINING","workspace":true,"fields":{}}],"index":0}},"tab_widths":{"aim":999,"faceit":164,"unknown":180}}
	var repaired := Browser.sanitize_memory(corrupted)
	assert(repaired["order"]==["home","aim"] and repaired["tabs"].has("home"))
	var fields: Dictionary = repaired["tabs"]["aim"]["history"][0]["fields"]
	assert(not fields.has("aim_mode") and not fields.has("match_busy") and int(fields["aim_history_page"])==0)
	assert(repaired["tab_widths"]["aim"]==Browser.TAB_WIDTH_MAX)
	assert(not repaired["tab_widths"].has("faceit") and not repaired["tab_widths"].has("unknown"))
	assert(Browser.sanitize_memory({"version":1,"tabs":null,"order":[]}).is_empty())
	var bad_path := folder.path_join("corrupt.browser.json")
	var bad_file := FileAccess.open(bad_path,FileAccess.WRITE)
	bad_file.store_string("{broken json")
	bad_file.close()
	assert(Browser.read_memory(bad_path).is_empty())
	game.queue_free()
	await process_frame
	game = await _fixture(path,"BrowserQA")
	if not is_instance_valid(game): return
	await process_frame
	browser = game.get("browser_shell") as Control
	mem = game.get("browser_state")
	assert(game.get("active_page")=="OVERVIEW")
	# A fresh session restores favorites and widths, not open pages or history.
	assert(mem["order"]==["home"] and mem["tabs"].keys()==["home"])
	assert(browser.call("visible_sites").is_empty())
	assert(mem["pinned"]==["faceit","cs-updates"])
	assert(mem["tab_widths"]["faceit"]==164)
	browser.call("open_site","faceit")
	assert(game.get("active_page")=="FACEIT" and game.get("faceit_workspace") and game.get("faceit_login_required"))
	game.call("_faceit_transition","switch","main")
	browser.call("open_site","aim")
	assert(game.get("aim_tab")=="DUELS")
	game.call("_set_ui_preferences","en",1.0,false,false)
	await process_frame
	assert(game.get("ui_language")=="ru","Legacy English request must not change language")
	browser = game.get("browser_shell") as Control
	assert(browser.get("career_status").text.contains("Энергия"))
	browser.call("open_inbox")
	assert(game.get("active_page")=="INBOX")
	game.queue_free()
	await process_frame
	game = await _fixture(folder.path_join("career_2.json"),"OtherSlot")
	if not is_instance_valid(game): return
	await process_frame
	mem = game.get("browser_state")
	assert(mem["order"]==["home"] and mem["tabs"].keys()==["home"])
	game.get("browser_shell").call("open_site","faceit")
	assert(mem["tabs"]["faceit"]["history"].size()==1)
	assert(mem["pinned"].is_empty())
	game.queue_free()
	await process_frame
	var saves := root.get_node("SaveManager")
	saves.set("slot_directory",folder)
	saves.call("leave_slot")
	assert(saves.call("delete_slot",1))
	assert(not FileAccess.file_exists(path+Browser.MEMORY_SUFFIX))
	assert(FileAccess.file_exists(folder.path_join("career_2.json")))
	print("PASS: root URL, AIM return, busy guards, status, invalid route rejection, persistence, language rebuild and slot isolation")
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	quit()
