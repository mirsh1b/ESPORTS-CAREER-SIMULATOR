extends SceneTree
# Bounded synthetic cup fixture, never a simulation. All interactions run
# through the actual career browser and the normal AIM HUB view.
const Aim=preload("res://scripts/aim_hub.gd")
const Cards=preload("res://scripts/aim_hub_ui/cup_cards.gd")
const Map=preload("res://scripts/aim_hub_ui/cup_map_view.gd")
var game:Control
var shots:=""
var checks:=0
var external_pointer:=false
func _initialize()->void:_run.call_deferred()
func frames(n:=4)->void:
	for i in range(n):await process_frame
func check(ok:bool,why:String)->bool:
	checks+=1
	if not ok:push_error("AIM MAP: "+why);quit(1)
	return ok
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless" or shots.is_empty():return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join(name+".png"))==OK,"Не сохранён кадр")
func click(control:Button)->void:
	if DisplayServer.get_name()=="headless":control.pressed.emit();await frames();return
	# Local viewport coordinates go to push_input(..., true). The OS driver
	# uses the window stretch exactly once if run by an XTest QA harness.
	var ancestor:=control.get_parent()
	while is_instance_valid(ancestor):
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(control);await frames(2)
		ancestor=ancestor.get_parent()
	var pos:=control.get_global_rect().get_center()
	if external_pointer:
		var physical:=root.get_stretch_transform()*pos+Vector2(root.position)
		for op in ["hover","click"]:
			var cursor:=shots.path_join("pointer_request.json")
			var file:=FileAccess.open(cursor,FileAccess.WRITE)
			file.store_string(JSON.stringify({"op":op,"where":[roundi(physical.x),roundi(physical.y)],"key":str(control.name)}));file.close()
			var until:=Time.get_ticks_msec()+5000
			while FileAccess.file_exists(cursor) and Time.get_ticks_msec()<until:await process_frame
			if not check(not FileAccess.file_exists(cursor),"Нет ответа на физическое нажатие"):return
			await frames(3)
		return
	root.warp_mouse(pos)
	var m:=InputEventMouseMotion.new();m.position=pos;m.global_position=pos;root.push_input(m,true)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(e,true);await frames(1)
	await frames(5)
func _fixture(c:Dictionary,size_n:int,as_player:bool)->Dictionary:
	var roster:Array=[]
	for i in range(size_n):roster.append(str(c.faceit_players[i].id))
	if as_player:roster[0]="you"
	# One real vacant slot and one explicitly recorded forfeit; later
	# unknown opponents are still unknown, not automatically a bye.
	roster[size_n-1]=""
	if size_n==64:
		# 55 observed entries and nine real byes; describe them, never simulate them.
		for index in range(47,64,2):roster[index]=""
	var entries:Array=roster.filter(func(id):return id!="")
	var reg:Dictionary=Aim._new_registration(c,int(c.day),{16:0,32:1,64:2}.get(size_n,0))
	var results:Array=[]
	for i in range(size_n>>1):
		var a:=str(roster[2*i]);var b:=str(roster[2*i+1])
		var empty:=b.is_empty()
		results.append({"stage":0,"a":a,"b":b,"winner":a,"score":"—:—" if empty else "13:8","rounds":[],"bye":empty,"best_of":1})
	var real:= {"id":reg.id,"capacity":size_n,"mode":reg.mode,"status":"ACTIVE","roster":roster,"results":results,"stage":1,
		"clock_slots":[{"a":roster[0],"b":roster[2],"winner":roster[0],"score":"—:—","forfeit":true,"stage":1,"best_of":1}],"next_round_at":(int(c.day)-1)*1440+1400}
	reg.merge({"status":"STARTED","roster":entries,"queue_ready":true,"bracket":real},true)
	var hub:=Aim.state(c);hub.daily_cup_day=c.day;hub.cup={}
	for id in entries:
		if Aim.entry_fee(reg)>0:
			Aim._cup_wallet(c,id)["balance"]=100
			assert(Aim._charge_entry(c,reg,id))
	if Aim.entry_fee(reg)>0:
		reg.pooled_prizes=true;reg.locked_pool=Aim.collected_fees(reg)
	if size_n==64:
		var slots:Array=[];slots.resize(16)
		for i in range(16):slots[i]={}
		slots[7]={"a":roster[28],"b":roster[30],"winner":roster[28],"score":"—:—","forfeit":true,"stage":1,"best_of":1}
		real.clock_slots=slots
	if size_n!=64:hub.daily_cups=[reg]
	else:
		var list:Array=[]
		for i in 2:
			var side:=Aim._new_registration(c,c.day,i)
			side.status="STARTED";side.queue_ready=true
			side.roster=entries.slice(0,15 if i==0 else 14)
			for id in side.roster:
				Aim._cup_wallet(c,id)["balance"]=100
				assert(Aim._charge_entry(c,side,id))
			if Aim.entry_fee(side)>0:
				side.pooled_prizes=true;side.locked_pool=Aim.collected_fees(side)
			list.append(side)
		list.append(reg);hub.daily_cups=list
	return reg
func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):shots=arg.trim_prefix("--frames=")
		if arg.begins_with("--shots="):shots=arg.trim_prefix("--shots=")
		if arg=="--os-pointer":external_pointer=true
	if not shots.is_empty():
		if not check(shots.is_absolute_path() and not shots.begins_with("res:") and not shots.begins_with("user:"),"Неверный путь кадров"):return
		DirAccess.make_dir_recursive_absolute(shots)
	var s:=root.get_node("SaveManager")
	var path:="user://aim_map_%d.json"%Time.get_ticks_usec()
	s.set("save_path",path)
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"player_name":"MapPilot","elo":1550,"day":223,"role_choice_confirmed":true,"preferred_role":"ENTRY"}));f.close()
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1920,1080)
	game=load("res://scenes/main.tscn").instantiate();game.set("preferences_path",path+".cfg");root.add_child(game)
	var limit:=Time.get_ticks_msec()+90000
	while not game.startup_finished and Time.get_ticks_msec()<limit:await process_frame
	if not check(game.startup_complete,"Карьера не стартовала"):return
	game.clock_running=false;game.call("_set_ui_preferences","ru",1.,false,false);await frames(4)
	var c:Dictionary=game.career;var day:int=c.day
	game.browser_shell.open_site("aim");await frames(3)
	var tab:=game.page_container.find_child("AimTabCUPS",true,false) as Button
	if not check(tab!=null,"Нет вкладки Кубки"):return
	await click(tab)
	for n in [16,32,64]:
		var reg:=_fixture(c,n,n==32);game.aim_cup_id=reg.id
		game.call("_show_page","AIM");await frames(6)
		var m:=game.page_container.find_child("AimCupBracket",true,false) as Map
		if not check(m!=null and m.stages.size()==Aim.rounds_for(n),"Нет реальной сетки %d"%n):return
		var ledger:=JSON.stringify(reg.bracket)
		var initial:=m.selected
		var card:=m.board.get_node("AimMatch_%d_%d"%[m.stage,m.branch*4]) as Control
		await click(card.find_child("AimInspectMatch",true,false))
		if not check(m.selected==Vector2i(m.stage,m.branch*4),"Не открылась выбранная пара"):return
		m.index_map.branch_requested.emit(0,0);await frames(3)
		await click(m.forward)
		if not check(m.branch==1 and m.board.first_pair==4 and m.board.get_node_or_null("AimMatch_0_4")!=null,"Открылась не та ветвь"):return
		var inspector:=m.context.find_child("AimMatchInspector",true,false)
		if not check(is_instance_valid(inspector),"Нет данных пары"):return
		var info:=m.context.find_child("AimMapDetails",true,false) as Button
		await click(info)
		if not check(is_instance_valid(m.detail_window) and m.detail_window.visible,"Нет детального протокола"):return
		if not check(m.detail_window.size.y<600,"Окно матча слишком высокое"):return
		var cross:=m.detail_window.find_children("*","Button",true,false).filter(func(b):return b.text=="×")
		if not check(cross.size()==1,"Нет кнопки закрытия матча"):return
		cross[0].pressed.emit()
		await frames()
		if not check(not is_instance_valid(m.detail_window),"После закрытия осталось пустое окно"):return
		var my:=game.page_container.find_child("AimSideMyMatch",true,false) as Button
		if not check(my!=null and my.disabled==(n!=32),"Доступ к чужому матчу"):return
		if n==32:
			await click(my)
			if not check(m.selected==initial or m.stages[m.selected.x][m.selected.y].get("a","")=="you","Не найден собственный матч"):return
		if n==64:
			if not check(Aim.prize_pool(reg)==275,"Фонд должен браться из 55 реальных взносов"):return
			m.index_map.branch_requested.emit(1,1);await frames(3)
			var target:=m.board.get_node("AimMatch_1_7") as Control
			await click(target.find_child("AimInspectMatch",true,false))
			if not check(m.selected==Vector2i(1,7),"Не выбран матч 08"):return
			if not check(m.stages[1][7].get("forfeit",false) and m.stages[2][3].b==m.stages[1][7].winner,"Победитель неявки не попал в следующую пару"):return
			var before_instance:=target.get_instance_id()
			var in_career:Dictionary=c.aim_hub.npc_stats.get(reg.roster[0],{})
			in_career["played"]=int(in_career.get("played",0))+1
			c.aim_hub.npc_stats[reg.roster[0]]=in_career
			preload("res://scripts/aim_hub_ui/cups.gd").refresh_cups(game);await frames(4)
			m=game.page_container.find_child("AimCupBracket",true,false)
			target=m.board.get_node("AimMatch_1_7") as Control
			if not check(m.selected==Vector2i(1,7) and target.get_instance_id()==before_instance,"Обновление сбросило неизменённый матч"):return
			game.page_scroll.scroll_vertical=0;await frames(3)
			var first_tab:=game.page_container.find_child("AimCupSection0",true,false) as Button
			var last_tab:=game.page_container.find_child("AimCupSection2",true,false) as Button
			if not check(absf(first_tab.global_position.y-last_tab.global_position.y)<3.,"Вкладки на широком экране сложились столбиком"):return
			var caption:=m.find_child("AimMapCaption",true,false) as Control
			if not check(caption.size.x>=140 and (m.find_child("AimMapOverview",true,false) as Button).size.x>=105,"Подписи обзора не читаются"):return
			await shot("aim-map-1920")
			for extent in [Vector2i(1280,720),Vector2i(900,900),Vector2i(2560,1440)]:
				root.size=extent;await frames(8)
				m=game.page_container.find_child("AimCupBracket",true,false)
				if extent.x==900:
					await frames(2)
					var example:=m.board.get_node("AimMatch_1_7").find_child("NicknameLink*",true,false) as Button
					print("AIM MAP NARROW ",root.size," · ",m.compact," · ",example.get_theme_font_size("font_size")," px · ",m.board.card_h)
					if not check(m.compact and example.get_theme_font_size("font_size")>=28 and m.board.card_h>=150,"Мелкие карточки при узком окне"):return
				await shot("aim-map-%d"%extent.x)
			root.size=Vector2i(1920,1080);await frames(4)
			m=game.page_container.find_child("AimCupBracket",true,false)
			if not check(m!=null and m.selected==Vector2i(1,7) and m.branch==1,"Размер окна изменил выбор"):return
			target=m.board.get_node("AimMatch_1_7") as Control
			var who:=target.find_child("NicknameLink*",true,false) as Button
			if not check(who!=null,"Нет профиля игрока прямо в сетке"):return
			var id:=str(who.get_meta("profile_id",""))
			await click(who)
			if not check(game.aim_tab=="PROFILES" and str(game.page_container.find_child("AimPlatformProfile",true,false).get_meta("profile_id",""))==id,"Не тот соперник"):return
			await click(game.page_container.find_child("AimProfileBack",true,false))
			m=game.page_container.find_child("AimCupBracket",true,false)
			if not check(m!=null and m.selected==Vector2i(1,7) and m.branch==1,"Потерян выбранный матч при возврате"):return
		if not check(JSON.stringify(reg.bracket)==ledger and int(c.day)==day,"Изменены данные сетки или день"):return
		if n==64:
			var archive:Dictionary=reg.bracket.duplicate(true)
			archive.clock_slots=[];archive.results=[]
			for stage_i in range(Aim.rounds_for(n)):
				var bracket_rows:=Cards.cup_pairs(archive)
				for pair:Dictionary in bracket_rows[stage_i]:
					var result:=pair.duplicate();result.winner=pair.a if not str(pair.a).is_empty() else pair.b
					result.bye=str(pair.b).is_empty() or str(pair.a).is_empty()
					result.score="—:—" if result.bye else "13:8"
					if stage_i==Aim.rounds_for(n)-1:
						result.best_of=3;result.score="2:1"
						result.maps=[{"our_score":13,"enemy_score":8,"rounds":[0]},{"our_score":9,"enemy_score":13,"rounds":[1]},{"our_score":13,"enemy_score":4,"rounds":[0]}]
						archive.champion=result.winner
					archive.results.append(result)
			archive.status="FINISHED";archive.stage=Aim.rounds_for(n)-1;reg.status="FINISHED";reg.bracket=archive
			preload("res://scripts/aim_hub_ui/cups.gd").refresh_cups(game);await frames(4)
			m=game.page_container.find_child("AimCupBracket",true,false)
			var last:=Aim.rounds_for(n)-1
			await click(m.directory.find_child("AimMapStage%d"%last,true,false))
			if not check(m.live.text=="ИТОГИ" and m.stage==last and m.stages[last][0].maps.size()==3,"Формат архивного финала"):return
			var award:=game.page_container.find_child("AimCupChampionPrize",true,false) as Label
			if not check(award!=null and award.text=="$220","Приз чемпиона не совпал с зафиксированным фондом регистрации"):return
			await shot("aim-map-final")
			await click(m.context.find_child("AimMapDetails",true,false))
			if not check(is_instance_valid(m.detail_window) and m.detail_window.visible,"Нет сохранённых карт финала"):return
			if not check(m.detail_window.find_children("*","Label",true,false).any(func(l):return l.text.contains("Карта 3")),"Не показана третья карта"):return
			m.detail_window.hide();m.detail_window.queue_free();await frames()
	print("PASS: native AIM Cup Map · 16/32/64 · bracket, selection, wins/byes, My Match, player and return · ",checks," checks")
	game.queue_free();await frames(4);quit()
