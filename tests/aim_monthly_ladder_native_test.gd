extends SceneTree
# Isolated review driver: menu -> disposable slot -> in-game browser -> AIM HUB -> Ладдер месяца.
const Monthly=preload("res://scripts/aim_monthly.gd")
const Dates=preload("res://scripts/career_dates.gd")
const Aim=preload("res://scripts/aim_hub.gd")
var game:Control
var out:=""
var failed:=false
func _initialize()->void: call_deferred("_run")
func ok(value:bool,message:String)->bool:
	if not value:
		failed=true
		push_error("AIM_MONTHLY QA: "+message)
		quit(1)
	return value
func frames(n:int=5)->void:
	for i in n: await process_frame
func find_visible(p:Node,key:String)->Control:
	var until:=Time.get_ticks_msec()+6500
	while is_instance_valid(p) and Time.get_ticks_msec()<until:
		var c:=p.find_child(key,true,false) as Control
		if is_instance_valid(c) and c.is_visible_in_tree():return c
		await process_frame
	return null
func press(p:Node,key:String,mouse:bool=true)->bool:
	var b:=await find_visible(p,key) as Button
	if not ok(is_instance_valid(b) and not b.disabled,"Нет кнопки "+key):return false
	if not mouse:
		b.grab_focus();b.pressed.emit();await frames();return true
	var sc:=game.get("page_scroll") as ScrollContainer
	if is_instance_valid(sc) and sc.is_ancestor_of(b):sc.ensure_control_visible(b);await frames(3)
	b.grab_focus()
	var pt:=b.get_global_rect().get_center()
	root.warp_mouse(pt)
	var motion:=InputEventMouseMotion.new();motion.position=pt;motion.global_position=pt;root.push_input(motion,true)
	await frames(1)
	var hit:=[false];b.pressed.connect(func():hit[0]=true,CONNECT_ONE_SHOT)
	var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.position=pt;event.global_position=pt;event.pressed=true;event.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true);await frames(1)
	event=event.duplicate();event.pressed=false;event.button_mask=0;root.push_input(event,true)
	await frames()
	return ok(hit[0],"Клик не дошёл: "+key+" "+str(pt))
func snap(label:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	root.warp_mouse(Vector2(2,2));await frames(3);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();ok(img!=null and not img.is_empty() and img.save_png(out.path_join(label+".png"))==OK,"Кадр "+label)
func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--aim-frames="):out=arg.trim_prefix("--aim-frames=")
	if not out.is_empty():
		if not ok(out.is_absolute_path() and not out.begins_with("res:") and not out.begins_with("user:"),"Нужна отдельная абсолютная папка кадров"):return
		DirAccess.make_dir_recursive_absolute(out)
	var saves:=root.get_node("SaveManager")
	var folder:="user://aim_monthly_qa_%s"%Time.get_ticks_usec()
	saves.set("slot_directory",folder);saves.set("legacy_path",folder.path_join("none.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var f:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	if not ok(f!=null,"Изолированный слот"):return
	f.store_string(JSON.stringify({"player_name":"SilentRook","day":100,"elo":1550}));f.close()
	var menu:Control=load("res://scenes/menu.tscn").instantiate()
	menu.set("settings_path",folder.path_join("settings.cfg"));menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu);current_scene=menu
	var deadline:=Time.get_ticks_msec()+100000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline:await process_frame
	if not ok(bool(menu.get("menu_boot_complete")),"Меню"):return
	menu.call("_open_slot",1)
	deadline=Time.get_ticks_msec()+150000
	while current_scene==menu and Time.get_ticks_msec()<deadline:await process_frame
	game=current_scene as Control
	if not ok(is_instance_valid(game) and game!=menu and bool(game.get("startup_complete")),"Загрузка карьеры"):return
	await preload("res://tests/career_computer.gd").enter(self)
	game.call("_set_ui_preferences","ru",1.0,false,false);root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1920,1080);await frames()
	var role:Window=game.get("role_choice_window")
	if is_instance_valid(role):
		var confirm:=role.find_child("PlayerRoleConfirm",true,false) as Button
		if not ok(is_instance_valid(confirm),"Подтвердить роль"):return
		confirm.pressed.emit();await frames()
	var c:Dictionary=game.get("career")
	var month:=Monthly.state(c)
	var life:=Aim.state(c)
	var day:=int(c.day)
	var all:Array=c.faceit_players
	if not ok(all.size()>=18,"Нет тестовых участников"):return
	var rows:Dictionary={}
	life.elo=190;life.peak=208;life.played=12;life.ranked_played=12;life.wins=7;life.losses=5;life.rating_version=Aim.RATING_VERSION
	for i in 18:
		var player:Dictionary=all[i]
		var id:=str(player.id)
		var won:=24-i%13;var lost:=8+i%9
		rows[id]={"id":id,"name":str(player.name),"elo":388-i*17,"played":won+lost,"wins":won,"losses":lost}
		life.npc_delta[id]=540-i*19
		life.npc_stats[id]={"played":won+lost,"ranked_played":won+lost,"wins":won,"losses":lost,"peak":610-i*16}
	rows["you"]={"id":"you","name":str(c.player_name),"elo":190,"played":12,"wins":7,"losses":5}
	var bounds:=Dates.month_bounds(day)
	month.active={"start":bounds.x,"end":bounds.y,"tracked_from":bounds.x,"matches":240,"rows":rows}
	var saved:=Monthly.standings(month.active).duplicate(true)
	var ar1:=Dates.month_bounds(bounds.x-1);var ar2:=Dates.month_bounds(ar1.x-1)
	month.archives=[{"start":ar1.x,"end":ar1.y,"closed_day":ar1.y+1,"fund":600,"matches":238,"rows":saved.duplicate(true),"awards":{str(saved[0].id):235,str(saved[1].id):150,str(saved[2].id):100,"you":40}},{"start":ar2.x,"end":ar2.y,"closed_day":ar2.y+1,"fund":0,"matches":0,"rows":[],"awards":{}}]
	month.earned={"you":40};month.pending={"%d:you"%ar1.x:40}
	var archive_bytes:=var_to_bytes(month.archives);var active_bytes:=var_to_bytes(month.active)
	game.get("browser_shell").call("open_site","aim");await frames(10)
	if not await press(game,"AimTabLADDER"):return
	var ref:=await find_visible(game,"AimLadderTable")
	if not ok(ref!=null,"Общий ладдер"):return
	var ref_rect:=ref.get_global_rect()
	await snap("reference-lifetime-1920")
	if not await press(game,"AimTabMONTHLY"):return
	var board:=await find_visible(game,"AimMonthlyTable")
	if not ok(board!=null and absf(board.get_global_rect().position.x-ref_rect.position.x)<2.0 and absf(board.size.x-ref_rect.size.x)<2.0,"Геометрия таблицы не совпадает с общим ладдером"):return
	var my_rank:=Monthly.own_rank(saved)
	if not ok(board.find_children("AimMonthlyRow_%d"%my_rank,"HBoxContainer",true,false).size()==1,"Дубликат личной строки"):return
	var first:=board.find_child("AimMonthlyRow_1",true,false) as HBoxContainer
	if not ok(first!=null and int(first.get_meta("official_rank"))==1 and first.get_child(0).get_child(0).custom_minimum_size.y==42,"Нет штатной медали лидера"):return
	await snap("current-1920")
	if not await press(game,"AimMonthlyMyRank"):return
	var jump:=game.find_child("AimMonthlyMyRank",true,false) as Button
	if not ok(int(game.get_meta("aim_monthly_page",0))>0 and jump!=null and jump.disabled,"Переход к своей строке"):return
	if not await press(game,"AimMonthlyTarget1"):return
	if not ok(int(game.get_meta("aim_monthly_page"))==0,"Ориентир не открыл нужную страницу"):return
	for key in ["AimMonthlyLast","AimMonthlyFirst","AimMonthlyNext","AimMonthlyPrevious","AimMonthlyColumnSort_wins"]:
		if not await press(game,key):return
	var focused:=root.gui_get_focus_owner()
	if not ok(str(game.get_meta("aim_monthly_sort"))=="wins" and focused!=null and focused.name=="AimMonthlyColumnSort_wins","Сортировка / фокус"):return
	if not await press(game,"AimMonthlySortDirection"):return
	if not ok(not bool(game.get_meta("aim_monthly_sort_desc")),"Порядок сортировки"):return
	var field:=game.find_child("AimMonthlySearch",true,false) as LineEdit
	field.grab_focus();field.text="нет такого ника в тесте";field.text_submitted.emit(field.text);await frames(6)
	if not ok(await find_visible(game,"AimMonthlyEmpty")!=null,"Пустая выдача поиска"):return
	if not await press(game,"AimMonthlyClearSearch"):return
	field=game.find_child("AimMonthlySearch",true,false) as LineEdit
	field.text=str(saved[0].name).to_upper();field.text_submitted.emit(field.text);await frames(6)
	board=await find_visible(game,"AimMonthlyTable")
	var match_rows:=board.find_children("AimMonthlyRow_*","HBoxContainer",true,false)
	if not ok(match_rows.size()==1 and match_rows[0].get_meta("official_rank")==1,"Поиск изменил официальное место"):return
	if not await press(match_rows[0],"AimMonthlyPlayerLink"):return
	if not ok(game.get("aim_tab")=="PROFILES" and game.get_meta("aim_platform_profile")==saved[0].id,"Ник не открыл профиль AIM"):return
	if not await press(game,"AimProfileBack"):return
	if not ok(game.get("aim_tab")=="MONTHLY","Возврат из профиля в месячный ладдер"):return
	if not await press(game,"AimMonthlyMyRank"):return
	if not ok(str(game.get_meta("aim_monthly_page_query","")).is_empty(),"Переход к себе из отфильтрованной выдачи"):return
	if not await press(game,"AimMonthlyColumnSort_elo"):return
	if not await press(game,"AimMonthlyView1"):return
	await snap("rules-1920")
	if not await press(game,"AimMonthlyOpenCurrent"):return
	if not await press(game,"AimMonthlyOpenArchive"):return
	var archive:=await find_visible(game,"AimMonthlyArchiveTable")
	if not ok(archive!=null,"Архивная таблица"):return
	var winner:=archive.find_child("AimMonthlyRow_1",true,false)
	if not ok(winner!=null and _has_text(winner,"$235") and not _has_text(archive,"Роль"),"Подставлены современные призы или роли в архив"):return
	await snap("archive-1920")
	if not await press(game,"AimMonthlyArchiveToggle"):return
	if not ok(await find_visible(game,"AimMonthlyArchivePodium")!=null,"Подиум"):return
	await snap("podium-1920")
	if not await press(game,"AimMonthlyArchiveToggle"):return
	if not await press(game,"AimArchiveOlder"):return
	if not ok(await find_visible(game,"AimMonthlyEmpty")!=null and int(game.get_meta("aim_monthly_archive_start"))==ar2.x,"Пустой прошлый месяц"):return
	if not await press(game,"AimArchiveNewer"):return
	if not await press(game,"AimArchiveChartMode1"):return
	var chart:=game.find_child("AimArchiveValueChart",true,false)
	if not ok(chart!=null and chart.get("metric_key")=="played","Переключение графика"):return
	if not await press(game,"AimMonthlyView0"):return
	for resolution in [Vector2i(1280,720),Vector2i(960,900),Vector2i(2560,1440),Vector2i(1920,1080)]:
		root.size=resolution;await frames(8)
		game.call("_show_page","AIM");await frames(8)
		var sc:=game.get("page_scroll") as ScrollContainer
		var page:=game.get("page_container") as Control
		if not ok(page.size.x<=sc.size.x+2.0,"Переполнение текущей таблицы: "+str(resolution)):return
		var h:=game.find_child("AimMonthlyColumnSort_losses",true,false) as Button
		if not ok(h!=null and h.size.x+1>=h.get_theme_font("font").get_string_size(h.text,HORIZONTAL_ALIGNMENT_LEFT,-1,h.get_theme_font_size("font_size")).x,"Обрезан заголовок "+str(resolution)):return
		await snap("current-%dx%d"%[resolution.x,resolution.y])
		if not await press(game,"AimMonthlyView2"):return
		if not ok(page.size.x<=sc.size.x+2.0 and await find_visible(game,"AimMonthlyArchiveTable")!=null,"Переполнение архива "+str(resolution)):return
		await snap("archive-%dx%d"%[resolution.x,resolution.y])
		if not await press(game,"AimMonthlyView0"):return
		print("AIM_MONTHLY layout ",resolution," workspace ",preload("res://scripts/interface_ui.gd").workspace_size(game))
	# A constrained browser allocation independently exercises the true compact
	# branch, even if the project's 2133x1200 expand canvas keeps a physical
	# narrow window's logical width large. Never change project/UI scaling.
	var scroll:=game.get("page_scroll") as ScrollContainer
	var old_flags:=scroll.size_flags_horizontal
	var old_min:=scroll.custom_minimum_size
	scroll.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	scroll.custom_minimum_size.x=960
	await frames(8);game.call("_show_page","AIM");await frames(10)
	var room:=preload("res://scripts/interface_ui.gd").workspace_size(game)
	var side:=game.find_child("AimMonthlySide",true,false) as Control
	board=game.find_child("AimMonthlyTable",true,false)
	if not ok(room.x<1450 and side!=null and board!=null and side.get_global_rect().position.y>=board.get_global_rect().end.y-2.0 and game.get("page_container").size.x<=scroll.size.x+2.0,"Тесная рабочая область "+str(room)):return
	await snap("compact-content-920")
	if not await press(game,"AimMonthlyView2"):return
	if not ok(game.get("page_container").size.x<=scroll.size.x+2.0,"Переполнение тесного архива"):return
	if not await press(game,"AimMonthlyView0"):return
	print("AIM_MONTHLY compact content PASS ",room)
	scroll.size_flags_horizontal=old_flags;scroll.custom_minimum_size=old_min;await frames()
	if not ok(var_to_bytes(month.archives)==archive_bytes and var_to_bytes(month.active)==active_bytes and c.day==day,"Просмотр изменил архив, призы или день"):return
	month.active.rows={};month.active.matches=0
	game.call("_show_page","AIM");await frames(8)
	if not ok(await find_visible(game,"AimMonthlyEmpty")!=null,"Пустой текущий месяц"):return
	if not await press(game,"AimMonthlyOpenDuels"):return
	if not ok(game.get("aim_tab")=="DUELS","Переход к дуэлям"):return
	print("AIM_MONTHLY_NATIVE PASS");quit(0)

func _has_text(parent:Node,caption:String)->bool:
	for item in parent.find_children("*","Label",true,false):
		if item.text==caption:return true
	return false
