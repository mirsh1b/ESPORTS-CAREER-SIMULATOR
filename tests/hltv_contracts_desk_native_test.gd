extends SceneTree
# Isolated review driver: menu -> disposable slot -> in-game browser -> HLTV -> Контракты.
const Pro=preload("res://scripts/pro_career.gd")
var game:Control
var out:=""
var failed:=false
func _initialize()->void: call_deferred("_run")
func ok(value:bool,message:String)->bool:
	if not value:
		failed=true
		push_error("CONTRACT_DESK QA: "+message)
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
		if arg.begins_with("--contracts-frames="):out=arg.trim_prefix("--contracts-frames=")
	if not out.is_empty():
		if not ok(out.is_absolute_path() and not out.begins_with("res:") and not out.begins_with("user:"),"Нужна отдельная абсолютная папка кадров"):return
		DirAccess.make_dir_recursive_absolute(out)
	var saves:=root.get_node("SaveManager")
	var folder:="user://contracts_qa_%s"%Time.get_ticks_usec()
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
	var c:Dictionary=game.get("career");var s:=Pro.state(c);var day:=int(c.day)
	game.get("browser_shell").call("open_site","scene");await frames(10)
	if not await press(game,"HLTVNav_CAREER"):return
	if not ok(await find_visible(game,"CareerContractsDesk")!=null,"Настоящий маршрут CAREER"):return
	await snap("free-1920")
	s.contract={"tag":"VRS001","tier":"T1","start":day-20,"duration":80,"end":day+60,"daily":320,"buyout":38500,"win_bonus":180,"agent_name":"Кирилл","agent_fee":8}
	s.balance=11000;s.confidence=73;s.coach_relation=61
	s.offers=[{"tag":"VRS007","tier":"T1","expires":day+4,"duration":84,"daily":370,"buyout":45000,"win_bonus":220,"rounds":1}]
	s.invitations=[{"tag":"AUR","expires":day+7}]
	preload("res://scripts/career_agents.gd").baseline(s.offers[0])
	var deal_bytes:=var_to_bytes(s.contract);var offers_bytes:=var_to_bytes(s.offers)
	game.call("_show_page","CAREER");await frames(12)
	await snap("signed-1920")
	if not await press(game,"CareerDynamicsViewsTab1"):return
	await snap("offer-1920")
	if not await press(game,"CareerChoice1"):return
	var focused:=root.gui_get_focus_owner()
	if not ok(is_instance_valid(focused) and focused.name=="CareerChoice1","Возврат фокуса к выбранной строке"):return
	if not await press(game,"CareerChoice0"):return
	if not await press(game,"AgentNegotiate_VRS007"):return
	var negotiate:=game.get_node_or_null("AgentNegotiationDialog") as ConfirmationDialog
	if not ok(is_instance_valid(negotiate) and negotiate.visible,"Окно переговоров"):return
	negotiate.get_cancel_button().pressed.emit()
	await frames()
	if not ok(var_to_bytes(s.offers)==offers_bytes,"Отмена переговоров изменила условия"):return
	if not await press(game,"ContractDeclineOne"):return
	var confirm:ConfirmationDialog
	for node in game.find_children("*","ConfirmationDialog",true,false):
		if node.visible:confirm=node;break
	if not ok(is_instance_valid(confirm),"Нет подтверждения отказа"):return
	confirm.get_cancel_button().pressed.emit()
	await frames()
	if not ok(var_to_bytes(s.offers)==offers_bytes,"Отмена отказа изменила предложение"):return
	for size in [Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=size;await frames(8)
		game.call("_show_page","CAREER");await frames(10)
		if not await press(game,"CareerDynamicsViewsTab0"):return
		var sc:=game.get("page_scroll") as ScrollContainer
		var body:=game.get("page_container") as Control
		if not ok(body.size.x<=sc.size.x+2.0,"Горизонтальный выход "+str(size)+" "+str(body.size)+" "+str(sc.size)):return
		var title:=game.find_child("ContractsDeskHeading",true,false) as Label
		if not ok(is_instance_valid(title) and title.size.x>=title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title.get_theme_font_size("font_size")).x-2,"Заголовок обрезан"):return
		var buyout:=game.find_child("AgentSelfBuyout",true,false) as Button
		if not ok(is_instance_valid(buyout) and buyout.disabled,"Проверка бюджета выкупа"):return
		await snap("signed-%dx%d"%[size.x,size.y])
		if not await press(game,"CareerDynamicsViewsTab1"):return
		if not await press(game,"CareerFilterTRIALS"):return
		if not ok(await find_visible(game,"CareerTrialOffers")!=null,"Приглашение в списке"):return
		if not await press(game,"CareerFilterCONTRACTS"):return
		if not ok(await find_visible(game,"CareerContractOffers")!=null,"Договор в списке"):return
		var list_title:=game.find_child("ContractOfferListHeading",true,false) as Control
		var list_label:=list_title.get_child(-1) as Label if list_title else null
		if not ok(is_instance_valid(list_label) and list_label.get_line_count()<=2 and list_label.size.x>160.0,"Заголовок входящих сжат в колонку букв"):return
		var tier:=game.find_child("ContractLetterheadStatus",true,false) as Label
		if not ok(is_instance_valid(tier) and tier.text=="T1" and tier.get_line_count()==1 and tier.size.x>=tier.get_theme_font("font").get_string_size(tier.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tier.get_theme_font_size("font_size")).x-2,"Тир должен помещаться в одну строку"):return
		await snap("offer-%dx%d"%[size.x,size.y]);print("CONTRACT_DESK layout ",size," passed")
	# Empty, expired mail, reserve and loan states on the same native route.
	s.bench_since=day-2;s.offers=[];s.invitations=[]
	s.loan={"parent":{"tag":"AUR"},"end":day+14}
	game.call("_show_page","CAREER");await frames()
	if not await press(game,"CareerDynamicsViewsTab0"):return
	if not ok(not game.find_children("ContractOfficialAction","Button",true,false).size(),"Игрок в запасе получил кнопку матча"):return
	if not ok(game.find_child("AgentSelfBuyout",true,false)==null,"Выкуп во время аренды"):return
	if not await press(game,"CareerDynamicsViewsTab1"):return
	if not ok(game.find_child("CareerContractOffers",true,false)==null,"Пустая почта показала договор"):return
	game.set_meta("contracts_mail_offer","OFFER/VRS007/1");game.call("_show_page","CAREER");await frames()
	var notice_found:=false
	for el in game.get("page_container").find_children("*","Label",true,false):
		if el.is_visible_in_tree() and "больше недоступно" in el.text:notice_found=true
	if not ok(notice_found,"Ссылка из просроченного письма не объяснена"):return
	if not ok(c.day==day and var_to_bytes(s.contract)==deal_bytes,"Просмотр изменил договор/день"):return
	s.loan={};s.bench_since=0;s.contract={};s.trial={};c.player_name="Очень длинное имя игрока для проверки переноса в досье"
	game.set_meta("CareerDynamicsViews",0);root.size=Vector2i(1280,720);await frames()
	game.call("_show_page","CAREER");await frames(12)
	var scroll:=game.get("page_scroll") as ScrollContainer
	if not ok((game.get("page_container") as Control).size.x<=scroll.size.x+2.0,"Длинное имя ломает страницу"):return
	await snap("free-long-1280x720")
	print("CONTRACT_DESK NATIVE PASS");quit(1 if failed else 0)
