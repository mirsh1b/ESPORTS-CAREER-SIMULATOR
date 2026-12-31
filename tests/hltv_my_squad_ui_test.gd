extends SceneTree
## Opt-in native QA. Real menu/isolated legacy slot, real browser routes and GUI
## events. For graphical captures pass -- --squad-frames=/absolute/output.
## Sample match history lives exclusively in this temporary QA career.
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Room=preload("res://scripts/hltv_scene_ui/squad_room.gd")
const Contracts=preload("res://scripts/career_contract_data.gd")
var game:Control
var failed:=false
var out:=""
var graphical:=false
func _initialize()->void:call_deferred("_run")
func check(ok:bool,msg:String)->bool:
	if not ok:
		failed=true
		push_error("SQUAD: "+msg)
		quit(1)
	return ok
func frames(n:int=4)->void:
	for i in n:await process_frame
func wait_node(parent:Node,id:String)->Node:
	var deadline:=Time.get_ticks_msec()+12000
	while is_instance_valid(parent) and Time.get_ticks_msec()<deadline:
		var n:=parent.find_child(id,true,false)
		if is_instance_valid(n) and (not n is CanvasItem or n.is_visible_in_tree()):return n
		await process_frame
	return null
func click(parent:Node,id:String)->bool:
	var b:=await wait_node(parent,id) as Button
	if not check(is_instance_valid(b) and not b.disabled,"Нет доступной кнопки "+id):return false
	b.grab_focus()
	b.pressed.emit()
	await frames()
	return true
func snap(name:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	if not check(frame!=null and not frame.is_empty(),"Нет кадра из Godot"):return
	check(frame.save_png(out.path_join(name+".png"))==OK,"Не удалось записать кадр")
func room()->Room:
	return game.find_child("HLTVMySquad",true,false) as Room
func check_layout()->bool:
	var bar:ScrollBar=game.get("page_scroll").get_h_scroll_bar()
	if not check(not bar.visible,"Горизонтальный скролл"):return false
	return check(not room().members.is_empty() and is_instance_valid(room().find_child("HLTVStartingFive",true,false)),"Пятёрка недоступна")
func pointer(id:String)->bool:
	var b:=await wait_node(game,id) as Button
	if not check(is_instance_valid(b) and not b.disabled,"Недоступна кнопка "+id):return false
	var scroll:ScrollContainer=game.get("page_scroll")
	if scroll.is_ancestor_of(b):
		scroll.ensure_control_visible(b);await frames(3)
	var fired:=[false]
	b.pressed.connect(func():fired[0]=true,CONNECT_ONE_SHOT)
	var pos:=b.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new();move.position=pos;move.global_position=pos
	root.push_input(move,true);await frames(1)
	var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.button_mask=MOUSE_BUTTON_MASK_LEFT
	down.position=pos;down.global_position=pos;down.pressed=true;root.push_input(down,true);await frames(1)
	var up:=down.duplicate() as InputEventMouseButton;up.pressed=false;up.button_mask=0;root.push_input(up,true)
	await frames(5)
	return check(fired[0],"Указатель не нажал "+id)
func open_roster()->bool:
	game.get("browser_shell").call("open_site","scene")
	await frames(5)
	if not await pointer("HLTVNav_ROSTER"):return false
	await frames(6)
	return check(game.get("active_page")=="ROSTER" and is_instance_valid(room()),"Реальный маршрут состава")
func refresh()->void:
	game.call("_show_page","ROSTER");await frames(8)
	game.get("page_scroll").scroll_vertical=0;await frames(2)
func sample(k:int)->Array:
	var rows:Array=[]
	for i in 5:
		rows.append({"day":90+i,"map":["NUKE","MIRAGE","ANCIENT","INFERNO","ANUBIS"][i],"won":(i+k)%3!=0,"kills":12+(i*2+k)%9,"deaths":13+(i+k)%7,"rounds":23,"damage":1300+i*150+k*100,"score":"13:10","profile_match_id":"squad-qa-%d-%d"%[k,i]})
	rows.append({"day":0,"generated_history":true,"won":true,"kills":100,"deaths":1})
	return rows
func official_sample(ids:Array,rival:String)->Dictionary:
	var archive:={"serial":7,"discarded":0,"maps":[]}
	for i in 7:
		var rows:=[]
		for j in 10:
			var own:=j<5
			var id:String=ids[j] if own else "npc_opponent_"+str(j)
			rows.append([id,"Игрок "+str(j),i%2 if own else 1-i%2,15+j,10+j*2,5,1600-40*j,5,14,1.25-.09*j if i>0 else 4.0,"AWP"])
		archive.maps.push_front({"id":i+1,"day":94+i if i>0 else 1,"a":"VRS001" if i%2==0 else rival,"b":rival if i%2==0 else "VRS001",
			"map":"NUKE" if i%2==0 else "MIRAGE","event":"OFFICIAL","tier":"T1","score_a":13,"score_b":7,"rounds":20,"rows":rows})
	return archive

func practice_sample(ids:Array)->Array:
	var history:=[]
	for i in 8:
		var board:=[]
		for j in ids.size():
			if j==4 or (j==3 and i%2==0):continue
			board.append({"id":ids[j],"team":1,"rating":0.95+.12*j,"kills":12+j,"deaths":15,"damage":1200+100*j})
		var result:={"map":"DUST2","our_score":13 if i==7 else 7,"enemy_score":7 if i==7 else 13,"won":i==7,"scoreboard":board}
		var report:=Room.Life.scrim_report(result,1,"VRS042",{"key":"VRS001"},{},20)
		history.push_front({"kind":"SCRIM" if i!=1 else "CUP","day":1 if i==0 else 93+i,"report":report})
	return history

func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--squad-frames="):out=arg.trim_prefix("--squad-frames=")
	if not out.is_empty():
		if not check(out.is_absolute_path() and not out.begins_with("res:") and not out.begins_with("user:"),"Нужна отдельная папка кадров"):return
		DirAccess.make_dir_recursive_absolute(out)
	var saves:=root.get_node("SaveManager")
	var folder:="user://squad_qa_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("none.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var f:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	if not check(f!=null,"Тестовый слот недоступен"):return
	f.store_string(JSON.stringify({"player_name":"Velvet","day":100,"elo":1550}));f.close()
	var menu:Control=load("res://scenes/menu.tscn").instantiate()
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu);current_scene=menu
	var deadline:=Time.get_ticks_msec()+90000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline:await process_frame
	if not check(bool(menu.get("menu_boot_complete")),"Меню не готово"):return
	menu.call("_open_slot",1)
	deadline=Time.get_ticks_msec()+150000
	while current_scene==menu and Time.get_ticks_msec()<deadline:await process_frame
	game=current_scene as Control
	if not check(is_instance_valid(game) and game!=menu and bool(game.get("startup_complete")),"Карьера не загружена"):return
	await preload("res://tests/career_computer.gd").enter(self)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1920,1080)
	await frames()
	var role:Window=game.get("role_choice_window")
	if is_instance_valid(role):
		if not await click(role,"PlayerRoleConfirm"):return
	var career:Dictionary=game.get("career")


	# The site enters the unified ranking, not the retired Teams landing page.
	game.get("browser_shell").call("open_site","scene");await frames(10)
	if not check(game.get("active_page")=="CLUBS" and is_instance_valid(game.find_child("HLTVTeamsDirectory",true,false)) and game.find_child("HLTVNav_SCENE",true,false)==null,"Единый вход HLTV должен открыть рейтинг"):return
	if not await pointer("HLTVNav_ROSTER"):return
	if not check(is_instance_valid(room()),"Переход из рейтинга в состав"):return
	if not await pointer("HLTVNav_CAREER"):return
	if not check(game.get("active_page")=="CAREER","Контракты из навигации состава"):return
	if not await pointer("HLTVNav_ROSTER"):return
	if not check(check_layout() and room().members.size()==1 and game.find_child("HLTVRosterInvite",true,false)==null,"Черновик и блокировка рекрутинга"):return
	await snap("recruiting-1920")
	if not await pointer("HLTVRosterRankings"):return
	if not check(game.get("active_page")=="CLUBS" and is_instance_valid(game.find_child("HLTVTeamsDirectory",true,false)),"Допуск ведёт не к единому рейтингу"):return
	if not await pointer("HLTVNav_ROSTER"):return
	if not await pointer("HLTVRosterApply"):return
	if not check(game.get("active_page")=="CAREER" and game.get_meta("contracts_amateur_section","")=="MIX","Заявка на микс"):return
	career.matches=25
	var state:=Contracts.state(career)
	if not await open_roster():return
	if not await pointer("HLTVRosterInvite"):return
	if not check(game.get_meta("contracts_amateur_section","")=="INVITE","Приглашение не открыто"):return
	state.amateur={"name":"Команда с длинным названием для проверки переноса","roster":["npc_alt_disallowed_qa"],"origin_mix":"squad-qa","matches":2,"wins":1,"titles":0}
	if not await open_roster():return
	if not check(room().active and not room().members[1].item.known and game.find_child("HLTVRosterProfile_2",true,false)==null and game.find_child("HLTVRosterHeroProfile_2",true,false)==null,"Раскрыт скрытый профиль"):return
	if not await pointer("HLTVRosterPromotion"):return
	if not check(game.get_meta("contracts_amateur_section","")=="PROMOTION","Действие пути в Т3"):return
	state.amateur={};state.contract={"tag":"VRS001","tier":"T1","daily":20,"start":2,"end":190,"duration":188,"buyout":1000,"role":"ENTRY"}
	state.bench_since=0
	if not await open_roster():return
	var prev_ids:Array=room().members.map(func(x:Dictionary):return str(x.item.id))
	if not check(prev_ids.size()==5 and "you" in prev_ids,"Нет полной пятёрки с игроком"):return
	for deal in career.club_market.clubs.VRS001.roster:
		deal.signed_day=2
	for i in prev_ids.size():
		var pid:String=prev_ids[i]
		if pid=="you":career.faceit_history=sample(i)
		else:
			var npc:=Accounts.owner(career,pid)
			npc.history=sample(i);npc.matches=55+i*8
	await refresh()
	if not check(room().members.all(func(x):return x.stats.count==0 and x.stats.last_five.is_empty()),"Матчи FACEIT попали в пустой архив HLTV"):return
	var rival:=str(room().fixture.get("opponent","VRS042"))
	career.pro_stats=official_sample(prev_ids,rival)
	var log:={"scrims":7,"history":practice_sample(prev_ids)}
	Room.Life.state(career).teams.VRS001=log
	await refresh()
	var before:=var_to_bytes([state.contract,career.faceit_history,career.pro_stats,log,career.day])
	for size_px:Vector2i in [Vector2i(1920,1080),Vector2i(1280,720),Vector2i(2560,1440),Vector2i(1050,900),Vector2i(760,900)]:
		var anchor:=room().find_child("HLTVRosterContract",true,false) as Button
		anchor.grab_focus()
		root.size=size_px;await frames(13)
		if not check(root.gui_get_focus_owner()!=null and root.gui_get_focus_owner().name=="HLTVRosterContract","Фокус при перестроении"):return
		if not check_layout():return
		for member in room().members:
			var v:Dictionary=member.stats
			var j:=int(member.index)-1
			if not check(v.count==6 and is_equal_approx(v.rating,1.25-.09*j) and v.kd==float(15+j)/(10+2*j) and v.adr==80-2*j and v.winrate==50,"Статистика HLTV за период в клубе: "+str(v)):return
			if not check(v.last_five.size()==5 and v.last_five[0].day==96 and v.last_five[-1].day==100 and v.last_five[-2].score=="7:13" and v.last_five.back().won,"Порядок карт и сторона команды"):return
		if size_px.x==760:
			if not check(room().band==0,"Компактные строки недоступны"):return
			var metrics:=room().find_children("SquadCompactMetric*","Label",true,false)
			if not check(metrics.size()==20,"Не все значения состава отображены"):return
			for item in metrics:
				var l:=item as Label
				if not check(l.size.x+1>=l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x,"Обрезано значение "+l.text):return
		if size_px.x==1050 and not check(room().band==1,"Узкое окно не перестроено"):return
		await snap("squad-%d"%size_px.x)
		if not await pointer("SquadScrims"):return
		var practice:Dictionary=room().members[0].stats
		if not check(room().scrims and practice.count==6 and is_equal_approx(practice.rating,.95) and practice.kd==.8 and practice.adr==60 and roundi(practice.winrate)==83,"Статистика праков за период в клубе"):return
		if not check(practice.last_five.size()==5 and practice.last_five[0].day==96 and practice.last_five[-1].score=="7:13" and not practice.last_five[-1].won,"Форма на праках"):return
		if not check(room().members[3].stats.count==3 and room().members[4].stats.count==0 and not room().members[4].stats.has("rating"),"Пропущенные праки"):return
		if not check_layout():return
		await snap("practice-%d"%size_px.x)
		if room().band>0:
			if not check(room().cards,"Карточки стартовой пятёрки не открылись"):return
			if not await pointer("SquadTable"):return
			if not check(not room().cards and check_layout() and room().scrims and room().members[0].stats==practice,"Смена вида сбросила выбор праков"):return
			if not check(game.find_child("HLTVRosterProfile_2",true,false)!=null,"Нет профиля в таблице состава"):return
			await snap("squad-table-%d"%size_px.x)
			if not await pointer("SquadCards"):return
			if not check(room().cards and check_layout() and room().scrims and room().members[0].stats==practice,"Возврат к карточкам изменил статистику"):return
		if not await pointer("SquadHLTV"):return
		if not check(not room().scrims and room().members[0].stats.rating==1.25,"Возврат к официальной статистике"):return
		print("SQUAD_SIZE ",size_px," band=",room().band," workspace=",room().size)
	root.size=Vector2i(1920,1080);await frames(12)
	for who in ["Coach","Scout"]:
		if not await pointer("SquadTalk"+who):return
		var dialog:=game.get_node_or_null("SquadStaffTalk")
		if not check(dialog!=null and game.active_page=="ROSTER","Отдельное окно штаба "+who):return
		var peer:=str(dialog.staff.id)
		if not check(peer==("npc_staff_24267" if who=="Coach" else "npc_scout_VRS001"),"Контакт штаба"):return
		for topic in [1,2,0]:
			if not await pointer("StaffTopic"+str(topic)):return
			if not check(dialog.answer.get_child_count()>0 and dialog.topics[topic].button_pressed,"Ответ штаба"):return
			await snap("staff-%s-%d"%[who,topic])
		if not await pointer("StaffLink"):return
		if not check(game.active_page=="SOCIAL" and game.social_tab=="LINK_DM" and game.link_dm_peer==peer,"Маршрут LINK "+who):return
		if not await open_roster():return
	if not await pointer("SquadScrims"):return
	if not await pointer("SquadTalkCoach"):return
	var review:=game.get_node("SquadStaffTalk")
	if not check(review.practice and review.personal.last_five.back().map=="DUST2","Разбор прака у тренера"):return
	await snap("staff-practice")
	if not await pointer("StaffTopic1"):return
	if not await pointer("StaffClose"):return
	if not await pointer("SquadHLTV"):return
	if not check(game.get_node_or_null("SquadStaffTalk")==null and game.active_page=="ROSTER","Закрытие окна штаба"):return
	if not await pointer("HLTVRosterHeroProfile_2"):return
	var profile:=str(game.get("profile_id"))
	var pending:Dictionary=game.get_meta("pending_faceit_profile",{})
	if not check(profile==prev_ids[1] or str(pending.get("id",""))==prev_ids[1],"Профиль игрока"):return
	if not await open_roster():return
	var expected_rival:=str(room().fixture.get("opponent",""))
	if not expected_rival.is_empty():
		if not await pointer("HLTVSquadOpponent"):return
		if not check(game.get("active_page")=="CLUBS" and game.get_meta("club_focus_tag","")==expected_rival,"Маршрут соперника"):return
		if not await open_roster():return
	if not await pointer("ClubScheduleDetails"):return
	if not check(game.get("active_page")=="CLUBS" and game.get_meta("ClubHubView",0)==5,"Маршрут к расписанию"):return
	if not await open_roster():return
	if not await pointer("HLTVRosterContract"):return
	if not check(game.get("active_page")=="CAREER" and game.get_meta("cyber_career_tab","")=="DYNAMICS" and game.get_meta("CareerDynamicsViews",-1)==0,"Маршрут к контракту"):return
	if not check(before==var_to_bytes([state.contract,career.faceit_history,career.pro_stats,log,career.day]),"Изменилась карьера из-за просмотра"):return
	state.bench_since=90
	if not await open_roster():return
	if not check(room().benched and not room().members.any(func(x:Dictionary):return x.item.id=="you"),"Запас ошибочно выдан за основу"):return
	print("PASS: HLTV / scrims, five sizes, coach and scout topics, LINK routes, starter/bench, amateur privacy, no clock/contract/history changes")
	game.queue_free();await frames();saves.call("leave_slot");saves.call("delete_slot",1);quit()
