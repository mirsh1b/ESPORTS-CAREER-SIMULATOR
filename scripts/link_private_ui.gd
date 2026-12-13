extends RefCounted

const Desk = preload("res://scripts/link_workspace_ui.gd")
const Inbox = preload("res://scripts/link_private_inbox.gd")
const Sections = preload("res://scripts/link_sections.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Visuals = preload("res://scripts/link_visuals.gd")
const Connections = preload("res://scripts/link_faceit_connections.gd")
const Disclosure = preload("res://scripts/identity_disclosure_memory.gd")
const PURPLE := Color("#a890ff")
const CYAN := Color("#56dce2")
const MUTED := Color("#a3aec5")
const INK := Color("#e9edf7")
const GREEN := Color("#7ed9a2")
const GOLD := Color("#e8bf79")
const RED := Color("#ee718b")

static func _loc(_ui,ru: String,_en: String) -> String:
	return ru

static func _button(ui,parent: Control,title: String,action: Callable,active: bool=false,tint: Color=PURPLE) -> Button:
	return Sections.button(ui,parent,title,action,tint,active)

static func _busy(ui) -> bool:
	return ui.match_busy or ui.activity_busy or ui.planner_running or ui.room_open

static func _status(ui,id: String) -> String:
	return ui._t(Inbox.presence(ui.career,id))

static func _refresh(ui) -> void:
	if is_instance_valid(ui) and ui.active_page=="SOCIAL" and not ui.faceit_workspace and ui.social_tab=="LINK_DM":
		ui._show_page("SOCIAL")

static func _select(ui,id: String) -> void:
	if _busy(ui): return
	ui.link_dm_peer=id
	_refresh.call_deferred(ui)

static func _save(ui) -> void:
	if is_instance_valid(ui): ui._save_link_private()

static func _send(ui,id: String,input: LineEdit) -> void:
	if not is_instance_valid(input) or _busy(ui) or ui.link_dm_peer!=id or ui.active_page!="SOCIAL" or ui.faceit_workspace or ui.social_tab!="LINK_DM": return
	if not input.editable: return
	if Inbox.send(ui.career,id,input.text):
		input.editable=false
		var drafts: Dictionary=ui.get_meta("link_dm_drafts",{})
		drafts.erase(id)
		ui.set_meta("link_dm_drafts",drafts)
		_save.call_deferred(ui)

# Present only explicit current recipient grants, never private inventory
# counts or past evidence as an active connection. The profile rechecks access.
static func _shared_accounts(ui,parent: Control,id: String) -> void:
	var person := Inbox.person(ui.career,id)
	if person.is_empty(): return
	var rows: Array=[]
	var uid := Connections.primary_uid(person)
	if Disclosure.current_grant(ui.career,"you",id,id,uid):
		rows.append({"name":str(person.get("faceit_name",person.get("name","FACEIT"))),"elo":int(person.get("elo",650))})
	for alt in Connections.visible_npc_alts(ui.career,id,"you"):
		if Disclosure.current_grant(ui.career,"you",id,str(alt["slot"]),str(alt["uid"])):
			rows.append(alt)
	if rows.is_empty(): return
	var card := Sections.panel(parent,Color("#211d32"))
	card.name="LinkPrivateAccountAccess"
	Sections.chip(card,"ЛИЧНОЕ РАСКРЫТИЕ",PURPLE)
	for row in rows:
		var details := HBoxContainer.new()
		card.add_child(details)
		details.add_child(load("res://scripts/faceit_level_badge.gd").make(int(row["elo"]),ui.ui_language=="ru",24.0))
		var title := Sections.label(details,str(row["name"])+"  ·  %d ELO"%int(row["elo"]),14,INK)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Sections.label(card,"Доступ может быть отозван. Другие аккаунты не раскрываются автоматически.",12,MUTED)
	var open := _button(ui,card,"Посмотреть в профиле LINK",func():
		if _busy(ui) or ui.link_dm_peer!=id: return
		ui._open_link_identity(id))
	open.disabled=open.disabled or _busy(ui)

static func _online(status: String) -> bool:
	return status in ["ONLINE","IN MATCH"]

static func _contact_status(ui, s: Dictionary, id: String, status: String, unread: int) -> Array:
	var prefix: String="Заблокирован" if id in s["blocked"] else ("Без звука" if id in s["muted"] else "")
	var caption:=str(ui._t(status))
	if not prefix.is_empty(): caption=prefix+"  ·  "+caption
	if unread>0: caption="Новых: %d  ·  "%unread+caption
	var tone:=RED if id in s["blocked"] else (GOLD if id in s["muted"] else (Desk.ACCENT if unread>0 else (Desk.MINT if _online(status) else MUTED)))
	return [caption,tone]

static func _contacts(ui, workspace: Control, s: Dictionary) -> Dictionary:
	var sidebar:=Desk.card(workspace,0.44,Desk.SURFACE,13)
	sidebar.custom_minimum_size.x=316
	var heading:=Desk.h(sidebar)
	Sections.label(heading,"Сообщения",24,Desk.TEXT).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var total:=Desk.line(heading,"",14,Desk.DIM,false)
	var tools:=Desk.h(sidebar,6)
	var query:=str(ui.get_meta("link_dm_query",""))
	var search:=Desk.search(tools,"LinkPrivateSearch","Имя в LINK")
	search.text=query
	search.max_length=32
	var submit:=func(value: String):
		ui.set_meta("link_dm_query",value.strip_edges())
		ui.set_meta("link_dm_filter","All")
		_refresh.call_deferred(ui)
	search.text_submitted.connect(submit)
	var lookup:=_button(ui,tools,"",func(): submit.call(search.text))
	Desk.action(lookup,false,"LFG",46)
	lookup.name="LinkPrivateFind"
	lookup.size_flags_horizontal=Control.SIZE_SHRINK_END
	lookup.tooltip_text="Искать во всей сети LINK  ·  Enter"
	var match_list:=Desk.v(sidebar,8)
	match_list.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var ids:=Inbox.known(ui.career,s)
	if not query.is_empty():
		ids=ids.filter(func(raw): return str(Inbox.author(ui.career,str(raw),true).get("name","")).to_lower().contains(query.to_lower()))
		for a in Inbox.search(ui.career,query):
			if not a["id"] in ids: ids.append(a["id"])
	elif not ui.link_dm_peer.is_empty() and not ui.link_dm_peer in ids and not Inbox.author(ui.career,ui.link_dm_peer,true).is_empty():
		ids.push_front(ui.link_dm_peer)
	var latest:={}
	for raw in ids:
		var thread: Array=s["dm_threads"].get(raw,[])
		latest[raw]=int(thread[0].get("serial",0)) if not thread.is_empty() else 0
	ids.sort_custom(func(a,b): return latest[a]>latest[b] if latest[a]!=latest[b] else str(a)<str(b))
	var scroll:=ScrollContainer.new()
	scroll.name="LinkPrivateContacts"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y=200
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	match_list.add_child(scroll)
	var stack:=Desk.v(scroll,4)
	var details:={}
	var rows:={}
	var selected_preview: Label
	var last_preview:=""
	for raw in ids:
		var id:=str(raw)
		var a:=Inbox.author(ui.career,id,true)
		if a.is_empty(): continue
		var status:=Inbox.presence(ui.career,id)
		var detail:=_contact_status(ui,s,id,status,Inbox.Dialogue.unread(s,id))
		var thread: Array=s["dm_threads"].get(id,[])
		var preview: String="Начать переписку"
		if not thread.is_empty():
			preview=("Ты: " if thread[0].get("source","")=="PLAYER" else "")+Inbox.Dialogue.message_text(thread[0],str(ui.ui_language)).replace("\n"," ")
		if id==ui.link_dm_peer: last_preview=preview
		var draft:=str(ui.get_meta("link_dm_drafts",{}).get(id,"")).strip_edges()
		if not draft.is_empty(): preview="Черновик: "+draft
		var contact:=Visuals.contact_card(stack,Art.avatar(id),str(a["name"]),preview,detail[0],detail[1],id==ui.link_dm_peer,true)
		contact.name="LinkPrivateContact_"+id
		contact.tooltip_text=str(a["name"])+"  ·  "+ui._t(status)
		contact.pressed.connect(_select.bind(ui,id))
		details[id]=contact.find_child("ContactStatus",true,false)
		if id==ui.link_dm_peer:
			selected_preview=contact.find_child("ContactPreview",true,false) as Label
			if not draft.is_empty(): selected_preview.add_theme_color_override("font_color",Desk.ACCENT)
		rows[id]={"control":contact,"online":_online(status),"nick":str(a["name"]).to_lower()}
	var hint:=Sections.label(stack,"",15,Desk.DIM)
	var scope:=str(ui.get_meta("link_dm_filter","All"))
	var filter_rows:=func():
		var count:=0
		var mode:=str(ui.get_meta("link_dm_filter","All"))
		var needle:=search.text.strip_edges().to_lower()
		for id in rows:
			var item: Dictionary=rows[id]
			var visible:=needle.is_empty() or str(item["nick"]).contains(needle)
			match mode:
				"Saved": visible=visible and id in s["contacts"]
				"Unread": visible=visible and Inbox.Dialogue.unread(s,id)>0
				"Online": visible=visible and bool(item["online"])
			item["control"].visible=visible
			if visible: count+=1
		total.text=("Найдено: " if not needle.is_empty() else "Всего: ")+str(count)
		hint.visible=count==0
		if not needle.is_empty():
			hint.text="Для поиска во всей сети введи минимум два символа и нажми Enter." if needle.length()<2 or needle!=query.to_lower() else "Совпадений нет. Проверь имя или выбери «Все»."
		else:
			hint.text={"All":"Пока нет диалогов. Введи имя в LINK и нажми Enter.","Online":"Среди собеседников сейчас никого нет в сети.","Unread":"Новых сообщений нет.","Saved":"Открой диалог и нажми «В контакты»."}.get(mode,"")
	var tabs:=Desk.tabs(sidebar,"LinkPrivate",[["All","Все"],["Unread","Новые"],["Saved","Контакты"],["Online","В сети"]],scope,func(key: String):
		ui.set_meta("link_dm_filter",key)
		filter_rows.call()
		scroll.scroll_vertical=0,true)
	sidebar.move_child(tabs,2)
	search.text_changed.connect(func(value: String):
		if value.is_empty() and not query.is_empty(): submit.call("")
		else: filter_rows.call())
	filter_rows.call()
	Sections.label(sidebar,"Enter ищет по всей сети LINK. Дружба в FACEIT ведётся отдельно.",14,Desk.DIM)
	return {"details":details,"search":search,"update":filter_rows,"recent":ids,"preview":selected_preview,"latest":last_preview}

static func _welcome(ui, chat: Control, sidebar: Dictionary, s: Dictionary) -> void:
	var intro:=Desk.h(chat,16)
	Desk.glyph(intro,"MESSAGES",42)
	var words:=Desk.v(intro)
	Sections.label(words,"Личные сообщения",26,Desk.TEXT)
	Sections.label(words,"Напиши знакомому или найди игрока по имени в LINK.",16,Desk.DIM)
	var lookup:=_button(ui,intro,"Найти игрока",Callable(sidebar["search"],"grab_focus"))
	Desk.action(lookup,true,"LFG",172)
	lookup.size_flags_horizontal=Control.SIZE_SHRINK_END
	lookup.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	Sections.divider(chat)
	var recent: Array=sidebar["recent"]
	if not recent.is_empty():
		Sections.label(chat,"Быстрый доступ" if str(ui.get_meta("link_dm_query","")).is_empty() else "В результатах поиска",18)
		var grid:=GridContainer.new()
		grid.columns=3 if ui.page_scroll.size.x>=1420.0 else 1
		grid.add_theme_constant_override("h_separation",10)
		grid.add_theme_constant_override("v_separation",10)
		chat.add_child(grid)
		for id in recent.slice(0,3):
			var a:=Inbox.author(ui.career,id,true)
			var card:=Desk.card(grid,1.0,Desk.LIFT)
			var row:=Desk.h(card)
			row.add_child(Visuals.avatar(Art.avatar(id),48))
			var text:=Desk.v(row,2)
			Desk.line(text,str(a["name"]),18,Desk.TEXT)
			var unread:=Inbox.Dialogue.unread(s,id)
			Desk.line(text,"Новых: %d"%unread if unread>0 else _status(ui,id),14,Desk.ACCENT if unread else Desk.DIM)
			var actions:=Desk.h(card)
			Desk.action(_button(ui,actions,"Открыть",_select.bind(ui,id)),false,"MESSAGES")
			Desk.action(_button(ui,actions,"Профиль",Callable(ui,"_open_link_identity").bind(id)),false,"LINK_PROFILE")
	else:
		var actions:=Desk.h(chat)
		Desk.action(_button(ui,actions,"Мой профиль",Callable(ui,"_set_social_tab").bind("LINK_PROFILE")),false,"LINK_PROFILE")
		Desk.action(_button(ui,actions,"Группы",Callable(ui,"_set_social_tab").bind("GROUPS")),false,"GROUPS")
		Desk.action(_button(ui,actions,"Справочник общения",Callable(ui,"_set_social_tab").bind("LINK_GUIDE")),false,"GUIDE")

static func build(ui,parent: Control) -> void:
	var s:=Inbox.state(ui.career)
	if s.is_empty():
		var intro:=Desk.card(parent,1.0,Desk.WELL,26)
		Sections._profile_cover(intro,Sections._identity_banner(0,1,1))
		var hero:=Desk.h(intro,18)
		Desk.glyph(hero,"MESSAGES",58)
		var headline:=Desk.v(hero)
		Desk.line(headline,"ЛИЧНЫЕ СООБЩЕНИЯ",15,Desk.ACCENT)
		Sections.label(headline,"Общайся в LINK",30,Desk.TEXT,true)
		Sections.label(headline,"Войди или создай профиль, чтобы начать диалог.",18,Desk.DIM)
		var login:=_button(ui,hero,"Открыть профиль LINK",Callable(ui,"_set_social_tab").bind("LINK_PROFILE"))
		Desk.action(login,true,"LINK_PROFILE",252)
		login.name="LinkPrivateSignIn"
		login.size_flags_horizontal=Control.SIZE_SHRINK_END
		login.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var grid:=GridContainer.new()
		grid.columns=3 if ui.page_scroll.size.x>=1420.0 else 1
		grid.add_theme_constant_override("h_separation",10)
		grid.add_theme_constant_override("v_separation",10)
		parent.add_child(grid)
		for tile in [["COMMUNITY","Сообщества","Найди своё сообщество в LINK Classic. У каждого есть общий чат, правила и поиск пати.","COMMUNITY"],["GROUPS","Чаты групп","Собирай знакомых в одной переписке и договаривайся о встречах.","GROUPS"],["GUIDE","Справочник общения","Подбери тему разговора или найди подходящий вопрос для будущих напарников.","LINK_GUIDE"]]:
			var box:=Desk.card(grid,1.0,Desk.SURFACE,20)
			Desk.glyph(box,tile[0],32)
			Sections.label(box,tile[1],20,Desk.TEXT,true)
			Sections.label(box,tile[2],16,Desk.DIM).size_flags_vertical=Control.SIZE_EXPAND_FILL
			var open:=_button(ui,box,"Перейти",Callable(ui,"_set_social_tab").bind(tile[3]))
			Desk.action(open,false,"ARROW")
		Sections.label(parent,"Контакты LINK не зависят от игрового аккаунта. Друзья и заявки FACEIT доступны отдельно.",16,Desk.DIM)
		return
	var workspace: BoxContainer=HBoxContainer.new() if ui.page_scroll.size.x>=1050.0 else VBoxContainer.new()
	workspace.name="LinkPrivateWorkspace"
	workspace.size_flags_vertical=Control.SIZE_EXPAND_FILL
	workspace.add_theme_constant_override("separation",10)
	parent.add_child(workspace)
	var sidebar:=_contacts(ui,workspace,s)
	var contact_details: Dictionary=sidebar["details"]
	var chat:=Desk.card(workspace,1.0,Desk.WELL)
	var id: String=ui.link_dm_peer
	var peer:=Inbox.author(ui.career,id,true)
	if peer.is_empty():
		_welcome(ui,chat,sidebar,s)
		return
	var title:=Desk.h(chat,13)
	var status:=Inbox.presence(ui.career,id)
	var status_color:=Desk.MINT if _online(status) else Desk.DIM
	title.add_child(Visuals.avatar(Art.avatar(id),54,status_color))
	var info:=Desk.v(title,1)
	var nick:=Desk.line(info,str(peer["name"]),24,Desk.TEXT)
	nick.add_theme_font_override("font",Sections.heading_font(nick.get_theme_default_font()))
	nick.tooltip_text=nick.text
	Desk.line(info,str(ui._t(status)),15,status_color)
	var profile:=_button(ui,title,"Профиль",Callable(ui,"_open_link_identity").bind(id))
	Desk.action(profile,false,"LINK_PROFILE",152)
	profile.name="LinkPrivateProfile"
	profile.size_flags_horizontal=Control.SIZE_SHRINK_END
	profile.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	profile.disabled=profile.disabled or _busy(ui)
	var wide: bool=ui.page_scroll.size.x>=1540.0
	var contact_target: Control=Desk.card(workspace,0.36) if wide else chat
	if wide:
		Sections.label(contact_target,"О диалоге",22)
		Sections.label(contact_target,"Данные прочтения из сохранённой переписки",14,Desk.DIM)
	var exchange := Inbox.contact_history(ui.career,"you",id)
	var sent_read := int(exchange["sent_read"])
	var received_read := int(exchange["received_read"])
	var reciprocal: bool=exchange["reciprocal"]
	var summary: Container=VBoxContainer.new() if wide else HFlowContainer.new()
	summary.name="LinkPrivateContactHistory"
	summary.add_theme_constant_override("h_separation",8)
	summary.add_theme_constant_override("v_separation",4)
	contact_target.add_child(summary)
	Sections.chip(summary,"Взаимное знакомство",CYAN)
	var reciprocal_chip := summary.get_child(summary.get_child_count()-1) as Control
	reciprocal_chip.visible=reciprocal
	Sections.chip(summary,"Пока нет взаимных ответов",MUTED)
	var pending_chip := summary.get_child(summary.get_child_count()-1) as Control
	pending_chip.visible=not reciprocal
	var counts := Sections.label(summary,"Прочитано: %d от тебя  ·  %d тебе"%[sent_read,received_read],15,INK)
	counts.tooltip_text="Только подтверждённые сообщения в сохранённой истории, не статистика за всю карьеру."
	var last_message := int(exchange["last_message_minute"])
	var last_read_label:=Sections.label(summary,"Последнее сообщение  ·  "+Desk.sent_at(last_message),15,Desk.DIM)
	last_read_label.visible=last_message>=0
	var remembered := Inbox.DisclosureMemory.history(ui.career,"you",id)
	if not remembered.is_empty():
		Sections.chip(summary,"ЛИЧНЫЕ РАСКРЫТИЯ: %d"%remembered.size(),PURPLE)
	if wide: Sections.divider(contact_target)
	var tools: Container=VBoxContainer.new() if wide else HFlowContainer.new()
	tools.add_theme_constant_override("separation",7)
	contact_target.add_child(tools)
	var saved: bool=id in s["contacts"]
	var contact := _button(ui,tools,"Убрать из контактов" if saved else "В контакты",func():
		if not _busy(ui) and Inbox.set_contact(ui.career,id,not saved): _save.call_deferred(ui),saved)
	Desk.action(contact,false,"BOOKMARK")
	contact.alignment=HORIZONTAL_ALIGNMENT_LEFT
	contact.clip_text=wide
	contact.disabled=contact.disabled or _busy(ui) or (not saved and (id in s["blocked"] or Inbox.author(ui.career,id).is_empty()))
	for key in ["muted","blocked"]:
		var enabled: bool=id in s[key]
		var caption := "Включить звук" if enabled else "Без звука"
		if key=="blocked": caption="Разблокировать" if enabled else "Заблокировать"
		var restriction := _button(ui,tools,caption,func():
			if not _busy(ui) and Inbox.restrict(ui.career,id,key,not enabled): _save.call_deferred(ui),false,MUTED)
		restriction.disabled=restriction.disabled or _busy(ui)
		Desk.action(restriction,false,"FILTERS" if key=="blocked" else "MESSAGES")
		restriction.alignment=HORIZONTAL_ALIGNMENT_LEFT
		restriction.clip_text=wide
		restriction.tooltip_text="Без звука личный обмен сообщениями приостанавливается." if key=="muted" else caption
	if wide: Sections.divider(contact_target)
	_shared_accounts(ui,contact_target,id)
	Sections.divider(chat)
	var scroll := ScrollContainer.new()
	scroll.name="LinkPrivateHistory"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y=240
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	chat.add_child(scroll)
	var messages := VBoxContainer.new()
	messages.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	messages.add_theme_constant_override("separation",12)
	scroll.add_child(messages)
	var message_lines: Array[Control]=[]
	var history := Inbox.Dialogue.thread_messages(s,id)
	history.reverse()
	var read_summary:=Sections.label(contact_target,"",14,Desk.ACCENT)
	var update_count:=func():
		var unread:=Inbox.Dialogue.unread(s,id)
		read_summary.text="Новых: %d"%unread
		read_summary.visible=unread>0
		var total:=Inbox.Dialogue.total_unread(s)
		var nav:=ui.page_container.find_child("LinkPrivateNav",true,false) as Button
		if nav!=null: nav.text="Сообщения"+("  ·  %d"%total if total>0 else "")
		var updated:=Inbox.contact_history(ui.career,"you",id)
		counts.text="Прочитано: %d от тебя  ·  %d тебе"%[int(updated["sent_read"]),int(updated["received_read"])]
		var mutual := bool(updated["reciprocal"])
		reciprocal_chip.visible=mutual
		pending_chip.visible=not mutual
		var last := int(updated["last_message_minute"])
		last_read_label.visible=last>=0
		last_read_label.text="Последнее сообщение  ·  "+Desk.sent_at(last)
		# A read receipt changes only this contact. Do not query the entire
		# roster's presence again for every visible-message batch.
		var contact_label: Label=contact_details.get(id)
		if is_instance_valid(contact_label):
			var detail:=_contact_status(ui,s,id,status,unread)
			contact_label.text=detail[0]
			contact_label.add_theme_color_override("font_color",detail[1])
		if str(ui.get_meta("link_dm_filter","All"))=="Unread": sidebar["update"].call()
	update_count.call()
	var observer=load("res://scripts/chat_read_visibility.gd").attach(ui,messages,func(serials: Array) -> Dictionary:
		if ui.link_dm_peer!=id or ui.social_tab!="LINK_DM" or ui.faceit_workspace or not is_same(s,Inbox.existing_state(ui.career)): return {}
		var changed:=Inbox.mark_visible(ui.career,id,serials)
		update_count.call()
		return {"changed":changed,"confirmed":load("res://scripts/chat_read_visibility.gd").confirmed(Inbox.Dialogue.thread_messages(s,id),serials,"serial",func(row): return Inbox.Dialogue.owner_read(s,id,row))})
	if history.is_empty(): Sections.label(messages,"Это начало личной переписки.",14,MUTED)
	for row in history:
		var mine: bool=row.get("source","")=="PLAYER"
		var line := HBoxContainer.new()
		line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.alignment=BoxContainer.ALIGNMENT_END if mine else BoxContainer.ALIGNMENT_BEGIN
		line.add_theme_constant_override("separation",0)
		messages.add_child(line)
		message_lines.append(line)
		if mine:
			var leading_space := Control.new()
			leading_space.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			line.add_child(leading_space)
		var bubble := PanelContainer.new()
		bubble.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		bubble.custom_minimum_size.x=clampf(ui.page_scroll.size.x*0.267,240.0,520.0)
		var bubble_style:=Sections.style(Color("#392d52") if mine else Color("#262433"),Color("#655287") if mine else Color("#423d4d"))
		for edge in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
			bubble_style.set_content_margin(edge,0)
		bubble_style.set_corner_radius_all(11)
		bubble_style.border_width_right=3 if mine else 1
		bubble_style.border_width_left=1 if mine else 3
		bubble_style.shadow_color=Color(0,0,0,0.16)
		bubble_style.shadow_size=1
		bubble_style.shadow_offset=Vector2(0,2)
		bubble.add_theme_stylebox_override("panel",bubble_style)
		line.add_child(bubble)
		var bubble_margin := MarginContainer.new()
		for edge in ["left","right","top","bottom"]:
			bubble_margin.add_theme_constant_override("margin_"+edge,14 if edge in ["left","right"] else 10)
		bubble.add_child(bubble_margin)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",5)
		bubble_margin.add_child(column)
		var stamp_text:=str(row.get("author_name","Ты" if mine else peer["name"]))
		var sent_at:=Desk.sent_at(row.get("minute"))
		if not sent_at.is_empty(): stamp_text+="  ·  "+sent_at
		if mine: stamp_text+="  ·  "+str(load("res://scripts/chat_read_visibility.gd").delivery(ui.ui_language=="ru",row.get("delivery","")=="READ",row.get("read_minute")))
		var stamp_label := Desk.line(column,stamp_text,14,Desk.ACCENT if mine else Desk.MINT)
		stamp_label.tooltip_text=stamp_text
		stamp_label.mouse_filter=Control.MOUSE_FILTER_PASS
		stamp_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if not mine and not Inbox.Dialogue.owner_read(s,id,row): observer.watch(bubble,int(row.get("serial",0)),column)
		var message_label := Sections.label(column,Inbox.Dialogue.message_text(row,str(ui.ui_language)),17,INK)
		message_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		message_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if mine and row.get("link_request_result") in ["SHARED","ALREADY_VISIBLE","NO_NEW_ACCESS"]:
			var shared: bool=row["link_request_result"] in ["SHARED","ALREADY_VISIBLE"]
			var result_text := "ДОСТУП ПРЕДОСТАВЛЕН" if row["link_request_result"]=="SHARED" else ("УЖЕ ДОСТУПЕН" if shared else "НОВЫЙ ДОСТУП НЕ ПРЕДОСТАВЛЕН")
			Sections.chip(column,result_text,CYAN if shared else MUTED)
			if shared: Sections.label(column,"На момент ответа. Текущий доступ — в профиле LINK.",11,MUTED)
		if not mine:
			var trailing_space := Control.new()
			trailing_space.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			line.add_child(trailing_space)
	observer.navigation(chat,scroll)
	var finder:=Desk.search(observer.jump_button.get_parent(),"LinkPrivateHistorySearch","В этой переписке")
	var missing:=Sections.label(messages,"В переписке нет совпадений.",16,Desk.DIM)
	missing.visible=false
	finder.text_changed.connect(func(value: String):
		var query:=value.strip_edges().to_lower()
		var hits:=0
		for n in history.size():
			var message:=Inbox.Dialogue.message_text(history[n],str(ui.ui_language))
			message_lines[n].visible=query.is_empty() or message.to_lower().contains(query)
			if message_lines[n].visible: hits+=1
		missing.visible=hits==0 and not query.is_empty() and not history.is_empty())
	Desk.chat_tools(observer,finder)
	Sections.remember_chat_scroll(ui,scroll,"private:"+id)
	var compose := HBoxContainer.new()
	chat.add_child(compose)
	var input := LineEdit.new()
	input.name="LinkPrivateInput"
	input.placeholder_text="Напиши сообщение…"
	input.max_length=300
	input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var drafts: Dictionary=ui.get_meta("link_dm_drafts",{})
	input.text=str(drafts.get(id,""))
	input.editable=not _busy(ui) and Inbox.can_message(ui.career,id)
	Sections.input_style(input)
	input.add_theme_font_size_override("font_size",17)
	input.add_theme_stylebox_override("normal",Desk.box(Desk.BG,Desk.LINE))
	input.add_theme_stylebox_override("focus",Desk.box(Desk.BG,Desk.ACCENT))
	compose.add_child(input)
	var topics := _button(ui,compose,"Темы общения",func():
		if not is_instance_valid(input) or not input.editable or _busy(ui) or not Inbox.can_message(ui.career,id): return
		var current: Dictionary=Inbox.author(ui.career,id,true)
		if current.is_empty(): return
		var local: Dictionary=Inbox.state(ui.career)
		var status_text: String=Inbox.presence(ui.career,id)
		var relation: Dictionary=Inbox.Dialogue.bond(local,id)
		load("res://scripts/social_dialogue_menu.gd").open(ui,id,input,current,ui._t(status_text),ui._t(Inbox.Dialogue.relationship(local,id)),int(relation["trust"]),Inbox.Dialogue.suggestions(ui.career,local,id,status_text,0.0),true),true)
	Desk.action(topics,false,"MESSAGES",186)
	topics.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	topics.name="LinkDialogueTopics"
	topics.disabled=not input.editable
	compose.move_child(topics,0)
	var send := _button(ui,compose,"Отправить",func(): _send(ui,id,input),true)
	Desk.action(send,true,"SEND",160)
	send.name="LinkPrivateSend"
	send.size_flags_horizontal=Control.SIZE_SHRINK_END
	send.disabled=not input.editable or input.text.strip_edges().is_empty()
	# Draft-only shortcut: no request is sent or relationship modified until
	# the player actually presses Send.
	var request := _button(ui,contact_target,"Попросить профиль FACEIT",func():
		if not is_instance_valid(input) or not input.editable or _busy(ui) or ui.link_dm_peer!=id or not input.text.strip_edges().is_empty(): return
		input.text="Скинь свой фейсит"
		input.text_changed.emit(input.text)
		input.grab_focus()
		input.caret_column=input.text.length(),false,MUTED)
	Desk.action(request,false,"")
	request.tooltip_text="Подставить просьбу в поле ввода. Ничего не отправится автоматически."
	request.disabled=not input.editable or not input.text.strip_edges().is_empty()
	if wide:
		Sections.label(contact_target,"Сначала появится черновик. Отправка только вручную.",14,Desk.DIM)
	input.text_changed.connect(func(value: String):
		if value.is_empty(): drafts.erase(id)
		else: drafts[id]=value
		ui.set_meta("link_dm_drafts",drafts)
		var preview: Label=sidebar["preview"]
		if is_instance_valid(preview):
			var typed:=value.strip_edges()
			preview.text=sidebar["latest"] if typed.is_empty() else "Черновик: "+typed
			preview.add_theme_color_override("font_color",Desk.DIM if typed.is_empty() else Desk.ACCENT)
		send.disabled=not input.editable or value.strip_edges().is_empty()
		request.disabled=not input.editable or not value.strip_edges().is_empty())
	input.text_submitted.connect(func(_value: String): _send(ui,id,input))
	if not input.editable: Sections.label(chat,"Сообщения недоступны: проверь блокировку, состояние собеседника или текущую активность.",12,MUTED)
