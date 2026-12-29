extends SceneTree
## Opt-in short test: disposable career, live matchmaking and a real settled result.
const Layout=preload("res://scripts/faceit_ui/lobby.gd")
var game:Control
var out:=""
func _initialize()->void:call_deferred("_run")
func need(v:bool,msg:String)->bool:
	if not v:push_error("FACEIT UI: "+msg);quit(1)
	return v
func frames(n:int=4)->void:
	for i in n:await process_frame
func shoot(key:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	need(root.get_texture().get_image().save_png(out.path_join(key+".png"))==OK,"Кадр не записан")
func press(id:String,native:bool=false)->bool:
	var b:=game.find_child(id,true,false) as Button
	if not need(is_instance_valid(b) and not b.disabled and b.is_visible_in_tree(),"Недоступна кнопка "+id):return false
	var scroll:=game.get("page_scroll") as ScrollContainer
	if scroll.is_ancestor_of(b):scroll.ensure_control_visible(b);await frames()
	if native and "--native-pointer" in OS.get_cmdline_user_args():
		var fired:=[false]
		b.pressed.connect(func():fired[0]=true,CONNECT_ONE_SHOT)
		var p:=Vector2(root.position)+root.get_stretch_transform()*b.get_global_rect().get_center()
		print("NATIVE POINTER %d %d"%[roundi(p.x),roundi(p.y)])
		var end:=Time.get_ticks_msec()+6000
		while not fired[0] and Time.get_ticks_msec()<end:await process_frame
		if not need(fired[0],"Нет физического клика "+id):return false
	else:b.pressed.emit()
	await frames()
	return true
func _run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frames="):out=a.trim_prefix("--frames=")
	if not out.is_empty():
		if not need(out.is_absolute_path() and not out.begins_with("res:") and not out.begins_with("user:"),"Папка вне проекта"):return
		DirAccess.make_dir_recursive_absolute(out)
	# No real player data and no live service: a local seeded simulation in a separate save.
	var saves:=root.get_node("SaveManager")
	var folder:="user://faceit_surfaces_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder);saves.set("legacy_path",folder.path_join("none.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var f:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	if not need(f!=null,"Временный слот"):return
	f.store_string(JSON.stringify({"player_name":"FaceitQA","day":12,"elo":1550,"calendar":{"minute":1140,"energy":100}}));f.close()
	var menu:Control=load("res://scenes/menu.tscn").instantiate()
	menu.set("settings_path",folder.path_join("settings.cfg"));menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu);current_scene=menu
	var until:=Time.get_ticks_msec()+120000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<until:await process_frame
	if not need(bool(menu.get("menu_boot_complete")),"Стартовое меню"):return
	menu.call("_open_slot",1)
	while current_scene==menu and Time.get_ticks_msec()<until:await process_frame
	game=current_scene as Control
	if not need(game!=null and game!=menu and bool(game.get("startup_complete")),"Загрузка карьеры"):return
	await preload("res://tests/career_computer.gd").enter(self)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1920,1080);await frames()
	var role:Window=game.get("role_choice_window")
	if is_instance_valid(role):
		var ok:=role.find_child("PlayerRoleConfirm",true,false) as Button
		if not need(ok!=null,"Выбор роли"):return
		ok.pressed.emit();await frames()
	game.get("browser_shell").open_site("faceit");await frames()
	if not await press("FaceitLogin_main"):return
	var party:Array=game.get("party_ids")
	var c:Dictionary=game.get("career")
	# Seed only the disposable player's recent form to check actual numbers and tilt ink
	# alongside unavailable stats in the other rows, then play and settle a real match.
	c.matches=4
	c.faceit_history=[]
	for i in 4:c.faceit_history.append({"day":i+3,"map":"MIRAGE","won":i==0,"kills":18,"deaths":15,"headshots":9,"rounds":24,"damage":1680,"rating":1.10})
	game.call("_show_page","FACEIT");await frames()
	var initial_count:=int(c.matches)
	var slots:=game.find_child("FaceitPartySlots",true,false) as Control
	if not need(slots!=null and slots.get_child_count()==5 and party.is_empty(),"Пустая пятёрка"):return
	for i in [0,4]:
		if not need(slots.find_child("FaceitLockedSlot%d"%i,true,false)!=null and slots.find_child("FaceitEmptySlot%d"%i,true,false)==null,"Крайнее место закрыто"):return
	if not need(Layout._party_seats(["a","b"],3)==[null,"a","you","b",null] and Layout._party_seats([],5)==["","","you","",""] and Layout._party_seats(["a","b","c","d"],5)==["c","a","you","b","d"],"Лимиты и порядок мест"):return
	var map_info:=game.find_child("FaceitMap_MIRAGE",true,false).find_child("MapPreference",true,false) as Label
	if not need(map_info.is_visible_in_tree() and map_info.text=="4 игры · 25% побед","Выборка из последних матчей на карте"):return
	game.page_scroll.ensure_control_visible(slots);await frames()
	await shoot("FACEIT-party-1-of-3")
	for i in [1,3]:
		if not await press("FaceitEmptySlot%d"%i,true):return
		if not need(game.get("active_page")=="SOCIAL","Приглашение не открыло друзей"):return
		if not await press("FaceitNavPLAY"):return
	var friends:Array=c.faceit_social.friends
	if not need(friends.size()>=2,"Тестовый состав"):return
	for i in 2:
		party.append(friends[i])
		game.call("_show_page","FACEIT");await frames()
		var roster:=game.find_child("FaceitPartySlots",true,false)
		var member_slot:=roster.find_child("FaceitPartySlot%d"%[1,3][i],true,false)
		if not need(member_slot.find_child("FaceitPartyPortrait",true,false).get_meta("profile_id")==friends[i] and party==friends.slice(0,i+1),"Личность/порядок состава"):return
	if not await press("FaceitRemoveParty_"+str(friends[1])):return
	if not need(party.size()==1 and party[0]==friends[0],"Удалён другой игрок"):return
	if not await press("FaceitRemoveParty_"+str(friends[0])):return
	game.set("match_pacing_scale",0.02)
	game.call("_run_match")
	until=Time.get_ticks_msec()+50000
	while game.get("pending_lobby").is_empty() and Time.get_ticks_msec()<until:await process_frame
	if not need(not game.get("pending_lobby").is_empty(),"Матч не найден"):return
	game.call("_accept_match");await frames()
	if not await press("ConfirmMatchRoles"):return
	if bool(game.get("match_busy")):game.call("_simulate_remaining")
	until=Time.get_ticks_msec()+100000
	while bool(game.get("match_busy")) and Time.get_ticks_msec()<until:await process_frame
	if not need(not bool(game.get("match_busy")) and int(c.matches)==initial_count+1 and not c.get("last_match",{}).is_empty(),"Матч не завершился и не был учтён"):return
	if not await press("PageSection_OVERVIEW",true):return
	var overview:=game.find_child("FaceitRoomOverview",true,false) as Control
	if not need(overview!=null and overview.is_visible_in_tree(),"Составы матча"):return
	var cards:=overview.find_children("MatchroomCompactPlayer*","PanelContainer",true,false)
	if not need(cards.size()==10,"Десять карточек матча"):return
	var own_count:=0
	var totals: Dictionary={}
	for row in game.room_result.scoreboard:
		totals[str(row.id)]="%d / %d / %d"%[int(row.kills),int(row.deaths),int(row.assists)]
	for card:PanelContainer in cards:
		var nick:=card.find_child("MatchroomProfile",true,false) as Button
		if not need(nick!=null and not nick.disabled,"Профиль участника"):return
		var own:bool=nick.get_meta("profile_id")=="you"
		var tally:=card.find_child("MatchroomKDA",true,false) as Label
		if not need(tally!=null and tally.text==totals[str(nick.get_meta("profile_id"))],"Счётчик игрока не совпадает с таблицей"):return
		own_count+=int(own)
		if own and not need(card.find_child("TiltBadge",true,false)!=null,"Предупреждение о текущей серии поражений не отображено"):return
		if own:
			var kd:=card.find_child("MatchroomKD",true,false) as Label
			if not need(kd.text=="1.20" and kd.get_theme_color("font_color")==preload("res://scripts/faceit_form_strip.gd").HIGH,"K/D до матча"):return
			var form:=card.find_child("FaceitFormStrip",true,false)
			if not need(form.entries.size()==4 and form.entries[0].won and not form.entries[3].won,"Форма до матча"):return
			var has_winrate:=false
			for label:Label in card.find_children("*","Label",true,false):
				if label.text=="25%":has_winrate=true
			if not need(has_winrate,"Доля побед до матча потерялась"):return
		var skin:=card.get_theme_stylebox("panel") as StyleBoxFlat
		if not need(skin.bg_color.is_equal_approx(Color("#232326") if own else Color("#1b1b1d")),"Неверная итоговая поверхность"):return
	if not need(own_count==1,"Своя строка"):return
	game.page_scroll.scroll_vertical=0;await frames();await shoot("FACEIT-match-1920")
	for tab in ["BOARD","EVENTS","CHAT","STATS","OVERVIEW"]:
		if not await press("PageSection_"+tab,true):return
		if not need(game.get("section_preferences").get("MATCH")==tab,"Соседняя вкладка не переключилась"):return
	root.size=Vector2i(1280,720);await frames(12)
	await shoot("FACEIT-match-1280")
	if not await press("RoomBack"):return
	if not need(not bool(game.get("room_open")),"Возврат к поиску"):return
	print("PASS FACEIT surfaces: two real invite sides; solo/duo/trio; cap-5 projection; real completed match, 10 graphite cards, adjacent tabs, 1920/1280")
	game.queue_free();await frames();saves.call("leave_slot");saves.call("delete_slot",1);quit()
