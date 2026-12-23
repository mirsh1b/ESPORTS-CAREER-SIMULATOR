extends "res://scripts/link_sections/kit.gd"

const AccountsModule = preload("res://scripts/link_sections/accounts.gd")
const Relationships = preload("res://scripts/link_sections/relationships.gd")

static func _feed_follow_button(ui,parent: Control,id: String,accent: Color) -> void:
	var api = preload("res://scripts/link_personal_feed.gd")
	if LinkIdentity.player_author(ui.career.get("link_channels",{})).is_empty(): return
	var followed: bool = api.is_following(ui.career,id)
	var action := button(ui,parent,"В подписках" if followed else "Подписаться",func():
		if not AccountsModule._link_busy(ui) and api.toggle_follow(ui.career,id): ui._save_faceit_social(),accent,followed)
	action.name="LinkFollowProfile"
	Desk.action(action,false,"LINK" if followed else "PLUS",181)
	action.tooltip_text="Отписаться от обновлений" if followed else "Добавить публикации игрока в свою ленту"
	if not followed and api.following(ui.career).size()>=api.FOLLOW_LIMIT:
		action.disabled=true
		action.tooltip_text="Достигнут лимит подписок"

static func _wall_support_line(ui,parent: Control,post: Dictionary,id: String,tint: Color) -> void:
	var api = preload("res://scripts/link_wall_reactions.gd")
	var rows: Array = api.rows(post,id,int(ui.career.get("day",1)))
	if rows.is_empty(): return
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation",5)
	parent.add_child(line)
	label(line,"Поддержали · "+str(rows.size()),12,tint)
	for reaction in rows:
		var peer := str(reaction["id"])
		var item := button(ui,line,str(reaction["name"]),Callable(ui,"_open_link_identity").bind(peer),tint)
		item.tooltip_text="Публичная реакция в LINK"

static func _feed_event_tile(ui,parent: Control,row: Dictionary,accent: Color) -> void:
	var api = preload("res://scripts/link_personal_feed.gd")
	var calendar = preload("res://scripts/career_calendar.gd")
	var peer := str(row["id"])
	var data: Dictionary=row["payload"]
	var kind := str(row["kind"])
	var tint := Color("#efc36c") if kind=="POST" and data.get("kind")=="AWARD" else CYAN if kind=="POST" and data.get("kind")=="TEAM" else accent
	var tile := panel(parent,Color("#151d2b"))
	var skin := style(Color("#151d2b"),tint.darkened(0.65))
	skin.border_width_left=3
	var frame := tile.get_parent() as PanelContainer
	if is_instance_valid(frame): frame.add_theme_stylebox_override("panel",skin)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation",8)
	tile.add_child(head)
	head.add_child(LinkVisuals.avatar(Art.avatar(peer),40))
	var info := VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(info)
	label(info,str(row["name"]),17,INK)
	var reasons := PackedStringArray()
	for source in row["sources"]:
		reasons.append(str({"FOLLOW":"Подписка","CONTACT":"Контакт","TEAM":"Сокомандник"}.get(source,"")))
	label(info,calendar.date_text(int(row["day"]))+" · "+" / ".join(reasons),12,MUTED)
	if kind=="POST":
		chip(tile,"КАРЬЕРНОЕ ДОСТИЖЕНИЕ" if data.get("kind")=="AWARD" else "НОВАЯ КОМАНДА" if data.get("kind")=="TEAM" else "ПУБЛИКАЦИЯ",tint)
		label(tile,Relationships._wall_text(ui,data),16,INK)
		_wall_support_line(ui,tile,data,peer,tint)
		if bool(data.get("redesigned",false)): label(tile,"Также обновил оформление",12,MUTED)
	elif kind=="BIO":
		chip(tile,"ОБНОВИЛ ОПИСАНИЕ",tint)
		label(tile,str(data.get("ru" if ui.ui_language=="ru" else "en","")),16,INK)
		chip(tile,Relationships._bio_topic_label(ui,str(data.get("topic",""))),MUTED)
	elif kind=="COVER":
		chip(tile,"НОВОЕ ОФОРМЛЕНИЕ",tint)
		var art := Art.view(AccountsModule._identity_banner(int(data["accent"]),int(data["banner"]),int(data["motif"])),Vector2(0,86))
		art.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tile.add_child(art)
	var actions := HFlowContainer.new()
	tile.add_child(actions)
	button(ui,actions,"Открыть профиль",Callable(ui,"_open_link_identity").bind(peer),tint)
	if kind=="POST":
		var serial := int(data["serial"])
		var liked: bool = api.liked(ui.career,peer,serial)
		var reaction := button(ui,actions,"♥ В избранном" if liked else "♡ В избранное",func(): pass,tint,liked)
		reaction.pressed.connect(func():
			if AccountsModule._link_busy(ui): return
			if api.toggle_like(ui.career,peer,serial):
				ui._save_faceit_social())

static func _personal_feed_card(ui,parent: Control,accent: Color) -> void:
	var api = preload("res://scripts/link_personal_feed.gd")
	if LinkIdentity.player_author(ui.career.get("link_channels",{})).is_empty(): return
	var card := AccountsModule._identity_card(parent,accent)
	card.name="LinkPersonalFeed"
	label(card,"Моя лента",22,INK)
	label(card,"Публикации, описания и обложки людей, за которыми ты следишь.",13,MUTED)
	var controls := HFlowContainer.new()
	card.add_child(controls)
	var toggle := button(ui,controls,"Открыть ленту",func(): pass,accent,true)
	Desk.action(toggle,false,"EVENTS",198)
	toggle.name="LinkOpenFeed"
	var manage := button(ui,controls,"Подписки · "+str(api.following(ui.career).size())+"/"+str(api.FOLLOW_LIMIT),func(): pass,accent)
	Desk.action(manage,false,"BOOKMARK",228)
	manage.name="LinkSubscriptions"
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	card.add_child(body)
	body.hide()
	var filters := HFlowContainer.new()
	body.add_child(filters)
	var source := OptionButton.new()
	for name in ["Все источники","Подписки","Контакты","Команда"]: source.add_item(name)
	source.select(clampi(int(ui.get_meta("LinkFeedSource",0)),0,3))
	input_style(source)
	filters.add_child(source)
	var category := OptionButton.new()
	for name in ["Все события","Публикации","Описания","Оформление"]: category.add_item(name)
	category.select(clampi(int(ui.get_meta("LinkFeedKind",0)),0,3))
	input_style(category)
	filters.add_child(category)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",8)
	body.add_child(list)
	var footer := HBoxContainer.new()
	body.add_child(footer)
	var prev := button(ui,footer,"‹",func(): pass,accent)
	var counter := label(footer,"",12,MUTED)
	counter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var next := button(ui,footer,"›",func(): pass,accent)
	var cache: Array=[]
	var refresh := func():
		cache.clear()
		cache.append_array(api.feed(ui.career,["ALL","FOLLOW","CONTACT","TEAM"][source.selected],["ALL","POST","BIO","COVER"][category.selected]))
	var paint := func(page: int):
		var pages := maxi(1,ceili(float(cache.size())/6.0))
		var current := clampi(page,0,pages-1)
		ui.set_meta("LinkFeedPage",current)
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		counter.text="%d / %d · %d событий"%[current+1,pages,cache.size()]
		prev.disabled=current==0
		next.disabled=current==pages-1
		if cache.is_empty(): label(list,"Нет событий за последние 90 игровых дней. Подпишись на игроков или измени фильтры.",14,MUTED)
		for row in cache.slice(current*6,(current+1)*6): _feed_event_tile(ui,list,row,accent)
	var subscriptions := VBoxContainer.new()
	card.add_child(subscriptions)
	subscriptions.hide()
	var render_subscriptions := func():
		for child in subscriptions.get_children():
			subscriptions.remove_child(child)
			child.queue_free()
		var rows: Array = api.subscriptions(ui.career)
		if rows.is_empty(): label(subscriptions,"Пока нет подписок. Открой профиль интересующего игрока.",14,MUTED)
		for row in rows:
			var peer := str(row["id"])
			var line := HFlowContainer.new()
			subscriptions.add_child(line)
			if bool(row["active"]):
				button(ui,line,str(row["name"]),Callable(ui,"_open_link_identity").bind(peer),accent)
			else: label(line,str(row["name"])+" · архив",14,MUTED)
			button(ui,line,"Отписаться",func():
				if not AccountsModule._link_busy(ui) and api.toggle_follow(ui.career,peer): ui._save_faceit_social(),MUTED)
	toggle.pressed.connect(func():
		var opened := not body.visible
		ui.set_meta("LinkFeedOpen",opened)
		ui.set_meta("LinkFeedManage",false)
		subscriptions.hide()
		body.visible=opened
		toggle.text="Свернуть ленту" if opened else "Открыть ленту"
		if opened:
			refresh.call()
			paint.call(int(ui.get_meta("LinkFeedPage",0))))
	manage.pressed.connect(func():
		var opened := not subscriptions.visible
		ui.set_meta("LinkFeedManage",opened)
		ui.set_meta("LinkFeedOpen",false)
		body.hide()
		toggle.text="Открыть ленту"
		subscriptions.visible=opened
		if opened: render_subscriptions.call())
	source.item_selected.connect(func(index: int):
		ui.set_meta("LinkFeedSource",index)
		refresh.call()
		paint.call(0))
	category.item_selected.connect(func(index: int):
		ui.set_meta("LinkFeedKind",index)
		refresh.call()
		paint.call(0))
	prev.pressed.connect(func(): paint.call(int(ui.get_meta("LinkFeedPage",0))-1))
	next.pressed.connect(func(): paint.call(int(ui.get_meta("LinkFeedPage",0))+1))
	if bool(ui.get_meta("LinkFeedManage",false)):
		subscriptions.show()
		render_subscriptions.call()
	elif bool(ui.get_meta("LinkFeedOpen",false)):
		body.show()
		toggle.text="Свернуть ленту"
		refresh.call()
		paint.call(int(ui.get_meta("LinkFeedPage",0)))

static func _profile_wall(ui,parent: Control,id: String,person: Dictionary) -> void:
	var own := id=="you"
	var owner: Dictionary
	if own:
		owner=Channels.state(ui.career)
		if LinkIdentity.player_author(owner).is_empty(): return
	else:
		if LinkIdentity.npc_identity(person,id).is_empty(): return
		owner=person.get("link_identity",{})
	var today := int(ui.career.get("day",1))
	var card := AccountsModule._identity_card(parent,PURPLE)
	card.name="LinkProfileWall"
	label(card,"Публикации",22,INK)
	label(card,"Публичные публикации · отдельно от личной переписки",13,MUTED)
	var display_name := str(owner.get("nickname","")) if own else public_identity_name(person)
	var page_size := 8
	var rows := LinkIdentity.wall_rows(owner,today)
	var pin := int(owner.get("wall_pinned",0)) if own else 0
	if pin>0:
		for i in range(rows.size()):
			if int(rows[i]["serial"])==pin:
				var pinned: Dictionary=rows.pop_at(i)
				rows.push_front(pinned)
				break
	if own:
		var input := LineEdit.new()
		input.name="LinkWallComposer"
		input.max_length=280
		input.placeholder_text="Поделиться новостью…"
		input_style(input)
		card.add_child(input)
		var status := label(card,"",12,MUTED)
		var publish := button(ui,card,"Опубликовать",func():
			if AccountsModule._link_busy(ui): return
			if LinkIdentity.post_player(owner,input.text,int(ui.career.get("day",1))):
				input.clear()
				ui._save_faceit_social()
			else: status.text="Введите текст публикации (до 280 символов).",PURPLE,true)
		publish.name="LinkWallPublish"
	if rows.is_empty():
		label(card,"Пока нет публикаций.",14,MUTED)
		return
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",8)
	card.add_child(list)
	var footer := HBoxContainer.new()
	card.add_child(footer)
	var prev := button(ui,footer,"‹",func(): pass,PURPLE)
	var count_label := label(footer,"",12,MUTED)
	count_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	count_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var next := button(ui,footer,"›",func(): pass,PURPLE)
	var calendar = preload("res://scripts/career_calendar.gd")
	var paint := func(page: int):
		var pages := maxi(1,ceili(float(rows.size())/page_size))
		page=clampi(page,0,pages-1)
		list.set_meta("wall_page",page)
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		count_label.text="%d / %d"%[page+1,pages]
		prev.disabled=page==0
		next.disabled=page==pages-1
		for post in rows.slice(page*page_size,mini(rows.size(),(page+1)*page_size)):
			var serial := int(post["serial"])
			var tint := Color("#efc36c") if post["kind"]=="AWARD" else CYAN if post["kind"]=="TEAM" else PURPLE
			var tile := panel(list,Color("#151d2b"))
			var skin := style(Color("#151d2b"),tint.darkened(0.65))
			skin.border_width_left=3
			tile.get_parent().add_theme_stylebox_override("panel",skin)
			var head := HBoxContainer.new()
			tile.add_child(head)
			head.add_child(LinkVisuals.avatar(Art.avatar("link_player" if own else id),36))
			var info := VBoxContainer.new()
			info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			head.add_child(info)
			label(info,display_name,14,INK)
			label(info,calendar.date_text(int(post["day"])),12,MUTED)
			if serial==pin: chip(tile,"ЗАКРЕПЛЕНО",Color("#efc36c"))
			if post["kind"]=="AWARD": chip(tile,"КАРЬЕРНОЕ ДОСТИЖЕНИЕ",tint)
			elif post["kind"]=="TEAM": chip(tile,"НОВАЯ КОМАНДА",tint)
			label(tile,Relationships._wall_text(ui,post),15,INK)
			_wall_support_line(ui,tile,post,id,tint)
			if bool(post.get("redesigned",false)):
				label(tile,"Обновил оформление профиля",12,MUTED)
			if own:
				var actions := HFlowContainer.new()
				tile.add_child(actions)
				button(ui,actions,"Открепить" if serial==pin else "Закрепить",func():
					if not AccountsModule._link_busy(ui) and LinkIdentity.pin_player(owner,serial,int(ui.career.get("day",1))): ui._save_faceit_social(),PURPLE)
				var remove := button(ui,actions,"Удалить",func(): pass,RED)
				remove.pressed.connect(func():
					if AccountsModule._link_busy(ui): return
					if not bool(remove.get_meta("confirmed",false)):
						remove.set_meta("confirmed",true)
						remove.text="Подтвердить удаление"
						return
					if LinkIdentity.delete_player_post(owner,serial): ui._save_faceit_social())
	prev.pressed.connect(func(): paint.call(int(list.get_meta("wall_page",0))-1))
	next.pressed.connect(func(): paint.call(int(list.get_meta("wall_page",0))+1))
	footer.visible=rows.size()>page_size
	paint.call(0)

static func _activity_feed_row(parent: Control,event: Dictionary,art) -> void:
	var site := str(event.get("site",""))
	var tint := Color("#ff864b") if site=="faceit" else CYAN if site=="cybershoke" else PURPLE
	var row := HBoxContainer.new()
	row.custom_minimum_size.y=32
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	var badge := PanelContainer.new()
	badge.custom_minimum_size=Vector2(28,28)
	badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var badge_skin := StyleBoxFlat.new()
	badge_skin.bg_color=tint.darkened(0.82)
	badge_skin.set_corner_radius_all(6)
	badge_skin.set_content_margin_all(3)
	badge.add_theme_stylebox_override("panel",badge_skin)
	row.add_child(badge)
	var mark := TextureRect.new()
	mark.texture=art.icon(site)
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size=Vector2(22,22)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	badge.add_child(mark)
	var info := VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",0)
	row.add_child(info)
	var title := label(info,str(event.get("title","")),14,tint)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var detail := label(info,str(event.get("detail","")),12,INK)
	detail.autowrap_mode=TextServer.AUTOWRAP_OFF
	detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

static func _activity_feed(ui,parent: Control,id: String,p: Dictionary) -> void:
	var c: Dictionary=ui.career
	var today := int(c.get("day",1))
	var events: Array=[]
	var daily = preload("res://scripts/mode_daily_stats.gd")
	var dm: Dictionary=daily.report(c.get("cybershoke",{}),id,today,30)["days"]
	for key in dm:
		var entry: Dictionary=dm[key]
		var minutes := 0
		var kills := 0
		for row in entry.get("weapons",{}).values():
			if row is Array and row.size()>=4:
				minutes+=int(row[0])
				kills+=int(row[1])
		if minutes>0:
			events.append({"day":int(key),"site":"cybershoke","title":"Тренировка DM","detail":"%d мин. · %d убийств"%[minutes,kills]})
	var aim: Dictionary=daily.report(c.get("aim_hub",{}),id,today,30)["days"]
	for key in aim:
		var entry: Dictionary=aim[key]
		var played := int(entry.get("played",0))
		var wins := int(entry.get("wins",0))
		if played>0:
			events.append({"day":int(key),"site":"aim","title":"Дуэли 1×1","detail":"%d дуэлей · %d побед"%[played,wins]})
		var titles := int(entry.get("titles",0))
		if titles>0:
			events.append({"day":int(key),"site":"aim","title":"Победа в кубке","detail":"Кубки: %d"%titles})
	var histories: Array=[]
	if id=="you":
		var inventory: Dictionary=c.get("faceit_accounts",{}).get("own",{})
		for slot in inventory:
			var account: Variant=inventory[slot]
			if account is Dictionary and LinkConnections.own_public(account) and LinkConnections.own_connected(c,str(slot)):
				histories.append({"name":str(account.get("name","FACEIT")),"rows":Accounts.value(c,str(slot),"history",[])})
	elif LinkConnections.public_npc(c,p):
		histories.append({"name":str(p.get("name","FACEIT")),"rows":p.get("history",[])})
	for account in histories:
		if not account["rows"] is Array: continue
		var by_day := {}
		for raw in account["rows"]:
			if not raw is Dictionary or not raw.get("won") is bool or bool(raw.get("generated_history",false)) or raw.has("prehistory_id"): continue
			var day := int(raw.get("day",0))
			if day<maxi(1,today-29) or day>today: continue
			var item: Array=by_day.get(day,[0,0])
			item[0]+=1
			item[1]+=int(raw["won"])
			by_day[day]=item
		for day in by_day:
			var item: Array=by_day[day]
			events.append({"day":day,"site":"faceit","title":"Матчи FACEIT","detail":str(account["name"])+" · "+"%d матч. · %d побед"%[item[0],item[1]]})
	events.sort_custom(func(a: Dictionary,b: Dictionary): return int(a["day"])>int(b["day"]) if a["day"]!=b["day"] else str(a["site"])+str(a["title"])<str(b["site"])+str(b["title"]))
	var card := AccountsModule._identity_card(parent,PURPLE)
	card.name="LinkActivityFeed"
	label(card,"Лента активности",22,INK)
	label(card,"Последние 30 игровых дней · публичные записи",12,MUTED)
	if events.is_empty():
		label(card,"Пока нет доступных событий.",14,MUTED)
		return
	var day_groups: Array=[]
	for event in events:
		var event_day := int(event["day"])
		if day_groups.is_empty() or int(day_groups[day_groups.size()-1]["day"])!=event_day:
			day_groups.append({"day":event_day,"events":[]})
		var current_group: Dictionary=day_groups[day_groups.size()-1]
		var grouped_events: Array=current_group["events"]
		grouped_events.append(event)
		current_group["events"]=grouped_events
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",8)
	card.add_child(list)
	var art = preload("res://scripts/browser_site_art.gd")
	var calendar = preload("res://scripts/career_calendar.gd")
	var expanded_key := "LinkActivityFeedExpanded_"+id
	var more := Button.new()
	more.name="LinkActivityFeedMore"
	more.flat=true
	more.custom_minimum_size.y=28
	more.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	more.add_theme_font_size_override("font_size",12)
	more.add_theme_color_override("font_color",PURPLE)
	more.add_theme_color_override("font_hover_color",INK)
	more.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	more.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
	more.add_theme_stylebox_override("pressed",StyleBoxEmpty.new())
	card.add_child(more)
	var paint := func():
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		var expanded := bool(ui.get_meta(expanded_key,false))
		var shown := events.size() if expanded else mini(12,events.size())
		var remaining := shown
		for day_group in day_groups:
			if remaining<=0: break
			var block := VBoxContainer.new()
			block.add_theme_constant_override("separation",3)
			list.add_child(block)
			var heading := HBoxContainer.new()
			heading.add_theme_constant_override("separation",8)
			block.add_child(heading)
			Desk.line(heading,calendar.date_text(int(day_group["day"])),15,Desk.DIM,false)
			var rule := ColorRect.new()
			rule.color=Color("#283246")
			rule.custom_minimum_size=Vector2(0,1)
			rule.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			rule.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
			heading.add_child(rule)
			for event in day_group["events"]:
				if remaining<=0: break
				_activity_feed_row(block,event,art)
				remaining-=1
		if events.size()>12:
			more.visible=true
			if expanded:
				more.text="Свернуть историю"
			else:
				more.text="Показать всё · %d"%[events.size()]
		else:
			more.visible=false
	more.pressed.connect(func():
		ui.set_meta(expanded_key,not bool(ui.get_meta(expanded_key,false)))
		paint.call())
	paint.call()
