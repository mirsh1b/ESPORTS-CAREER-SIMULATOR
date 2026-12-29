extends SceneTree
const Aim = preload("res://scripts/aim_hub.gd")
const UI = preload("res://scripts/interface_ui.gd")
var game: Control
var overflow: Array = []
var screens := 0

func _initialize() -> void:
	call_deferred("_run")

func settle() -> void:
	for i in range(4):
		await process_frame
	await create_timer(0.06).timeout

func press(id: String) -> void:
	var b := game.find_child(id,true,false) as Button
	assert(is_instance_valid(b) and not b.disabled and b.is_visible_in_tree(),"Unavailable button: "+id)
	b.pressed.emit()
	await settle()

func measure(name: String,shot: bool=false) -> void:
	await settle()
	var scroll := game.get("page_scroll") as ScrollContainer
	var bar := scroll.get_v_scroll_bar()
	var vertical := bar.visible
	var extra := maxi(0,ceili(bar.max_value-bar.page)) if vertical else 0
	var horizontal := scroll.get_h_scroll_bar().visible
	var box := game.get("page_container") as Control
	var defects := UI.layout_defects(box)
	screens+=1
	print("LAYOUT ",root.size.x,"x",root.size.y," ",name," | extra=",extra," | horizontal=",horizontal," | labels=",defects.size())
	if vertical or horizontal or not defects.is_empty():
		overflow.append("%s %s: %dpx, horizontal=%s, labels=%d"%[str(root.size),name,extra,str(horizontal),defects.size()])
	if shot and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/compact-%d-%s.png"%[root.size.x,name])==OK)

func visit(page: String) -> void:
	game.call("_open_career_page",page)
	await settle()
	if page in ["FACEIT","LIVE"] and game.get("faceit_login_required"):
		await press("FaceitLogin_main")
		assert(not game.get("faceit_login_required"))
		if page=="LIVE":
			game.call("_show_page","LIVE")
			await settle()
	assert(game.get("active_page")==page)

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://compact_ui_%d" % Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var file := FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"LayoutProbe","elo":1550,"day":100}))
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
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1280,720)
	var c: Dictionary=game.get("career")

	game.set("clock_running",false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
	var s := Aim.state(c)
	s["played"]=5
	c["day"]=100
	c["calendar"]["minute"]=960
	s["daily_cups"]=[]
	s["daily_cup_day"]=0
	s["cup"]={}
	Aim.sync_cups(c)
	var events := Aim.daily_events(c)
	assert(events.size()==3)
	var event_id := str(events[1]["id"])
	for size in [Vector2i(1280,720),Vector2i(1600,900)]:
		root.size=size
		await settle()
		await visit("FACEIT")
		for section in ["QUEUE","STATS","MATCHES","FRIENDS"]:
			await press("PageSection_"+section)
			await measure("faceit-"+section.to_lower(),section=="QUEUE")
		# Build the actual room overview with ten existing identities; no
		# matches, clock advancement or generated results are needed.
		var sample: Array=c.get("faceit_players",[])
		assert(sample.size()>=10)
		var room_parent:=VBoxContainer.new()
		room_parent.custom_minimum_size.x=0
		var page_box:=game.get("page_container") as VBoxContainer
		for child in page_box.get_children():
			if child is Control: child.hide()
		page_box.add_child(room_parent)
		var portal=load("res://scripts/faceit_portal.gd")
		portal.room_overview(game,{"ours":sample.slice(0,5),"theirs":sample.slice(5,10),"map":"MIRAGE"},true,room_parent)
		await measure("faceit-room-five-v-five",true)
		assert(room_parent.find_children("MatchroomCompactPlayer","PanelContainer",true,false).size()==10)
		room_parent.queue_free()
		await visit("AIM")
		await press("AimTabDUELS")
		var duel_tabs := game.find_child("AimDuelViewViews",true,false) as TabContainer
		assert(duel_tabs!=null)
		duel_tabs.current_tab=0
		await measure("aim-duels",true)
		duel_tabs.current_tab=1
		await measure("aim-strength")
		await press("AimTabCUPS")
		await press("AimCupSelect_"+event_id)
		var cup_tabs := game.find_child("AimCupViewViews",true,false) as TabContainer
		assert(cup_tabs!=null)
		cup_tabs.current_tab=0
		await measure("aim-bracket",true)
		var stages := game.find_child("AimBracketStageViews",true,false) as TabContainer
		if stages!=null:
			for index in range(stages.get_tab_count()):
				stages.current_tab=index
				await measure("aim-stage-%d"%index,true)
		cup_tabs.current_tab=1
		await measure("aim-entrants",true)
		await press("AimTabHISTORY")
		await measure("aim-history")
		await press("AimTabLADDER")
		await measure("aim-ladder",true)
		var next := game.find_child("AimLadderNext",true,false) as Button
		if not next.disabled:
			await press("AimLadderNext")
			await measure("aim-ladder-next")
		await press("AimBrowserClose")
		await visit("CYBERSHOKE")
		for tab in ["SERVERS","RECORDS","PERSONAL","ANALYTICS","SUBSCRIPTIONS","PROFILES","SEASON","COACH"]:
			game.call("_dm_tab",tab)
			await measure("cybershoke-"+tab.to_lower(),tab=="RECORDS")
		for page in ["LADDER","STATS","FACEIT_SEASON","PRO_STATS","OVERVIEW","TRAINING","CAREER","SOCIAL","PROFILE","INBOX","CALENDAR","LIVE","TOURNAMENTS","CLUBS","MARKET","SCENE","AWARDS","ROSTER","MENU"]:
			await visit(page)
			if page=="OVERVIEW":
				var tabs := game.find_child("CyberOverview",true,false) as TabContainer
				assert(tabs!=null and tabs.get_tab_count()==4)
				for index in range(tabs.get_tab_count()):
					tabs.current_tab=index
					await measure("overview-tab-%d"%index,true)
				await visit("OVERVIEW")
				tabs=game.find_child("CyberOverview",true,false) as TabContainer
				assert(tabs!=null and tabs.current_tab==3,"Overview tab selection must survive a page refresh")
				tabs.current_tab=0
				await settle()
			else:
				await measure(page.to_lower(),page in ["STATS","PRO_STATS","CAREER"])
			if page=="MARKET":
				for section in ["FINANCE","ROSTER","NEWS","AGENTS"]:
					await press("PageSection_"+section)
					await measure("market-"+section.to_lower(),true)
			if page=="STATS":
				var stats_sections: Array=["DETAILS","MAPS","RECORDS","LAST"] if game.faceit_workspace else ["DETAILS","RECORDS","MAPS","ARCHIVE","LAST"]
				if game.faceit_workspace:
					assert(not game.page_section_buttons.has("ELO_TREND"))
					assert(game.page_container.find_child("FaceitEloGraph",true,false)!=null)
					for period in [10,30,0]:
						assert(game.page_container.find_child("FaceitEloPeriod%d"%period,true,false)!=null)
				for section in stats_sections:
					await press("PageSection_"+section)
					await measure("stats-"+section.to_lower())
				await press("PageSection_SUMMARY")
			if page=="MENU":
				for id in ["MenuDisplayMode","MenuAutosaveInterval","MenuAnimations","MenuMasterVolume","TrackPicker","MenuApplySettings","SettingsReturnToMenu","SettingsQuitGame"]:
					var control := game.page_container.find_child(id,true,false) as Control
					assert(is_instance_valid(control) and control.is_visible_in_tree(),id)
					assert(game.page_scroll.get_global_rect().encloses(control.get_global_rect()),id)
			if page in ["TOURNAMENTS","AWARDS"]:
				var key: String = {"TOURNAMENTS":"TournamentWorkspaceTabs","AWARDS":"AnnualAwardsTabs"}[page]
				var tabs := game.find_child(key,true,false) as TabContainer
				assert(tabs!=null)
				for index in range(tabs.get_tab_count()):
					tabs.current_tab=index
					await measure(page.to_lower()+"-tab-%d"%index,true)
			if page=="FACEIT_SEASON":
				for section in ["MINE","ARCHIVE"]:
					await press("PageSection_"+section)
					await measure("season-"+section.to_lower())
				await press("PageSection_TOP")
	print("AUDIT: ",screens," screens; ",overflow.size()," with remaining overflow or label defects")
	for issue in overflow:
		print("REMAINING ",issue)
	if overflow.is_empty():
		print("PASS: compact workspace navigation and measured layout audit")
	else:
		push_error("Compact workspace audit failed: %d layouts require scrolling or contain label defects" % overflow.size())
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot",1))
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	quit(0 if overflow.is_empty() else 1)
