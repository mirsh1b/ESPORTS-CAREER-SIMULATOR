extends SceneTree
## Short real menu → tournament studio → archive bracket → map route. Isolated temporary old-format slot.
const M=preload("res://scripts/open_circuit_stats/record.gd")
const Circuit=preload("res://scripts/amateur_circuit.gd")
const Report=preload("res://scripts/open_circuit_stats/window.gd")
var game:Control
var out:=""
var checks:=0
var graphical:=false
func _initialize()->void:_run.call_deferred()
func frames(n:int=4)->void:
	for i in n:await process_frame
func ok(value:bool,msg:String)->bool:
	checks+=1
	if not value:push_error("CUP REPORT: "+msg);quit(1)
	return value
func node(p:Node,id:String)->Node:
	var deadline:=Time.get_ticks_msec()+4000
	while is_instance_valid(p) and Time.get_ticks_msec()<deadline:
		var c:=p.find_child(id.validate_node_name(),true,false)
		if c!=null and (not c is CanvasItem or c.is_visible_in_tree()):return c
		await process_frame
	return null
func press(p:Node,id:String,physical:bool=false)->bool:
	var b:=await node(p,id) as Button
	if not ok(is_instance_valid(b) and not b.disabled,"Нет кнопки "+id):return false
	b.grab_focus();await frames(2)
	if physical and graphical:
		var w:=b.get_window()
		var v:=b.get_global_rect().get_center()+Vector2(w.position)
		root.warp_mouse(v);await frames(2)
		var mv:=InputEventMouseMotion.new();mv.position=v;mv.global_position=v
		root.push_input(mv,true);await frames(1)
		var fired:=[false];b.pressed.connect(func():fired[0]=true,CONNECT_ONE_SHOT)
		for down in [true,false]:
			var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.position=v;e.global_position=v
			root.push_input(e,true);await frames(2)
		if not ok(fired[0],"Мышь не нажала "+id):return false
	else:b.pressed.emit()
	await frames();return true
func snap(key:String)->void:
	if not graphical or out=="":return
	await RenderingServer.frame_post_draw
	var texture:=root.get_texture().get_image()
	ok(not texture.is_empty() and texture.save_png(out.path_join(key+".png"))==OK,"Кадр "+key)
func fixture(c:Dictionary)->Dictionary:
	var ids0:=["you","npc_163601","npc_163602","npc_163603","npc_163604"]
	var p:Dictionary={}
	for raw in c.faceit_players:
		if raw is Dictionary and str(raw.id).begins_with("npc_") and not raw.get("retired",false) and not raw.has("retired_day") and not raw.has("faceit_no_account") and not raw.get("account_buyer",false) and not raw.has("faceit_account_uid"):
			p=raw;break
	var ids1:=[p.id,"npc_163606","npc_163607","npc_163608","npc_163609"]
	var names0:=["HeritageQA","Perfecto","INS","leva2k","TMB"]
	var names1:=[str(p.get("faceit_name",p.name)),"SpawN","HazeDrift","rigoN","SatinScope"]
	var maps:=[]
	for n in 3:
		var board:=[]
		for s in 2:
			for i in 5:
				var id:String=ids0[i] if s==0 else ids1[i]
				var nick:String=names0[i] if s==0 else names1[i]
				board.append({"team":s,"name":nick,"id":id,"role":["AWP","SUPPORT","RIFLER","IGL","ENTRY"][i],"elo_before":2156+i*81,"kills":17-i+n*2,"deaths":14+i,"assists":5+i,"rating":1.31-.11*i,"headshots":10-i,"damage":1674+i*37,"rounds":22})
		maps.append({"map":["MIRAGE","NUKE","ANCIENT"][n],"score":["9:13","13:8","11:13"][n],"winner":0 if n==1 else 1,"duration_minutes":41+n*3,"scoreboard":board})
	# Deliberately duplicate a visible nick on another ID with no profile.
	maps[1].scoreboard[6].name=names1[0];maps[1].scoreboard[6].erase("headshots")
	# Save the second map in reverse order. Both profile clicks below must
	# follow the displayed ranking, even when two players have the same nick.
	maps[1].scoreboard.reverse()
	var semifinal:=maps[0].duplicate(true) as Dictionary
	semifinal.score="16:4";semifinal.winner=0
	var semi0:={"a":0,"b":1,"round":0,"day":31,"kind":"PLAYED","score":"16:4","best_of":1,"winner":0,"maps":[semifinal]}
	var semi1:={"a":2,"b":3,"round":0,"day":31,"kind":"FORFEIT","score":"","best_of":1,"winner":3,"maps":[],"reason":"Spirals — HazeDrift — травма, нет замены"}
	for i in maps.size():maps[i].winner=0 if i==1 else 3
	var final:={"a":0,"b":3,"round":1,"day":32,"kind":"PLAYED","score":"1:2","best_of":3,"winner":3,"maps":maps}
	return {"name":"ESL Open Cup","start":31,"day":32,"final_offset":1,"final_bo":3,"champion":3,"finalists":[0,3],"teams":[{"key":"player","name":"Nordline","roster":ids0},{"key":"mix_0310","name":"Intensity"},{"key":"mix_0643","name":"Spirals"},{"key":"mix_0918","name":"team_crtVeteran_71","roster":ids1}],"results":[semi0,semi1,final]}
func _run()->void:
	var tied:={"scoreboard":[
		{"team":0,"id":"missing","kills":50},
		{"team":0,"id":"low","rating":1.1,"damage":899,"rounds":10,"kills":20},
		{"team":0,"id":"first","rating":1.1,"damage":900,"rounds":10,"kills":18},
		{"team":0,"id":"second","rating":1.1,"damage":900,"rounds":10,"kills":18},
		{"team":0,"id":"high","rating":1.1,"damage":900,"rounds":10,"kills":19},
		{"team":1,"id":"other","rating":2.0}]}
	var order:=M.ranked_entries(tied,0).map(func(entry):return entry.id)
	if not ok(order==["high","first","second","low","missing"],"Сортировка по RTG, ADR и убийствам"):return
	graphical=DisplayServer.get_name()!="headless"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report-frames="):out=arg.trim_prefix("--report-frames=")
	if not out.is_empty():
		if not ok(out.is_absolute_path() and not out.begins_with("res:") and not out.begins_with("user:"),"Путь QA"):return
		DirAccess.make_dir_recursive_absolute(out)
	var saves:=root.get_node("SaveManager")
	var folder:="user://open_report_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder);saves.set("legacy_path",folder.path_join("none.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var f:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	if not ok(f!=null,"Тестовый слот"):return
	f.store_string(JSON.stringify({"player_name":"HeritageQA","day":60,"elo":1550}));f.close()
	var menu:Control=load("res://scenes/menu.tscn").instantiate()
	menu.set("settings_path",folder.path_join("settings.cfg"));menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu);current_scene=menu
	var until:=Time.get_ticks_msec()+90000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<until:await process_frame
	if not ok(bool(menu.get("menu_boot_complete")),"Меню"):return
	menu.call("_open_slot",1);until=Time.get_ticks_msec()+150000
	while current_scene==menu and Time.get_ticks_msec()<until:await process_frame
	game=current_scene as Control
	if not ok(is_instance_valid(game) and game!=menu and bool(game.get("startup_complete")),"Загрузка игры"):return
	await preload("res://tests/career_computer.gd").enter(self)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1920,1080);await frames()
	var popup:=game.get("role_choice_window") as Window
	if is_instance_valid(popup) and not await press(popup,"PlayerRoleConfirm"):return
	var c:Dictionary=game.get("career");var event:=fixture(c);Circuit.state(c).archive=[event]
	var old:=var_to_bytes(event);var day:int=c.day
	game.get("browser_shell").call("open_site","scene");await frames()
	if not await press(game,"HLTVNav_TOURNAMENTS"):return
	if not await press(game,"TournamentMode1"):return
	if not await press(game,"Filter_done"):return
	if not await press(game,"Select_OPEN:0:31"):return
	if not await press(game,"OpenBracket"):return
	if not await press(game,"Game_OPEN:0:31-open-1"):return
	var technical_note:=game.find_child("OpenCupNote",true,false) as Label
	if not ok(technical_note!=null and technical_note.is_visible_in_tree() and technical_note.text==event.results[1].reason,"Причина технического результата"):return
	for size in [Vector2i(1280,720),Vector2i(2560,1440),Vector2i(1920,1080)]:
		root.size=size
		await frames()
		technical_note=game.find_child("OpenCupNote",true,false) as Label
		if not ok(technical_note!=null and technical_note.is_visible_in_tree() and technical_note.size.y>=technical_note.get_minimum_size().y,"Высота причины при "+str(size)):return
		await snap("technical-"+str(size.x))
	if not await press(game,"Game_OPEN:0:31-open-0"):return
	if not await press(game,"StudioMap_OPEN:0:31-open-0_0"):return
	var semi:=game.get_node_or_null("OpenCircuitScore") as Report
	if not ok(semi!=null and (semi.find_child("CupReportScore",true,false) as Label).text=="16  :  4","Полуфинал BO1"):return
	await snap("semifinal-1920")
	if not await press(semi,"CupReportBack"):return
	if not await press(game,"Game_OPEN:0:31-open-2"):return
	if not await press(game,"StudioMap_OPEN:0:31-open-2_0"):return
	var report:=game.get_node_or_null("OpenCircuitScore") as Report
	if not ok(report!=null and report.visible,"Штатная кнопка не открыла отчёт"):return
	if not ok((report.find_child("CupReportScore",true,false) as Label).text=="9  :  13","Счёт карты"):return
	var side:=report.find_child("CupHeroTeam_1",true,false) as Button
	if not ok(side.text.contains("team_crtVeteran_71"),"Неизвестный соперник"):return
	await snap("report-1920")
	if not await press(report,"CupHeroTeam_1",true):return
	if not ok(report.route=="team" and report.team_index==3,"Неверная заявка"):return
	await snap("team-1920")
	if not await press(report,"CupReportBack"):return
	if not await press(report,"CupMap_1",true):return
	if not ok(report.map_index==1,"Выбрана не та карта"):return
	var top:=report.find_child("CupPlayer_1_0",true,false) as Button
	if not ok(top!=null and top.get_meta("recorded_person_id")==event.teams[3].roster[0],"Лидер второй карты"):return
	var badge:=top.find_child("FaceitLevelBadge",true,false) as TextureRect
	if not ok(badge!=null and badge.get_meta("elo")==2156 and badge.get_meta("level")==11,"Уровень FACEIT по ELO матча"):return
	if not await press(report,"CupPlayer_1_0",true):return
	var q:=game.get_node_or_null("QuickPlayerProfile") as Window
	if not ok(q!=null and q.visible and q.get_meta("cup_person_id")==event.teams[3].roster[0],"Не открылся профиль по ID"):return
	await snap("profile-1920")
	if not await press(q,"QuickProfileClose"):return
	if not ok(report.visible and report.map_index==1,"Утрачена выбранная карта"):return
	if not await press(report,"CupPlayer_1_1",true):return
	if not ok(report.route=="player" and report.player.id!=event.teams[3].roster[0] and M.num(report.player,"headshots")=="—","Одноимённый участник/HS"):return
	var note:=report.find_child("CupArchiveNote",true,false) as Label
	if not ok(note!=null and note.is_visible_in_tree() and note.size.y>=44 and report.size.x<=1040,"Архивное пояснение не помещается"):return
	await snap("archive-1920")
	if not await press(report,"CupReportBack"):return
	if not ok(report.map_index==1 and report.gui_get_focus_owner().name=="CupPlayer_1_1","Фокус и карта не вернулись"):return
	for dims:Vector2i in [Vector2i(1280,720),Vector2i(1050,900),Vector2i(2560,1440)]:
		root.size=dims;await frames(10)
		if not ok(report.content.get_global_rect().end.x<=report.size.x+1,"Горизонтальная обрезка "+str(dims)):return
		await snap("report-"+str(dims.x))
	if not await press(report,"CupReportBack"):return
	# Corrupt/old rows with no a/b must remain clickable as a side, never guess the entrant.
	var api=load("res://scripts/open_circuit_score_ui.gd")
	var legacy:Dictionary={"maps":[{"map":"NUKE","scoreboard":[{"name":"Старый ник","team":0}]}]}
	api._open(game,event,legacy,0);await frames()
	report=game.get_node_or_null("OpenCircuitScore")
	if not ok(report.find_child("FaceitLevelBadge",true,false)==null,"Придуман уровень без ELO"):return
	if not await press(report,"CupHeroTeam_0"):return
	if not ok(report.unknown_side==0 and report.team_index==-1,"Угадана команда старого отчёта"):return
	if not await press(report,"CupTeamPlayer_0"):return
	if not ok(report.route=="player" and M.kda(report.player)=="— / — / —","Утраченные данные подменены нулями"):return
	for i in 3:
		if not await press(report,"CupReportBack"):return
	if not ok(var_to_bytes(event)==old and int(c.day)==day and game.get_node_or_null("OpenCircuitScore")==null,"Изменение сейва либо окно не закрыто"):return
	print("PASS OPEN CUP REPORT ",checks," checks; menu > career > HLTV > tournament > bracket > selected map > teams / verified and archived players > same map; no save mutation")
	game.queue_free();await frames();saves.call("leave_slot");saves.call("delete_slot",1);quit()
