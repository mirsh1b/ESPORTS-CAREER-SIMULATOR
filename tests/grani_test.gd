extends SceneTree

const Data=preload("res://scripts/grani/data.gd")
const Memories=preload("res://scripts/career_memories.gd")

func _initialize() -> void:
	call_deferred("_run")

func _rounds() -> void:
	var c:={"day":42,"matches":10}
	var board:=[]
	for i in 10: board.append({"id":"you" if i==7 else str(i),"team":int(i>=5),"rating":1.5})
	var events:=[]
	for i in [5,6,8,9]: events.append({"type":"kill","actor":0,"target":i})
	for i in 5: events.append({"type":"kill","actor":7,"target":i,"weapon":"PISTOL","headshot":i<3,"trade":i==0})
	for k in ["clutch","defuse","flash"]: events.append({"type":k,"actor":7})
	var row:={"map":"NUKE","scoreboard":board,"profile_match_id":"test","rounds":[{"number":12,"events":events}]}
	Memories.match_result(c,row,"FACEIT")
	Memories.match_result(c,row,"FACEIT")
	var book: Dictionary=c.career_museum.grani_rounds
	assert(book.first.ace.round==12 and book.first.ace.number==10)
	assert(book.totals.PISTOL==5 and not book.totals.has("entry") and not book.totals.has("flawless"))
	for key in ["pistol3","ace","quad","triple_hs","clutch","last_three","trade","defuse","flash"]:
		assert(book.totals[key]==1)
	var copied: Dictionary=JSON.parse_string(JSON.stringify(c))
	copied["faceit_accounts"]={"active":"alt","own":{"main":{"data":{"elo":1600,"matches":10}}}}
	copied["elo"]=3700
	var old:=copied.duplicate(true)
	var data:=Data.new()
	data.collect(copied)
	assert(not data.cards[0].done and copied==old)
	assert(data.cards.size()==64)
	print("PASS: nonzero human seat, clutch, ace, assists, duplicates, account separation, JSON")

func _press(view,key: String) -> void:
	var button:=view.stage.get_node(key) as Button
	assert(button and button.is_visible_in_tree(),key)
	button.pressed.emit()

func _run() -> void:
	_rounds()
	var saves:=root.get_node("SaveManager")
	var path:="user://grani_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"player_name":"Demo","elo":1550,"day":330,"role_choice_confirmed":true,"preferred_role":"AWP"}))
	file.close()
	var game=(load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+120000
	while not game.startup_complete:
		if game.startup_finished or Time.get_ticks_msec()>=deadline:
			push_error("Game startup failed")
			quit(1)
			return
		await process_frame
	game.call("_set_ui_preferences","ru",1.0,false,false)
	for i in 6: await process_frame
	var start:=game.find_child("StartSite_achievements",true,false) as Button
	assert(start and start.visible)
	var count:=start.get_node("GraniCount") as Label
	var progress:=start.get_node("GraniProgress") as ProgressBar
	assert(count.text=="0 / 64" and progress.value==0 and progress.max_value==64)
	var home:=game.find_child("BrowserStartPage",true,false)
	var snapshot:=preload("res://scripts/start_page_summary.gd").snapshot(game.career)
	for n in [12,64,0]:
		snapshot.metrics.achievements=[n,64]
		home.present(snapshot)
		assert(count.text=="%d / 64"%n and is_equal_approx(progress.ratio,float(n)/64))
		assert(not count.get_rect().intersects(progress.get_rect()))
	start.pressed.emit()
	for i in 6: await process_frame
	assert(game.active_page=="ACHIEVEMENTS")
	var view=game.page_container.get_node("Grani")
	_press(view,"Filter1")
	assert(not view.stage.has_node("Primary"))
	var c: Dictionary=game.career
	c.merge({"player_name":"Demo","player_portrait":24,"preferred_role":"AWP","elo":2784,"peak_elo":3022,"wins":497,"matches":855,
		"match_archive":[{"number":755,"map":"ANUBIS","score":"16:13","day":292,"elo":3022,"delta":25}],
		"faceit_season":{"archive":[{"number":1,"rank":1,"reward":"SEASON CHAMPION","matches":160,"elo":1816,"delta":989}]},
		"stats_totals":{"mvps":128,"best_kills":51,"best_rating":2.2,"kills":15041},
		"career_museum":{"grani_pin":"champion","best":{"map":"MIRAGE","day":252,"rating":2.2},"unlocked":{"FIRST_PRO_WIN":{"day":191,"detail":"Победа над профи"}}}},true)
	if not c.has("development"): c["development"]={}
	c.development["training_sessions"]=1050
	if not c.has("pro_career"): c["pro_career"]={}
	c.pro_career["first_roster_day"]=82
	c.pro_career["first_trial_invite_day"]=190
	c.pro_career["amateur"]={"created":82,"matches":12,"name":"Demo Team","roster":[]}
	if not c.has("aim_hub"): c["aim_hub"]={}
	c.aim_hub["wins"]=111
	game.browser_shell.refresh_status()
	view.reload()
	_press(view,"Filter0")
	assert(view.selected=="elo3000" and view.data.cards[0].stamp.number==755)
	for dims in [Vector2i(1280,720),Vector2i(2560,1440),Vector2i(1920,1080)]:
		root.mode=Window.MODE_WINDOWED
		root.size=dims
		for i in 8: await process_frame
		view=game.page_container.get_node("Grani")
		print("Grani ",root.size," logical ",view.size," factor ",view.stage.scale," scroll ",game.page_scroll.size)
		assert(view.stage.size.x*view.stage.scale.x<=view.size.x+1)
		assert(view.stage.size.y*view.stage.scale.y<=game.page_scroll.size.y+2)
		if DisplayServer.get_name()!="headless":
			await create_timer(0.65).timeout
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png("user://grani%d.png"%dims.x)==OK)
	assert(not view.expanded and not view.stage.has_node("Primary"))
	_press(view,"Next")
	assert(view.page==1)
	_press(view,"Previous")
	assert(view.page==0)
	_press(view,"Cardelo3000")
	assert(view.expanded and view.stage.has_node("Primary"))
	_press(view,"Close")
	assert(not view.expanded and view.page==0 and view.stage.has_node("Cardelo3000"))
	_press(view,"Tab9")
	assert(view.stage.get_node("Cardlazy").tooltip_text=="???")
	_press(view,"Reveal")
	assert("MVP" in view.stage.get_node("Cardlazy").tooltip_text)
	_press(view,"Reveal")
	_press(view,"Cardclassic_cs")
	assert(view.expanded and view.selected=="classic_cs")
	_press(view,"Close")
	c.career_museum["grani_rounds"]={"first":{}}
	for key in ["rifle_quad","monster","lazy","one_game","kid","academy","solo","carry"]:
		c.career_museum.grani_rounds.first[key]={"day":300}
	view.reload()
	assert(view.data.secret_count==8)
	if DisplayServer.get_name()!="headless":
		await create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("user://legends.png")==OK)
	_press(view,"Filter1")
	assert(view.stage.has_node("Cardlazy") and not view.stage.has_node("Cardmagic"))
	_press(view,"Tab0")
	for i in 8: _press(view,"Page"+str(i))
	for i in 13: _press(view,"Tab"+str(i))
	_press(view,"History0")
	_press(view,"Tab6")
	_press(view,"Page1")
	_press(view,"Cardflawless")
	_press(view,"Primary")
	_press(view,"Primary")
	_press(view,"Linkflawless")
	assert(view.selected=="flawless")
	_press(view,"Filter2")
	_press(view,"Cardace")
	_press(view,"Primary")
	_press(view,"Primary")
	assert(c.career_museum.grani_track=="ace")
	_press(view,"Tab0")
	_press(view,"Cardelo3000")
	_press(view,"Primary")
	_press(view,"Primary")
	assert(c.career_museum.grani_pin=="elo3000")
	game.browser_shell.open_site("mail")
	game.browser_shell.open_site("achievements")
	await process_frame
	view=game.page_container.get_node("Grani")
	assert(view.stage.has_node("Linkace") and view.stage.has_node("Linkelo3000"))
	_press(view,"Linkace")
	assert(view.selected=="ace")
	print("PASS: home, all categories, card actions, browser navigation and focus")
	game.queue_free()
	await process_frame
	quit(0)
