extends SceneTree
const DM = preload("res://scripts/cybershoke.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Form = preload("res://scripts/player_form.gd")
const Progress = preload("res://scripts/dm_progress.gd")

func _initialize() -> void:
	call_deferred("_run")

func _snap(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image!=null and not image.is_empty())
	assert(image.save_png(ProjectSettings.globalize_path("res://test-output/"+name+".png"))==OK)

func _check_dm_clock(game: Control, status: Label) -> void:
	var row := status.get_parent()
	var speeds: Array[String] = []
	var speed_group := row.get_node("TimeSpeedControls")
	for button in speed_group.get_children():
		if button.has_meta("clock_speed"): speeds.append(button.text)
	assert(speeds==["×1","×2","×16","×32","MAX"])
	var maximum := speed_group.get_node("GlobalTimeSpeedMax") as Button
	assert(maximum.disabled)
	var dm := game.get("dm_session") as Node
	var state := DM.state(game.get("career"))
	var original: Dictionary = state["session"]
	var paused: bool = game.get("dm_paused")
	game.set("dm_waiting",false)
	dm.set("roster_mode",true)
	var positions := {}
	for seconds in [9,10,59,60,599,600,7199]:
		state["session"] = {"elapsed_seconds":seconds}
		game.set("dm_paused",seconds==7199)
		game.call("_refresh_time_controls")
		await process_frame
		await process_frame
		assert(not maximum.disabled)
		for button in row.find_children("*","Button",true,false):
			if not button.is_visible_in_tree(): continue
			if seconds==9: positions[button.name] = button.get_global_rect()
			assert(positions[button.name]==button.get_global_rect(),str(button.name)+" moved at "+str(seconds))
	state["session"] = original
	dm.set("roster_mode",false)
	game.set("dm_paused",paused)
	print("PASS: DM speed choices and stable clock buttons")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://dm_ui_probe_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"DMProbe","elo":1550,"day":12,"preferred_role":"ENTRY","role_choice_confirmed":true}))
	file.close()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var deadline := Time.get_ticks_msec()+90000
	while not bool(game.get("startup_complete")) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(bool(game.get("startup_complete")))
	game.set("clock_running",false)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	await process_frame
	var c: Dictionary = game.get("career")
	Calendar.state(c)["minute"] = 20*60
	Calendar.state(c)["energy"] = 100
	Form.ensure(c)["fatigue"] = 0.0
	game.call("_show_page","CYBERSHOKE")
	await process_frame
	var body := game.get("page_container") as Control
	assert(body.find_child("DMScoreboard",true,false)!=null)
	assert(body.find_child("DMAccess0",true,false) is Label)
	assert(body.find_child("DMMetrics0",true,false) is Label)
	assert((body.find_child("DMMetrics0",true,false) as Label).text.contains("ELO"))
	assert(body.find_child("DMSeats0",true,false).get_child_count()==20)
	for map_name in DM.MAPS:
		var plate := body.find_child("DMMapPlate_"+str(map_name).to_upper(),true,false) as TextureRect
		assert(is_instance_valid(plate) and plate.texture!=null)
	assert((body.find_child("DMCount0",true,false) as Label).custom_minimum_size.x>=100)
	var count := body.find_child("DMCount0",true,false) as Label
	assert(count!=null and count.text.contains("PRO"))
	var weapon_picker := body.find_child("DMWeapon",true,false) as OptionButton
	var weapon_preview := body.find_child("DMWeaponPreview",true,false) as TextureRect
	assert(weapon_preview!=null and weapon_preview.texture!=null)
	assert(weapon_preview.custom_minimum_size.y>=118)
	var lighting := body.find_child("DMWeaponGlow",true,false) as TextureRect
	assert(lighting!=null and lighting.texture!=null)
	var first_weapon := weapon_picker.selected
	var first_art := weapon_preview.texture
	for w in range(DM.WEAPONS.size()):
		weapon_picker.select(w)
		weapon_picker.item_selected.emit(w)
		assert(str(game.get("dm_weapon"))==DM.WEAPONS[w] and weapon_preview.texture!=null)
		assert(weapon_picker.get_item_icon(w)!=null and weapon_picker.get_item_icon(w).get_size()==Vector2(56,28))
		assert((body.find_child("DMWeaponName",true,false) as Label).text==DM.WEAPONS[w])
		assert(not (body.find_child("DMWeaponCategory",true,false) as Label).text.is_empty())
		assert(lighting.texture==preload("res://scripts/dm_loadout_art.gd").glow(str(DM.WEAPONS[w])))
		if w!=first_weapon: assert(weapon_preview.texture!=first_art)
	weapon_picker.select(first_weapon)
	weapon_picker.item_selected.emit(first_weapon)
	assert(weapon_preview.texture==first_art)
	assert(body.find_child("DMFatigueBar",true,false) is ProgressBar)
	assert(body.find_child("DMSkillValue0",true,false) is Label)
	Form.ensure(c)["fatigue"]=42.0
	preload("res://scripts/cybershoke_ui.gd").refresh(game)
	assert(is_equal_approx((body.find_child("DMFatigueBar",true,false) as ProgressBar).value,42.0))
	Form.ensure(c)["fatigue"]=0.0
	preload("res://scripts/cybershoke_ui.gd").refresh(game)
	await _snap("dm-servers")
	# A completely full server is the worst-case layout; restore the real
	# simulation roster after exercising the visual fixture.
	var board := body.find_child("DMScoreboard",true,false) as Tree
	var sorter := body.find_child("DMRosterSort",true,false) as OptionButton
	assert(sorter.selected==1 and board.get_column_title(3)=="ELO" and board.get_column_title(board.columns-1)=="Статус")
	var server: Dictionary = DM.state(c)["servers"][int(game.get("dm_server"))]
	var original: Array = server["rows"]
	var full: Array = []
	for n in range(DM.CAPACITY):
		var player: Dictionary = c["faceit_players"][n].duplicate()
		player["elo"] = 1000+n*100
		full.append(DM.row(player,"AK-47"))
	server["rows"] = full
	var view := preload("res://scripts/cybershoke_ui.gd")
	view.refresh(game)
	await process_frame
	await process_frame
	assert(board.get_root().get_child_count()==20)
	assert(board.get_root().get_first_child().get_text(3)=="2900")
	var last := board.get_root().get_child(19)
	assert(last.get_text(3)=="1000")
	assert(last.get_icon(0).get_size()==Vector2(144,144))
	assert(last.get_icon_max_width(0)==24)
	assert(last.get_text(board.columns-1) in ["FREE","PREMIUM","ELITE","PRO"])
	assert(last.get_text(2)=="AK-47")
	assert(last.get_icon(2)==preload("res://scripts/dm_loadout_art.gd").scoreboard_icon("AK-47"))
	assert(last.get_icon_max_width(2)==preload("res://scripts/dm_loadout_art.gd").scoreboard_width(false))
	board.scroll_to_item(last,true)
	await process_frame
	await process_frame
	assert(board.get_item_area_rect(last).end.y<=board.size.y,"All 20 DM rows must be reachable inside the table")
	var scroll := game.get("page_scroll") as ScrollContainer
	assert(board.get_global_rect().end.y<=scroll.get_global_rect().end.y,"Full DM scoreboard must be above the fold at 1280x720")
	await _snap("dm-full-20")
	board.scroll_to_item(board.get_root().get_first_child(),true)
	sorter.select(2)
	sorter.item_selected.emit(2)
	assert(board.get_root().get_first_child().get_text(3)=="1000")
	sorter.select(1)
	sorter.item_selected.emit(1)
	server["rows"] = original
	view.refresh(game)
	game.call("_dm_tab","RECORDS")
	await process_frame
	await process_frame
	var records := body.find_child("DMRecords",true,false) as Tree
	assert(records!=null and records.size_flags_vertical==Control.SIZE_EXPAND_FILL)
	assert(records.get_global_rect().end.y<=scroll.get_global_rect().end.y,"Records must remain within the page viewport")
	assert(scroll.get_global_rect().end.y-records.get_global_rect().end.y<110.0,"Records should use the free space below the filters")
	assert(not (body.find_child("DMComparison",true,false) as Label).visible,"Empty comparison must not reserve space")
	var filters := ["DMRecordMap","DMRecordWeapon","DMRecordPeriod","DMRecordLevel"]
	for key in filters:
		assert(body.find_child(key,true,false) is OptionButton)
	var map_picker := body.find_child("DMRecordMap",true,false) as OptionButton
	map_picker.select(2)
	map_picker.item_selected.emit(2)
	await _snap("dm-records")
	game.call("_dm_tab","PERSONAL")
	await process_frame
	assert(body.find_child("DMHistory",true,false)!=null)
	var periods := body.find_child("DMProgressPeriod",true,false) as OptionButton
	assert(periods!=null and periods.item_count==3)
	assert(body.find_child("DMProgressChart",true,false)!=null)
	assert(body.find_child("DMFaceitEvidence",true,false)!=null)
	await _snap("dm-personal-empty")
	game.call("_dm_tab","SUBSCRIPTIONS")
	await process_frame
	assert(body.find_child("DMPlan_PREMIUM",true,false)!=null and body.find_child("DMPlan_ELITE",true,false)!=null)
	for kind in ["FREE","PREMIUM","ELITE","PRO"]:
		assert(body.find_child("DMBadge_"+kind,true,false) is Label)
	assert((body.find_child("DMPlan",true,false) as Label).text.begins_with("CYBERSHOKE"))
	await _snap("dm-subscriptions")
	var contracts := preload("res://scripts/career_contract_data.gd")
	var deal: Dictionary=contracts.state(c)["contract"]
	var prior := deal.duplicate(true)
	contracts.state(c)["contract"]={"tag":"TEST","tier":"T1","start":int(c["day"]),"end":int(c["day"])+10}
	view.refresh(game)
	assert((body.find_child("DMPlan",true,false) as Label).text=="CYBERSHOKE  PRO")
	contracts.state(c)["contract"]=prior
	view.refresh(game)
	game.call("_dm_tab","SERVERS")
	var index := -1
	for i in range(DM.MAPS.size()):
		if DM.can_join(c,i) and DM.state(c)["servers"][i]["rows"].size()>=2:
			index = i
			break
	# A crowded evening may require the public queue; use the actual UI.
	if index<0:
		index = 0
	game.call("_dm_select",index)
	# Waiting is not a percentage-based activity, nor a completed DM session.
	var time_status := game.get("global_clock_status") as Label
	assert(is_instance_valid(time_status))
	game.set("activity_busy",true)
	game.set("activity_name","DEATHMATCH")
	game.set("dm_waiting",true)
	game.call("_refresh_time_controls")
	assert(time_status.text.contains("В очереди") and not time_status.text.contains("%"))
	await _check_dm_clock(game,time_status)
	game.set("activity_busy",false)
	game.set("activity_name","")
	game.set("match_pacing_scale",0.05)
	var duration := body.find_child("DMDuration",true,false) as OptionButton
	assert(duration!=null and duration.item_count==6 and duration.get_selected_id()==0)
	duration.select(duration.get_item_index(30))
	duration.item_selected.emit(duration.selected)
	game.call("_dm_enter",false)
	deadline = Time.get_ticks_msec()+90000
	while int(DM.state(c)["session"].get("minutes",0))<15 and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(int(DM.state(c)["session"].get("minutes",0))>=15)
	game.call("_refresh_time_controls")
	var elapsed := int(DM.state(c)["session"]["minutes"])
	assert(time_status.text.contains("%d мин"%elapsed) and not time_status.text.contains("%"))
	var live_board := body.find_child("DMScoreboard",true,false) as Tree
	assert(live_board.columns==10 and live_board.get_column_title(2)=="Оружие")
	var score_font := live_board.get_theme_font("font")
	var score_px := live_board.get_theme_font_size("font_size")
	var samples := ["9999","9999","9999.00","100%"]
	for i in samples.size():
		var required := score_font.get_string_size(samples[i],HORIZONTAL_ALIGNMENT_LEFT,-1,score_px).x
		assert(live_board.get_column_width(5+i)>=ceili(required)+2*live_board.get_theme_constant("h_separation"))
	var live_weapons := {}
	for participant in DM.state(c)["servers"][int(game.get("dm_server"))]["rows"]:
		live_weapons[str(participant["id"])]=str(participant["weapon"])
	for live_item in live_board.get_root().get_children():
		var live_weapon := str(live_weapons[str(live_item.get_metadata(0))])
		assert(live_item.get_text(2)==("Deagle" if live_weapon=="Desert Eagle" else live_weapon))
		assert(live_item.get_icon(2)==preload("res://scripts/dm_loadout_art.gd").scoreboard_icon(live_weapon))
		assert(live_item.get_icon_max_width(2)==preload("res://scripts/dm_loadout_art.gd").scoreboard_width(false))
	var rhythm := body.find_child("DMRhythm",true,false) as Label
	assert(rhythm!=null and rhythm.text.contains("Фокус"))
	assert((body.find_child("DMDuration",true,false) as OptionButton).disabled)
	assert(int(DM.state(c)["session"]["target_minutes"])==30)
	await _snap("dm-connected")
	deadline = Time.get_ticks_msec()+90000
	while bool(game.get("activity_busy")) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(not bool(game.get("activity_busy")))
	game.call("_refresh_time_controls")
	assert(not time_status.text.contains("ДЕЗМАТЧ") and not time_status.text.contains("В очереди"))
	assert(DM.personal(c)["sessions"]==1)
	assert(int(DM.state(c)["last_session"]["minutes"])==30)
	assert(Progress.period(DM.state(c),int(c["day"]),7)["total"]["minutes"]==30)
	game.call("_dm_tab","PERSONAL")
	await process_frame
	assert(body.find_child("DMHistory",true,false)!=null)
	assert(body.find_child("DMRhythmHistory",true,false) is Tree)
	periods=body.find_child("DMProgressPeriod",true,false) as OptionButton
	for length in [7,30,90]:
		periods.select(periods.get_item_index(length))
		periods.item_selected.emit(periods.selected)
		assert(int(game.get_meta("dm_progress_period"))==length)
		assert((body.find_child("DMProgressChart",true,false).get("points") as Array).size()==mini(length,int(c["day"])))
	var metrics := body.find_child("DMProgressMetric",true,false) as OptionButton
	for metric in range(4):
		metrics.select(metric)
		metrics.item_selected.emit(metric)
		assert(int(body.find_child("DMProgressChart",true,false).get("metric"))==metric)
	await _snap("dm-personal")
	game.call("_dm_tab","ANALYTICS")
	await process_frame
	assert(body.find_child("DMOpponentAnalysis",true,false)!=null)
	assert(body.find_child("DMRivalries",true,false)!=null)
	assert(DM.opponent_analysis(c).get("ALL",[0,0])==[DM.personal(c)["k"],DM.personal(c)["d"]])
	await _snap("dm-analytics")
	# Controlled repeated roster; scores and all encounters are produced by
	# the real engine, not injected into the analytics or UI.
	var repeated_roster: Array = []
	for person in c["faceit_players"]:
		if not bool(person.get("retired",false)) and int(person.get("elo",0))>=1000 and int(person.get("elo",0))<=2200:
			repeated_roster.append(person)
		if repeated_roster.size()==6: break
	assert(repeated_roster.size()==6)
	var start_day := int(c["day"])
	for session in range(12):
		c["day"] = start_day+session+1
		Calendar.state(c)["minute"] = 600
		Calendar.state(c)["energy"] = 100
		Form.ensure(c)["fatigue"] = 0.0
		Form.ensure(c)["strain"] = 0.0
		var repeated_rows := []
		for person in repeated_roster:
			Form.ensure(person)["fatigue"] = 0.0
			repeated_rows.append(DM.row(person,"AWP"))
		var state := DM.state(c)
		state["servers"][0]["rows"] = repeated_rows
		state["servers"][0]["last"] = DM.stamp(c)
		assert(DM.join(c,0,"AK-47","TAP"))
		for step in range(10):
			assert(DM.train_step(c))
			DM._simulate(c,0,3,DM.stamp(c)+3)
			Calendar.state(c)["minute"] += 3
		DM.finish(c)
	var rival_id := ""
	for id in DM.rivalries(c):
		if int(DM.rivalries(c)[id].get("meetings",0))>=10:
			rival_id=str(id)
			break
	assert(not rival_id.is_empty())
	var rival: Dictionary=DM.rivalries(c)[rival_id]
	game.call("_dm_tab","ANALYTICS")
	await process_frame
	var rival_search := body.find_child("DMRivalSearch",true,false) as LineEdit
	var rival_picker := body.find_child("DMRivalPicker",true,false) as OptionButton
	rival_search.text=str(rival["name"])
	rival_search.text_changed.emit(rival_search.text)
	assert(rival_picker.item_count>=1)
	var found := -1
	for i in range(rival_picker.item_count):
		if str(rival_picker.get_item_metadata(i))==rival_id: found=i
	assert(found>=0)
	rival_picker.select(found)
	rival_picker.item_selected.emit(found)
	var delta := body.find_child("DMRivalDelta",true,false) as Label
	assert(delta.text.contains("→"))
	var rival_recent := body.find_child("DMRivalRecent",true,false) as Tree
	assert(rival_recent!=null and rival_recent.get_root().get_child_count()==5)
	var share := body.find_child("DMRivalWinShare",true,false) as ProgressBar
	assert(is_equal_approx(share.value,100.0*float(rival["k"])/maxi(1,int(rival["k"])+int(rival["d"]))))
	assert(body.find_child("DMRivalProfile",true,false) is Button)
	assert((body.find_child("DMRivalAvatar",true,false) as TextureRect).texture!=null)
	var stats := preload("res://scripts/dm_duel_stats.gd")
	var first := stats.sample_sum(rival["early"])
	var recent := stats.sample_sum(rival["recent"])
	var before := float(first[0])/maxi(1,int(first[0])+int(first[1]))
	var after := float(recent[0])/maxi(1,int(recent[0])+int(recent[1]))
	if not is_equal_approx(before,after):
		assert(delta.get_theme_color("font_color")== (Color("#74e3cf") if after>before else Color("#e8a579")))
	await _snap("dm-rivalry-populated")
	(game.get("page_scroll") as ScrollContainer).ensure_control_visible(rival_recent)
	await _snap("dm-rivalry-detail")
	(body.find_child("DMRivalProfile",true,false) as Button).pressed.emit()
	await process_frame
	await process_frame
	assert(game.get("dm_tab")=="PROFILES" and str(game.get_meta("dm_platform_profile"))==rival_id)
	game.call("_dm_tab","ANALYTICS")
	await process_frame
	rival_search=body.find_child("DMRivalSearch",true,false) as LineEdit
	rival_picker=body.find_child("DMRivalPicker",true,false) as OptionButton
	delta=body.find_child("DMRivalDelta",true,false) as Label
	rival_search.text_changed.emit("no_such_opponent_735_")
	assert(rival_picker.disabled and delta.text.is_empty())
	rival_search.text_changed.emit("")
	assert(not rival_picker.disabled)
	game.call("_dm_tab","PERSONAL")
	await process_frame
	periods=body.find_child("DMProgressPeriod",true,false) as OptionButton
	periods.select(periods.get_item_index(30))
	periods.item_selected.emit(periods.selected)
	metrics=body.find_child("DMProgressMetric",true,false) as OptionButton
	metrics.select(0)
	metrics.item_selected.emit(0)
	var chart := body.find_child("DMProgressChart",true,false) as Control
	var area: Rect2=chart.call("_plot")
	var motion := InputEventMouseMotion.new()
	motion.position=area.get_center()
	chart.call("_gui_input",motion)
	assert(int(chart.get("hover_index"))>=0)
	assert(str(chart.call("_get_tooltip",motion.position)).contains("."))
	chart.mouse_exited.emit()
	assert(int(chart.get("hover_index"))==-1)
	await _snap("dm-personal-populated")
	game.call("_dm_tab","SERVERS")
	await process_frame
	Calendar.state(c)["energy"]=100
	Form.ensure(c)["fatigue"]=0.0
	game.set_meta("dm_target_minutes",60)
	game.call("_dm_enter",false)
	deadline=Time.get_ticks_msec()+90000
	while int(DM.state(c)["session"].get("minutes",0))<6 and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(int(DM.state(c)["session"].get("minutes",0))>=6)
	game.call("_dm_leave")
	deadline=Time.get_ticks_msec()+90000
	while bool(game.get("activity_busy")) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(not bool(game.get("activity_busy")))
	assert(int(DM.state(c)["last_session"]["minutes"])<60)
	assert(DM.state(c)["session"].is_empty())
	print("PASS: manual early exit with active time target")
	print("RIVAL_UI ",JSON.stringify(rival))
	print("PASS: populated rival selection after 12 measured repeat sessions")
	print("PASS: actual CYBERSHOKE tabs, filters and training session")
	game.queue_free()
	await process_frame
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
	quit()
