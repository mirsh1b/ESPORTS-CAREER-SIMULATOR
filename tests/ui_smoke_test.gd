extends SceneTree

const Planner = preload("res://scripts/career_planner.gd")
const UIStrings = preload("res://scripts/interface_ui.gd")
const World = preload("res://scripts/faceit_world.gd")
const RoundModel = preload("res://scripts/faceit_round_model.gd")
const NeonSkin = preload("res://scripts/cyber_design.gd")
const EloTrend = preload("res://scripts/elo_graph.gd")
const FaceitSkin = preload("res://scripts/faceit_portal.gd")
const AimSkin = preload("res://scripts/aim_hub_ui.gd")
const AimModel = preload("res://scripts/aim_hub.gd")
const Chat = preload("res://scripts/social_dialogue.gd")
const ProfileLayout = preload("res://scripts/profile_layout.gd")
const ProfileCharts = preload("res://scripts/profile_charts.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var graph := EloTrend.new()
	graph.set_values([{"elo":1000},{"elo":1000}])
	assert(graph.chart_bounds() == Vector2(975,1025),"Flat ELO chart must have nonzero area")
	graph.set_values([{"elo":1000},{"elo":INF},{"elo":1025}])
	assert(graph.values.size()==2,"Invalid ELO samples must not reach drawing code")
	graph.free()
	assert(UIStrings.event_text("DAY 12  ·  Trial invitation from POL.","ru") == "ДЕНЬ 12 · Приглашение на просмотр от POL.")
	assert(UIStrings.event_text("WARMUP · 3s","ru") == "РАЗМИНКА · 3 с")
	assert(UIStrings.career_status("POL / STARTER","ru") == "POL / ОСНОВА")
	assert(UIStrings.career_status("POL / BENCHED","ru") == "POL / ЗАПАС")
	assert(UIStrings.event_text("Fox planted · A site","ru") == "Fox установил бомбу · плент A")
	assert(UIStrings.event_text("Fox planted · A site","en") == "Fox planted · A site")
	assert(Chat.localize_legacy("Fox: "+Chat.render("WIN",42),"ru") == "Fox: "+Chat.render("WIN",42,"ru"))
	var saves := root.get_node("SaveManager")
	var test_path := "user://ui_smoke_%d.json" % Time.get_ticks_usec()
	saves.set("save_path", test_path)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path", "user://ui_prefs_test_%d.cfg" % Time.get_ticks_usec())
	root.add_child(game)
	var boot_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=boot_deadline:
			push_error("UI smoke startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
	await process_frame
	game.call("_set_ui_preferences", "en", UIStrings.SCALE_DEFAULT, false, false)
	await process_frame
	await process_frame
	var role_window := game.find_child("PlayerRoleChoice",true,false) as Window
	if is_instance_valid(role_window):
		(role_window.find_child("PlayerRoleConfirm",true,false) as Button).pressed.emit()
		await process_frame
	assert(float(game.get("match_pacing_scale")) == 1.0)
	assert(is_equal_approx(root.content_scale_factor, UIStrings.SCALE_DEFAULT))
	var compact_nav: Dictionary = game.get("nav_buttons")
	assert(compact_nav.size() == NeonSkin.NAV.size())
	assert(compact_nav.has("PRO_STATS"),"Professional statistics must have a direct menu entry.")
	assert(compact_nav.has("PROFILE"))
	for id in compact_nav:
		var nav: Button = compact_nav[id]
		assert(not nav.text.is_empty() and nav.icon != null)
	assert((compact_nav["OVERVIEW"] as Button).custom_minimum_size.y <= 30.0)
	var overview_box := game.get("page_container") as Control
	for panel_name in ["CyberOverview","CyberIdentity","CyberPhase","CyberToday","CyberRecentResults","CyberStats","CyberFriends"]:
		assert(overview_box.find_child(panel_name,true,false)!=null, "Missing dashboard panel: "+panel_name)
	assert(overview_box.find_child("CyberLiveList",true,false)==null,"LIVE belongs exclusively to FACEIT")
	var browser_status := game.find_child("BrowserCareerStatus",true,false) as Label
	assert(is_instance_valid(browser_status) and browser_status.is_visible_in_tree())
	assert(browser_status.text.contains("%d%%" % int(game.get("career")["calendar"]["energy"])))
	assert((game.get("career_top") as Control).get_child_count()==1,"Duplicate career header widgets")
	# Persistent time toolbar, shared speed, no forced navigation or accidental
	# time advance during an activity. Call _process explicitly for deterministic ticks.
	var toolbar := game.find_child("GlobalTimeControls", true, false) as Control
	assert(is_instance_valid(toolbar) and toolbar.visible)
	var play := toolbar.find_child("GlobalTimeToggle", true, false) as Button
	var fast := toolbar.find_child("GlobalTimeSpeed8", true, false) as Button
	assert(is_instance_valid(play) and not play.disabled and is_instance_valid(fast))
	var clock_career: Dictionary = game.get("career")
	var minute_before := int(clock_career["calendar"]["minute"])
	play.pressed.emit()
	assert(bool(game.get("clock_running")) and game.get("active_page") == "OVERVIEW")
	# The UI clock deliberately consumes at most one three-minute quantum per frame.
	for _tick in range(5):
		game.call("_process", 0.6)
	assert(int(clock_career["calendar"]["minute"]) == minute_before + 15)
	fast.pressed.emit()
	assert(float(game.get("clock_speed")) == 8.0 and fast.button_pressed)
	for _tick in range(5):
		game.call("_process", 0.075)
	assert(int(clock_career["calendar"]["minute"]) == minute_before + 30)
	game.call("_show_page", "LIVE")
	assert(bool(game.get("clock_running")) and toolbar.visible)
	game.call("_show_page", "FACEIT")
	assert(bool(game.get("clock_running")) and toolbar.visible)
	play.pressed.emit()
	assert(not bool(game.get("clock_running")) and game.get("active_page") == "FACEIT")
	_career_navigation(game, "OVERVIEW")
	game.call("_set_clock_speed", 1.0)
	game.set("activity_busy", true)
	game.call("_refresh_clock")
	assert(play.disabled)
	game.call("_toggle_clock")
	assert(not bool(game.get("clock_running")))
	game.set("activity_busy", false)
	game.call("_refresh_clock")
	assert(not play.disabled)
	var minute_saved := int(clock_career["calendar"]["minute"])
	game.call("_process", 100.0)
	assert(int(clock_career["calendar"]["minute"]) == minute_saved)
	assert(toolbar.find_child("GlobalNextMorning", true, false) != null)
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/neon-overview.png") == OK)
	game.set("match_pacing_scale", 0.05)
	var sizes: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(3840, 2160)]
	for size in sizes:
		root.mode = Window.MODE_WINDOWED
		root.size = size
		for page in ["OVERVIEW", "FACEIT", "ROSTER", "SCENE", "TRAINING", "LADDER", "STATS", "CAREER", "SOCIAL", "PROFILE", "INBOX", "MENU", "TOURNAMENTS", "CLUBS", "MARKET", "CALENDAR", "LIVE", "AIM", "AWARDS", "FACEIT_SEASON", "PRO_STATS"]:
			_career_navigation(game, page)
			await process_frame
			await process_frame
			await process_frame
			var scroll := game.get("page_scroll") as ScrollContainer
			_assert_page_theme(game, str(page))
			_assert_connected_buttons(game.get("page_container"))
			var page_box := game.get("page_container") as Control
			assert(scroll.size.x > 0.0 and scroll.size.y > 0.0, "Scroll viewport collapsed.")
			assert(page_box.size.x <= scroll.size.x + 1.0, "Page wider than scroll viewport: %s" % page)
			assert(not scroll.get_h_scroll_bar().visible, "Horizontal overflow on %s" % page)
			var defects := UIStrings.layout_defects(page_box)
			assert(defects.is_empty(),"Collapsed labels on %s at %s: %s" % [page,size,"; ".join(defects)])
	game.call("_set_ui_preferences", "ru", 1.0, false, false)
	var russian_nav: Dictionary = game.get("nav_buttons")
	assert(russian_nav["AIM"].text == "АИМ 1 НА 1")
	assert(russian_nav["LIVE"].text == "LIVE")
	assert(russian_nav["FACEIT_SEASON"].text == "ТОП-20 FACEIT")
	assert(russian_nav["PRO_STATS"].text == "ПРО-СТАТИСТИКА")
	for size in sizes:
		root.size = size
		for page in ["OVERVIEW", "FACEIT", "ROSTER", "SCENE", "TRAINING", "LADDER", "STATS", "CAREER", "SOCIAL", "PROFILE", "INBOX", "MENU", "TOURNAMENTS", "CLUBS", "MARKET", "CALENDAR", "LIVE", "AIM", "AWARDS", "FACEIT_SEASON", "PRO_STATS"]:
			_career_navigation(game, page)
			await process_frame
			await process_frame
			await process_frame
			var ru_scroll := game.get("page_scroll") as ScrollContainer
			_assert_page_theme(game, str(page))
			_assert_connected_buttons(game.get("page_container"))
			var ru_page := game.get("page_container") as Control
			assert(ru_page.size.x <= ru_scroll.size.x + 1.0, "Russian layout overflow: %s at %s" % [page, size])
			assert(not ru_scroll.get_h_scroll_bar().visible)
			var defects := UIStrings.layout_defects(ru_page)
			assert(defects.is_empty(),"Collapsed Russian labels on %s at %s: %s" % [page,size,"; ".join(defects)])
	# Stress the largest supported UI scale at the smallest common resolution.
	root.size = Vector2i(1280,720)
	game.call("_set_ui_preferences","ru",1.2,false,false)
	for page in ["OVERVIEW","FACEIT","ROSTER","SCENE","TRAINING","LADDER","STATS","CAREER","SOCIAL","PROFILE","INBOX","MENU","TOURNAMENTS","CLUBS","MARKET","CALENDAR","LIVE","AIM","AWARDS","FACEIT_SEASON","PRO_STATS"]:
		_career_navigation(game, page)
		await process_frame
		await process_frame
		await process_frame
		_assert_page_theme(game,str(page))
		_assert_connected_buttons(game.get("page_container"))
		var stress_scroll := game.get("page_scroll") as ScrollContainer
		var stress_page := game.get("page_container") as Control
		assert(not stress_scroll.get_h_scroll_bar().visible,"Page overflow at 120%%: "+page)
		var defects := UIStrings.layout_defects(stress_page)
		assert(defects.is_empty(),"Text geometry at 120%% on %s: %s" % [page,"; ".join(defects)])
	# Exercise the populated portal independently of whether a save has reached a cup.
	var portal_career: Dictionary = game.get("career")
	var old_pro_stats: Dictionary = portal_career.get("pro_stats",{}).duplicate(true)
	var fixture_rows: Array = []
	for i in range(10):
		fixture_rows.append(["ui_fixture_%d"%i,"Player %d"%i,0 if i<5 else 1,16,16,5,1400,7,15,1.08,"RIFLER"])
	portal_career["pro_stats"] = {"maps":[{"id":1,"day":int(portal_career["day"]),"a":"POL","b":"NAVI","tier":"T1","event":"UI TEST","map":"MIRAGE","score_a":13,"score_b":9,"rounds":22,"rows":fixture_rows}],"serial":1,"discarded":0}
	_career_navigation(game,"PRO_STATS")
	await process_frame
	await process_frame
	var portal: Control = game.get("page_container").find_child("ProStatisticsPortal",true,false)
	assert(is_instance_valid(portal),"Pro statistics portal must open.")
	var results_body := portal.find_child("ProStatisticsResults",true,false) as Control
	assert(is_instance_valid(results_body))
	for tab in ["teams","events","results","players"]:
		_press_named(portal,"ProStatsTab_"+tab)
		assert(results_body.get_meta("pro_stats_view")==tab)
		_assert_connected_buttons(results_body)
	var map_filter := portal.find_child("ProStatsFilter_map",true,false) as OptionButton
	assert(is_instance_valid(map_filter))
	map_filter.select(1)
	map_filter.item_selected.emit(1)
	map_filter.select(0)
	map_filter.item_selected.emit(0)
	await process_frame
	await process_frame
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible,"Populated pro statistics overflow.")
	assert(UIStrings.layout_defects(portal).is_empty(),"Populated pro statistics have collapsed labels.")
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/pro-stats-1280x720.png") == OK)
	portal_career["pro_stats"] = old_pro_stats
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.size = Vector2i(1920, 1080)
	game.call("_show_page", "FACEIT")
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/release-faceit-ru.png") == OK)
	# Exercise the four real AIM views without altering the rest of the smoke career.
	var aim_original: Dictionary = game.get("career")
	var aim_probe := aim_original.duplicate(true)
	var aim_pool: Array = AimModel.eligible_players(aim_probe)
	assert(aim_pool.size() >= 7)
	for i in range(5):
		assert(not AimModel.ranked(aim_probe,str(aim_pool[i]["id"]),AimModel.MODES[i%3],733+i).is_empty())
	# Isolate the registration scenario from the smoke career's current weekday.
	aim_probe["day"] = 1+floori(float(int(aim_probe["day"])-1)/7.0)*7
	aim_probe["calendar"]["minute"] = 480
	AimModel.state(aim_probe)["registration"] = {}
	AimModel.state(aim_probe)["daily_cups"] = []
	AimModel.state(aim_probe)["daily_cup_day"] = 0
	AimModel.state(aim_probe)["cup"] = {}
	var cup_test_id:=str(aim_pool[0]["id"])
	AimModel.state(aim_probe)["npc_stats"][cup_test_id]={"played":10,"wins":7,"losses":3,"mode_stats":{"RIFLE":{"played":5,"wins":4}}}
	var sample_aim_record:Dictionary=AimSkin._cup_aim_record(aim_probe,cup_test_id)
	assert(int(sample_aim_record["played"])==10 and int(sample_aim_record["wins"])==7 and is_equal_approx(float(sample_aim_record["winrate"]),70.0),"Cup UI must read saved AIM winrate totals")
	game.set("aim_cup_id","")
	game.set("career",aim_probe)
	_career_navigation(game,"AIM")
	_press_named(game.get("page_container"),"AimTabCUPS")
	var daily := AimModel.daily_events(aim_probe)
	assert(daily.size()==2)
	var first_id := str(daily[0]["id"])
	_press_named(game.get("page_container"),"AimCupSelect_"+str(daily[1]["id"]))
	assert(game.get("aim_cup_id")==str(daily[1]["id"]))
	assert(game.get("page_container").find_child("AimCupBracket",true,false)!=null)
	_press_named(game.get("page_container"),"AimCupSelect_"+first_id)
	var cup_lobby_grid:=game.get("page_container").find_child("AimCupLobbyGrid",true,false) as GridContainer
	assert(is_instance_valid(cup_lobby_grid) and cup_lobby_grid.get_child_count()>0,"Cup lobby must render a visual seed grid")
	var fixture_parent:=VBoxContainer.new()
	var fixture_card:=AimSkin._cup_entrant_card(game,fixture_parent,cup_test_id,1)
	assert(fixture_card.find_child("AimCupAimElo",true,false)!=null and fixture_card.find_child("AimCupAimWinrate",true,false)!=null,"Entrant card must expose AIM Elo and winrate")
	var fixture_profile:Dictionary=World.profile(aim_probe,cup_test_id)
	if int(fixture_profile.get("elo",0))>=100:
		assert(fixture_card.find_child("AimCupFaceitLevel",true,false)!=null,"Entrant card must expose FACEIT level")
	var fixture_wr:=fixture_card.find_child("AimCupAimWinrate",true,false) as Label
	assert(fixture_wr.tooltip_text.contains("RIFLE"),"AIM winrate tooltip must include discipline breakdown when present")
	fixture_parent.free()
	var cup_bracket := game.get("page_container").find_child("AimCupBracket",true,false) as Control
	var clicked := ""
	for link in cup_bracket.find_children("NicknameLink*","Button",true,false):
		if not link.disabled and str(link.get_meta("profile_id",""))!="you":
			clicked = str(link.get_meta("profile_id"))
			link.pressed.emit()
			break
	assert(not clicked.is_empty(),"AIM bracket must expose a real player's profile link")
	assert(game.get("active_page")=="PROFILE" and game.get("profile_id")==clicked)
	_press_named(game.get("fixed_page_bar"),"ProfileBack")
	assert(game.get("active_page")=="AIM" and game.get("aim_tab")=="CUPS" and game.get("aim_cup_id")==first_id)
	_press_named(game.get("page_container"),"AimCupEnter")
	assert(AimModel.sync_cups(aim_probe,first_id)["roster"].has("you"))
	_press_named(game.get("page_container"),"AimCupWithdraw")
	assert(not AimModel.sync_cups(aim_probe,first_id)["roster"].has("you"))
	_press_named(game.get("page_container"),"AimCupEnter")
	aim_probe["calendar"]["minute"] = 720
	AimModel.sync_cups(aim_probe)
	assert(AimModel.state(aim_probe)["cup"]["status"]=="ACTIVE")
	assert(not AimModel.cup_match(aim_probe).is_empty())
	game.call("_show_page","AIM")
	toolbar = game.find_child("GlobalTimeControls",true,false) as Control
	play = toolbar.find_child("GlobalTimeToggle",true,false) as Button
	fast = toolbar.find_child("GlobalTimeSpeed8",true,false) as Button
	for resolution in [Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = resolution
		for tab in AimSkin.TABS:
			_press_named(game.get("page_container"),"AimTab"+tab)
			await process_frame
			await process_frame
			var aim_body := game.get("page_container") as Control
			var aim_scroll := game.get("page_scroll") as ScrollContainer
			assert(aim_body.find_child("AimTab"+tab,true,false)!=null)
			assert(toolbar.is_visible_in_tree() and not play.disabled and not fast.disabled)
			var marker: String = {"DUELS":"AimFind","CUPS":"AimCupBracket","HISTORY":"AimHistoryDetail","LADDER":"AimLadderTable","MONTHLY":"AimMonthlyTable","PROFILES":"AimProfileRecordedStats"}[tab]
			if tab=="CUPS":
				assert(aim_body.find_child("AimCupEntrants",true,false)!=null)
				assert(aim_body.find_child("AimCupRegistration",true,false)!=null)
				assert(aim_body.find_child("AimCupEntrantsGrid",true,false)!=null)
				var cup_level:=aim_body.find_child("AimCupPlayerFaceitLevel",true,false)
				var cup_wr:=aim_body.find_child("AimCupPlayerAimWinrate",true,false)
				assert(cup_level!=null and cup_wr!=null,"Bracket cards must show FACEIT level and AIM winrate")
			if tab=="DUELS":
				assert(aim_body.find_child("AimNpcDuels",true,false)!=null)
				for control in ["AimHero","AimRecentSummary","AimCommunityPreview","AimModeRIFLE","AimModePISTOL","AimModeAWP"]:
					assert(aim_body.find_child(control,true,false)!=null,"Missing redesigned AIM component: "+control)
				var duel_views := aim_body.find_child("AimDuelViewViews",true,false) as TabContainer
				assert(duel_views!=null and duel_views.get_tab_count()==3)
				var previous_view := duel_views.current_tab
				duel_views.current_tab=2
				await process_frame
				await process_frame
				assert(aim_body.find_child("AimCashSearch",true,false).is_visible_in_tree())
				assert(not aim_scroll.get_h_scroll_bar().visible,"AIM cash horizontal overflow")
				duel_views.current_tab=previous_view
				await process_frame
				await process_frame
			elif tab=="LADDER":
				var next_ladder := aim_body.find_child("AimLadderNext",true,false) as Button
				assert(next_ladder!=null)
				if not next_ladder.disabled:
					var old_ladder_page := int(game.get_meta("aim_ladder_page",0))
					next_ladder.pressed.emit()
					await process_frame
					await process_frame
					assert(int(game.get_meta("aim_ladder_page",0))==old_ladder_page+1)
					_press_named(aim_body,"AimLadderPrevious")
					await process_frame
					await process_frame
					assert(int(game.get_meta("aim_ladder_page",0))==old_ladder_page)
			assert(aim_body.find_child(marker,true,false)!=null,"Missing AIM view "+tab)
			assert(not aim_scroll.get_h_scroll_bar().visible,"AIM horizontal overflow "+tab)
			if resolution.x==1920 and DisplayServer.get_name()!="headless":
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png("res://test-output/aim-"+str(tab).to_lower()+".png")==OK)
	game.set("career",aim_original)
	assert(saves.call("save_career",aim_original))
	_press_named(game.get("page_container"),"AimBrowserClose")
	await process_frame
	assert(str(game.get("active_page"))!="AIM")
	assert((game.get("shell_sidebar") as Control).visible)
	game.set("aim_tab","DUELS")
	game.call("_set_ui_preferences", "en", 1.0, false, false)
	root.size = Vector2i(1920, 1080)
	_career_navigation(game, "TOURNAMENTS")
	await create_timer(0.25).timeout
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/tournaments-1920x1080.png") == OK)
	_career_navigation(game, "MENU")
	game.call("_set_ui_preferences", "ru", 0.9, false, true)
	await process_frame
	assert(game.get("ui_language") == "ru")
	assert(is_equal_approx(root.content_scale_factor, UIStrings.SCALE_DEFAULT))
	assert((game.get("top_title") as Label).text == "НАСТРОЙКИ ИНТЕРФЕЙСА")
	game.call("_set_ui_preferences", "en", 1.0, false, false)
	_career_navigation(game, "SCENE")
	await create_timer(0.25).timeout
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/pro-scene-1920x1080.png") == OK)
	_career_navigation(game, "CAREER")
	await process_frame
	await process_frame
	var career_page := game.get("page_container") as Control
	var career_tabs := career_page.find_child("CyberCareerTabs",true,false) as HFlowContainer
	assert(career_tabs!=null and career_tabs.get_child_count()==4)
	var tab_groups := {"DYNAMICS":"CareerDynamicsGroup","PROGRESS":"CareerProgressGroup","HONORS":"CareerHonorsGroup","HISTORY":"CareerHistoryGroup"}
	for key in tab_groups:
		var tab := career_tabs.find_child("CareerTab"+str(key),true,false) as Button
		assert(tab!=null)
		tab.pressed.emit()
		await process_frame
		assert((career_page.find_child(tab_groups[key],true,false) as Control).visible)
		assert(game.get_meta("cyber_career_tab")==key)
	(career_tabs.find_child("CareerTabDYNAMICS",true,false) as Button).pressed.emit()
	var offer_filters := career_page.find_child("CareerOfferFilters",true,false)
	assert(offer_filters!=null and offer_filters.get_child_count()==3)
	(offer_filters.find_child("CareerFilterTRIALS",true,false) as Button).pressed.emit()
	assert(not (career_page.find_child("CareerContractOffers",true,false) as Control).visible)
	assert((career_page.find_child("CareerTrialOffers",true,false) as Control).visible)
	(offer_filters.find_child("CareerFilterALL",true,false) as Button).pressed.emit()
	await process_frame
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/career-1920x1080.png") == OK)
	game.call("_show_page", "FACEIT")
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/faceit-queue-1920x1080.png") == OK)
	var button := game.get("find_match_button") as Button
	assert(button != null and not button.disabled)
	assert(button.size.x > 100.0 and button.size.y >= 43.0)
	assert(game.get("map_cards").size() == 5)
	assert((game.get("page_container") as Control).find_child("FaceitPortalBanner",true,false)!=null)
	assert(game.get("faceit_workspace"))
	assert((game.get("faceit_sidebar") as Control).visible and not (game.get("career_sidebar") as Control).visible)
	assert((game.get("faceit_top") as Control).visible and not (game.get("career_top") as Control).visible)
	var portal_search := (game.get("faceit_top") as Control).find_child("FaceitSearch",true,false) as LineEdit
	assert(portal_search!=null and portal_search.editable)
	game.call("_exit_faceit_workspace")
	await process_frame
	assert(game.get("active_page")=="OVERVIEW" and not game.get("faceit_workspace"))
	assert((game.get("career_sidebar") as Control).visible)
	game.call("_show_page","FACEIT")
	await process_frame
	assert(game.get("faceit_workspace"))
	# Submit the top search with a deliberately stale filter.
	game.set("ladder_filter","T1")
	game.set("ladder_sort","ADR")
	var site_search := (game.get("faceit_top") as Control).find_child("FaceitSearch",true,false) as LineEdit
	site_search.text = "test_search"
	site_search.text_submitted.emit(site_search.text)
	_assert_page_theme(game,"LADDER")
	assert(game.get("ladder_filter")=="ALL" and game.get("ladder_sort")=="ELO")
	assert(game.get("ladder_search")=="test_search")
	_press_named(game.get("page_container"),"FaceitLadderReset")
	assert(game.get("ladder_search")=="")
	_press_named(game.get("faceit_top"),"FaceitTopAccount")
	assert((game.get("page_container") as Control).find_child("FaceitAccountPicker",true,false)!=null)
	_press_named(game.get("faceit_sidebar"),"FaceitNavSOCIAL")
	_press_named(game.get("page_container"),"FaceitSocialBack")
	assert(game.get("faceit_tab")=="PLAY" and game.get("find_match_button")!=null)
	# Drive the actual sidebar actions, not just page construction.
	for route in ["LADDER","SOCIAL","PROFILE","STATS","LIVE","FACEIT_SEASON","PLAY"]:
		var site_nav := game.get("faceit_sidebar") as Control
		var route_button := site_nav.find_child("FaceitNav"+route,true,false) as Button
		assert(is_instance_valid(route_button) and not route_button.disabled,"Missing FACEIT route: "+route)
		route_button.pressed.emit()
		await process_frame
		await process_frame
		assert(game.get("faceit_workspace"),"FACEIT session lost on "+route)
		_assert_page_theme(game,"FACEIT" if route=="PLAY" else route)
		_assert_connected_buttons(game.get("page_container"))
		if route in ["SOCIAL","FACEIT_SEASON"] and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png("res://test-output/faceit-workspace-"+route+".png")==OK)
		for forbidden in ["AIM","TOURNAMENTS","HOME","AVATARS","REPORTS","ACCOUNTS"]:
			assert(site_nav.find_child("FaceitNav"+forbidden,true,false)==null)
	var season_button := (game.get("page_container") as Control).find_child("FaceitSeasonTop20",true,false) as Button
	assert(is_instance_valid(season_button) and not season_button.disabled)
	season_button.pressed.emit()
	_assert_page_theme(game,"FACEIT_SEASON")
	_press_named(game.get("page_container"),"FaceitSeasonBack")
	assert(game.get("find_match_button")!=null)
	_press_named(game.get("faceit_sidebar"),"FaceitNavFACEIT_SEASON")
	game.call("_set_ui_preferences","ru",1.0,false,false)
	_assert_page_theme(game,"FACEIT_SEASON")
	assert(game.get("faceit_workspace"))
	game.call("_show_page","OVERVIEW")
	assert(game.get("active_page")=="FACEIT_SEASON","Career route escaped FACEIT")
	var blocked_exit := (game.get("faceit_sidebar") as Control).find_child("ExitFaceit",true,false) as Button
	game.set("match_busy",true)
	blocked_exit.pressed.emit()
	assert(game.get("faceit_workspace"),"Busy session exited")
	game.set("match_busy",false)
	blocked_exit.pressed.emit()
	assert(game.get("active_page")=="OVERVIEW" and not game.get("faceit_workspace"))
	game.call("_set_ui_preferences","en",1.0,false,false)
	game.call("_show_page","FACEIT")
	_press_named(game.get("faceit_top"),"FaceitTopAccount")
	await process_frame
	assert((game.get("page_container") as Control).find_child("FaceitAccountPicker",true,false)!=null)
	_press_named(game.get("page_container"),"FaceitAccountTabREPORTS")
	_assert_page_theme(game,"FACEIT")
	assert(game.get("faceit_tab")=="REPORTS")
	_press_named(game.get("page_container"),"FaceitAccountTabACCOUNTS")
	_press_named(game.get("page_container"),"FaceitSignOut")
	await process_frame
	assert(game.get("find_match_button")==null)
	game.call("_show_page","SOCIAL")
	await process_frame
	_assert_page_theme(game,"SOCIAL")
	_press_named(game.get("faceit_top"),"FaceitTopAccount")
	_press_named(game.get("page_container"),"FaceitLogin_main")
	await process_frame
	assert(game.get("find_match_button")!=null)
	_press_named(game.get("faceit_top"),"FaceitTopAccount")
	_press_named(game.get("page_container"),"FaceitAccountTabAVATARS")
	await process_frame
	assert((game.get("page_container") as Control).find_child("FaceitAvatarPicker",true,false)!=null)
	_press_named(game.get("page_container"),"FaceitAvatar4")
	assert(int(game.get("career")["faceit_accounts"]["own"]["main"]["avatar_choice"])==4)
	_press_named(game.get("faceit_top"),"FaceitTopPlay")
	await process_frame
	button = game.get("find_match_button") as Button
	var map_buttons: Array = game.get("map_cards")
	map_buttons[2].pressed.emit()
	assert(game.get("selected_map") == "ANCIENT" and map_buttons[2].button_pressed)
	game.set("activity_busy",true)
	game.call("_show_page","FACEIT")
	assert((game.get("map_picker_ref") as OptionButton).disabled)
	for map_button in game.get("map_cards"):
		assert(map_button.disabled)
	game.call("_on_map_selected",0)
	assert(game.get("selected_map")=="ANCIENT","Busy map selection changed")
	game.set("activity_busy",false)
	game.call("_show_page","FACEIT")
	game.call("_exit_faceit_workspace")
	game.call("_open_profile", "npc_0000")
	await create_timer(0.25).timeout
	assert(game.get("active_page") == "PROFILE" and game.get("profile_id") == "npc_0000")
	var layout_script: Script = load("res://scripts/profile_layout.gd") as Script
	var charts_script: Script = load("res://scripts/profile_charts.gd") as Script
	assert(layout_script != null and layout_script.can_instantiate(), "Profile layout must compile independently.")
	assert(charts_script != null and charts_script.can_instantiate(), "Profile charts must compile independently.")
	assert(ProfileLayout.localized_text(game,"TEST","ТЕСТ") == "TEST")
	var profile_box := game.get("page_container") as Control
	assert(profile_box.find_child("ProfileIdentity",true,false)!=null)
	assert(profile_box.find_child("ProfileAttributes",true,false)!=null)
	assert(profile_box.find_child("ProfileComparison",true,false)!=null)
	assert(profile_box.find_child("ProfileColumns",true,false) is HFlowContainer)
	assert(profile_box.find_child("RatingTrend",true,false)!=null)
	assert(UIStrings.layout_defects(profile_box).is_empty(),"NPC profile has collapsed labels.")
	var attributes := profile_box.find_child("ProfileAttributes",true,false) as Control
	assert(attributes.size.y<600.0,"Attributes card grew beyond a readable layout.")
	var identity := profile_box.find_child("ProfileIdentity",true,false) as Control
	assert(identity.size.y<600.0,"Identity card grew beyond a readable layout.")
	for tab in ["FACEIT","CAREER","SOCIAL","ATTRIBUTES"]:
		game.call("_set_profile_tab",tab)
		await process_frame
		await process_frame
		assert(game.get("profile_tab")==tab)
		assert(profile_box.find_child("ProfileIdentity",true,false)!=null)
		assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
		assert(UIStrings.layout_defects(profile_box).is_empty(),"NPC profile tab has collapsed labels: "+tab)
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/player-profile-1920x1080.png") == OK)
	root.size = Vector2i(1280,720)
	await process_frame
	await process_frame
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible, "Profile must adapt after resizing.")
	root.size = Vector2i(1920,1080)
	await process_frame
	await process_frame
	# Compact friends page: one section, local search and selected contact.
	game.call("_show_page","FACEIT")
	game.call("_show_page", "SOCIAL")
	await process_frame
	await process_frame
	var social_box := game.get("page_container") as Control
	assert(social_box.find_child("SocialWorkspace",true,false) != null)
	assert(social_box.find_child("CyberSocialEvents",true,false) == null)
	assert(social_box.find_child("SocialInvites",true,false) == null)
	var contacts := social_box.find_child("SocialContactList",true,false) as ItemList
	var search := social_box.find_child("SocialSearch",true,false) as LineEdit
	assert(contacts != null and contacts.item_count >= 4 and search != null)
	var initial_count := contacts.item_count
	search.text = "__no_matching_friend__"
	search.text_changed.emit(search.text)
	assert(contacts.item_count == 0 and is_instance_valid(search))
	assert(str(game.get("social_contact_id")).is_empty())
	assert(social_box.find_child("SocialPartyAction",true,false) == null)
	search.text = ""
	search.text_changed.emit("")
	assert(contacts.item_count == initial_count)
	contacts.item_selected.emit(1)
	assert(str(game.get("social_contact_id")) == str(contacts.get_item_metadata(1)))
	assert(social_box.find_child("SocialPartyAction",true,false) != null)
	await process_frame
	await process_frame
	assert(UIStrings.layout_defects(social_box).is_empty(),"Rebuilt friend details have collapsed labels.")
	for tab in ["INVITES","MESSAGES","COMMUNITY","FILTERS","FRIENDS"]:
		_press_named(game.get("fixed_page_bar"),"SocialTab"+tab)
		await process_frame
		await process_frame
		assert(str(game.get("social_tab")) == tab)
		assert((social_box.find_child("SocialWorkspace",true,false) != null) == (tab == "FRIENDS"))
		assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	game.call("_open_social_contact","npc_0000")
	await process_frame
	assert(game.get("social_tab") == "FRIENDS" and game.get("social_contact_id") == "npc_0000")
	# Test a real nonfriend chat without mutating the smoke career.
	var dm_original: Dictionary = game.get("career")
	var dm_original_party: Array = game.get("party_ids").duplicate()
	var dm_probe := dm_original.duplicate(true)
	game.set("career",dm_probe)
	game.call("_open_social_contact","npc_0030")
	await process_frame
	assert(game.get("social_tab")=="MESSAGES")
	var dm_input := social_box.find_child("SocialMessageInput",true,false) as LineEdit
	assert(dm_input!=null and dm_input.editable)
	for suggestion_index in range(3):
		var suggestion := social_box.find_child("SocialSuggestedMessage%d" % suggestion_index,true,false) as Button
		assert(suggestion!=null and not suggestion.disabled and not suggestion.text.is_empty())
	assert(social_box.find_child("SocialSuggestedMessage3",true,false)==null)
	dm_input.text = "го фейсит?"
	dm_input.text_changed.emit(dm_input.text)
	assert(not (social_box.find_child("SocialSendMessage",true,false) as Button).disabled)
	dm_input.text_submitted.emit(dm_input.text)
	await process_frame
	await process_frame
	var dm_thread: Array = dm_probe["faceit_social"]["dm_threads"]["npc_0030"]
	assert(not dm_thread.is_empty())
	var dm_outgoing := false
	for entry in dm_thread:
		if entry.get("source","")=="PLAYER" and entry.get("text","")=="го фейсит?":
			dm_outgoing = true
			break
	assert(dm_outgoing)
	var dm_result: String = str(dm_thread[0].get("action",{}).get("result",""))
	assert(("npc_0030" in game.get("party_ids")) == ("npc_0030" in dm_original_party or dm_result in ["PARTY INVITATION ACCEPTED","ALREADY IN PARTY"]))
	game.set("party_ids",dm_original_party)
	game.set("career",dm_original)
	game.call("_open_social_contact","npc_0000")
	await process_frame
	# Presence must agree on every surface, including a focused search and
	# pending invites. Restore the exact career after this isolated probe.
	var presence_original: Dictionary = game.get("career")
	var presence_probe := presence_original.duplicate(true)
	var presence_person: Dictionary = presence_probe["faceit_players"][0]
	presence_person["career_life"]["club"] = "UI_TEST_CLUB"
	var presence_day := int(presence_probe["day"])
	presence_probe["tournaments"] = {"next_start":presence_day+14,"edition":1,"events":[{"name":"UI TEST CUP","teams":["UI_TEST_CLUB"],"start":presence_day}],"archive":[]}
	game.set("career",presence_probe)
	game.call("_show_page","SOCIAL")
	await process_frame
	var presence_label := social_box.find_child("SocialPresence",true,false) as Label
	assert(presence_label!=null and presence_label.text.contains("UI TEST CUP"))
	var presence_button := social_box.find_child("SocialPartyAction",true,false) as Button
	assert(presence_button!=null and presence_button.disabled)
	game.call("_toggle_party",true,"npc_0000")
	assert(not "npc_0000" in game.get("party_ids"))
	game.set("career",presence_original)
	game.call("_show_page","SOCIAL")
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/friends-1920x1080.png") == OK)
	root.size = Vector2i(1280,720)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	social_box = game.get("page_container") as Control
	for tab in ["FRIENDS","INVITES","MESSAGES","COMMUNITY","FILTERS"]:
		_press_named(game.get("fixed_page_bar"),"SocialTab"+tab)
		await process_frame
		await process_frame
		assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	game.call("_set_social_tab","FRIENDS")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/friends-1280x720-ru.png") == OK)
	root.size = Vector2i(1920,1080)
	game.call("_set_ui_preferences","en",1.0,false,false)
	game.call("_show_page", "FACEIT")
	await process_frame
	await process_frame
	button = game.get("find_match_button") as Button
	var click_pos := button.get_global_rect().get_center()
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = click_pos
		click.global_position = click_pos
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.pressed = down
		root.push_input(click, true)
	await process_frame
	assert(bool(game.get("match_busy")), "Click on Find Match did not enter busy state.")
	game.call("_run_match") # Repeated input must not queue a second match.
	assert(game.get("pending_lobby").is_empty(), "Search must not finish immediately.")
	game.call("_cancel_search")
	assert(not bool(game.get("match_busy")), "Search cancellation must unlock queue.")
	game.call("_run_match")
	for attempt in range(40):
		if not game.get("pending_lobby").is_empty():
			break
		await create_timer(0.05).timeout
	assert(not game.get("pending_lobby").is_empty(), "A match should be found.")
	assert(int(game.get("career")["matches"]) == 0, "A match must not count before acceptance.")
	game.call("_decline_match")
	assert(not bool(game.get("match_busy")), "Decline must unlock queue.")
	game.call("_run_match")
	for attempt in range(80):
		if not bool(game.get("match_busy")):
			break
		await create_timer(0.05).timeout
	assert(not bool(game.get("match_busy")), "Acceptance timeout must unlock queue.")
	assert(str(game.get("match_status")).contains("expired"))
	assert(game.get("pending_lobby").is_empty())
	assert(int(game.get("career")["matches"]) == 0)
	# Prehistory may spread starter ratings outside the party gap. Keep this
	# UI fixture compatible; normal game rules and saves are unchanged.
	var party_career: Dictionary = game.get("career")
	for person in party_career["faceit_players"]:
		if str(person["id"]) in ["npc_0000","npc_0001","npc_0002","npc_0003"]:
			person["elo"] = int(party_career["elo"])
	game.call("_toggle_party", true, "npc_0000")
	game.call("_toggle_party", true, "npc_0001")
	game.call("_toggle_party", true, "npc_0002")
	game.call("_toggle_party", true, "npc_0003")
	game.call("_toggle_party", true, "npc_0000")
	assert(game.get("party_ids").size() == 4, "Full compatible party must be supported: "+str(game.get("social_notice")))
	game.call("_run_match")
	for attempt in range(40):
		if not game.get("pending_lobby").is_empty():
			break
		await create_timer(0.05).timeout
	assert(not game.get("pending_lobby").is_empty(), "Party queue must find a match.")
	game.call("_accept_match")
	game.call("_accept_match")
	assert(bool(game.get("role_selecting")), "Role negotiation must precede warmup.")
	game.call("_choose_match_role","AWP")
	game.call("_set_insist",true)
	assert(game.get("role_preview")["roles"]["you"]=="AWP")
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/role-negotiation-1920x1080.png") == OK)
	var before_match_save := FileAccess.get_sha256(test_path) if FileAccess.file_exists(test_path) else ""
	var before_match_due := int(game.get("next_autosave_ms"))
	game.call("_confirm_roles")
	game.call("_confirm_roles")
	assert(int(game.get("room_round")) == 0, "Warmup must precede round one.")
	assert(game.get("room_result")["rounds"].is_empty(), "Live match must not be pre-simulated.")
	toolbar = game.find_child("GlobalTimeControls",true,false) as Control
	play = toolbar.find_child("GlobalTimeToggle",true,false) as Button
	fast = toolbar.find_child("GlobalTimeSpeed8",true,false) as Button
	assert(toolbar.is_visible_in_tree() and not play.disabled and not fast.disabled)
	play.pressed.emit()
	assert(bool(game.get("room_paused")))
	fast.pressed.emit()
	assert(float(game.get("room_speed")) == 8.0 and fast.button_pressed)
	assert((toolbar.find_child("GlobalNextMorning",true,false) as Button).disabled)
	await create_timer(0.35).timeout
	assert(int(game.get("room_round")) == 0, "Paused match must not advance.")
	game.set("room_speed", 2.0)
	game.set("room_tactic", "FAST")
	game.set("room_buy", "SAVE")
	play.pressed.emit()
	assert(not bool(game.get("room_paused")))
	for attempt in range(30):
		if int(game.get("room_round")) > 0:
			break
		await create_timer(0.05).timeout
	assert(int(game.get("room_round")) > 0, "Resumed match must advance.")
	assert(game.get("room_result")["rounds"][0]["buy_mode"] == "SAVE")
	assert(game.get("room_result")["rounds"][0]["tactic"] == "FAST")
	assert(game.get("room_cells").size() == 10, "All players must have live scoreboard rows.")
	assert((game.get("page_container") as Control).find_child("FaceitRoomOverview",true,false)!=null)
	assert((game.get("page_container") as Control).find_child("FaceitTeam0",true,false)!=null)
	assert((game.get("page_container") as Control).find_child("FaceitTeam1",true,false)!=null)
	assert((game.get("page_container") as Control).find_child("FaceitLiveBoard",true,false)!=null)
	assert(game.get("faceit_workspace"))
	assert((game.get("room_timeline") as GridContainer).get_child_count() >= 24)
	assert(int(game.get("room_timeline_round")) == int(game.get("room_round")))
	assert(game.get("room_cells")[0][0] is Button, "Player identity must use avatar profile button.")
	assert((game.get("room_economy_label") as Label).text.contains("TEAM BANK"), "Next-round economy must be visible.")
	assert((game.get("room_journal") as TextEdit).text.contains("R01"))
	game.set("room_buy", "AUTO")
	game.set("room_tactic", "BALANCED")
	game.set("room_speed", 1.0)
	await process_frame
	await process_frame
	var room_scroll := game.get("page_scroll") as ScrollContainer
	assert(not room_scroll.get_h_scroll_bar().visible, "Match room horizontal overflow.")
	assert(UIStrings.layout_defects(game.get("page_container")).is_empty(),"Match room text geometry.")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/faceit-live-1920x1080.png") == OK)
	for i in range(200):
		if not bool(game.get("match_busy")):
			break
		await create_timer(0.2).timeout
	await process_frame
	var career: Dictionary = game.get("career")
	var last_match: Dictionary = career["last_match"]
	assert(not bool(game.get("match_busy")), "Search did not finish.")
	assert(int(career["matches"]) == 1, "Match should be counted exactly once.")
	assert(int(career["day"]) == 1, "A single FACEIT match must not consume a full day.")
	assert(int(career["calendar"]["minute"]) >= 480 + 10 + 2 * last_match["rounds"].size())
	assert(int(career["calendar"]["energy"]) == 80)
	assert(float(career["condition"]["fatigue"]) > 0.0)
	assert(int(career["condition"]["steps"]) == 1)
	var settled_elo := int(career["elo"])
	assert(settled_elo == 650 + int(last_match["elo_delta"]))
	game.call("_finish_match", last_match)
	assert(int(career["matches"]) == 1 and int(career["elo"]) == settled_elo, "Repeated completion must not award Elo twice.")
	assert(last_match["map"] in ["MIRAGE", "INFERNO", "ANCIENT", "NUKE", "ANUBIS"], "Voted map was not used.")
	assert(last_match["lobby"]["map_votes"].values().reduce(func(a, b): return a+b, 0) == 10)
	assert(int(last_match["lobby"]["warmup_policy"])==RoundModel.WARMUP_POLICY)
	assert(maxi(int(last_match["our_score"]), int(last_match["enemy_score"])) >= 13)
	assert(game.get("room_open"), "Completed match room must remain visible.")
	assert(last_match["lobby"]["ours"].size() == 5 and last_match["lobby"]["theirs"].size() == 5)
	var report_target := str(last_match["lobby"]["theirs"][0]["id"])
	assert(game.get("page_container").find_child("MatchFriend_"+report_target,true,false)!=null)
	_check_match_friend_action(game,career)
	assert(game.get("room_open") and game.get("active_page")=="FACEIT")
	_press_named(game.get("page_container"),"FaceitReport_"+report_target)
	_assert_page_theme(game,"PROFILE")
	assert(game.get("profile_tab")=="SOCIAL" and game.get("profile_id")==report_target)
	assert(game.get("page_container").find_child("FaceitReportReason",true,false)!=null,"Report action did not open the report form.")
	_press_named(game.get("fixed_page_bar"),"ProfileBack")
	_assert_page_theme(game,"FACEIT")
	assert(game.get("room_open"),"Returning from report form lost the matchroom")
	assert(last_match["lobby"]["ours"][1]["id"] == "npc_0000" and last_match["lobby"]["ours"][2]["id"] == "npc_0001")
	var staff_directory:=preload("res://scripts/club_staff.gd")
	var employees:=staff_directory.COACHES.size()*2-staff_directory.COACH_CLUBS.size()
	assert(career["faceit_players"].size() == World.POPULATION+employees)
	assert(World.roster_complete(career["faceit_players"],career))
	for club_tag in staff_directory.COACHES:
		for employee in staff_directory.slots(club_tag):
			assert(not World.profile(career,employee.id).is_empty())
	assert(career["faceit_history"].size() == 1)
	assert(await saves.call("flush_queued_saves"))
	var after_match_save := FileAccess.get_sha256(test_path) if FileAccess.file_exists(test_path) else ""
	assert(after_match_save==before_match_save and int(game.get("next_autosave_ms"))==before_match_due,
		"FACEIT result must not write or move the autosave deadline")
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		var screenshot := root.get_texture().get_image()
		assert(screenshot.get_width() == 1920 and screenshot.get_height() == 1080, "Unexpected screenshot resolution.")
		assert(screenshot.save_png("res://test-output/faceit-1920x1080.png") == OK)
	game.call("_close_room")
	await process_frame
	assert(not (game.get("find_match_button") as Button).disabled)
	assert(int(career["stats_totals"]["matches"]) == 1)
	assert(career["match_archive"].size() == 1)
	assert(last_match["scoreboard"].size() == 10)
	assert(last_match["scoreboard"][0]["role"] == "AWP")
	assert(int(career["role_matches"]["AWP"]) == 1)
	game.call("_open_previous_room")
	game.call("_toggle_match_details")
	assert(bool(game.get("room_details_open")))
	game.set("scoreboard_sort", "ADR")
	game.set("scoreboard_ascending", true)
	game.call("_show_page", "FACEIT")
	await process_frame
	await process_frame
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	game.call("_close_room")
	game.set("ladder_filter", "T1")
	game.set("ladder_sort", "ADR")
	game.call("_show_page", "LADDER")
	await process_frame
	await process_frame
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	game.set("ladder_filter", "ALL")
	game.set("ladder_sort", "RATING")
	game.call("_show_page", "LADDER")
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/leaderboard-1920x1080.png") == OK)
	game.call("_show_page", "STATS")
	await process_frame
	await process_frame
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/statistics-1920x1080.png") == OK)
	var live = game.get("live_world")
	# Explicit simulated evening fixture, never created by the view itself.
	career["calendar"]["minute"] = 19*60
	live.ensure(career,int(career["day"]),19)
	var old_serial := int(live.state(career)["serial"])
	game.call("_open_live_list")
	await process_frame
	await process_frame
	var live_games: Array = live.top_games(career)
	assert(int(live.state(career)["serial"])==old_serial)
	assert(game.get("page_container").find_child("LiveFilters",true,false)!=null)
	assert(not live_games.is_empty() and live_games.size()<=8)
	var watched: Dictionary = live_games[0]
	_press_named(game.get("page_container"),"FaceitWatch_"+str(watched["id"]))
	assert(game.get("live_watch")==str(watched["id"]))
	_assert_page_theme(game,"LIVE")
	game.set("clock_running", false)
	_check_match_friend_action(game,career)
	assert(game.get("active_page")=="LIVE" and game.get("live_watch")==str(watched["id"]))
	game.call("_set_social_tab","INVITES")
	await process_frame
	await process_frame
	assert(game.get("page_container").find_child("SocialInvites",true,false) != null)
	game.call("_set_social_tab","INCOMING")
	await process_frame
	assert(game.get("page_container").find_child("SocialIncomingRequests",true,false)!=null)
	game.call("_set_social_tab","OUTGOING")
	await process_frame
	assert(game.get("page_container").find_child("SocialOutgoingRequests",true,false)!=null)
	game.call("_watch_live",str(watched["id"]))
	game.set("clock_running",false)
	game.call("_advance_clock", 3)
	await process_frame
	await process_frame
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/live-spectator-1920x1080.png") == OK)
	_career_navigation(game, "TRAINING")
	await process_frame
	await process_frame
	var old_aim := float(career["development"]["attributes"]["aim"])
	var old_utility := float(career["development"]["attributes"]["utility"])
	var old_day := int(career["day"])
	var old_minute := int(career["calendar"]["minute"])
	var old_energy := int(career["calendar"]["energy"])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/attributes-before-training-1920x1080.png") == OK)
	_press_named(game.get("page_container"),"TrainingStart_AIM")
	assert(bool(game.get("activity_busy")))
	game.call("_train", "UTILITY") # Concurrent action must be rejected.
	game.call("_run_match")
	assert(not bool(game.get("match_busy")))
	for attempt in range(120):
		if not bool(game.get("activity_busy")):
			break
		await process_frame
	assert(not bool(game.get("activity_busy")), "Training must complete.")
	await process_frame
	await process_frame
	assert(float(career["development"]["attributes"]["aim"]) > old_aim)
	assert(float(career["development"]["attributes"]["utility"]) == old_utility)
	assert(int(career["day"]) == old_day and int(career["elo"]) == settled_elo)
	assert(int(career["calendar"]["minute"]) == old_minute + 90)
	assert(int(career["calendar"]["energy"]) == old_energy - 28)
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/attributes-after-training-1920x1080.png") == OK)
	_career_navigation(game, "CALENDAR")
	await process_frame
	await process_frame
	var calendar_body := game.get("page_container") as Control
	var selected_day := int(career["day"])
	var selected_minute := int(career["calendar"]["minute"])
	game.set("clock_running",true)
	game.call("_show_page","TRAINING")
	_career_navigation(game,"CALENDAR")
	assert(not game.get("clock_running"),"Opening calendar must pause running time")
	assert(calendar_body.find_child("CalendarCoachTariffs",true,false)!=null)
	for key in ["PlannerSaveDate","PlannerSaveWeek","PlannerPreset7","CalendarStartSimulation"]:
		assert(calendar_body.find_child(key,true,false)==null)
	var locked_plan: Dictionary=career["career_planner"].duplicate(true)
	var locked_days := int(game.get("planner_days"))
	game.call("_set_planner_days",7)
	game.call("_save_planner_plan",selected_day,{"matches":4},true)
	game.call("_remember_planner_draft",selected_day,{"matches":4})
	game.call("_clear_planner_day",selected_day)
	assert(int(game.get("planner_days"))==locked_days)
	assert(game.get("planner_drafts").is_empty() and career["career_planner"]==locked_plan)
	game.set("planner_days",7)
	game.call("_simulate_calendar_days")
	assert(not game.get("planner_running") and not game.get("activity_busy"))
	var coach_wallet := Planner.Contract.state(career)
	var coach_balance := int(coach_wallet["balance"])
	_press_named(calendar_body,"CalendarCoachTariffs")
	assert(game.get("active_page")=="CYBERSHOKE" and game.get("dm_tab")=="COACH")
	assert(calendar_body.find_child("DMCoachBuy",true,false)!=null)
	assert(int(coach_wallet["balance"])==coach_balance and not Planner.has_coach(career))
	coach_wallet["dm_coach_until"]=Planner.DM.stamp(career)+Planner.Coach.TERM
	_career_navigation(game,"CALENDAR")
	game.call("_set_planner_days",0)
	var blocked_start := calendar_body.find_child("CalendarStartSimulation",true,false) as Button
	assert(blocked_start.disabled and blocked_start.tooltip_text.contains("\n"))
	game.call("_simulate_calendar_days")
	assert(not game.get("planner_running"),"No duration must not start a simulation")
	game.call("_select_page_section","WEEK")
	var dates: Script = load("res://scripts/career_dates.gd")
	var month_bounds: Vector2i = dates.month_bounds(int(career["day"]))
	var month_grid := calendar_body.find_child("CalendarMonthGrid",true,false) as GridContainer
	assert(is_instance_valid(month_grid))
	assert(is_instance_valid(month_grid.find_child("CalendarMonthDay%d"%month_bounds.y,true,false)))
	assert(not is_instance_valid(month_grid.find_child("CalendarMonthDay%d"%(month_bounds.y+1),true,false)))
	var old_planner_day := int(game.get("planner_day"))
	_press_named(calendar_body,"CalendarMonthDay%d"%month_bounds.y)
	assert(game.get("section_preferences")["CALENDAR"]=="WEEK")
	assert(int(game.get("planner_day"))==old_planner_day,"Preview must not open the editor")
	_press_named(calendar_body,"CalendarEditSelected")
	assert(int(game.get("planner_day"))==month_bounds.y)
	assert(game.get("section_preferences")["CALENDAR"]=="PLAN")
	game.call("_select_page_section","WEEK")
	_press_named(calendar_body,"CalendarMonthToday")
	_press_named(calendar_body,"PlannerNextDay")
	assert(int(game.get("planner_day"))==int(career["day"])+1)
	_press_named(calendar_body,"PlannerToday")
	assert(int(game.get("planner_day"))==int(career["day"]))
	_press_named(calendar_body,"PlannerPreset7")
	assert(int(game.get("planner_days"))==7)
	game.call("_process",100.0)
	assert(int(career["day"])==selected_day and int(career["calendar"]["minute"])==selected_minute)
	assert(not game.get("planner_running") and not game.get("activity_busy"))
	var available_start := calendar_body.find_child("CalendarStartSimulation",true,false) as Button
	assert(not available_start.disabled and available_start.tooltip_text==available_start.text)
	_press_named(calendar_body,"PlannerPreset1")
	var plan_count := calendar_body.find_child("PlannerMatchCount",true,false) as SpinBox
	assert(is_instance_valid(plan_count))
	var initial_matches := int(plan_count.value)
	plan_count.value = 0 if initial_matches>0 else 1
	assert(not game.get("planner_drafts").is_empty())
	var changed_matches := int(plan_count.value)
	var original_day := int(game.get("planner_day"))
	var planner_snapshot: Dictionary = career["career_planner"].duplicate(true)
	var drafts_snapshot: Dictionary = game.get("planner_drafts").duplicate(true)
	var invalid_days := [int(career["day"])-1,month_bounds.y+1]
	for invalid_day in invalid_days:
		game.call("_remember_planner_draft",invalid_day,{"matches":4})
		game.call("_save_planner_plan",invalid_day,{"matches":4},true)
		game.call("_clear_planner_day",invalid_day)
	assert(career["career_planner"]==planner_snapshot and game.get("planner_drafts")==drafts_snapshot,"Stale date callback changed plans")
	game.set("planner_running",true)
	game.call("_save_planner_plan",original_day,{"matches":4},true)
	game.call("_clear_planner_day",original_day)
	game.call("_remember_planner_draft",original_day,{"matches":4})
	assert(career["career_planner"]==planner_snapshot and game.get("planner_drafts")==drafts_snapshot,"Planner lock failed")
	game.set("planner_running",false)
	game.call("_select_page_section","WEEK")
	_press_named(calendar_body,"CalendarMonthDay%d"%original_day)
	var preview := calendar_body.find_child("CalendarPreviewMatches",true,false) as Label
	assert(is_instance_valid(preview) and int(preview.text)==changed_matches,"Month preview did not update from unsaved draft")
	assert(int(game.get("planner_day"))==original_day)
	game.call("_select_page_section","PLAN")
	assert(is_instance_valid(plan_count),"Calendar refresh destroyed live plan editor")
	plan_count.value = initial_matches
	assert(game.get("planner_drafts").is_empty(),"Reverting schedule must clear its draft")
	game.call("_select_page_section","WEEK")
	_press_named(calendar_body,"CalendarMonthDay%d"%original_day)
	preview=calendar_body.find_child("CalendarPreviewMatches",true,false) as Label
	assert(is_instance_valid(preview) and int(preview.text)==initial_matches,"Reverted plan still appears in month preview")
	game.call("_select_page_section","PLAN")
	assert(career["career_planner"]==planner_snapshot,"Preview mutated stored plan")
	_press_named(calendar_body,"CalendarStartSimulation")
	assert(game.get("planner_running"))
	_press_named(calendar_body,"CalendarStopSimulation")
	await process_frame
	await process_frame
	assert(not game.get("planner_running") and not game.get("clock_running"))
	assert(int(career["day"])==selected_day and int(career["calendar"]["minute"])==selected_minute,"Cancel before first activity must not advance")
	assert(int(game.get("planner_days"))==0)
	game.set("activity_busy",true)
	game.set("planner_running",true)
	game.call("_show_page","CALENDAR")
	for key in ["CalendarOpenTraining","CalendarOpenFaceit","CalendarMonthToday","PlannerNextDay","CalendarStartSimulation"]:
		assert((calendar_body.find_child(key,true,false) as Button).disabled,"Calendar action active while simulating: "+key)
	assert((game.get("nav_buttons")["FACEIT"] as Button).disabled)
	(game.get("nav_buttons")["FACEIT"] as Button).pressed.emit()
	assert(game.get("active_page")=="CALENDAR")
	game.set("planner_running",false)
	game.set("activity_busy",false)
	game.call("_show_page","CALENDAR")
	_press_named(calendar_body,"CalendarOpenTraining")
	_assert_page_theme(game,"TRAINING")
	_career_navigation(game,"CALENDAR")
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/calendar-1920x1080.png") == OK)
	assert(await game.call("prepare_close"),"Normal exit did not save the career.")
	var persisted: Dictionary = saves.call("_read",test_path)
	assert(int(persisted["matches"])==1 and int(persisted["elo"])==int(career["elo"]))
	assert(is_equal_approx(float(persisted["development"]["attributes"]["aim"]), float(career["development"]["attributes"]["aim"])))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(str(game.get("preferences_path"))))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	print("PASS: navigation, responsive page widths, search, duplicate guard, selected map, result and save.")
	quit()


func _press_named(parent: Node, name: String) -> void:
	var button := parent.find_child(name,true,false) as Button
	assert(is_instance_valid(button),"Missing action: "+name)
	assert(not button.disabled,"Unexpectedly disabled action: "+name)
	assert(not button.get_signal_connection_list("pressed").is_empty(),"No pressed callback: "+name)
	button.pressed.emit()

func _assert_connected_buttons(parent: Node) -> void:
	for node in parent.find_children("*","Button",true,false):
		var button := node as Button
		if button.disabled or not button.is_visible_in_tree() or button is OptionButton or button is MenuButton:
			continue
		var connections := button.get_signal_connection_list("pressed")+button.get_signal_connection_list("toggled")
		assert(not connections.is_empty(),"Enabled button has no action: "+button.text)
		for connection in connections:
			var action: Callable = connection["callable"]
			assert(action.is_valid(),"Invalid button callback: "+button.text)

func _career_navigation(game: Control, page: String) -> void:
	if game.get("faceit_workspace"):
		_press_named(game.get("faceit_sidebar"),"ExitFaceit")
	if game.get("active_page")=="AIM":
		_press_named(game.get("page_container"),"AimBrowserClose")
	var nav: Dictionary = game.get("nav_buttons")
	if nav.has(page) and nav[page].is_visible_in_tree():
		var button: Button = nav[page]
		assert(not button.disabled,"Unavailable career navigation: "+page)
		button.pressed.emit()
	else:
		# Legacy native routes are still covered by this layout audit.
		# The browser integration test covers actual global tab navigation.
		game.call("_open_career_page",page)
	assert(game.get("active_page")==page,"Career navigation failed: "+page)
	assert(bool(game.get("faceit_workspace")) == (page=="FACEIT"),"Career navigation inherited FACEIT: "+page)

func _assert_page_theme(game: Control, page: String) -> void:
	var body := game.get("page_container") as Control
	var sidebar := game.get("career_sidebar") as Control
	var top := game.get("career_top") as Control
	var faceit_sidebar := game.get("faceit_sidebar") as Control
	var faceit_top := game.get("faceit_top") as Control
	assert(str(game.get("active_page")) == page,"Wrong destination: "+page)
	var in_faceit: bool = game.get("faceit_workspace")
	var morning := game.find_child("GlobalNextMorning",true,false) as Button
	if is_instance_valid(morning) and morning.is_visible_in_tree():
		assert(morning.get_combined_minimum_size().x>=100.0,"Next morning button collapsed")
		var toggle := game.find_child("GlobalTimeToggle",true,false) as Button
		assert(toggle.text_overrun_behavior==TextServer.OVERRUN_NO_TRIMMING and not toggle.clip_text,"Time toggle label clipped")
	if in_faceit:
		var elo_label := faceit_top.find_child("FaceitTopElo",true,false) as Label
		if is_instance_valid(elo_label):
			assert(elo_label.get_combined_minimum_size().x>=76.0 and elo_label.autowrap_mode==TextServer.AUTOWRAP_OFF,"Elo header collapsed")
	assert(not in_faceit or page in ["FACEIT","PROFILE","LADDER","STATS","SOCIAL","LIVE","FACEIT_SEASON"],"Invalid FACEIT route: "+page)
	assert(sidebar.visible == (not in_faceit) and top.visible == (not in_faceit),"Career shell hidden: "+page)
	assert(faceit_sidebar.visible == in_faceit and faceit_top.visible == in_faceit,"FACEIT shell leaked: "+page)
	if page!="AIM":
		var should_have_sidebar := in_faceit or page not in ["SOCIAL","MARKET","MENU"]
		assert((game.get("shell_sidebar") as Control).visible==should_have_sidebar,"Unexpected site sidebar: "+page)
		assert((game.get("shell_topbar") as Control).visible,"AIM topbar leaked: "+page)
	if in_faceit:
		assert(body.theme == FaceitSkin.platform_theme() and game.theme == FaceitSkin.platform_theme(),"FACEIT skin changed")
	elif page=="AIM":
		assert(body.theme == AimSkin.platform_theme(),"AIM website theme missing")
		assert(body.find_child("AimHubWebsite",true,false)!=null)
		assert(not (game.get("shell_sidebar") as Control).visible and not (game.get("shell_topbar") as Control).visible,"AIM must hide the game shell")
	else:
		assert(body.theme == NeonSkin.page_theme() and game.theme == NeonSkin.page_theme(),"Missing NEON skin: "+page)
		assert(sidebar.theme == NeonSkin.page_theme() and top.theme == NeonSkin.page_theme(),"NEON chrome mismatch: "+page)
		assert(body.find_child("FaceitProfileBanner",true,false)==null,"FACEIT profile banner leaked")


func _check_match_friend_action(game: Control, career: Dictionary) -> void:
	var page := game.get("page_container") as Control
	var selected: Button
	var target := ""
	for node in page.find_children("MatchFriend_*","Button",true,false):
		var candidate := node as Button
		var id := str(candidate.get_meta("match_friend_id",""))
		var state: Dictionary = career.get("faceit_social",{})
		if not candidate.disabled and not id.is_empty() and not id in state.get("friends",[]) and state.get("friend_requests",{}).get(id,{}).get("status","") not in ["PENDING","INCOMING"]:
			selected = candidate
			target = id
			break
	assert(is_instance_valid(selected), "No available match friend request button")
	selected.pressed.emit()
	assert(career["faceit_social"]["friend_requests"][target]["status"]=="PENDING")
	assert(target not in career["faceit_social"]["friends"], "A request is not automatic friendship")
	assert(selected.text.contains("cancel") or selected.text.contains("отменить"))
	var notice := page.find_child("MatchFriendNotice",true,false) as Label
	assert(is_instance_valid(notice) and notice.visible and not notice.text.is_empty())
	selected.pressed.emit()
	assert(career["faceit_social"]["friend_requests"][target]["status"]=="CANCELLED")
