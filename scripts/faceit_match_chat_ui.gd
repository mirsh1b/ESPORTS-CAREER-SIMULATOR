extends RefCounted

const Chat = preload("res://scripts/faceit_match_chat.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Broadcast = preload("res://scripts/matchroom_broadcast.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const Palette = preload("res://scripts/ui_neutral_palette.gd")
const INK := Color("#edf3fc")
const MUTED := Color("#a6b1c1")
const ORANGE := Color("#ff9a59")

static func _loc(_ui,ru: String,_en: String) -> String:
	return ru

static func _label(parent: Control,caption: String,px: int,tint: Color,strong: bool=false) -> Label:
	var label := Label.new()
	label.text=caption
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tint)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if strong: label.add_theme_font_size_override("font_size",px+1)
	parent.add_child(label)
	return label

static func build(ui,parent: Control,result: Dictionary,live: bool,spectator: bool=false,compact: bool=false) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",Broadcast.skin(Color("#18212b"),ORANGE,10,true))
	parent.add_child(panel)
	var root := VBoxContainer.new()
	root.name="FaceitChatPreview" if compact else ("FaceitSpectatorChat" if spectator else "FaceitMatchChat")
	root.add_theme_constant_override("separation",5 if compact else 7)
	panel.add_child(root)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",8)
	root.add_child(header)
	_label(header,"ЧАТ МАТЧА",13,ORANGE,true)
	var count := _label(header,"",11,MUTED)
	count.name="ChatCount"
	count.size_flags_horizontal=Control.SIZE_SHRINK_END
	count.autowrap_mode=TextServer.AUTOWRAP_OFF
	if compact:
		var button := Button.new()
		button.text="Открыть чат"
		button.custom_minimum_size.y=34
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.pressed.connect(Callable(ui,"_select_page_section").bind("CHAT"))
		header.add_child(button)
	var hint := _label(root,"Публичные сообщения игроков • только зритель" if spectator else "Общий чат и сообщения своей команды • локальная симуляция",11,MUTED)
	hint.name="ChatHint"
	if not spectator and not compact:
		var filters := OptionButton.new()
		filters.name="ChatFilter"
		filters.add_item("Все доступные",0)
		filters.add_item("Только общий",1)
		filters.add_item("Только команда",2)
		filters.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		root.add_child(filters)
		filters.item_selected.connect(func(_index: int):
			refresh(ui,root,result,live,spectator,compact))
	var messages := VBoxContainer.new()
	messages.name="ChatMessages"
	messages.add_theme_constant_override("separation",4 if compact else 5)
	root.add_child(messages)
	if live and not spectator and not compact and int(result.get("match_chat_version",0))==Chat.VERSION:
		var composer := HBoxContainer.new()
		composer.add_theme_constant_override("separation",6)
		root.add_child(composer)
		var channels := OptionButton.new()
		channels.name="ChatChannel"
		channels.add_item("Команда",0)
		channels.add_item("Все",1)
		composer.add_child(channels)
		var input := LineEdit.new()
		input.name="ChatInput"
		input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		input.custom_minimum_size.y=36
		input.max_length=120
		input.placeholder_text="Написать сообщение…"
		composer.add_child(input)
		var send := Button.new()
		send.name="ChatSend"
		send.text="Отправить"
		send.custom_minimum_size.y=36
		composer.add_child(send)
		var pacing := _label(root,"",11,MUTED)
		pacing.name="ChatPacing"
		var notice := _label(root,"Упоминание: @ник. Enter — отправить.",11,MUTED)
		notice.name="ChatNotice"
		var submit := func():
			if not is_instance_valid(root) or not root.is_inside_tree() or root.is_queued_for_deletion(): return
			if not ui.match_busy or ui.room_simulator==null or not Chat.can_send(ui.room_simulator.result): return
			var channel := "TEAM" if channels.get_selected_id()==0 else "ALL"
			if ui.room_simulator.send_match_chat(input.text,channel):
				input.clear()
				notice.text="Сообщение отправлено."
				ui._refresh_match_chat()
			else:
				notice.text="Сообщение не отправлено. Проверь текст и лимит матча."
		send.pressed.connect(submit)
		input.text_submitted.connect(func(_value: String): submit.call())
	refresh(ui,root,result,live,spectator,compact)
	return root

static func refresh(ui,root: Control,result: Dictionary,live: bool,spectator: bool=false,compact: bool=false) -> void:
	if not is_instance_valid(root): return
	var messages := root.get_node_or_null("ChatMessages") as VBoxContainer
	if messages==null: return
	var send := root.find_child("ChatSend",true,false) as Button
	var input := root.find_child("ChatInput",true,false) as LineEdit
	var pacing := root.find_child("ChatPacing",true,false) as Label
	var exhausted: bool=result.get("match_chat",[]).size()>=int(result.get("match_chat_limit",10))
	var can_send := live and not spectator and Chat.can_send(result)
	if send!=null: send.disabled=not can_send
	if input!=null: input.editable=live and not exhausted
	if pacing!=null:
		if exhausted: pacing.text="Лимит матча исчерпан."
		elif not live: pacing.text="Матч завершён. Чат доступен только для чтения."
		elif not can_send: pacing.text="Отправка недоступна. Можно набрать следующее сообщение."
		else: pacing.text="Можно отправить одно сообщение в этом раунде."
	var available := Chat.visible(result,spectator)
	var visible: Array=[]
	for message in available:
		var id := str(message.get("speaker_id",""))
		if id!="you" and (Rules.is_muted(ui.career,id) or Rules.is_blocked(ui.career,id)): continue
		visible.append(message)
	var full_count := visible.size()
	var by_serial := {}
	for row in visible: by_serial[int(row.get("serial",0))]=row
	var filter := root.find_child("ChatFilter",true,false) as OptionButton
	var filter_id := filter.get_selected_id() if filter!=null else 0
	if filter_id==1: visible=visible.filter(func(row): return row.get("channel")=="ALL")
	if filter_id==2: visible=visible.filter(func(row): return row.get("channel")=="TEAM")
	var revision := str([visible,full_count,filter_id,ui.ui_language,live,compact])
	if root.get_meta("chat_revision","")==revision: return
	var updating := root.has_meta("chat_revision")
	root.set_meta("chat_revision",revision)
	var count := root.find_child("ChatCount",true,false) as Label
	if count!=null:
		count.text=("%d/%d"%[visible.size(),full_count] if filter_id!=0 else "%d сообщ."%full_count)
		if not spectator and int(result.get("match_chat_version",0))==Chat.VERSION:
			count.tooltip_text="Лимит всей игры: %d сообщений, включая скрытый командный чат."%int(result.get("match_chat_limit",10))
	if compact: visible=visible.slice(maxi(0,visible.size()-3))
	for node in messages.get_children():
		messages.remove_child(node)
		node.queue_free()
	if visible.is_empty():
		var empty := "Пока тихо. Игроки сосредоточены на матче." if live and int(result.get("match_chat_version",0))==Chat.VERSION else "Записанных сообщений нет."
		_label(messages,empty,12,MUTED)
	for message in visible:
		var tint := Broadcast.team_tint(int(message.get("side",0)))
		var card := PanelContainer.new()
		var skin := Broadcast.skin(Color("#202a36"),tint,7,true)
		if compact:
			skin.set_border_width_all(0)
			skin.border_width_left=3
			skin.set_corner_radius_all(3)
			skin.content_margin_left=11
			skin.content_margin_top=5
			skin.content_margin_bottom=5
		card.add_theme_stylebox_override("panel",skin)
		messages.add_child(card)
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation",2)
		card.add_child(body)
		var meta := HBoxContainer.new()
		meta.add_theme_constant_override("separation",8)
		body.add_child(meta)
		var r := int(message.get("round",0))
		var time := "РАЗМИНКА" if r==0 else "R%02d"%r
		var scope := "КОМАНДА" if message.get("channel")=="TEAM" else "ВСЕ"
		if int(message.get("reply_to",0))>0: scope+=" · "+"ОТВЕТ"
		var tag := _label(meta,time+" · "+scope,10,MUTED)
		tag.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		tag.autowrap_mode=TextServer.AUTOWRAP_OFF
		var name := _label(meta,str(message.get("name","")),12,tint,true)
		if message.get("speaker_id")=="you": name.text+=" · "+"ВЫ"
		var lang := "ru"
		var prior: Dictionary=by_serial.get(int(message.get("reply_to",0)),{})
		if not compact and not prior.is_empty():
			var quote := _label(body,"↳ "+str(prior.get("name",""))+": "+str(prior.get(lang,"")).left(85),11,MUTED)
			quote.tooltip_text=str(prior.get(lang,""))
		_label(body,str(message.get(lang,"")),13,INK)
		if live and not exhausted and not compact and not spectator and input!=null and message.get("speaker_id")!="you":
			var reply := Button.new()
			reply.text="Ответить"
			reply.size_flags_horizontal=Control.SIZE_SHRINK_END
			reply.add_theme_font_size_override("font_size",11)
			reply.pressed.connect(_prepare_reply.bind(root,str(message.get("name","")),str(message.get("channel","ALL"))))
			meta.add_child(reply)
	# New rounds and filter changes replace the rows after the page-wide styling pass.
	if updating and not spectator:
		InterfaceUI.stabilize_layout(messages)
		Palette.faceit_controls(messages)

static func _prepare_reply(root: Control,nickname: String,channel: String) -> void:
	var input := root.find_child("ChatInput",true,false) as LineEdit
	var channels := root.find_child("ChatChannel",true,false) as OptionButton
	if input==null or channels==null or not input.editable: return
	channels.select(0 if channel=="TEAM" else 1)
	var mention := "@"+nickname+" "
	if not input.text.begins_with(mention): input.text=(mention+input.text).left(input.max_length)
	input.grab_focus()
	input.caret_column=input.text.length()
