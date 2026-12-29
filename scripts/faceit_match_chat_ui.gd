extends RefCounted

const Chat = preload("res://scripts/faceit_match_chat.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Broadcast = preload("res://scripts/matchroom_broadcast.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const Palette = preload("res://scripts/ui_neutral_palette.gd")
const INK := Color("#edf3fc")
const MUTED := Color("#a6b1c1")
const ORANGE := Color("#ff782e")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const QUICK := ["Ку всем","Хорош!","Спасибо","Сорян","Го вместе","Дай флешку","Какой план?"]

static func _action(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text=caption
	button.pressed.connect(action)
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y=34
	button.add_theme_font_size_override("font_size",14)
	parent.add_child(button)
	return button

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
	root.add_theme_constant_override("separation",5 if compact else 10)
	panel.add_child(root)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",8)
	root.add_child(header)
	_label(header,"ОБЩИЙ ЧАТ" if spectator else "ЧАТ МАТЧА",13 if compact else 18,ORANGE,true)
	var count := _label(header,"",11,MUTED)
	count.name="ChatCount"
	count.size_flags_horizontal=Control.SIZE_SHRINK_END
	count.autowrap_mode=TextServer.AUTOWRAP_OFF
	if compact:
		_action(header,"Открыть чат",Callable(ui,"_select_page_section").bind("CHAT"))
	if spectator: _label(root,"Видны только сообщения для всех игроков.",13,MUTED)
	if not spectator and not compact:
		var filters := OptionButton.new()
		filters.name="ChatFilter"
		filters.add_item("Все доступные",0)
		filters.add_item("Только общий",1)
		filters.add_item("Только команда",2)
		filters.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		header.add_child(filters)
		filters.item_selected.connect(func(_index: int):
			refresh(ui,root,result,live,spectator,compact))
	var messages := VBoxContainer.new()
	messages.name="ChatMessages"
	messages.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	messages.add_theme_constant_override("separation",4 if compact else 6)
	if compact or spectator:
		root.add_child(messages)
	else:
		var scroll := ScrollContainer.new()
		scroll.name="ChatScroll"
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size.y=clampf(InterfaceUI.workspace_size(ui).y*0.48,280.0,510.0)
		root.add_child(scroll)
		scroll.add_child(messages)
	if live and not spectator and not compact and int(result.get("match_chat_version",0))==Chat.VERSION and _has_player(result):
		var quote := HBoxContainer.new()
		quote.name="ChatReply"
		quote.visible=false
		root.add_child(quote)
		_label(quote,"",14,ORANGE).name="ReplyLabel"
		_action(quote,"Отменить ответ",_clear_reply.bind(root))
		var quick := HFlowContainer.new()
		quick.name="ChatQuick"
		root.add_child(quick)
		for phrase in QUICK:
			var choice := _action(quick,phrase,_draft.bind(root,phrase))
			choice.tooltip_text="Вставить в поле ввода"
			choice.set_meta("team_only",phrase in ["Го вместе","Дай флешку","Какой план?"])
		var composer := HBoxContainer.new()
		composer.add_theme_constant_override("separation",6)
		root.add_child(composer)
		var channels := OptionButton.new()
		channels.name="ChatChannel"
		channels.add_item("Команда",0)
		channels.add_item("Всем",1)
		composer.add_child(channels)
		var input := LineEdit.new()
		input.name="ChatInput"
		input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		input.custom_minimum_size.y=44
		input.max_length=120
		input.placeholder_text="Написать команде…"
		composer.add_child(input)
		var send := Button.new()
		send.name="ChatSend"
		send.text="Отправить"
		send.custom_minimum_size.y=44
		composer.add_child(send)
		var pacing := _label(root,"",13,MUTED)
		pacing.name="ChatPacing"
		var notice := _label(root,"Укажи @ник для обращения к игроку. Enter отправляет сообщение.",13,MUTED)
		notice.name="ChatNotice"
		channels.item_selected.connect(_channel.bind(root))
		var submit := func():
			if not is_instance_valid(root) or not root.is_inside_tree() or root.is_queued_for_deletion(): return
			if not ui.match_busy or ui.room_simulator==null or not Chat.can_send(ui.room_simulator.result): return
			var channel := "TEAM" if channels.get_selected_id()==0 else "ALL"
			var serial := int(root.get_meta("reply_serial",0))
			if serial>0 and input.text.trim_prefix(str(root.get_meta("reply_prefix"))).strip_edges().is_empty():
				notice.text="Добавь текст ответа после ника."
				return
			if ui.room_simulator.send_match_chat(input.text,channel,serial):
				input.clear()
				_clear_reply(root)
				var filter := root.find_child("ChatFilter",true,false) as OptionButton
				if filter.selected!=0: filter.select(2 if channel=="TEAM" else 1)
				root.set_meta("follow_chat",true)
				notice.text="Сообщение отправлено."
				ui._refresh_match_chat()
			else:
				notice.text="Проверь текст, канал и ник адресата."
		send.pressed.connect(submit)
		input.text_submitted.connect(func(_value: String): submit.call())
	refresh(ui,root,result,live,spectator,compact)
	return root

static func _has_player(result: Dictionary) -> bool:
	for p in result.get("scoreboard",[]):
		if p is Dictionary and p.get("id")=="you": return true
	return false

static func refresh(ui,root: Control,result: Dictionary,live: bool,spectator: bool=false,compact: bool=false) -> void:
	if not is_instance_valid(root): return
	var messages := root.find_child("ChatMessages",true,false) as VBoxContainer
	if messages==null: return
	var send := root.find_child("ChatSend",true,false) as Button
	var input := root.find_child("ChatInput",true,false) as LineEdit
	var pacing := root.find_child("ChatPacing",true,false) as Label
	var exhausted: bool=result.get("match_chat",[]).size()>=int(result.get("match_chat_limit",10))
	var can_send := live and not spectator and Chat.can_send(result)
	if send!=null: send.disabled=not can_send
	if input!=null:
		input.editable=live and not exhausted and _has_player(result)
		root.get_node("ChatQuick").visible=input.editable
		if not input.editable: _clear_reply(root)
	if pacing!=null:
		if exhausted: pacing.text="Лимит матча исчерпан."
		elif not live: pacing.text="Матч завершён. Чат доступен только для чтения."
		elif not can_send: pacing.text="Ты уже написал в этом раунде. Следующее сообщение можно подготовить сейчас."
		else: pacing.text="Одно сообщение за раунд · до 120 символов"
	var available := Chat.visible(result,spectator)
	var visible: Array=[]
	for message in available:
		var id := str(message.get("speaker_id",""))
		if id!="you" and (Rules.is_muted(ui.career,id) or Rules.is_blocked(ui.career,id)): continue
		visible.append(message)
	var full_count := visible.size()
	var by_serial := {}
	for row in visible: by_serial[int(row.get("serial",0))]=row
	if root.has_meta("reply_serial") and not by_serial.has(root.get_meta("reply_serial")): _clear_reply(root)
	var filter := root.find_child("ChatFilter",true,false) as OptionButton
	var filter_id := filter.get_selected_id() if filter!=null else 0
	if filter_id==1: visible=visible.filter(func(row): return row.get("channel")=="ALL")
	if filter_id==2: visible=visible.filter(func(row): return row.get("channel")=="TEAM")
	var revision := str([visible,full_count,filter_id,ui.ui_language,live,compact,exhausted])
	if root.get_meta("chat_revision","")==revision: return
	var scroll := root.get_node_or_null("ChatScroll") as ScrollContainer
	var follow := bool(root.get_meta("follow_chat",false)) or int(root.get_meta("last_filter",-1))!=filter_id
	if scroll!=null:
		var bar:=scroll.get_v_scroll_bar()
		follow=follow or bar.value+bar.page>=bar.max_value-4
	root.set_meta("last_filter",filter_id)
	root.set_meta("follow_chat",false)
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
		var empty := "В этом канале пока нет сообщений." if live and int(result.get("match_chat_version",0))==Chat.VERSION else "Записанных сообщений нет."
		_label(messages,empty,12,MUTED)
	var ratings := {}
	for p in result.get("scoreboard",[]):
		if p is Dictionary and p.has("elo_before"): ratings[p.get("id","")]=int(p.elo_before)
	for message in visible:
		var tint := Broadcast.team_tint(int(message.get("side",0)))
		var card := PanelContainer.new()
		var own: bool=message.get("speaker_id")=="you"
		var skin := Broadcast.skin(Color("#35271f") if own else Color("#202227"),ORANGE if own else tint,10,true)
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
		var time := "Разминка" if r==0 else ("Р%d"%r if compact else "Раунд %d"%r)
		var scope := "КОМАНДА" if message.get("channel")=="TEAM" else "ВСЕ"
		var elo := int(ratings.get(message.get("speaker_id",""),0))
		if not compact and elo>0: meta.add_child(Badge.make(elo,true,25,0,22))
		var name := _label(meta,str(message.get("name","")),12 if compact else 15,ORANGE if own else tint,true)
		if own: name.text+=" · Ты"
		var tag := _label(meta,time+" · "+scope,11 if compact else 13,MUTED)
		tag.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		tag.autowrap_mode=TextServer.AUTOWRAP_OFF
		var prior: Dictionary=by_serial.get(int(message.get("reply_to",0)),{})
		if not compact and not prior.is_empty() and prior.channel==message.channel:
			var quote := _label(body,"↳ "+str(prior.get("name",""))+" · "+str(prior.get("ru","")).left(85),13,MUTED)
			quote.tooltip_text=str(prior.get("ru",""))
		_label(body,str(message.get("ru","")),13 if compact else 16,INK)
		if live and not exhausted and not compact and not spectator and input!=null and message.get("speaker_id")!="you":
			var reply := _action(meta,"Ответить",_prepare_reply.bind(root,message))
			reply.size_flags_horizontal=Control.SIZE_SHRINK_END
	# New rounds and filter changes replace the rows after the page-wide styling pass.
	if updating and not spectator:
		InterfaceUI.stabilize_layout(messages)
		Palette.faceit_controls(messages)
	if scroll!=null and follow: _bottom.call_deferred(scroll)

static func _bottom(scroll: ScrollContainer) -> void:
	if not is_instance_valid(scroll) or not scroll.is_inside_tree(): return
	await scroll.get_tree().process_frame
	if is_instance_valid(scroll): scroll.scroll_vertical=int(scroll.get_v_scroll_bar().max_value)

static func _channel(index: int,root: Control) -> void:
	var input := root.find_child("ChatInput",true,false) as LineEdit
	var old := int(root.get_meta("draft_channel",0))
	if index!=old:
		_clear_reply(root)
		root.set_meta("draft_"+str(old),input.text)
		root.set_meta("draft_channel",index)
		input.text=str(root.get_meta("draft_"+str(index),""))
		root.get_node("ChatNotice").text="Сообщение увидит только команда." if index==0 else "Сообщение увидят обе команды и зрители."
	input.placeholder_text="Написать команде…" if index==0 else "Написать всем игрокам…"
	for choice in root.get_node("ChatQuick").get_children():
		choice.visible=index==0 or not choice.get_meta("team_only",false)

static func _draft(root: Control,phrase: String) -> void:
	var input := root.find_child("ChatInput",true,false) as LineEdit
	if not input.editable: return
	var draft := (input.text.strip_edges()+" "+phrase).strip_edges()
	if draft.length()>input.max_length:
		root.get_node("ChatNotice").text="Не хватает места для фразы. Сократи сообщение."
		return
	input.text=draft
	input.grab_focus()
	input.caret_column=input.text.length()

static func _clear_reply(root: Control) -> void:
	if not root.has_meta("reply_serial"): return
	var input := root.find_child("ChatInput",true,false) as LineEdit
	input.text=input.text.trim_prefix(str(root.get_meta("reply_prefix")))
	root.remove_meta("reply_serial")
	root.remove_meta("reply_prefix")
	root.get_node("ChatReply").hide()

static func _prepare_reply(root: Control,message: Dictionary) -> void:
	var input := root.find_child("ChatInput",true,false) as LineEdit
	var channels := root.find_child("ChatChannel",true,false) as OptionButton
	if input==null or channels==null or not input.editable: return
	_clear_reply(root)
	channels.select(0 if message.channel=="TEAM" else 1)
	_channel(channels.selected,root)
	var mention := "@"+str(message.name)+" "
	if not input.text.begins_with(mention) and (mention+input.text).length()>input.max_length:
		root.get_node("ChatNotice").text="Сократи черновик, чтобы добавить ник."
		return
	root.set_meta("reply_serial",int(message.serial))
	root.set_meta("reply_prefix",mention)
	root.get_node("ChatReply/ReplyLabel").text="Ответ для "+str(message.name)+" · "+str(message.ru).left(80)
	root.get_node("ChatReply").show()
	if not input.text.begins_with(mention): input.text=mention+input.text
	input.grab_focus()
	input.caret_column=input.text.length()
