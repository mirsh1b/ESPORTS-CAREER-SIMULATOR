extends SceneTree
const Stats = preload("res://scripts/pro_stats.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const UIStrings = preload("res://scripts/interface_ui.gd")
const Series = preload("res://scripts/hltv_statistics/series_index.gd")
const Evidence = preload("res://scripts/identity_pro_dossier.gd")
var game: Control
var body: Control
var portal: Control

func _initialize() -> void:
	call_deferred("_run")

func press(id: String) -> void:
	var button := portal.find_child(id,true,false) as Button
	assert(is_instance_valid(button) and not button.disabled and button.is_visible_in_tree(),"Unavailable "+id)
	button.pressed.emit()
	await process_frame
	await process_frame

func select_filter(id: String,index: int) -> void:
	var option := portal.find_child("ProStatsFilter_"+id,true,false) as OptionButton
	assert(is_instance_valid(option) and option.is_visible_in_tree(),"Missing filter "+id)
	option.select(index)
	option.item_selected.emit(index)
	await process_frame
	await process_frame

func screenshot(name: String) -> void:
	if DisplayServer.get_name()=="headless": return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://test-output/"+name+".png")==OK)

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://hltv_test_%d" % Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var file := FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"HLTVProbe","elo":1550,"day":100}))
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
	root.size=Vector2i(1280,720)
	# Complete required onboarding before testing actual clickable controls.
	await process_frame
	await process_frame
	var role_window: Window = game.get("role_choice_window")
	if is_instance_valid(role_window):
		var confirm := role_window.find_child("PlayerRoleConfirm",true,false) as Button
		assert(is_instance_valid(confirm) and not confirm.disabled)
		confirm.pressed.emit()
		await process_frame
		await process_frame
	assert(not is_instance_valid(game.get("role_choice_window")))
	var c: Dictionary=game.get("career")
	var maps: Array=[]
	for i in range(45):
		var rows: Array=[]
		for j in range(10):
			rows.append(["hltv_%d"%j,"SameNick" if j in [0,5] else "Player %d"%j,0 if j<5 else 1,16+j,12,5,1400,7,15,0.8+float(i)/100.0,"RIFLER"])
		maps.push_front({"id":i+1,"day":i+1,"a":"POL" if i<25 else "NAVI","b":"NAVI" if i<25 else "POL","tier":"T1","event":"HLTV TEST","map":"MIRAGE" if i%2==0 else "NUKE","score_a":13 if i%2==0 else 9,"score_b":9 if i%2==0 else 13,"rounds":22,"rows":rows})
	c["pro_stats"]={"maps":maps,"serial":45,"discarded":0}
	var played := Stats.player_maps(maps,"hltv_0")
	assert(played.size()==45 and int(played[0]["match"]["id"])==45)
	assert(Stats.player_summary(played)["maps"]==45)
	assert(Stats.history(played,100,0,"MIRAGE","win","date").size()==23)
	assert(Stats.history(played,100,30,"","","date").is_empty())
	game.call("_show_page","PRO_STATS")
	await process_frame
	await process_frame
	portal=game.get("page_container").find_child("ProStatisticsPortal",true,false)
	body=portal.find_child("ProStatisticsResults",true,false)
	assert(portal!=null and body!=null)
	await select_filter("team",1)
	await press("HLTVPlayer_hltv_0")
	assert(body.get_meta("hltv_profile_maps")==45,"Global team filter must not hide career history")
	await screenshot("hltv-player-1280")
	await press("HLTVNext")
	assert(body.get_meta("hltv_page")==1)
	await press("HLTVMatch_25")
	assert(body.get_meta("pro_stats_view")=="match")
	await screenshot("hltv-match-1280")
	await press("HLTVPlayer_hltv_5")
	assert(body.get_meta("hltv_player")=="hltv_5" and body.get_meta("hltv_profile_maps")==45)
	await press("HLTVBack")
	assert(body.get_meta("pro_stats_view")=="match")
	await press("HLTVBack")
	assert(body.get_meta("pro_stats_view")=="player" and body.get_meta("hltv_page")==1)
	await select_filter("history_outcome",1)
	assert(body.find_child("HLTVHistory",true,false).get_meta("match_count")==23)
	await select_filter("history_order",1)
	assert(body.get_meta("hltv_page")==0)
	await press("HLTVBack")
	assert(body.get_meta("pro_stats_view")=="players")
	assert((portal.find_child("ProStatsFilter_team",true,false) as OptionButton).selected==1)
	await press("ProStatsTab_teams")
	await press("HLTVGroup_team_0")
	assert(body.get_meta("pro_stats_view")=="group")
	await press("HLTVBack")
	await press("ProStatsTab_events")
	await press("HLTVGroup_event_0")
	assert(body.get_meta("pro_stats_view")=="group")
	await press("ProStatsTab_roster")
	var roster := Stats.roster(c)
	assert(not roster.is_empty())
	var first: Dictionary=roster[0]
	await press("HLTVPlayer_"+str(first["id"]))
	assert(body.get_meta("hltv_profile_maps")==0)
	assert(body.find_child("HLTVProfileName",true,false)!=null)
	await press("HLTVBack")
	await process_frame
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	await screenshot("hltv-rosters-1280")
	# Character navigation uses stable IDs and never mixes FACEIT with official maps.
	assert(Accounts.has_account(c))
	Accounts.state(c)["signed_in"] = true
	var npc_id := ""
	for candidate in c.get("faceit_players",[]):
		if not bool(candidate.get("faceit_no_account",false)):
			npc_id = str(candidate["id"])
			break
	assert(not npc_id.is_empty())
	game.call("_open_profile","you")
	await process_frame
	await process_frame
	var page: Control = game.get("page_container")
	var empty_metrics := page.find_child("CharacterProMetrics",true,false)
	assert(is_instance_valid(empty_metrics) and empty_metrics.get_meta("pro_maps")==0)
	# Opposite sides of two official maps, two different clubs; test fixture only.
	var sample_a: Dictionary = maps[0].duplicate(true)
	var sample_b: Dictionary = maps[1].duplicate(true)
	sample_a["a"]="POL"
	sample_a["b"]="NAVI"
	sample_b["a"]="POL"
	sample_b["b"]="NAVI"
	sample_a["rows"][0][Stats.ID]="you"
	sample_a["rows"][5][Stats.ID]=npc_id
	sample_b["rows"][0][Stats.ID]=npc_id
	sample_b["rows"][5][Stats.ID]="you"
	c["pro_stats"]={"maps":[sample_a,sample_b],"serial":45,"discarded":0}
	game.call("_show_page","PROFILE")
	await process_frame
	await process_frame
	var team_filter := page.find_child("CharacterProTeamFilter",true,false) as OptionButton
	var pro_metrics := page.find_child("CharacterProMetrics",true,false)
	assert(is_instance_valid(team_filter) and team_filter.item_count==3)
	assert(pro_metrics.get_meta("pro_maps")==2)
	for index in range(1,team_filter.item_count):
		team_filter.select(index)
		team_filter.item_selected.emit(index)
		assert(pro_metrics.get_meta("pro_maps")==1)
	team_filter.select(0)
	team_filter.item_selected.emit(0)
	assert(pro_metrics.get_meta("pro_maps")==2)
	await screenshot("hltv-character-pro-1280")
	game.call("_open_profile",npc_id)
	await process_frame
	await process_frame
	var open_faceit := page.find_child("CharacterOpenFaceit",true,false) as Button
	assert(is_instance_valid(open_faceit) and not open_faceit.disabled)
	var day_before := int(c["day"])
	open_faceit.pressed.emit()
	await process_frame
	await process_frame
	assert(game.get("faceit_workspace") and game.get("profile_tab")=="FACEIT" and game.get("profile_id")==npc_id)
	assert(is_instance_valid(page.find_child("FaceitProfileBanner",true,false)))
	assert(page.find_child("CharacterProStats",true,false)==null and int(c["day"])==day_before)
	await screenshot("hltv-character-faceit-1280")
	game.call("_back_from_profile")
	assert(game.get("active_page")=="LADDER")
	game.get("browser_shell").call("open_site","home")
	await process_frame
	assert(not game.get("faceit_workspace") and game.get("profile_id")==npc_id)
	game.call("_open_profile","you")
	await process_frame
	open_faceit=page.find_child("CharacterOpenFaceit",true,false) as Button
	assert(is_instance_valid(open_faceit))
	open_faceit.pressed.emit()
	assert(game.get("faceit_workspace") and game.get("profile_id")=="you" and game.get("profile_tab")=="FACEIT")
	print("PASS: character profile FACEIT deep link and separate official team statistics")
	await _bo3_report(c)
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot",1))
	print("PASS: HLTV actual career scene, cross-team player navigation, full history, paging, filters, back stack and empty roster profile")
	quit()


func _archive_map(serial:int,day:int,a:String,b:String,map:String,score_a:int,score_b:int,final_map:int=-1)->Dictionary:
	var roster:Array=[]
	for side in range(2):
		var tag:=a if side==0 else b
		for i in range(5):
			var id:=tag.to_lower()+"_receipt_"+str(i)
			var ours:=tag=="NAVI" and final_map>=0
			var k:int=[8,38,12][final_map] if ours else 11
			var d:int=[14,20,16][final_map] if ours else 12
			var assists:int=[4,8,7][final_map] if ours else 5
			var damage:int=[1400,9200,2400][final_map] if ours else 1300
			var hs:int=[4,19,6][final_map] if ours else 5
			var kast:int=[12,30,14][final_map] if ours else 10
			roster.append([id,"Archive "+str(i),side,k,d,assists,damage,hs,kast,1.05,"RIFLER",2,3,4,0,1])
	return {"id":serial,"day":day,"ended_at":(day-1)*1440+19*60+20*maxi(0,final_map),"a":a,"b":b,
		"tier":"T1","event":"Premier Cup","map":map,"score_a":score_a,"score_b":score_b,"rounds":score_a+score_b,"rows":roster}

func _edition_fixture(start:int,edition:int,base_id:int,append_to:Array)->Dictionary:
	var group:=[["NAVI","Spirit","NUKE",16,7],["Spirit","MOUZ","ANUBIS",16,7],["NAVI","MOUZ","ANCIENT",16,8]]
	var fixtures:Array=[]
	for i in range(group.size()):
		var pair:Array=group[i]
		var day:=start+i
		append_to.append(_archive_map(base_id+i,day,pair[0],pair[1],pair[2],pair[3],pair[4]))
		fixtures.append({"day":day,"a":pair[0],"b":pair[1],"a_maps":1,"b_maps":0,"winner":pair[0],"final":false,
			"maps":[{"map":pair[2],"a":pair[3],"b":pair[4]}]})
	var final_day:=start+3
	append_to.append(_archive_map(base_id+3,final_day,"NAVI","Spirit","MIRAGE",6,16,0))
	append_to.append(_archive_map(base_id+4,final_day,"NAVI","Spirit","INFERNO",25,21,1))
	# Record with reversed sides while keeping the final's NAVI–Spirit order.
	append_to.append(_archive_map(base_id+5,final_day,"Spirit","NAVI","ANCIENT",16,8,2))
	fixtures.append({"day":final_day,"a":"NAVI","b":"Spirit","a_maps":1,"b_maps":2,"winner":"Spirit","final":true,
		"maps":[{"map":"MIRAGE","a":6,"b":16},{"map":"INFERNO","a":25,"b":21},{"map":"ANCIENT","a":8,"b":16}]})
	return {"name":"Premier Cup","tier":"T1","edition":edition,"start":start,"teams":["NAVI","Spirit","MOUZ"],"finished":true,
		"champion":"Spirit","finalists":["NAVI","Spirit"],"matches":fixtures,
		"table":{"NAVI":{"wins":2,"losses":0,"round_diff":17},"Spirit":{"wins":1,"losses":1,"round_diff":0},
			"MOUZ":{"wins":0,"losses":2,"round_diff":-17}}}

func _stats_portal()->void:
	portal=game.get("page_container").find_child("ProStatisticsPortal",true,false)
	assert(portal!=null)
	body=portal.find_child("ProStatisticsResults",true,false)
	assert(body!=null)

func _bo3_report(c:Dictionary)->void:
	game.set("clock_running",false)
	var maps:Array=[]
	var first:=_edition_fixture(17,2,1,maps)
	var other:=_edition_fixture(47,3,7,maps)
	c["tournaments"]={"archive":[first,other],"events":[],"pending_series":[]}
	c["pro_stats"]={"serial":maps.size(),"maps":maps,"discarded":0}
	var original:=maps.duplicate(true)
	var old_key:="cup:T1:2:17:Premier Cup"
	var key:=Series.key(old_key,first.matches.back())
	var duplicate:=maps[4].duplicate(true) as Dictionary
	duplicate.id=13
	var ambiguous:={"day":c.day,"tournaments":c.tournaments,"pro_stats":{"serial":13,"maps":maps+[duplicate],"discarded":0}}
	var ambiguous_cache:={"valid":Evidence.valid_maps(ambiguous),"archive":ambiguous.pro_stats}
	var registry:=Series.catalog(ambiguous,ambiguous_cache)
	assert(registry.by_key.has(key))
	assert(int(registry.by_key[key].games[1].id)==-1 and Series.playable_maps(registry,registry.by_key[key]).is_empty(),
		"An equally matching but different serial makes this map ambiguous; never total a partial BO3.")
	game.call("_show_page","PRO_STATS")
	await process_frame
	await process_frame
	_stats_portal()
	var board:=portal.find_child("HLTVStatistics",true,false)
	board.call("emit_action","group",{"key":"event","name":"Premier Cup","cup_key":old_key})
	await process_frame
	await process_frame
	var started:=Time.get_ticks_msec()
	await press("HLTVCupMap_5")
	var map:=portal.find_child("HLTVBroadcastMatch",true,false)
	assert(map!=null and int(map.get_meta("official_map_serial",0))==5 and int(map.get_meta("official_map_rounds",0))==46)
	print("HLTV_REPORT_OPEN: bracket=Premier_Cup_2 final=NAVI_vs_Spirit map=Inferno score=25:21 rounds=46 input_to_frames_ms=",Time.get_ticks_msec()-started)
	await screenshot("hltv-inferno-25-21")
	await press("HLTVBack")
	await press("HLTVCupSeriesStats")
	var report:=body.find_child("HLTVSeriesReport",true,false)
	assert(report!=null and report.get_meta("series_key")==key and report.get_meta("map_serials")==[4,5,6])
	assert(int(report.get_meta("series_rounds",0))==92)
	var player:=body.find_child("HLTVSeriesPlayer_navi_receipt_0",true,false)
	assert(player!=null)
	var aggregate:Dictionary=player.get_meta("series_stat")
	assert(aggregate.kills==58 and aggregate.deaths==50 and aggregate.assists==19 and aggregate.rounds==92)
	assert(is_equal_approx(float(aggregate.adr),13000.0/92.0) and is_equal_approx(float(aggregate.kast),56.0*100.0/92.0))
	await screenshot("hltv-series-92-rounds")
	await press("HLTVSeriesMap_5")
	assert(int(body.find_child("HLTVBroadcastMatch",true,false).get_meta("official_map_serial",0))==5)
	await press("HLTVBack")
	assert(body.get_meta("pro_stats_view")=="series")
	await press("HLTVBack")
	assert(body.get_meta("pro_stats_view")=="group" and portal.find_child("HLTVCupSeriesStats",true,false)!=null)
	game.call("_open_club_page","NAVI")
	await process_frame
	await process_frame
	portal=game.get("page_container")
	await press("HLTVMeetingSeries_6")
	_stats_portal()
	assert(body.find_child("HLTVSeriesReport",true,false).get_meta("series_key")==key)
	await press("HLTVBack")
	assert(game.get("active_page")=="CLUBS")
	portal=game.get("page_container")
	await press("HLTVAllMeetings")
	_stats_portal()
	assert(body.get_meta("pro_stats_view")=="meetings")
	await press("HLTVArchiveSeries_6")
	assert(body.find_child("HLTVSeriesReport",true,false).get_meta("map_serials")==[4,5,6])
	await press("HLTVBack")
	assert(body.get_meta("pro_stats_view")=="meetings")
	await press("HLTVBack")
	assert(game.get("active_page")=="CLUBS" and maps==original)
	print("PASS: exact archived series, 25:21 Inferno link, 92-round totals, duplicate protection and club archive navigation")
