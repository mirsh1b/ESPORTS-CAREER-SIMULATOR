extends RefCounted

# Private, account-scoped presenter for two distinct inboxes. Callers supply
# an already authorised thread, public presence, and channel-specific actions.
# No global contact cache, no access to public/group mail, no simulation.
const Desk = preload("res://scripts/link_workspace_ui.gd")
const F = preload("res://scripts/faceit_social_design.gd")
const Icons = preload("res://scripts/link_visuals.gd")
const Reads = preload("res://scripts/chat_read_visibility.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const Moments = preload("res://scripts/dialogue_moments.gd")
const Connections = preload("res://scripts/link_faceit_connections.gd")
const Sections = preload("res://scripts/link_sections.gd")
const Calendar = preload("res://scripts/career_dates.gd")
const Policy = preload("res://scripts/social_message_policy.gd")
const INK:=Color("#f8f6fc")

static func _tint(link: bool) -> Color:
	return Desk.ACCENT if link else Color("#ff9860")

static func _edge(link: bool) -> Color:
	return Desk.LINE if link else Color("#373737")

static func _muted(link: bool) -> Color:
	return Desk.DIM if link else Color("#bab7b4")

static func shell(link: bool, fill: Color, stroke: Color, x: int, y: int, radius: int) -> StyleBoxFlat:
	var style:=Desk.box(fill,stroke,x,y,radius) if link else F.skin(fill,stroke,x,y)
	style.set_corner_radius_all(radius)
	return style

static func action(parent: Control, title: String, link: bool, primary: bool=false, icon_key: String="") -> Button:
	var b:=Button.new()
	b.text=title
	b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(b)
	if link: Desk.action(b,primary,icon_key)
	else: F.action(b,primary,icon_key)
	b.add_theme_font_size_override("font_size",16)
	b.custom_minimum_size.y=39
	return b

static func _stamp(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(float(value)) or float(value)<0.0 or float(value)>4207592159.0 or floorf(float(value))!=float(value): return -1
	return int(value)

static func time_of(value: Variant) -> String:
	var stamp:=_stamp(value)
	return "" if stamp<0 else "%02d:%02d"%[floori(float(posmod(stamp,1440))/60.0),posmod(stamp,60)]

static func _date(day: int, today: int) -> String:
	if day<1: return "Дата не сохранена"
	var d:=Calendar.date(day)
	var month:=["января","февраля","марта","апреля","мая","июня","июля","августа","сентября","октября","ноября","декабря"]
	var text:="%d %s"%[int(d.day),month[int(d.month)-1]]
	if day==today: return "Сегодня, "+text
	if day==today-1: return "Вчера, "+text
	return text+" "+str(d.year)

static func _divider(parent: Control, link: bool, title: String) -> HBoxContainer:
	var row:=Desk.h(parent,15)
	row.custom_minimum_size.y=32
	for i in 2:
		var rule:=ColorRect.new()
		rule.color=_edge(link)
		rule.custom_minimum_size.y=1
		rule.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rule.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(rule)
		if i==0: Desk.line(row,title,19 if link else 14,Desk.ACCENT if title=="Новые сообщения" else _muted(link),false)
	return row

static func _message(row: Dictionary, language: String) -> String:
	# Old careers may contain plain text or localisation dictionaries.
	if not (row.has("text") or row.has("reply") or row.has("voice") or row.has("intent")): return "Сообщение без текста"
	var value:=Dialogue.message_text(row,language)
	return value if not value.is_empty() else "Сообщение без текста"

static func _resize(bubble: PanelContainer, scroll: ScrollContainer, natural: float) -> void:
	if not is_instance_valid(bubble) or not is_instance_valid(scroll): return
	var ceiling:=maxf(165.0,minf(scroll.size.x*0.78,795.0))
	bubble.custom_minimum_size.x=clampf(natural,130.0,ceiling)

static func _history_style(link: bool, own: bool) -> StyleBoxFlat:
	var bg:=Color("#493972") if own else Color("#243047")
	var edge:=Color.TRANSPARENT
	if not link:
		bg=Color("#442c1e") if own else Color("#282829")
		edge=Color("#6b422a") if own else Color("#393939")
	var style:=shell(link,bg,edge,24 if link else 15,19 if link else 10,22 if link else 9)
	if own: style.corner_radius_bottom_right=3
	else: style.corner_radius_bottom_left=3
	return style

static func _receipt(parent: Control, row: Dictionary, link: bool, ru: bool) -> void:
	var confirmed: bool=row.get("delivery")=="READ"
	if not confirmed and row.get("delivery")!="UNREAD": return
	var state:=Desk.line(parent,"✓✓" if confirmed else "✓",14,Desk.MINT if link and confirmed else (_tint(link) if confirmed else _muted(link)),false)
	state.name="SocialMessageDelivery" if confirmed else "PrivateSent"
	state.mouse_filter=Control.MOUSE_FILTER_PASS
	state.tooltip_text=Reads.delivery(ru,confirmed,row.get("read_minute"))
	state.size_flags_vertical=Control.SIZE_SHRINK_END

static func _bubble(parent: Control, scroll: ScrollContainer, data: Dictionary, link: bool, portrait: Texture2D, original: Dictionary, tracked: Dictionary, observer, extra: Callable) -> Dictionary:
	var own: bool=data.own
	var row: Dictionary=data.row
	var at: int=data.at
	var block:=Desk.v(parent,2)
	var space:=Control.new()
	space.custom_minimum_size.y=4
	block.add_child(space)
	var lane:=Desk.h(block,17 if link else 10)
	lane.alignment=BoxContainer.ALIGNMENT_END if own else BoxContainer.ALIGNMENT_BEGIN
	var head: Control
	if link:
		head=Desk.portrait(observer.host.career,"you",52,true) if own else Icons.avatar(portrait,52,Color.TRANSPARENT,true)
		if not own: lane.add_child(head)
	elif not own:
		var gutter:=Control.new()
		gutter.custom_minimum_size.x=38
		gutter.mouse_filter=Control.MOUSE_FILTER_IGNORE
		lane.add_child(gutter)
		head=Icons.avatar(portrait,38)
		gutter.add_child(head)
	var bubble:=PanelContainer.new()
	bubble.size_flags_horizontal=Control.SIZE_SHRINK_END if own else Control.SIZE_SHRINK_BEGIN
	bubble.add_theme_stylebox_override("panel",_history_style(link,own))
	lane.add_child(bubble)
	if own and link: lane.add_child(head)
	var column:=Desk.v(bubble,5)
	var quote: Button
	if link:
		bubble.tooltip_text=str(data.get("link_sender",""))
		bubble.accessibility_name=bubble.tooltip_text+" · "+str(data.body)
	if not original.is_empty():
		quote=Button.new()
		quote.name="PrivateQuote"
		quote.text="↳  "+str(original.body).replace("\n"," ")
		quote.alignment=HORIZONTAL_ALIGNMENT_LEFT
		quote.clip_text=true
		quote.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		quote.tooltip_text="К сообщению: "+str(original.body)
		var bar:=shell(link,Color("#00000024"),_tint(link),8,3,3)
		bar.set_border_width_all(0)
		bar.border_width_left=3
		quote.add_theme_font_size_override("font_size",14)
		quote.add_theme_color_override("font_color",_tint(link))
		quote.add_theme_stylebox_override("normal",bar)
		quote.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		column.add_child(quote)
	var line:=Desk.h(column,21 if link else 12)
	var body:=Label.new()
	body.text=str(data.body)
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size",25 if link else 18)
	body.add_theme_color_override("font_color",Desk.TEXT if link else INK)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(body)
	var meta:=Desk.h(line,5)
	meta.size_flags_vertical=Control.SIZE_SHRINK_END
	if not own and data.unread and int(data.serial)>0:
		observer.watch(body,int(data.serial))
		var dot:=Desk.line(meta,"●",14,_tint(link),false)
		dot.name="PrivateUnread"
		dot.mouse_filter=Control.MOUSE_FILTER_PASS
		dot.tooltip_text="Новое сообщение"
		tracked[int(data.serial)]=dot
	if at>=0:
		var stamp:=Desk.line(meta,time_of(at),20 if link else 14,Color("#e4dafa") if own and link else (Color("#efbd95") if own else _muted(link)),false)
		stamp.size_flags_vertical=Control.SIZE_SHRINK_END
	if own: _receipt(meta,row,link,observer.host.ui_language=="ru")
	if link: meta.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if extra.is_valid(): extra.call(column,row)
	var font:=body.get_theme_font("font")
	var natural:=font.get_string_size(body.text,HORIZONTAL_ALIGNMENT_LEFT,-1,body.get_theme_font_size("font_size")).x+meta.get_combined_minimum_size().x+51.0
	if link: natural+=27.0
	if quote!=null: natural=maxf(natural,364.0)
	if column.get_child_count()>1: natural=maxf(natural,370.0)
	data.natural=natural
	_resize(bubble,scroll,natural)
	data.merge({"node":block,"avatar":head,"gap":space,"quote":quote,"text":body,"bubble":bubble})
	return data

static func _filter(rows: Array, query: String, accent: Color) -> Array:
	var matches: Array=[]
	var previous: Dictionary={}
	for row in rows: row.separator.visible=false
	for row in rows:
		var visible:=query.is_empty() or str(row.match_text).contains(query)
		row.node.visible=visible
		if not visible: continue
		var same_day: bool=not previous.is_empty() and row.day==previous.day
		var grouped: bool=same_day and int(row.at)>=0 and row.own==previous.own and int(row.at)>=int(previous.at) and int(row.at)-int(previous.at)<=10 and int(row.idx)==int(previous.idx)+1
		if not same_day: row.separator.visible=true
		if is_instance_valid(row.avatar): row.avatar.visible=not grouped
		row.gap.visible=not grouped and same_day
		row.text.add_theme_color_override("font_color",(Desk.TEXT if row.has("link_sender") else INK) if query.is_empty() else accent)
		matches.append(row.node)
		previous=row
	return matches

# Opening another page can free both controls before the deferred scroll.
static func _jump(scroll_ref: WeakRef, target_ref: WeakRef) -> void:
	var scroll:=scroll_ref.get_ref() as ScrollContainer
	var target:=target_ref.get_ref() as Control
	if is_instance_valid(scroll) and is_instance_valid(target) and target.is_visible_in_tree():
		scroll.ensure_control_visible(target)

static func _focus_original(scroll: ScrollContainer, target: Control, field: LineEdit) -> void:
	if not is_instance_valid(field) or not is_instance_valid(target) or not is_instance_valid(scroll): return
	if not field.text.is_empty():
		field.clear()
		field.text_changed.emit("")
	_jump.call_deferred(weakref(scroll),weakref(target))
	var pulse:=target.create_tween()
	target.modulate=Color(1.3,1.3,1.3)
	pulse.tween_property(target,"modulate",Color.WHITE,0.65)

static func _search(_ui, parent: Control, scroll: ScrollContainer, observer, rows: Array, link: bool, missing: Label) -> LineEdit:
	observer.navigation(parent,scroll)
	var bar: HBoxContainer=observer.jump_button.get_parent()
	bar.add_theme_constant_override("separation",6)
	var field:=Desk.search(bar,"LinkPrivateHistorySearch" if link else "SocialHistorySearch","Поиск по переписке")
	field.custom_minimum_size.y=46 if link else 38
	field.add_theme_stylebox_override("normal",shell(link,Desk.BG if link else Color("#1b1b1c"),_edge(link),10,5,8))
	field.add_theme_stylebox_override("focus",shell(link,Desk.BG if link else Color("#1b1b1c"),_tint(link),10,5,8))
	if link:
		field.add_theme_font_size_override("font_size",21)
		field.add_theme_stylebox_override("normal",shell(true,Color.TRANSPARENT,Color.TRANSPARENT,0,4,0))
		var loupe:=Desk.glyph(bar,"LFG",23,Desk.DIM)
		bar.move_child(loupe,0)
	bar.move_child(field,1 if link else 0)
	var count:=Desk.line(bar,"",15,_tint(link),false)
	var previous:=action(bar,"↑",link)
	var next:=action(bar,"↓",link)
	previous.name="PrivatePreviousHit"
	next.name="PrivateNextHit"
	previous.tooltip_text="Предыдущее совпадение"
	next.tooltip_text="Следующее совпадение  ·  Enter"
	for b in [observer.jump_button,observer.latest_button]:
		if link: Desk.action(b,false,"",0,true)
		else: F.action(b)
		b.size_flags_horizontal=Control.SIZE_SHRINK_END
		b.custom_minimum_size.y=38
		b.add_theme_font_size_override("font_size",20 if link else 15)
		if link:
			b.clip_text=false
			b.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
			b.add_theme_color_override("font_color",Desk.ACCENT)
	var state:={"matches":[],"index":0,"before":-1}
	var highlight:=func(target: Control):
		for row in rows:
			var style:=_history_style(link,row.own)
			if row.node==target:
				style.border_color=_tint(link)
				style.bg_color=style.bg_color.lerp(_tint(link),0.17)
			row.bubble.add_theme_stylebox_override("panel",style)
	var step:=func(delta: int):
		var hits: Array=state.matches
		if hits.is_empty(): return
		state.index=posmod(int(state.index)+delta,hits.size())
		count.text="%d из %d"%[int(state.index)+1,hits.size()]
		highlight.call(hits[int(state.index)])
		_jump.call_deferred(weakref(scroll),weakref(hits[int(state.index)]))
	var update:=func(value: String):
		var query:=value.strip_edges().to_lower()
		var searching:=not query.is_empty()
		if searching and state.before==-1: state.before=scroll.scroll_vertical
		state.matches=_filter(rows,query,_tint(link))
		state.index=0
		for node in [previous,next,count]: node.visible=searching
		previous.disabled=state.matches.size()<=1
		next.disabled=previous.disabled
		observer.jump_button.visible=not searching
		observer.latest_button.visible=not searching
		observer._update_navigation()
		missing.visible=searching and state.matches.is_empty()
		count.text="0 из 0"
		if searching:
			step.call(0)
		elif int(state.before)>=0:
			highlight.call(null)
			scroll.set_deferred("scroll_vertical",int(state.before))
			state.before=-1
	field.text_changed.connect(update)
	field.gui_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel") and not field.text.is_empty():
			field.clear()
			field.text_changed.emit("")
			field.accept_event())
	previous.pressed.connect(step.bind(-1))
	next.pressed.connect(step.bind(1))
	field.text_submitted.connect(func(_value: String): step.call(1))
	update.call("")
	return field

# Rows are newest-first as stored; reverse only a local view. Visibility,
# focus and the exact serial handshake remain owned by ChatReadVisibility.
static func history(ui, parent: Control, s: Dictionary, id: String, link: bool, avatar: Texture2D, key: String, on_read: Callable, extra: Callable=Callable()) -> ScrollContainer:
	var scroll:=ScrollContainer.new()
	scroll.name="LinkPrivateHistory" if link else "SocialChatHistory"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y=190
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list:=Desk.v(scroll,18 if link else 4)
	var locked: bool=id in s.get("blocked",[]) or id in s.get("muted",[]) or (not link and F.Rules._blocked(s,id))
	var source:=[] if locked else Dialogue.thread_messages(s,id)
	source.reverse()
	if source.is_empty():
		var intro:=Desk.v(list,8)
		intro.name="PrivateEmpty"
		intro.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		intro.custom_minimum_size.y=120
		var icon:=Desk.glyph(intro,"FILTERS" if locked else "MESSAGES",42,_tint(link))
		icon.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		var title:=Desk.line(intro,"Переписка приостановлена" if locked else "Напиши первым",22,INK)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var hint:=Desk.line(intro,("Разблокируй контакт, чтобы продолжить." if id not in s.get("muted",[]) else "Включи звук, чтобы продолжить.") if locked else "Можно начать с готовой темы или написать своими словами.",16,_muted(link))
		hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		return scroll
	var tracked:={}
	var boundary: HBoxContainer
	var observer=Reads.attach(ui,list,func(serials: Array) -> Dictionary:
		if ui.has_node("SocialDialogueMenu"): return {}
		var result: Dictionary=on_read.call(serials)
		# A reply becomes a possible continuation only after a real read,
		# including when the same conversation stays open on screen.
		if result.get("changed",false) and scroll.is_visible_in_tree():
			var composer: Node=ui.page_container.find_child("LinkPrivateInput" if link else "SocialMessageInput",true,false)
			if is_instance_valid(composer) and composer.has_meta("refresh_private_topics"):
				var refresh: Callable=composer.get_meta("refresh_private_topics")
				if refresh.is_valid(): refresh.call_deferred()
		for serial in result.get("confirmed",[]):
			if is_instance_valid(tracked.get(serial)):
				tracked[serial].hide()
				tracked.erase(serial)
		var marker:=list.get_node_or_null("LinkNewMessages")
		if marker!=null and tracked.is_empty(): marker.hide()
		return result)
	var originals:={}
	var duplicates:={}
	for raw in source:
		var serial:=int(raw.get("serial",-1))
		if duplicates.has(serial): duplicates[serial]=true
		else: duplicates[serial]=false
	var rows: Array=[]
	# Only LINK uses real LINK nicknames. Do not query another channel
	# or an unverified FACEIT binding to label a private conversation.
	var self_name: String=""
	var peer_name: String=""
	if link:
		var inbox=preload("res://scripts/link_private_inbox.gd")
		self_name=str(inbox.author(ui.career,"you",true).get("name","Ты"))
		peer_name=str(inbox.author(ui.career,id,true).get("name","Собеседник"))
	var previous_day:=-99
	var separator: HBoxContainer
	for row in source:
		if row.get("id","")!=id: continue
		var serial:=int(row.get("serial",-1))
		var stamp:=_stamp(row.get("minute"))
		var day:=-1 if stamp<0 else floori(float(stamp)/1440.0)+1
		var own: bool=row.get("source","")=="PLAYER"
		var body:=_message(row,ui.ui_language)
		var data:={"row":row,"serial":serial,"body":body,"idx":rows.size(),"match_text":body.to_lower(),"own":own,"unread":not duplicates[serial] and not Dialogue.owner_read(s,id,row),"at":stamp,"day":day}
		if link: data["link_sender"]=self_name if own else peer_name
		if day!=previous_day:
			separator=_divider(list,link,_date(day,int(ui.career.get("day",1))))
			previous_day=day
		data.separator=separator
		if link and boundary==null and not own and data.unread and serial>0:
			boundary=_divider(list,true,"Новые сообщения")
			boundary.name="LinkNewMessages"
		var original: Dictionary=originals.get(int(row.get("reply_to_serial",-1)),{})
		if own or original.is_empty() or int(original.at)<0 or stamp<=int(original.at): original={}
		# A reply immediately below its source needs no duplicate preview.
		# Preserve the jump for out-of-order replies and messages from older dates.
		if not original.is_empty() and int(original.day)==day and int(original.idx)+1==rows.size(): original={}
		_bubble(list,scroll,data,link,avatar,original,tracked,observer,extra)
		if own and serial>0 and not duplicates[serial]: originals[serial]=data
		if not original.is_empty(): data.origin=original.node
		rows.append(data)
	var missing:=Desk.line(list,"Совпадений нет. Попробуй другое слово.",17,_muted(link))
	missing.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var field:=_search(ui,parent,scroll,observer,rows,link,missing)
	if link:
		var rule:=ColorRect.new()
		rule.color=Desk.LINE
		rule.custom_minimum_size.y=1
		parent.add_child(rule)
		parent.move_child(rule,scroll.get_index())
		if boundary!=null:
			field.text_changed.connect(func(value: String): boundary.visible=value.strip_edges().is_empty() and not tracked.is_empty())
	for data in rows:
		if data.has("origin"):
			data.quote.pressed.connect(_focus_original.bind(scroll,data.origin,field))
	# One resize handler for the entire transcript; no per-message polling.
	scroll.resized.connect(func():
		for data in rows: _resize(data.bubble,scroll,float(data.natural)))
	_remember(ui,scroll,field,key)
	return scroll

# Identity-specific navigation state is transient; it never enters a save.
# Wait for width-dependent wrapping before restoring the user's position.
static func _remember(ui, scroll: ScrollContainer, field: LineEdit, key: String) -> void:
	var positions: Dictionary=ui.get_meta("LinkChatScrollPositions",{})
	var bar:=scroll.get_v_scroll_bar()
	var target:=int(positions.get(key,-1))
	for _frame in 2:
		if not is_instance_valid(scroll) or not scroll.is_inside_tree(): return
		await scroll.get_tree().process_frame
	if not is_instance_valid(scroll) or not scroll.is_visible_in_tree() or not is_instance_valid(field): return
	if field.text.is_empty(): scroll.scroll_vertical=int(bar.max_value) if target<0 else target
	bar.value_changed.connect(func(value: float):
		if not is_instance_valid(field) or not field.text.is_empty(): return
		var saved: Dictionary=ui.get_meta("LinkChatScrollPositions",{})
		saved[key]=-1 if value>=bar.max_value-bar.page-8.0 else int(value)
		ui.set_meta("LinkChatScrollPositions",saved))

# Buttons only stage editable text. Keep the prior draft until the user
# either restores it or commits the new message via the regular send path.
static func draft(field: LineEdit, value: String) -> void:
	if not is_instance_valid(field) or not field.is_visible_in_tree() or not field.editable: return
	if not field.text.is_empty() and not field.has_meta("previous_draft") and field.text!=value:
		field.set_meta("previous_draft",field.text)
	field.text=value.left(field.max_length)
	field.text_changed.emit(field.text)
	field.caret_column=field.text.length()
	field.grab_focus()

static func _hint(raw: String, link: bool, repeat_count: int, status: String) -> String:
	if repeat_count>=3: return "Много сообщений за последние 15 минут. Лучше дать собеседнику время."
	if raw.is_empty():
		if status not in ["ONLINE","PARTY","QUEUED FOR FACEIT"]: return "Собеседник сейчас недоступен. Ответ может прийти позже."
		return "Выбери тему или напиши своими словами."
	if link and Connections.is_primary_request(raw): return "Просьба о доступе к FACEIT. Решение за собеседником."
	if not link and Connections.is_faceit_request(raw): return "Просьба поделиться LINK. Решение за собеседником."
	if Moments.Situations.party_intent(raw):
		return "Здесь можно только договориться. Приглашай в пати на FACEIT." if link else "После отправки игрок может принять приглашение в пати."
	if Moments.Situations.friend_intent(raw):
		return "Дружба на FACEIT оформляется отдельно." if link else "После отправки может появиться заявка в друзья."
	return "Черновик  ·  Enter, чтобы отправить"

# Read only the active conversation when ordering suggestions. Legacy inbox
# rows stay intact; a global channel, a hidden reply or a renamed peer cannot
# displace the current question.
static func _prompt_context(state: Dictionary,id: String,link: bool,messages: Array,status: String,invite: bool,now: int) -> Dictionary:
	var context:={"quick":Moments.prompts(state,id,status,link,messages,invite,now),"recent":{},"topics":{},"previous":"",
		"allow_party":invite and not link and status=="ONLINE","allow_play":status=="ONLINE","known":id in state.get("friends",[])}
	var spoken:=0
	for entry in messages:
		if not entry is Dictionary or entry.get("id")!=id or entry.get("source")!="PLAYER": continue
		var topic:=str(entry.get("topic","OTHER"))
		if spoken==0: context.previous=topic
		if spoken<4: context.recent[Moments.Situations.normalized_input(str(entry.get("text","")))]=true
		context.topics[topic]=int(context.topics.get(topic,0))+1
		spoken+=1
		if spoken>=12: break
	var turn:=Moments.Turns.current(state,id,messages,now)
	var bond: Dictionary=state.get("bonds",{}).get(id,{})
	var cooling:=int(bond.get("trust",40))<=22 or int(bond.get("tension",0))>=40
	if turn in ["DECLINE","REPAIR","QUEUE","ACCEPT","LATER","BRIDGE"] or cooling:
		context.allow_party=false
		context.allow_play=false
	if messages.is_empty(): return context
	var latest: Dictionary=messages[0]
	if latest.get("source")=="PLAYER":
		context.withdraw=latest.get("delivery")=="UNREAD" and str(latest.get("text","")).contains("?")
	elif Moments.Turns.exposed(state,id,latest) and latest.get("discussion_answer")==true and str(latest.get("topic","")) not in Dialogue.LinkMemory.OMIT:
		var visible:=messages.filter(func(row):return Dialogue.owner_read(state,id,row))
		var tail:=Dialogue.DialogueContext.last_answered(visible,id,now)
		context.can_ask=tail.get("topic","")==latest.get("topic","")
	return context

static func compose(ui, parent: Control, state: Dictionary, id: String, link: bool, status: String, text: String, eligible: bool, guard: Callable, edited: Callable, submit: Callable, open_topics: Callable, offer_party: bool=false) -> LineEdit:
	var stack:=Desk.v(parent,16 if link else 7)
	stack.name="PrivateComposer"
	var messages:=Dialogue.thread_messages(state,id) if eligible else []
	# Match the existing rolling-window decision rather than counting only
	# consecutive outgoing messages. The actual send policy remains authoritative.
	var count:=Policy.recent_count(messages,Dialogue.minute(ui.career))
	var quick:=Desk.h(stack,7)
	quick.name="LinkPrivateSuggestedReplies" if link else "SocialSuggestedReplies"
	quick.visible=eligible
	var catalogue:=_prompt_context(state,id,link,messages,status,offer_party,Dialogue.minute(ui.career)) if eligible else {}
	var options: Array=catalogue.get("quick",[])
	var row_parent: Control=stack
	if link:
		var surface:=PanelContainer.new()
		surface.add_theme_stylebox_override("panel",shell(true,Color("#101722"),Desk.LINE,13,12,16))
		stack.add_child(surface)
		row_parent=surface
	var row:=Desk.h(row_parent,16 if link else 8)
	var picker:=action(row,"Темы",link,false,"MESSAGES")
	picker.name="LinkDialogueTopics" if link else "SocialDialogueTopics"
	picker.tooltip_text="Все темы общения  ·  Выбранный вариант попадёт в черновик"
	picker.disabled=not eligible
	var field:=LineEdit.new()
	field.name="LinkPrivateInput" if link else "SocialMessageInput"
	field.max_length=300
	field.set_meta("private_catalogue",catalogue)
	field.placeholder_text="Сообщение…" if eligible else "Отправка недоступна"
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y=46
	field.editable=eligible
	field.text=text if eligible else ""
	field.add_theme_font_size_override("font_size",18)
	var bg:=Desk.BG if link else Color("#151515")
	for key in ["normal","focus","read_only"]:
		field.add_theme_stylebox_override(key,shell(link,bg,_tint(link) if key=="focus" else _edge(link),14,7,10 if link else 6))
	row.add_child(field)
	var send:=action(row,"Отправить",link,true,"SEND")
	send.name="LinkPrivateSend" if link else "SocialSendMessage"
	send.custom_minimum_size.y=46
	send.disabled=not eligible or field.text.strip_edges().is_empty()
	var foot:=Desk.h(stack,8)
	var note:=Desk.line(foot,"",14,_muted(link))
	note.name="PrivateHint"
	note.clip_text=false
	note.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	note.mouse_filter=Control.MOUSE_FILTER_PASS
	var restore:=action(foot,"Вернуть черновик",link,false,"BACK")
	restore.name="PrivateRestoreDraft"
	restore.add_theme_font_size_override("font_size",17)
	restore.add_theme_font_override("font",Desk.BOLD)
	restore.custom_minimum_size.y=42
	restore.visible=false
	restore.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var length:=Desk.line(foot,"",17,_muted(link),false)
	length.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if link:
		field.add_theme_stylebox_override("normal",shell(true,Color.TRANSPARENT,Color.TRANSPARENT,0,0,0))
		field.add_theme_font_size_override("font_size",21)
		picker.icon=null
		picker.custom_minimum_size=Vector2(110,62)
		send.custom_minimum_size=Vector2(194,62)
		send.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		send.add_theme_stylebox_override("disabled",shell(true,Color("#5f5883"),Color.TRANSPARENT,16,8,9))
		send.add_theme_color_override("font_disabled_color",Color("#101420"))
		note.add_theme_font_size_override("font_size",19)
		for button in [picker,send]:
			button.add_theme_font_override("font",Desk.BOLD)
			button.add_theme_font_size_override("font_size",22)
	length.visible=eligible
	var update:=func(value: String):
		var raw:=value.strip_edges()
		send.disabled=not field.editable or raw.is_empty()
		restore.visible=field.editable and field.has_meta("previous_draft")
		length.text="%d / %d"%[value.length(),field.max_length]
		length.add_theme_color_override("font_color",_tint(link) if value.length()>=270 else _muted(link))
		note.text=_hint(raw,link,count,status) if eligible else "Проверь настройки общения и текущую активность."
		note.tooltip_text=note.text
		note.add_theme_color_override("font_color",_tint(link) if count>=3 or (not raw.is_empty() and not note.text.begins_with("Черновик")) else _muted(link))
	update.call(field.text)
	field.text_changed.connect(func(value: String):
		update.call(value)
		if guard.call(): edited.call(value))
	restore.pressed.connect(func():
		if not guard.call(): return
		var previous:=str(field.get_meta("previous_draft",""))
		field.remove_meta("previous_draft")
		field.text=previous
		field.text_changed.emit(previous)
		field.caret_column=previous.length()
		field.grab_focus())
	picker.pressed.connect(func():
		if guard.call() and field.editable: open_topics.call(field))
	var commit:=func():
		if not is_instance_valid(field) or not field.is_visible_in_tree() or not field.editable or field.text.strip_edges().is_empty() or not guard.call(): return
		if ui.has_node("SocialDialogueMenu"): return
		submit.call(field)
	send.pressed.connect(commit)
	field.text_submitted.connect(func(_value: String): commit.call())
	var buttons: Array[Button]=[]
	for n in options.size():
		var entry: Dictionary=options[n]
		var phrase:=str(entry.text)
		var b:=action(quick,str(entry.title),link)
		b.name=("LinkSuggestedMessage" if link else "SocialSuggestedMessage")+str(n)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=40
		b.add_theme_font_size_override("font_size",15)
		b.clip_text=true
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_stylebox_override("normal",shell(link,Desk.LIFT if link else Color("#262423"),_edge(link),8,5,12 if link else 6))
		b.add_theme_color_override("font_color",_tint(link))
		if link:
			b.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
			b.clip_text=false
			b.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
			b.add_theme_font_override("font",Desk.BOLD)
			b.add_theme_font_size_override("font_size",18)
			b.add_theme_stylebox_override("normal",shell(true,Color("#2a2d47"),Color.TRANSPARENT,12,7,9))
		b.tooltip_text="В черновик: "+phrase
		buttons.append(b)
		b.pressed.connect(func():
			if guard.call() and n<options.size(): draft(field,str(options[n].text)))
	if eligible:
		var refresh:=func():
			if not is_instance_valid(field) or not field.is_visible_in_tree() or not guard.call(): return
			var revised:=_prompt_context(state,id,link,Dialogue.thread_messages(state,id),status,offer_party,Dialogue.minute(ui.career))
			field.set_meta("private_catalogue",revised)
			options.assign(revised.quick)
			for i in buttons.size():
				var b:=buttons[i]
				b.visible=i<options.size()
				if not b.visible: continue
				b.text=str(options[i].title)
				b.tooltip_text="В черновик: "+str(options[i].text)
		field.set_meta("refresh_private_topics",refresh)
	return field

# Only literal matches in this conversation are offered. They are shortcuts
# to the same search field, not a reconstruction of games or private events.
static func highlights(ui, parent: Control, chat: Control, state: Dictionary, id: String, link: bool) -> void:
	var field:=chat.find_child("LinkPrivateHistorySearch" if link else "SocialHistorySearch",true,false) as LineEdit
	if not is_instance_valid(field): return
	var words: Dictionary={}
	for row in Dialogue.thread_messages(state,id):
		if row.get("id","")!=id: continue
		var text:=_message(row,ui.ui_language).to_lower()
		for needle in ["Mirage","Inferno","Ancient","Nuke","Anubis","Dust2","Vertigo","FACEIT","повтор","пати","матч","игр","размин","вместе","профил","трениров"]:
			if text.contains(needle.to_lower()): words[needle]=int(words.get(needle,0))+1
	if words.is_empty(): return
	Sections.divider(parent)
	Desk.line(parent,"В ПЕРЕПИСКЕ",14,_muted(link))
	var names:={"игр":"Игры","профил":"Профиль","размин":"Разминка","трениров":"Тренировки"}
	for needle in words.keys().slice(0,4):
		var b:=action(parent,"%s  ·  %d"%[str(names.get(needle,needle.capitalize() if needle!="FACEIT" else needle)),words[needle]],link,false,"LFG")
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y=40
		b.tooltip_text="Найти сообщения: "+needle
		b.pressed.connect(func():
			if not is_instance_valid(field): return
			field.text=needle
			field.text_changed.emit(needle)
			field.grab_focus()
			field.caret_column=field.text.length())
