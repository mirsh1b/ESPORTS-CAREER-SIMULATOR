extends SceneTree

const Accounts = preload("res://scripts/faceit_accounts.gd")
const Mod = preload("res://scripts/faceit_moderation.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
var game
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if ok: return
	push_error(message)
	failed = true

func _settle() -> void:
	for i in 6: await process_frame

func _click(control: Control) -> void:
	await _settle()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func _capture(suffix: String) -> void:
	await _settle()
	var dest := OS.get_environment("REPORTS_CAPTURE_DIR")
	if dest.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	print("REPORTS FRAME ",suffix," ",frame.get_size()," viewport ",game.get_viewport_rect().size," page ",game.page_container.size," scroll ",game.page_scroll.size)
	_check(frame.save_png(dest.path_join(suffix+".png"))==OK,"Не удалось сохранить кадр")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://reports_probe_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"player_name":"xglyGod","elo":2127,"day":210,"preferred_role":"ENTRY","role_choice_confirmed":true}))
	file.close()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920,1080)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.preferences_path = path+".cfg"
	root.add_child(game)
	var deadline := Time.get_ticks_msec()+120000
	while not game.startup_complete:
		if game.startup_finished or Time.get_ticks_msec()>deadline:
			push_error("Не удалось загрузить тестовую карьеру")
			quit(1)
			return
		await process_frame
	game._set_ui_preferences("ru",1.0,false,false)
	if is_instance_valid(game.role_choice_window):
		game.role_choice_window.find_child("PlayerRoleConfirm",true,false).pressed.emit()
		await _settle()
	game.clock_running = false
	game.browser_shell.open_site("faceit")
	if not Accounts.signed_in(game.career) or game.faceit_login_required:
		game._faceit_transition("switch","main")
	await _settle()
	var c: Dictionary = game.career
	var personal := Mod.account_key(c,"you")
	var state := Mod.state(c)
	game._set_faceit_tab("REPORTS")
	var empty = game.page_container.get_node("AntiCheatJournal")
	_check(empty.filtered.is_empty() and empty.selected==-1,"Ожидался пустой журнал")
	empty.find_child("AntiCheatNew",true,false).pressed.emit()
	var blank := empty.get_node("AntiCheatDialog") as PopupPanel
	_check(blank.find_child("AntiCheatMatch",true,false).disabled and blank.find_child("AntiCheatSubmit",true,false).disabled,"Нет недавних матчей")
	blank.hide()
	await _settle()
	var ids := []
	for p in c.faceit_players:
		if str(p.id).begins_with("npc_"): ids.append(p.id)
		if ids.size()>=12: break
	print("REPORTS fixture ",ids.size()," ",personal)
	var social := Rules.social(c)
	social.moderation_encounters = {ids[9]:210}
	social.report_matches = [{"number":328,"day":210,"map":"Mirage","players":{ids[9]:c.faceit_players[9].name}},{"number":300,"day":200,"map":"Ancient","players":{ids[9]:c.faceit_players[9].name}}]
	var statuses := ["PENDING","INSUFFICIENT","INSUFFICIENT","BANNED","INSUFFICIENT","CONFIRMED"]
	var reasons := ["SMURFING","CHEATING","TOXICITY","CHEATING","TOXICITY","GRIEFING","CHEATING","ACCOUNT BUYING","CHEATING"]
	var numbers := [2602,2554,2386,2326,2111,2025,2000,1870,1715,1676,1586,1194,1107,1052,1016,950]
	for i in numbers.size():
		var own := i in [1,4,8,11,14]
		var item := {"number":numbers[i],"target":personal if own else ids[i%9],"reason":reasons[i%9],
			"status":statuses[i] if i<6 else "INSUFFICIENT","due":212,"opened":210-2*i,"closed":212-2*i,
			"reports":[{"reporter":ids[1] if own else personal,"match":328-i}],
			"refunds":{Accounts.active_id(c):14} if i==3 else {}}
		state.personal_log.append(item)
	state.serial = 2602
	game.set_meta("mail_case_number",2554)
	game._set_faceit_tab("REPORTS")
	await _capture("journal")
	var page = game.page_container.get_node("AntiCheatJournal")
	_check(page.selected==1 and page.records.get_child_count()==9,"Ошибка выбора заявки из письма")
	_check(page.size.x<=game.page_scroll.size.x,"Журнал шире окна")
	_check(game.page_container.size.y<=game.page_scroll.size.y,"Журнал не поместился по высоте")
	root.size = Vector2i(2560,1440)
	await _capture("wide")
	_check(page.records.get_child(8).get_global_rect().end.y<=game.page_scroll.get_global_rect().end.y,"Последняя строка за границей окна")
	root.size = Vector2i(1920,1080)
	await _settle()
	page = game.page_container.get_node("AntiCheatJournal")
	page.following.pressed.emit()
	_check(page.page==1 and page.records.get_child_count()==7,"Ошибка перелистывания")
	game.set_meta("mail_case_number",950)
	game._set_faceit_tab("REPORTS")
	page = game.page_container.get_node("AntiCheatJournal")
	_check(page.page==1 and page.selected==15,"Заявка на следующей странице не выбрана")
	game.set_meta("mail_case_number",999999)
	game._set_faceit_tab("REPORTS")
	page = game.page_container.get_node("AntiCheatJournal")
	_check(page.selected==-1,"Отсутствующее дело заменено чужой заявкой")
	var search := game.faceit_top.find_child("FaceitSearch",true,false) as LineEdit
	search.text_changed.emit(Accounts.nickname(c).to_upper())
	_check(page.filtered.size()==5,"Поиск по нику должен работать без учёта регистра")
	search.text_changed.emit("2326")
	_check(page.filtered.size()==1 and int(page.filtered[0].elo_refund)==14,"Поиск по номеру или возврат ELO")
	search.text_changed.emit("missing-case")
	_check(page.filtered.is_empty() and page.selected==-1,"Пустой поиск")
	search.text_changed.emit("")
	page.pick.select(2)
	page.pick.item_selected.emit(2)
	_check(page.filtered.size()==2,"Фильтр подтверждённых жалоб")
	page.pick.select(0)
	page.pick.item_selected.emit(0)
	await _click(page.records.get_child(1))
	_check(page.selected==1,"Нажатие на строку не открыло дело")
	await _click(page.find_child("AntiCheatNew",true,false))
	await _settle()
	var modal := page.get_node("AntiCheatDialog") as PopupPanel
	var games := modal.find_child("AntiCheatMatch",true,false) as OptionButton
	var submit := modal.find_child("AntiCheatSubmit",true,false) as Button
	_check(games.item_count==2 and submit.disabled,"Срок подачи и обязательный выбор матча")
	games.select(1)
	games.item_selected.emit(1)
	_check(not submit.disabled,"Отправка недоступна для действующего матча")
	await _capture("dialog")
	_check(modal.size.y<root.get_visible_rect().size.y,"Окно жалобы растянуто по высоте")
	var notes := modal.find_child("AntiCheatDescription",true,false) as TextEdit
	notes.text = "т".repeat(501)
	notes.text_changed.emit()
	_check(notes.text.length()==500,"Ограничение длины описания")
	submit.pressed.emit()
	await _settle()
	page = game.page_container.get_node("AntiCheatJournal")
	_check(page.selected>=0 and int(page.filtered[page.selected].number)==2603,"Нет перехода к отправленной жалобе")
	_check(page.filtered[page.selected].description.length()==500 and int(page.filtered[page.selected].match)==328,"Описание или номер матча потеряны")
	_check(not Mod.can_report(c,ids[9],"CHEATING"),"Повторная жалоба")
	root.size = Vector2i(1280,720)
	game.set_meta("mail_case_number",2554)
	game._set_faceit_tab("REPORTS")
	await _capture("compact")
	_check(game.page_container.size.x<=game.page_scroll.size.x,"Слишком широкая страница в малом окне")
	state.bans["you"] = 215
	game._set_faceit_tab("REPORTS")
	_check(game.page_container.find_child("AntiCheatNew",true,false).disabled,"Отправка при блокировке")
	state.bans.erase("you")
	var menu := game.faceit_top.find_child("FaceitTopAccount",true,false) as MenuButton
	menu.get_popup().id_pressed.emit(1)
	_check(game.faceit_tab=="AVATARS","Не удалось перейти к смене аватара")
	game._set_faceit_tab("PLAY")
	_check(game.faceit_top.find_child("FaceitSearch",true,false).placeholder_text.contains("FACEIT"),"Поиск не восстановлен")
	if not failed: print("PASS: FACEIT reports journal, mail, filters, ELO, form, navigation")
	quit(1 if failed else 0)
