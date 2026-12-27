extends SceneTree
# Standalone native QA only. No production files or real saves.
const C=preload("res://scripts/link_channel_store.gd")
const G=preload("res://scripts/link_group_store.gd")
const Inbox=preload("res://scripts/link_private_inbox.gd")
const Acc=preload("res://scripts/faceit_accounts.gd")
var game:Control
var size_w:=1920
var size_h:=1080
var fails:=0
var count:=0
var out:=""
var os_pointer:=false
var relay:=false
func _initialize()->void:_run.call_deferred()
func verify(ok:bool,msg:String)->bool:
	count+=1
	if not ok:
		fails+=1
		printerr("QA_FAIL "+msg)
	else: print("QA_OK "+msg)
	return ok
func frames(n:=4)->void:
	for i in n:await process_frame
func snap(label:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	game.page_scroll.scroll_vertical=0
	await frames(3)
	await RenderingServer.frame_post_draw
	verify(root.get_texture().get_image().save_png(out.path_join(label+".png"))==OK,"кадр "+label)
func control(key:String)->Control:
	return game.page_container.find_child(key,true,false) as Control
func click_control(b:Control)->bool:
	if not verify(is_instance_valid(b) and b.is_visible_in_tree(),"доступна кнопка "+str(b)):return false
	if b is BaseButton and not verify(not (b as BaseButton).disabled,"активна "+str(b.name)):return false
	var p:Node=b.get_parent()
	while p!=null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(b)
			await frames(2)
		p=p.get_parent()
	var where:=b.get_global_transform() * (b.size * 0.5)
	var rect:=Rect2(Vector2.ZERO,root.get_visible_rect().size)
	if not verify(rect.has_point(where),"координата в окне "+str(b.name)+" "+str(where)+" "+str(rect)):return false
	var key:=str(b.name)
	if os_pointer:
		var physical:=root.get_stretch_transform()*where+Vector2(root.position)
		var hit:={"down":false,"up":false,"pressed":false}
		if b is BaseButton:
			(b as BaseButton).button_down.connect(func(): hit.down=true,CONNECT_ONE_SHOT)
			(b as BaseButton).button_up.connect(func(): hit.up=true,CONNECT_ONE_SHOT)
			(b as BaseButton).pressed.connect(func(): hit.pressed=true,CONNECT_ONE_SHOT)
		var ack:=FileAccess.open(out.path_join("pointer_request.json"),FileAccess.WRITE)
		if ack==null:return false
		ack.store_string(JSON.stringify({"op":"hover","where":[roundi(physical.x),roundi(physical.y)],"key":key}));ack.close()
		var until:=Time.get_ticks_msec()+4000
		while FileAccess.file_exists(out.path_join("pointer_request.json")) and Time.get_ticks_msec()<until:await process_frame
		var hover_until:=Time.get_ticks_msec()+3000
		while root.gui_get_hovered_control()!=b and not (root.gui_get_hovered_control()!=null and b.is_ancestor_of(root.gui_get_hovered_control())) and Time.get_ticks_msec()<hover_until:await process_frame
		var hover:=root.gui_get_hovered_control()
		if not verify(hover==b or (hover!=null and b.is_ancestor_of(hover)),"указатель над "+key+", факт "+str(hover)):return false
		await frames(2)
		ack=FileAccess.open(out.path_join("pointer_request.json"),FileAccess.WRITE)
		ack.store_string(JSON.stringify({"op":"click","key":key}));ack.close()
		until=Time.get_ticks_msec()+5000
		while FileAccess.file_exists(out.path_join("pointer_request.json")) and Time.get_ticks_msec()<until:await process_frame
		await frames(3)
		if not verify(not FileAccess.file_exists(out.path_join("pointer_request.json")) and bool(hit.pressed),"XTest down/up/pressed "+key+" "+str(hit)):return false
	else:
		var mm:=InputEventMouseMotion.new();mm.position=where;mm.global_position=where;root.push_input(mm,true)
		var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.button_mask=MOUSE_BUTTON_MASK_LEFT;press.position=where;press.global_position=where;press.pressed=true
		root.push_input(press,true);await frames(1)
		var release:=press.duplicate() as InputEventMouseButton;release.button_mask=0;release.pressed=false;root.push_input(release,true)
	await frames(6)
	return true
func caption_button(parent:Node,title:String)->Button:
	if not is_instance_valid(parent):return null
	for node:Node in parent.find_children("*","Button",true,false):
		var b:=node as Button
		if b.text==title and b.is_visible_in_tree():return b
	return null
func check_caption(b:Button,label:String)->void:
	if not verify(is_instance_valid(b) and b.is_visible_in_tree(),"есть подпись "+label):return
	var font:=b.get_theme_font("font")
	var width:=font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x
	var available:=b.size.x-b.get_theme_stylebox("normal").get_minimum_size().x
	if is_instance_valid(b.icon):available-=minf(b.icon.get_width(),b.get_theme_constant("icon_max_width") if b.get_theme_constant("icon_max_width")>0 else b.icon.get_width())+b.get_theme_constant("h_separation")
	verify(not b.text.strip_edges().is_empty() and available>=width-2.0,"читается "+label+" (%.1f / %.1f)"%[available,width])
func fully_visible_label(node_name:String,text:String)->void:
	var l:=control(node_name) as Label
	if not verify(is_instance_valid(l) and l.is_visible_in_tree(),"есть подпись "+node_name): return
	var expected:=l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x
	verify(l.text==text and l.size.x+1.5>=expected,"читается "+node_name+" "+l.text+" ("+str(l.size.x)+" / "+str(expected)+")")

func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var parts:=arg.trim_prefix("--size=").split("x");size_w=int(parts[0]);size_h=int(parts[1])
		if arg.begins_with("--shots="):out=arg.trim_prefix("--shots=")
		if arg=="--os-pointer":os_pointer=true
		if arg=="--require-relay":relay=true
	if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
	var saves:=root.get_node("SaveManager")
	var folder:="user://practice_calendar_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder);saves.set("legacy_path",folder.path_join("none.json"));DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var f:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	if not verify(f!=null,"уникальный тестовый слот"):quit(1);return
	f.store_string(JSON.stringify({"player_name":"CalendarPilot","elo":1550,"day":224,"role_choice_confirmed":true,"preferred_role":"ENTRY"}));f.close()
	var menu:Control=load("res://scenes/menu.tscn").instantiate();menu.set("settings_path",folder.path_join("options.cfg"));menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu);current_scene=menu
	var deadline:=Time.get_ticks_msec()+90000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline:await process_frame
	if not verify(bool(menu.get("menu_boot_complete")),"настоящее меню"):quit(1);return
	menu.call("_open_slot",1);deadline=Time.get_ticks_msec()+95000
	while current_scene==menu and Time.get_ticks_msec()<deadline:await process_frame
	game=current_scene as Control
	if not verify(is_instance_valid(game) and game!=menu and bool(game.get("startup_complete")),"синтетическая карьера"):quit(1);return
	game.call("_set_ui_preferences","ru",1.0,false,false);game.set("clock_running",false)
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(size_w,size_h);await frames(7)
	var r:Window=game.get("role_choice_window")
	if is_instance_valid(r):
		var confirm:=r.find_child("PlayerRoleConfirm",true,false) as Button
		if confirm:confirm.pressed.emit();await frames()
	var c:Dictionary=game.career
	if os_pointer:
		# Give the newly opened *game* window X input focus before the very first click.
		var f_req:=FileAccess.open(out.path_join("pointer_request.json"),FileAccess.WRITE)
		f_req.store_string(JSON.stringify({"op":"focus","window":DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)}));f_req.close()
		var t:=Time.get_ticks_msec()+4000
		while FileAccess.file_exists(out.path_join("pointer_request.json")) and Time.get_ticks_msec()<t:await process_frame
		root.grab_focus()
		await frames(6)
		if not verify(root.has_focus(),"Игровое окно получило фокус до первого системного клика"):quit(1);return
	
	var pro: Dictionary=preload("res://scripts/pro_career.gd").state(c)
	var team=preload("res://scripts/team_life.gd")
	var room=preload("res://scripts/team_scrims.gd")
	var ids: Array=[]
	for p in c.faceit_players:
		if p.has("retired_day") or p.get("retired",false) or p.get("is_alias",false): continue
		ids.append(str(p.id))
		if ids.size()==40: break
	if not verify(ids.size()==40,"есть участники тренировочного стенда"): quit(1);return
	var day:=int(c.day)
	c.calendar.minute=480
	var original:=[day,int(c.elo),int(c.matches),float(c.calendar.energy)]
	pro.contract={};pro.bench_since=0
	pro.amateur={"roster":ids.slice(0,4),"name":"Север","created":day,"matches":0,"wins":0,"titles":0,"recruitment_v1":true}
	var club:String=room.key(c)
	var life:Dictionary=team.state(c)
	var mk=c.get("living_world",{}).get("mixes",{})
	if not c.has("living_world"):c["living_world"]={}
	c.living_world.mixes=mk
	for j in 6:
		mk["training_fixture_"+str(j)]={"key":"training_fixture_"+str(j),"name":["Northline","Glass Five","Low Orbit","Prismatics","Coastline","Vertex"][j],"roster":ids.slice(4+j*5,9+j*5)}
	life.scrim_slots={};life.scrim_log=[]
	life.plan={"day":day,"sessions":[],"invites":[]}
	game.browser_shell.open_site("scrims")
	await frames(9)
	if not verify(game.active_page=="SCRIMS" and control("PracticeRoom")!=null,"вход через Праки в браузере игры"): quit(1);return
	var desk:Control=control("PracticeRoom")
	verify(control("PracticeWeekCalendar")!=null and control("PracticeWeekPlot")==null,"пустая неделя без фиктивных карт")
	fully_visible_label("ScrimBrandWordmark","PRACTICE ROOM")
	var booking_rules:=control("ScrimBookingRules") as Label
	if verify(is_instance_valid(booking_rules) and booking_rules.is_visible_in_tree(),"правила присутствуют"):
		var rule_font:=booking_rules.get_theme_font("font")
		var rule_size:=booking_rules.get_theme_font_size("font_size")
		verify(booking_rules.text.contains("90 минут") and booking_rules.size.x>150.0 and booking_rules.size.y+1.5>=rule_font.get_height(rule_size)*booking_rules.get_line_count(),"правила имеют место для всех строк")
	await snap("empty")
	if not await click_control(control("ScrimDate%d"%(day+2))):quit(1);return
	verify(desk.get("day")==day+2,"выбран день через верхнюю ячейку")
	var quick:Control=desk.find_child("ScrimQuick*",true,false)
	if not await click_control(quick):quit(1);return
	verify(desk.get("tab")==1,"свободное окно открыло поиск")
	if not await click_control(control("ScrimMap2")):quit(1);return
	verify(desk.get("map_index")==2,"выбор карты")
	if not await click_control(control("ScrimTime1020")):quit(1);return
	verify(desk.get("start")==1020,"точное время заявки")
	await snap("search")
	var tip:Button=desk.find_child("Propose_*",true,false)
	if not await click_control(tip):quit(1);return
	verify(not str(desk.get("notice")).is_empty(),"реальный ответ соперника или причина отказа")
	# Fixture presentation states only. The game still owns all callbacks, minutes, acceptance and cancellation.
	life.scrim_slots={};life.scrim_log=[]
	var opts:=["MIRAGE","INFERNO","ANCIENT","NUKE"]
	for j in 4:
		var opp:Dictionary=mk["training_fixture_"+str(j)]
		var teams:=[{"key":club,"ids":["you"]+ids.slice(0,4),"roles":{"you":"ENTRY"}},{"key":opp.key,"ids":opp.roster,"roles":{}}]
		room.Slots.add(c,{"id":"practice-fixture-%d"%j,"club":club,"rival":opp.key,"name":opp.name,"day":day+[0,1,2,4][j],"start":[660,780,1050,990][j],"duration":100,"kind":"SCRIM","booked":true,"map":opts[j],"teams":teams})
	life.plan.invites=[{"club":club,"rival":"training_fixture_4","name":"Coastline","day":day,"start":1215,"map":"ANCIENT","answered":false}]
	life.scrim_log=[{"id":"practice-fixture-3","club":club,"rival":"training_fixture_3","name":"Prismatics","day":day+4,"start":990,"map":"NUKE","state":"BOOKED","detail":"Бронь подтверждена"}]
	game.browser_shell.open_site("scrims");await frames(6);desk=control("PracticeRoom")
	if not await click_control(control("ScrimTab0")):quit(1);return
	if not await click_control(control("ScrimDate%d"%(day+4))):quit(1);return
	var entries:=desk.find_children("PracticeBooked*","Button",true,false)
	if not entries.is_empty():
		var tile:=entries.back() as Button
		if not await click_control(tile):quit(1);return
		verify(desk.get("day")==day+4 and desk.get("focus_slot")=="practice-fixture-3","блок сетки выбирает свой сеанс")
	verify(control("PracticeWeekPlot")!=null and desk.find_children("PracticeBooked*","Button",true,false).size()==4,"четыре реальные координаты забронированных карт")
	fully_visible_label("ScrimPlanTime","16:30")
	fully_visible_label("ScrimInviteTerms","20:15   /   ANCIENT   /   5 × 5")
	var day_btn:=control("ScrimDate%d"%(day+4)) as Button
	var physical_scale:=root.get_stretch_transform().get_scale().x
	verify(float(day_btn.get_theme_font_size("font_size"))*physical_scale>=12.5,"разборчивый физический кегль даты")
	verify(day_btn.size.y*physical_scale>=32,"доступная высота даты")
	verify(not game.page_scroll.get_h_scroll_bar().visible,"сетка не выходит за окно")
	await snap("calendar")
	if not await click_control(control("ScrimCancel")):quit(1);return
	if not await click_control(control("ScrimCancelKeep")):quit(1);return
	verify(room.Slots.on_day(c,day+4).size()==1,"отмена подтверждения не сняла бронь")
	if not await click_control(control("ScrimCancel")):quit(1);return
	if not await click_control(control("ScrimCancelConfirm")):quit(1);return
	verify(room.Slots.on_day(c,day+4).is_empty(),"подтверждённая отмена внесена в календарь")
	if not await click_control(control("ScrimDeclineInvite")):quit(1);return
	verify(bool(life.plan.invites[0].answered),"отклонён реальный запрос")
	var sample:=[{"id":"you","name":"CalendarPilot","kills":19,"deaths":13,"assists":4,"rating":1.20,"damage":1886}]
	var others:=[]
	for i in 5:
		if i<4:sample.append({"id":ids[i],"name":"Состав "+str(i+1),"kills":16+i,"deaths":13+i,"assists":5,"rating":1.1,"damage":1800})
		others.append({"id":ids[i+5],"name":"Соперник "+str(i+1),"kills":14+i,"deaths":14+i,"assists":3,"rating":0.95,"damage":1560})
	var event:={"day":day-1,"kind":"SCRIM","report":{"map":"NUKE","start_minute":1080,"won":true,"own":16,"enemy":11,"rounds":27,"opponent":"training_fixture_0","own_team":{"name":"Север"},"opponent_team":{"name":"Northline"},"board":sample,"opponent_board":others,"round_log":[]}}
	for i in 27: event.report.round_log.append({"number":i+1,"won":i<16,"own_score":mini(16,i+1),"enemy_score":maxi(0,i+1-16),"side":"CT" if i<15 else "T"})
	var legacy:Dictionary=event.duplicate(true);legacy.day-=1;legacy.report.erase("start_minute");legacy.report.erase("round_log");legacy.report.erase("opponent_board");legacy.report.map="MIRAGE"
	life.teams[club]={"history":[event,legacy],"scrims":2,"training":0,"missed":0}
	if not await click_control(control("ScrimTab2")):quit(1);return
	verify(control("ScrimResult1")!=null,"две записи настоящего архивного формата")
	verify(not game.page_scroll.get_h_scroll_bar().visible,"нет горизонтальной прокрутки")
	fully_visible_label("ScrimReportMap","NUKE")
	fully_visible_label("ScrimReportScore","16 : 11")
	fully_visible_label("ScrimResultScore","16 : 11")
	for ri in 2:
		var row_btn:=control("ScrimResult%d"%ri)
		var row_rect:=row_btn.get_global_rect().grow(1)
		var row_labels:=row_btn.find_children("*","Label",true,false)
		verify(row_labels.size()>=3,"обе подписи и счёт в кнопке архива")
		for lnode in row_labels:
			var l:=lnode as Label
			verify(l.size.y>0 and row_rect.encloses(l.get_global_rect()),"строка внутри кнопки архива: "+l.text)
	await snap("history")
	if not await click_control(control("ScrimResult1")):quit(1);return
	verify(desk.get("selected")==1,"выбран прежний отчёт без времени и второй таблицы")
	await snap("legacy")
	verify(original==[int(c.day),int(c.elo),int(c.matches),float(c.calendar.energy)],"UI не меняет время, ELO, форму или энергию")
	print("ROUTES RESULT %d CHECKS, %d FAILURES"%[count,fails])
	game.queue_free()
	await frames()
	var soundtrack:=root.get_node_or_null("Soundtrack")
	if soundtrack!=null and soundtrack.has_method("shutdown"):soundtrack.call("shutdown")
	quit(1 if fails else 0)
