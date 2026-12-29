extends SceneTree
## Temporary real old-format slot; user path through the native FACEIT shell.
## Fixture supplies evidence only in the isolated career. No time or match simulation.
const L=preload("res://scripts/faceit_monthly_ladder.gd")
const Table=preload("res://scripts/faceit_monthly/table.gd")
var game:Control
var out:=""
var checks:=0
var graphical:=false
func _initialize()->void:_run.call_deferred()
func frames(n:int=4)->void:
	for i in n:await process_frame
func ok(value:bool,msg:String)->bool:
	checks+=1
	if not value:push_error("MONTHLY RANKING: "+msg);quit(1)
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
	if game!=null and is_instance_valid(game.get("page_scroll")) and game.get("page_scroll").is_ancestor_of(b):
		game.get("page_scroll").ensure_control_visible(b)
	b.grab_focus();await frames(3)
	if physical and graphical:
		var w:=b.get_window()
		var v:=b.get_global_rect().get_center()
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
func prepare(c:Dictionary)->Array:
	var ledger:=L.state(c)
	var key:=str(L.month(int(c.day)))
	var chosen:Array=[]
	for p in c.faceit_players:
		if not L.npc_eligible(p) or L.Moderation.banned(c,p.id,c.day):continue
		chosen.append(p)
		if chosen.size()==26:break
	var data:Dictionary={}
	for i in chosen.size():
		var p:Dictionary=chosen[i];p.elo=2910-i*22
		if i==0:p["faceit_name"]="fiveskill"
		if i==1:p["faceit_name"]="tom1ch"
		if i==2:p["faceit_name"]="saturn_outside"
		p["preferred_role"]=["AWP","IGL","RIFLER","ENTRY","SUPPORT"][i%5]
		data[p.id]={"played":12+i%8,"wins":4+i%10,"name":p.get("faceit_name",p.name),"elo":p.elo,"serial":i+1}
	var pro:Dictionary=chosen[24];pro.career_life["club"]="QA PRO";pro.elo=3414
	var almost:Dictionary=chosen[25];data[almost.id].played=9;data[almost.id].wins=5
	data["you"]={"played":12,"wins":7,"name":"Glimmer","elo":1550,"serial":27}
	ledger.months={key:data.duplicate(true)};ledger.global_months={key:data.duplicate(true)};ledger.global_partial={}
	var old:={"top":[{"id":chosen[1].id,"name":"winter_echo","rank":1,"elo":1854,"prize":250}],"paid":250,"eligible":1,"pool":900,"own":{}}
	ledger.archive={str(int(key)-1):old,str(int(key)-2):{"top":[],"eligible":0,"ranking":"elo","paid":0,"pool":900}}
	ledger.global_archive={}
	return [chosen[0].id,pro.id,almost.id,key]

func type_query(value:String)->void:
	var field:=await node(game,"MonthlySearchInput") as LineEdit
	field.grab_focus();field.select_all()
	if value.is_empty():
		var d:=InputEventKey.new();d.keycode=KEY_BACKSPACE;d.pressed=true;field.get_viewport().push_input(d,true)
	else:
		for i in value.length():
			var d:=InputEventKey.new();d.unicode=value.unicode_at(i);d.pressed=true;field.get_viewport().push_input(d,true)
	await frames(4)

func board()->Table:return game.find_child("MonthlyLadderBoard",true,false) as Table
func has_text(p:Node,s:String)->bool:
	for l in p.find_children("*","Label",true,false):
		if l.is_visible_in_tree() and l.text.contains(s):return true
	return false
func top_scroll()->void:
	var sc:=game.get("page_scroll") as ScrollContainer
	sc.scroll_vertical=0;await frames(4)
func _run()->void:
	graphical=DisplayServer.get_name()!="headless"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report-frames="):out=arg.trim_prefix("--report-frames=")
	if not out.is_empty():
		if not ok(out.is_absolute_path() and not out.begins_with("res:") and not out.begins_with("user:"),"Путь QA"):return
		DirAccess.make_dir_recursive_absolute(out)
	var saves:=root.get_node("SaveManager")
	var folder:="user://monthly_view_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder);saves.set("legacy_path",folder.path_join("none.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var f:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	if not ok(f!=null,"Тестовый слот"):return
	f.store_string(JSON.stringify({"player_name":"Glimmer","day":60,"elo":1550}));f.close()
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
	var c:Dictionary=game.get("career");var ids:=prepare(c);var day:int=c.day
	var state:=L.state(c);var frozen:=var_to_bytes(state)
	game.get("browser_shell").call("open_site","faceit");await frames()
	if not await press(game,"FaceitLogin_main"):return
	if not await press(game,"FaceitNavLADDER"):return
	if not ok(game.get("active_page")=="LADDER","Обычный рейтинг"):return
	await top_scroll();await snap("00-reference-1920")
	if not await press(game,"FaceitNavFACEIT_MONTHLY",true):return
	if not ok(board()!=null and board().rows.size()==25 and has_text(game,"$900"),"Не открылась таблица OPEN"):return
	if not ok(board().rows[0].id==ids[0] and int(board().rows[0].prize)==250,"Зачёт или приз OPEN"):return
	var elo_text:=board().find_child("MonthlyRowElo",true,false) as Label
	if not ok(elo_text!=null and elo_text.text=="2910" and elo_text.size.x>=36,"Число ELO в таблице обрезано"):return
	if not ok(game.get_meta("applied_shell_skin")=="faceit_leaderboards" and game.find_child("FaceitTopElo",true,false)!=null,"Страница не использует ту же шапку FACEIT"):return
	await top_scroll();await snap("01-open-1920")
	if not await press(game,"MonthlyNextPage",true):return
	if not ok(int(game.get_meta("monthly_ladder_page"))==1 and board().find_child("MonthlyRank11",true,false)!=null,"Страница 2"):return
	var jump:=board().find_child("MonthlyPageJump",true,false) as SpinBox;jump.value=3
	if not await press(game,"MonthlyGo"):return
	if not ok(board().find_child("MonthlyRank21",true,false)!=null,"Переход на стр. 3"):return
	if not await press(game,"MonthlySortPLAYED",true):return
	if not ok(int(game.get_meta("monthly_ladder_page"))==0 and int(board().find_children("MonthlyRank*","HBoxContainer",true,false)[0].get_meta("official_rank"))!=1,"Сортировка не меняет официальное место"):return
	await type_query(str(ids[1]))
	if not ok(board().caption.text.begins_with("По запросу: 1") and has_text(board(),"Проф. контракт") and not has_text(board(),"fiveskill"),"Игрок вне OPEN по ID"):return
	await type_query(str(ids[2]))
	if not ok(has_text(board(),"До допуска: 1 матч."),"Девять подтверждённых матчей"):return
	await type_query("nobody_had_this_exact_nick_monthly")
	if not ok(has_text(board(),"Ник или ID не найден"),"Пустой поиск"):return
	await type_query("fiveskill")
	var field:=board().search
	if not ok(board().find_child("MonthlyRank1",true,false)!=null and field.has_focus(),"Живой поиск по нику и фокус"):return
	if not await press(game,"MonthlyProfile1",true):return
	if not ok(game.get("active_page")=="PROFILE" and game.get("profile_id")==ids[0],"Не тот профиль"):return
	if not await press(game,"ProfileBack"):return
	if not ok(game.get("active_page")=="FACEIT_MONTHLY" and board().search.text=="fiveskill" and game.get_meta("monthly_ladder_order")=="PLAYED","Назад потерял поиск/сортировку"):return
	if not await press(game,"MonthlyRankLink1"):return
	if not ok(board().search.text=="" and board().rows.size()==25 and game.get_meta("monthly_ladder_order")=="RANK","Возврат из поиска к официальному месту"):return
	if not await press(game,"MonthlyOwnPosition",true):return
	if not ok(int(game.get_meta("monthly_ladder_page"))==2 and board().find_child("MonthlyRank25",true,false).get_meta("row_id")=="you","Моё место"):return
	if not await press(game,"MonthlyGlobalLadder",true):return
	if not ok(board().rows[0].id==ids[1] and int(board().rows[0].prize)==2500 and has_text(game,"$9 000"),"GLOBAL: профессионал и приз"):return
	await top_scroll();await snap("02-global-1920")
	if not await press(game,"MonthlyOpenLadder",true):return
	if not await press(game,"MonthlyArchive"+str(int(ids[3])-1),true):return
	if not ok(board().legacy and has_text(game,"Архив по старым правилам") and not has_text(board(),"До лидера") and has_text(game,"нет личного результата"),"Старый архив без результата и роли"):return
	await top_scroll();await snap("03-archive-1920")
	var picker:=game.find_child("MonthlyLadderMonth",true,false) as OptionButton
	picker.select(2);picker.item_selected.emit(2);await frames()
	if not ok(has_text(board(),"Допущенные игроки не записаны"),"Пустой архив через выбор месяца"):return
	if not await press(game,"MonthlyCurrent",true):return
	if not await press(game,"MonthlyRulesToggle"):return
	if not ok(has_text(game,"Первого числа зачёт обнуляется"),"Правила зачёта"):return
	if not await press(game,"MonthlyRulesToggle"):return
	await type_query("fiveskill");await type_query("")
	if not ok(board().search.text=="" and board().find_children("MonthlyRank*","HBoxContainer",true,false).size()==10,"Очистка вернула таблицу"):return
	for dims:Vector2i in [Vector2i(1280,720),Vector2i(1050,900),Vector2i(2560,1440)]:
		root.size=dims;await frames(14);await top_scroll()
		var sc:=game.get("page_scroll") as ScrollContainer
		var enclosing:=sc.get_global_rect()
		var box:=game.find_child("MonthlyRanking",true,false) as Control
		if not ok(box.get_global_rect().end.x<=enclosing.end.x+1 and board().search.get_global_rect().end.x<=enclosing.end.x+1,"Горизонтальная обрезка "+str(dims)):return
		await snap("04-open-"+str(dims.x))
	if not ok(var_to_bytes(state)==frozen and int(c.day)==day,"UI изменил турнирный учёт или день"):return
	print("PASS FACEIT MONTHLY RANKING ",checks," checks; menu > browser > faceit sign-in > ranking / monthly > parties, current and legacy months > nickname, sort, position, profile and back")
	game.queue_free();await frames();saves.call("leave_slot");saves.call("delete_slot",1);quit()

