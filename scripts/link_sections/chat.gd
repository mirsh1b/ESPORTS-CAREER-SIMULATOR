extends "res://scripts/link_sections/kit.gd"

static func profile(ui, parent: Control, p: Dictionary, detail: String) -> void:
	var id := str(p.get("id",""))
	if id.is_empty(): return
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",9)
	var portrait := PanelContainer.new()
	portrait.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var portrait_style := style(Color("#242836"),Color("#3a4050"))
	portrait_style.content_margin_left=2
	portrait_style.content_margin_right=2
	portrait_style.content_margin_top=2
	portrait_style.content_margin_bottom=2
	portrait.add_theme_stylebox_override("panel",portrait_style)
	row.add_child(portrait)
	portrait.add_child(LinkVisuals.avatar(Art.account_avatar(ui.career,id),44))
	var info := VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var b := button(ui,info,str(p.get("name",id)),Callable(ui,"_open_profile").bind(id,"FACEIT"),CYAN)
	b.custom_minimum_size.y=24
	b.add_theme_font_override("font",heading_font())
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover",style(Color("#283345"),CYAN))
	ClubBadge.attach_current(ui,b,id)
	label(info,detail,12,MUTED)

static func emblem(parent: Control, initials: String, tint: Color, extent: int = 42) -> void:
	var frame := PanelContainer.new()
	frame.custom_minimum_size=Vector2(extent,extent)
	frame.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var skin := Studio.surface(tint,tint.darkened(0.78),true)
	skin.set_corner_radius_all(10)
	skin.content_margin_left=0
	skin.content_margin_right=0
	skin.content_margin_top=0
	skin.content_margin_bottom=0
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	var mark := label(frame,initials,16,tint)
	mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE

static func server_card(ui, parent: Control, name: String, count: int, selected: bool, action: Callable) -> Button:
	var color := [PURPLE,CYAN,Color("#e1a86c")][posmod(Rules.COMMUNITIES.find(name),3)] as Color
	var b := button(ui,parent,"",action,color,selected)
	b.custom_minimum_size.y=72
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal",Desk.box(Desk.LIFT if selected else Desk.WELL,color.darkened(0.35) if selected else Desk.LINE))
	b.tooltip_text=name
	var inset := MarginContainer.new()
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: inset.add_theme_constant_override("margin_"+edge,7)
	var row := HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",9)
	inset.add_child(row)
	var initials := ""
	for word in name.split(" ",false): initials+=word.left(1)
	emblem(row,initials.left(3),color,40)
	var copy := VBoxContainer.new()
	copy.mouse_filter=Control.MOUSE_FILTER_IGNORE
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	copy.add_theme_constant_override("separation",2)
	row.add_child(copy)
	copy.add_child(LinkVisuals.contact_label(name,17,INK))
	copy.add_child(LinkVisuals.contact_label("Участники: %d"%count,14,Desk.DIM))
	return b

static func classic(ui, parent: Control, _s: Dictionary) -> void:
	var inbox = preload("res://scripts/link_private_inbox.gd")
	var s: Dictionary=inbox.existing_state(ui.career)
	var row := columns(ui,parent)
	row.name="LinkClassicWorkspace"
	row.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var viewport := ui.page_scroll as ScrollContainer
	var fit := func():
		if not is_instance_valid(row) or row.is_queued_for_deletion(): return
		row.custom_minimum_size.y=0.0 if row.vertical else maxf(0.0,viewport.size.y-32.0)
	viewport.resized.connect(fit)
	row.tree_exiting.connect(func():
		if is_instance_valid(viewport) and viewport.resized.is_connected(fit): viewport.resized.disconnect(fit),CONNECT_ONE_SHOT)
	fit.call_deferred()
	var servers:=Desk.card(row,0.68,Desk.SURFACE,14)
	label(servers,"LINK Classic",24)
	label(servers,"СООБЩЕСТВА",13,Desk.DIM)
	var selected := str(ui.get_meta("LinkClassicServer",""))
	if not selected in Rules.COMMUNITIES: selected=Rules.COMMUNITIES[0]
	var groups := {}
	for name in Rules.COMMUNITIES: groups[name]=[]
	for p in ui.career.get("faceit_players",[]):
		if not p is Dictionary: continue
		var author := LinkIdentity.npc_author(str(p.get("id","")),p)
		if not author.is_empty(): groups[Rules.community_for(str(author["id"]))].append(author)
	for name in Rules.COMMUNITIES:
		var b := server_card(ui,servers,name,groups[name].size(),name==selected,func(): ui.set_meta("LinkClassicServer",name); ui._set_social_tab("COMMUNITY"))
		b.name="LinkCommunity_"+name.replace(" ","_")
	var channel := clampi(int(ui.get_meta("LinkClassicChannel",0)),0,3)
	divider(servers)
	label(servers,"КАНАЛЫ",13,Desk.DIM)
	var names := ["Общий чат","Правила","Поиск пати","Квалификация"]
	for i in range(4):
		var channel_button := button(ui,servers,names[i],func(): ui.set_meta("LinkClassicChannel",i); ui._set_social_tab("COMMUNITY"),PURPLE,channel==i)
		channel_button.name="LinkChannel%d"%i
		Desk.action(channel_button,false,["COMMUNITY","GUIDE","LFG","AWARDS"][i],0,channel!=i)
		channel_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		if i==channel: channel_button.add_theme_stylebox_override("normal",Desk.box(Color("#3a304f"),Color("#635080")))
		if channel!=i: channel_button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	var body:=Desk.card(row,1.96,Desk.WELL)
	var channel_header := HBoxContainer.new()
	body.add_child(channel_header)
	Desk.glyph(channel_header,"COMMUNITY",26)
	var heading := label(channel_header,names[channel],23)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Desk.line(channel_header,selected,16,Desk.ACCENT,false)
	var registered: bool=Channels.state(ui.career)["registered"]
	var joined: bool=Channels.member(ui.career,selected)
	var membership := HBoxContainer.new()
	body.add_child(membership)
	var membership_label:=label(membership,"Ты в сообществе" if joined else "Открытое сообщество LINK",16,Desk.MINT if joined else Desk.DIM)
	membership_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	membership_label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var join := button(ui,membership,"Покинуть сообщество" if joined else "Вступить в сообщество",func():
		if Channels.set_membership(ui.career,selected,not joined): ui._save_faceit_social(),PURPLE,true)
	join.name="LinkCommunityJoin"
	join.size_flags_horizontal=Control.SIZE_SHRINK_END
	Desk.action(join,not joined and registered,"" if joined else "PLUS",252)
	join.disabled=join.disabled or not registered
	if not registered:
		Desk.action(button(ui,body,"Создать профиль LINK",Callable(ui,"_set_social_tab").bind("LINK_PROFILE"),PURPLE,true),true,"LINK_PROFILE")
	match channel:
		1:
			label(body,"Правила сообщества",23,Desk.ACCENT)
			label(body,"Учитывай расписание игроков и дождись ответа на приглашение. Жалобы на матчи рассматриваются в FACEIT.",15)
		2:
			label(body,"Найти напарников",23,Desk.ACCENT)
			label(body,"Подбери группу по уровню и размеру пати. Поиск откроется в FACEIT.",16,Desk.DIM)
			Desk.action(button(ui,body,"Открыть поиск пати FACEIT ↗",Callable(ui,"_open_faceit_social").bind("LFG"),RED,true),true,"LFG")
		3:
			label(body,"Квалификация FACEIT",23,Desk.ACCENT)
			label(body,"Участие, рейтинг и попытки принадлежат выбранному аккаунту FACEIT. Членство в LINK не даёт квалификацию.",15,MUTED)
			button(ui,body,"Открыть сообщества FACEIT ↗",Callable(ui,"_open_faceit_social").bind("COMMUNITY"),CYAN,true)
		_:
			general(ui,body,s,selected,joined)
	var members:=Desk.card(row,0.82,Desk.SURFACE,14)
	var members_title := HBoxContainer.new()
	members.add_child(members_title)
	label(members_title,"Участники",22).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Desk.line(members_title,str(groups[selected].size()),16,Desk.DIM,false)
	divider(members)
	var ranked: Array=[]
	var counts := [0,0,0,0,0,0]
	for person in groups[selected]:
		var id := str(person["id"])
		if id in s.get("blocked",[]) or id in s.get("muted",[]): continue
		var status: String=inbox.presence(ui.career,id)
		var category := _classic_presence_category(status)
		counts[0]+=1
		counts[category]+=1
		ranked.append({"id":id,"name":str(person["name"]),"status":status,"category":category})
	ranked.sort_custom(func(a,b):
		if a["category"]!=b["category"]: return a["category"]<b["category"]
		var order := str(a["name"]).naturalnocasecmp_to(str(b["name"]))
		return order<0 if order!=0 else str(a["id"])<str(b["id"]))
	var filter := OptionButton.new()
	filter.name="LinkMemberFilter"
	filter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	input_style(filter)
	filter.add_theme_font_size_override("font_size",16)
	var captions := ["Все","В сети","В матчах","Тренируются","Заняты","Не в сети"]
	for i in range(captions.size()): filter.add_item("%s · %d"%[captions[i],counts[i]])
	filter.select(clampi(int(ui.get_meta("LinkMemberFilter",0)),0,5))
	members.add_child(filter)
	var search:=Desk.search(members,"LinkMemberSearch","Поиск по нику")
	search.text=str(ui.get_meta("LinkMemberSearch",""))
	var scroll := ScrollContainer.new()
	scroll.name="LinkMemberScroll"
	scroll.custom_minimum_size.y=180
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	members.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",4)
	scroll.add_child(list)
	var pager := HBoxContainer.new()
	members.add_child(pager)
	var prev := Button.new()
	prev.text="‹"
	prev.custom_minimum_size=Vector2(36,32)
	pager.add_child(prev)
	var summary := label(pager,"",15,Desk.DIM)
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var next := Button.new()
	next.text="›"
	next.custom_minimum_size=Vector2(36,32)
	pager.add_child(next)
	Desk.action(prev,false,"",46)
	Desk.action(next,false,"",46)
	var paging:={"page":int(ui.get_meta("LinkClassicPage",0)) if str(ui.get_meta("LinkClassicPageGroup",""))==selected else 0}
	var render := func():
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		var matches: Array=[]
		var query := search.text.strip_edges().to_lower()
		for person in ranked:
			if filter.selected!=0 and int(person["category"])!=filter.selected: continue
			if not query.is_empty() and not str(person["name"]).to_lower().contains(query): continue
			matches.append(person)
		var pages := maxi(1,ceili(float(matches.size())/40.0))
		paging["page"]=clampi(int(paging["page"]),0,pages-1)
		ui.set_meta("LinkClassicPage",paging["page"])
		ui.set_meta("LinkClassicPageGroup",selected)
		var first := int(paging["page"])*40
		var last := mini(first+40,matches.size())
		for person in matches.slice(first,last):
			_classic_member_row(ui,list,person)
		if matches.is_empty(): label(list,"Нет участников по выбранным условиям.",13,MUTED)
		summary.text="%d–%d / %d"%[first+1 if last>0 else 0,last,matches.size()]
		prev.disabled=int(paging["page"])==0
		next.disabled=int(paging["page"])>=pages-1
		scroll.set_deferred("scroll_vertical",0)
	filter.item_selected.connect(func(index):
		ui.set_meta("LinkMemberFilter",index)
		paging["page"]=0
		render.call())
	search.text_changed.connect(func(value):
		ui.set_meta("LinkMemberSearch",value)
		paging["page"]=0
		render.call())
	prev.pressed.connect(func(): paging["page"]=int(paging["page"])-1; render.call())
	next.pressed.connect(func(): paging["page"]=int(paging["page"])+1; render.call())
	render.call()

static func _classic_presence_category(status: String) -> int:
	match status:
		"ONLINE": return 1
		"IN MATCH","IN TOURNAMENT": return 2
		"TRAINING","TEAM PRACTICE","DEATHMATCH","AIM DUEL": return 3
		"OFFLINE","SLEEPING","RETIRED": return 5
		_: return 4

static func _classic_member_row(ui,parent: Control,person: Dictionary) -> void:
	var id := str(person["id"])
	var tint: Color=[MUTED,Color("#65d6a0"),Color("#f0af65"),CYAN,PURPLE,MUTED][int(person["category"])]
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",8)
	parent.add_child(line)
	line.add_child(LinkVisuals.avatar(Art.avatar(id),42,tint))
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation",0)
	line.add_child(copy)
	var nick := button(ui,copy,str(person["name"]),Callable(ui,"_open_link_identity").bind(id),tint)
	nick.custom_minimum_size.y=25
	nick.add_theme_font_size_override("font_size",16)
	nick.clip_text=true
	nick.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	nick.add_theme_stylebox_override("hover",style(Color("#283345"),tint))
	nick.tooltip_text=str(person["name"])
	Desk.line(copy,ui._t(str(person["status"])),13,tint)
	if ui.career.get("link_channels",{}).get("registered",false):
		var message:=button(ui,line,"",Callable(ui,"_open_link_dm").bind(id),Desk.ACCENT)
		message.size_flags_horizontal=Control.SIZE_SHRINK_END
		message.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		Desk.action(message,false,"MESSAGES",45,true)
		message.tooltip_text="Написать в LINK · "+str(person["name"])

# The post already carries the archive key allocated at real match settlement.
# Never infer a different match from the same map or score.
static func message_body(ui, parent: Control, msg: Dictionary) -> void:
	var message := Channels.message(msg,ui.ui_language)
	var key := str(msg.get("match_id",""))
	var id := str(msg.get("id",""))
	var split := message.find(" · ")
	if key.is_empty() or id.is_empty() or split<0 or msg.get("kind","")!="NPC":
		label(parent,message,17)
		return
	var caption := message.left(split)
	var card: Dictionary = ui.career.get("profile_match_archive",{}).get("maps",{}).get(key,{})
	var participant: Dictionary = {}
	for row in card.get("scoreboard",[]):
		if row is Dictionary and str(row.get("id",""))==id:
			participant=row
			break
	if participant.is_empty() or int(participant.get("team",-1)) not in [0,1]:
		label(parent,message,17)
		return
	var side := int(participant["team"])
	var own := int(card.get("our_score",-1) if side==0 else card.get("enemy_score",-1))
	var enemy := int(card.get("enemy_score",-1) if side==0 else card.get("our_score",-1))
	var map_name := str(card.get("map",""))
	if own<0 or enemy<0 or map_name.is_empty() or caption!="%s %d:%d"%[map_name,own,enemy]:
		label(parent,message,17)
		return
	var tint := CYAN if own>enemy else RED if own<enemy else PURPLE
	var entry := participant.duplicate()
	entry.merge({"profile_match_id":key,"map":map_name,"score":"%d:%d"%[own,enemy],"day":card.get("day",0),"won":own>enemy},true)
	var profile := {"id":id,"name":str(msg.get("name",id))}
	var link := button(ui,parent,"",func():
		load("res://scripts/profile_match_details_ui.gd").open(ui,profile,entry,card),tint)
	link.name="LinkMatch_"+key
	link.size_flags_horizontal=Control.SIZE_FILL
	link.custom_minimum_size.y=58
	link.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	link.tooltip_text="Открыть реальный матч и статистику игроков"
	for state_name in ["normal","hover","pressed","hover_pressed","focus"]:
		var skin := style(Color("#131b2a") if state_name=="normal" else Color("#202b3d"),tint.darkened(0.55) if state_name=="normal" else tint)
		skin.border_width_left=3
		if state_name=="focus": skin.draw_center=false
		link.add_theme_stylebox_override(state_name,skin)
	var inset := MarginContainer.new()
	link.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]: inset.add_theme_constant_override("margin_"+edge,10)
	for edge in ["top","bottom"]: inset.add_theme_constant_override("margin_"+edge,6)
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation",10)
	inset.add_child(content)
	var art := Art.view(Art.map_art(map_name),Vector2(70,42))
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	content.add_child(art)
	var info := VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation",2)
	content.add_child(info)
	var map_label := label(info,map_name.to_upper()+"  ·  FACEIT",12,MUTED)
	map_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	map_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var outcome := "ПОБЕДА" if own>enemy else "ПОРАЖЕНИЕ" if own<enemy else "НИЧЬЯ"
	label(info,outcome,12,tint).autowrap_mode=TextServer.AUTOWRAP_OFF
	var score := label(content,"%d : %d"%[own,enemy],22,INK)
	score.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	score.autowrap_mode=TextServer.AUTOWRAP_OFF
	var arrow := label(content,"›",24,tint)
	arrow.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_pass_match_content(inset)
	link.mouse_entered.connect(func(): _animate_match_link(link,Color.WHITE))
	link.mouse_exited.connect(func(): _animate_match_link(link,Color(0.90,0.92,0.96)))
	link.button_down.connect(func(): _animate_match_link(link,Color(0.78,0.82,0.92)))
	link.button_up.connect(func(): _animate_match_link(link,Color.WHITE))
	link.modulate=Color(0.90,0.92,0.96)
	label(parent,message.substr(split+3),17)

static func _pass_match_content(node: Control) -> void:
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control: _pass_match_content(child)

# Save the viewport only while browsing away; new posts still follow the tail.
static func remember_chat_scroll(ui, scroll: ScrollContainer, key: String) -> void:
	var positions: Dictionary=ui.get_meta("LinkChatScrollPositions",{})
	var bar := scroll.get_v_scroll_bar()
	var target := int(positions.get(key,-1))
	bar.changed.connect(func():
		scroll.set_deferred("scroll_vertical",int(bar.max_value) if target<0 else target),CONNECT_ONE_SHOT)
	bar.value_changed.connect(func(value):
		var saved: Dictionary=ui.get_meta("LinkChatScrollPositions",{})
		saved[key]=-1 if value>=bar.max_value-bar.page-8.0 else int(value)
		ui.set_meta("LinkChatScrollPositions",saved))

static func _animate_match_link(link: Button, target: Color) -> void:
	if link.has_meta("LinkHoverTween"):
		var previous: Tween = link.get_meta("LinkHoverTween")
		if previous!=null and previous.is_valid(): previous.kill()
	var tween := link.create_tween()
	link.set_meta("LinkHoverTween",tween)
	tween.tween_property(link,"modulate",target,0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

static func general(ui, body: Control, s: Dictionary, group: String, joined: bool) -> void:
	divider(body)
	var scroll := ScrollContainer.new()
	scroll.name="LinkPublicHistory"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y=180
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var history := VBoxContainer.new()
	history.add_theme_constant_override("separation",10)
	history.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(history)
	var rows: Array=[]
	var private_social: Dictionary=load("res://scripts/link_private_inbox.gd").existing_state(ui.career)
	var new_count:=label(body,"Новых: %d"%Channels.unread(ui.career,group),14,Desk.ACCENT)
	new_count.visible=Channels.unread(ui.career,group)>0
	var observer=load("res://scripts/chat_read_visibility.gd").attach(ui,history,func(serials: Array) -> Dictionary:
		var changed:=Channels.mark_visible(ui.career,group,serials,int(load("res://scripts/chat_read_visibility.gd").stamp(ui.career)))
		new_count.text="Новых: %d"%Channels.unread(ui.career,group)
		new_count.visible=Channels.unread(ui.career,group)>0
		return {"changed":changed,"confirmed":load("res://scripts/chat_read_visibility.gd").confirmed(Channels.posts(ui.career,group),serials,"public_seq",func(row): return bool(row.get("player_seen",false)))})
	for msg in Channels.identify_posts(ui.career,group):
		if not msg is Dictionary: continue
		var id := str(msg.get("id",""))
		if id!="you" and (id in private_social.get("blocked",[]) or id in private_social.get("muted",[])): continue
		var row := HBoxContainer.new()
		history.add_child(row)
		row.add_child(Desk.portrait(ui.career,id,44))
		var bubble:=Desk.card(row,1.0,Color("#392d52") if id=="you" else Desk.LIFT,12)
		bubble.add_theme_constant_override("separation",6)
		var timestamp:=Desk.sent_at(msg.get("at"))
		var heading := HBoxContainer.new()
		bubble.add_child(heading)
		heading.add_child(ui._nickname_button(id,str(msg.get("name","")),16,Desk.ACCENT if id=="you" else Desk.MINT))
		if not timestamp.is_empty(): Desk.line(heading,timestamp,14,Desk.DIM,false)
		message_body(ui,bubble,msg)
		if id!="you" and not bool(msg.get("player_seen",false)): observer.watch(bubble,int(msg.get("public_seq",0)),bubble)
		rows.append({"node":row,"text":(str(msg.get("name",""))+" "+Channels.message(msg,ui.ui_language)).to_lower()})
	if rows.is_empty():
		label(history,"Начало истории канала",20,PURPLE)
		label(history,"Напиши первым." if joined else "Вступи в сообщество, чтобы написать первым.",16,Desk.DIM)
	observer.navigation(body,scroll)
	var search:=Desk.search(body,"LinkClassicHistorySearch","Найти в чате")
	var empty:=label(history,"В истории нет совпадений.",16,Desk.DIM)
	empty.hide()
	search.text_changed.connect(func(value: String):
		var query:=value.strip_edges().to_lower()
		var hits:=0
		for entry in rows:
			entry["node"].visible=query.is_empty() or str(entry["text"]).contains(query)
			if entry["node"].visible: hits+=1
		empty.visible=hits==0 and not query.is_empty() and not rows.is_empty())
	Desk.chat_tools(observer,search)
	remember_chat_scroll(ui,scroll,"public:"+group)
	var composer := HBoxContainer.new()
	body.add_child(composer)
	var input := LineEdit.new()
	input.name="LinkPublicInput"
	input.placeholder_text="Написать в #общий…" if joined else "Вступи в сообщество, чтобы писать"
	input.max_length=300
	input_style(input)
	input.editable=joined and bool(Channels.state(ui.career)["registered"]) and not ui.match_busy and not ui.activity_busy and not ui.planner_running
	input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	input.add_theme_font_size_override("font_size",17)
	input.add_theme_stylebox_override("normal",Desk.box(Desk.BG,Desk.LINE))
	input.add_theme_stylebox_override("focus",Desk.box(Desk.BG,Desk.ACCENT))
	input.custom_minimum_size.y=42
	composer.add_child(input)
	var submit := func():
		if not input.editable or ui.match_busy or ui.activity_busy or ui.planner_running: return
		if Channels.post(ui.career,group,input.text): ui._save_faceit_social()
	var send:=button(ui,composer,"Отправить",submit,PURPLE,true)
	send.name="LinkPublicSend"
	Desk.action(send,true,"SEND",160)
	send.size_flags_horizontal=Control.SIZE_SHRINK_END
	send.disabled=not input.editable or input.text.strip_edges().is_empty()
	input.text_changed.connect(func(value): send.disabled=not input.editable or str(value).strip_edges().is_empty())
	input.text_submitted.connect(func(_value): submit.call())
