extends RefCounted

const Private = preload("res://scripts/private_thread_ui.gd")
const Desk = preload("res://scripts/link_workspace_ui.gd")
const Inbox = preload("res://scripts/link_private_inbox.gd")
const Sections = preload("res://scripts/link_sections.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Visuals = preload("res://scripts/link_visuals.gd")
const Connections = preload("res://scripts/link_faceit_connections.gd")
const Disclosure = preload("res://scripts/identity_disclosure_memory.gd")
const PURPLE := Color("#b4a1f2")
const CYAN := Color("#56dce2")
const MUTED := Color("#90a0b7")
const INK := Color("#e7edf7")
const GREEN := Color("#7ed9a2")
const GOLD := Color("#e8bf79")
const RED := Color("#ee718b")

static func _loc(_ui,ru: String,_en: String) -> String:
	return ru

static func _button(ui,parent: Control,title: String,action: Callable,active: bool=false,tint: Color=PURPLE) -> Button:
	return Sections.button(ui,parent,title,action,tint,active)

static func _busy(ui) -> bool:
	return ui.match_busy or ui.activity_busy or ui.planner_running or ui.room_open or ui.dm_waiting or ui.role_selecting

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
		rows.append({"name":str(person.get("faceit_name",person.get("name","FACEIT"))),"elo":person.get("elo")})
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
		var value: Variant=row.get("elo")
		var has_rating: bool=(value is int or value is float) and is_finite(float(value)) and float(value)>=100 and float(value)==floorf(float(value))
		if has_rating:
			details.add_child(load("res://scripts/faceit_level_badge.gd").make(int(value),ui.ui_language=="ru",24.0))
		var title := Sections.label(details,str(row["name"])+("  ·  %d ELO"%int(value) if has_rating else ""),14,INK)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Sections.label(card,"Доступ может быть отозван. Другие аккаунты не раскрываются автоматически.",12,MUTED)
	var open := _button(ui,card,"Посмотреть в профиле LINK",func():
		if _busy(ui) or ui.link_dm_peer!=id: return
		ui._open_link_identity(id))
	open.disabled=open.disabled or _busy(ui)

static func _online(status: String) -> bool:
	return status in ["ONLINE","IN MATCH"]

static func _contact_status(ui, s: Dictionary, id: String, status: String, unread: int) -> Array:
	if id in s["blocked"]: return ["Заблокирован", RED]
	if id in s["muted"]: return ["Без звука", GOLD]
	var caption:=str(ui._t(status))
	if unread>0: caption="Новых: %d  ·  "%unread+caption
	var tone:=Desk.ACCENT if unread>0 else (Desk.MINT if _online(status) else MUTED)
	return [caption,tone]

const SURFACE := Color("#161e2c")
const LIGHT := Color("#b2c2d9")
const HEADING = preload("res://scripts/ui_cover_panel.gd").HEADING

static func _contact_row(parent: Control,avatar: Texture2D,nickname: String,preview: String,stamp: String,unread: int,selected: bool) -> Button:
	var button:=Button.new()
	button.custom_minimum_size.y=120
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	Visuals.contact_style(button,selected)
	button.add_theme_stylebox_override("normal",Desk.box(Color("#322b4b") if selected else Color.TRANSPARENT,Color.TRANSPARENT,0,0,12))
	parent.add_child(button)
	var margin:=MarginContainer.new()
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,13)
	var row:=Desk.h(margin,17)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(Visuals.avatar(avatar,64,Color.TRANSPARENT,true))
	var words:=Desk.v(row,4)
	words.mouse_filter=Control.MOUSE_FILTER_IGNORE
	words.alignment=BoxContainer.ALIGNMENT_CENTER
	var heading:=Desk.h(words,8)
	heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var nick:=Desk.line(heading,nickname,23,INK)
	nick.name="ContactNickname"
	nick.add_theme_font_override("font",Desk.BOLD)
	Desk.line(heading,stamp,19,LIGHT,false).size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var details:=Desk.h(words,6)
	details.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var excerpt:=Desk.line(details,preview,19,LIGHT)
	excerpt.name="ContactPreview"
	excerpt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	excerpt.max_lines_visible=2
	excerpt.custom_minimum_size.y=68
	excerpt.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var counter:=Desk.line(details,str(unread),18,PURPLE,false)
	counter.name="ContactStatus"
	counter.visible=unread>0
	counter.add_theme_font_override("font",Desk.BOLD)
	counter.add_theme_stylebox_override("normal",Desk.box(Color("#b4a1f226"),Color.TRANSPARENT,12,6,9))
	counter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return button

static func _contacts(ui, workspace: Control, s: Dictionary) -> Dictionary:
	var sidebar:=Desk.card(workspace,1.0,SURFACE,22)
	sidebar.add_theme_constant_override("separation",19)
	var total:=ui.page_container.find_child("LinkRelayPageTitle",true,false) as Label
	var tools:=Desk.h(sidebar,6)
	var query:=str(ui.get_meta("link_dm_query",""))
	var search:=Desk.search(tools,"LinkPrivateSearch","Найти игрока")
	search.text=query
	search.max_length=32
	search.custom_minimum_size.y=59
	search.add_theme_font_size_override("font_size",20)
	search.add_theme_font_override("font",Desk.BOLD)
	search.add_theme_stylebox_override("normal",Desk.box(Color("#1d2534"),Desk.LINE,16,10,9))
	var submit:=func(value: String):
		ui.set_meta("link_dm_query",value.strip_edges())
		ui.set_meta("link_dm_filter","All")
		_refresh.call_deferred(ui)
	search.text_submitted.connect(submit)
	var lookup:=_button(ui,tools,"",func(): submit.call(search.text))
	Desk.action(lookup,false,"LFG",52)
	lookup.custom_minimum_size.y=59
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
		var thread: Array=s["dm_threads"].get(raw,[]) if s["dm_threads"].get(raw) is Array else []
		latest[raw]=int(thread[0].get("serial",0)) if not thread.is_empty() and thread[0] is Dictionary and thread[0].get("id")==raw else 0
	ids.sort_custom(func(a,b): return latest[a]>latest[b] if latest[a]!=latest[b] else str(a)<str(b))
	if ids.has(ui.link_dm_peer):
		ids.erase(ui.link_dm_peer)
		ids.push_front(ui.link_dm_peer)
	var scroll:=ScrollContainer.new()
	scroll.name="LinkPrivateContacts"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y=66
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
		var restricted: bool=id in s["blocked"] or id in s["muted"]
		var status: String="" if restricted else Inbox.presence(ui.career,id)
		var detail:=_contact_status(ui,s,id,status,Inbox.Dialogue.unread(s,id))
		var thread: Array=s["dm_threads"].get(id,[]) if s["dm_threads"].get(id) is Array else []
		var preview: String="Переписка приостановлена" if restricted else "Начать переписку"
		if not restricted and Inbox.ScoutStaff.is_scout(id): preview=Inbox.ScoutStaff.title(ui.career,Inbox.ScoutStaff.person(id))
		if not restricted and not thread.is_empty() and thread[0] is Dictionary and thread[0].get("id")==id:
			preview=("Ты: " if thread[0].get("source","")=="PLAYER" else "")+Inbox.Dialogue.message_text(thread[0],str(ui.ui_language)).replace("\n"," ")
		if id==ui.link_dm_peer: last_preview=preview
		var draft:=str(ui.get_meta("link_dm_drafts",{}).get(id,"")).strip_edges()
		if not restricted and not draft.is_empty(): preview="Черновик: "+draft
		var stamp:="" if restricted or thread.is_empty() or not thread[0] is Dictionary or thread[0].get("id")!=id else Private.time_of(thread[0].get("minute"))
		var contact:=_contact_row(stack,Art.avatar(id),str(a["name"]),preview,stamp,0 if restricted else Inbox.Dialogue.unread(s,id),id==ui.link_dm_peer)
		contact.name="LinkPrivateContact_"+id
		contact.tooltip_text=str(a["name"])+"  ·  "+str(detail[0])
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
		total.text="Сообщения     "+str(count)
		total.tooltip_text="Показано диалогов: "+str(count)
		hint.visible=count==0
		if not needle.is_empty():
			hint.text="Для поиска во всей сети введи минимум два символа и нажми Enter." if needle.length()<2 or needle!=query.to_lower() else "Совпадений нет. Проверь имя или выбери «Все»."
		else:
			hint.text={"All":"Пока нет диалогов. Введи имя в LINK и нажми Enter.","Online":"Среди собеседников сейчас никого нет в сети.","Unread":"Новых сообщений нет.","Saved":"Открой диалог и нажми «В контакты»."}.get(mode,"")
	# A fixed four-button HBox can grow wider than the Relay rail as fonts
	# scale. Wrap real filters instead of clipping the last one or the chat.
	var tabs:=HFlowContainer.new()
	tabs.name="LinkPrivateTabs"
	tabs.add_theme_constant_override("h_separation",5)
	tabs.add_theme_constant_override("v_separation",3)
	sidebar.add_child(tabs)
	sidebar.move_child(tabs,1)
	var group:=ButtonGroup.new()
	for choice in [["All","Все"],["Saved","Контакты"],["Unread","Новые"],["Online","В сети"]]:
		var filter_key:=str(choice[0])
		var tab:=Desk.action(Button.new())
		tab.name="LinkPrivate"+filter_key
		tab.text=str(choice[1])
		tab.toggle_mode=true
		tab.button_group=group
		tab.button_pressed=filter_key==scope
		tab.custom_minimum_size.y=38
		tab.add_theme_font_size_override("font_size",18)
		tab.add_theme_stylebox_override("normal",Desk.box(Color.TRANSPARENT,Color.TRANSPARENT,6,4,8))
		var active:=Desk.box(Color("#2a2d47"),Color.TRANSPARENT,6,4,8)
		tab.add_theme_color_override("font_pressed_color",PURPLE)
		tab.add_theme_stylebox_override("pressed",active)
		tab.add_theme_stylebox_override("hover_pressed",active)
		tab.pressed.connect(func():
			ui.set_meta("link_dm_filter",filter_key)
			filter_rows.call()
			scroll.scroll_vertical=0)
		tabs.add_child(tab)
	search.text_changed.connect(func(value: String):
		if value.is_empty() and not query.is_empty(): submit.call("")
		else: filter_rows.call())
	filter_rows.call()
	search.tooltip_text="Введите часть ника. Enter ищет по всей сети LINK."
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
		grid.columns=2 if ui.page_scroll.size.x>=1500.0 else 1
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
			var status: String="" if id in s["muted"] or id in s["blocked"] else Inbox.presence(ui.career,id)
			var detail:=_contact_status(ui,s,id,status,unread)
			Desk.line(text,str(detail[0]),14,detail[1])
			var actions:=Desk.h(card)
			Desk.action(_button(ui,actions,"Открыть",_select.bind(ui,id)),false,"MESSAGES")
			if not Inbox.ScoutStaff.is_scout(id) or not Connections._link_restricted(ui.career,"you",id):
				Desk.action(_button(ui,actions,"Профиль",_profile.bind(ui,id)),false,"LINK_PROFILE")
	else:
		var actions:=Desk.h(chat)
		Desk.action(_button(ui,actions,"Мой профиль",Callable(ui,"_set_social_tab").bind("LINK_PROFILE")),false,"LINK_PROFILE")
		Desk.action(_button(ui,actions,"Группы",Callable(ui,"_set_social_tab").bind("GROUPS")),false,"GROUPS")
		Desk.action(_button(ui,actions,"Справочник общения",Callable(ui,"_set_social_tab").bind("LINK_GUIDE")),false,"GUIDE")

static func _profile(ui,id: String) -> void:
	if _busy(ui): return
	if Inbox.ScoutStaff.is_scout(id):
		load("res://scripts/club_scout_profile.gd").open(ui,id)
	else:
		ui._open_link_identity(id)

static func build(ui,parent: Control) -> void:
	var s:=Inbox.state(ui.career)
	if s.is_empty():
		var intro:=Desk.card(parent,1.0,Desk.WELL,26)
		var hero:=Desk.h(intro,14)
		hero.custom_minimum_size.y=76
		Desk.glyph(hero,"MESSAGES",36)
		var headline:=Desk.v(hero)
		headline.alignment=BoxContainer.ALIGNMENT_CENTER
		Desk.line(headline,"ЛИЧНЫЕ СООБЩЕНИЯ",15,Desk.ACCENT)
		Sections.label(headline,"Открой свои диалоги",22,Desk.TEXT,true)
		Sections.label(headline,"Войди или создай профиль, чтобы начать диалог.",15,Desk.DIM)
		var login:=_button(ui,hero,"Открыть профиль LINK",Callable(ui,"_set_social_tab").bind("LINK_PROFILE"))
		Desk.action(login,true,"LINK_PROFILE")
		login.name="LinkPrivateSignIn"
		login.size_flags_horizontal=Control.SIZE_SHRINK_END
		login.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var grid:=GridContainer.new()
		grid.columns=3 if ui.page_scroll.size.x>=1420.0 else 1
		grid.add_theme_constant_override("h_separation",10)
		grid.add_theme_constant_override("v_separation",10)
		parent.add_child(grid)
		var destinations: Array=[
			["LFG","Поиск людей","Найди игрока и открой его профиль.","LINK_PEOPLE"],
			["GROUPS","Чаты групп","Собирай знакомых в одной переписке и договаривайся о встречах.","GROUPS"],
			["COMMUNITY","Сообщества","Найди своё сообщество в LINK Classic. У каждого есть общий чат, правила и поиск пати.","COMMUNITY"],
			["PARTNERS","Штаб команды","Открой раздел своей команды в LINK.","LINK_HQ"],
			["GUIDE","Справочник общения","Подбери тему разговора или найди подходящий вопрос для будущих напарников.","LINK_GUIDE"],
			["AWARDS","Награды","Посмотри награды своей карьеры.","AWARDS"]
		]
		for tile in destinations:
			var box:=Desk.card(grid,1.0,Desk.SURFACE,24)
			var title_row:=Desk.h(box,8)
			Desk.glyph(title_row,tile[0],21)
			Desk.line(title_row,tile[1],17,Desk.TEXT)
			Sections.label(box,tile[2],14,Desk.DIM).size_flags_vertical=Control.SIZE_EXPAND_FILL
			var route:=Callable(ui,"_open_career_page" if tile[3]=="AWARDS" else "_set_social_tab")
			var open:=_button(ui,box,"Перейти",route.bind(tile[3]))
			Desk.action(open,false,"ARROW")
		Sections.label(parent,"Контакты LINK не зависят от игрового аккаунта. Друзья и заявки FACEIT доступны отдельно.",16,Desk.DIM)
		return
	var workspace:=Desk.relay_columns(ui,parent)
	workspace.name="LinkPrivateWorkspace"
	var sidebar:=_contacts(ui,workspace,s)
	var contact_details: Dictionary=sidebar["details"]
	var chat:=Desk.card(workspace,1.0,SURFACE,29)
	var id: String=ui.link_dm_peer
	var peer:=Inbox.author(ui.career,id,true)
	if peer.is_empty():
		_welcome(ui,chat,sidebar,s)
		var empty_aside:=Desk.card(workspace,1.0,Desk.SURFACE,14)
		Desk.line(empty_aside,"О собеседнике",17,Desk.TEXT)
		var empty_note:=Sections.label(empty_aside,"Выбери диалог, чтобы посмотреть профиль и настройки общения.",14,Desk.DIM)
		empty_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		return
	chat.name="LinkPrivateDialogue"
	chat.add_theme_constant_override("separation",17)
	var muted: bool=id in s["muted"]
	var blocked: bool=id in s["blocked"]
	var restricted:=muted or blocked
	var status: String="" if restricted else Inbox.presence(ui.career,id)
	var status_color: Color=Desk.MINT if _online(status) else Desk.DIM
	var title:=Desk.h(chat,18)
	title.add_child(Visuals.avatar(Art.avatar(id),75,Color.TRANSPARENT,true))
	var info:=Desk.v(title,5)
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	var nick:=Desk.line(info,str(peer["name"]),27,INK)
	nick.add_theme_font_override("font",HEADING)
	nick.tooltip_text=nick.text
	var scout:=Inbox.ScoutStaff.person(id)
	var status_text:=("Заблокирован" if blocked else "Без звука") if restricted else str(ui._t(status))
	status_text=status_text.left(1).to_upper()+status_text.substr(1).to_lower()
	if not restricted and not scout.is_empty(): status_text+="  ·  "+str(scout["club"])+"  ·  "+str(scout["job"])
	var subtitle:=Desk.line(info,status_text,19,status_color if _online(status) else LIGHT)
	subtitle.name="LinkPrivatePresence"
	var profile:=_button(ui,title,"Профиль" if scout.is_empty() else "О скауте",_profile.bind(ui,id))
	Desk.action(profile,false,"",182)
	profile.text+="    ↗"
	profile.custom_minimum_size.y=61
	profile.add_theme_font_override("font",Desk.BOLD)
	profile.add_theme_font_size_override("font_size",21)
	profile.name="LinkPrivateProfile"
	profile.size_flags_horizontal=Control.SIZE_SHRINK_END
	profile.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	profile.disabled=profile.disabled or _busy(ui) or (not scout.is_empty() and Connections._link_restricted(ui.career,"you",id))
	var aside:=Desk.card(workspace,1.0,SURFACE,28)
	var pane:=ScrollContainer.new()
	pane.name="LinkPrivateDetailScroll"
	pane.size_flags_vertical=Control.SIZE_EXPAND_FILL
	pane.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	pane.custom_minimum_size.y=72
	aside.add_child(pane)
	pane.follow_focus=true
	var contact_target:=Desk.v(pane,16)
	contact_target.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var portrait:=Visuals.avatar(Art.avatar(id),142,Color.TRANSPARENT,true)
	portrait.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	contact_target.add_child(portrait)
	var aside_name:=Desk.line(contact_target,str(peer["name"]),35,INK)
	aside_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	aside_name.add_theme_font_override("font",HEADING)
	aside_name.tooltip_text=aside_name.text
	var info_text:=Desk.line(contact_target,"Профиль LINK   ·   "+status_text,19,LIGHT)
	info_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	info_text.tooltip_text=info_text.text
	info_text.clip_text=false
	info_text.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	info_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var summary:=Desk.v(contact_target,5)
	Sections.divider(summary)
	summary.name="LinkPrivateContactHistory"
	summary.visible=not restricted
	var connection:=Desk.line(summary,"",19,Desk.MINT)
	connection.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	connection.clip_text=false
	connection.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	var counts:=Desk.v(summary,4)
	var sent:=Desk.line(counts,"",18,LIGHT)
	var received:=Desk.line(counts,"",18,LIGHT)
	counts.tooltip_text="Только подтверждённые прочтения в сохранённой переписке."
	var last_read_label:=Desk.line(summary,"",14,Desk.DIM)
	var read_summary:=Desk.line(summary,"",15,Desk.ACCENT)
	var remembered: Variant=Inbox.DisclosureMemory.history(ui.career,"you",id) if not restricted else []
	if not remembered.is_empty():
		Sections.chip(summary,"ЛИЧНЫЕ РАСКРЫТИЯ: %d"%remembered.size(),PURPLE)

	var tools:=Desk.v(contact_target,7)
	var saved: bool=id in s["contacts"]
	var contact:=_button(ui,tools,"Убрать из контактов" if saved else "В контакты",func():
		if not _busy(ui) and Inbox.set_contact(ui.career,id,not saved): _save.call_deferred(ui),saved)
	Desk.action(contact,not saved)
	if not saved: contact.text="＋  В контакты"
	contact.custom_minimum_size.y=61
	contact.add_theme_font_size_override("font_size",21)
	contact.add_theme_font_override("font",Desk.BOLD)
	var restrictions:=Desk.v(contact_target,10)
	restrictions.size_flags_vertical=Control.SIZE_EXPAND_FILL
	restrictions.alignment=BoxContainer.ALIGNMENT_END
	contact.clip_text=true
	contact.disabled=contact.disabled or _busy(ui) or (not saved and (blocked or Inbox.author(ui.career,id).is_empty()))
	for key in ["muted","blocked"]:
		var enabled: bool=id in s[key]
		var caption:="Включить звук" if enabled else "Без звука"
		if key=="blocked": caption="Разблокировать" if enabled else "Заблокировать"
		var restriction:=_button(ui,restrictions,caption,func():
			if not _busy(ui) and Inbox.restrict(ui.career,id,key,not enabled): _save.call_deferred(ui),false,MUTED)
		restriction.name="LinkPrivateToggle"+key.capitalize()
		restriction.disabled=restriction.disabled or _busy(ui)
		Desk.action(restriction,false,"",0,key=="blocked")
		restriction.custom_minimum_size.y=44 if key=="blocked" else 61
		restriction.add_theme_font_size_override("font_size",20)
		if key=="blocked": restriction.add_theme_color_override("font_color",Color("#ffaca8"))
		else: restriction.add_theme_font_override("font",Desk.BOLD)
		restriction.clip_text=true
		restriction.tooltip_text="Без звука личный обмен сообщениями приостанавливается." if key=="muted" else caption
	if not restricted and scout.is_empty():
		var known_person:=Inbox.person(ui.career,id)
		var primary_uid:=Connections.primary_uid(known_person)
		if not primary_uid.is_empty() and Connections.npc_visible(ui.career,known_person,"you"):
			var faceit:=_button(ui,contact_target,"Профиль FACEIT",func():
				if _busy(ui) or ui.link_dm_peer!=id or ui.active_page!="SOCIAL" or ui.social_tab!="LINK_DM" or ui.faceit_workspace: return
				var now:=Inbox.person(ui.career,id)
				if Connections.primary_uid(now)!=primary_uid or not Connections.npc_visible(ui.career,now,"you"): return
				# Use the actual profile route, not a bypass from a DM. Its
				# own transition rechecks identity and remembers the return.
				ui._open_link_identity(id)
				if ui.active_page=="SOCIAL" and ui.social_tab=="LINK_PROFILE" and str(ui.get_meta("link_public_identity",""))==id:
					ui._faceit_open_platform_profile(id))
			Desk.action(faceit,false,"FACEIT")
			faceit.name="LinkPrivateOpenFaceit"
			faceit.disabled=faceit.disabled or _busy(ui)
		_shared_accounts(ui,contact_target,id)
	var update_count:=func():
		var unread:=Inbox.Dialogue.unread(s,id)
		read_summary.text="Новых: %d"%unread
		read_summary.visible=unread>0
		var total:=Inbox.Dialogue.total_unread(s)
		var nav:=ui.page_container.find_child("LinkPrivateNav",true,false) as Button
		if nav!=null: Desk.rail_text(nav,"Сообщения"+("  ·  %d"%total if total>0 else ""))
		if not restricted:
			var updated:=Inbox.contact_history(ui.career,"you",id)
			connection.text="Взаимное знакомство" if updated["reciprocal"] else "Пока нет взаимных ответов"
			if not scout.is_empty() and int(s.get("bonds",{}).get(id,{}).get("scout_friend_since",0))>0: connection.text="Друзья в LINK"
			connection.add_theme_color_override("font_color",Desk.MINT if updated["reciprocal"] else Desk.DIM)
			sent.text="Собеседник прочитал: %d"%int(updated["sent_read"])
			received.text="Ты прочитал: %d"%int(updated["received_read"])
			var last:=int(updated["last_message_minute"])
			last_read_label.visible=last>=0
			last_read_label.text="Последнее: "+Desk.sent_at(last)
		var contact_label: Label=contact_details.get(id)
		if is_instance_valid(contact_label):
			var detail:=_contact_status(ui,s,id,status,unread)
			contact_label.text=str(unread)
			contact_label.visible=unread>0 and not restricted
			contact_label.find_parent("LinkPrivateContact_*").tooltip_text=str(peer.name)+"  ·  "+str(detail[0])
		if str(ui.get_meta("link_dm_filter","All"))=="Unread": sidebar["update"].call()
	update_count.call()
	var active:=func() -> bool:
		return is_instance_valid(ui) and ui.link_dm_peer==id and ui.active_page=="SOCIAL" and ui.social_tab=="LINK_DM" and not ui.faceit_workspace and is_same(s,Inbox.existing_state(ui.career))
	var on_read:=func(serials: Array) -> Dictionary:
		if not active.call(): return {}
		var changed:=Inbox.mark_visible(ui.career,id,serials)
		if changed: update_count.call()
		return {"changed":changed,"confirmed":Private.Reads.confirmed(Inbox.Dialogue.thread_messages(s,id),serials,"serial",func(row): return Inbox.Dialogue.owner_read(s,id,row))}
	var disclosure:=func(column: Control,row: Dictionary):
		if row.get("source","")!="PLAYER" or row.get("link_request_result") not in ["SHARED","ALREADY_VISIBLE","NO_NEW_ACCESS"]: return
		var shared: bool=row["link_request_result"] in ["SHARED","ALREADY_VISIBLE"]
		var result_text:="Доступ предоставлен" if row["link_request_result"]=="SHARED" else ("Уже доступен" if shared else "Новый доступ не предоставлен")
		Sections.chip(column,result_text,CYAN if shared else MUTED)
		if shared: Sections.label(column,"На момент ответа. Текущий доступ — в профиле LINK.",13,Desk.DIM)
	Sections.divider(chat)
	Private.history(ui,chat,s,id,true,Art.avatar(id),"private:"+str(s.get("owner_uid",""))+":"+id,on_read,disclosure)
	var drafts: Dictionary=ui.get_meta("link_dm_drafts",{})
	var guard:=func() -> bool: return active.call() and not _busy(ui)
	var edited:=func(value: String):
		if value.is_empty(): drafts.erase(id)
		else: drafts[id]=value
		ui.set_meta("link_dm_drafts",drafts)
		var preview: Label=sidebar["preview"]
		if is_instance_valid(preview):
			var typed:=value.strip_edges()
			preview.text=sidebar["latest"] if typed.is_empty() else "Черновик: "+typed
			preview.add_theme_color_override("font_color",Desk.DIM if typed.is_empty() else Desk.ACCENT)
	var open_topics:=func(input: LineEdit):
		if not Inbox.can_message(ui.career,id): return
		var current:=Inbox.author(ui.career,id,true)
		if current.is_empty(): return
		var current_status:=Inbox.presence(ui.career,id)
		var relation:=Inbox.Dialogue.bond(s,id)
		var options: Array=Inbox.Dialogue.suggestions(ui.career,s,id,current_status,0.0) if scout.is_empty() else []
		load("res://scripts/social_dialogue_menu.gd").open(ui,id,input,current,ui._t(current_status),ui._t(Inbox.Dialogue.relationship(s,id)),int(relation["trust"]),options,true)
	var eligible: bool=not _busy(ui) and Inbox.can_message(ui.career,id)
	var commit:=func(field: LineEdit): _send(ui,id,field)
	var input:=Private.compose(ui,chat,s,id,true,status,str(drafts.get(id,"")),eligible,guard,edited,commit,open_topics)
	if not restricted and not scout.is_empty():
		Sections.divider(contact_target)
		Sections.label(contact_target,str(scout["job"])+"  ·  "+str(scout["club"]),17,Desk.ACCENT,true)
		Sections.label(contact_target,"Обычно на связи: "+Inbox.ScoutStaff.hours(scout),14,Desk.DIM)
		Sections.label(contact_target,"%s   ·   %s"%[scout["focus"],scout["method_title"]],14,Desk.MINT,true)
		var rapport:=Inbox.ScoutChat.rapport(s,scout,int(ui.career.get("day",1)))
		Sections.label(contact_target,str(rapport["title"]),15,Desk.ACCENT,true)
		Sections.label(contact_target,str(rapport["note"]),14,Desk.DIM)
		Sections.label(contact_target,"Личный разбор: «Вопросы скауту». Дружба на отбор не влияет.",14,Desk.DIM)
		var topics:=_button(ui,contact_target,"Вопросы скауту",func():
			if guard.call(): open_topics.call(input))
		Desk.action(topics,false,"MESSAGES")
		topics.disabled=not eligible
	elif not restricted:
		var request:=_button(ui,contact_target,"Попросить профиль FACEIT",func():
			if guard.call() and Inbox.can_message(ui.career,id): Private.draft(input,"Скинь свой фейсит"))
		Desk.action(request,false)
		request.add_theme_font_override("font",Desk.BOLD)
		request.custom_minimum_size.y=61
		request.name="LinkPrivateRequestFaceit"
		request.tooltip_text="Вставить просьбу в поле ввода. Адресат сам решает, давать ли доступ."
		request.disabled=not eligible
		request.add_theme_font_size_override("font_size",19)
		request.clip_text=false
		request.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		request.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		var hint:=Sections.label(contact_target,"Запрос попадёт в черновик",18,LIGHT)
		hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		Private.highlights(ui,contact_target,chat,s,id,true)
	contact_target.move_child(summary,-1)
	contact_target.move_child(restrictions,-1)
