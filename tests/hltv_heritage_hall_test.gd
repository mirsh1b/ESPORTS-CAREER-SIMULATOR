extends SceneTree
## Opt-in short native UI review, isolated old-format slot. Never opens user careers,
## advances a day, runs a simulation, or injects demo rows into the production UI.
const Cups=preload("res://scripts/tournaments.gd")
const Ranking=preload("res://scripts/hltv_teams/heritage/ranking.gd")
const TrophyView=preload("res://scripts/hltv_teams/heritage/trophy_view.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")
const TEAM="VRS001"
var game:Control
var board:Ranking
var failed:=false
var out:=""
var graphical:=false
var render_smoke:=false
func _initialize()->void:call_deferred("_run")
func check(ok:bool,msg:String)->bool:
	if not ok:
		failed=true
		push_error("HERITAGE: "+msg)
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
func window_click(win:Window,id:String)->bool:
	if not graphical:return await click(win,id)
	var b:=await wait_node(win,id) as Button
	if not check(is_instance_valid(b) and not b.disabled,"Нет экранной кнопки "+id):return false
	var point:=b.get_global_rect().get_center()
	var point_on_root:=point if win==root else point+Vector2(win.position)
	# Push through the root: an embedded Window does not own the OS mouse.
	var coord:=root.get_stretch_transform()*point_on_root
	var physical:=Vector2(root.position)+coord
	var fired:=[false]
	b.pressed.connect(func():fired[0]=true,CONNECT_ONE_SHOT)
	if "--heritage-native-pointer" in OS.get_cmdline_user_args():
		# Optional supervised OS-driver path; no external tools are required by default.
		print("NATIVE POINTER %d %d"%[roundi(physical.x),roundi(physical.y)])
		var deadline:=Time.get_ticks_msec()+3500
		while not fired[0] and Time.get_ticks_msec()<deadline:await process_frame
	else:
		root.warp_mouse(point_on_root);await frames(3)
		var move:=InputEventMouseMotion.new();move.position=point_on_root;move.global_position=point_on_root
		root.push_input(move,true);await frames(1)
		var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true
		press.position=point_on_root;press.global_position=point_on_root;press.button_mask=MOUSE_BUTTON_MASK_LEFT
		root.push_input(press,true);await frames(1)
		var release:=press.duplicate() as InputEventMouseButton;release.pressed=false;release.button_mask=0
		root.push_input(release,true)
	await frames()
	if not check(fired[0],"Настоящий клик не дошёл до "+id):return false
	return true
func snap(name:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	if not check(frame!=null and not frame.is_empty(),"Нет кадра из Godot"):return
	check(frame.save_png(out.path_join(name+".png"))==OK,"Не удалось записать кадр")
func _label_font(parent:Node,caption:String,font:Font)->bool:
	for item in parent.find_children("*","Label",true,false):
		var label:=item as Label
		if label.text==caption and label.get_theme_font("font")==font:return true
	return false
func _cup(edition:int,start:int)->Dictionary:
	var a:=TEAM;var b:="VRS007";var c:="AUR"
	var fin:={"final":true,"day":start+3,"a":a,"b":b,"a_maps":2,"b_maps":0,"winner":a,"maps":[{"map":"MIRAGE","a":13,"b":8},{"map":"NUKE","a":13,"b":9}]}
	var series:Array=[]
	for pair in [[a,b,0],[a,c,1],[b,c,2]]:
		series.append({"a":pair[0],"b":pair[1],"winner":pair[0],"a_maps":1,"b_maps":0,"day":start+int(pair[2]),"final":false,"maps":[{"map":"MIRAGE","a":13,"b":9}]})
	series.append(fin)
	return {"name":"Premier Cup","tier":"T1","edition":edition,"start":start,"prize":120000,"finished":true,"champion":a,"runner_up":b,"finalists":[a,b],"teams":[a,b,c],"table":{a:{"wins":2,"losses":0},b:{"wins":1,"losses":1},c:{"wins":0,"losses":2}},"matches":series}
func _run()->void:
	graphical=DisplayServer.get_name()!="headless"
	for arg in OS.get_cmdline_user_args():
		if arg=="--heritage-render-smoke":render_smoke=true
		if arg.begins_with("--heritage-frames="):out=arg.trim_prefix("--heritage-frames=")
	if not out.is_empty():
		if not check(out.is_absolute_path() and not out.begins_with("res:") and not out.begins_with("user:"),"Нужна отдельная абсолютная папка кадров"):return
		DirAccess.make_dir_recursive_absolute(out)
	if not await boot_isolated():return
	var career:Dictionary=game.get("career")
	var state:=Cups.state(career)
	# Only this disposable QA slot contains these sample records.
	state.archive=[_cup(2,28),_cup(5,70),_cup(7,92)]
	state.archive[0].name="IEM Cologne";state.archive[1].name="BLAST Rivals";state.archive[2].name="IEM Cologne"
	state.archive[0].tier="t1" # Legacy text is normalized in counts AND rows.
	state.clubs[TEAM].titles=3;state.clubs[TEAM].wins=12;state.clubs[TEAM].series=18;state.clubs[TEAM].prize=276000
	var archival_before:PackedByteArray=var_to_bytes(state.archive)
	var day_before:=int(career.day)
	game.get("browser_shell").call("open_site","scene")
	await frames()
	if not out.is_empty():
		await wait_node(game,"HLTVNav_CLUBS");await frames(8);await snap("ranking-entry-1920")
	if not await click(game,"HLTVNav_CLUBS"):return
	board=await wait_node(game,"HLTVTeamsDirectory") as Ranking
	if not check(board!=null,"Нет настоящего каталога HLTV"):return
	if not await click(board,"HLTVSceneTeam_"+TEAM):return
	if not check(board.left.get_rect().end.x<=board.right.position.x and board.left.size.x>board.right.size.x,"Таблица должна быть слева, досье справа"):return
	if not check(_label_font(board.left,"Рейтинг клубов",K.BOLD) and _label_font(board.right,"Основной состав",K.BOLD),"Заголовок не использует общий HLTV Inter Bold"):return
	var next_page:=board.find_child("HLTVSceneNext",true,false) as Button
	var club_link:=board.find_child("HLTVSceneClub_"+TEAM,true,false) as Button
	if not check(next_page!=null and next_page.find_next_valid_focus()==club_link,"После таблицы Tab должен переходить к карточке клуба"):return
	print("HERITAGE STAGE: menu → saved career → HLTV → ranking → selected club")
	var search:=board.find_child("HLTVSceneSearch",true,false) as LineEdit
	search.text="несуществующий-клуб";search.text_changed.emit(search.text);search.text_submitted.emit(search.text)
	await frames()
	if not check(board.rows.is_empty(),"Пустой поиск не опустошил таблицу"):return
	search.text="furia";search.text_changed.emit(search.text);search.text_submitted.emit(search.text);await frames()
	if not check(board.rows.size()==1 and str(board.rows[0].tag)==TEAM,"Поиск по клубу"):return
	search.text="";search.text_changed.emit("");search.text_submitted.emit("");await frames()
	if not await click(board,"PageSection_T2"):return
	if not check(not board.rows.is_empty() and board.rows.all(func(r):return r.tier=="T2"),"Фильтр Т2"):return
	if not await click(board,"PageSection_"):return
	var sort:=board.find_child("HLTVSceneSort",true,false) as OptionButton
	sort.select(4);sort.item_selected.emit(4);await frames()
	if not check(str(board.view_state.sort)=="name","Сортировка"):return
	if not await click(board,"HLTVSceneNext"):return
	if not check(int(board.view_state.page)==1,"Переход на страницу 2"):return
	if not await click(board,"HLTVScenePrevious"):return
	sort=board.find_child("HLTVSceneSort",true,false);sort.select(0);sort.item_selected.emit(0);await frames()
	if not await click(board,"HLTVSceneTeam_"+TEAM):return
	var later_id:="HLTVRankingTrophies_"+str(board.rows[8].tag)
	var late:=await wait_node(board,later_id) as Button
	late.grab_focus()
	root.size=Vector2i(1600,1000);await frames(12)
	late=await wait_node(board,later_id) as Button
	if not check(late!=null and root.gui_get_focus_owner()==late,"Потерян фокус отложенной строки после resize"):return
	root.size=Vector2i(1920,1080);await frames(12)
	await snap("ranking-1920")
	if not await click(board,"HLTVRankingTrophies_"+TEAM):return
	var hall:=game.get_node_or_null("HLTVClubTitlesDialog") as Window
	if not check(is_instance_valid(hall) and hall.visible and hall.get_meta("title_keys").size()==3,"Неверный архив"):return
	if not check(hall.size.x<game.get_viewport_rect().size.x and hall.size.y<game.get_viewport_rect().size.y*.88,"Коллекция должна быть компактным окном поверх рейтинга"):return
	if not check(_label_font(hall,"Выигранные турниры",K.BOLD),"У архива трофеев нештатный шрифт"):return
	var oldest:=hall.find_child("HLTVClubTitle_2",true,false) as Button
	if not check(oldest!=null and str(oldest.get_meta("display_tier",""))=="T1","Старый t1 отображён как неизвестный"):return
	var orbit:=await wait_node(hall,"HLTVTrophyOrbit") as TrophyView
	if not check(is_instance_valid(orbit) and orbit.get_node_or_null("AwardViewport/AwardTurntable")!=null,"Нет 3D-объекта"):return
	if not check(orbit.current_key==hall.get_meta("title_keys")[0] and orbit.shape=="iem" and orbit.engraving.text=="IEM Cologne · №7","Не та выбранная награда"):return
	if not check(orbit.size.x<hall.size.x*.40 and orbit.size.y<hall.size.y*.40,"3D-предмет занимает слишком много места"):return
	await frames(12);await snap("trophies-1920")
	var original_pixels:=0
	if graphical:original_pixels=hash(orbit.stage.get_texture().get_image().get_data())
	if graphical:
		var p:=orbit.get_global_rect().get_center()
		var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=p
		press.global_position=p;press.button_mask=MOUSE_BUTTON_MASK_LEFT
		var hover:=InputEventMouseMotion.new();hover.position=p;hover.global_position=p
		hall.push_input(hover,true);await frames(1)
		hall.push_input(press,true);await frames(1)
		var motion:=InputEventMouseMotion.new();motion.position=p+Vector2(82,6);motion.relative=Vector2(82,6);motion.button_mask=MOUSE_BUTTON_MASK_LEFT
		motion.global_position=motion.position
		hall.push_input(motion,true);await frames(1)
		print("HERITAGE: native drag yaw = ",orbit.yaw)
		press.button_mask=0;press.pressed=false;press.position=motion.position;hall.push_input(press,true)
		await frames()
		if not check(absf(orbit.yaw)>.1 and absf(orbit.turntable.rotation.y)>.1,"Перетаскивание не повернуло реальную сетку"):return
		if not check(hash(orbit.stage.get_texture().get_image().get_data())!=original_pixels,"Пиксели 3D-вида не изменились после drag"):return
	else:
		# Dummy display has no pixels. Exercise the actual accessible control, never claim a screenshot.
		if not await click(hall,"HLTVRotateRight"):return
		if not check(absf(orbit.turntable.rotation.y)>.1,"Кнопка не повернула 3D-объект"):return
	await snap("trophies-rotated")
	if not await click(hall,"HLTVResetTrophy"):return
	if not check(is_zero_approx(orbit.yaw),"Сброс ракурса"):return
	if graphical:
		orbit.grab_focus()
		var key:=InputEventKey.new();key.keycode=KEY_RIGHT;key.pressed=true;hall.push_input(key,true)
		key.pressed=false;hall.push_input(key,true);await frames()
		if not check(orbit.yaw>.1,"Стрелка не повернула модель"):return
		if not await click(hall,"HLTVResetTrophy"):return
	if not await click(hall,"HLTVClubTitle_2"):return
	if not check(orbit.get_instance_id()==(hall.find_child("HLTVTrophyOrbit",true,false)).get_instance_id() and orbit.current_key==hall.get_meta("title_keys")[2] and orbit.engraving.text=="IEM Cologne · №2","Повторный титул потерял выпуск"):return
	if not await window_click(hall,"HLTVClubTitle_1"):return
	if not check(orbit.current_key==hall.get_meta("title_keys")[1] and orbit.shape=="blast" and orbit.engraving.text=="BLAST Rivals · №5","Не сменилась модель серии"):return
	await snap("trophies-other-edition")
	if not await window_click(hall,"HLTVClubTitleReport"):return
	var report:=game.get_node_or_null("TournamentResultDialog") as Window
	if not check(is_instance_valid(report) and report.get_meta("hltv_title_edition")==hall.get_meta("title_keys")[1],"Открыт другой выпуск"):return
	root.size=Vector2i(1600,1000);await frames(8)
	(report as AcceptDialog).get_ok_button().pressed.emit();await frames(6)
	if not check(hall.visible,"Возврат из отчёта"):return
	if not check(hall.gui_get_focus_owner()!=null and hall.gui_get_focus_owner().get_meta("edition_key","")==hall.get_meta("title_keys")[1],"После resize фокус у другого выпуска"):return
	if not await click(hall,"HLTVHallBack"):return
	if not check(game.get_node_or_null("HLTVClubTitlesDialog")==null,"Зал не освобождён"):return
	var resolutions:Array=[] if render_smoke or not graphical else [Vector2i(1280,720),Vector2i(2560,1440),Vector2i(1050,900)]
	for size_px:Vector2i in resolutions:
		root.size=size_px;await frames(8)
		if size_px==Vector2i(1050,900):
			(game.get("page_scroll") as ScrollContainer).scroll_vertical=0;await frames(4)
			await snap("ranking-1050-initial")
		if not await click(board,"HLTVSceneTeam_"+TEAM):return
		await snap("ranking-%d"%size_px.x)
		if size_px==Vector2i(1050,900) and not check(board.stacked_layout and board.left.get_rect().end.y<=board.right.position.y,"В узкой раскладке досье должно быть под таблицей"):return
		if not await click(board,"HLTVPreviewTrophies_"+TEAM):return
		hall=game.get_node_or_null("HLTVClubTitlesDialog")
		await frames(5);await snap("trophies-%d"%size_px.x)
		if not await click(hall,"HLTVCloseTitles"):return
	var empty_tag:=""
	for candidate:Dictionary in board.rows:
		if int(candidate.get("titles",0))==0:empty_tag=str(candidate.tag);break
	if not check(not empty_tag.is_empty(),"Нет пустого клуба в фикстуре"):return
	if not await click(board,"HLTVRankingTrophies_"+empty_tag):return
	hall=game.get_node_or_null("HLTVClubTitlesDialog");await frames()
	if not check(hall.find_child("HLTVTrophyOrbit",true,false)==null and hall.get_meta("title_keys").is_empty(),"Пустой клуб получил вымышленную награду"):return
	if not await click(hall,"HLTVCloseTitles"):return
	if not check(var_to_bytes(state.archive)==archival_before and day_before==int(career.day),"Представление изменило архив или дату"):return
	# Source the extra receipts from this disposable career, just like the real button.
	var retained:Array=state.archive
	state.archive=retained.duplicate(true)
	for i in 9:
		var extra:=_cup(20+i,4+i*4)
		extra.name="Наследие";extra.tier="legacy"
		extra.matches=[]
		state.archive.append(extra)
	var cancelled:=_cup(80,42);cancelled.status="CANCELLED";state.archive.append(cancelled)
	var future:=_cup(81,45);future.matches.back().day=int(career.day)+1;state.archive.append(future)
	if not await click(board,"HLTVRankingTrophies_"+TEAM):return
	hall=game.get_node_or_null("HLTVClubTitlesDialog")
	if not check(hall.get_meta("title_keys").size()==12 and hall.find_child("HLTVClubTitle_5",true,false)==null,"Коллекция должна строить только текущую страницу"):return
	if not await click(hall,"HLTVHallNext"):return
	if not await click(hall,"HLTVClubTitle_5"):return
	await snap("trophies-paged-legacy")
	var old_row:=hall.find_child("HLTVClubTitle_5",true,false) as Button
	if not check(old_row.get_meta("display_tier")=="Не указан" and _label_font(hall,"Финал не сохранился",K.REG),"Старые данные дополнены выдуманными сведениями"):return
	# A stale receipt cannot open another edition of the same tournament.
	state.archive=[]
	if not await window_click(hall,"HLTVClubTitleReport"):return
	if not check(hall.visible and game.get_node_or_null("TournamentResultDialog")==null and _label_font(hall,"Этот выпуск больше не хранится в архиве.",K.REG),"Устаревшая награда открыла чужой отчёт"):return
	if not await click(hall,"HLTVCloseTitles"):return
	state.archive=[]
	if not await click(board,"HLTVRankingTrophies_"+TEAM):return
	hall=game.get_node_or_null("HLTVClubTitlesDialog")
	if not check(hall.get_meta("title_keys").is_empty() and hall.find_child("HLTVTrophyOrbit",true,false)==null and hall.find_child("HLTVClubTitleReport",true,false)==null,"Счётчик без выпуска породил награду"):return
	await snap("trophies-missing")
	if not await click(hall,"HLTVCloseTitles"):return
	state.archive=retained
	if not check(var_to_bytes(state.archive)==archival_before and int(career.day)==day_before,"Нарушена неизменность исходного тестового архива"):return
	print("PASS: Heritage ranking, filters, paging, reset, exact report/back, late focus, archive tiers and read-only archive; ", "actual pointer/keyboard and rendered pixels" if graphical else "headless button/mesh checks only")
	var saves:=root.get_node("SaveManager")
	game.queue_free();await frames();saves.call("leave_slot");saves.call("delete_slot",1);quit()


func boot_isolated()->bool:
	var saves:=root.get_node("SaveManager")
	var folder:="user://heritage_qa_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("none.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var f:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	if not check(f!=null,"Тестовый слот недоступен"):return false
	f.store_string(JSON.stringify({"player_name":"HeritageQA","day":100,"elo":1550}));f.close()
	var menu:Control=load("res://scenes/menu.tscn").instantiate()
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu);current_scene=menu
	var deadline:=Time.get_ticks_msec()+90000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline:await process_frame
	if not check(bool(menu.get("menu_boot_complete")),"Меню не готово"):return false
	menu.call("_open_slot",1)
	deadline=Time.get_ticks_msec()+150000
	while current_scene==menu and Time.get_ticks_msec()<deadline:await process_frame
	game=current_scene as Control
	if not check(is_instance_valid(game) and game!=menu and bool(game.get("startup_complete")),"Карьера не загружена"):return false
	await preload("res://tests/career_computer.gd").enter(self)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1920,1080)
	await frames()
	var role:Window=game.get("role_choice_window")
	if is_instance_valid(role):
		if not await click(role,"PlayerRoleConfirm"):return false
	return true
