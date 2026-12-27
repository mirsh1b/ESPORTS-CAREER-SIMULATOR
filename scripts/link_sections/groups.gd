extends "res://scripts/link_sections/kit.gd"

const AccountsModule = preload("res://scripts/link_sections/accounts.gd")
const Chat = preload("res://scripts/link_sections/chat.gd")
const Relay = preload("res://scripts/link_sections/relay_sections.gd")
const Identity = preload("res://scripts/link_sections/identity.gd")

static func _hq_member(ui,parent: Control,player: Dictionary) -> void:
	var id:=str(player.get("id",""))
	if id.is_empty(): return
	var author:=preload("res://scripts/link_private_inbox.gd").author(ui.career,id,true)
	var tile:=Desk.card(parent,1.0,Desk.WELL,9)
	var line:=Desk.h(tile,12)
	line.add_child(Desk.portrait(ui.career,id,47))
	var main:=Desk.v(line,1)
	var name:=str(author.get("name","Ты" if id=="you" else "Игрок"))
	if not author.is_empty():
		var profile:=button(ui,main,name,Callable(ui,"_open_link_identity").bind(id),Desk.ACCENT)
		profile.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		profile.add_theme_font_size_override("font_size",17)
		profile.custom_minimum_size.y=24
		profile.tooltip_text=name+"  ·  Профиль LINK"
	else:
		Desk.line(main,name,17,Desk.TEXT)
	var role:=str(player.get("role",player.get("preferred_role","")))
	Desk.line(main,RoleUI.title(role,true) if role in RoleUI.ROLES else "Роль не указана",14,Desk.DIM)
	if id!="you" and not author.is_empty() and ui.career.get("link_channels",{}).get("registered",false):
		var message:=button(ui,line,"Написать",Callable(ui,"_open_link_dm").bind(id),Desk.ACCENT)
		message.size_flags_horizontal=Control.SIZE_SHRINK_END
		message.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		Desk.action(message,false,"MESSAGES",158)

static func hq(ui, parent: Control) -> void:
	# A private team room can also be backed by the player's actual mix.
	# Do not show expired pro contracts or generate fill-in members here.
	var groups=preload("res://scripts/link_group_store.gd")
	var key:=groups.team_key(ui.career)
	var pro:=Contract.state(ui.career)
	var tag:=str(pro["contract"].get("tag","")) if key.begins_with("team:") and not key.begins_with("team:amateur:") else ""
	var amateur: bool=key.begins_with("team:amateur:") and not bool(pro.get("amateur",{}).get("archived",false))
	var players: Array=[]
	var name:="Ты пока без команды"
	if not tag.is_empty():
		var team:=Pro.team(tag,ui.career)
		name=str(team.get("name",tag))
		if not team.is_empty(): players=Pro.lineup(ui.career,team,int(pro["bench_since"])==0)
	elif amateur:
		name=str(pro["amateur"].get("name","Микс"))
		players.append(World.profile(ui.career,"you"))
		for id in pro["amateur"].get("roster",[]):
			if id=="you": continue
			var person:=World.profile(ui.career,str(id))
			if not person.is_empty(): players.append(person)
	var workspace:=Desk.v(parent,12)
	workspace.name="LinkHQWorkspace"
	var hero:=AccountsModule._identity_card(workspace,Desk.ACCENT)
	hero.get_parent().add_theme_stylebox_override("panel",Desk.box(Color("#202033"),Desk.LINE,20,16,12))
	var head:=Desk.h(hero,14)
	if not tag.is_empty(): head.add_child(Art.view(Art.logo(tag),Vector2(60,60)))
	else: Desk.glyph(head,"PARTNERS",48)
	var intro:=Desk.v(head,5)
	Desk.line(intro,"КЛУБ" if not tag.is_empty() else ("МИКС" if amateur else "СОСТАВ"),13,Desk.ACCENT)
	label(intro,name,24)
	var subtitle:="Найди напарников или проверь приглашения от клубов."
	if not tag.is_empty(): subtitle="Профессиональная команда  ·  "+("Запас" if int(pro["bench_since"])>0 else "Основной состав")
	elif amateur: subtitle="Любительская команда"
	label(intro,subtitle,16,Desk.TEXT)
	var actions:=HFlowContainer.new()
	actions.add_theme_constant_override("h_separation",10)
	actions.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	actions.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.alignment=FlowContainer.ALIGNMENT_END
	head.add_child(actions)
	var fit_actions:=func():
		if not is_instance_valid(hero) or not is_instance_valid(actions) or not is_instance_valid(head) or hero.is_queued_for_deletion(): return
		var stacked:=hero.size.x<680
		if stacked and actions.get_parent()==head: actions.reparent(hero)
		elif not stacked and actions.get_parent()==hero: actions.reparent(head)
		actions.alignment=FlowContainer.ALIGNMENT_BEGIN if stacked else FlowContainer.ALIGNMENT_END
	hero.resized.connect(fit_actions)
	fit_actions.call()
	if not tag.is_empty():
		Desk.action(button(ui,actions,"Открыть клуб",Callable(ui,"_open_club_page").bind(tag),Desk.ACCENT),false,"ARROW")
	elif not amateur:
		Desk.action(button(ui,actions,"Найти тиммейтов",Callable(ui,"_open_faceit_social").bind("LFG"),Desk.ACCENT),true,"LFG")
	var team_chat:=button(ui,actions,"Чат микса" if amateur else ("Чат команды" if not key.is_empty() else "Доступ к чату"),func():
		var current:=groups.team_key(ui.career)
		ui.set_meta("LinkGroupRoom",current if not current.is_empty() else "team:none")
		ui._set_social_tab("GROUPS"),Desk.ACCENT)
	team_chat.name="LinkHQChat"
	Desk.action(team_chat,not key.is_empty(),"MESSAGES")
	var columns:=Relay.deck(workspace,2,340)
	var center:=Desk.v(columns,10)
	var roster:=Desk.v(columns,10)
	if amateur: preload("res://scripts/link_mix_ui.gd").next_game(ui.career,center)
	var next:=Desk.card(center)
	var title:=Desk.h(next)
	Desk.glyph(title,"EVENTS")
	label(title,"Ближайшие события",19).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label(next,"Планы и напарники FACEIT зависят от выбранного игрового аккаунта.",16,Desk.DIM)
	var plans:=HFlowContainer.new()
	plans.add_theme_constant_override("h_separation",6)
	plans.add_theme_constant_override("v_separation",5)
	next.add_child(plans)
	Desk.action(button(ui,plans,"Напарники FACEIT",Callable(ui,"_open_faceit_social").bind("PARTNERS"),Desk.ACCENT),false,"ARROW")
	Desk.action(button(ui,plans,"Календарь",Callable(ui,"_show_page").bind("CALENDAR"),Desk.ACCENT),false,"EVENTS")
	Desk.action(button(ui,plans,"Личные события",Callable(ui,"_open_career_page").bind("NEWS"),Desk.ACCENT),false,"EVENTS")
	career_opportunities(ui,center)
	if not players.is_empty():
		var lineup:=Desk.card(roster)
		var heading:=Desk.h(lineup)
		label(heading,"Состав",19).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		Desk.line(heading,"Игроки: %d"%players.size(),16,Desk.MINT,false)
		for p in players: _hq_member(ui,lineup,p)
	var chats:=Desk.card(roster)
	var section:=Desk.h(chats)
	Desk.glyph(section,"GROUPS")
	label(section,"Мои группы",21).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var available:=groups.visible_keys(ui.career)
	if available.is_empty():
		label(chats,"Здесь будут твои группы LINK. Для переписки с напарниками не нужен контракт.",16,Desk.DIM)
	else:
		for id in available.slice(0,4):
			var group: Dictionary=groups.state(ui.career)["groups"].get(id,{})
			var caption:=str(group.get("name","Группа"))
			var unread:=groups.unread(ui.career,id)
			if groups.pending(ui.career,id): caption+="  ·  Приглашение"
			elif unread>0: caption+="  ·  Новых: %d"%unread
			var room:=button(ui,chats,caption,func():
				ui.set_meta("LinkGroupRoom",id)
				ui._set_social_tab("GROUPS"),Desk.ACCENT)
			Desk.action(room,false,"MESSAGES")
			room.alignment=HORIZONTAL_ALIGNMENT_LEFT
			room.tooltip_text=caption
	Desk.action(button(ui,chats,"Открыть группы",Callable(ui,"_set_social_tab").bind("GROUPS"),Desk.ACCENT),false,"ARROW",0,true)

static func career_opportunities(ui,parent: Control) -> void:
	var card:=Desk.card(parent)
	card.name="LinkHQOpportunities"
	var heading:=Desk.h(card)
	Desk.glyph(heading,"INVITES")
	label(heading,"Приглашения",21).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var opportunities: Array=[]
	for letter in ui.career.get("player_mail",{}).get("messages",[]):
		if letter is Dictionary and not CareerMail.opportunity(ui.career,letter).is_empty(): opportunities.append(letter)
	if opportunities.is_empty():
		label(card,"Сейчас нет активных приглашений. Просмотры, предложения контрактов и миксы появятся здесь и в почте.",16,Desk.DIM)
	else:
		for letter in opportunities.slice(0,3):
			var row := HBoxContainer.new()
			card.add_child(row)
			var kind := str(letter.get("kind",""))
			var titles := {"TRIAL":"Просмотр","OFFER":"Контракт","INTRO":"Рекомендация","MIX":"Микс"}
			label(row,str(letter.get("sender",""))+" · "+str(titles.get(kind,kind)),14).size_flags_horizontal=Control.SIZE_EXPAND_FILL
			chip(row,"до дня %d"%int(letter.get("expires",0)),CYAN)
	var inbox := button(ui,card,"Открыть приглашения (%d)"%opportunities.size(),Callable(ui.browser_shell,"open_site").bind("mail"),CYAN,not opportunities.is_empty())
	inbox.name="LinkHQCareerMail"
	Desk.action(inbox,not opportunities.is_empty(),"ARROW")

static func _lfg_player_data(ui,p: Dictionary) -> Dictionary:
	if p.is_empty(): return {}
	var id := str(p.get("id",""))
	var elo := int(p.get("elo",650))
	return {"id":id,"name":str(p.get("name",id)),"elo":elo,"level":PartyFinderBadge.level(elo),"badge":PartyFinderBadge.texture(elo),"role":str(p.get("preferred_role","—")),"avatar":Art.account_avatar(ui.career,id),"club_tag":ClubBadge.current(ui,id)}

static func lfg(ui,parent: Control) -> void:
	var registry=load("res://scripts/underground_lfg.gd")
	var own_elo := int(ui.career.get("elo",650))
	var now := (int(ui.career.get("day",1))-1)*1440+int(ui.career.get("calendar",{}).get("minute",0))
	var locked: bool=ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.role_selecting or ui.room_open
	var blocked := "Сначала покинь свою пати" if not ui.party_ids.is_empty() else ("Сначала заверши текущее действие" if locked else "")
	var groups: Array=[]
	var next_change := 2147483647
	# Only registered parties: World.open_npc_parties() proposes possible
	# groups of friends and must not be presented as an actual roster.
	for advert in registry.listing_rows(ui.career,true):
		var ids: Array=advert["members"]
		var recruiting: bool=registry.recruiting(advert,now)
		if not recruiting and ids.size()<2: continue
		var players: Array=[]
		var total := 0
		for id in ids:
			var p := World.profile(ui.career,str(id))
			if p.is_empty(): continue
			total+=int(p.get("elo",650))
			players.append(_lfg_player_data(ui,p))
		if players.size()!=ids.size(): continue
		var avg := roundi(float(total)/float(players.size()))
		var low := own_elo
		var high := own_elo
		for player in players:
			low=mini(low,int(player["elo"]))
			high=maxi(high,int(player["elo"]))
		var reason: String=""
		var deadline: int=registry.recruitment_deadline(advert)
		if recruiting:
			var feedback: Dictionary={}
			var raw_reason: String=Rules.join_party_reason(ui.career,ids,true,feedback) if blocked.is_empty() else blocked
			if not raw_reason.is_empty(): reason=str(feedback.get("notice",ui._t(raw_reason)))
			if feedback.has("retry_at"):
				var retry_at:=int(feedback["retry_at"])
				if retry_at>=deadline: reason+=" К тому времени набор закроется."
				next_change=mini(next_change,mini(retry_at,deadline))
		groups.append({
			"id":str(ids[0]),"players":players,"avg":avg,"compatible":registry.compatible_elo(low,high),
			"reason":reason,"phase":str(advert["phase"]),"target":registry.target_size(advert),
			"posted":int(advert.get("posted",-1)),"public":recruiting,"wanted":str(advert.get("role","—")),
			"matches":int(advert.get("matches",0)),"left":maxi(0,deadline-now)
		})
	ui.set_meta("FaceitLfgChangeAt",next_change)
	var own := _lfg_player_data(ui,World.profile(ui.career,"you"))
	var members: Array=[]
	for id in ui.party_ids:
		var p := _lfg_player_data(ui,World.profile(ui.career,str(id)))
		if not p.is_empty(): members.append(p)
	var view := PartyFinderView.new()
	view.name="LinkLFGWorkspace"
	view.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	view.controls_locked=locked
	var npc_led: bool=not ui.npc_party_host.is_empty()
	view.has_party=npc_led or not ui.party_ids.is_empty()
	view.own_target=Rules.MAX_PARTY_SIZE
	if ui.has_meta("party_waiting"):
		view.leave_hint="Ожидание прекратится. Время продолжит идти." if ui.clock_running else "Ожидание прекратится. Пауза сохранится."
	view.leave_requested.connect(func():
		if not is_instance_valid(view) or view.is_queued_for_deletion() or view.join_pending or view.controls_locked: return
		await ui._leave_party_from_panel(npc_led))
	view.club_decorator=func(control: Control,tag: String): ClubBadge.attach(ui,control,tag)
	if not ui.npc_party_host.is_empty():
		view.own_target=clampi(int(ui.npc_party_host.get("target",members.size()+1)),2,Rules.MAX_PARTY_SIZE)
		view.guest_caption=Callable(ui,"_npc_party_caption")
		view.guest_ready_control=Callable(ui,"_npc_party_ready_button")
	if not npc_led: CaptainLFGUI.install(ui,view)
	view.set_data(groups,own,members)
	parent.add_child(view)
	view.set_filters(ui.get_meta("FaceitPartyFinderFilters",{}))
	var notice := str(ui._t(ui.social_notice))
	if notice.is_empty(): notice="Для вступления в чужую группу сначала покинь свою пати." if not ui.party_ids.is_empty() else blocked
	view.show_notice(notice,ui.social_notice=="JOINED NPC PARTY")
	view.filters_changed.connect(func(values): ui.set_meta("FaceitPartyFinderFilters",values))
	view.refresh_requested.connect(func(): ui._set_faceit_tab("LFG"))
	view.lobby_requested.connect(func(): ui._faceit_open_play())
	view.profile_requested.connect(func(id): ui._open_profile(id,"FACEIT"))
	view.join_requested.connect(func(ids):
		if ids.is_empty() or not is_instance_valid(view) or view.is_queued_for_deletion() or view.join_pending: return
		view.set_join_pending(true)
		var offer: Dictionary={}
		for g in groups:
			if bool(g.get("public",false)) and str(g["id"])==str(ids[0]):
				offer={"posted":g["posted"],"target":g["target"]}
				break
		if not offer.is_empty(): await ui._request_join_npc_party(str(ids[0]),true,ids.duplicate(),offer)
		if is_instance_valid(view) and not view.is_queued_for_deletion(): view.set_join_pending(false))

static func _guide_party(ui,card: Control) -> void:
	var head:=Desk.h(card)
	Desk.glyph(head,"GROUPS",32)
	label(head,"Совместная игра",24).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label(card,"Контакт LINK и дружба в FACEIT ведутся отдельно. Если хочешь сыграть вместе, выбери подходящий вариант.",17,Desk.DIM)
	for row in [["LFG","Найти пати","Сравни составы, рейтинг и открытые места."],["FRIENDS","Друзья FACEIT","Проверь, кто из друзей доступен на текущем аккаунте."],["PARTNERS","Напарники и тренировки","Проверь договорённости о совместной игре."]]:
		var tile:=Desk.card(card,1.0,Desk.LIFT)
		label(tile,row[2],16,Desk.DIM)
		var jump:=button(ui,tile,row[1],Callable(ui,"_open_faceit_social").bind(row[0]),Desk.ACCENT)
		Desk.action(jump,row[0]=="LFG",row[0])

static func _guide_examples(ui,card: Control,entry: Dictionary) -> void:
	var inbox=preload("res://scripts/link_private_inbox.gd")
	var peer:=str(ui.link_dm_peer)
	var person:=inbox.author(ui.career,peer,true)
	var ready:=not person.is_empty() and not inbox.existing_state(ui.career).is_empty() and peer!="you"
	var draft:=str(ui.get_meta("link_dm_drafts",{}).get(peer,""))
	var target: String=str(person.get("name",""))
	var tint: Color=entry["tint"]
	Desk.line(card,entry["category"],15,tint)
	label(card,entry["topic"],24)
	label(card,"Выбери фразу для личной переписки. Ответ зависит от собеседника и его планов.",16,Desk.DIM)
	var n:=0
	for text in entry["phrases"]:
		n+=1
		var tile:=Desk.card(card,1.0,Desk.LIFT)
		Desk.line(tile,"ВАРИАНТ %d"%n,13,tint)
		var phrase:=str(text)
		label(tile,phrase,19)
		var actions:=Desk.h(tile)
		var copy:=button(ui,actions,"Копировать",func(): DisplayServer.clipboard_set(phrase),tint)
		copy.name="LinkGuideCopy%d"%n
		Desk.action(copy,not ready and n==1)
		copy.pressed.connect(func(): copy.text="Скопировано")
		if ready:
			var insert:=button(ui,actions,"В черновик",func():
				if ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting or ui.faceit_workspace: return
				if ui.link_dm_peer!=peer or inbox.author(ui.career,peer).is_empty() or not inbox.can_message(ui.career,peer): return
				var drafts: Dictionary=ui.get_meta("link_dm_drafts",{})
				if not str(drafts.get(peer,"")).is_empty(): return
				drafts[peer]=phrase
				ui.set_meta("link_dm_drafts",drafts)
				ui._open_link_dm(peer),tint)
			insert.name="LinkGuideDraft%d"%n
			Desk.action(insert,n==1,"MESSAGES")
			insert.disabled=insert.disabled or not draft.is_empty() or not inbox.can_message(ui.career,peer)
			insert.tooltip_text="Открыть диалог с "+target+" без отправки сообщения"
	if ready:
		label(card,"Собеседник: "+target,17,Desk.ACCENT)
		label(card,"Черновик уже есть. Его можно изменить в диалоге." if not draft.is_empty() else "Фраза попадёт в поле ввода. Отправка только вручную.",15,Desk.DIM)
		Desk.action(button(ui,card,"К переписке",Callable(ui,"_open_link_dm").bind(peer),tint),false,"BACK",0,true)
	else:
		Desk.action(button(ui,card,"Выбрать собеседника",Callable(ui,"_set_social_tab").bind("LINK_DM"),tint),false,"MESSAGES")

static func communication_guide(ui, parent: Control) -> void:
	var routes:=Relay.deck(parent,3,240)
	routes.name="LinkGuideDestinations"
	var busy:=AccountsModule._link_busy(ui)
	for entry in [
		["DM","MESSAGES","Сообщения и контакты","Личная переписка и адресная книга","_set_social_tab","LINK_DM"],
		["Groups","GROUPS","Групповые чаты","Создание группы и совместная игра","_set_social_tab","GROUPS"],
		["Classic","COMMUNITY","Сообщества","Каналы и обсуждения LINK Classic","_set_social_tab","COMMUNITY"],
		["Faceit","FACEIT","Друзья FACEIT","Друзья и заявки игрового аккаунта","_set_social_tab","LINK_FRIENDS"],
		["HQ","PARTNERS","Штаб команды","Состав, игры и приглашения","_set_social_tab","LINK_HQ"],
		["Career","EVENTS","Карьерные события","Личная лента и сохранённые события","_open_career_page","NEWS"]
	]:
		Relay.destination(routes,"LinkGuideRoute"+entry[0],entry[1],entry[2],entry[3],Callable(ui,entry[4]).bind(entry[5]),not busy)
	var label_row:=Desk.h(parent,7)
	Desk.glyph(label_row,"MESSAGES",19)
	label(label_row,"Темы для разговора",18).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var body:=columns(ui,parent)
	body.name="LinkCommunicationGuide"
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var categories:=Desk.card(body,0.64)
	var title:=Desk.h(categories)
	Desk.glyph(title,"GUIDE",26)
	label(title,"Разделы",18).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var groups: Array = [["Тренировки","Practice","#56dce2",[["TRAIN","Подход к тренировкам","Practice approach"],["AIM","Советы по точности","Accuracy advice"],["AWP","Игра со снайперской винтовкой","Sniper advice"],["UTILITY","Гранаты и тайминги","Utility and timing"],["MOVEMENT","Остановки и пики","Movement and peeks"],["MAP","Изучение карт","Map knowledge"],["DEMO","Разбор ошибок","Review mistakes"],["EQUIPMENT","Настройки и оборудование","Settings and gear"]]],["Тактика и роли","Tactics & roles","#a890ff",[["ROLE","Выбор позиции","Choose a role"],["IGL","Капитанские решения","Calling decisions"],["ECONOMY","Закупки и экономика раунда","Round economy"],["CLUTCH","Решения в меньшинстве","Clutch decisions"],["COMMUNICATION","Обмен информацией","Team information"],["ENTRY","Первый контакт","Opening duels"],["SUPPORT","Помощь тиммейтам","Supporting teammates"],["LURK","Игра на отрезании","Lurking"]]],["Карьера и результаты","Career & results","#efad89",[["TEAM","Выбор состава","Roster choices"],["EVENT","Подготовка к турнирам","Tournament preparation"],["ELO","Подход к рейтингу","Rating advice"],["RANK","Прогресс по рангу","Rank progression"],["GOALS","Личные цели","Personal goals"],["FEEDBACK","Общие советы по игре","General feedback"],["CELEBRATE","Обсудить успех","Discuss success"],["LOSS","Обсудить поражение","Discuss a loss"]]],["Жизнь и расписание","Life & schedule","#9dcc9a",[["SCHEDULE","Когда удобно общаться или играть","Availability discussion"],["REST","Восстановление","Recovery"],["STREAM","Обсудить стримы","Discuss streaming"],["WORK","Обсудить работу","Discuss work"],["STUDY","Обсудить учёбу","Discuss studies"],["TILT","Справляться с эмоциями","Manage tilt"],["PLAY","Обсудить совместную игру; не автоматический инвайт","Discuss playing; not an automatic invite"]]],["Отношения","Relationships","#ee718b",[["HELLO","Начать разговор","Start a conversation"],["FRIEND","Обсудить знакомство","Discuss friendship"],["PRAISE","Выразить уважение","Show appreciation"],["APOLOGY","Попытаться сгладить конфликт","Try to ease conflict"]]]]
	groups.append(["Совместная игра","Party guide","#ed985b",[]])
	var selected:=clampi(int(ui.get_meta("LinkGuideCategory",0)),0,groups.size()-1)
	var slots: Array=[]
	var bank=preload("res://scripts/npc_dialogue_situations.gd")
	for i in groups.size():
		var category: Array=groups[i]
		var tint:=Color(category[2])
		var nav:=button(ui,categories,category[0],func():
			ui.set_meta("LinkGuideCategory",i)
			ui._set_social_tab("LINK_GUIDE"),tint)
		nav.name="LinkGuideCategory%d"%i
		Desk.action(nav,false,["RIVALS","TEAM","AWARDS","EVENTS","FRIENDS","GROUPS"][i],0,i!=selected)
		nav.alignment=HORIZONTAL_ALIGNMENT_LEFT
		nav.custom_minimum_size.y=36
		nav.add_theme_color_override("icon_normal_color",tint)
		if i==selected: nav.add_theme_stylebox_override("normal",Desk.box(Color("#3a304f"),tint.darkened(0.35)))
		for item in category[3]:
			# The current dialogue bank is Russian only. Never require an
			# absent English field, or present private NPC reply templates.
			var topic: Dictionary=bank.TOPICS.get(item[0],{})
			var phrases: Array=topic.get("ru",[])
			if phrases.is_empty(): continue
			var haystack:=(str(item[1])+" "+str(category[0])+" "+str(item[0])+" "+str(phrases)).to_lower().replace("ё","е")
			slots.append({"key":item[0],"topic":item[1],"idx":i,"tint":tint,"category":category[0],"phrases":phrases,"haystack":haystack})
	divider(categories)
	label(categories,"Сообщения LINK",18)
	label(categories,"Контакты и переписка сохраняются при смене аккаунта FACEIT. Для сообщений и приглашений в игре используются разные списки.",15,Desk.DIM)
	var list:=Desk.card(body,1.0,Desk.WELL)
	var header:=Desk.h(list)
	var caption:=label(header,"",22)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var count:=Desk.line(header,"",16,Desk.ACCENT,false)
	var search:=Desk.search(list,"LinkGuideSearch","Искать по всем темам: %d"%slots.size())
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y=300
	list.add_child(scroll)
	var stack:=Desk.v(scroll,8)
	var examples:=Desk.card(body,1.14)
	var pick:=func(entry: Dictionary):
		for child in examples.get_children():
			examples.remove_child(child)
			child.queue_free()
		for row in slots:
			var item: Button=row["control"]
			var active: bool=row["key"]==entry.get("key","")
			item.add_theme_stylebox_override("normal",Desk.box(Color("#3a304f"),row["tint"]) if active else Desk.box(Desk.SURFACE,Desk.LINE))
		if entry.is_empty():
			if selected==5 and search.text.strip_edges().is_empty(): _guide_party(ui,examples)
			else:
				label(examples,"Ничего не найдено",22)
				label(examples,"Попробуй другое слово: аим, тренировки, приглашение.",16,Desk.DIM)
				Desk.action(button(ui,examples,"Очистить поиск",func(): search.clear(); search.text_changed.emit(""),Desk.ACCENT),true,"BACK")
		else:
			_guide_examples(ui,examples,entry)
	for entry in slots:
		var b:=button(ui,stack,"",pick.bind(entry),entry["tint"])
		b.name="LinkTopic"+str(entry["key"])
		b.custom_minimum_size.y=60
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.tooltip_text=entry["topic"]+"  ·  "+str(entry["phrases"][0])
		var margin:=MarginContainer.new()
		margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(margin)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,16)
		var info:=Desk.v(margin,5)
		info.mouse_filter=Control.MOUSE_FILTER_IGNORE
		info.alignment=BoxContainer.ALIGNMENT_CENTER
		Desk.line(info,entry["topic"],16,Desk.TEXT)
		Desk.line(info,entry["phrases"][0],14,Desk.DIM)
		entry["control"]=b
	# Reuse real topics in the party guide, while keeping FACEIT invitations
	# separate from the user's unsent LINK drafts.
	var help:=Desk.v(stack,12)
	var menu:=button(ui,help,"К поиску пати и напарникам",func(): pick.call({}),Desk.ACCENT)
	Desk.action(menu,false,"LFG")
	label(help,"Выбери тему, чтобы подготовить сообщение. Приглашение в пати отправляется отдельно через FACEIT.",16,Desk.DIM)
	var render:=func(value: String):
		var query:=value.strip_edges().to_lower().replace("ё","е")
		var n:=0
		var first: Dictionary={}
		var party:=selected==5 and query.is_empty()
		for entry in slots:
			var match_topic: bool=entry["idx"]==selected if query.is_empty() else str(entry["haystack"]).contains(query)
			if party: match_topic=entry["key"] in ["SCHEDULE","ROLE","COMMUNICATION","TEAM"]
			entry["control"].visible=match_topic
			if match_topic:
				if first.is_empty(): first=entry
				n+=1
		caption.text=groups[selected][0] if query.is_empty() else "Результаты поиска"
		count.text="Найдено: %d"%n if not query.is_empty() else ("Темы: %d"%n if n else "")
		help.visible=party
		scroll.scroll_vertical=0
		pick.call({} if party else first)
	search.text_changed.connect(render)
	render.call("")

static func _guide_mechanics(ui, parent: Control, party: bool, accent: Color) -> void:
	var rows: Array
	if party:
		rows=[
			["01","Найди игрока","Find a player","В LINK открой диалоги или поиск пати Underground. Войди в FACEIT, проверь статус игрока и свободные места: максимум три человека вместе с тобой.","Open LINK messages or Underground LFG. Sign into FACEIT, check presence and available slots: three players including you."],
			["02","Предложи сыграть","Invite to play","Используй приглашение в пати или напиши «Го FACEIT в пати?». Сообщение может запустить реальное приглашение, если система распознает намерение и разрешит действие.","Use a party invite or write 'Want to queue FACEIT?'. A recognized message can trigger a real invite when the action is allowed."],
			["03","Почему могут отказать","Why players decline","Разница Elo, занятость, усталость, низкое доверие, конфликт, заполненное лобби и лимит повторных приглашений влияют на результат. Незнакомые игроки оценивают интерес к совместной игре отдельно.","Elo gap, availability, fatigue, low trust, conflict, a full lobby and invite cooldown affect the result. Strangers also evaluate their interest in playing together."],
			["04","После отказа","After a decline","Не повторяй приглашение сразу. Подожди, пока игрок освободится, развивай знакомство и выбирай подходящих по рейтингу партнёров. Перерисовка меню не меняет решение NPC.","Do not immediately repeat an invite. Wait until the player is available, build rapport and choose compatible partners. Reopening the UI does not reroll consent."]
		]
	else:
		rows=[
			["01","Доверие и контакт","Trust and contact","Для друзей доступны действия общения: похвала, обсуждение тактики, обычный контакт и извинение. Между такими действиями должно пройти 60 игровых минут; это не лимит обычных сообщений.","Friends have social actions: praise, tactics, check-in and apology. These actions share a 60 in-game minute cooldown, separate from ordinary messages."],
			["02","Сыгранность","Chemistry","Совместные матчи без конфликтов повышают сыгранность. Победы и хорошая личная игра помогают доверию; споры о ролях и сильный стресс ухудшают отношения.","Shared matches without conflict improve chemistry. Wins and good personal performance help trust; role disputes and high stress damage relations."],
			["03","Восстановление отношений","Repair relationships","Извинение как социальное действие снижает напряжение, если оно есть. Не спамь сообщениями и не требуй ответа от занятого игрока.","The apology social action reduces existing tension. Avoid message spam and demanding replies from busy players."],
			["04","Долгая дружба","Long-term friendship","Уровни дружбы зависят от времени, доверия, совместных матчей или отдельных дней позитивного общения. Одних сообщений недостаточно; конфликт может временно отключить преимущества дружбы.","Friendship levels depend on time, trust, shared matches or distinct days of positive contact. Message volume alone is insufficient; conflict can suspend friendship benefits."]
		]
	var layout := GridContainer.new()
	layout.columns=2 if ui.page_scroll.size.x>=1180 else 1
	layout.add_theme_constant_override("h_separation",10)
	layout.add_theme_constant_override("v_separation",10)
	parent.add_child(layout)
	for item in rows:
		var tile := panel(layout,Color("#191f2d"))
		var skin := style(Color("#191f2d"),accent.darkened(0.55))
		skin.border_width_top=3
		tile.get_parent().add_theme_stylebox_override("panel",skin)
		var head := HBoxContainer.new()
		tile.add_child(head)
		Chat.emblem(head,item[0],accent,38)
		label(head,loc(ui,item[1],item[2]),18,accent)
		label(tile,loc(ui,item[3],item[4]),15)
	if party:
		var status := panel(parent,Color("#252019"))
		label(status,"ТВОЁ ЛОББИ",12,accent)
		var occupancy: int = ui.party_ids.size()+1
		label(status,"%d из %d игроков"%[occupancy,Rules.MAX_PARTY_SIZE],24,INK)
		slots(status,occupancy,accent)
		label(status,"Свободных мест: %d"%maxi(0,Rules.MAX_PARTY_SIZE-occupancy),14,MUTED)
		button(ui,parent,"Открыть поиск пати  ›",Callable(ui,"_set_social_tab").bind("LFG"),accent,true).disabled=not Accounts.signed_in(ui.career) or ui.match_busy or ui.activity_busy or ui.planner_running
	else:
		_guide_action_cards(ui,parent)
		var progress := panel(parent,Color("#201b35"))
		label(progress,"Уровни дружбы · обычный путь",19,PURPLE)
		for step in [["2","7","50","5","3"],["3","30","65","12","8"],["4","90","75","25","15"]]:
			var stage := panel(progress,Color("#191b2b"))
			var line := HBoxContainer.new()
			stage.add_child(line)
			Chat.emblem(line,step[0],PURPLE,44)
			var detail := VBoxContainer.new()
			detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			line.add_child(detail)
			label(detail,"Уровень %s · от %s дней"%[step[0],step[1]],17)
			label(detail,"Доверие от %s · %s матчей ИЛИ %s дней общения"%[step[2],step[3],step[4]],14,MUTED)
		label(progress,"Для активности преимуществ нужно доверие от 45 и напряжение ниже 40. У друзей детства есть отдельные условия.",13,MUTED)

static func _guide_action_cards(ui, parent: Control) -> void:
	label(parent,"Что улучшает отношения",20,RED)
	label(parent,"Специальные действия с друзьями · не обычные текстовые сообщения",13,MUTED)
	var grid := GridContainer.new()
	grid.columns=2 if ui.page_scroll.size.x>=1180 else 1
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	parent.add_child(grid)
	for item in [["Похвала","Praise","+2","0","−1"],["Тактика","Tactics","+1","+2","−2"],["Обычный контакт","Check-in","+1","0","0"],["Извинение при конфликте","Apology during conflict","+4","0","−12"]]:
		var tile := panel(grid,Color("#191f2d"))
		label(tile,loc(ui,item[0],item[1]),17)
		var values := HBoxContainer.new()
		tile.add_child(values)
		for j in range(3):
			var cell := VBoxContainer.new()
			cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			values.add_child(cell)
			label(cell,item[j+2],23,Color("#9dcc9a") if item[j+2]!="0" else MUTED)
			label(cell,["Доверие","Сыгранность","Напряжение"][j],12,MUTED)
