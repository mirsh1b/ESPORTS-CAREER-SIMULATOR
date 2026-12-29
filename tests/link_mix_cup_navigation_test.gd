extends SceneTree
## Short opt-in: menu → synthetic slot → LINK group → literal tournament-name link → exact HLTV bracket.
const Ref=preload("res://scripts/link_mix_cup_reference.gd")
const Format=preload("res://scripts/amateur_format.gd")
const Ballot=preload("res://scripts/mix_ballot.gd")
const G=preload("res://scripts/link_group_store.gd")
const C=preload("res://scripts/link_channel_store.gd")
var game:Control
var out:=""
func _initialize()->void:_run.call_deferred()
func check(ok:bool,msg:String)->bool:
	if not ok:push_error("LINK CUP: "+msg);quit(1)
	return ok
func frames(n:int=4)->void:
	for j in n:await process_frame
func snap(id:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(id+".png"))==OK,"Не записан кадр")
func _event(start:int,old:bool)->Dictionary:
	var e:=Format.edition(start)
	var names:=["Northbridge","Delta Five","Aurora Five","Slate"]
	e.merge({"day":start+1,"round":1,"teams":[],"results":[],"finalists":[0,2] if old else [1,2],"champion":0 if old else 2})
	for j in 4:e.teams.append({"key":"player" if j==0 else "mix_"+str(j),"name":names[j]+(" 2026" if old else ""),"roster":[],"slot":j})
	e.results=[{"a":0,"b":1,"round":0,"day":start,"winner":0 if old else 1,"score":"13:8" if old else "8:13"},{"a":2,"b":3,"round":0,"day":start,"winner":2,"score":"13:9"},{"a":0 if old else 1,"b":2,"round":1,"day":start+1,"winner":0 if old else 2,"best_of":3,"score":"2:1" if old else "1:2"}]
	return e
func text_node(parent:Node,caption:String)->bool:
	for node in parent.find_children("*","Label",true,false):
		if (node as Label).text==caption:return true
	return false
func _message(c:Dictionary,room:String,copy:String,at:int,ref:Dictionary={})->int:
	var entry:={"id":"you","name":"MixPilot","text":copy,"kind":"PLAYER","event":"MIX_CUP","at":at}
	if not ref.is_empty():entry["mix_cup_ref"]=ref
	G.append(c,room,entry);return int(entry.seq)
func _point(ctrl:Control,x:float,y:float)->void:
	# Canvas-to-window stretch and OS placement are applied once, not twice.
	var local:=ctrl.get_global_transform()*Vector2(x,y)
	var pixel:=root.get_stretch_transform()*local+Vector2(root.position)
	var initial:=str(game.active_page)
	if "--link-native-pointer" in OS.get_cmdline_user_args():
		var entered:=[false]
		if ctrl is RichTextLabel:
			(ctrl as RichTextLabel).meta_hover_started.connect(func(_m):entered[0]=true,CONNECT_ONE_SHOT)
		else:ctrl.mouse_entered.connect(func():entered[0]=true,CONNECT_ONE_SHOT)
		root.grab_focus()
		print("NATIVE HOVER %d %d"%[roundi(pixel.x),roundi(pixel.y)])
		var hover_until:=Time.get_ticks_msec()+4500
		while not entered[0] and Time.get_ticks_msec()<hover_until:await process_frame
		if not check(entered[0],"Указатель не попал в название/кнопку "+str(ctrl.name)):return
		await frames(2)
		print("NATIVE PRESS")
		var deadline:=Time.get_ticks_msec()+6000
		while game.active_page==initial and Time.get_ticks_msec()<deadline:await process_frame
	else:
		root.warp_mouse(local);await frames(3)
		var motion:=InputEventMouseMotion.new();motion.position=local;motion.global_position=local
		root.push_input(motion,true)
		var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.button_mask=MOUSE_BUTTON_MASK_LEFT;down.position=local;down.global_position=local
		root.push_input(down,true);await frames(1)
		var up:=down.duplicate() as InputEventMouseButton;up.pressed=false;up.button_mask=0
		root.push_input(up,true)
	await frames(6)
func _link(seq:int)->RichTextLabel:return game.page_container.find_child("LinkMixCupMessage_%d"%seq,true,false) as RichTextLabel
func _open(seq:int,start:int,origin:String,capture:String,mouse:bool)->bool:
	var item:=_link(seq);if not check(is_instance_valid(item),"Нет ссылки для сообщения "+str(seq)):return false
	var history:=game.page_container.find_child("LinkGroupHistory",true,false) as ScrollContainer
	history.ensure_control_visible(item);await frames(2)
	game.page_scroll.ensure_control_visible(history);await frames()
	var inner:=history.scroll_vertical
	var outer:int=game.page_scroll.scroll_vertical
	var name:=str(item.get_meta("mix_cup_ref").name)
	var prefix:=item.get_parsed_text().get_slice(name,0)
	var font:=item.get_theme_font("normal_font")
	if mouse and DisplayServer.get_name()!="headless":
		var xx:=font.get_string_size(prefix,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+font.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x*.34
		await _point(item,xx,11)
	else:
		item.grab_focus()
		var key:=InputEventAction.new();key.action="ui_accept";key.pressed=true;root.push_input(key,true);await frames()
	if not check(game.active_page=="TOURNAMENTS","Нажатие на название не открыло HLTV"):return false
	var desk:=game.page_container.find_child("LinkMixCupExactEdition",true,false) as Control
	if not check(is_instance_valid(desk) and desk.get_meta("mix_cup_ref")=={"start":start,"name":name} and desk.get_meta("origin")==origin,"Открыт другой выпуск или этап"):return false
	if not check(desk.find_child("OpenCircuitEventDesk",true,false)!=null and text_node(desk,name),"Не показана штатная сетка"):return false
	if not capture.is_empty():await snap(capture)
	if mouse:
		root.size=Vector2i(1600,900);await frames(6)
		var resized:=game.page_container.find_child("LinkMixCupExactEdition",true,false) as Control
		if not check(resized!=null and resized.get_meta("mix_cup_ref",{})=={"start":start,"name":name},"Размер окна сменил турнир"):return false
		root.size=Vector2i(1920,1080);await frames(5)
	var back:=game.page_container.find_child("LinkMixCupBack",true,false) as Button
	if not check(is_instance_valid(back),"Нет возврата в LINK"):return false
	if mouse and DisplayServer.get_name()!="headless":await _point(back,back.size.x*.5,back.size.y*.5)
	else:back.pressed.emit();await frames(6)
	history=game.page_container.find_child("LinkGroupHistory",true,false)
	return check(game.active_page=="SOCIAL" and game.social_tab=="GROUPS" and is_instance_valid(_link(seq)) and root.gui_get_focus_owner()==_link(seq) and absi(history.scroll_vertical-inner)<=2 and absi(game.page_scroll.scroll_vertical-outer)<=2,"Не восстановлены чат, ссылка и позиция")
func _run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--link-frames="):out=a.trim_prefix("--link-frames=")
	if not out.is_empty():
		if not check(out.is_absolute_path() and not out.begins_with("user:") and not out.begins_with("res:"),"Нужен внешний каталог кадров"):return
		DirAccess.make_dir_recursive_absolute(out)
	var saves:=root.get_node("SaveManager")
	var folder:="user://link_cup_qa_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder);saves.set("legacy_path",folder.path_join("none.json"));DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var f:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	if not check(f!=null,"Нет изолированного слота"):return
	f.store_string(JSON.stringify({"player_name":"MixPilot","elo":1550,"day":224,"role_choice_confirmed":true,"preferred_role":"ENTRY"}));f.close()
	var menu:Control=load("res://scenes/menu.tscn").instantiate();menu.set("settings_path",folder.path_join("options.cfg"));menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu);current_scene=menu
	var deadline:=Time.get_ticks_msec()+90000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline:await process_frame
	if not check(bool(menu.get("menu_boot_complete")),"Меню не готово"):return
	menu.call("_open_slot",1);deadline=Time.get_ticks_msec()+150000
	while current_scene==menu and Time.get_ticks_msec()<deadline:await process_frame
	game=current_scene as Control
	if not check(game!=menu and game!=null and bool(game.get("startup_complete")),"Слот не загрузился"):return
	await preload("res://tests/career_computer.gd").enter(self)
	game.call("_set_ui_preferences","ru",1.0,false,false);game.set("clock_running",false)
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1920,1080);await frames(6)
	var r:Window=game.get("role_choice_window")
	if is_instance_valid(r):
		var btn:=r.find_child("PlayerRoleConfirm",true,false) as Button
		if btn:btn.pressed.emit();await frames()
	var c:Dictionary=game.career
	if not check(C.register(c,"MixPilot"),"Регистрация LINK в тестовом слоте"):return
	var ids:Array=[]
	for p in c.faceit_players:
		if p is Dictionary and not str(p.get("id","")).is_empty():ids.append(str(p.id))
		if ids.size()==4:break
	c.pro_career.amateur={"roster":ids,"name":"Northbridge","matches":0,"wins":0,"titles":0,"created":110,"recruitment_v1":true}
	c.pro_career.contract={}
	var live:=_event(225,false);live.day=225;live.round=0;live.finalists=[];live.champion=-1;live.results=[]
	c.pro_career.amateur_circuit={"archive":[_event(223,false),_event(211,true)],"event":live,"next_registration":227}
	var room:=G.team_key(c)
	var old:=_message(c,room,"Подал заявку на "+Ballot.description(223)+" Освободите вечер.",218*1440+495)
	var ordinary:={"id":"you","kind":"PLAYER","name":"MixPilot","at":218*1440+810,"text":"До встречи!"};G.append(c,room,ordinary)
	var bracket:=_message(c,room,"Мы в сетке ESL Open Cup! Полуфинал BO1  ·  11.07.2027 18:00  ·  Delta Five. Будьте свободны за час до игры.",221*1440+1320)
	var reminder:=_message(c,room,"Через час играем! ESL Open Cup · Полуфинал BO1  ·  11.07.2027 18:00  ·  Delta Five",222*1440+1020)
	var lost:=_message(c,room,"Выбыли из ESL Open Cup. Финал 12.07.2027 пройдёт без нас.",222*1440+1080)
	Ballot.post(c,"Подал заявку на "+Ballot.description(229)+" Освободите вечер.",Format.edition(229))
	var newest:Dictionary=G.messages(c,room).back();var seq:=int(newest.seq)
	var live_message:=_message(c,room,"Мы в сетке FACEIT Fast Cup! Полуфинал BO1  ·  "+Ref.Dates.date_text(225)+" 18:00  ·  Delta Five. Будьте свободны за час до игры.",223*1440+1320)
	var data_before:=var_to_bytes(c.pro_career.amateur_circuit);var history_before:=G.messages(c,room).duplicate(true)
	var ix:=Ref.published(c)
	if not check(newest.mix_cup_ref=={"start":229,"name":"Challengermode Cup"},"Новые сообщения не сохраняют точный ключ"):return
	var older:={"event":"MIX_CUP","text":"Подал заявку на "+Ballot.description(211)}
	if not check(Ref.from_message(ix,older).get("start",0)==211,"Одноимённая старая заявка перешла к новому выпуску"):return
	var legacy:={"start":193,"name":"Open Circuit Cup"}
	var weekend:Dictionary={}
	Ref._insert(weekend,legacy,"archive")
	if not check(Ref.from_message(weekend,{"event":"MIX_CUP","ru":"Выбыли из Open Circuit Cup. Финал "+Ref.Dates.date_text(200)+" пройдёт без нас."}).get("start",0)==193,"Потерян старый недельный финал"):return
	for test in [[old,223],[bracket,223],[reminder,223],[lost,223],[seq,229],[live_message,225]]:
		if not check(Ref.from_message(ix,G.message_by_seq(c,room,test[0])).get("start",0)==test[1],"Не распознано сообщение "+str(test[0])):return
	for invalid in [{"event":"MIX_CUP","text":"ESL Open Cup"},{"event":"MIX_CUP","text":"Через час играем! Скрим против ESL Open Cup"},{"event":"MIX_CUP","text":"Победа в ESL Open Cup!","at":4},{"event":"MIX_CUP","text":"Подал заявку на "+Ballot.description(223),"mix_cup_ref":{"name":"ESL Open Cup","start":999}},{"text":"Мы в сетке ESL Open Cup! Полуфинал BO1 · 11.07.2027 18:00 · Delta Five"},{"event":"MIX_CUP","text":"Подал заявку на "+Ballot.description(223),"mix_cup_ref":{"name":"ESL Open Cup","start":211}}]:
		if not check(Ref.from_message(ix,invalid).is_empty(),"Ложная ссылка"):return
	c.pro_career.amateur_circuit.archive.append(_event(223,false))
	if not check(Ref.from_message(Ref.published(c),G.message_by_seq(c,room,old)).is_empty(),"Неоднозначный дубль принят"):return
	c.pro_career.amateur_circuit.archive.pop_back()
	game.browser_shell.call("_address_entered","esports-career-simulator.local/link")
	var groups:=game.find_child("LinkGroupsNav",true,false) as Button
	if not check(groups!=null,"Нет перехода в группы LINK"):return
	game.set_meta("LinkGroupRoom",room);groups.pressed.emit();await frames(10)
	if not check(_link(int(ordinary.seq))==null and _link(old)!=null and _link(seq)!=null,"Обычная реплика должна остаться текстом"):return
	if not check(_link(old).get_parsed_text()==G.message_by_seq(c,room,old).text,"Изменён текст исходной реплики"):return
	await snap("link-captain-messages")
	if not await _open(lost,223,"archive","link-cup-archived",true):return
	if not await _open(seq,229,"preview","link-cup-registration",false):return
	if not await _open(live_message,225,"active","",false):return
	root.size=Vector2i(1280,720);await frames(6)
	if not await _open(bracket,223,"archive","",false):return
	# The row exists when rendered, then the underlying receipt rolls off. Recheck on click.
	var retained:Array=c.pro_career.amateur_circuit.archive
	c.pro_career.amateur_circuit.archive=[retained[1]]
	var stale:=_link(old)
	if not check(stale!=null,"Нет устаревшей ссылки для проверки"):return
	stale.meta_clicked.emit(223);await frames(5)
	if not check(game.active_page=="TOURNAMENTS" and game.find_child("LinkMixCupExactEdition",true,false)==null and text_node(game.page_container,"Этот выпуск больше не доступен. Другой турнир не открыт."),"Устаревшая ссылка переехала на одноимённый выпуск"):return
	c.pro_career.amateur_circuit.archive=retained
	if not check(var_to_bytes(c.pro_career.amateur_circuit)==data_before and int(c.day)==224 and G.messages(c,room).size()==history_before.size(),"Изменилась карьера или история"):return
	for original:Dictionary in history_before:
		var retained_message:=G.message_by_seq(c,room,int(original.seq))
		for field in ["text","at","event","mix_cup_ref"]:
			if not check(original.get(field)==retained_message.get(field),"Переписано исходное сообщение"):return
	print("PASS: LINK captain → exact amateur edition, old dates, repeated cups, stale archive, keyboard, pointer and chat return")
	game.queue_free();await frames();saves.call("leave_slot");saves.call("delete_slot",1);quit()
