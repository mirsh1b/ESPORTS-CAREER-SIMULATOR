extends RefCounted
const BanCalendar = preload("res://scripts/career_calendar.gd")
const Mod = preload("res://scripts/faceit_moderation.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const World = preload("res://scripts/faceit_world.gd")
const WHITE := Color("f0f2f5")
const MUTED := Color("a4a8b0")
const ORANGE := Color("ff7429")
const GREEN := Color("70d88e")
const RED := Color("ff655f")
const AMBER := Color("eab35d")

static func words(_ui, ru: String, _en: String) -> String:
	return ru

static func status_text(ui, status: String) -> String:
	match status:
		"PENDING": return "На рассмотрении"
		"BANNED": return "Забанен"
		"CONFIRMED": return "Подтверждено"
		_: return "Недостаточно доказательств"

static func reason_text(ui, reason: String) -> String:
	var labels := {"CHEATING":"Читы","SMURFING":"Смурфинг","ACCOUNT BUYING":"Покупка аккаунта","TOXICITY":"Токсичность","GRIEFING":"Грифинг"}
	return str(labels.get(reason,reason)) if ui.ui_language=="ru" else reason

static func target_name(ui, item: Dictionary) -> String:
	var target := str(item["target"])
	if target.begins_with("you:"): return Accounts.nickname(ui.career)
	var p := World.profile(ui.career,target)
	return str(p.get("name",target))

static func wrapped(ui, parent: Control, message: String, size: int, color: Color, bold: bool=false) -> void:
	var l: Label=ui._label(message,size,color,bold)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)

static func detail(ui, panel: VBoxContainer, item: Dictionary) -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	if item.is_empty():
		wrapped(ui,panel,"Выбери заявку в списке. Здесь появится ответ античита.",14,MUTED)
		return
	var status := str(item["status"])
	var tint := AMBER if status=="PENDING" else (GREEN if status in ["BANNED","CONFIRMED"] else MUTED)
	panel.add_child(ui._label("#FC-%06d" % int(item["number"]),20,WHITE,true))
	wrapped(ui,panel,status_text(ui,status),14,tint,true)
	wrapped(ui,panel,target_name(ui,item)+" · "+reason_text(ui,str(item["reason"])),14,WHITE,true)
	if int(item.get("match",-1))>=0: panel.add_child(ui._label("Матч №"+str(item["match"]),12,MUTED,false))
	if not str(item.get("description","")).is_empty(): wrapped(ui,panel,str(item["description"]),12,MUTED)
	panel.add_child(HSeparator.new())
	panel.add_child(ui._label("● Заявка принята",14,GREEN,true))
	panel.add_child(ui._label("День "+str(item.get("opened",0)),12,MUTED,false))
	wrapped(ui,panel,"● Анализ игровых данных",14,GREEN if status!="PENDING" else tint,true)
	var message := "Античит изучает игровые события. Высокий K/D сам по себе не доказывает нарушение."
	if status=="BANNED": message="Нарушение подтверждено. На аккаунт наложены санкции."
	elif status=="CONFIRMED": message="Нарушение подтверждено. Проверка завершена."
	elif status!="PENDING": message="Доказательств нарушения недостаточно. Санкции не применены."
	wrapped(ui,panel,message,13,WHITE)
	wrapped(ui,panel,"Следующая проверка: "+BanCalendar.date_text(int(item["due"])) if status=="PENDING" else "Решение: "+BanCalendar.date_text(int(item.get("closed",0))),12,MUTED)
	if int(item.get("ban_days",0))>0: wrapped(ui,panel,"Блокировка: %d дней"%int(item["ban_days"]),14,RED,true)
	panel.add_child(HSeparator.new())
	var refund := int(item.get("elo_refund",0))
	panel.add_child(ui._label("Возвращено ELO",13,MUTED,true))
	panel.add_child(ui._label("+%d" % refund,26,GREEN if refund>0 else MUTED,true))

static func build(ui, parent: Control) -> void:
	var hero: VBoxContainer=ui._card(parent,"FACEIT Anti-Cheat","ЖАЛОБЫ И ПРОВЕРКИ",0)
	wrapped(ui,hero,"Центр обращений • проверка игровых событий • возврат ELO",13,ORANGE,true)
	var expiry := Mod.ban_until(ui.career,"you")
	if expiry>0: wrapped(ui,hero,"Матчмейкинг недоступен до "+BanCalendar.date_text(expiry),14,RED,true)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",10)
	parent.add_child(columns)
	var left: VBoxContainer=ui._card(columns,"Отправить жалобу","",0)
	var middle: VBoxContainer=ui._card(columns,"Мои заявки","",0)
	var right: VBoxContainer=ui._card(columns,"Ответ античита","",0)
	var matches := Mod.recent_matches(ui.career)
	var match_picker := OptionButton.new()
	match_picker.name="AntiCheatMatch"
	match_picker.clip_text=true
	match_picker.add_item("Выбери недавний матч")
	for row in matches:
		match_picker.add_item("#%d · %s · %s %d" % [int(row["number"]),str(row["map"]),"день",int(row["day"])])
	left.add_child(ui._label("Матч",12,MUTED,true))
	left.add_child(match_picker)
	var players := OptionButton.new()
	players.name="AntiCheatPlayer"
	players.clip_text=true
	left.add_child(ui._label("Игрок",12,MUTED,true))
	left.add_child(players)
	var reason := OptionButton.new()
	reason.name="AntiCheatReason"
	reason.clip_text=true
	for key in Mod.REASONS: reason.add_item(reason_text(ui,key))
	reason.select(3)
	left.add_child(ui._label("Причина",12,MUTED,true))
	left.add_child(reason)
	var notes := TextEdit.new()
	notes.name="AntiCheatDescription"
	notes.placeholder_text="Описание (до 500 символов)"
	notes.custom_minimum_size.y=64
	notes.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	left.add_child(notes)
	var selection := {"ids":[]}
	var submit: Button=ui._button("Отправить жалобу",func():
		if match_picker.selected<=0 or players.selected<0 or reason.selected<0: return
		var id := str(selection["ids"][players.selected])
		if ui.match_busy or ui.activity_busy: return
		if Mod.submit_player(ui.career,id,Mod.REASONS[reason.selected],notes.text,int(matches[match_picker.selected-1]["number"])):
			ui._save_faceit_social(),true)
	submit.name="AntiCheatSubmit"
	submit.disabled=true
	left.add_child(submit)
	var refresh_submit := func():
		submit.disabled=ui.match_busy or ui.activity_busy or players.selected<0 or reason.selected<0 or selection["ids"].is_empty()
		if not submit.disabled: submit.disabled=not Mod.can_report(ui.career,str(selection["ids"][players.selected]),Mod.REASONS[reason.selected])
	match_picker.item_selected.connect(func(index: int):
		players.clear()
		selection["ids"]=[]
		if index>0:
			var row: Dictionary=matches[index-1]
			for id in row["players"]:
				selection["ids"].append(id)
				players.add_item(str(row["players"][id]))
			if players.item_count>0: players.select(0)
		refresh_submit.call())
	players.item_selected.connect(func(_index: int): refresh_submit.call())
	reason.item_selected.connect(func(_index: int): refresh_submit.call())
	wrapped(ui,left,"Жалоба доступна в течение 7 игровых дней после матча.",11,MUTED)
	var cases := Mod.personal_cases(ui.career)
	var sent := cases.filter(func(item): return bool(item["outgoing"])).size()
	var confirmed := cases.filter(func(item): return bool(item["outgoing"]) and item["status"] in ["BANNED","CONFIRMED"]).size()
	var points := 0
	for item in cases: points+=int(item.get("elo_refund",0))
	left.add_child(HSeparator.new())
	left.add_child(ui._label("Моя статистика",16,WHITE,true))
	wrapped(ui,left,"Отправлено: %d · Подтверждено: %d"%[sent,confirmed],13,WHITE)
	left.add_child(ui._label("Возвращено: +%d ELO"%points,14,GREEN,true))
	var filter := OptionButton.new()
	filter.name="AntiCheatFilter"
	for name in ["Все статусы","На рассмотрении","Подтверждено / бан","Отклонено"]: filter.add_item(name)
	filter.clip_text=true
	middle.add_child(filter)
	var list := ItemList.new()
	list.name="AntiCheatTickets"
	list.custom_minimum_size.y=240
	list.size_flags_vertical=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("v_separation",10)
	middle.add_child(list)
	var visible_cases := []
	var fill := func(index: int):
		list.clear()
		visible_cases.clear()
		for item in cases:
			var status := str(item["status"])
			if index==1 and status!="PENDING": continue
			if index==2 and not status in ["CONFIRMED","BANNED"]: continue
			if index==3 and status!="INSUFFICIENT": continue
			visible_cases.append(item)
			list.add_item("#FC-%06d · %s\n%s · %s" % [int(item["number"]),target_name(ui,item),reason_text(ui,str(item["reason"])),status_text(ui,status)])
			list.set_item_custom_fg_color(list.item_count-1,AMBER if status=="PENDING" else (GREEN if status in ["CONFIRMED","BANNED"] else MUTED))
		if visible_cases.is_empty(): detail(ui,right,{})
		else:
			list.select(0)
			detail(ui,right,visible_cases[0])
	list.item_selected.connect(func(index: int): detail(ui,right,visible_cases[index]))
	filter.item_selected.connect(fill)
	fill.call(0)
	# Never fall through to another account's or the newest case when the
	# exact ticket has expired from the service's limited personal log.
	var focus_case:=int(ui.get_meta("mail_case_number",0))
	if ui.has_meta("mail_case_number"): ui.remove_meta("mail_case_number")
	if focus_case>0:
		var position:=visible_cases.find_custom(func(row): return int(row.get("number",0))==focus_case)
		if position>=0:
			list.select(position)
			list.ensure_current_is_visible.call_deferred()
			detail(ui,right,visible_cases[position])
		else:
			list.deselect_all()
			detail(ui,right,{})
			wrapped(ui,right,"Дело #FC-%06d не найдено в истории этого аккаунта. Данные в письме сохранены."%focus_case,14,AMBER,true)
	var footer: VBoxContainer=ui._card(parent,"Важно знать","",0)
	wrapped(ui,footer,"Система не наказывает за высокий K/D. Решения основаны на подтверждённых игровых событиях; возврат рейтинга происходит автоматически.",13,MUTED)
