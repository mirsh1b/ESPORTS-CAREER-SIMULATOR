extends SceneTree
# Boot a private synthetic slot and open the same native HLTV tab as the player.
var game:Control

func _initialize()->void:
	_run.call_deferred()

func _frames(n:int=3)->void:
	for i in n: await process_frame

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
	root.size=Vector2i(1920,1080) if "--news-1080" in OS.get_cmdline_user_args() else Vector2i(1280,720)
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
	var events:Array=[{"day":100,"id":"qa","text":"Sam added Bob to friends."},{"day":99,"id":"qa","text":"Sam: NAVI → G2"},{"day":98,"id":"qa","text":"Name switched role to RIFLER."}]
	for i in 28:
		events.append({"day":97-i,"id":"qa","text":"News %d"%i})
	c["living_world"]["events"]=events
	c["tournaments"]={"archive":[{"name":"Private QA Cup","tier":"T1","edition":1,"start":96,"teams":["NAVI","G2"],"finished":true,"champion":"NAVI","matches":[{"a":"NAVI","b":"G2","winner":"NAVI","day":100,"a_maps":2,"b_maps":1,"final":true,"maps":[{"map":"MIRAGE","a":13,"b":9},{"map":"NUKE","a":8,"b":13},{"map":"ANCIENT","a":13,"b":4}]}]}],"events":[]}
	var guard:Array=c["living_world"].events.duplicate(true)
	var prefs:Dictionary=game.get("section_preferences")
	prefs["PRO_SCENE"]="T3"
	game.call("_show_page","SCENE")
	await _frames()
	var page:Control=game.get("page_container")
	var nav:=page.find_child("HLTVNav_NEWS",true,false) as Button
	assert(is_instance_valid(nav) and not nav.disabled and nav.is_visible_in_tree())
	nav.pressed.emit()
	await _frames()
	var news=page.find_child("HLTVNews",true,false)
	assert(is_instance_valid(news),"News route did not mount")
	var cup_guard:Dictionary=c.tournaments.duplicate(true)
	assert(news.mode==0 and news.current_rows.size()==25)
	assert(news.data.filtered(5,"","","").size()==1)
	assert(news.data.filtered(6,"","","").size()==33)
	assert(news.data.filtered(1,"","","").size()==1)
	assert(news.data.filtered(4,"","","").size()==1)
	for i in 5:
		var b:=news.find_child("Variant%d"%(i+1),true,false) as Button
		assert(is_instance_valid(b) and b.is_visible_in_tree())
		b.pressed.emit()
		await _frames()
		assert(news.mode==i and not news.cards.is_empty())
		var canvas_size:=root.get_visible_rect().size
		assert(news.search.get_global_rect().end.x<=canvas_size.x,"Horizontal filter clipping")
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			var folder_out:="user://news-live-frames/"
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder_out))
			var shot:=root.get_texture().get_image()
			assert(shot.save_png(folder_out.path_join("%s-%02d.png"%[str(root.size),i+1]))==OK)
		var story:Button=news.cards.values()[0]
		story.pressed.emit()
		await _frames()
		assert(is_instance_valid(news.overlay_title) and not news.overlay_title.text.is_empty())
		news.overlay_close.pressed.emit()
		assert(not is_instance_valid(news.overlay))
	var date_option:=news.date_control as OptionButton
	var day_slot:int=news.date_ids.find("100")
	assert(day_slot>0)
	date_option.select(day_slot)
	date_option.item_selected.emit(day_slot)
	assert(news.current_rows.size()==2)
	for row:Dictionary in news.current_rows: assert(row.day=="100")
	news._reset()
	var query_box:=news.search as LineEdit
	query_box.text="News 17"
	query_box.text_changed.emit(query_box.text)
	assert(news.current_rows.size()==1)
	news._reset()
	var next:=news.find_child("NewsNext",true,false) as Button
	assert(is_instance_valid(next) and not next.disabled)
	next.pressed.emit()
	await _frames()
	assert(news.page==1 and news.current_rows.size()==7)
	news.find_child("Topic5",true,false).pressed.emit()
	assert(news.current_rows.size()==1 and news.current_rows[0].kind=="friend")
	prefs["PRO_SCENE"]="NEWS"
	game.call("_show_page","SCENE")
	await _frames()
	news=page.find_child("HLTVNews",true,false)
	assert(news.mode==4 and news.topic==5)
	news._set_topic(1)
	assert(c["living_world"].events==guard and c.tournaments==cup_guard)
	var match_button:Button=news.cards.values()[0]
	match_button.pressed.emit()
	await _frames()
	var report:=news.find_child("NewsOpenSeries",true,false) as Button
	assert(is_instance_valid(report))
	report.pressed.emit()
	await _frames(5)
	assert(str(game.get("active_page"))=="PRO_STATS")
	var back:=page.find_child("HLTVBack",true,false) as Button
	assert(is_instance_valid(back))
	back.pressed.emit()
	await _frames(5)
	assert(is_instance_valid(page.find_child("HLTVNews",true,false)))
	assert(c["living_world"].events==guard and c.tournaments.archive==cup_guard.archive)
	print("HLTV NEWS LIVE PASS ",root.size," ",DisplayServer.get_name())
	quit()
