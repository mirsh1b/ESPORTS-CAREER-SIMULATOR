extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://browser_probe_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"BrowserProbe","elo":1550,"day":12}))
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
	var browser := game.get("browser_shell") as Control
	assert(browser!=null)
	var mem: Dictionary = game.get("browser_state")
	assert(mem["active"]=="home" and mem["order"]==["home"])
	var catalog := browser.find_child("BrowserNewTab",true,false) as MenuButton
	var home_button := browser.find_child("BrowserHome",true,false) as Button
	assert(catalog!=null and catalog.get_index()==0 and catalog.text=="+ Сайты")
	assert(home_button!=null and home_button.get_index()==1)
	assert(catalog.get_global_rect().position.x<browser.tab_scroll.get_global_rect().position.x)
	assert(browser.call("visible_sites").is_empty())
	for id in ["housing","pc-store","delivery"]:
		assert(browser.find_child("BrowserTab_"+id,true,false)==null)
		browser.open_site(id)
		await process_frame
		assert(mem["active"]==id and browser.call("visible_sites")==[id])
		assert(is_instance_valid(browser.find_child("BrowserTab_"+id,true,false)))
		browser.close_site(id)
		assert(mem["active"]=="home" and mem["order"]==["home"])
	await process_frame
	assert(browser.call("visible_sites").is_empty(),"Home is an internal anchor, not an opened site tab")
	assert(browser.find_children("BrowserBookmark_*","Button",true,false).is_empty())
	_assert_single_header(game)
	# Populate tabs for reordering and per-tab width controls.
	for site in ["faceit","skins","aim","cybershoke","cs-updates","messages","mail","darknet","scene","settings"]:
		browser.call("_ensure",site)
	browser.call("_update")
	assert(mem["tabs"].has("skins"))
	assert(is_instance_valid(browser.find_child("BrowserTab_skins",true,false)))
	assert(browser.call("visible_sites").size()==10)
	var overflow := browser.find_child("BrowserOverflow",true,false) as MenuButton
	assert(overflow.visible and overflow.get_popup().item_count==1,"Tab settings stay available when all ten sites are visible")
	var resize_handle := browser.find_child("BrowserTabResize_faceit",true,false) as Control
	assert(resize_handle!=null,"Every visible tab must have a resize handle")
	assert(browser.call("set_tab_width","faceit",156))
	assert(browser.call("tab_width","faceit")==156)
	# Switching sites must not shift the global browser or its home shortcut.
	var initial_slots: Array = browser.visible_sites().duplicate()
	var origin := browser.get_global_rect().position
	var home_x := home_button.get_global_rect().position.x
	browser.open_site("aim")
	await process_frame
	await process_frame
	assert(browser.visible_sites()==initial_slots)
	assert(browser.get_global_rect().position.is_equal_approx(origin))
	assert(is_equal_approx((browser.find_child("BrowserHome",true,false) as Button).get_global_rect().position.x,home_x))
	browser.open_site("home")
	await process_frame
	await process_frame
	var start_page := game.find_child("BrowserStartPage",true,false) as Control
	assert(start_page!=null and start_page.is_visible_in_tree(),"Browser home route must render the current platform start page")
	for site in ["messages","faceit","scene","aim","cybershoke","mail","cs-updates","skins","darknet","housing","pc-store","delivery"]:
		var tile := start_page.find_child("StartSite_"+site,true,false) as Button
		assert(tile!=null and tile.is_visible_in_tree(),"Missing start-page tile: "+site)
		assert(tile.custom_minimum_size.x>0.0 and tile.custom_minimum_size.y>0.0,"Invalid start-page tile size: "+site)
		var icon := tile.find_child("TextureRect",true,false) as TextureRect
		assert(icon!=null and icon.texture!=null,"Missing start-page artwork: "+site)
	var before_route: Dictionary = mem["tabs"]["home"].duplicate(true)
	var drag_target := browser.find_child("BrowserTab_faceit",true,false) as Button
	var drag_payload := {"browser":browser,"site":"skins"}
	assert(drag_target.call("_can_drop_data",Vector2.ZERO,drag_payload))
	drag_target.call("_drop_data",Vector2.ZERO,drag_payload)
	await process_frame
	assert(mem["order"].find("skins")+1==mem["order"].find("faceit"))
	assert(mem["active"]=="home" and mem["tabs"]["home"]==before_route)
	assert(not browser.call("move_tab","skins","faceit",false))
	assert(not browser.call("move_tab","missing","faceit",false))
	assert(browser.call("toggle_pin","faceit"))
	assert(browser.call("toggle_pin","scene"))
	assert(browser.call("toggle_pin","aim"))
	assert(browser.call("toggle_pin","skins"))
	assert(not browser.call("toggle_pin","home"))
	assert(browser.call("visible_sites").size()==10 and "scene" in browser.call("visible_sites"))
	var scene_index: int = mem["order"].find("scene")
	assert(browser.call("move_tab_step","scene",-1))
	assert(mem["order"].find("scene")==scene_index-1)
	browser.call("open_site","messages")
	assert("faceit" in browser.call("visible_sites") and "messages" in browser.call("visible_sites"))
	var accounts := preload("res://scripts/faceit_accounts.gd")
	accounts.sign_out(game.get("career"))
	assert(not accounts.signed_in(game.get("career")))
	game.call("_show_page","SOCIAL")
	game.call("_set_social_tab","LINK_PROFILE")
	var identity := game.find_child("LinkIdentityName",true,false) as LineEdit
	assert(identity!=null,"LINK public profile must work before FACEIT login")
	identity.text="IndependentLink"
	(game.find_child("LinkIdentitySave",true,false) as Button).pressed.emit()
	assert(preload("res://scripts/link_channel_store.gd").state(game.get("career"))["nickname"]=="IndependentLink")
	for pinned in mem["pinned"].duplicate():
		assert(browser.call("toggle_pin",pinned))
	for site in ["scene","messages","mail","darknet","skins","settings"]:
		browser.call("open_site",site)
		_assert_single_header(game)
		_assert_local_nav(game,[])
		assert(not game.get("shell_sidebar").visible)
		if site=="scene":
			# The full-width HLTV directory replaced the old shared rail.
			await process_frame
			await process_frame
			var hltv := game.find_child("HLTVTeamsDirectory",true,false) as Control
			assert(hltv!=null and hltv.is_visible_in_tree(),"Native HLTV directory missing")
			assert(hltv.find_child("HLTVNav_SCENE",true,false)==null)
			for route in ["CLUBS","PRO_STATS","TOURNAMENTS","CAREER","ROSTER","MARKET"]:
				var local_button := hltv.find_child("HLTVNav_"+route,true,false) as Button
				assert(local_button!=null and local_button.is_visible_in_tree() and not local_button.disabled,"Missing native HLTV destination: "+route)
				assert(local_button.get_meta("hltv_nav_active",false)==(route=="CLUBS"))
	browser.call("open_site","home")
	_assert_local_nav(game,[])
	var day := int(game.get("career")["day"])
	browser.call("open_site","skins")
	assert(game.get("active_page")=="SKIN_MARKET" and not game.get("faceit_workspace"))
	assert(game.find_child("SkinMarketPage",true,false)!=null)
	browser.call("_address_entered","next-round.local/skins")
	assert(game.get("active_page")=="SKIN_MARKET")
	browser.call("open_site","faceit")
	assert(game.get("active_page")=="FACEIT" and game.get("faceit_workspace"))
	assert(game.get("faceit_login_required"))
	assert(game.find_child("FaceitAccountPicker",true,false)!=null)
	game.call("_show_page","LADDER")
	assert(game.get("active_page")=="FACEIT")
	game.call("_faceit_transition","switch","main")
	assert(not game.get("faceit_login_required"))
	# LINK uses the existing messages site key for backwards compatibility.
	browser.call("_address_entered","next-round.local/link")
	assert(game.get("active_page")=="SOCIAL" and mem["active"]=="messages")
	assert(not game.get("faceit_workspace"))
	assert((browser.get("address") as LineEdit).text=="esports-career-simulator.local/link")
	browser.call("_address_entered","https://esports-career-simulator.local/link")
	assert(game.get("active_page")=="SOCIAL" and mem["active"]=="messages")
	assert(not browser.get("hint").visible)
	assert(game.find_child("LinkNavigation",true,false)!=null)
	var link_dm := game.find_child("LinkPrivateNav",true,false) as Button
	assert(link_dm!=null and link_dm.is_visible_in_tree() and not link_dm.disabled)
	link_dm.pressed.emit()
	assert(game.get("social_tab")=="LINK_DM" and not game.get("faceit_workspace"))
	assert(game.find_child("LinkPrivateWorkspace",true,false)!=null and game.find_child("LinkPrivateContacts",true,false)!=null)
	assert(game.find_child("LinkPeopleNav",true,false)!=null)
	assert(game.find_child("LinkWorkspace",true,false)!=null)
	assert(game.find_child("SocialTabs",true,false)==null,"LINK must not duplicate FACEIT navigation")
	var link_day := int(game.get("career")["day"])
	(game.find_child("LinkSection_CLASSIC",true,false) as Button).pressed.emit()
	assert(game.get("social_tab")=="COMMUNITY" and game.find_child("LinkClassicWorkspace",true,false)!=null)
	var join := game.find_child("LinkCommunityJoin",true,false) as Button
	assert(join!=null and not join.disabled)
	join.pressed.emit()
	assert(preload("res://scripts/link_channel_store.gd").state(game.get("career"))["memberships"].size()==1)
	assert(str(preload("res://scripts/faceit_rules.gd").social(game.get("career"))["community"]).is_empty())
	var public_input := game.find_child("LinkPublicInput",true,false) as LineEdit
	assert(public_input!=null and public_input.editable)
	public_input.text="Browser public probe"
	public_input.text_changed.emit(public_input.text)
	var public_send := game.find_child("LinkPublicSend",true,false) as Button
	assert(public_send!=null and not public_send.disabled)
	public_send.pressed.emit()
	var channel_state := preload("res://scripts/link_channel_store.gd")
	var joined_group: String=channel_state.state(game.get("career"))["memberships"][0]
	assert(channel_state.posts(game.get("career"),joined_group).back()["text"]=="Browser public probe")
	assert(channel_state.posts(game.get("career"),joined_group).back()["name"]=="IndependentLink")
	(game.find_child("LinkChannel1",true,false) as Button).pressed.emit()
	assert(int(game.get_meta("LinkClassicChannel"))==1)
	var people_nav := game.find_child("LinkPeopleNav",true,false) as Button
	assert(people_nav!=null and people_nav.is_visible_in_tree() and not people_nav.disabled)
	people_nav.pressed.emit()
	assert(game.get("social_tab")=="LINK_PEOPLE" and not game.get("faceit_workspace"))
	var people_search := game.find_child("LinkPeopleSearch",true,false) as LineEdit
	assert(people_search!=null and people_search.editable)
	people_search.text="not_a_real_player_9823"
	people_search.text_submitted.emit(people_search.text)
	assert((game.find_child("LinkPeopleCount",true,false) as Label).text=="Нет результатов")
	var hq_nav := game.find_child("LinkSection_HQ",true,false) as Button
	assert(hq_nav!=null and hq_nav.is_visible_in_tree() and not hq_nav.disabled)
	hq_nav.pressed.emit()
	var hq := game.find_child("LinkHQWorkspace",true,false) as Control
	assert(game.get("social_tab")=="LINK_HQ" and hq!=null and not game.get("faceit_workspace"))
	var partners := _visible_button_with_caption(hq,"Напарники FACEIT")
	assert(partners!=null and not partners.disabled)
	partners.pressed.emit()
	assert(game.get("active_page")=="SOCIAL" and game.get("social_tab")=="PARTNERS" and game.get("faceit_workspace"))
	var plans := game.find_child("PartySeriesAmount",true,false) as OptionButton
	assert(plans!=null and plans.is_visible_in_tree() and not plans.disabled)
	browser.call("open_site","messages")
	hq=game.find_child("LinkHQWorkspace",true,false) as Control
	assert(hq!=null and game.get("social_tab")=="LINK_HQ" and not game.get("faceit_workspace"),"Going to FACEIT must retain LINK's team page")
	var finder := _visible_button_with_caption(hq,"Найти тиммейтов")
	assert(finder!=null and not finder.disabled)
	finder.pressed.emit()
	assert(game.get("active_page")=="FACEIT" and game.get("faceit_tab")=="LFG" and game.get("faceit_workspace"))
	assert(game.find_child("LinkLFGWorkspace",true,false)!=null)
	var lfg_search := game.find_child("LinkLFGSearch",true,false) as LineEdit
	assert(lfg_search!=null and game.get_node_or_null("NpcPartyBrowser")==null)
	lfg_search.text="not_a_real_player_9823"
	lfg_search.text_changed.emit(lfg_search.text)
	assert(game.find_child("LinkLFGJoin",true,false)==null)
	await process_frame
	browser.call("open_site","messages")
	link_dm=game.find_child("LinkPrivateNav",true,false) as Button
	assert(link_dm!=null and link_dm.is_visible_in_tree() and not link_dm.disabled)
	link_dm.pressed.emit()
	assert(game.get("social_tab")=="LINK_DM" and not game.get("faceit_workspace") and int(game.get("career")["day"])==link_day)
	browser.call("open_site","faceit")
	assert(not game.get("faceit_login_required"))
	assert(accounts.signed_in(game.get("career")))
	_assert_single_header(game)
	if is_instance_valid(game.find_child("FaceitTopElo",true,false)):
		assert(not str(browser.get("career_status").text).contains(" ELO"),"FACEIT account Elo is already visible")
	assert(game.get("faceit_sidebar").is_visible_in_tree())
	_assert_local_nav(game,[])
	await process_frame
	await process_frame
	game.call("_show_page","LADDER")
	assert(mem["active"]=="faceit")
	browser.call("open_site","aim")
	assert(game.get("active_page")=="AIM" and not game.get("faceit_workspace"))
	_assert_single_header(game)
	await process_frame
	await process_frame
	browser.call("open_site","faceit")
	assert(game.get("active_page")=="LADDER" and not game.get("faceit_login_required"))
	assert(accounts.signed_in(game.get("career")))
	browser.call("go",-1)
	assert(game.get("active_page")=="FACEIT")
	browser.call("go",1)
	assert(game.get("active_page")=="LADDER")
	var count: int = mem["tabs"]["faceit"]["history"].size()
	browser.call("refresh")
	assert(mem["tabs"]["faceit"]["history"].size()==count)
	var active_account := accounts.active_id(game.get("career"))
	for site in ["scene","home","skins","messages","aim","cybershoke","mail"]:
		browser.call("open_site",site)
		browser.call("open_site","faceit")
		assert(game.get("active_page")=="LADDER" and not game.get("faceit_login_required"))
		assert(accounts.signed_in(game.get("career")) and accounts.active_id(game.get("career"))==active_account)
	# Return to the exact internal FACEIT tab via both the browser and career link.
	game.call("_set_faceit_tab","MATCHES")
	browser.call("open_site","scene")
	browser.call("open_site","faceit")
	assert(game.get("active_page")=="FACEIT" and game.get("faceit_tab")=="MATCHES")
	game.call("_exit_faceit_workspace")
	game.call("_open_career_page","FACEIT")
	assert(game.get("active_page")=="FACEIT" and game.get("faceit_tab")=="MATCHES")
	game.call("_show_page","FACEIT_SEASON")
	game.call("_select_page_section","MINE")
	browser.call("open_site","skins")
	browser.call("open_site","faceit")
	assert(game.get("active_page")=="FACEIT_SEASON" and game.get("section_preferences")["FACEIT_SEASON_VIEW"]=="MINE")
	game.call("_open_profile","you","FACEIT")
	var profile_tabs := game.find_child("ProfileFACEITViewTabs",true,false) as TabContainer
	if profile_tabs!=null and profile_tabs.get_tab_count()>1:
		profile_tabs.current_tab=1
		browser.call("open_site","scene")
		browser.call("open_site","faceit")
		assert(game.get("active_page")=="PROFILE" and game.get("profile_id")=="you")
		assert((game.find_child("ProfileFACEITViewTabs",true,false) as TabContainer).current_tab==1)
	browser.call("close_site","faceit")
	browser.call("open_site","faceit")
	assert(game.get("active_page")=="FACEIT" and not game.get("faceit_login_required"))
	game.call("_faceit_sign_out")
	assert(not accounts.signed_in(game.get("career")))
	browser.call("open_site","scene")
	browser.call("_address_entered","from-faceit-to-legend.local/faceit/ladder")
	assert(game.get("active_page")=="FACEIT" and game.get("faceit_login_required"))
	assert(game.get("faceit_tab")=="ACCOUNTS")
	game.call("_faceit_transition","switch","main")
	assert(accounts.signed_in(game.get("career")) and not game.get("faceit_login_required"))
	# Navigation must preserve both explicit pause/play and a partially accrued
	# clock step. Synchronous route calls isolate navigation from elapsed frames.
	var navigation_speed: float = game.get("clock_speed")
	for running in [true,false]:
		game.set("clock_running",running)
		game.set("clock_accumulator",0.125 if running else 0.0)
		var accrued: float = game.get("clock_accumulator")
		browser.call("open_site","aim")
		browser.call("open_site","faceit")
		assert(game.get("faceit_workspace"))
		assert(game.get("clock_running")==running and is_equal_approx(float(game.get("clock_accumulator")),accrued))
		browser.call("open_site","home")
		browser.call("_address_entered","from-faceit-to-legend.local/faceit/ladder")
		assert(game.get("active_page")=="LADDER")
		assert(game.get("clock_running")==running and is_equal_approx(float(game.get("clock_accumulator")),accrued))
		game.call("_open_career_page","CALENDAR")
		assert(game.get("active_page")=="CALENDAR")
		game.call("_calendar_change_week",1)
		game.call("_calendar_change_week",0)
		game.call("_select_planner_day",int(game.get("career")["day"]))
		assert(game.get("clock_running")==running and is_equal_approx(float(game.get("clock_accumulator")),accrued))
		game.call("_open_career_page","OVERVIEW")
		game.call("_open_faceit_social","FRIENDS")
		assert(game.get("active_page")=="SOCIAL")
		assert(game.get("clock_running")==running and is_equal_approx(float(game.get("clock_accumulator")),accrued))
		assert(is_equal_approx(float(game.get("clock_speed")),navigation_speed))
	browser.call("_address_entered","next-round.local/home/training")
	assert(game.get("active_page")=="TRAINING")
	browser.call("_address_entered","https://example.com/")
	assert(game.get("active_page")=="TRAINING")
	game.set("match_busy",true)
	assert(not browser.call("move_tab","faceit","home",false))
	browser.call("open_site","aim")
	assert(game.get("active_page")=="TRAINING")
	game.set("match_busy",false)
	# Sleep speed remains independently clickable while ordinary time is locked.
	var saved_clock_speed: float = game.get("clock_speed")
	var view := game.get("page_container") as Control
	var mounted_view := view.get_child(0)
	var strip := game.find_child("GlobalTimeControls",true,false) as Control
	assert(strip.find_child("GlobalCalendar",true,false)==null)
	assert(browser.find_child("BrowserCalendarShortcut",true,false).is_visible_in_tree())
	await process_frame
	await process_frame
	var slots := {}
	for button in strip.find_children("*","Button",true,false):
		if button.is_visible_in_tree(): slots[button.name] = button.get_global_rect()
	game.set("activity_busy",true)
	game.set("activity_name","END DAY / SLEEP")
	game.set("activity_progress",12)
	game.set("_morning_requested",true)
	game.call("_refresh_time_controls")
	await process_frame
	await process_frame
	for node_name in slots:
		var current := "GlobalStopMorning" if node_name==&"GlobalNextMorning" else str(node_name)
		var button := strip.find_child(current,true,false) as Button
		assert(button.is_visible_in_tree() and button.get_global_rect()==slots[node_name],current+" moved during skip")
	game.set("_morning_requested",false)
	game.call("_refresh_time_controls")
	var next_morning := game.find_child("GlobalNextMorning",true,false) as Button
	assert(next_morning!=null and next_morning.disabled)
	# Exercise the current three UI options, including the unpaced MAX mode.
	assert(game.find_child("GlobalMorningSpeed2",true,false)==null)
	for speed in [3.0,0.0,1.0,0.0,3.0]:
		var speed_name := "GlobalMorningSpeedMax" if speed==0.0 else "GlobalMorningSpeed%d"%int(speed)
		var speed_button := game.find_child(speed_name,true,false) as Button
		assert(speed_button!=null and not speed_button.disabled,"Missing or disabled morning speed: "+speed_name)
		speed_button.pressed.emit()
		assert(float(game.get("morning_speed"))==speed)
		assert(float(game.get("clock_speed"))==saved_clock_speed)
		assert(speed_button.button_pressed)
		if speed==0.0:
			game.call("_refresh_sleep_progress_ui")
			var max_status := game.get("global_clock_status") as Label
			assert(max_status.text.contains("×MAX"),"MAX must be visible while sleep is running")
	game.set("activity_progress",37)
	game.call("_refresh_sleep_progress_ui")
	var time_status := game.get("global_clock_status") as Label
	assert(time_status.text.contains("37%") and time_status.text.contains("×3"),"Global sleep progress must update without a page rebuild")
	assert(view.get_child(0)==mounted_view and game.get("active_page")=="TRAINING","Status refresh replaced the active view")
	game.set("activity_busy",false)
	game.set("activity_name","")
	game.set("activity_progress",0)
	game.call("_set_morning_speed",1.0)
	game.call("_refresh_time_controls")
	# Planner lock permits a stop request but never opens a page mid-activity.
	game.set("planner_running",true)
	game.set("activity_busy",true)
	game.set("planner_cancel",false)
	browser.call("_set_enabled")
	game.call("_refresh_time_controls")
	var stop_clock := game.find_child("GlobalTimeToggle",true,false) as Button
	assert(stop_clock!=null and not stop_clock.disabled)
	assert(stop_clock.text=="СТОП")
	stop_clock.pressed.emit()
	assert(game.get("planner_cancel"))
	game.set("planner_cancel",false)
	browser.call("open_site","aim")
	assert(game.get("planner_cancel") and game.get("planner_pending_site")=="aim")
	assert(game.get("active_page")=="TRAINING")
	assert(int(game.get("career")["day"])==day)
	game.set("planner_pending_site","")
	game.set("planner_running",false)
	game.set("planner_cancel",false)
	game.set("activity_busy",false)
	browser.call("_set_enabled")
	game.call("_refresh_time_controls")
	# Training belongs to AIM, while the legacy Market address routes into
	# HLTV. Arrange the remaining site order so closing active HLTV has an
	# exact, deterministic target: the previously open AIM training page.
	assert(mem["active"]=="aim" and game.get("active_page")=="TRAINING")
	var last_site := str(mem["order"].back())
	if last_site!="aim": assert(browser.call("move_tab","aim",last_site,true))
	assert(mem["order"].back()=="aim" and not mem["pinned"].has("scene"))
	browser.call("open_site","market")
	assert(game.get("active_page")=="MARKET" and mem["active"]=="scene" and not mem["tabs"].has("market"))
	var before_alias_close: Array = mem["order"].duplicate()
	browser.call("close_site","market")
	assert(mem["order"]==before_alias_close and mem["active"]=="scene" and game.get("active_page")=="MARKET")
	browser.call("close_site","scene")
	assert(not mem["tabs"].has("scene") and mem["active"]=="aim" and game.get("active_page")=="TRAINING")
	var custom_order: Array = mem["order"].duplicate()
	game.call("_set_ui_preferences","en",1.0,false,false)
	await process_frame
	assert(game.get("ui_language")=="ru","Legacy English request must not change language")
	browser = game.get("browser_shell") as Control
	assert(mem["order"]==custom_order)
	assert(mem["tabs"].has("faceit") and game.get("active_page")=="TRAINING")
	_assert_single_header(game)
	assert(int(game.get("career")["day"])==day)
	for site in mem["order"].duplicate():
		if site!="home": browser.call("close_site",site)
	assert(mem["order"]==["home"] and mem["active"]=="home" and game.get("active_page")=="OVERVIEW")
	var retained: Dictionary=mem["tabs"]["home"].duplicate(true)
	var restored_catalog := browser.find_child("BrowserNewTab",true,false) as MenuButton
	assert(restored_catalog.is_visible_in_tree() and restored_catalog.get_index()==0 and restored_catalog.text=="+ Сайты")
	var popup := restored_catalog.get_popup()
	var restore_id: int=preload("res://scripts/browser_shell.gd").RESTORE_ALL_ID
	game.set("activity_busy",true)
	popup.id_pressed.emit(restore_id)
	assert(mem["order"]==["home"])
	game.set("activity_busy",false)
	popup.id_pressed.emit(restore_id)
	assert(mem["tabs"].size()==preload("res://scripts/browser_shell.gd").SITES.size())
	assert(mem["tabs"]["home"]==retained and game.get("active_page")=="OVERVIEW")
	assert(not browser.call("restore_all_sites"))
	assert(int(game.get("career")["day"])==day)
	print("PASS: browser tabs, history, reload, local address, busy guard, closing, preference rebuild, unchanged day")
	game.queue_free()
	await process_frame
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	quit()

func _assert_local_nav(game: Control, expected: Array) -> void:
	var nav: Dictionary = game.get("nav_buttons")
	var actual: Array = []
	for key in nav:
		if nav[key].is_visible_in_tree():
			actual.append(key)
	assert(actual.size()==expected.size(),"Unexpected visible sidebar pages: "+str(actual))
	for key in expected:
		assert(key in actual,"Missing local sidebar page: "+str(key))

func _visible_button_with_caption(parent: Control, caption: String) -> Button:
	for node in parent.find_children("*","Button",true,false):
		var button := node as Button
		if button.text==caption and button.is_visible_in_tree(): return button
	return null

func _assert_single_header(game: Control) -> void:
	var browser := game.get("browser_shell") as Control
	assert(browser.find_children("BrowserBookmark_*","Button",true,false).is_empty())
	assert((game.get("career_top") as Control).get_child_count()==1,"Career header must contain only the page title")
	var status := browser.find_child("BrowserCareerStatus",true,false) as Label
	assert(is_instance_valid(status) and status.is_visible_in_tree())
	assert(not status.text.contains("День ") and not status.text.contains("Day "),"The global clock owns time")
	assert(browser.find_child("BrowserNotifications",true,false).is_visible_in_tree())
	assert(game.find_child("GlobalTimeControls",true,false).is_visible_in_tree())
	var popup := (browser.find_child("BrowserNewTab",true,false) as MenuButton).get_popup()
	var catalog=preload("res://scripts/browser_shell.gd")
	assert(popup.item_count==catalog.SITES.size()+1,"All openable sites plus restore command and separator must remain accessible")
	assert(popup.get_item_index(catalog.RESTORE_ALL_ID)>=0)
