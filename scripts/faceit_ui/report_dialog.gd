extends RefCounted

const S = preload("res://scripts/faceit_ui/report_style.gd")
const Mod = preload("res://scripts/faceit_moderation.gd")

static func picker(parent: Control, heading: String, key: String) -> OptionButton:
	S.label(parent,heading,17,S.WHITE,true)
	var field := OptionButton.new()
	field.name = "AntiCheat"+key
	S.D.field(field)
	field.custom_minimum_size.y = 51
	field.add_theme_font_size_override("font_size",18)
	field.clip_text = true
	parent.add_child(field)
	return field

static func open(ui, journal: Control, reasons: Dictionary) -> void:
	var popup := PopupPanel.new()
	popup.name = "AntiCheatDialog"
	popup.exclusive = true
	popup.transient = true
	popup.add_theme_stylebox_override("panel",S.D.skin(S.PANEL,S.EDGE,14))
	var layer := CanvasLayer.new()
	layer.layer = 20
	journal.add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color("04060bae")
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	journal.add_child(popup)
	popup.popup_hide.connect(layer.queue_free)
	popup.popup_hide.connect(popup.queue_free)
	var body := S.box(S.panel(popup,S.PANEL,14,32,28),false,14)
	var bar := S.box(body,true,12)
	S.glyph(bar,"shield",S.ORANGE,26)
	S.label(bar,"Новая жалоба",26,S.WHITE,true)
	S.spacer(bar)
	S.action(bar,"","close",popup.hide).tooltip_text = "Закрыть"
	var matches := Mod.recent_matches(ui.career)
	S.label(body,"Матч",17,S.WHITE,true)
	var cover := S.panel(body,S.RAISED,8)
	var photo := S.D.picture(null,true)
	photo.self_modulate = Color(0.55,0.54,0.54)
	cover.add_child(photo)
	var match_picker := OptionButton.new()
	match_picker.name = "AntiCheatMatch"
	S.D.field(match_picker)
	match_picker.clip_text = true
	match_picker.get_popup().max_size = Vector2i(740,356)
	match_picker.custom_minimum_size.y = 96
	match_picker.add_theme_font_override("font",S.D.BOLD)
	match_picker.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed"]:
		var style := S.D.skin(Color("10111666"),S.EDGE if state=="normal" else S.ORANGE,8)
		style.content_margin_left = 18
		match_picker.add_theme_stylebox_override(state,style)
	cover.add_child(match_picker)
	match_picker.add_item("Нет недавних матчей" if matches.is_empty() else "Выбери недавний матч")
	match_picker.disabled = matches.is_empty()
	for entry in matches:
		match_picker.add_item("%s   ·   Матч №%d   ·   День %d"%[entry.map,int(entry.number),int(entry.day)])
	var players := picker(body,"Игрок","Player")
	players.add_theme_constant_override("icon_max_width",30)
	players.get_popup().add_theme_constant_override("icon_max_width",30)
	players.disabled = true
	var reason := picker(body,"Причина","Reason")
	for key in Mod.REASONS: reason.add_item(reasons[key])
	reason.select(Mod.REASONS.find("CHEATING"))
	var caption := S.box(body,true,10)
	S.label(caption,"Описание",17,S.WHITE,true)
	S.spacer(caption)
	var counter := S.label(caption,"0 / 500",16,S.MUTED)
	var notes := TextEdit.new()
	notes.name = "AntiCheatDescription"
	S.D.field(notes)
	notes.add_theme_font_size_override("font_size",17)
	notes.get_theme_stylebox("normal").content_margin_top = 12
	notes.placeholder_text = "Что произошло в матче?"
	notes.custom_minimum_size.y = 114
	notes.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	notes.text_changed.connect(func():
		if notes.text.length()>500:
			notes.text = notes.text.left(500)
			notes.set_caret_line(notes.get_line_count()-1)
			notes.set_caret_column(notes.get_line(notes.get_caret_line()).length())
		counter.text = "%d / 500"%notes.text.length())
	body.add_child(notes)
	var hint := S.label(body,"",16,S.MUTED,false,true)
	hint.custom_minimum_size = Vector2(540,44)
	hint.max_lines_visible = 2
	var submit := S.action(body,"Отправить жалобу","send",func(): _submit(ui,popup,match_picker,players,reason,notes,hint),true)
	submit.name = "AntiCheatSubmit"
	submit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var refresh := func(_index: int):
		var ready: bool = match_picker.selected>0 and players.selected>=0 and reason.selected>=0
		var allowed: bool = ready and not ui.match_busy and not ui.activity_busy and not ui.planner_running and Mod.can_report(ui.career,str(players.get_item_metadata(players.selected)),Mod.REASONS[reason.selected])
		submit.disabled = not allowed
		hint.text = "Жалобу можно подать в течение 7 игровых дней после матча."
		if ready and not allowed: hint.text = "Жалоба недоступна. Проверь игрока и причину или дождись окончания периода ожидания."
	match_picker.item_selected.connect(func(index: int):
		players.clear()
		photo.texture = S.Art.map_art(matches[index-1].map) if index>0 else null
		if index>0:
			var roster: Dictionary = matches[index-1].players
			for id in roster:
				players.add_icon_item(S.Art.account_avatar(ui.career,id),str(roster[id]))
				players.get_popup().set_item_icon_max_width(players.item_count-1,30)
				players.set_item_metadata(players.item_count-1,id)
			match_picker.set_item_metadata(index,matches[index-1].number)
			if players.item_count>0: players.select(0)
		players.disabled = players.item_count==0
		refresh.call(index))
	players.item_selected.connect(refresh)
	reason.item_selected.connect(refresh)
	refresh.call(0)
	popup.popup_centered(Vector2i(610,740))
	if not matches.is_empty(): match_picker.grab_focus()

static func _submit(ui, popup: PopupPanel, games: OptionButton, players: OptionButton, reason: OptionButton, notes: TextEdit, hint: Label) -> void:
	if games.selected<=0 or players.selected<0 or reason.selected<0: return
	if ui.match_busy or ui.activity_busy or ui.planner_running: return
	var id := str(players.get_item_metadata(players.selected))
	var key: String = Mod.REASONS[reason.selected]
	if not Mod.submit_player(ui.career,id,key,notes.text,int(games.get_item_metadata(games.selected))):
		hint.text = "Не удалось отправить жалобу. Проверь доступность матча и игрока."
		return
	# A second reporter can join an older case, which need not be on page one.
	for item in Mod.personal_cases(ui.career):
		if item.outgoing and item.target==id and item.reason==key and item.status=="PENDING":
			ui.set_meta("mail_case_number",int(item.number))
			break
	popup.hide()
	ui._save_faceit_social()
