extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://darknet_qa_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"player_name":"DarknetQA","elo":1550,"day":12}))
	file.close()
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+30000
	while not game.get("startup_complete") and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(game.get("startup_complete"))
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.size=Vector2i(1280,720)
	await process_frame
	var browser := game.get("browser_shell") as Control
	assert(game.get("browser_state")["order"]==["home"])
	browser.call("open_site","darknet")
	await process_frame
	await process_frame
	assert(game.get("browser_state")["tabs"].has("darknet"))
	assert(game.get("active_page")=="DARKNET" and not game.get("faceit_workspace"))
	var site := game.find_child("DarknetPage",true,false) as Control
	assert(is_instance_valid(site))
	var balance: int=int(game.get("career")["pro_career"]["balance"])
	for key in ["sell","boost","boosters","deals","messages","risks","market"]:
		var button := site.find_child("DarknetNav_"+key,true,false) as Button
		assert(is_instance_valid(button) and not button.disabled)
		button.pressed.emit()
		await process_frame
		assert(site.get("section")==key)
		if "--screenshots" in OS.get_cmdline_user_args() and key in ["boost","boosters","messages","deals","market","sell","risks"]:
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png("res://test-output/darknet_"+key+".png")==OK)
		if key=="boost":
			var work:=site.find_child("DarknetBoostWork",true,false) as Button
			assert(is_instance_valid(work))
			work.pressed.emit()
			await process_frame
			assert(is_instance_valid(site.find_child("DarknetJobSort",true,false)))
			assert(is_instance_valid(site.find_child("DarknetJobEligible",true,false)))
			if "--screenshots" in OS.get_cmdline_user_args():
				await process_frame
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png("res://test-output/darknet_work.png")==OK)
			var duo:=site.find_child("DarknetBoostDuo",true,false) as Button
			assert(is_instance_valid(duo))
			duo.pressed.emit()
			await process_frame
			assert(is_instance_valid(site.find_child("DarknetDuoPanel",true,false)))
			assert(int(game.get("career")["pro_career"]["balance"])==balance)
			if "--screenshots" in OS.get_cmdline_user_args():
				await process_frame
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png("res://test-output/darknet_duo.png")==OK)
			for view in ["partners","history","contract"]:
				var tab:=site.find_child("DarknetDuoView_"+view,true,false) as Button
				assert(is_instance_valid(tab) and not tab.disabled)
				tab.pressed.emit()
				await process_frame
				assert(site.get("duo_view")==view)
				if view=="partners": assert(is_instance_valid(site.find_child("DarknetDuoDirectory",true,false)))
				if view=="history": assert(is_instance_valid(site.find_child("DarknetDuoHistory",true,false)))
				assert(int(game.get("career")["pro_career"]["balance"])==balance)
			var customer:=site.find_child("DarknetBoostCustomer",true,false) as Button
			customer.pressed.emit()
			await process_frame
		if key=="sell":
			var draft := site.find_child("DarknetSaveSale",true,false) as Button
			assert(is_instance_valid(draft) and draft.disabled)
			for checkbox in site.find_children("*","CheckBox",true,false):
				checkbox.button_pressed=true
			assert(not draft.disabled)
			draft.pressed.emit()
			await process_frame
			assert(game.get("career")["darknet_market"]["listings"].has("faceit_you_main"))
			assert(int(game.get("career")["pro_career"]["balance"])==balance)
			var disk_before: Dictionary=saves.call("_read",path)
			assert(not disk_before.get("darknet_market",{}).get("listings",{}).has("faceit_you_main"),"Draft must not write immediately")
			game.set("next_autosave_ms",Time.get_ticks_msec()-1)
			game.call("_periodic_checkpoint")
			assert(saves.call("_finish_autosave",true))
			var disk: Dictionary=saves.call("load_career")
			assert(disk["darknet_market"]["listings"].has("faceit_you_main"))
	browser.call("_address_entered","next-round.local/darknet")
	assert(game.get("active_page")=="DARKNET")
	browser.call("open_site","home")
	assert(game.get("active_page")!="DARKNET")
	browser.call("open_site","darknet")
	assert(game.get("active_page")=="DARKNET")
	print("PASS: darknet browser route, seven tabs, real draft saved, no charge and return navigation")
	game.queue_free()
	await process_frame
	quit()
