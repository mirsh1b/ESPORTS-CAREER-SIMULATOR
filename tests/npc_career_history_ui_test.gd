extends SceneTree
const H = preload("res://scripts/npc_career_history.gd")
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const LinkSections = preload("res://scripts/link_sections.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const ModeStats = preload("res://scripts/profile_mode_stats.gd")
const Pro = preload("res://scripts/pro_stats.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Daily = preload("res://scripts/mode_daily_stats.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://npc_chronicle_qa_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	# Use an actual generated world. A minimal day-12 legacy save deliberately
	# has no historical scoreboards; it cannot exercise interactive matches.
	var fixture := Data.fresh_career()
	fixture["player_name"]="ChronicleQA"
	fixture["preferred_role"]="ENTRY"
	fixture["role_choice_confirmed"]=true
	World.ensure_world(fixture)
	assert(not fixture["world_prehistory"].is_empty())
	assert(not fixture["faceit_players"][0]["history"].is_empty())
	fixture["elo"]=1550
	fixture["day"]=12
	assert(saves.call("save_career",fixture))
	fixture.clear()
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1600,900)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	# Career startup yields across frames. Wait for the real completion flag,
	# not an arbitrary frame count, and fail explicitly if startup fails.
	var deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=deadline:
			push_error("Career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
	assert(game.get("startup_complete"))
	game.call("_set_ui_preferences","ru",1.0,false,false)
	var career: Dictionary = game.get("career")
	var p: Dictionary={}
	for candidate in career["faceit_players"]:
		if not candidate is Dictionary: continue
		var candidate_id := str(candidate.get("id",""))
		if candidate_id.is_empty() or candidate_id=="you" or bool(candidate.get("is_alias",false)) or candidate_id.begins_with("npc_alt_") or candidate.get("history",[]).is_empty(): continue
		# Public-role NPCs already carry an explicit public FACEIT identity.
		# Filter cheaply before the expensive account-ownership verification.
		if not LinkConnections.npc_connected(candidate): continue
		if not LinkSections.faceit_connection(career,candidate): continue
		p=candidate
		break
	assert(not p.is_empty(),"Career chronicle fixture requires a public, verified non-alias NPC identity")
	# Controlled QA record, not production history or fabricated save migration.
	p["career_chronicle"]={"version":1,"since":1,"samples":[[1,850,390],[8,960,402],[15,900,409],[22,1040,427],[29,1120,451]],"teams":[[1,""],[15,"QA CLUB"]],"best":[],"phases":[],"wages":1200,"prizes":200,"paid_day":29,"prize_events":{}}
	career["day"]=30
	p["elo"]=1150
	p["skill"]=46.0
	for key in p["development"]["attributes"]: p["development"]["attributes"][key]=46.0
	# Preserve real generated match history; the chronicle graph below receives
	# its own controlled twenty performance samples.
	H.match_result(p,{"rating":2.1,"map":"MIRAGE","score":"13:9","kills":32,"deaths":12,"assists":7},29,"FACEIT")
	for i in range(19): H.match_result(p,{"rating":1.0+i*0.05,"map":"NUKE","score":"13:8","kills":20+i,"deaths":12,"assists":4},10+i,"FACEIT")
	p["career_chronicle"]["phases"]=[[1,"FOCUSED"],[15,"SETBACK"],[24,"NORMAL"]]
	game.call("_open_career_page","FACEIT")
	var login := game.find_child("FaceitLogin_main",true,false) as Button
	assert(is_instance_valid(login) and not login.disabled and login.is_visible_in_tree(),"FACEIT account picker unavailable")
	login.pressed.emit()
	assert(not game.get("faceit_login_required"),"FACEIT login failed")
	game.call("_open_profile",str(p["id"]),"FACEIT")
	game.call("_set_profile_tab","FACEIT")
	assert(game.get("active_page")=="PROFILE" and game.get("profile_id")==str(p["id"]))
	var history_tabs := game.find_child("ProfileFACEITViewTabs",true,false) as TabContainer
	assert(is_instance_valid(history_tabs) and history_tabs.get_tab_count()>2)
	history_tabs.current_tab=2
	for frame in range(4): await process_frame
	# The overview preview and the full history are distinct lists. Navigate
	# the actual analysis pager instead of clicking a hidden overview row.
	var analysis := history_tabs.get_tab_control(2) as Control
	assert(is_instance_valid(analysis) and analysis.is_visible_in_tree())
	var recent := analysis.find_child("ProfileRecentMatches",true,false) as Control
	assert(is_instance_valid(recent))
	var forward := analysis.get_node_or_null("PageNavigation/ListNext") as Button
	for step in range(32):
		if recent.is_visible_in_tree(): break
		assert(is_instance_valid(forward) and forward.is_visible_in_tree() and not forward.disabled,"Recent matches unreachable in analysis pages")
		forward.pressed.emit()
		for frame in range(4): await process_frame
	assert(recent.is_visible_in_tree())
	var match_buttons := recent.find_children("ProfileMatchRow*","Button",true,false)
	assert(not match_buttons.is_empty(),"Recent NPC matches must be interactive")
	var next_match := recent.get_node_or_null("PageNavigation/ListNext") as Button
	var prev_match := recent.get_node_or_null("PageNavigation/ListPrevious") as Button
	var seen := {}
	for step in range(32):
		var count := 0
		for row in match_buttons:
			if row.is_visible_in_tree():
				seen[row.name]=true
				count+=1
		assert(count>0,"Match history page must not be empty")
		if not is_instance_valid(next_match) or next_match.disabled: break
		assert(next_match.is_visible_in_tree())
		next_match.pressed.emit()
		for frame in range(4): await process_frame
	assert(seen.size()==match_buttons.size(),"Every retained match must be reachable")
	print("PASS reachable historical matches: ",seen.size())
	for step in range(32):
		if not is_instance_valid(prev_match) or prev_match.disabled: break
		assert(prev_match.is_visible_in_tree())
		prev_match.pressed.emit()
		for frame in range(4): await process_frame
	var button := match_buttons[0] as Button
	assert(button.is_visible_in_tree() and not button.disabled)
	# Exercise the standalone detail window; FACEIT workspace uses the full-page archive route.
	game.faceit_workspace=false
	button.pressed.emit()
	for frame in range(3): await process_frame
	var detail := game.get_node_or_null("ProfileMatchDetails") as Window
	assert(is_instance_valid(detail) and detail.visible)
	var team_a := detail.find_child("ProfileMatchTeam0",true,false) as GridContainer
	var team_b := detail.find_child("ProfileMatchTeam1",true,false) as GridContainer
	assert(is_instance_valid(team_a) and is_instance_valid(team_b),"Real prehistory scoreboard must be available")
	assert(team_a.get_child_count()==60 and team_b.get_child_count()==60)
	for grid in [team_a,team_b]:
		assert(grid.get_child(0).text=="LVL / ELO")
		for j in range(10,60,10):
			var elo_cell := grid.get_child(j) as Button
			var nick := grid.get_child(j+1) as Button
			assert(is_instance_valid(elo_cell) and is_instance_valid(nick))
			assert(elo_cell.name.begins_with("ProfileMatchElo_") and nick.name.begins_with("ProfileMatchNickname_"))
			var rank_row := elo_cell.get_child(0) as HBoxContainer
			assert(rank_row.get_child(0) is TextureRect and rank_row.get_child(1) is Label)
			assert(elo_cell.get_global_rect().end.x<=nick.get_global_rect().position.x+0.1)
	assert(detail.find_children("ProfileMatchNickname*","Button",true,false).size()==10)
	assert(detail.find_children("FaceitLevelBadge*","TextureRect",true,false).size()==10)
	assert(detail.find_child("ProfileMatchDate",true,false)!=null)
	var details_script=preload("res://scripts/profile_match_details_ui.gd")
	var finish_only: String=details_script._date_line(game,{"finished_at":19*1440+67},{})
	assert(finish_only==("Начало: —  ·  Окончание: 20.12.2026 01:07" if game.get("ui_language")=="ru" else "Start: —  ·  End: 20.12.2026 01:07"))
	var midnight: String=details_script._date_line(game,{"started_at":19*1440-10,"finished_at":19*1440+67},{})
	assert(midnight.contains("19.12.2026 23:50") and midnight.contains("20.12.2026 01:07"))
	var invalid: String=details_script._date_line(game,{"started_at":19*1440+67,"finished_at":19*1440-10},{})
	assert(invalid==("Начало: 20.12.2026 01:07  ·  Окончание: —" if game.get("ui_language")=="ru" else "Start: 20.12.2026 01:07  ·  End: —"))
	assert(detail.find_child("ProfileMatchScore",true,false)!=null)
	var match_scroll := detail.find_child("ProfileMatchScroll",true,false) as ScrollContainer
	assert(is_instance_valid(match_scroll) and not match_scroll.get_h_scroll_bar().visible)
	var highlighted := 0
	for grid in [team_a,team_b]:
		for cell in grid.get_children():
			if bool(cell.get_meta("selected",false)): highlighted+=1
	assert(highlighted==1,"Exactly one archived player must be highlighted")
	assert(detail.find_child("ProfileMatchMVP",true,false)!=null)
	var sort_button := team_a.find_child("ProfileMatchSort_rating",true,false) as Button
	sort_button.pressed.emit()
	for frame in range(4): await process_frame
	assert(team_a.get_child(9).text.begins_with("Rating") and team_a.get_child(9).text.ends_with("↓"))
	(detail.find_child("ProfileMatchView_COMPARE",true,false) as Button).pressed.emit()
	for frame in range(4): await process_frame
	assert(detail.find_child("MatchCompareA",true,false)!=null and detail.find_child("MatchCompareB",true,false)!=null)
	(detail.find_child("ProfileMatchView_ELO",true,false) as Button).pressed.emit()
	for frame in range(4): await process_frame
	assert(detail.find_child("MatchEloHistoryPlayer",true,false)!=null)
	assert((detail.find_child("ProfileMatchView_ELO",true,false) as Button).button_pressed)
	assert(not (detail.find_child("ProfileMatchView_TABLE",true,false) as Button).button_pressed)
	assert(detail.find_child("MatchEloGraph",true,false)!=null)
	var form := detail.find_child("EloRecentForm",true,false) as HBoxContainer
	var current_profile: Dictionary=World.profile(game.get("career"),str(p["id"]))
	var expected_recent := mini(20,(current_profile.get("history",[]) as Array).size())
	assert(is_instance_valid(form) and expected_recent>0 and form.get_child_count()==expected_recent,"Recent form must show every available match, capped at the latest 20")
	for marker in form.get_children():
		assert(marker is ColorRect and not marker.tooltip_text.is_empty())
	var seen_elo_rows: Dictionary={}
	for page in range(4):
		for history_row in detail.find_children("EloHistoryRow_*","PanelContainer",true,false):
			seen_elo_rows[str(history_row.name)]=true
		if page<3:
			(detail.find_child("EloHistoryNext",true,false) as Button).pressed.emit()
			for frame in range(2): await process_frame
	assert(seen_elo_rows.size()==match_buttons.size(),"Every retained generated match must be reachable")
	var previous_day := Time.get_datetime_dict_from_unix_time(preload("res://scripts/career_calendar.gd").EPOCH-86400)
	var expected_previous_day := "%02d.%02d.%04d"%[previous_day["day"],previous_day["month"],previous_day["year"]]
	assert(preload("res://scripts/profile_match_analysis_ui.gd")._history_date({"day":0})==expected_previous_day)
	(detail.find_child("ProfileMatchView_ROUNDS",true,false) as Button).pressed.emit()
	for frame in range(4): await process_frame
	(detail.find_child("ProfileMatchView_TABLE",true,false) as Button).pressed.emit()
	for frame in range(4): await process_frame
	var exact_score: String=detail.find_child("ProfileMatchScore",true,false).text
	var rank_links := detail.find_children("ProfileMatchElo*","Button",true,false)
	assert(rank_links.size()==10)
	var nick_links := detail.find_children("ProfileMatchNickname*","Button",true,false)
	var destination_id := str(nick_links[0].get_meta("profile_id"))
	var origin_id := str(p["id"])
	(rank_links[0] as Button).pressed.emit()
	for frame in range(5): await process_frame
	# Generated world prehistory has no per-match identity receipt. The safe
	# behavior is an archived-statistics dialog, never a guessed live profile.
	var archived := game.find_child("NewsArchivedPlayer",true,false) as AcceptDialog
	assert(is_instance_valid(archived) and archived.visible)
	assert(archived.dialog_text.contains("Связь с текущим аккаунтом не подтверждена"))
	assert(not detail.visible and archived.exclusive)
	assert(game.get("profile_id")==origin_id and not game.has_meta("profile_match_return"))
	assert(not destination_id.is_empty())
	archived.confirmed.emit()
	for frame in range(3): await process_frame
	assert(not is_instance_valid(archived))
	assert(is_instance_valid(detail) and detail.visible)
	assert(detail.find_child("ProfileMatchScore",true,false).text==exact_score)
	detail.close_requested.emit()
	for frame in range(3): await process_frame
	assert(not is_instance_valid(detail))
	assert(game.get("profile_tab")=="FACEIT")
	print("PASS: prehistory match opens safe archived profile fallback without false identity linking")
	# Re-enter through the real FACEIT route instead of mutating the workspace
	# flag. The archived-player dialog can leave the account gate as the active
	# route; restore or re-confirm the local session before opening the chronicle.
	game.call("_faceit_enter_site",false)
	for frame in range(5): await process_frame
	var login_after_archive := game.find_child("FaceitLogin_main",true,false) as Button
	if is_instance_valid(login_after_archive) and login_after_archive.is_visible_in_tree() and not login_after_archive.disabled:
		login_after_archive.pressed.emit()
		for frame in range(5): await process_frame
	assert(bool(game.get("faceit_workspace")) and not bool(game.get("faceit_login_required")),"FACEIT workspace must be authenticated before reopening the NPC chronicle")
	game.call("_open_profile",origin_id,"CAREER")
	for frame in range(5): await process_frame
	assert(game.get("active_page")=="PROFILE" and game.get("profile_tab")=="CAREER")
	var panel := game.find_child("NPCCareerChronicle",true,false) as Control
	assert(is_instance_valid(panel) and panel.is_visible_in_tree())
	assert(panel.find_child("CareerEloGraph",true,false)!=null)
	assert(panel.find_child("CareerOvrGraph",true,false)==null,"A public NPC chronicle must not show historical OVR")
	var scroll := game.get("page_scroll") as ScrollContainer
	scroll.scroll_vertical=0
	for frame in range(5): await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://test-output/npc-chronicle.png")==OK)
	assert(not scroll.get_h_scroll_bar().visible)
	var body := panel.find_child("ChronicleBody",true,false) as VBoxContainer
	assert(body.get_meta("section")=="OVERVIEW")
	for section in ["TEAMS","MATCHES","PHASES","HONORS"]:
		var tab := panel.find_child("ChronicleTab"+section,true,false) as Button
		assert(is_instance_valid(tab) and tab.is_visible_in_tree())
		tab.button_pressed=true
		tab.pressed.emit()
		await process_frame
		assert(body.get_meta("section")==section and body.get_child_count()>0)
		if section=="MATCHES":
			assert(body.find_child("ChronicleRecord0",true,false)!=null)
			(body.find_child("ChronicleNext",true,false) as Button).pressed.emit()
			await process_frame
			assert(body.get_meta("page")==1 and body.find_child("ChronicleRecord9",true,false)!=null)
			(body.find_child("ChroniclePrev",true,false) as Button).pressed.emit()
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png("res://test-output/npc-chronicle-details.png")==OK)
	var toggle := game.find_child("ChronicleDetailsToggle",true,false) as Button
	var details := game.find_child("ChronicleProfileDetails",true,false) as Control
	assert(not details.visible)
	toggle.button_pressed=true
	assert(details.visible)
	toggle.button_pressed=false
	assert(not details.visible)
	var overview := panel.find_child("ChronicleTabOVERVIEW",true,false) as Button
	overview.button_pressed=true
	overview.pressed.emit()
	root.size=Vector2i(1280,720)
	for frame in range(5): await process_frame
	assert(not scroll.get_h_scroll_bar().visible)
	assert(toggle.get_global_rect().end.y<=scroll.get_global_rect().end.y+2.0,"Chronicle details button must fit the viewport at 1280x720")
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://test-output/npc-chronicle-1280.png")==OK)
	game.call("_set_ui_preferences","en",1.0,false,false)
	for frame in range(3): await process_frame
	assert(game.find_child("NPCCareerChronicle",true,false)!=null)
	# Real source-shaped data for three independent statistics views.
	var id := str(p["id"])
	var pro_state := Pro.state(career)
	# Professional dossiers accept only complete, identity-valid ten-player
	# scoreboards. Keep this synthetic QA map structurally identical to a real
	# archived map so the test exercises the public statistics projection.
	var pro_rows: Array = []
	for index in range(10):
		var row_id := id if index==0 else "npc_chronicle_qa_%02d" % index
		var row_name := str(p["name"]) if index==0 else "QA Player %02d" % index
		var side := 0 if index<5 else 1
		pro_rows.append([row_id,row_name,side,24 if index==0 else 10,10,5,2000,12,16,1.5,"AWP"])
	var qa_rows: Array=[]
	for i in range(10):
		var row_id := id if i==0 else "npc_qa_%02d"%i
		var row_name := str(p["name"]) if i==0 else "QA Player %02d"%i
		qa_rows.append([row_id,row_name,0 if i<5 else 1,24,10,5,2000,12,16,1.5,"AWP"])
	pro_state["maps"].append({"id":999999,"day":30,"a":"QA","b":"TEST","tier":"T2","event":"QA","map":"MIRAGE","score_a":13,"score_b":7,"rounds":20,"rows":qa_rows})
	var dm_state := DM.state(career)
	dm_state["comparison_samples"][id] = [[29,0,"AK-47",2,3,50,25,30],[30,1,"AK-47",2,3,40,20,20]]
	var opponent: Dictionary = career["faceit_players"][1]
	var duel := {"a":id,"b":str(opponent["id"]),"name":str(opponent["name"]),"mode":"RIFLE","our_score":13,"enemy_score":9,"day":30,"won":true}
	Aim._record_npc(career,p,true,15,duel,true)
	var pro := ModeStats.professional(career,id)
	assert(not pro["matches"].is_empty() and int(pro["summary"]["maps"])>0)
	var dm := ModeStats.deathmatch(career,id)
	assert(dm["summary"]["k"]==90 and dm["summary"]["minutes"]==30)
	var aim := ModeStats.duels(career,p)
	assert(aim["recent"][0]["score"]==13 and aim["recent"][0]["against"]==9)
	assert(not ModeStats.accessible({"id":"npc_alt_0000_1","is_alias":true}))
	var probe := {"day":400,"cybershoke":{}}
	var bucket := DM.state(probe)
	Daily.dm(bucket,id,35,"AK-47",[99,20,50],15)
	Daily.dm(bucket,id,36,"AK-47",[40,20,20],15)
	Daily.dm(bucket,id,371,"AWP",[20,10,5],15)
	Daily.dm(bucket,id,400,"AWP",[10,5,3],3)
	assert(ModeStats.deathmatch(probe,id,30)["summary"]["k"]==30)
	assert(ModeStats.deathmatch(probe,id,365)["summary"]["k"]==70)
	var aim_state := Aim.state(probe)
	Daily.duel(aim_state,id,36,"RIFLE",false,1500)
	Daily.duel(aim_state,id,371,"AWP",true,1600)
	Daily.duel(aim_state,id,400,"AWP",true,1650)
	Daily.cup(aim_state,id,400,true,100)
	var recent_aim := ModeStats.duels(probe,p,30)
	assert(recent_aim["played"]==2 and recent_aim["wins"]==2 and recent_aim["titles"]==1)
	assert(ModeStats.duels(probe,p,365)["played"]==3)
	var roundtrip: Dictionary = JSON.parse_string(JSON.stringify(probe))
	assert(ModeStats.deathmatch(roundtrip,id,365)["summary"]["k"]==70)
	assert(ModeStats.duels(roundtrip,p,30)["peak"]==1650)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	game.call("_set_profile_tab","MODES")
	for frame in range(4): await process_frame
	var mode_root := game.find_child("ProfileOtherModes",true,false) as Control
	assert(is_instance_valid(mode_root) and mode_root.is_visible_in_tree())
	var mode_tabs := mode_root.find_child("ProfileModesTabs",true,false) as TabContainer
	assert(mode_tabs.get_tab_count()==3)
	for index in range(3):
		mode_tabs.current_tab=index
		for frame in range(3): await process_frame
		# Language changes rebuild the workspace and free the former scroll.
		scroll=game.get("page_scroll") as ScrollContainer
		assert(is_instance_valid(scroll) and not scroll.get_h_scroll_bar().visible)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/profile-mode-%d.png"%index)==OK)
	var pro_period := mode_root.find_child("ProfileProPeriod",true,false) as OptionButton
	var dm_period := mode_root.find_child("ProfileDMPeriod",true,false) as OptionButton
	var aim_period := mode_root.find_child("ProfileAimPeriod",true,false) as OptionButton
	for picker in [pro_period,dm_period,aim_period]: assert(picker.item_count==3)
	pro_period.select(2)
	pro_period.item_selected.emit(2)
	dm_period.select(1)
	dm_period.item_selected.emit(1)
	assert(aim_period.selected==0 and pro_period.selected==2 and dm_period.selected==1)
	print("PASS: profile periods 30/365/all, exact cutoff, independent controls and save roundtrip")
	print("PASS: profile PRO, DM, 1v1 statistics and independent records")
	print("PASS: NPC chronicle accessible from FACEIT, both graphs, language rebuild")
	game.queue_free()
	for frame in range(3): await process_frame
	quit()
