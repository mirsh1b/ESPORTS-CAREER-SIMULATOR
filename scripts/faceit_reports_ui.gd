extends VBoxContainer

const BanCalendar = preload("res://scripts/career_calendar.gd")
const Mod = preload("res://scripts/faceit_moderation.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const World = preload("res://scripts/faceit_world.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Layout = preload("res://scripts/interface_ui.gd")
const S = preload("res://scripts/faceit_ui/report_style.gd")
const D = S.D
const REASONS := {"CHEATING":"Читы","SMURFING":"Смурфинг","ACCOUNT BUYING":"Покупка аккаунта","TOXICITY":"Токсичность","GRIEFING":"Грифинг"}
const STATUS := {
	"PENDING":["На рассмотрении","clock",S.AMBER,"Античит изучает игровые события. Высокий K/D сам по себе не доказывает нарушение."],
	"BANNED":["Забанен","ban",S.GREEN,"Нарушение подтверждено. На аккаунт наложены санкции."],
	"CONFIRMED":["Подтверждено","confirmed",S.GREEN,"Нарушение подтверждено. Проверка завершена."],
	"INSUFFICIENT":["Отклонено","minus",Color("bec2cc"),"Недостаточно доказательств. Санкции не применены."]
}
const LIMIT := 9
var ui
var cases: Array
var filtered: Array
var page := 0
var term := ""
var selected := -1
var row_height := 68
var compact := false
var pick := OptionButton.new()
var count_label: Label
var records: BoxContainer
var detail: BoxContainer
var pagination: Label
var previous: Button
var following: Button

func build(scene, parent: Control) -> void:
	ui = scene
	name = "AntiCheatJournal"
	D.exact(self)
	add_theme_constant_override("separation",0)
	parent.add_child(self)
	var available := Layout.workspace_size(ui)
	compact = available.x < 1480
	row_height = clampi(int((available.y-420)/LIMIT),62,71)
	cases = Mod.personal_cases(ui.career)
	var sent := 0
	var confirmed := 0
	var points := 0
	for item in cases:
		var id := str(item.target)
		item["own"] = id.begins_with("you:")
		item["nick"] = Accounts.nickname(ui.career) if item.own else str(World.profile(ui.career,id).get("name",id))
		item["ticket"] = "#FC-%06d" % int(item.number)
		if item.outgoing:
			sent += 1
			if item.status in ["BANNED","CONFIRMED"]: confirmed += 1
		points += int(item.elo_refund)
	var margin := S.panel(self,Color.TRANSPARENT,0,16 if compact else 36)
	var body := S.box(margin,false,0)
	_header(body,sent,confirmed,points)
	var expiry := int(Mod.ban_details(ui.career,"you").get("until",0))
	if expiry>0:
		S.label(body,"Матчмейкинг недоступен до "+BanCalendar.date_text(expiry),18,Color("ff7972"),true).custom_minimum_size.y = 44
	var columns := S.box(body,not compact,24)
	var left := S.panel(columns,S.PANEL,16,1,1,S.EDGE)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.9
	_journal(S.box(left,false,0))
	var right := S.panel(columns,S.PANEL,16,1,1,S.EDGE)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	detail = S.box(right,false,0)
	detail.name = "AntiCheatDetail"
	var footer := S.box(body,true,12,74)
	S.glyph(footer,"info",S.MUTED,18)
	S.label(footer,"Высокий K/D сам по себе не доказывает нарушение. Возврат ELO происходит автоматически.",16,S.MUTED,false,true).size_flags_horizontal = SIZE_EXPAND_FILL
	var focus_case := int(ui.get_meta("mail_case_number",0))
	if ui.has_meta("mail_case_number"): ui.remove_meta("mail_case_number")
	_filter(focus_case)

func _header(parent: Control, sent: int, confirmed: int, points: int) -> void:
	var head := S.box(parent,not compact,14 if compact else 22,138)
	var title := S.box(head,false,7)
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	var line := S.box(title,true,9)
	S.glyph(line,"shield",S.ORANGE)
	S.label(line,"FACEIT  ANTI-CHEAT",15,S.ORANGE,true)
	S.label(title,"Жалобы и проверки",41,S.WHITE,true)
	var stats := S.box(head,true,24 if compact else 33)
	stats.size_flags_vertical = SIZE_SHRINK_CENTER
	for entry in [["send","Отправлено",str(sent)],["shield","Подтверждено",str(confirmed)],["history","Возвращено","+%d ELO"%points]]:
		if entry[0]!="send": S.panel(stats,S.EDGE).custom_minimum_size.x = 1
		var cell := S.box(stats,true,14)
		S.glyph(cell,entry[0],S.MUTED,23)
		var values := S.box(cell,false,0)
		S.label(values,entry[1],16,S.MUTED)
		S.label(values,entry[2],25,S.GREEN if entry[0]=="history" else S.WHITE,true)
	var add := S.action(stats,"Новая жалоба","plus",_compose,true)
	add.name = "AntiCheatNew"
	add.disabled = ui.match_busy or ui.activity_busy or ui.planner_running or Mod.banned(ui.career,"you")
	if compact: S.panel(parent,Color.TRANSPARENT).custom_minimum_size.y = 20

func _journal(parent: Control) -> void:
	var bar := S.box(S.panel(parent,Color.TRANSPARENT,0,30),true,14,86)
	S.label(bar,"Мои заявки",25,S.WHITE,true)
	var chip := S.panel(bar,S.RAISED,7,10,4,S.EDGE)
	chip.size_flags_vertical = SIZE_SHRINK_CENTER
	count_label = S.label(chip,"",16,S.MUTED,true)
	S.spacer(bar)
	pick.name = "AntiCheatFilter"
	for title in ["Все статусы","На рассмотрении","Подтверждено / бан","Отклонено"]: pick.add_item(title)
	D.field(pick)
	pick.custom_minimum_size = Vector2(247,46)
	pick.size_flags_horizontal = SIZE_SHRINK_END
	pick.size_flags_vertical = SIZE_SHRINK_CENTER
	pick.add_theme_font_size_override("font_size",17)
	pick.item_selected.connect(func(_index: int): _filter())
	bar.add_child(pick)
	var header := D.frame(52,Color("15171b"),Color.TRANSPARENT,0)
	parent.add_child(header)
	for spec in [[26,202,"ЗАЯВКА"],[202,440,"ИГРОК"],[440,655,"ПРИЧИНА"],[655,970,"СТАТУС"]]:
		D.place(header,D.label(spec[2],14,S.MUTED,true),spec[0],spec[1],0,52,1000)
	records = S.box(parent,false,0)
	records.name = "AntiCheatTickets"
	records.size_flags_vertical = SIZE_EXPAND_FILL
	records.custom_minimum_size.y = row_height*LIMIT
	var nav := S.box(S.panel(parent,Color.TRANSPARENT,0,30),true,10,70)
	pagination = S.label(nav,"",16,S.MUTED)
	S.spacer(nav)
	previous = S.action(nav,"","back",_move.bind(-1))
	previous.tooltip_text = "Предыдущая страница"
	following = S.action(nav,"","next",_move.bind(1))
	following.tooltip_text = "Следующая страница"

func apply_search(query: String) -> void:
	term = query.strip_edges().to_lower()
	_filter()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode!=KEY_SLASH: return
	if has_node("AntiCheatDialog") or not is_visible_in_tree() or not ui.faceit_workspace: return
	var search := ui.faceit_top.find_child("FaceitSearch",true,false) as LineEdit
	if search and not search.has_focus():
		search.grab_focus()
		get_viewport().set_input_as_handled()

func _filter(focus_case: int = 0) -> void:
	filtered.clear()
	selected = -1
	page = 0
	for item in cases:
		if not term.is_empty() and not (str(item.nick).to_lower().contains(term) or str(item.ticket).to_lower().contains(term)): continue
		if pick.selected==1 and item.status!="PENDING": continue
		if pick.selected==2 and item.status not in ["BANNED","CONFIRMED"]: continue
		if pick.selected==3 and item.status!="INSUFFICIENT": continue
		if focus_case>0 and int(item.number)==focus_case:
			selected = filtered.size()
			page = floori(float(selected)/LIMIT)
		filtered.append(item)
	if focus_case==0 and not filtered.is_empty(): selected = 0
	count_label.text = str(filtered.size())
	_render(focus_case)

func _move(delta: int) -> void:
	page += delta
	selected = page*LIMIT
	_render()

func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _render(focus_case: int = 0) -> void:
	_clear(records)
	_clear(detail)
	var first := page*LIMIT
	var end := mini(first+LIMIT,filtered.size())
	previous.disabled = first==0
	following.disabled = end>=filtered.size()
	pagination.text = "%d–%d из %d"%[first+1,end,filtered.size()] if end>0 else "Нет заявок"
	if filtered.is_empty():
		_empty(records,"Пока нет заявок" if cases.is_empty() else "По этому запросу заявок нет")
	for index in range(first,end): _row(index)
	if selected>=0: _decision(filtered[selected])
	elif focus_case>0: _empty(detail,"Дело #FC-%06d не найдено в истории этого аккаунта. Данные в письме сохранены."%focus_case)
	else: _empty(detail,"Выбери заявку в списке, чтобы увидеть ответ античита.")

func _empty(parent: Control, message: String) -> void:
	var holder := S.panel(parent,Color.TRANSPARENT,0,38,28)
	holder.size_flags_vertical = SIZE_EXPAND_FILL
	var text := S.label(holder,message,19,S.MUTED,false,true)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _avatar(item: Dictionary, side: int) -> TextureRect:
	return Art.view(Art.account_avatar(ui.career,"you" if item.own else item.target),Vector2(side,side))

func _badge(parent: Control, item: Dictionary) -> Control:
	var spec: Array = STATUS.get(item.status,STATUS.INSUFFICIENT)
	var tint: Color = spec[2]
	var chip := S.panel(parent,Color(tint,0.10),7,11,6)
	chip.size_flags_horizontal = SIZE_SHRINK_BEGIN
	chip.size_flags_vertical = SIZE_SHRINK_CENTER
	var row := S.box(chip,true,8)
	S.glyph(row,spec[1],tint,17)
	S.label(row,spec[0],16,tint,true)
	return chip

func _row(index: int) -> void:
	var item: Dictionary = filtered[index]
	var active := selected==index
	var btn := Button.new()
	btn.name = "Ticket%d"%int(item.number)
	btn.custom_minimum_size.y = row_height
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.tooltip_text = "%s · %s · %s"%[item.ticket,item.nick,REASONS.get(item.reason,item.reason)]
	for state in ["normal","pressed","hover"]:
		var fill := Color("302622") if active else (S.PANEL if state=="normal" else S.RAISED)
		var skin := D.skin(fill,Color.TRANSPARENT,0)
		skin.border_width_bottom = 1
		skin.border_color = Color("292b30")
		btn.add_theme_stylebox_override(state,skin)
	btn.add_theme_stylebox_override("focus",D.skin(Color.TRANSPARENT,S.ORANGE,2))
	records.add_child(btn)
	if active: D.fill(btn,0,4,0,row_height,S.ORANGE,1000)
	D.place(btn,D.label(item.ticket,17,S.ORANGE if active else S.MUTED,active),26,200,0,row_height,1000)
	var player := HBoxContainer.new()
	player.mouse_filter = MOUSE_FILTER_IGNORE
	player.add_theme_constant_override("separation",12)
	D.place(btn,player,202,427,0,row_height,1000)
	player.add_child(_avatar(item,38))
	var nick := D.label(item.nick,18,S.WHITE,true)
	nick.size_flags_horizontal = SIZE_EXPAND_FILL
	player.add_child(nick)
	D.place(btn,D.label(REASONS.get(item.reason,item.reason),18,Color("dcdee5")),440,650,0,row_height,1000)
	var badge := HBoxContainer.new()
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	D.place(btn,badge,655,945,0,row_height,1000)
	_badge(badge,item)
	var arrow := D.picture(S.icon("next"))
	arrow.modulate = S.ORANGE if active else S.MUTED
	D.place(btn,arrow,955,972,0,row_height,1000)
	btn.pressed.connect(func():
		if selected==index: return
		selected = index
		_render()
		records.get_child(index%LIMIT).grab_focus())

func _step(parent: Control, key: String, title: String, note: String, tint: Color, last: bool = false) -> void:
	var line := S.box(parent,true,16)
	var path := S.box(line,false,1)
	var circle := S.panel(path,Color(tint,0.14),15,5,5)
	S.glyph(circle,key,tint,17)
	if not last:
		var stem := S.panel(path,Color("43524f"))
		stem.custom_minimum_size = Vector2(1,46)
		stem.size_flags_horizontal = SIZE_SHRINK_CENTER
		stem.size_flags_vertical = SIZE_EXPAND_FILL
	var labels := S.box(line,false,4)
	labels.size_flags_horizontal = SIZE_EXPAND_FILL
	S.label(labels,title,19,S.WHITE,true,true)
	S.label(labels,note,17,S.MUTED,false,true)

func _decision(item: Dictionary) -> void:
	var banner := D.frame(176,Color("24252b"),Color.TRANSPARENT,14)
	banner.clip_contents = true
	detail.add_child(banner)
	var image := D.picture(load("res://assets/faceit/ui/reports_shield.svg"))
	banner.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	image.offset_left = -401
	image.offset_right = 40
	var info := S.box(banner,false,10)
	info.position = Vector2(30,30)
	S.label(info,"ОТВЕТ АНТИЧИТА",15,S.MUTED,true)
	S.label(info,item.ticket,33,S.WHITE,true)
	_badge(info,item)
	var inner := S.panel(detail,Color.TRANSPARENT,0,30)
	inner.size_flags_vertical = SIZE_EXPAND_FILL
	var body := S.box(inner,false,0)
	var target := S.box(body,true,18,112)
	target.add_child(_avatar(item,58))
	var data := S.box(target,false,4)
	data.size_flags_vertical = SIZE_SHRINK_CENTER
	data.size_flags_horizontal = SIZE_EXPAND_FILL
	var nick := D.label(item.nick,23,S.WHITE,true)
	nick.mouse_filter = MOUSE_FILTER_PASS
	data.add_child(nick)
	var context := "Жалоба на вас" if item.own else ("Ваша жалоба" if item.outgoing else "Возврат ELO")
	if int(item.match)>=0: context = "Матч №%d"%int(item.match)
	S.label(data,context+"   ·   "+str(REASONS.get(item.reason,item.reason)),17,S.MUTED,false,true)
	if not str(item.description).is_empty():
		var note := TextEdit.new()
		D.field(note)
		note.editable = false
		note.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		note.text = item.description
		note.custom_minimum_size.y = 84
		body.add_child(note)
	S.panel(body,S.EDGE).custom_minimum_size.y = 1
	var pending: bool = item.status=="PENDING"
	var tracking := S.box(S.panel(body,Color.TRANSPARENT,0,0,26),false,0)
	_step(tracking,"check","Заявка принята","День %d"%int(item.opened),S.GREEN)
	_step(tracking,"clock" if pending else "check","Анализ игровых данных","В процессе" if pending else "Проверка завершена",S.AMBER if pending else S.GREEN)
	var date := BanCalendar.date_text(int(item.due if pending else item.closed))
	_step(tracking,"file","Ожидается решение" if pending else "Решение принято",("Следующая проверка · " if pending else "Решение · ")+date,S.MUTED,true)
	var result := S.panel(body,Color("212329"),10,20,18)
	var spec: Array = STATUS.get(item.status,STATUS.INSUFFICIENT)
	S.label(result,spec[3],18,Color("c4c8d1"),false,true)
	if int(item.ban_days)>0: S.label(body,"Блокировка на %d дн."%int(item.ban_days),18,Color("ff7972"),true)
	S.spacer(body,true)
	S.panel(body,Color.TRANSPARENT).custom_minimum_size.y = 18
	S.panel(body,S.EDGE).custom_minimum_size.y = 1
	var line := S.box(body,true,12,85)
	S.glyph(line,"history",S.MUTED)
	S.label(line,"Возвращено за заявку",18,S.MUTED)
	S.spacer(line)
	S.label(line,"—" if pending else "+%d ELO"%int(item.elo_refund),25,S.GREEN if int(item.elo_refund)>0 else S.WHITE,true)

func _compose() -> void:
	preload("res://scripts/faceit_ui/report_dialog.gd").open(ui,self,REASONS)
