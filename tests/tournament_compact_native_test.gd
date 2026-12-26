extends SceneTree
## Short receipt/display regression. All writes go to a temporary slot, never player data.
const Cups=preload("res://scripts/tournaments.gd")
const Circuit=preload("res://scripts/amateur_circuit.gd")
const Desk=preload("res://scripts/tournament_ui.gd")
const Schedule=preload("res://scripts/pro_cup_schedule.gd")
var ui:Control
var out:=""
var checks:=0
var failed:=false
var os_pointer:=false
func _initialize()->void:call_deferred("_run")
func verify(ok:bool,reason:String)->bool:
	checks+=1
	if not ok:failed=true;push_error(reason);quit(1)
	return ok
func tick(n:int=5)->void:
	for i in n:await process_frame
func button(key:String)->Button:
	for node in ui.find_children(key,"Button",true,false):
		var a:=node as Button
		if a.is_visible_in_tree() and not a.disabled:return a
	return null
func click(key:String,physical:bool=false)->bool:
	var b:=button(key)
	if not verify(b!=null,"Нет действия "+key):return false
	if physical and DisplayServer.get_name()!="headless":
		ui.page_scroll.ensure_control_visible(b)
		await tick()
		var at:=b.get_global_transform_with_canvas()*(b.size*.5)
		var fired:=[false]
		b.pressed.connect(func():fired[0]=true,CONNECT_ONE_SHOT)
		if os_pointer:
			var xy:=Vector2(root.position)+root.get_stretch_transform()*at
			print("NATIVE POINTER %d %d"%[roundi(xy.x),roundi(xy.y)])
			var deadline:=Time.get_ticks_msec()+3000
			while not fired[0] and Time.get_ticks_msec()<deadline:await process_frame
		else:
			root.warp_mouse(at);await tick(2)
			var move:=InputEventMouseMotion.new();move.position=at;move.global_position=at;root.push_input(move,true);await tick(1)
			var down:=InputEventMouseButton.new();down.position=at;down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.global_position=at;down.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(down,true);await tick(1)
			var up:=InputEventMouseButton.new();up.position=at;up.button_index=MOUSE_BUTTON_LEFT;up.global_position=at;root.push_input(up,true)
		if not fired[0]:
			var hovered:=root.gui_get_hovered_control()
			print("MISSED ",key," at=",root.get_mouse_position()," hovered=",hovered.get_path() if hovered!=null else "none")
			await snap("missed-"+key)
			if not verify(false,"Клик не достиг "+key):return false
	else:b.grab_focus();b.pressed.emit()
	await tick()
	return true
func snap(key:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	verify(im!=null and im.get_size()==root.size and im.save_png(out.path_join(key+".png"))==OK,"Не сохранён нативный кадр "+key)
func cup(start:int,n:String,done:bool)->Dictionary:
	var teams:=[{"key":"player","name":"Север"},{"key":"mix_2","name":"team_crtVeteran_71"},{"key":"mix_3","name":"team_ak47.longplayer_57"},{"key":"mix_4","name":"team_cass1n_46"}]
	var receipt:=[{"round":0,"day":start,"kind":"PLAYED","a":1,"b":0,"score":"16:4","winner":1,"maps":[{"map":"MIRAGE","score":"16:4","winner":1,"scoreboard":[{"team":0,"name":"crtVeteran","kills":21},{"team":1,"name":"QA","kills":11}]}]},
		{"round":0,"day":start,"kind":"PLAYED","a":2,"b":3,"score":"16:5","winner":2,"maps":[{"map":"ANUBIS","score":"16:5","winner":2}]}]
	if done:receipt.append({"round":1,"day":start+1,"kind":"PLAYED","a":1,"b":2,"score":"2:0","winner":1,"best_of":3,"maps":[{"map":"NUKE","score":"13:9"},{"map":"MIRAGE","score":"13:6"}]})
	var e:={"name":n,"start":start,"teams":teams,"results":receipt,"finalists":[1,2],"final_bo":3,"final_offset":1,"prize":240}
	if done:e.champion=1
	return e
func fixture(c:Dictionary)->void:
	c.day=100
	var am:=Circuit.state(c);am.event=cup(100,"ESL Open Cup",false);am.archive=[]
	for i in 10:
		var entry:=cup(80-2*i,["ESL Open Cup","FACEIT Community Cup","ESEA Open"][i%3],true)
		am.archive.append(entry)
	var pro:=Cups.state(c)
	var pro_rows:Array=[]
	for i in 3:
		var tier:String=["T1","T2","T3"][i]
		var title:String=["Premier Cup","Masters Cup","Challenger Cup"][i]
		var p:={"tier":tier,"start":83-3*i,"edition":7-i,"name":title,"champion":"VRS001","finished":true,"teams":["VRS001","VRS005","VRS007"],"matches":[],"table":{},"prize":120000 if i==0 else 30000}
		pro_rows.append(p)
	pro.archive=pro_rows
	pro.events=[Schedule.draft(104,8,"T1")]
func link_route(c:Dictionary,am:Dictionary)->bool:
	# Integration with captain messages. Use the exact stored receipt, not a same-named live cup.
	const Groups=preload("res://scripts/link_group_store.gd")
	const Channels=preload("res://scripts/link_channel_store.gd")
	const Ref=preload("res://scripts/link_mix_cup_reference.gd")
	if not verify(Channels.register(c,"CupUIQA"),"Не зарегистрирован изолированный LINK"):return false
	var ids:Array=[]
	for person in c.faceit_players:
		if person is Dictionary and not str(person.get("id","")).is_empty():ids.append(str(person.id))
		if ids.size()==4:break
	c.pro_career.amateur={"roster":ids,"name":"Север","matches":0,"wins":0,"titles":0,"created":30,"recruitment_v1":true}
	c.pro_career.contract={}
	var room:=Groups.team_key(c)
	var e:Dictionary=am.archive[0]
	var msg:={"id":"you","name":"CupUIQA","event":"MIX_CUP","kind":"PLAYER","at":int(e.start)*1440,
		"text":"Выбыли из "+str(e.name)+". Финал "+Ref.Dates.date_text(Circuit.Format.final_day(e))+" пройдёт без нас.","mix_cup_ref":Ref.edition_ref(e)}
	Groups.append(c,room,msg)
	ui.browser_shell.call("_address_entered","esports-career-simulator.local/link")
	await tick();ui.set_meta("LinkGroupRoom",room)
	if not await click("LinkGroupsNav"):return false
	var label:=ui.page_container.find_child("LinkMixCupMessage_%d"%int(msg.seq),true,false) as RichTextLabel
	if not verify(label!=null and label.is_visible_in_tree(),"Нет ссылки капитана на точный старый выпуск"):return false
	var history:=ui.page_container.find_child("LinkGroupHistory",true,false) as ScrollContainer
	history.ensure_control_visible(label);ui.page_scroll.ensure_control_visible(history);await tick()
	var original_scroll:=history.scroll_vertical
	label.grab_focus();var k:=InputEventAction.new();k.action="ui_accept";k.pressed=true;root.push_input(k,true);await tick(10)
	var exact:=ui.page_container.find_child("LinkMixCupExactEdition",true,false) as Control
	if not verify(exact!=null and exact.is_visible_in_tree() and exact.get_meta("mix_cup_ref")==Ref.edition_ref(e),"Неверный турнир по ссылке из чата"):return false
	if not verify(exact.find_child("OpenCircuitKnockout",true,false)!=null,"Не новая нативная сетка"):return false
	if not await click("OpenCircuitMapStats",true):return false
	var report:=ui.get_node_or_null("OpenCircuitScore") as Window
	if not verify(report!=null and report.get("event").start==e.start and report.get("played").day==e.start,"Не та карта турнира из LINK"):return false
	report.close_requested.emit();await tick()
	if not await click("LinkMixCupBack",true):return false
	var returned:=ui.page_container.find_child("LinkMixCupMessage_%d"%int(msg.seq),true,false) as RichTextLabel
	var scroll:=ui.page_container.find_child("LinkGroupHistory",true,false) as ScrollContainer
	return verify(ui.active_page=="SOCIAL" and ui.social_tab=="GROUPS" and returned!=null and root.gui_get_focus_owner()==returned and scroll!=null and absi(scroll.scroll_vertical-original_scroll)<=2,"Не восстановился исходный чат, сообщение, фокус или прокрутка")

func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):out=arg.trim_prefix("--frames=")
		if arg=="--native-pointer":os_pointer=true
	if not out.is_empty():
		if not verify(out.is_absolute_path() and not out.begins_with("user:") and not out.begins_with("res:"),"Требуется выделенная папка кадров"):return
		DirAccess.make_dir_recursive_absolute(out)
	var saves:=root.get_node("SaveManager")
	var folder:="user://compact_cup_qa_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder);saves.set("legacy_path",folder.path_join("none"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	# Start the real career scene from this slot. The subject of this test is the
	# player's browser → HLTV → tournaments route, not the separate threaded menu loader.
	saves.set("save_path",saves.call("slot_path",1))
	var initial:=preload("res://scripts/game_data.gd").fresh_career()
	preload("res://scripts/role_choice.gd").choose(initial,"RIFLER")
	initial.player_name="CupUIQA";initial.day=100
	if not verify(saves.call("save_career",initial),"Не удалось создать тестовый слот"):return
	ui=(load("res://scenes/main.tscn") as PackedScene).instantiate()
	ui.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(ui);current_scene=ui
	var until:=Time.get_ticks_msec()+90000
	while not bool(ui.get("startup_complete")) and Time.get_ticks_msec()<until:await process_frame
	if not verify(ui.get("startup_complete"),"Карьера не открылась"):return
	ui.call("_set_ui_preferences","ru",1.,false,false);ui.set("clock_running",false)
	var role:Window=ui.get("role_choice_window")
	if is_instance_valid(role):
		var confirm:=role.find_child("PlayerRoleConfirm",true,false) as Button
		if confirm!=null:confirm.pressed.emit();await tick()
	fixture(ui.get("career"))
	var c:Dictionary=ui.get("career")
	var am:Dictionary=Circuit.state(c)
	var pro:Dictionary=Cups.state(c)
	if not verify(Desk._open_result({"results":[{"round":0,"a":"bad","b":1,"winner":0}]},0,[0,1]).is_empty(),"Сломанный ID не должен стать нулевой заявкой"):return
	var same:={"round":0,"a":0,"b":1}
	if not verify(Desk._open_result({"results":[same,same.duplicate()]},0,[0,1]).is_empty(),"Неоднозначные протоколы"):return
	var orig:=var_to_bytes([am.event,am.archive,pro.archive,c.day])
	ui.set_meta("hltv_tours_mode",1)
	ui.set_meta("cup_filter_1",1);ui.set_meta("tournament_event_key","OPEN:0:100")
	ui.get("browser_shell").call("open_site","scene")
	await tick()
	if not await click("HLTVNav_TOURNAMENTS"):return
	for dims:Vector2i in [Vector2i(1920,1080),Vector2i(1280,720),Vector2i(2560,1440),Vector2i(960,850)]:
		root.mode=Window.MODE_WINDOWED;root.size=dims;await tick(10)
		if dims.x==1920:
			if not await click("TournamentMode4"):return
			await snap("studio-bracket-1920")
		if not await click("TournamentPage1"):return
		if not verify(ui.find_child("OpenCircuitKnockout",true,false)!=null,"Нет связанной сетки"):return
		if not await click("TournamentStage_1"):return
		var board:=ui.find_child("OpenCircuitKnockout",true,false)
		if not verify(board.find_child("OpenCircuitFixture_2",true,false)==null,"Фильтр полуфиналов"):return
		if not await click("TournamentStage_0"):return
		board=ui.find_child("OpenCircuitKnockout",true,false)
		if not verify(board.find_child("OpenCircuitFixture_2",true,false)!=null and board.cards[0].size()==2,"Три сохранённых слота"):return
		if not verify(ui.page_container.size.x<=ui.page_scroll.size.x+1,"Горизонтальное переполнение сетки"):return
		await snap("bracket-%d"%dims.x)
		if dims.x==1920:
			if not await click("OpenCupSide_0_0",true):return
			var rival:=ui.get_node_or_null("OpenCircuitScore") as Window
			if not verify(rival!=null and rival.get("route")=="team" and int(rival.get("team_index"))==1 and rival.get("event").start==100,"Клик по сопернику открыл другую заявку"):return
			rival.close_requested.emit();await tick()
			if not verify(ui.get_viewport().gui_get_focus_owner()==button("OpenCupSide_0_0"),"Возврат к нажатому сопернику"):return
			if not await click("OpenCircuitMapStats",true):return
			var report:=ui.get_node_or_null("OpenCircuitScore") as Window
			if not verify(is_instance_valid(report) and report.visible,"Реальный клик по статистике не открыл карту"):return
			report.close_requested.emit();await tick()
		if not await click("TournamentPage2"):return
		if not await click("TournamentTier_2_0"):return
		if not verify(ui.find_child("TournamentArchiveRows",true,false).records.size()==8,"Размер страницы/архив"):return
		var ledger:=ui.find_child("TournamentArchiveRows",true,false)
		if dims.x==960 and not verify(ledger.compact,"Узкий архив не переключился на двухстрочный вид"):return
		await snap("results-%d"%dims.x)
		if not await click("TournamentArchiveNext"):return
		if not verify(int(ui.get_meta("compact_tournament_archive_page"))==1,"Страница архива не сменилась"):return
		var all:=ui.find_child("TournamentArchiveRows",true,false)
		var target:=all.find_child("OpenCircuitArchive_*",true,false) as Button
		if not verify(target!=null,"Нет старого выпуска"):return
		var target_id:=str(target.name)
		var selected_start:=int(target_id.get_slice("_",1))
		if not await click(target_id,dims.x==1920):return
		var visible_event:Control
		for candidate in ui.find_children("OpenCircuitEventDesk","Control",true,false):
			if candidate.is_visible_in_tree():visible_event=candidate;break
		if not verify(visible_event!=null and visible_event.get_meta("edition_start")==selected_start and button("TournamentArchiveBack")!=null,"Не открыт точный выпуск микса"):return
		if not await click("TournamentArchiveBack"):return
		if not verify(int(ui.get_meta("compact_tournament_archive_page"))==1 and ui.get_viewport().gui_get_focus_owner()==button(target_id),"Возврат не восстановил страницу и фокус"):return
		if not await click("TournamentTier_2_4"):return
		if not verify(ui.find_child("TournamentArchiveRows",true,false).records.size()==1,"Фильтр T1"):return
		if not await click("TournamentArchiveTitle_T1_7"):return
		var modal:=ui.get_node_or_null("TournamentResultDialog") as Window
		if not verify(is_instance_valid(modal) and modal.visible,"Точный профессиональный выпуск"):return
		modal.close_requested.emit();await tick()
		if not await click("TournamentTier_2_0"):return
		if not verify(ui.page_container.size.x<=ui.page_scroll.size.x+1,"Горизонтальное переполнение итогов"):return
		print("COMPACT CUP: native stages, scorecard, archive exact open/back and filters ",dims)
	root.size=Vector2i(1920,1080);await tick(7)
	if not await link_route(c,am):return
	if not verify(orig==var_to_bytes([am.event,am.archive,pro.archive,c.day]),"UI изменил записи архива или дату"):return
	print("PASS compact tournament native checks=",checks," graphical=",DisplayServer.get_name()!="headless")
	ui.queue_free();await tick();saves.call("leave_slot");saves.call("delete_slot",1);quit()
