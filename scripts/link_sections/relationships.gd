extends "res://scripts/link_sections/kit.gd"

const AccountsModule = preload("res://scripts/link_sections/accounts.gd")

# Public wall posts are stored snapshots, not fabricated match histories.
static func _wall_text(ui,post: Dictionary) -> String:
	if post["kind"]=="TEXT": return str(post["text"])
	var voice := clampi(int(post.get("style",0)),0,2)
	if post["kind"]=="TEAM":
		var team := str(post["team"])
		var variants := ["Новая глава. Теперь в %s.","Перехожу в %s. Время работать.","Новый этап карьеры — %s."]
		return str(variants[voice])%team
	var parts := PackedStringArray()
	for item in [["titles","Титулы"],["mvps","MVP"],["top20","HLTV TOP 20"]]:
		var count := int(post.get(item[0],0))
		if count>0: parts.append(str(item[1])+" +"+str(count))
	var intros := ["Новый результат в карьере.","Работа продолжается.","Ещё одна глава."]
	return str(intros[voice])+(" · "+" / ".join(parts) if not parts.is_empty() else "")

static func _relationship_peer(ui,parent: Control,row: Dictionary,kind: String,accent: Color) -> void:
	var tile := panel(parent,Color("#151d2b"))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",8)
	tile.add_child(line)
	var peer := str(row["id"])
	line.add_child(LinkVisuals.avatar(Art.avatar("link_player" if peer=="you" else peer),40))
	var info := VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(info)
	label(info,str(row["name"]),16,INK)
	var together := int(row["together"])
	var against := int(row["against"])
	var day := int(row["last_against"] if kind=="opponents" else row["last_together"])
	if kind=="opponents":
		label(info,"Карт друг против друга"+" · "+str(against),13,accent)
		label(info,"Победы против него"+" · "+str(row["against_wins"])+" / "+str(against),12,MUTED)
		if not str(row.get("last_opponent_team","")).is_empty(): label(info,"Последняя команда соперника"+" · "+ClubNames.club_display_name(str(row["last_opponent_team"])),12,MUTED)
	else:
		label(info,"Совместных карт"+" · "+str(together),13,accent)
		var team := str(row.get("current_team",row.get("last_team","")))
		if not team.is_empty(): label(info,ClubNames.club_display_name(team),12,MUTED)
		if together>0:
			label(info,"Победы вместе"+" · "+str(row["wins"])+" / "+str(together),12,MUTED)
	if day>0:
		var calendar = preload("res://scripts/career_calendar.gd")
		label(info,"Последняя карта"+" · "+calendar.date_text(day),12,MUTED)
	if not bool(row.get("active",true)):
		chip(tile,"Завершил карьеру",MUTED)
	elif peer=="you":
		chip(tile,"Это ты",accent)
	else:
		button(ui,tile,"Профиль LINK  ›",Callable(ui,"_open_link_identity").bind(peer),accent)

static func _public_friendships_card(ui,parent: Control,id: String,person: Dictionary,accent: Color) -> void:
	var api = preload("res://scripts/link_public_friendships.gd")
	if id=="you": return
	var rows: Array = api.rows(ui.career,id)
	var history: Array = api.history(person,id,int(ui.career.get("day",1)))
	if rows.is_empty() and history.is_empty(): return
	var card := AccountsModule._identity_card(parent,accent)
	card.name="LinkPublicFriendships"
	label(card,"Друзья LINK",21,INK)
	label(card,"Оба игрока согласились показать дружбу в профиле. Личные отношения и переписка остаются закрыты.",12,MUTED)
	var calendar = preload("res://scripts/career_calendar.gd")
	for row in rows:
		var tile := panel(card,Color("#151d2b"))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation",8)
		tile.add_child(line)
		var peer := str(row["id"])
		line.add_child(LinkVisuals.avatar(Art.avatar(peer),40))
		var info := VBoxContainer.new()
		info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(info)
		label(info,str(row["name"]),16,INK)
		chip(info,"Взаимная дружба",Color("#69d6a5"))
		label(info,"Опубликовано в LINK · "+calendar.date_text(int(row["day"])),12,MUTED)
		button(ui,tile,"Профиль LINK  ›",Callable(ui,"_open_link_identity").bind(peer),accent)

	if not history.is_empty():
		var toggle := button(ui,card,"История публичных связей · "+str(history.size()),func(): pass,accent)
		var archive := VBoxContainer.new()
		archive.name="LinkPublicFriendshipArchive"
		card.add_child(archive)
		archive.hide()
		toggle.pressed.connect(func():
			if archive.visible:
				archive.hide()
				toggle.text="История публичных связей · "+str(history.size())
				return
			if archive.get_child_count()==0:
				for entry in history:
					var item := panel(archive,Color("#151d2b"))
					label(item,str(entry["name"]),15,INK)
					label(item,calendar.date_text(int(entry["published"]))+" — "+calendar.date_text(int(entry["ended"])),13,MUTED)
					chip(item,"Больше не отображается в друзьях",MUTED)
			archive.show()
			toggle.text="Свернуть историю")

static func _relationship_card(ui,parent: Control,id: String,accent: Color) -> void:
	var api = preload("res://scripts/link_profile_relationships.gd")
	var card := AccountsModule._identity_card(parent,accent)
	card.name="LinkRelationshipNetwork"
	label(card,"Игровое окружение",22,INK)
	label(card,"Публичные составы и подтверждённые профессиональные карты. Это не список друзей.",12,MUTED)
	var toggle:=button(ui,card,"Посмотреть окружение",func(): pass,accent)
	Desk.action(toggle,false,"GROUPS")
	toggle.name="LinkPublicNetwork"
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	card.add_child(body)
	body.hide()
	toggle.pressed.connect(func():
		if body.visible:
			body.hide()
			toggle.text="Посмотреть окружение"
			return
		if body.get_child_count()==0:
			var network: Dictionary = api.public_network(ui.career,id)
			label(body,"Подтверждённых карт в доступном архиве"+" · "+str(network["maps"]),13,MUTED)
			var any := false
			for section in [["teammates","Текущая команда",Color("#69d6a5")],["former","Играли в одной команде",Color("#79b5e8")],["opponents","Соперники по матчам",Color("#efad89")]]:
				var rows: Array=network[section[0]]
				if rows.is_empty(): continue
				any=true
				label(body,section[1],17,section[2])
				for row in rows: _relationship_peer(ui,body,row,str(section[0]),section[2])
			if not any: label(body,"Пока нет подтверждённых публичных связей в PRO.",14,MUTED)
		body.show()
		toggle.text="Свернуть окружение")
	if id=="you": return
	if LinkIdentity.player_author(ui.career.get("link_channels",{})).is_empty(): return
	var contact: Dictionary = api.personal_contact(ui.career,id)
	var personal:=Desk.card(card,1.0,Desk.WELL)
	var summary:=Desk.h(personal)
	label(summary,"Ваше знакомство",19,INK).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if bool(contact.get("blocked",false)) or bool(contact.get("muted",false)):
		label(personal,"Общение ограничено твоими настройками.",15,Desk.DIM)
		return
	if bool(contact.get("reciprocal",false)):
		chip(summary,"Взаимное общение",Desk.MINT)
	elif int(contact.get("sent_read",0))+int(contact.get("received_read",0))>0:
		chip(summary,"Первый контакт",accent)
	else:
		label(personal,"Подтверждённых сообщений пока нет.",15,Desk.DIM)
	if not contact.is_empty():
		var numbers:=Desk.h(personal)
		for pair in [["Прочитано от тебя","sent_read"],["Прочитано тобой","received_read"]]:
			var column:=Desk.v(numbers,2)
			Desk.line(column,pair[0],14,Desk.DIM)
			Desk.line(column,str(contact.get(pair[1],0)),21,INK)
		var sent_at:=Desk.sent_at(contact.get("last_message_minute"))
		if not sent_at.is_empty(): label(personal,"Последнее подтверждённое сообщение  ·  "+sent_at,15,Desk.DIM)
	label(personal,"Эту сводку видишь только ты. Контакт LINK не добавляет игрока в друзья на FACEIT.",14,Desk.DIM)

static func _saved_contacts_card(ui,parent: Control,accent: Color,rows: Array) -> void:
	var card:=AccountsModule._identity_card(parent,accent)
	card.name="LinkSavedContacts"
	var title:=Desk.h(card)
	label(title,"Контакты LINK",22).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var total:=Desk.line(title,str(rows.size()),15,Desk.DIM,false)
	label(card,"Личная адресная книга. Друзья и заявки FACEIT находятся отдельно.",15,Desk.DIM)
	if rows.is_empty():
		var jump:=button(ui,card,"Найти собеседника",Callable(ui,"_set_social_tab").bind("LINK_DM"),accent)
		Desk.action(jump,true,"LFG")
		return
	var search:=Desk.search(card,"LinkSavedSearch","Поиск в контактах")
	var list:=Desk.v(card,5)
	var controls:=Desk.h(card)
	var prev:=button(ui,controls,"Назад",func(): pass,accent)
	var page_label:=Desk.line(controls,"",15,Desk.DIM)
	page_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var next:=button(ui,controls,"Далее",func(): pass,accent)
	for nav in [prev,next]:
		Desk.action(nav,false,"",104)
		nav.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var render_page:=func(index: int):
		var query:=search.text.strip_edges().to_lower()
		var matches:=rows if query.is_empty() else rows.filter(func(row): return str(row["name"]).to_lower().contains(query))
		var pages:=maxi(1,ceili(float(matches.size())/8.0))
		var page:=clampi(index,0,pages-1)
		list.set_meta("page",page)
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		total.text=str(matches.size())
		controls.visible=pages>1
		page_label.text="%d / %d"%[page+1,pages]
		prev.disabled=page==0 or AccountsModule._link_busy(ui)
		next.disabled=page==pages-1 or AccountsModule._link_busy(ui)
		if matches.is_empty(): label(list,"Нет совпадений. Попробуй другое имя.",15,Desk.DIM)
		for row in matches.slice(page*8,(page+1)*8):
			var peer:=str(row["id"])
			var tile:=Desk.card(list,1.0,Desk.WELL,7)
			var line:=Desk.h(tile,12)
			line.add_child(LinkVisuals.avatar(Art.avatar(peer),44))
			var info:=Desk.v(line,1)
			var nick:=Desk.line(info,str(row["name"]),17,Desk.TEXT)
			nick.tooltip_text=nick.text
			nick.mouse_filter=Control.MOUSE_FILTER_PASS
			if bool(row["active"]):
				var status:=preload("res://scripts/link_private_inbox.gd").presence(ui.career,peer)
				Desk.line(info,ui._t(status),13,Desk.MINT if status in ["ONLINE","IN MATCH"] else Desk.DIM)
				var dm:=button(ui,line,"Написать",Callable(ui,"_open_link_dm").bind(peer),accent)
				Desk.action(dm,false,"MESSAGES",150)
				dm.size_flags_horizontal=Control.SIZE_SHRINK_END
				var profile:=button(ui,line,"Профиль",Callable(ui,"_open_link_identity").bind(peer),accent)
				Desk.action(profile,false,"LINK_PROFILE",146)
				profile.size_flags_horizontal=Control.SIZE_SHRINK_END
			else:
				Desk.line(info,"Завершил карьеру",14,Desk.DIM)
	prev.pressed.connect(func(): render_page.call(int(list.get_meta("page",0))-1))
	next.pressed.connect(func(): render_page.call(int(list.get_meta("page",0))+1))
	search.text_changed.connect(func(_value: String): render_page.call(0))
	render_page.call(0)

static func _congratulations_card(ui,parent: Control,id: String,person: Dictionary,accent: Color) -> void:
	var api = preload("res://scripts/link_profile_relationships.gd")
	var owner: Dictionary=ui.career.get("link_channels",{}) if id=="you" else person.get(LinkIdentity.FIELD,{})
	if id=="you" and LinkIdentity.player_author(owner).is_empty(): return
	if id!="you" and LinkIdentity.npc_identity(person,id).is_empty(): return
	var rows: Array = api.celebrations(owner,int(ui.career.get("day",1)))
	if rows.is_empty(): return
	var card := AccountsModule._identity_card(parent,accent)
	card.name="LinkPublicCongratulations"
	label(card,"Поздравления",20,INK)
	label(card,"Публичные сообщения участников выигранных турниров",12,MUTED)
	var toggle := button(ui,card,"Показать поздравления"+" · "+str(rows.size()),func(): pass,accent)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",6)
	card.add_child(body)
	body.hide()
	toggle.pressed.connect(func():
		if body.visible:
			body.hide()
			toggle.text="Показать поздравления"+" · "+str(rows.size())
			return
		if body.get_child_count()==0:
			var calendar = preload("res://scripts/career_calendar.gd")
			for row in rows:
				var tile := panel(body,Color("#151d2b"))
				var head := HBoxContainer.new()
				tile.add_child(head)
				head.add_child(LinkVisuals.avatar(Art.avatar(str(row["author"])),36))
				var info := VBoxContainer.new()
				info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				head.add_child(info)
				label(info,str(row["author_name"]),15,INK)
				label(info,calendar.date_text(int(row["day"]))+" · "+str(row.get("name","")),12,MUTED)
				chip(tile,"MVP" if bool(row.get("mvp",false)) else "ТИТУЛ",Color("#efc36c"))
				label(tile,api.reaction_text(row,str(ui.ui_language)),15,INK)
		body.show()
		toggle.text="Свернуть поздравления")

static func _ambition_label(ui,kind: String) -> String:
	match kind:
		"TOP1": return "HLTV #1"
		"TOP20": return "HLTV TOP 20"
		"TITLES": return "Турнирные титулы"
		"T1_TITLES": return "Титулы Tier 1"
		"MVP": return "MVP"
		"AIM_CUPS": return "Кубки AIM HUB"
		"AIM_WINS": return "Победы в дуэлях"
		"DM_MINUTES": return "Минуты DM"
		"DM_KILLS": return "Убийства в DM"
		"AIM_DUELS": return "Сыгранные дуэли AIM HUB"
		"TOP5": return "HLTV TOP 5"
		"FACEIT_WINS": return "Победы FACEIT"
	return kind

static func _ambition_outcome(ui,row: Dictionary) -> String:
	match str(row.get("outcome","")):
		"ACHIEVED": return "Достигнута"
		"RECONSIDERED": return "Пересмотрена"
		"CHANGED": return "Изменена игроком"
	return ""

static func _ambition_card(ui,parent: Control,id: String,person: Dictionary,accent: Color) -> void:
	var api = preload("res://scripts/link_profile_ambitions.gd")
	var own := id=="you"
	var owner: Dictionary
	if own:
		owner=Channels.state(ui.career)
		if LinkIdentity.player_author(owner).is_empty(): return
	else:
		if LinkIdentity.npc_identity(person,id).is_empty(): return
		owner=person.get(LinkIdentity.FIELD,{})
	var today := int(ui.career.get("day",1))
	var status_api = preload("res://scripts/link_profile_status.gd")
	var goal_evidence := api.faceit_evidence(ui.career,person,id,status_api.faceit_snapshot(ui.career))
	var current := api.view(ui.career,owner,id,today,goal_evidence)
	if not own and current.get("kind")=="FACEIT_WINS" and current.get("account_uid")!=goal_evidence.get("uid"): current={}
	var rows := api.history(owner,today,str(goal_evidence.get("uid","")))
	var card := AccountsModule._identity_card(parent,accent)
	card.name="LinkAmbitionCard"
	label(card,"Карьерная цель",22,INK)
	label(card,"Личная цель · только реальные результаты",12,MUTED)
	var calendar = preload("res://scripts/career_calendar.gd")
	if not current.is_empty():
		var tile := panel(card,Color("#151d2b"))
		var skin := style(Color("#151d2b"),accent.darkened(0.55))
		skin.border_width_left=3
		tile.get_parent().add_theme_stylebox_override("panel",skin)
		var progress := int(current["progress"])
		var target := int(current["target"])
		var achieved := progress>=target
		var tint := Color("#69d6a5") if achieved else accent
		label(tile,_ambition_label(ui,str(current["kind"])),19,tint)
		label(tile,"Цель поставлена"+" · "+calendar.date_text(int(current["started"])),12,MUTED)
		if current["kind"]=="FACEIT_WINS": label(tile,"Привязано к публичному аккаунту",12,Color("#ff864b"))
		if progress>=0:
			label(tile,"%d / %d"%[progress,target],28,tint)
			var bar := ProgressBar.new()
			bar.max_value=target
			bar.value=progress
			bar.show_percentage=false
			bar.custom_minimum_size.y=8
			var track := style(Color("#283243"),Color("#283243"))
			var fill := style(tint,tint)
			track.set_corner_radius_all(4)
			fill.set_corner_radius_all(4)
			bar.add_theme_stylebox_override("background",track)
			bar.add_theme_stylebox_override("fill",fill)
			tile.add_child(bar)
			chip(tile,"ЦЕЛЬ ДОСТИГНУТА" if achieved else "В ПРОЦЕССЕ",tint)
			label(tile,"Учитываются результаты после постановки цели.",12,MUTED)
			if not achieved and progress>0 and int(current.get("progress_day",0))>=int(current["started"]) and int(current["progress_day"])<=today and not own:
				label(tile,"Последний отмеченный прогресс"+" · "+calendar.date_text(int(current["progress_day"])),12,MUTED)
		else:
			label(tile,"Прогресс недоступен: исходный счётчик изменился.",13,MUTED)
	else:
		label(card,"Пока нет поставленной цели.",14,MUTED)
	if own:
		var kind := OptionButton.new()
		kind.name="LinkAmbitionKind"
		var kinds: Array=api.TARGETS.keys()
		if goal_evidence.is_empty(): kinds.erase("FACEIT_WINS")
		for value in kinds: kind.add_item(_ambition_label(ui,str(value)))
		input_style(kind)
		card.add_child(kind)
		var target_choice := OptionButton.new()
		target_choice.name="LinkAmbitionTarget"
		input_style(target_choice)
		card.add_child(target_choice)
		var refresh_targets := func(index: int):
			target_choice.clear()
			for amount in api.TARGETS[kinds[index]]:
				target_choice.add_item(str(amount))
				target_choice.set_item_metadata(target_choice.item_count-1,amount)
		kind.item_selected.connect(refresh_targets)
		if not current.is_empty():
			kind.select(maxi(0,kinds.find(current["kind"])))
		refresh_targets.call(kind.selected)
		if not current.is_empty():
			for i in range(target_choice.item_count):
				if int(target_choice.get_item_metadata(i))==int(current["target"]): target_choice.select(i)
		var note := label(card,"Новая цель считает только будущие результаты.",12,MUTED)
		if goal_evidence.is_empty(): label(card,"Для цели FACEIT нужен активный публично подключённый аккаунт.",12,MUTED)
		var apply := button(ui,card,"Поставить цель",func(): pass,accent)
		apply.name="LinkAmbitionApply"
		kind.item_selected.connect(func(_index: int):
			apply.set_meta("confirm",false)
			apply.text="Поставить цель")
		target_choice.item_selected.connect(func(_index: int):
			apply.set_meta("confirm",false)
			apply.text="Поставить цель")
		apply.pressed.connect(func():
			if AccountsModule._link_busy(ui) or target_choice.selected<0: return
			if not current.is_empty() and not bool(apply.get_meta("confirm",false)):
				apply.set_meta("confirm",true)
				apply.text="Подтвердить новую цель"
				return
			var latest_evidence := api.faceit_evidence(ui.career,person,id,status_api.faceit_snapshot(ui.career))
			if api.set_player(ui.career,owner,str(kinds[kind.selected]),int(target_choice.get_item_metadata(target_choice.selected)),int(ui.career.get("day",1)),latest_evidence):
				ui._save_faceit_social()
			else:
				note.text="Не удалось изменить цель. Проверь выбранные параметры."
				apply.set_meta("confirm",false)
				apply.text="Поставить цель")
	if rows.is_empty(): return
	var toggle := button(ui,card,"Архив целей"+" · "+str(rows.size()),func(): pass,accent)
	var archive := VBoxContainer.new()
	archive.add_theme_constant_override("separation",6)
	card.add_child(archive)
	archive.hide()
	toggle.pressed.connect(func():
		if archive.visible:
			archive.hide()
			toggle.text="Архив целей"+" · "+str(rows.size())
			return
		if archive.get_child_count()==0:
			for row in rows:
				var entry := panel(archive,Color("#151d2b"))
				var tint := Color("#69d6a5") if row["outcome"]=="ACHIEVED" else MUTED
				label(entry,_ambition_label(ui,str(row["kind"])),15,INK)
				label(entry,"%d / %d · "%[int(row["progress"]),int(row["target"])]+_ambition_outcome(ui,row),14,tint)
				label(entry,calendar.date_text(int(row["started"]))+" — "+calendar.date_text(int(row["ended"])),12,MUTED)
		archive.show()
		toggle.text="Свернуть архив")

static func _bio_topic_label(ui,topic: String) -> String:
	match topic:
		"WIN_MVP": return "Титул + MVP"
		"WIN": return "Победа в турнире"
		"LOSS": return "После турнира"
		"MVP": return "MVP"
		"TOP1": return "HLTV #1"
		"TOP": return "HLTV TOP 20"
		"TEAM": return "Новая команда"
		"FREE": return "Без клуба"
		"FACEIT_UP","FACEIT_DOWN","FACEIT": return "FACEIT"
		"AIM_CUP": return "Кубок AIM HUB"
		"AIM": return "AIM HUB"
		"DM": return "CYBERSHOKE"
		"PRO": return "Командная игра"
	return "Карьерные цели"

static func _bio_history_card(ui,parent: Control,id: String,person: Dictionary,public_uid: String,accent: Color) -> void:
	var status_api = preload("res://scripts/link_profile_status.gd")
	var rows := status_api.history(person,id,int(ui.career.get("day",1)),public_uid)
	if rows.is_empty(): return
	var card := AccountsModule._identity_card(parent,accent)
	card.name="LinkBioHistory"
	label(card,"История описаний",19,INK)
	label(card,"Предыдущие сохранённые статусы игрока",12,MUTED)
	var toggle := button(ui,card,"Показать архив"+" · "+str(rows.size()),func(): pass,accent)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",7)
	card.add_child(list)
	list.hide()
	toggle.pressed.connect(func():
		if list.visible:
			list.hide()
			toggle.text="Показать архив"+" · "+str(rows.size())
			return
		if list.get_child_count()==0:
			var calendar = preload("res://scripts/career_calendar.gd")
			for revision in rows:
				var topic := str(revision["topic"])
				var tint := Color("#efc36c") if topic in ["WIN","WIN_MVP","TOP1","TOP","MVP","AIM_CUP"] else Color("#ff864b") if topic.begins_with("FACEIT") else CYAN if topic=="DM" else accent
				var tile := panel(list,Color("#151d2b"))
				var skin := style(Color("#151d2b"),tint.darkened(0.65))
				skin.border_width_left=3
				tile.get_parent().add_theme_stylebox_override("panel",skin)
				label(tile,calendar.date_text(int(revision["day"])),12,MUTED)
				chip(tile,_bio_topic_label(ui,topic),tint)
				label(tile,str(revision["ru" if ui.ui_language=="ru" else "en"]),15,INK)
				var detail := str(revision.get("detail",""))
				if not detail.is_empty(): label(tile,detail,12,MUTED)
		list.show()
		toggle.text="Свернуть архив")

static func _appearance_history_card(ui,parent: Control,id: String,person: Dictionary) -> void:
	var rows := LinkIdentity.appearance_history(person,id,int(ui.career.get("day",1)))
	if rows.is_empty(): return
	var card := AccountsModule._identity_card(parent,PURPLE)
	label(card,"История оформления",19,INK)
	var toggle := button(ui,card,"Посмотреть прошлые обложки",func(): pass,PURPLE)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",7)
	card.add_child(list)
	list.hide()
	toggle.pressed.connect(func():
		if list.visible:
			list.hide()
			toggle.text="Посмотреть прошлые обложки"
			return
		if list.get_child_count()==0:
			var calendar = preload("res://scripts/career_calendar.gd")
			for revision in rows:
				var tint: Color=LINK_ACCENTS[int(revision["accent"])]
				var tile := panel(list,Color("#151d2b"))
				var art := Art.view(AccountsModule._identity_banner(int(revision["accent"]),int(revision["banner"]),int(revision["motif"])),Vector2(0,82))
				art.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
				tile.add_child(art)
				label(tile,calendar.date_text(int(revision["updated"])),13,tint)
				label(tile,"После карьерного достижения" if revision["reason"]=="AWARD" else "После перехода в команду",12,MUTED)
		list.show()
		toggle.text="Свернуть историю")
