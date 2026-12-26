extends SceneTree

const Accounts = preload("res://scripts/faceit_accounts.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://picker_probe_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"PickerProbe","elo":1550,"day":12}))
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
	var role = game.find_child("PlayerRoleChoice",true,false)
	if is_instance_valid(role):
		role.find_child("PlayerRoleConfirm",true,false).pressed.emit()
		await process_frame
	var c: Dictionary=game.career

	var s := Accounts.state(c)
	c.player_portrait=24
	c.elo=903
	c.matches=48
	c.faceit_history = [{"kills":99,"deaths":1,"won":true,"rounds":21,"damage":5000}]
	for n in 20:
		c.faceit_history.append({"kills":18,"deaths":15,"won":n%5 in [0,2,3],"rounds":20,"damage":1640,"headshots":9,"rating":1.14})
	c.stats_totals={"kills":86,"deaths":100}
	s.own.main.name="PickerProbe"
	s.own.main.avatar_portrait=24
	s.own.main.avatar_choice=-1
	c.pro_career.balance=0
	game.faceit_login_required=true
	game.browser_shell.open_site("faceit")
	await check_layout(game,"single")
	root.size=Vector2i(1920,1080)
	await check_layout(game,"hd")
	var picker=game.find_child("FaceitAccountPicker",true,false)
	assert(picker.find_child("FaceitRegisterAccount",true,false).disabled)
	assert(picker.find_child("FaceitLogin_main",true,false).visible)
	var reg = picker.find_child("FaceitRegistrationPanel",true,false)
	assert(not reg.is_visible_in_tree())
	picker.find_child("FaceitPick2",true,false).pressed.emit()
	assert(reg.is_visible_in_tree() and not picker.find_child("FaceitSlot_main",true,false).visible)
	assert(picker.find_child("FaceitRegistrationName",true,false).get_meta("picker_slot")==2)
	c.pro_career.balance=500
	picker.refresh()
	var entry = picker.find_child("FaceitRegistrationName",true,false)
	entry.text="RetainNick"
	picker.find_child("FaceitPick1",true,false).pressed.emit()
	assert(not reg.is_visible_in_tree() and picker.find_child("FaceitSlot_main",true,false).visible)
	picker.find_child("FaceitPick3",true,false).pressed.emit()
	assert(entry.text=="RetainNick" and entry.get_meta("picker_slot")==3)
	assert(Accounts.active_id(c)=="main" and c.pro_career.balance==500)
	s.own["alt_1"]={"name":"Trader","account_uid":"sell","data":Accounts._fresh(),"created":1,"pin_digest":"test"}
	s.own.alt_1.data.faceit_history = [{"kills":14,"deaths":7,"rounds":14,"damage":980,"won":false,"headshots":7,"rating":1.01}]
	for n in [3,4]:
		s.own["alt_%d"%n]={"name":"Player%d"%n,"account_uid":"owned%d"%n,"data":Accounts._fresh(),"created":1}
	c.darknet_market={"listings":{"sell":{"seller":"you","price":1500}}}
	c.darknet_service={"npc_clients":{"you":"npc_0994"}}
	game._show_page("FACEIT")
	await check_layout(game,"reserved")
	assert(game.find_child("FaceitPick5",true,false).disabled)
	assert(Accounts.free_slots(c)==0)
	game.find_child("FaceitPick2",true,false).pressed.emit()
	assert(game.find_child("FaceitSlot_alt_1",true,false).is_visible_in_tree())
	assert(not game.find_child("FaceitSlot_main",true,false).is_visible_in_tree())
	assert(Accounts.active_id(c)=="main")
	assert(game.find_child("FaceitRegisterAccount",true,false).disabled)
	assert(not Accounts.create(c,"ReservedQA") and c.pro_career.balance==500)
	var protected_slot = game.find_child("FaceitSlot_alt_1",true,false)
	var pin := protected_slot.find_children("*","LineEdit",true,false)[0] as LineEdit
	assert(pin.secret and pin.max_length==8)
	assert(not Accounts.sign_in(c,"alt_1","1234"))
	var primary = game.find_child("FaceitRecent_main",true,false)
	var other = game.find_child("FaceitRecent_alt_1",true,false)
	assert(primary.find_child("Sample",true,false).text=="20 / 20")
	assert(other.find_child("Sample",true,false).text=="1 / 20")
	for i in 6:
		assert(primary.find_child("RecentValue%d"%i,true,false).text==["82,0","1,20","60%","50%","18,0","1,14"][i])
	assert(other.find_child("RecentValue0",true,false).text=="70,0")
	assert(other.find_child("RecentValue1",true,false).text=="2,00")
	c.darknet_service.npc_clients.clear()
	s.own["alt_2"]={"name":"Temporary","account_uid":"loan","data":Accounts._fresh(),"created":1,"locked":true,"darknet_contract":true}
	s.own.alt_2.data.elo=4201
	c.darknet_service.active={"kind":"BOOST","slot":"alt_2","uid":"loan"}
	game._show_page("FACEIT")
	await check_layout(game,"full")
	assert(s.own.size()==5 and not Accounts.create(c,"SixthQA"))
	for n in range(1,6):
		game.find_child("FaceitPick%d"%n,true,false).pressed.emit()
		assert(game.find_child("FaceitSlot_"+Accounts.picker_slots(c)[n-1],true,false).is_visible_in_tree())
	await check_layout(game,"boost")
	root.size=Vector2i(1280,720)
	await check_layout(game,"boost720")
	game.find_child("FaceitPick2",true,false).pressed.emit()
	assert(game.find_child("FaceitRecent_alt_2",true,false).find_child("Sample",true,false).text=="0 / 20")
	assert(game.find_child("FaceitDelete_alt_2",true,false).disabled)
	assert(not game.find_child("FaceitLogin_alt_2",true,false).disabled)
	var menu = game.find_child("FaceitOptions_alt_1",true,false)
	menu.button_pressed=true
	assert(game.find_child("FaceitDelete_alt_1",true,false).visible)
	assert(not Accounts.delete_owned(c,"alt_2"))
	game.match_busy=true
	game._show_page("FACEIT")
	assert(game.find_child("FaceitLogin_main",true,false).disabled)
	game.match_busy=false
	c.darknet_service.active.clear()
	s.own.erase("alt_3")
	s.own.erase("alt_4")
	s.own.erase("alt_2")
	s.own.erase("alt_1")
	game._show_page("FACEIT")
	await check_layout(game,"funded")
	assert(not game.find_child("FaceitRegisterAccount",true,false).disabled)
	game.find_child("FaceitLogin_main",true,false).pressed.emit()
	for i in 12: await process_frame
	assert(not game.faceit_login_required and game.faceit_tab=="PLAY")
	game._set_faceit_tab("ACCOUNTS")
	await check_layout(game,"signed")
	assert(game.find_child("FaceitSignOut",true,false)!=null)
	game.find_child("FaceitSignOut",true,false).pressed.emit()
	for i in 10: await process_frame
	s=Accounts.state(c)
	# Simulate a v5 save after selling the last account. The transfer itself is covered in darknet_trade_test.
	s.own.clear()
	s.active=""
	s.signed_in=false
	s.account_schema_v5=true
	game._show_page("FACEIT")
	await check_layout(game,"empty")
	assert(s.own.is_empty() and not game.find_child("FaceitLogin_main",true,false))
	var cash = c.pro_career.balance
	game.find_child("FaceitPick5",true,false).pressed.emit()
	game.find_child("FaceitRegistrationName",true,false).text="FreshQA256"
	game.find_child("FaceitRegisterAccount",true,false).pressed.emit()
	for i in 12: await process_frame
	assert(Accounts.signed_in(c) and Accounts.state(c).own.size()==1)
	assert(Accounts.nickname(c)=="FreshQA256" and c.pro_career.balance==cash-100)
	assert(Accounts.picker_slots(c)[4]==Accounts.active_id(c))
	print("PASS picker states and paid reentry")
	game.queue_free()
	await process_frame
	root.get_node("Soundtrack").shutdown()
	await create_timer(0.3).timeout
	quit()

func check_layout(game: Control, tag: String) -> void:
	for i in 12: await process_frame
	var page: Control = game.get("page_container")
	var defects := preload("res://scripts/interface_ui.gd").layout_defects(page)
	assert(defects.is_empty(),str(defects))
	assert(page.size.x <= game.get_viewport_rect().size.x)
	print("PASS picker ",tag)
