extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")

const ClubNames = preload("res://scripts/game_data.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const DisclosureMemory = preload("res://scripts/identity_disclosure_memory.gd")
const LinkIdentity = preload("res://scripts/identity_link.gd")
const Occupations = preload("res://scripts/link_occupations.gd")

const Rules = preload("res://scripts/faceit_rules.gd")
const World = preload("res://scripts/faceit_world.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Sessions = preload("res://scripts/party_sessions.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Contract = preload("res://scripts/career_contract_data.gd")
const Channels = preload("res://scripts/link_channel_store.gd")
const LinkVisuals = preload("res://scripts/link_visuals.gd")
const Studio = preload("res://scripts/studio_art.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const RoleUI = preload("res://scripts/role_choice.gd")
const CareerMail = preload("res://scripts/player_mail.gd")
const Desk = preload("res://scripts/link_workspace_ui.gd")
const PURPLE := Color("#a890ff")
const CYAN := Color("#56dce2")
const RED := Color("#ee718b")
const MUTED := Color("#a3aec5")
const INK := Color("#e9edf7")

static func loc(_ui, ru: String, _en: String) -> String:
	return ru

static func style(bg: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.content_margin_left=12
	s.content_margin_right=12
	s.content_margin_top=9
	s.content_margin_bottom=9
	return s

static func label(parent: Control, value: String, size: int=14, color: Color=INK, bold: bool=false) -> Label:
	var l := Label.new()
	l.text=value
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",size)
	if size>=16 or bold: l.add_theme_font_override("font",heading_font(parent.get_theme_default_font()))
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

static var _heading: FontVariation
static func heading_font(base: Font = null) -> FontVariation:
	if base==null: base=ThemeDB.fallback_font
	if _heading==null or _heading.base_font!=base:
		_heading=FontVariation.new()
		_heading.base_font=base
		_heading.variation_embolden=0.55
	return _heading

static func chip(parent: Control, value: String, tint: Color=MUTED) -> void:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var box := style(tint.darkened(0.86),tint.darkened(0.60))
	box.content_margin_left=8
	box.content_margin_right=8
	box.content_margin_top=3
	box.content_margin_bottom=3
	box.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel",box)
	parent.add_child(frame)
	label(frame,value,12,tint).autowrap_mode=TextServer.AUTOWRAP_OFF

static func divider(parent: Control) -> void:
	var sep := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color=Color("#2b2e3b")
	line.thickness=1
	sep.add_theme_stylebox_override("separator",line)
	sep.add_theme_constant_override("separation",10)
	parent.add_child(sep)

static func input_style(control: Control) -> void:
	control.custom_minimum_size.y=38
	control.add_theme_font_size_override("font_size",14)
	control.add_theme_stylebox_override("normal",style(Color("#191c28"),Color("#343847")))
	control.add_theme_stylebox_override("focus",style(Color("#1b1f2c"),PURPLE))

static func role_color(role: String) -> Color:
	match role.to_upper():
		"AWP", "AWPER": return PURPLE
		"IGL": return CYAN
		"SUPPORT": return Color("#9dcc9a")
		"ENTRY": return Color("#efad89")
		_: return Color("#d9c17b")

static func slots(parent: Control, count: int, accent: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	parent.add_child(row)
	for i in range(Rules.MAX_PARTY_SIZE):
		var slot := Panel.new()
		slot.custom_minimum_size=Vector2(12,7)
		var tone := accent if i<count else Color("#353847")
		var skin := StyleBoxFlat.new()
		skin.bg_color=tone
		skin.set_corner_radius_all(3)
		slot.add_theme_stylebox_override("panel",skin)
		row.add_child(slot)
	label(row,"%d/%d"%[count,Rules.MAX_PARTY_SIZE],12,MUTED)

static func panel(parent: Control, bg: Color=Color("#121722"), ratio: float=1.0) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio=ratio
	if parent is BoxContainer and not parent.vertical: p.size_flags_vertical=Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel",style(bg,Color("#2b3345")))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	p.add_child(v)
	return v

static func button(ui, parent: Control, value: String, action: Callable, accent: Color, active: bool=false) -> Button:
	var b: Button=ui._button(value,action,false)
	b.custom_minimum_size.y=36
	b.add_theme_font_size_override("font_size",14)
	if parent is HBoxContainer: b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_stylebox_override("normal",style(accent.darkened(0.64) if active else Color("#1a1d29"),accent.darkened(0.28) if active else Color("#303443")))
	b.add_theme_stylebox_override("hover",style(accent.darkened(0.48) if active else Color("#272b3b"),accent))
	var pressed := style(accent.darkened(0.55),accent)
	b.add_theme_stylebox_override("pressed",pressed)
	b.add_theme_stylebox_override("hover_pressed",pressed)
	b.add_theme_stylebox_override("disabled",style(Color("#181a24"),Color("#292d3b")))
	b.add_theme_stylebox_override("focus",style(Color(0,0,0,0),accent))
	b.add_theme_color_override("font_color",INK)
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",INK)
	b.add_theme_color_override("font_hover_pressed_color",INK)
	b.add_theme_color_override("font_focus_color",INK)
	b.add_theme_color_override("font_disabled_color",MUTED.darkened(0.15))
	b.disabled=ui.match_busy or ui.activity_busy or ui.planner_running
	parent.add_child(b)
	return b

# BoxContainer supports changing orientation without recreating its children.
# React to the actual scroll viewport, not a stale construction-time width.
static func _responsive_columns(ui,parent: Control,width_threshold: float,gap: int) -> BoxContainer:
	var box := BoxContainer.new()
	box.vertical=ui.page_scroll.size.x<width_threshold
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	var viewport := ui.page_scroll as ScrollContainer
	var update := func():
		if not is_instance_valid(box) or box.is_queued_for_deletion() or not is_instance_valid(viewport): return
		var vertical := viewport.size.x<width_threshold
		if box.vertical!=vertical: box.vertical=vertical
	viewport.resized.connect(update)
	box.tree_exiting.connect(func():
		if is_instance_valid(viewport) and viewport.resized.is_connected(update): viewport.resized.disconnect(update),CONNECT_ONE_SHOT)
	return box

static func columns(ui, parent: Control) -> BoxContainer:
	return _responsive_columns(ui,parent,1180.0,10)

# Width is measured against the containing card, not the grid itself.
static func _responsive_grid(parent: Control,grid: GridContainer,wide: int,narrow: int,threshold: float) -> void:
	var update := func():
		if not is_instance_valid(grid) or grid.is_queued_for_deletion(): return
		var desired := wide if parent.size.x>=threshold else narrow
		if grid.columns!=desired: grid.columns=desired
	parent.resized.connect(update)
	update.call_deferred()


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

# LINK connections stay private until the owner explicitly publishes them.
# Store the UID marker on the existing owned inventory row. Sale/deletion
# removes that row; Trade._put creates a new row without this marker.
const LINK_ACCENTS := [Color("#ac92ff"),Color("#55e0da"),Color("#f5a46f"),Color("#ed8ebf"),Color("#79b5e8"),Color("#90d399"),Color("#efc36c"),Color("#c1cbd9")]
const LINK_COVER_COUNT := 6
const LINK_MOTIF_COUNT := 5
const LINK_BANNER_CACHE_LIMIT := 24
static var _identity_banners: Dictionary={}

static func _link_busy(ui) -> bool:
	return ui._faceit_account_busy()

static func _link_eligible(c: Dictionary,slot: String) -> bool:
	var account: Variant=Accounts.state(c)["own"].get(slot)
	return account is Dictionary and account.get("account_uid") is String and LinkConnections.eligible(c,"you",slot,account["account_uid"])

static func _link_connected(c: Dictionary,slot: String) -> bool:
	Accounts.state(c)
	return LinkConnections.own_connected(c,slot)

static func _link_change(ui,slot: String,expected_uid: String,connect: bool) -> void:
	if _link_busy(ui): return
	var c: Dictionary=ui.career
	Accounts.state(c)
	if connect and not ui._faceit_can_resume(): return
	if LinkConnections.change_own(c,slot,expected_uid,"CONNECT" if connect else "DISCONNECT"):
		ui.social_notice=""
		ui._save_faceit_social()
	elif not connect and LinkConnections.pro_member(c,"you"):
		ui.social_notice="Пока действует профессиональный контракт или ожидается уже принятый переход, нужно оставить хотя бы одну привязку FACEIT к LINK."
		ui._show_page("SOCIAL")

static func _link_publish(ui,slot: String,expected_uid: String,publish: bool) -> void:
	if _link_busy(ui): return
	var c: Dictionary=ui.career
	Accounts.state(c)
	if publish and not ui._faceit_can_resume(): return
	if LinkConnections.change_own(c,slot,expected_uid,"PUBLISH" if publish else "HIDE"):
		ui._save_faceit_social()

static func faceit_connection(c: Dictionary,profile: Dictionary,verification: Variant=null) -> bool:
	Accounts.state(c)
	return LinkConnections.visible(c,profile,"you",verification)

static func _identity_banner(index: int,design: int=0,motif: int=0) -> Texture2D:
	index=clampi(index,0,LINK_ACCENTS.size()-1)
	design=clampi(design,0,LINK_COVER_COUNT-1)
	motif=clampi(motif,0,LINK_MOTIF_COUNT-1)
	var key:=(index*LINK_COVER_COUNT+design)*LINK_MOTIF_COUNT+motif
	if _identity_banners.has(key): return _identity_banners[key]
	var hex: String=Color(LINK_ACCENTS[index]).to_html(false)
	var svg: String='<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="180" viewBox="0 0 1000 180"><defs><linearGradient id="g"><stop stop-color="#131a31"/><stop offset="1" stop-color="#'+hex+'" stop-opacity=".48"/></linearGradient><pattern id="grid" width="36" height="36" patternUnits="userSpaceOnUse"><path d="M36 0H0V36" fill="none" stroke="#'+hex+'" stroke-opacity=".12"/></pattern></defs><rect width="1000" height="180" fill="#121726"/><rect width="1000" height="180" fill="url(#g)"/><rect width="1000" height="180" fill="url(#grid)"/><g fill="none" stroke="#'+hex+'" opacity=".65" stroke-width="2"><path d="M610 180L790 0M650 180L830 0M845 180L1000 25"/><circle cx="850" cy="90" r="63"/><circle cx="850" cy="90" r="49" stroke-dasharray="4 7"/><path d="M825 106l-8 8a18 18 0 0 1-25-25l27-27a18 18 0 0 1 25 0m31 12 8-8a18 18 0 0 1 25 25l-27 27a18 18 0 0 1-25 0m-26-12 40-40" stroke-width="8" stroke-linecap="round"/></g></svg>'
	if design==1:
		svg=svg.replace("</svg>",'<g fill="none" stroke="#'+hex+'" opacity=".65" stroke-width="2"><path d="M0 150L120 30H220L300 110H460L570 0M0 172L135 42H209L289 122H480L602 0M30 180L160 65H199L280 145H500L645 0"/><circle cx="120" cy="30" r="6"/><circle cx="460" cy="110" r="5"/></g></svg>')
	elif design==2:
		svg=svg.replace("</svg>",'<g fill="none" stroke="#'+hex+'" opacity=".55" stroke-width="2"><path d="M0 140Q90 20 180 140T360 140T540 140T720 140M0 120Q90 0 180 120T360 120T540 120T720 120M0 160Q90 40 180 160T360 160T540 160T720 160"/><circle cx="220" cy="90" r="72" stroke-dasharray="2 8"/></g></svg>')
	elif design==3:
		svg=svg.replace("</svg>",'<g fill="none" stroke="#'+hex+'" opacity=".60" stroke-width="2"><path d="M25 180L160 45L240 125L365 0M75 180L160 95L240 175L415 0M290 180L470 0M350 180L530 0"/><path d="M0 30H90M0 42H55M510 145H600" stroke-width="5"/></g></svg>')
	elif design==4:
		svg=svg.replace("</svg>",'<g fill="none" stroke="#'+hex+'" opacity=".55" stroke-width="2"><circle cx="235" cy="90" r="67"/><circle cx="235" cy="90" r="49" stroke-dasharray="9 6"/><circle cx="235" cy="90" r="26"/><path d="M235 8V48M235 132V172M153 90H193M277 90H317M335 90H570M365 76H490"/></g></svg>')
	elif design==5:
		svg=svg.replace("</svg>",'<g fill="#'+hex+'" opacity=".18"><path d="M0 180L180 0H330L150 180Z"/><path d="M240 180L420 0H470L290 180Z"/><path d="M510 180L690 0H730L550 180Z"/></g><g stroke="#'+hex+'" stroke-width="2" opacity=".55"><path d="M30 154H170M100 26H260M320 154H460M395 26H555"/></g></svg>')
	# Small independent foreground marks; no names, account IDs or rank claims.
	var motif_shape := ""
	match motif:
		1: motif_shape='<path d="M66 54L106 30L146 54V102L106 126L66 102Z"/><path d="M90 78L106 62L122 78L106 94Z"/>'
		2: motif_shape='<path d="M66 108L106 40L146 108M80 108L106 64L132 108M94 108L106 88L118 108"/>'
		3: motif_shape='<circle cx="106" cy="78" r="44"/><circle cx="106" cy="78" r="26" stroke-dasharray="4 7"/><path d="M106 24V52M106 104V132M52 78H80M132 78H160"/>'
		4: motif_shape='<path d="M62 50H90L122 106H150M62 78H90L122 50H150M62 106H90L122 78H150"/>'
	if not motif_shape.is_empty():
		svg=svg.replace("</svg>",'<g fill="none" stroke="#'+hex+'" opacity=".82" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">'+motif_shape+'</g></svg>')
	var image:=Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	var texture:=ImageTexture.create_from_image(image)
	# Bounded cosmetic cache; already visible controls retain their texture.
	if _identity_banners.size()>=LINK_BANNER_CACHE_LIMIT:
		_identity_banners.erase(_identity_banners.keys()[0])
	_identity_banners[key]=texture
	return texture

static func _identity_card(parent: Control,accent: Color,ratio: float=1.0) -> VBoxContainer:
	var body:=Desk.card(parent,ratio,Desk.SURFACE,14)
	body.add_theme_constant_override("separation",9)
	var skin:=Desk.box(Desk.SURFACE,Desk.LINE.lerp(accent,0.14),15,13,12)
	body.get_parent().add_theme_stylebox_override("panel",skin)
	return body

# Profession is attached to the public LINK person, never a FACEIT account.
static func _occupation_card(ui,parent: Control,person: Dictionary,club: String) -> void:
	var ru: bool=ui.ui_language=="ru"
	var occupation:=Occupations.describe(person,ru,club)
	if occupation.is_empty(): return
	var accent: Color=occupation["accent"]
	var card:=_identity_card(parent,accent)
	var frame:=card.get_parent() as PanelContainer
	frame.name="LinkOccupationCard"
	var skin:=style(Desk.SURFACE.lerp(accent,0.035),Desk.LINE.lerp(accent,0.18))
	skin.border_width_top=2
	skin.content_margin_left=10
	skin.content_margin_right=10
	skin.content_margin_top=10
	skin.content_margin_bottom=10
	frame.add_theme_stylebox_override("panel",skin)
	var row:=_responsive_columns(ui,card,850.0,12)
	var image:=Art.view(Occupations.artwork(str(occupation["kind"]),int(occupation["variant"])),Vector2(154,87))
	image.name="LinkOccupationArtwork"
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(image)
	var copy:=VBoxContainer.new()
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	copy.add_theme_constant_override("separation",5)
	row.add_child(copy)
	label(copy,"ЗАНЯТОСТЬ" if ru else "LINK  /  OCCUPATION & DAILY LIFE",11,accent,true)
	var job:=label(copy,str(occupation["title"]),20,INK,true)
	job.name="LinkPublicOccupation"
	job.tooltip_text="Отдельно от игровой роли и рейтинга CS2." if ru else "Separate from CS2 role and rating."
	label(copy,str(occupation["description"]),13,MUTED)

# Platform cards have their own surface, masthead and action treatment.
static func _platform_card(parent: Control,site: String,title: String,subtitle: String,accent: Color,bg: Color) -> VBoxContainer:
	var body := panel(parent,bg)
	var frame := body.get_parent() as PanelContainer
	frame.name="LinkPlatform_"+site
	# Each platform ends at its own content, even beside a taller card.
	frame.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var skin := style(bg,accent.darkened(0.65))
	skin.border_width_top=3
	skin.content_margin_left=15
	skin.content_margin_right=15
	skin.content_margin_top=12
	skin.content_margin_bottom=12
	skin.shadow_color=Color(0,0,0,0.22)
	skin.shadow_size=4
	skin.shadow_offset=Vector2(0,2)
	frame.add_theme_stylebox_override("panel",skin)
	body.add_theme_constant_override("separation",8)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",10)
	body.add_child(header)
	var mark := TextureRect.new()
	mark.texture=preload("res://scripts/browser_site_art.gd").icon(site)
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size=Vector2(40,40)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	header.add_child(mark)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation",1)
	header.add_child(titles)
	label(titles,title,20,accent)
	label(titles,subtitle,14,MUTED)
	var rule := ColorRect.new()
	rule.color=accent.darkened(0.62)
	rule.custom_minimum_size.y=1
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.add_child(rule)
	return body

# Small graphite tiles belong to the FACEIT card, not the surrounding LINK theme.
static func _faceit_tile(parent: Control,caption: String,value: String,tint: Color) -> void:
	var tile := panel(parent,Color("#222222"))
	var skin := style(Color("#222222"),Color("#3b3b3b"))
	skin.set_corner_radius_all(6)
	skin.set_content_margin_all(7)
	skin.border_width_left=2
	skin.border_color=Color("#3b3b3b").lerp(tint,0.35)
	tile.get_parent().add_theme_stylebox_override("panel",skin)
	tile.add_theme_constant_override("separation",1)
	label(tile,caption,11,Color("#b0b0b0"))
	label(tile,value,20,tint)

static func _faceit_delta(value: Variant) -> String:
	if value==null: return "—"
	return ("+" if int(value)>0 else "")+str(int(value))

static func _faceit_match_preview(ui,parent: Control,entry: Dictionary) -> void:
	var has_result := entry.get("won") is bool
	var won := bool(entry.get("won",false))
	var score := str(entry.get("score",""))
	var scores := score.split(":")
	var draw := scores.size()==2 and scores[0].is_valid_int() and scores[1].is_valid_int() and int(scores[0])==int(scores[1])
	var tint := Color("#83d5a5") if has_result and won else Color("#ed8585") if has_result and not draw else Color("#b0b0b0")
	var tile := panel(parent,Color("#1c1c1c"))
	var skin := style(Color("#1c1c1c"),Color("#343434").lerp(tint,0.35))
	skin.set_corner_radius_all(6)
	skin.set_content_margin_all(7)
	skin.border_width_left=3
	tile.get_parent().add_theme_stylebox_override("panel",skin)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",6)
	tile.add_child(top)
	var map_name := str(entry.get("map",""))
	if not map_name.is_empty():
		top.add_child(Art.view(Art.map_art(map_name),Vector2(45,28)))
	var name := label(top,map_name.capitalize() if not map_name.is_empty() else "—",14,INK)
	name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name.autowrap_mode=TextServer.AUTOWRAP_OFF
	name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var outcome := "D" if draw else ("W" if won else "L") if has_result else "—"
	Desk.line(top,outcome+"  "+(score if not score.is_empty() else "—"),15,tint,false)
	var delta: Variant=preload("res://scripts/faceit_recent_stats.gd").last_match_delta(entry)
	var delta_tint := Color("#83d5a5") if delta!=null and int(delta)>0 else Color("#ed8585") if delta!=null and int(delta)<0 else Color("#b0b0b0")
	Desk.line(top,_faceit_delta(delta),15,delta_tint,false)
	var recent := preload("res://scripts/faceit_recent_stats.gd").stats({"history":[entry]})
	var details := HFlowContainer.new()
	details.add_theme_constant_override("h_separation",12)
	tile.add_child(details)
	Desk.line(details,"K/D  %d/%d"%[int(recent["kills"]),int(recent["deaths"])] if int(recent["count"])>0 else "K/D  —",14,INK,false)
	Desk.line(details,"ADR  %.0f"%float(recent["adr"]) if float(recent["adr"])>=0 else "ADR  —",14,INK,false)
	Desk.line(details,"RTG  %.2f"%float(recent["rating"]) if float(recent["rating"])>=0 else "RTG  —",14,INK,false)
	var timed: Dictionary=load("res://scripts/profile_match_details_ui.gd").timed_entry(ui.career,str(entry.get("id","")),entry)
	var clock:=preload("res://scripts/match_datetime.gd").interval(timed,ui.ui_language=="ru")
	label(tile,clock,13,Color("#a9a9a9"))

static func _faceit_microstats(ui,body: Control,profile: Dictionary,peak: int,baseline: int=0) -> void:
	var accent := Color("#ff864b")
	var recent_stats = preload("res://scripts/faceit_recent_stats.gd")
	var day := int(ui.career.get("day",1))
	var period := Rules.season_period(day)
	var season_max: int=recent_stats.season_peak(profile,period,(period-1)*Rules.SEASON_DAYS+1,day,baseline)
	var recent: Dictionary=recent_stats.stats(profile)
	var count := int(recent.get("count",0))
	var history: Array=profile.get("history",[]) if profile.get("history",[]) is Array else []
	var latest: Array=[]
	for i in range(history.size()-1,-1,-1):
		var raw: Variant=history[i]
		if not raw is Dictionary or str(raw.get("map","")).is_empty(): continue
		latest.append(raw)
		if latest.size()==2: break
	var delta_sum := 0
	var known := 0
	for entry in latest:
		var delta: Variant=recent_stats.last_match_delta(entry)
		if delta==null: continue
		known+=1
		delta_sum+=int(delta)
	var metrics := GridContainer.new()
	metrics.columns=2
	metrics.add_theme_constant_override("h_separation",5)
	metrics.add_theme_constant_override("v_separation",5)
	body.add_child(metrics)
	_faceit_tile(metrics,"ПИК СЕЗОНА · ЗАПИСАННЫЙ",str(season_max) if season_max>=100 else "—",accent)
	_faceit_tile(metrics,"МАКС. ELO ЗА КАРЬЕРУ",str(peak) if peak>=100 else "—",INK)
	_faceit_tile(metrics,"ELO · ПОСЛЕДНИЕ %d"%latest.size(),_faceit_delta(delta_sum) if known>0 and known==latest.size() else "—",Color("#83d5a5") if known>0 and known==latest.size() and delta_sum>0 else Color("#ed8585") if known>0 and known==latest.size() and delta_sum<0 else INK)
	_faceit_tile(metrics,"ПОБЕДЫ · %d МАТЧ."%count,"%.0f%%"%float(recent["winrate"]) if count>0 else "—",Color("#83d5a5") if count>0 and float(recent["winrate"])>=50.0 else INK)
	label(body,"ПОСЛЕДНИЕ МАТЧИ · %d/20"%count,11,Color("#b0b0b0"))
	var values := HFlowContainer.new()
	values.add_theme_constant_override("h_separation",12)
	body.add_child(values)
	for entry in [["K/D","%.2f"%float(recent["kd"]) if bool(recent["kd_available"]) else "—"],["ADR","%.0f"%float(recent["adr"]) if float(recent["adr"])>=0 else "—"],["RTG","%.2f"%float(recent["rating"]) if float(recent["rating"])>=0 else "—"],["K/R","%.2f"%float(recent["kr"]) if bool(recent["kr_available"]) else "—"]]:
		Desk.line(values,str(entry[0])+" "+str(entry[1]),14,INK,false)
	var form := HFlowContainer.new()
	form.add_theme_constant_override("h_separation",4)
	body.add_child(form)
	for entry in history.slice(maxi(0,history.size()-5)):
		if not entry is Dictionary or not entry.get("won") is bool: continue
		chip(form,"W" if bool(entry["won"]) else "L",Color("#83d5a5") if bool(entry["won"]) else Color("#ed8585"))
	label(body,"ПОСЛЕДНИЕ 2 МАТЧА",12,accent)
	if latest.is_empty():
		label(body,"История матчей пока недоступна",13,MUTED)
	else:
		for entry in latest: _faceit_match_preview(ui,body,entry)

static func _platform_action(ui,body: Control,title: String,callback: Callable,accent: Color) -> void:
	var action := button(ui,body,title,callback,accent,true)
	action.custom_minimum_size.y=40
	action.add_theme_stylebox_override("normal",style(accent.darkened(0.83),accent.darkened(0.42)))
	action.add_theme_stylebox_override("hover",style(accent.darkened(0.69),accent))

static func _identity_metric(parent: Control,caption: String,value: String,accent: Color) -> Label:
	var tile:=_identity_card(parent,accent)
	label(tile,caption,13,MUTED)
	return label(tile,value,21,accent)

static func _identity_account(ui,parent: Control,slot: String,account: Dictionary,registered: bool) -> void:
	var c: Dictionary=ui.career
	var accent:=Color("#ff9454")
	var eligible:=_link_eligible(c,slot)
	var connected:=_link_connected(c,slot)
	var active: bool=ui._faceit_can_resume() and Accounts.active_id(c)==slot
	var uid:=str(account.get("account_uid",""))
	var card:=_identity_card(parent,accent if connected else PURPLE.darkened(0.35))
	card.name="LinkFaceitAccount_"+slot
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	card.add_child(row)
	row.add_child(LinkVisuals.avatar(Art.account_avatar(c,"you",slot),58))
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(info)
	label(info,"FACEIT  /  CS2",11,accent)
	var nickname:=label(info,str(account.get("name","—")),19)
	nickname.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var elo: Variant=Accounts.value(c,slot,"elo",null)
	var matches: Variant=Accounts.value(c,slot,"matches",null)
	var stats:=HBoxContainer.new()
	info.add_child(stats)
	if elo is int or elo is float:
		if int(elo)>=100:
			var badge=load("res://scripts/faceit_level_badge.gd")
			stats.add_child(badge.make(int(elo),ui.ui_language=="ru",24.0))
	label(stats,(str(int(elo))+" ELO" if elo is int or elo is float else "— ELO")+"  ·  "+(str(int(matches)) if matches is int or matches is float else "—")+" "+"матчей",12,MUTED)
	if connected:
		var account_history: Variant=Accounts.value(c,slot,"history",[])
		var account_peak: Variant=Accounts.value(c,slot,"peak_elo",0)
		var season: Dictionary=Accounts.value(c,slot,"faceit_season",{})
		var archive: Variant=Accounts.value(c,slot,"match_archive",[])
		var live_history: Variant=Accounts.value(c,slot,"faceit_history",[])
		if account_history is Array and account_history.is_empty() and live_history is Array: account_history=live_history
		_faceit_microstats(ui,card,{"history":account_history,"match_archive":archive,"elo":elo if elo!=null else 0},maxi(int(account_peak) if account_peak is int or account_peak is float else 0,int(elo) if elo is int or elo is float else 0),int(season.get("own_start",0)) if int(season.get("number",0))==Rules.season_number(c) else 0)
	var status:=HFlowContainer.new()
	status.add_theme_constant_override("h_separation",5)
	card.add_child(status)
	chip(status,"ПРИВЯЗАН" if connected else "НЕ ПРИВЯЗАН",CYAN if connected else MUTED)
	if active: chip(status,"ВХОД ВЫПОЛНЕН",Color("#8cdfaf"))
	var published := connected and LinkConnections.own_public(account)
	if connected: chip(status,"ПУБЛИЧНО" if published else "ПРИВАТНО",CYAN if published else PURPLE)
	var wins: Variant=Accounts.value(c,slot,"wins",null)
	var losses: Variant=Accounts.value(c,slot,"losses",null)
	if (wins is int or wins is float) and (losses is int or losses is float) and float(wins)>=0.0 and float(losses)>=0.0 and float(wins)+float(losses)>0.0:
		var ratio: float=float(wins)/(float(wins)+float(losses))
		var result:=HBoxContainer.new()
		card.add_child(result)
		var count:=label(result,"%d побед · %d поражений"%[int(wins),int(losses)],11,MUTED)
		count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label(result,"%.1f%% WR"%(ratio*100.0),13,CYAN if ratio>=0.5 else RED)
		var track:=ProgressBar.new()
		track.max_value=1.0
		track.step=0.0
		track.value=ratio
		track.show_percentage=false
		track.custom_minimum_size.y=5
		var rail:=style(Color("#283348"),Color("#283348"))
		rail.set_content_margin_all(0)
		rail.set_corner_radius_all(3)
		var fill:=style(CYAN if ratio>=0.5 else RED,CYAN if ratio>=0.5 else RED)
		fill.set_content_margin_all(0)
		fill.set_corner_radius_all(3)
		track.add_theme_stylebox_override("background",rail)
		track.add_theme_stylebox_override("fill",fill)
		card.add_child(track)
	if not eligible:
		label(card,"Привязка недоступна: аккаунт заблокирован для операций, временно передан или владение не подтверждено.",12,MUTED)
	var action:=button(ui,card,"Отвязать аккаунт" if connected else "Привязать аккаунт",_link_change.bind(ui,slot,uid,not connected),CYAN if connected else PURPLE,not connected and eligible and active and registered)
	action.name="LinkAccountToggle_"+slot
	action.disabled=action.disabled or _link_busy(ui) or (not connected and (not eligible or not registered or not active))
	action.tooltip_text="Личная привязка. Не публикует связь между аккаунтами." if not action.disabled else "Для привязки войди в этот аккаунт FACEIT и создай профиль LINK."
	LinkVisuals.decorate(action,"LINK",CYAN if connected else PURPLE,18)
	if connected:
		var visibility := button(ui,card,"Скрыть связь с LINK" if published else "Показывать LINK в FACEIT",_link_publish.bind(ui,slot,uid,not published),PURPLE)
		visibility.name="LinkAccountVisibility_"+slot
		visibility.disabled=visibility.disabled or _link_busy(ui) or (not published and (not active or not registered or not eligible))
		visibility.tooltip_text="Публичная связь раскрывает только этот аккаунт. Остальные связи остаются приватными."
	if active and eligible:
		var open_profile:=button(ui,card,"Открыть профиль FACEIT ↗",Callable(ui,"_open_profile").bind("you","FACEIT"),accent)
		open_profile.disabled=open_profile.disabled or _link_busy(ui)

# Read only the public primary account and the canonical person, never an alias.
# The current viewer explicitly chooses which owned account to disclose to
# the already opened LINK person. No FACEIT friendship is inferred.
static func _share_account(ui,slot: String,uid: String,recipient: String,disclose: bool) -> void:
	if _link_busy(ui) or ui.active_page!="SOCIAL" or ui.social_tab!="LINK_PROFILE" or str(ui.get_meta("link_public_identity","you"))!=recipient: return
	if disclose and not ui._faceit_can_resume(): return
	if LinkConnections.share_own(ui.career,slot,uid,recipient,disclose):
		ui._save_faceit_social()

static func _disclosure_card(ui,parent: Control,recipient: String,nickname: String) -> void:
	var c: Dictionary=ui.career
	var state := Accounts.state(c)
	var recipient_uid := LinkConnections.recipient_uid(c,recipient)
	if recipient_uid.is_empty(): return
	var box: VBoxContainer=null
	for slot in state["own"]:
		var account: Dictionary=state["own"][slot]
		var uid := str(account.get("account_uid",""))
		var grants: Variant=account.get("link_disclosure",{})
		var shared: bool=grants is Dictionary and grants.get(recipient_uid)==uid
		var can_share := str(state.get("active",""))==str(slot) and bool(state.get("signed_in",false)) and _link_connected(c,str(slot))
		if not shared and not can_share: continue
		if box==null:
			box=_identity_card(parent,PURPLE)
			box.name="LinkSelectiveDisclosure"
			label(box,"Выборочное раскрытие",18,INK)
			label(box,"Разреши только этому пользователю увидеть связь с выбранным FACEIT-аккаунтом. Остальные связи не публикуются.",13,MUTED)
		var caption := str(account.get("name","FACEIT"))
		var action := button(ui,box,"Отозвать доступ: "+caption if shared else "Раскрыть для "+nickname+" · "+caption,_share_account.bind(ui,str(slot),uid,recipient,not shared),PURPLE)
		action.name="LinkDisclosure_"+str(slot)
		action.disabled=action.disabled or _link_busy(ui) or (not shared and not can_share)

# A private acknowledgement is a social event, not an access toggle.
static func _acknowledge_disclosure(ui,subject: String,slot: String,uid: String) -> void:
	if _link_busy(ui) or ui.active_page!="SOCIAL" or ui.faceit_workspace or ui.social_tab!="LINK_PROFILE" or str(ui.get_meta("link_public_identity","you"))!=subject: return
	if DisclosureMemory.acknowledge(ui.career,"you",subject,slot,uid):
		ui._save_faceit_social()
	else:
		ui._show_page("SOCIAL")

static func _disclosure_memory_action(ui,parent: Control,subject: String,slot: String,uid: String,history: Dictionary) -> void:
	if not DisclosureMemory.current_grant(ui.career,"you",subject,slot,uid): return
	if history.has(uid):
		chip(parent,"ЛИЧНОЕ РАСКРЫТИЕ · ДЕНЬ %d"%int(history[uid]),CYAN)
		return
	var action := button(ui,parent,"Запомнить личное раскрытие",_acknowledge_disclosure.bind(ui,subject,slot,uid),PURPLE)
	action.name="LinkRememberDisclosure_"+slot
	action.disabled=action.disabled or _link_busy(ui)
	action.tooltip_text="Сохранить факт, что ты узнал об этой связи. Это не публикует аккаунт и не создаёт дружбу."

static func public_identity_name(person: Dictionary) -> String:
	return LinkIdentity.npc_name(person)

# Public identity hub: never disclose hidden FACEIT aliases or private connections.
# Cosmetic defaults are tied to the stable LINK person, never a FACEIT slot,
# account nickname, hidden personality attribute or simulation RNG.
static func _npc_profile_look(person: Dictionary,id: String) -> Vector2i:
	var appearance := LinkIdentity.appearance(person,id)
	return Vector2i(int(appearance["accent"]),int(appearance["banner"]))

# Public highlights are facts, not invented personality traits or presence.
static func _identity_highlights(ui,parent: Control,id: String) -> void:
	var c: Dictionary=ui.career
	var honors: Dictionary=c.get("annual_awards",{}).get("honors",{}).get(id,{})
	var aim: Dictionary=c.get("aim_hub",{})
	var duels: Dictionary=aim if id=="you" else aim.get("npc_stats",{}).get(id,{})
	var items: Array=[]
	for entry in [["HLTV #1",honors.get("number_one",0),Color("#efc36c")],["HLTV TOP 20",honors.get("top20",0),Color("#79b5e8")],["MVP",honors.get("mvps",0),Color("#eaa1cb")],["Титулы PRO",honors.get("titles",0),Color("#efc36c")],["Кубки AIM",duels.get("titles" if id=="you" else "cup_titles",0),PURPLE]]:
		if (entry[1] is int or entry[1] is float) and is_finite(float(entry[1])) and int(entry[1])>0: items.append(entry)
	if items.is_empty(): return
	var highlights := HFlowContainer.new()
	highlights.name="LinkPublicHighlights"
	highlights.add_theme_constant_override("h_separation",6)
	highlights.add_theme_constant_override("v_separation",5)
	parent.add_child(highlights)
	for entry in items.slice(0,3):
		chip(highlights,str(entry[0])+" · ×"+str(int(entry[1])),entry[2])

# Use the same read-only game-calendar age for every real LINK identity.
static func _identity_age_header(ui,parent: Control,person: Dictionary,node_name: String,accent: Color) -> void:
	var day := int(ui.career.get("day",1))
	var language := str(ui.ui_language)
	var badge := AgeUI.chip(parent,person,day,language,accent,14)
	if badge==null:
		badge=label(parent,"Возраст не указан",12,MUTED)
		badge.tooltip_text="В сохранении нет подтверждённых данных о возрасте."
	badge.name=node_name

static func _club_identity_card(ui,parent: Control,tag: String,accent: Color) -> void:
	if not ClubBadge.known(tag): return
	var body:=_identity_card(parent,accent)
	body.name="LinkProfessionalClub"
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	body.add_child(row)
	row.add_child(ClubBadge.make(ui,tag,58.0))
	var copy:=VBoxContainer.new()
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	label(copy,"ПРОФЕССИОНАЛЬНАЯ ОРГАНИЗАЦИЯ" if ui.ui_language=="ru" else "PROFESSIONAL ORGANIZATION",11,accent)
	var name:=label(copy,ClubBadge.title(tag),22,INK)
	name.autowrap_mode=TextServer.AUTOWRAP_OFF
	name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label(copy,ClubBadge.tier(tag)+" · CS2",13,MUTED)
	var action:=button(ui,body,"Открыть клуб ↗" if ui.ui_language=="ru" else "Open club ↗",Callable(ui,"_open_club_page").bind(tag),accent)
	action.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.room_open or ui.role_selecting or ui.dm_waiting

# One cover, shared by the public card and the live profile editor.
# The veil keeps the real, player-selected artwork behind legible text.
static func _profile_cover(hero: VBoxContainer, texture: Texture2D) -> TextureRect:
	var frame:=hero.get_parent() as PanelContainer
	var banner:=Art.view(texture,Vector2(0,142))
	banner.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(banner)
	frame.move_child(banner,0)
	var shade:=GradientTexture2D.new()
	shade.width=256
	shade.height=1
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0.0,0.42,0.67,1.0])
	shade.gradient.colors=PackedColorArray([Color("#12111aee"),Color("#14111c9c"),Color("#15121a1f"),Color("#14111c91")])
	var veil:=Art.view(shade,Vector2.ZERO)
	veil.stretch_mode=TextureRect.STRETCH_SCALE
	frame.add_child(veil)
	frame.move_child(veil,1)
	var inset:=MarginContainer.new()
	inset.add_theme_constant_override("margin_left",18)
	inset.add_theme_constant_override("margin_right",18)
	inset.add_theme_constant_override("margin_top",14)
	inset.add_theme_constant_override("margin_bottom",14)
	frame.add_child(inset)
	hero.reparent(inset)
	hero.alignment=BoxContainer.ALIGNMENT_CENTER
	return banner

static func _profile_views(ui,parent: Control,id: String,choices: Array,back: Button=null) -> Dictionary:
	var views:={}
	var bar:=Desk.h(parent)
	if back!=null:
		back.reparent(bar)
		Desk.action(back,false,"BACK",184)
		back.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		back.custom_minimum_size.y=43
	var key:="LinkOwnView" if id=="you" else "LinkGuestView"
	var saved: Dictionary=ui.get_meta(key,{})
	for item in choices:
		var pane:=Desk.v(parent,12)
		pane.name="LinkProfilePane"+str(item[0])
		views[item[0]]=pane
	var current:=str(saved.get("view","Overview")) if saved.get("person","")==id else "Overview"
	if not views.has(current): current="Overview"
	var switch:=func(selected: String):
		for k in views: views[k].visible=k==selected
		ui.set_meta(key,{"person":id,"view":selected})
	for k in views: views[k].visible=k==current
	var tabs:=Desk.tabs(bar,"LinkProfile",choices,current,switch)
	tabs.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return views

# The calendar walks up to ninety days of public records. Avoid doing that
# on every DM/profile hop when the activity view has never been opened.
static func _activity_view(ui,pane: Control,id: String,p: Dictionary) -> void:
	var render:=func():
		if not pane.is_visible_in_tree() or pane.get_child_count()!=0: return
		var sections:=_profile_split(ui,pane,1.15)
		_activity_calendar(ui,sections[0],id,p)
		_activity_feed(ui,sections[1],id,p)
	pane.visibility_changed.connect(render)
	render.call()

static func _profile_split(ui,parent: Control,first_ratio: float=1.0) -> Array:
	var row:=_responsive_columns(ui,parent,1320.0,12)
	var left:=Desk.v(row,12)
	left.size_flags_stretch_ratio=first_ratio
	return [left,Desk.v(row,12)]

# Hidden tabs must not resolve the entire contact network or career on
# every profile visit. Capture only the destination, never a permission grant.
static func _guest_tab(ui,pane: Control,id: String,section: String,accent: Color) -> void:
	var render:=func():
		if not pane.is_visible_in_tree() or pane.get_child_count()!=0: return
		if str(ui.get_meta("link_public_identity","you"))!=id or id.begins_with("npc_alt_"): return
		var p:=World.profile(ui.career,id)
		if p.is_empty() or str(p.get("id",""))!=id or bool(p.get("is_alias",false)): return
		var person:=Accounts.owner(ui.career,id)
		if person.is_empty(): person=p
		if bool(person.get("is_alias",false)): return
		match section:
			"People": _guest_people(ui,pane,id,p,person,accent)
			"Career": _career_view(ui,pane,id,p,person)
			"Compare": _comparison_card(ui,pane,id,p)
	pane.visibility_changed.connect(render)
	render.call()

static func _guest_people(ui,pane: Control,id: String,p: Dictionary,person: Dictionary,accent: Color) -> void:
	var people:=_profile_split(ui,pane,0.85)
	var connections: Control=people[0]
	var updates: Control=people[1]
	var nickname:=public_identity_name(person)
	if nickname.is_empty(): nickname="Неизвестный игрок"
	_disclosure_card(ui,connections,id,nickname)
	var remembered_disclosures := DisclosureMemory.history(ui.career,"you",id)
	if not remembered_disclosures.is_empty():
		var memory := _identity_card(connections,PURPLE)
		memory.name="LinkDisclosureMemory"
		label(memory,"Личная память",18,INK)
		label(memory,"Ранее узнанных связей с FACEIT: %d"%remembered_disclosures.size(),14,INK)
		label(memory,"Прошлое знание не даёт доступ к скрытым, проданным или отозванным аккаунтам.",12,MUTED)
	var public_uid:=LinkConnections.primary_uid(p) if LinkConnections.public_npc(ui.career,p) else ""
	_profile_wall(ui,updates,id,person)
	_appearance_history_card(ui,updates,id,person)
	_public_friendships_card(ui,connections,id,person,accent)
	_relationship_card(ui,connections,id,accent)
	_congratulations_card(ui,updates,id,person,accent)
	_bio_history_card(ui,updates,id,person,public_uid,accent)

static func public_identity(ui,parent: Control,id: String) -> void:
	if id.begins_with("npc_alt_"): return
	var p := World.profile(ui.career,id)
	if p.is_empty() or bool(p.get("is_alias",false)): return
	var person := Accounts.owner(ui.career,id)
	if person.is_empty(): person=p
	if bool(person.get("is_alias",false)): return
	var back: Button
	if str(ui.get_meta("news_link_return",""))==id:
		back=button(ui,parent,"К новостям",func():
			ui.remove_meta("news_link_return")
			ui.remove_meta("link_public_identity")
			ui._open_career_page("NEWS"),PURPLE)
	elif str(ui.get_meta("character_platform_return_LINK",{}).get("id",""))==id:
		back=button(ui,parent,"Назад",func(): ui._return_from_character_platform("LINK",id),PURPLE)
	elif str(ui.get_meta("link_identity_origin",{}).get("id",""))==id:
		var origin_page := str(ui.get_meta("link_identity_origin",{}).get("page","SOCIAL"))
		var origin_tab:=str(ui.get_meta("link_identity_origin",{}).get("tab",""))
		var title: String={"LINK_DM":"К переписке","LINK_PEOPLE":"К поиску","GROUPS":"К группе","COMMUNITY":"В Classic","LINK_HQ":"В штаб"}.get(origin_tab,"Назад") if origin_page=="SOCIAL" else "Назад"
		back=button(ui,parent,title,func(): ui._back_from_link_identity(id),PURPLE)
		back.name="LinkIdentityBack"
	else:
		back=button(ui,parent,"Мой профиль",func(): ui._set_social_tab("LINK_PROFILE"),PURPLE)
	var look := _npc_profile_look(person,id)
	var accent: Color=LINK_ACCENTS[look.x]
	var hero := _identity_card(parent,accent)
	var appearance := LinkIdentity.appearance(person,id)
	var motif_index := int(appearance["motif"])
	_profile_cover(hero,_identity_banner(look.x,look.y,motif_index))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",14)
	hero.add_child(top)
	var avatar_frame := PanelContainer.new()
	avatar_frame.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	avatar_frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var avatar_skin := style(Color("#151b28"),accent)
	avatar_skin.set_content_margin_all(3)
	avatar_skin.set_corner_radius_all(13)
	avatar_frame.add_theme_stylebox_override("panel",avatar_skin)
	top.add_child(avatar_frame)
	avatar_frame.add_child(LinkVisuals.avatar(Art.avatar(id),102))
	var info := VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(info)
	var inbox=preload("res://scripts/link_private_inbox.gd")
	var status:=inbox.presence(ui.career,id)
	Desk.line(info,"●   "+ui._t(status),14,Desk.MINT if status in ["ONLINE","IN MATCH"] else Desk.DIM)
	var nickname := public_identity_name(person)
	if nickname.is_empty(): nickname="Неизвестный игрок"
	var public_name := label(info,nickname,30,INK)
	public_name.name="LinkPublicNickname"
	public_name.autowrap_mode=TextServer.AUTOWRAP_OFF
	public_name.clip_text=true
	public_name.custom_minimum_size.y=38
	public_name.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	public_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	public_name.tooltip_text=nickname
	public_name.mouse_filter=Control.MOUSE_FILTER_PASS
	var staff_tag:=preload("res://scripts/club_staff.gd").coach_tag(person)
	var club_tag:=staff_tag if not staff_tag.is_empty() else ClubBadge.current(ui,id,true)
	ClubBadge.attach(ui,public_name,club_tag,ClubBadge.PROFILE_SIZE)
	_identity_age_header(ui,info,person,"LinkPublicAge",accent)
	var updated := int(appearance.get("updated",0))
	if updated>0 and updated<=int(ui.career.get("day",1)):
		var calendar = preload("res://scripts/career_calendar.gd")
		label(info,"Оформление обновлено"+" · "+calendar.date_text(updated),12,accent)
		var reason := str(appearance.get("reason",""))
		if reason=="AWARD": label(info,"После нового карьерного достижения",12,MUTED)
		elif reason=="TEAM": label(info,"После перехода в команду",12,MUTED)
	var actions:=HFlowContainer.new()
	actions.add_theme_constant_override("h_separation",8)
	actions.add_theme_constant_override("v_separation",7)
	actions.alignment=FlowContainer.ALIGNMENT_END
	actions.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	top.add_child(actions)
	if id!="you" and not inbox.author(ui.career,id,true).is_empty():
		var own_state: Dictionary=inbox.existing_state(ui.career)
		var registered:=not LinkIdentity.player_author(ui.career.get("link_channels",{})).is_empty()
		var unavailable: bool=inbox.author(ui.career,id).is_empty() or id in own_state.get("blocked",[]) or id in own_state.get("muted",[])
		var compose:=button(ui,actions,"Переписка" if unavailable else ("Написать" if registered else "Открыть LINK"),Callable(ui,"_open_link_dm").bind(id),accent)
		compose.name="LinkProfileMessage"
		Desk.action(compose,true,"MESSAGES",164)
		if registered:
			var saved_contact: bool=id in own_state.get("contacts",[])
			var contact_button:=button(ui,actions,"Убрать из контактов" if saved_contact else "В контакты",func():
				if not _link_busy(ui) and inbox.set_contact(ui.career,id,not saved_contact): ui._save_faceit_social(),accent)
			contact_button.name="LinkProfileSaveContact"
			Desk.action(contact_button,false,"BOOKMARK",217 if saved_contact else 161)
			var can_save: bool=not id in own_state.get("blocked",[]) and not inbox.author(ui.career,id).is_empty()
			contact_button.disabled=contact_button.disabled or (not saved_contact and not can_save)
			contact_button.tooltip_text="Контакт LINK сохраняется при смене аккаунта FACEIT." if saved_contact or can_save else "Пользователь недоступен для добавления."
	_feed_follow_button(ui,actions,id,accent)
	var views:=_profile_views(ui,parent,id,[["Overview","Обзор"],["People","Общение"],["Career","Карьера"],["Activity","Активность"],["Compare","Сравнение"]],back)
	var overview:=_profile_split(ui,views["Overview"],0.43)
	var about: Control=overview[0]
	var platforms: Control=overview[1]
	var club:=club_tag
	var club_display:=ClubBadge.title(club)
	_club_identity_card(ui,about,club,accent)
	var facts := _responsive_columns(ui,about,780.0,8)
	_identity_metric(facts,"КОМАНДА",club_display if not club.is_empty() else "Нет команды",accent)
	var language:=str(ui.ui_language)
	var role:=str(person.get("role",""))
	if not role in RoleUI.ROLES: role=str(person.get("preferred_role",""))
	var position:=RoleUI.title(role,language=="ru") if role in RoleUI.ROLES else "—"
	var role_value:=_identity_metric(facts,"РОЛЬ CS2",position if staff_tag.is_empty() else "Тренер",RoleUI.ink(role) if staff_tag.is_empty() else accent)
	role_value.name="LinkPublicRole"
	_occupation_card(ui,about,person,club)
	_identity_highlights(ui,about,id)
	var status_api = preload("res://scripts/link_profile_status.gd")
	var live_bio := status_api.current(person,id,int(ui.career.get("day",1)))
	# One synchronous ownership snapshot for this view only. Deferred tabs
	# read the current account and permissions on first display.
	var platform_verification := LinkConnections.visibility_snapshot(ui.career)
	var published := LinkConnections.public_npc(ui.career,p,platform_verification)
	var public_uid := LinkConnections.primary_uid(p) if published else ""
	if not live_bio.is_empty() and status_api.visible_status(live_bio,public_uid):
		var quote := panel(about,Desk.SURFACE)
		var quote_skin := style(Desk.SURFACE,Desk.LINE.lerp(accent,0.16))
		quote_skin.border_width_left=3
		quote.get_parent().add_theme_stylebox_override("panel",quote_skin)
		label(quote,"О СЕБЕ",12,accent)
		var status_text := label(quote,str(live_bio.get("ru" if ui.ui_language=="ru" else "en","")),16,INK)
		status_text.name="LinkNpcLiveBio"
		var bio_calendar = preload("res://scripts/career_calendar.gd")
		var bio_detail := str(live_bio.get("detail",""))
		label(quote,"Обновлено"+" · "+bio_calendar.date_text(int(live_bio["day"]))+(" · "+bio_detail if not bio_detail.is_empty() else ""),12,MUTED)
		chip(quote,_bio_topic_label(ui,str(live_bio["topic"])),accent)

	var remembered_disclosures := DisclosureMemory.history(ui.career,"you",id)
	var primary_visible := LinkConnections.npc_visible(ui.career,p,"you",platform_verification)
	var disclosed_alts := LinkConnections.visible_npc_alts(ui.career,id,"you",platform_verification)
	var cards:=_responsive_columns(ui,platforms,1580.0,10)
	cards.name="LinkPlatformCards"
	var face:=_platform_card(cards,"faceit","FACEIT","Соревновательный режим · 5×5",Color("#ff9454"),Color("#241f21"))
	face.get_parent().size_flags_stretch_ratio=1.12
	if primary_visible:
		chip(face,"Публичная привязка" if published else "Раскрыт вам лично",CYAN if published else PURPLE)
		var face_rating: Variant=p.get("elo",null)
		var rating_row := HBoxContainer.new()
		face.add_child(rating_row)
		if (face_rating is int or face_rating is float) and int(face_rating)>=100:
			rating_row.add_child(load("res://scripts/faceit_level_badge.gd").make(int(face_rating),ui.ui_language=="ru",32.0))
		Desk.line(rating_row,"%d ELO"%int(face_rating) if face_rating is int or face_rating is float else "— ELO",26,INK,false)
		var peak := int(p.get("peak_elo",0))
		if peak<100 and not p.has("faceit_account_payload"):
			peak=int(p.get("career_life",{}).get("peak_elo",0))
		var season: Dictionary=ui.career.get("faceit_season",{})
		var baseline := int(season.get("npc_start",{}).get(id,0)) if int(season.get("number",0))==Rules.season_number(ui.career) else 0
		_faceit_microstats(ui,face,p,maxi(peak,int(p.get("elo",0))),baseline)
		_platform_action(ui,face,"Открыть FACEIT ↗",Callable(ui,"_faceit_open_platform_profile").bind(id),Color("#ff864b"))
		_disclosure_memory_action(ui,face,id,id,LinkConnections.primary_uid(p),remembered_disclosures)
	if not disclosed_alts.is_empty():
		label(face,"Раскрытые аккаунты",15,INK)
		for alt in disclosed_alts:
			var account_card := _identity_card(face,Color("#ff864b"))
			var is_public := bool(alt.get("public",false))
			chip(account_card,"Публичный аккаунт" if is_public else "Раскрыт вам лично",CYAN if is_public else PURPLE)
			label(account_card,str(alt["name"]),19,INK)
			var account_stats := HBoxContainer.new()
			account_card.add_child(account_stats)
			account_stats.add_child(load("res://scripts/faceit_level_badge.gd").make(int(alt["elo"]),ui.ui_language=="ru",28.0))
			Desk.line(account_stats,"%d ELO · "%int(alt["elo"])+"%d матчей"%int(alt["matches"]),15,INK)
			_platform_action(ui,account_card,"Открыть аккаунт ↗",Callable(ui,"_faceit_open_platform_profile").bind(str(alt["slot"]),str(alt["uid"])),Color("#ff864b"))
			_disclosure_memory_action(ui,face,id,str(alt["slot"]),str(alt["uid"]),remembered_disclosures)
	elif not primary_visible:
		_platform_empty(ui,face,"Нет доступной привязки","Здесь появятся только публичные или лично раскрытые аккаунты FACEIT.",Color("#ff864b"))
	_mode_connections(ui,cards,id,p)
	_ambition_card(ui,about,id,person,accent)
	for section in ["People","Career","Compare"]:
		_guest_tab(ui,views[section],id,section,accent)
	_activity_view(ui,views["Activity"],id,p)
	var bio_data: Dictionary=load("res://scripts/player_bio.gd").describe(p,str(ui.ui_language))
	var bio_text := str(bio_data.get("text","")).strip_edges()
	if not bio_text.is_empty() and str(bio_data.get("kind",""))!="PRIVATE":
		var biography := _identity_card(about,accent)
		label(biography,"О личности",22,INK)
		var historical := str(bio_data.get("kind",""))=="VERIFIED"
		chip(biography,"Историческая справка" if historical else "Игровая биография",accent)
		label(biography,bio_text,14,INK)
		if historical:
			label(biography,"История до начала карьеры не определяет текущую команду в симуляции.",12,MUTED)


# All summaries are read-only views of already recorded mode-specific data.
# Public activity is a bounded projection, not a second persistent event log.
# Dates are real game days; events on the same day have no invented time.
# Public comparison uses one explicit current account per side; independent
# modes remain keyed by person ID. No combined score or hidden skill data.
# Distinct vector emblems are cached by kind, never by player or account.
static var _achievement_icons: Dictionary={}

static func _achievement_icon(kind: String,tint: Color) -> Texture2D:
	if _achievement_icons.has(kind): return _achievement_icons[kind]
	var shape := ""
	match kind:
		"faceit": shape="<path d='M32 13L50 22V42L32 51L14 42V22Z'/><path d='M24 39L32 23L40 39M27 33H37'/>"
		"dm": shape="<path d='M35 13L19 34H30L27 51L46 28H34Z' fill='currentColor' stroke='none'/>"
		"aim_peak": shape="<circle cx='32' cy='32' r='14'/><path d='M32 12V24M32 40V52M12 32H24M40 32H52'/><circle cx='32' cy='32' r='3' fill='currentColor'/>"
		"aim_cup": shape="<path d='M23 18H41V30Q41 40 32 40Q23 40 23 30ZM23 21H16V28Q16 35 25 35M41 21H48V28Q48 35 39 35M32 40V48M23 48H41'/>"
		"pro_title": shape="<path d='M14 24L24 31L32 17L40 31L50 24L44 43H20Z'/><path d='M21 48H43'/>"
		"mvp": shape="<path d='M32 15L37 26L49 28L40 37L42 49L32 43L22 49L24 37L15 28L27 26Z' fill='currentColor' fill-opacity='.25'/>"
		"top20": shape="<path d='M18 45Q7 29 20 17M46 45Q57 29 44 17M15 25L22 28M49 25L42 28M14 36L24 39M50 36L40 39M25 48H39'/><path d='M27 23H32V41M25 41H38'/>"
		"number_one": shape="<path d='M32 13L46 19V37L32 48L18 37V19Z'/><path d='M27 24L33 21V39M26 39H39'/><path d='M23 50L19 55M41 50L45 55'/>"
	if shape.is_empty(): return null
	var hex := "#"+tint.to_html(false)
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='128' height='128' viewBox='0 0 64 64'><path d='M32 2L58 17V47L32 62L6 47V17Z' fill='#141a24' stroke='"+hex+"' stroke-opacity='.65'/><path d='M32 6L54 19V45L32 58L10 45V19Z' fill='"+hex+"' fill-opacity='.10'/><g stroke='"+hex+"' stroke-width='2.4' stroke-linejoin='round' stroke-linecap='round' fill='none'>"+shape.replace("currentColor",hex)+"</g></svg>"
	var image := Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	var texture := ImageTexture.create_from_image(image)
	_achievement_icons[kind]=texture
	return texture

static func _achievement_add(rows: Array,kind: String,caption: String,value: int,detail: String,tint: Color) -> void:
	if value>0: rows.append({"kind":kind,"caption":caption,"value":value,"detail":detail,"tint":tint})

# Read-only public career evidence. Retained history may be incomplete.
static func _career_event(rows: Array,seen: Dictionary,today: int,day: Variant,kind: String,caption: String,detail: String,key: String="") -> void:
	if not (day is int or day is float) or not is_finite(float(day)) or float(day)!=floorf(float(day)) or int(day)<1 or int(day)>today: return
	var token := "%d/%s/%s"%[int(day),kind,key if not key.is_empty() else detail]
	if seen.has(token): return
	seen[token]=true
	rows.append({"day":int(day),"kind":kind,"caption":caption,"detail":detail})

static func _career_timeline_rows(ui,c: Dictionary,id: String,person: Dictionary) -> Array:
	var today := int(c.get("day",1))
	var rows: Array=[]
	var seen := {}
	var destinations := {}
	var market: Array=c.get("club_market",{}).get("news",[])
	for raw in market:
		if not raw is Dictionary or raw.get("id")!=id or not raw.get("kind") in ["SIGN","TRANSFER","RELEASE","RETIREMENT"]: continue
		var origin := str(raw.get("from",""))
		var dest := str(raw.get("to",""))
		var day: Variant=raw.get("day")
		var kind := str(raw["kind"])
		var title := "Трансфер" if kind=="TRANSFER" else "Контракт" if kind=="SIGN" else "Уход из команды"
		if kind=="RETIREMENT": title="Завершение карьеры"
		var detail := ClubNames.club_display_name(origin)+" → "+ClubNames.club_display_name(dest) if kind=="TRANSFER" else ClubNames.club_display_name(dest) if kind=="SIGN" else ClubNames.club_display_name(origin)
		if detail.is_empty(): continue
		_career_event(rows,seen,today,day,"team",title,detail,origin+"/"+dest)
		destinations[str(day)+"/"+("" if dest=="FREE" else dest)]=true
	if id=="you":
		var pro: Dictionary=c.get("pro_career",{})
		for raw in pro.get("transfer_history",[]):
			if not raw is Dictionary: continue
			var origin := str(raw.get("from",""))
			var dest := str(raw.get("to",""))
			if origin.is_empty() or dest.is_empty() or origin==dest: continue
			_career_event(rows,seen,today,raw.get("day"),"team","Трансфер",ClubNames.club_display_name(origin)+" → "+ClubNames.club_display_name(dest),origin+"/"+dest)
			destinations[str(raw.get("day"))+"/"+dest]=true
		var deal: Dictionary=pro.get("contract",{})
		var membership := preload("res://scripts/identity_pro_dossier.gd").membership(c,id)
		var tag := str(deal.get("tag",""))
		if membership.get("status")=="ACTIVE" and membership.get("team")==tag and not destinations.has(str(deal.get("start"))+"/"+tag):
			_career_event(rows,seen,today,deal.get("start"),"team","Начало текущего контракта",ClubNames.club_display_name(tag),tag)
	else:
		# Chronicle rows are observations, not proof of the precise signing
		# date. Never interpret a recorded mix as a professional club.
		for raw in person.get("career_chronicle",{}).get("teams",[]):
			if not raw is Array or raw.size()!=2 or not raw[1] is String: continue
			var tag: String=raw[1]
			if tag.begins_with("MIX:") or destinations.has(str(raw[0])+"/"+tag): continue
			_career_event(rows,seen,today,raw[0],"team","Команда в хронике",ClubNames.club_display_name(tag) if not tag.is_empty() else "Без профессиональной команды",tag)
	# Named titles require actual event participation for the champion club.
	# Archive is bounded; aggregate honors stay in the achievement showcase.
	var events: Array=c.get("tournaments",{}).get("archive",[])
	for raw in events:
		if not raw is Dictionary or not bool(raw.get("finished",false)): continue
		var champion := str(raw.get("champion",""))
		var name := str(raw.get("name",""))
		var start: Variant=raw.get("start")
		if champion.is_empty() or name.is_empty() or not (start is int or start is float): continue
		var played: Dictionary=raw.get("award_players",{}).get(id,{})
		if int(played.get("clubs",{}).get(champion,0))<=0: continue
		_career_event(rows,seen,today,int(start)+3,"title","Победа в турнире",name+" · "+ClubNames.club_display_name(champion),str(raw.get("tier",""))+"/"+str(raw.get("edition",""))+"/"+str(start))
	var awards: Dictionary=c.get("annual_awards",{})
	for bucket in awards.get("active",{}).values()+awards.get("years",{}).values():
		if not bucket is Dictionary: continue
		for raw in bucket.get("events",[]):
			if not raw is Dictionary or raw.get("mvp",{}).get("id")!=id: continue
			_career_event(rows,seen,today,raw.get("day"),"mvp","MVP",str(raw.get("name","")),str(raw.get("key","")))
	# Earliest retained official map is not necessarily the actual debut.
	var first := {}
	var latest := {}
	var evidence = preload("res://scripts/identity_pro_evidence.gd")
	for raw in c.get("pro_stats",{}).get("maps",[]):
		if not raw is Dictionary or not raw.get("rows") is Array: continue
		var day: Variant=raw.get("day")
		if not (day is int or day is float) or int(day)<1 or int(day)>today: continue
		var personal: Array=[]
		for row in raw["rows"]:
			if row is Array and row.size()>=11 and row[0]==id: personal=row
		if personal.is_empty(): continue
		var board: Array=[]
		for row in raw["rows"]:
			if not row is Array or row.size()<11: break
			board.append({"id":row[0],"team":row[2],"rating":row[9]})
		if not evidence.board_valid(board): continue
		var tag := str(raw.get("a" if int(personal[2])==0 else "b",""))
		var detail := tag+" · "+str(raw.get("event",""))+" · "+str(raw.get("map",""))
		var item := {"day":int(day),"detail":detail,"serial":int(raw.get("id",0))}
		if first.is_empty() or item["day"]<first["day"] or (item["day"]==first["day"] and item["serial"]<first["serial"]): first=item
		if latest.is_empty() or item["day"]>latest["day"] or (item["day"]==latest["day"] and item["serial"]>latest["serial"]): latest=item
	if not first.is_empty():
		_career_event(rows,seen,today,first["day"],"map","Первая сохранённая официальная карта",first["detail"],str(first["serial"]))
	if not latest.is_empty() and latest!=first:
		_career_event(rows,seen,today,latest["day"],"map","Последняя официальная карта",latest["detail"],str(latest["serial"]))
	rows.sort_custom(func(a: Dictionary,b: Dictionary): return int(a["day"])>int(b["day"]) if a["day"]!=b["day"] else str(a["kind"])+str(a["detail"])<str(b["kind"])+str(b["detail"]))
	return rows

static func _career_timeline(ui,parent: Control,id: String,person: Dictionary) -> void:
	if not preload("res://scripts/identity_pro_evidence.gd").person_id(id): return
	var card := _identity_card(parent,Color("#79b5e8"))
	card.name="LinkCareerTimeline"
	var head:=Desk.h(card)
	label(head,"История карьеры",22,INK).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var detail:=VBoxContainer.new()
	var toggle:=button(ui,head,"Открыть хронологию",func(): pass,Color("#79b5e8"))
	toggle.name="LinkCareerExpand"
	Desk.action(toggle,false,"EVENTS",253)
	toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	card.add_child(detail)
	detail.hide()
	toggle.pressed.connect(func():
		if detail.visible:
			detail.hide()
			toggle.text="Открыть хронологию"
			return
		for child in detail.get_children():
			detail.remove_child(child)
			child.queue_free()
		var rows := _career_timeline_rows(ui,ui.career,id,person)
		if rows.is_empty():
			label(detail,"Здесь появятся контракты, официальные карты и турнирные награды, как только в карьере будут подтверждённые записи.",16,Desk.DIM)
		else:
			var calendar = preload("res://scripts/career_calendar.gd")
			var list := VBoxContainer.new()
			list.add_theme_constant_override("separation",6)
			detail.add_child(list)
			for event in rows.slice(0,40):
				var tint := Color("#efc36c") if event["kind"] in ["title","mvp"] else Color("#79b5e8") if event["kind"]=="map" else CYAN
				var tile := panel(list,Color("#151d2b"))
				var skin := style(Color("#151d2b"),tint.darkened(0.65))
				skin.border_width_left=3
				tile.get_parent().add_theme_stylebox_override("panel",skin)
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation",10)
				tile.add_child(row)
				var mark := TextureRect.new()
				var emblem := "pro_title" if event["kind"]=="title" else "mvp" if event["kind"]=="mvp" else "top20" if event["kind"]=="map" else "aim_peak"
				mark.texture=_achievement_icon(emblem,Color("#efc36c") if emblem=="pro_title" else Color("#eaa1cb") if emblem=="mvp" else Color("#79b5e8") if emblem=="top20" else PURPLE)
				mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
				mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				mark.custom_minimum_size=Vector2(42,42)
				mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
				row.add_child(mark)
				var info := VBoxContainer.new()
				info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				info.add_theme_constant_override("separation",2)
				row.add_child(info)
				label(info,calendar.date_text(int(event["day"])),12,MUTED)
				label(info,str(event["caption"]),15,tint)
				label(info,str(event["detail"]),14,INK)
			label(detail,"Показано %d из %d сохранённых записей"%[mini(40,rows.size()),rows.size()],12,MUTED)
		detail.show()
		toggle.text="Свернуть хронологию")
	var load_timeline:=func():
		if card.is_visible_in_tree() and detail.get_child_count()==0 and not toggle.disabled:
			toggle.pressed.emit()
	card.visibility_changed.connect(load_timeline)
	load_timeline.call()

static func _career_view(ui,pane: Control,id: String,profile: Dictionary,person: Dictionary) -> void:
	var sections:=_profile_split(ui,pane,0.93)
	_achievement_showcase(ui,sections[0],id,profile)
	_career_timeline(ui,sections[1],id,person)

static func _achievement_showcase(ui,parent: Control,id: String,p: Dictionary) -> void:
	if id.is_empty() or id.begins_with("npc_alt_") or bool(p.get("is_alias",false)): return
	var c: Dictionary=ui.career
	var rows: Array=[]
	var orange := Color("#ff864b")
	var gold := Color("#efc36c")
	# An account peak is not a personal award. Never use a previous holder's
	# person-wide peak or merge separate accounts; show the account nickname.
	if id=="you":
		for slot in c.get("faceit_accounts",{}).get("own",{}):
			var account: Variant=c["faceit_accounts"]["own"][slot]
			if not account is Dictionary or not LinkConnections.own_public(account) or not LinkConnections.own_connected(c,str(slot)): continue
			var peak: Variant=Accounts.value(c,str(slot),"peak_elo",0)
			var played: Variant=Accounts.value(c,str(slot),"matches",0)
			if (peak is int or peak is float) and int(peak)>=100 and (played is int or played is float) and int(played)>0:
				_achievement_add(rows,"faceit","Пик FACEIT",int(peak),str(account.get("name","FACEIT"))+" · ELO",orange)
	elif LinkConnections.public_npc(c,p):
		var peak: Variant=p.get("peak_elo",p.get("faceit_account_payload",{}).get("peak_elo",0))
		if (peak is int or peak is float) and int(peak)>=100 and int(p.get("matches",0))>0:
			_achievement_add(rows,"faceit","Пик FACEIT",int(peak),str(p.get("name","FACEIT"))+" · ELO",orange)
	var dm: Dictionary=c.get("cybershoke",{}).get("records",{}).get(id,{})
	if dm.get("id")==id and int(dm.get("combat_version",0))==2 and int(dm.get("day",0))>0 and int(dm.get("day",0))<=int(c.get("day",1)):
		_achievement_add(rows,"dm","Рекорд DM · Классика",int(dm.get("k",0)),str(dm.get("map",""))+" · "+str(dm.get("weapon",""))+" · "+"убийств / 15 мин.",CYAN)
	var arena_book: Variant=c.get("cybershoke",{}).get("arena_records")
	if arena_book is Dictionary and arena_book.get("records") is Dictionary:
		var arena_pb: Variant=arena_book.records.get(id)
		if arena_pb is Dictionary and arena_pb.get("id")==id and int(arena_pb.get("combat_version",0))==3 and int(arena_pb.get("day",0))>0 and int(arena_pb["day"])<=int(c.get("day",1)):
			_achievement_add(rows,"dm","Рекорд DM · Арена",int(arena_pb.get("k",0)),str(arena_pb.get("map",""))+" · "+str(arena_pb.get("weapon",""))+" · убийств / 15 мин.",CYAN)
	var aim: Dictionary=c.get("aim_hub",{})
	var duels: Dictionary=aim if id=="you" else aim.get("npc_stats",{}).get(id,{})
	if int(duels.get("played",0))>0:
		_achievement_add(rows,"aim_peak","Пик AIM HUB",int(duels.get("peak",0)),"ELO · 1×1",PURPLE)
	_achievement_add(rows,"aim_cup","Кубки AIM HUB",int(duels.get("titles" if id=="you" else "cup_titles",0)),"Выигранные кубки",PURPLE)
	# Public professional honors already use person IDs, not account slots.
	var honors: Dictionary=c.get("annual_awards",{}).get("honors",{}).get(id,{})
	_achievement_add(rows,"pro_title","Титулы HLTV / PRO",int(honors.get("titles",0)),"Официальные турниры",gold)
	_achievement_add(rows,"mvp","MVP",int(honors.get("mvps",0)),"Награды турниров",Color("#eaa1cb"))
	_achievement_add(rows,"top20","HLTV TOP 20",int(honors.get("top20",0)),"Годовой рейтинг",Color("#79b5e8"))
	_achievement_add(rows,"number_one","HLTV #1",int(honors.get("number_one",0)),"Лучший игрок года",gold)
	# Editorial order only: prestigious actual honors first, then account
	# records. Do not rank players or compare unrelated units.
	var priority := ["number_one","pro_title","mvp","top20","aim_cup","dm","aim_peak","faceit"]
	var featured := 0
	if id=="you":
		var config: Variant=c.get("link_channels",{}).get("profile_style",{})
		if config is Dictionary: featured=clampi(int(config.get("showcase",0)),0,4)
	else:
		var person := Accounts.owner(c,id)
		if person.is_empty(): person=p
		featured=int(LinkIdentity.appearance(person,id)["showcase"])
	var groups := [[],["faceit"],["dm"],["aim_cup","aim_peak"],["number_one","pro_title","mvp","top20"]]
	var preferred: Array=groups[featured]
	for kind in preferred: priority.erase(kind)
	priority=preferred+priority
	rows.sort_custom(func(a: Dictionary,b: Dictionary): return priority.find(a["kind"])<priority.find(b["kind"]) if a["kind"]!=b["kind"] else str(a["detail"])<str(b["detail"]))
	var card := _identity_card(parent,gold)
	card.name="LinkAchievementShowcase"
	label(card,"Витрина достижений",22,INK)
	label(card,"Только сохранённые публичные рекорды и награды. Пики ELO относятся к аккаунтам.",13,MUTED)
	if rows.is_empty():
		label(card,"Пока нет доступных достижений.",14,MUTED)
		return
	var grid := GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	card.add_child(grid)
	for achievement in rows:
		var tint: Color=achievement["tint"]
		var bg := Color("#141a24").lerp(tint,0.07)
		var tile := panel(grid,bg)
		var skin := style(bg,tint.darkened(0.55))
		skin.border_width_top=2
		skin.set_corner_radius_all(8)
		tile.get_parent().add_theme_stylebox_override("panel",skin)
		var mark := TextureRect.new()
		mark.texture=_achievement_icon(str(achievement["kind"]),tint)
		mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.custom_minimum_size=Vector2(0,62)
		mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tile.add_child(mark)
		var caption := label(tile,str(achievement["caption"]),14,tint)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var number := label(tile,str(achievement["value"]),26,INK)
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var detail := label(tile,str(achievement["detail"]),12,MUTED)
		detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_responsive_grid(card,grid,mini(rows.size(),3),mini(rows.size(),2),770.0)

static func _comparison_ratio(n: int,d: int,scale: float=1.0) -> Variant:
	return float(n)*scale/float(d) if d>0 else null

static func _comparison_faceit(ui,p: Dictionary,allowed: bool) -> Dictionary:
	if not allowed: return {}
	var recent := preload("res://scripts/faceit_recent_stats.gd").stats(p)
	var count := int(recent.get("count",0))
	var elo: Variant=p.get("elo")
	return {"elo":elo if elo is int or elo is float else null,"count":count,"kd":recent["kd"] if bool(recent["kd_available"]) else null,"wr":recent["winrate"] if count>0 else null,"adr":recent["adr"] if float(recent["adr"])>=0 else null}

static func _comparison_dm(c: Dictionary,id: String) -> Dictionary:
	var report := preload("res://scripts/mode_daily_stats.gd").report(c.get("cybershoke",{}),id,int(c.get("day",1)),30)
	var minutes := 0
	var kills := 0
	var deaths := 0
	var hs := 0
	for entry in report["days"].values():
		for row in entry.get("weapons",{}).values():
			if not row is Array or row.size()<4: continue
			minutes+=int(row[0])
			kills+=int(row[1])
			deaths+=int(row[2])
			hs+=int(row[3])
	if minutes<=0: return {}
	return {"minutes":minutes,"kills":kills,"kd":_comparison_ratio(kills,deaths),"hs":_comparison_ratio(hs,kills,100.0),"kpm":_comparison_ratio(kills,minutes)}

static func _comparison_aim(c: Dictionary,p: Dictionary,id: String) -> Dictionary:
	var s: Dictionary=c.get("aim_hub",{})
	var r: Dictionary=s if id=="you" else s.get("npc_stats",{}).get(id,{})
	var played := int(r.get("played",0))
	var rating := int(preload("res://scripts/aim_hub.gd").rating(c,p))
	return {"elo":rating if rating>0 else null,"peak":r.get("peak") if played>0 else null,"played":played,"wr":_comparison_ratio(int(r.get("wins",0)),played,100.0),"titles":int(r.get("titles" if id=="you" else "cup_titles",0))}

static func _comparison_pro(c: Dictionary,id: String) -> Dictionary:
	var report := preload("res://scripts/identity_pro_dossier.gd").build(c,id)
	if report.is_empty(): return {}
	var maps := int(report.get("maps",0))
	return {"maps":maps,"wr":_comparison_ratio(int(report.get("wins",0)),maps,100.0),"rating":report.get("rating") if maps>0 else null,"titles":report.get("honors",{}).get("titles"),"mvps":report.get("honors",{}).get("mvps")}

static func _comparison_value(value: Variant,format: String) -> String:
	if value==null or not (value is int or value is float) or not is_finite(float(value)): return "—"
	return format%value

static func _comparison_section(parent: Control,title: String,period: String,accent: Color,bg: Color,ours: Dictionary,theirs: Dictionary,metrics: Array,opponent: String) -> void:
	var card:=Desk.card(parent,1.0,bg,12)
	card.add_theme_constant_override("separation",4)
	var skin:=Desk.box(bg,accent.darkened(0.65),15,12)
	skin.border_width_top=2
	card.get_parent().add_theme_stylebox_override("panel",skin)
	var heading:=Desk.h(card)
	Desk.line(heading,title,20,accent,false)
	Desk.line(heading,period,14,Desk.DIM).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var head:=Desk.h(card,6)
	for caption in ["Показатель","Ты",opponent]:
		var item:=Desk.line(head,caption,16,Desk.DIM)
		if head.get_child_count()>1: item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		item.tooltip_text=caption
		item.mouse_filter=Control.MOUSE_FILTER_PASS
	divider(card)
	for metric in metrics:
		var line:=Desk.h(card,6)
		line.custom_minimum_size.y=34
		var caption:=Desk.line(line,str(metric[0]),16,Desk.DIM)
		caption.tooltip_text=metric[0]
		caption.mouse_filter=Control.MOUSE_FILTER_PASS
		var left: Variant=ours.get(metric[1])
		var right: Variant=theirs.get(metric[1])
		var comparable := (left is int or left is float) and (right is int or right is float)
		for index in range(2):
			var value: Variant=left if index==0 else right
			var other: Variant=right if index==0 else left
			var tint:=accent if comparable and float(value)>float(other) else INK
			var item:=Desk.line(line,_comparison_value(value,str(metric[2])),18,tint if value!=null else Desk.DIM)
			item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			if tint==accent: item.add_theme_font_override("font",heading_font(item.get_theme_default_font()))

static func _comparison_card(ui,parent: Control,id: String,p: Dictionary) -> void:
	if id=="you" or id.is_empty() or id.begins_with("npc_alt_") or bool(p.get("is_alias",false)): return
	var card := _identity_card(parent,PURPLE)
	var heading:=Desk.h(card)
	label(heading,"Сравнение игроков",22,INK).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var toggle:=button(ui,heading,"Сравнить с собой",func(): pass,PURPLE)
	Desk.action(toggle,false,"",225)
	toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	toggle.name="LinkCompareToggle"
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation",8)
	card.add_child(detail)
	detail.hide()
	toggle.pressed.connect(func():
		if detail.visible:
			detail.hide()
			toggle.text="Сравнить с собой"
			return
		for child in detail.get_children():
			detail.remove_child(child)
			child.queue_free()
		var c: Dictionary=ui.career
		var own := World.profile(c,"you")
		var slot := Accounts.active_id(c)
		var account: Variant=c.get("faceit_accounts",{}).get("own",{}).get(slot)
		var verification := LinkConnections.visibility_snapshot(c)
		var own_public := account is Dictionary and LinkConnections.own_public(account) and LinkConnections.own_connected(c,slot,verification)
		var npc_public := LinkConnections.public_npc(c,p,verification)
		var player: Dictionary=preload("res://scripts/link_private_inbox.gd").author(c,id,true)
		var nickname:=str(player.get("name","Собеседник"))
		var grid:=GridContainer.new()
		grid.columns=2
		grid.add_theme_constant_override("h_separation",12)
		grid.add_theme_constant_override("v_separation",12)
		detail.add_child(grid)
		_responsive_grid(detail,grid,2,1,1180)
		var face_note := "Текущий аккаунт · последние 20 матчей"
		if not own_public or not npc_public:
			face_note+=" · "+"Скрытые аккаунты: —"
		_comparison_section(grid,"FACEIT",face_note,Color("#ff864b"),Color("#211916"),_comparison_faceit(ui,own,own_public),_comparison_faceit(ui,p,npc_public),[
			["ELO","elo","%d"],["Матчи в выборке","count","%d"],["K/D","kd","%.2f"],["WR","wr","%.1f%%"],["ADR","adr","%.0f"]],nickname)
		_comparison_section(grid,"CYBERSHOKE","Последние 30 игровых дней · записанные тренировки",CYAN,Color("#102326"),_comparison_dm(c,"you"),_comparison_dm(c,id),[
			["Минуты","minutes","%d"],["Убийства","kills","%d"],["K/D","kd","%.2f"],["HS%","hs","%.1f%%"],["K/MIN","kpm","%.2f"]],nickname)
		_comparison_section(grid,"AIM HUB","Карьерная статистика дуэлей",PURPLE,Color("#20182d"),_comparison_aim(c,own,"you"),_comparison_aim(c,p,id),[
			["ELO","elo","%d"],["Макс. ELO","peak","%d"],["Дуэли","played","%d"],["WR","wr","%.1f%%"],["Кубки","titles","%d"]],nickname)
		_comparison_section(grid,"HLTV / PRO","Сохранённые официальные карты · награды",Color("#79b5e8"),Color("#162332"),_comparison_pro(c,"you"),_comparison_pro(c,id),[
			["Карты","maps","%d"],["WR","wr","%.1f%%"],["RATING","rating","%.2f"],["Титулы","titles","%d"],["MVP","mvps","%d"]],nickname)
		label(detail,"Только открытые показатели. Цветом отмечено большее значение. Прочерк означает, что данных нет.",15,Desk.DIM)
		detail.show()
		toggle.text="Свернуть сравнение")
	var show_compare:=func():
		if card.is_visible_in_tree() and not detail.visible and not toggle.disabled:
			toggle.pressed.emit()
	card.visibility_changed.connect(show_compare)
	show_compare.call()

# A calendar cell summarizes retained public evidence, never offline status.
# Different units stay separate; the combined view counts active platforms.
static func _calendar_credit(days: Dictionary,day: Variant,key: String,amount: int,first: int,today: int) -> void:
	if not (day is int or day is float) or not is_finite(float(day)) or float(day)!=floorf(float(day)) or int(day)<first or int(day)>today or amount<=0: return
	var d := int(day)
	var entry: Dictionary=days.get(d,{})
	entry[key]=int(entry.get(key,0))+amount
	days[d]=entry

static func _calendar_day_valid(value: Variant,first: int,today: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floorf(float(value)) and int(value)>=first and int(value)<=today

static func _calendar_match_fingerprint(row: Dictionary) -> String:
	return JSON.stringify([
		int(row.get("day",0)),str(row.get("map","")).to_upper(),str(row.get("score","")),
		int(row.get("kills",-1)),int(row.get("deaths",-1)),int(row.get("assists",-1)),
		str(row.get("rating","")),int(row.get("elo_before",-1)),int(row.get("elo_after",-1)),
		int(row.get("finished_at",-1)),int(row.get("number",-1))
	])

# Histories from old saves can overlap after account migration. Deduplicate by
# the real match id first, then by the complete recorded scoreboard fingerprint.
static func _calendar_add_match(out: Array,indexes: Dictionary,raw: Variant,first: int,today: int) -> void:
	if not raw is Dictionary: return
	var row: Dictionary=raw
	if not _calendar_day_valid(row.get("day",0),first,today): return
	if bool(row.get("generated_history",false)) or row.has("prehistory_id"): return
	var match_id:=str(row.get("profile_match_id",row.get("match_id","")))
	var map_name:=str(row.get("map","")).strip_edges()
	var score:=str(row.get("score","")).strip_edges()
	if match_id.is_empty() and map_name.is_empty() and score.is_empty(): return
	var fingerprint:="row:"+_calendar_match_fingerprint(row)
	var identity:="match:"+match_id if not match_id.is_empty() else fingerprint
	var existing_index:=int(indexes.get(identity,indexes.get(fingerprint,-1)))
	if existing_index>=0 and existing_index<out.size():
		var existing: Dictionary=out[existing_index]
		for field in row:
			if not existing.has(field) or existing[field]==null or (existing[field] is String and str(existing[field]).is_empty()):
				existing[field]=row[field]
		out[existing_index]=existing
		indexes[identity]=existing_index
		indexes[fingerprint]=existing_index
		return
	var copy: Dictionary=row.duplicate(true)
	var new_index:=out.size()
	out.append(copy)
	indexes[identity]=new_index
	indexes[fingerprint]=new_index

static func _calendar_faceit_matches(c: Dictionary,id: String,p: Dictionary,first: int,today: int) -> Array:
	var histories: Array=[]
	if id=="you":
		# The self profile is private to the player. Its active FACEIT history is
		# stored in faceit_history, not in the public-account history field.
		var profile_history: Variant=p.get("history",[])
		if profile_history is Array: histories.append(profile_history)
		var active_slot:=Accounts.active_id(c)
		if not active_slot.is_empty():
			var own_accounts: Variant=c.get("faceit_accounts",{}).get("own",{})
			var account: Variant=own_accounts.get(active_slot,{}) if own_accounts is Dictionary else {}
			var legacy_data: Variant=account.get("data",{}) if account is Dictionary else {}
			for key in ["faceit_history","history","match_archive"]:
				var rows: Variant=Accounts.value(c,active_slot,key,[])
				if rows is Array and not rows.is_empty():
					histories.append(rows)
				elif legacy_data is Dictionary:
					var old_rows: Variant=legacy_data.get(key,[])
					if old_rows is Array: histories.append(old_rows)
	elif LinkConnections.public_npc(c,p):
		for key in ["history","faceit_history","match_archive"]:
			var rows: Variant=p.get(key,[])
			if rows is Array: histories.append(rows)
		var payload: Variant=p.get("faceit_account_payload",{})
		if payload is Dictionary:
			for key in ["history","match_archive"]:
				var rows: Variant=payload.get(key,[])
				if rows is Array: histories.append(rows)
	else:
		return []
	var out: Array=[]
	var indexes: Dictionary={}
	for history in histories:
		if not history is Array: continue
		for raw in history:
			_calendar_add_match(out,indexes,raw,first,today)
	# A real archived scoreboard can outlive a short legacy history array.
	# For the human profile, only use this fallback when there is one owned
	# FACEIT account, so results from separate accounts are never mixed.
	var recover_archive:=id!="you"
	if id=="you":
		var inventory: Variant=c.get("faceit_accounts",{}).get("own",{})
		recover_archive=inventory is Dictionary and inventory.size()<=1
	if recover_archive:
		var archive: Variant=c.get("profile_match_archive",{})
		var maps: Variant=archive.get("maps",{}) if archive is Dictionary else {}
		if maps is Dictionary:
			for key in maps:
				var card: Variant=maps[key]
				if not card is Dictionary or not _calendar_day_valid(card.get("day",0),first,today): continue
				var board: Variant=card.get("scoreboard",[])
				if not board is Array: continue
				for player in board:
					if not player is Dictionary or str(player.get("id",""))!=id: continue
					var side:=int(player.get("team",-1))
					var a:=int(card.get("our_score",-1))
					var b:=int(card.get("enemy_score",-1))
					if side not in [0,1] or a<0 or b<0: break
					var own:=a if side==0 else b
					var against:=b if side==0 else a
					var recovered: Dictionary=player.duplicate(true)
					recovered.merge({
						"id":id,"day":int(card["day"]),"map":str(card.get("map","")),
						"score":"%d:%d"%[own,against],"won":own>against,
						"profile_match_id":str(key),"team":side,
						"our_score":own,"enemy_score":against,"rounds":a+b
					},true)
					for field in ["started_at","finished_at"]:
						if card.has(field): recovered[field]=card[field]
					_calendar_add_match(out,indexes,recovered,first,today)
					break
	out.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var ad:=int(a.get("day",0))
		var bd:=int(b.get("day",0))
		if ad!=bd: return ad>bd
		return int(a.get("finished_at",0))>int(b.get("finished_at",0))
	)
	return out

static func _calendar_since(report: Dictionary) -> int:
	var since:=maxi(0,int(report.get("since",0)))
	if since>0: return since
	var rows: Variant=report.get("days",{})
	if rows is Dictionary:
		for key in rows:
			var text_key:=str(key)
			if not text_key.is_valid_int(): continue
			var day:=int(text_key)
			if day>0 and (since==0 or day<since): since=day
	return since

static func _calendar_data(c: Dictionary,id: String,p: Dictionary,first: int,today: int,faceit_matches: Array=[]) -> Dictionary:
	var days := {}
	var daily = preload("res://scripts/mode_daily_stats.gd")
	var dm_state: Dictionary=c.get("cybershoke",{}) if c.get("cybershoke",{}) is Dictionary else {}
	var aim_state: Dictionary=c.get("aim_hub",{}) if c.get("aim_hub",{}) is Dictionary else {}
	var dm_report: Dictionary=daily.report(dm_state,id,today,90)
	var aim_report: Dictionary=daily.report(aim_state,id,today,90)
	var dm_since:=_calendar_since(dm_report)
	var aim_since:=_calendar_since(aim_report)
	for stamp in dm_report.get("days",{}):
		var entry: Variant=dm_report["days"][stamp]
		if not entry is Dictionary: continue
		var minutes:=0
		for row in entry.get("weapons",{}).values():
			if row is Array and row.size()>=4: minutes+=maxi(0,int(row[0]))
		_calendar_credit(days,int(stamp),"dm",minutes,first,today)
	for stamp in aim_report.get("days",{}):
		var entry: Variant=aim_report["days"][stamp]
		if not entry is Dictionary: continue
		_calendar_credit(days,int(stamp),"aim",int(entry.get("played",0)),first,today)
		_calendar_credit(days,int(stamp),"cups",int(entry.get("titles",0)),first,today)

	# Older saves kept exact completed DM sessions plus compact 15-minute
	# comparison windows. Merge them by day with max(), never double-count both.
	var legacy_dm_minutes: Dictionary={}
	if id=="you":
		var dm_history: Variant=dm_state.get("history",[])
		if dm_history is Array:
			for session in dm_history:
				if not session is Dictionary: continue
				var session_day: Variant=session.get("day",0)
				if not _calendar_day_valid(session_day,first,today): continue
				if dm_since>0 and int(session_day)>=dm_since: continue
				var minutes:=maxi(0,int(session.get("minutes",0)))
				if minutes>0:
					legacy_dm_minutes[int(session_day)]=int(legacy_dm_minutes.get(int(session_day),0))+minutes
	var sample_dm_minutes: Dictionary={}
	var samples_root: Variant=dm_state.get("comparison_samples",{})
	var samples: Variant=samples_root.get(id,[]) if samples_root is Dictionary else []
	if samples is Array:
		var weapons: Array=["AK-47","M4A1-S","M4A4","AWP","Desert Eagle","USP-S","Glock-18"]
		for sample in samples:
			if not sample is Array or sample.size()!=8: continue
			var sample_day: Variant=sample[0]
			if not _calendar_day_valid(sample_day,first,today): continue
			if dm_since>0 and int(sample_day)>=dm_since: continue
			var map_index: Variant=sample[1]
			if not (map_index is int or map_index is float) or not is_finite(float(map_index)) or float(map_index)!=floorf(float(map_index)) or int(map_index)<0 or int(map_index)>=preload("res://scripts/dm_view/maps/catalog.gd").ARCHIVE.size(): continue
			if not str(sample[2]) in weapons: continue
			var day_key:=int(sample_day)
			sample_dm_minutes[day_key]=int(sample_dm_minutes.get(day_key,0))+15
	var legacy_dm_days: Dictionary=legacy_dm_minutes.duplicate()
	for sample_day in sample_dm_minutes:
		legacy_dm_days[int(sample_day)]=maxi(int(legacy_dm_days.get(int(sample_day),0)),int(sample_dm_minutes[sample_day]))
	for legacy_day in legacy_dm_days:
		_calendar_credit(days,int(legacy_day),"dm",int(legacy_dm_days[legacy_day]),first,today)

	# Older AIM saves recorded every completed duel in the result history. New
	# daily buckets supersede those rows from their own start day onward.
	var legacy_duels: Array=[]
	if id=="you":
		var personal_history: Variant=aim_state.get("history",[])
		if personal_history is Array: legacy_duels=personal_history
	else:
		var npc_history: Variant=aim_state.get("npc_history",[])
		if npc_history is Array:
			for row in npc_history:
				if row is Dictionary and (str(row.get("a",""))==id or str(row.get("b",""))==id):
					legacy_duels.append(row)
		if legacy_duels.is_empty():
			var npc_stats: Variant=aim_state.get("npc_stats",{})
			var person_stats: Variant=npc_stats.get(id,{}) if npc_stats is Dictionary else {}
			var recent: Variant=person_stats.get("recent",[]) if person_stats is Dictionary else []
			if recent is Array: legacy_duels=recent
	for duel in legacy_duels:
		if not duel is Dictionary: continue
		var duel_day: Variant=duel.get("day",0)
		if not _calendar_day_valid(duel_day,first,today): continue
		if aim_since>0 and int(duel_day)>=aim_since: continue
		_calendar_credit(days,duel_day,"aim",1,first,today)

	var matches: Array=faceit_matches if not faceit_matches.is_empty() else _calendar_faceit_matches(c,id,p,first,today)
	for entry in matches:
		if entry is Dictionary:
			_calendar_credit(days,entry.get("day",0),"faceit",1,first,today)

	var serials := {}
	var maps: Array=c.get("pro_stats",{}).get("maps",[])
	for raw in maps:
		if raw is Dictionary and (raw.get("id") is int or raw.get("id") is float):
			var serial := int(raw["id"])
			serials[serial]=int(serials.get(serial,0))+1
	var evidence = preload("res://scripts/identity_pro_evidence.gd")
	for raw in maps:
		if not raw is Dictionary or not raw.get("rows") is Array or int(raw.get("id",0))<=0 or int(serials.get(int(raw.get("id",0)),0))!=1: continue
		var day: Variant=raw.get("day")
		if not _calendar_day_valid(day,first,today): continue
		var board: Array=[]
		var played := false
		for row in raw["rows"]:
			if not row is Array or row.size()<11: break
			board.append({"id":row[0],"team":row[2],"rating":row[9]})
			if row[0]==id: played=true
		if played and evidence.board_valid(board): _calendar_credit(days,day,"pro",1,first,today)

	# Current saves persist completed professional sessions per participant.
	# The human profile is a view, so its ledger lives on the career dictionary.
	var activity_owner: Dictionary=c if id=="you" else Accounts.owner(c,id)
	if activity_owner.is_empty(): activity_owner=p
	var activity_state: Variant=activity_owner.get("npc_activity",{})
	var calendar_history: Variant=activity_state.get("calendar",{}) if activity_state is Dictionary else {}
	if calendar_history is Dictionary:
		for stamp in calendar_history:
			var day_text:=str(stamp)
			if not day_text.is_valid_int(): continue
			var activity_day:=int(day_text)
			var record: Variant=calendar_history[stamp]
			if not record is Dictionary: continue
			for key in ["pro_individual_sessions","pro_individual_minutes","pro_team_sessions","pro_team_minutes","pro_demo","pro_tactics","pro_opponent","pro_bootcamp","pro_scrims"]:
				var amount: Variant=record.get(key,0)
				if amount is int or amount is float:
					if is_finite(float(amount)): _calendar_credit(days,activity_day,key,maxi(0,int(amount)),first,today)

	# Older saves kept exact participants for scrim reports, but not for team
	# practice. Backfill only scoreboards that prove this player took part.
	var club_state: Variant=c.get("club_market",{})
	var clubs: Variant=club_state.get("clubs",{}) if club_state is Dictionary else {}
	var team_state: Variant=c.get("team_life",{})
	var team_logs: Variant=team_state.get("teams",{}) if team_state is Dictionary else {}
	var legacy_scrims: Dictionary={}
	if clubs is Dictionary and team_logs is Dictionary:
		for team_key in team_logs:
			if not clubs.has(team_key): continue
			var log: Variant=team_logs[team_key]
			if not log is Dictionary: continue
			var history: Variant=log.get("history",[])
			if not history is Array: continue
			for event in history:
				if not event is Dictionary or str(event.get("kind",""))!="SCRIM": continue
				var event_day: Variant=event.get("day",0)
				if not _calendar_day_valid(event_day,first,today): continue
				var scrim_day:=int(event_day)
				var report: Variant=event.get("report",{})
				if not report is Dictionary: continue
				var board: Variant=report.get("board",[])
				if not board is Array: continue
				var played_scrim:=false
				for row in board:
					if row is Dictionary and str(row.get("id",""))==id:
						played_scrim=true
						break
				if played_scrim: legacy_scrims[scrim_day]=int(legacy_scrims.get(scrim_day,0))+1
	for raw_day in legacy_scrims:
		var scrim_day:=int(raw_day)
		var current: Variant=days.get(scrim_day,{})
		var recorded:=int(current.get("pro_scrims",0)) if current is Dictionary else 0
		_calendar_credit(days,scrim_day,"pro_scrims",maxi(0,int(legacy_scrims[raw_day])-recorded),first,today)
	return days

static func _calendar_level(entry: Dictionary,mode: int) -> int:
	match mode:
		1: return mini(4,int(entry.get("faceit",0)))
		2:
			var minutes := int(entry.get("dm",0))
			return mini(4,ceili(float(minutes)/30.0))
		3: return mini(4,maxi(int(entry.get("aim",0)),int(entry.get("cups",0))))
		4:
			var pro_level := int(entry.get("pro",0))+int(entry.get("pro_individual_sessions",0))+int(entry.get("pro_team_sessions",0))+int(entry.get("pro_scrims",0))
			return mini(4,pro_level)
	var total := 0
	for key in ["faceit","dm"]:
		total+=int(int(entry.get(key,0))>0)
	var has_pro_activity := int(entry.get("pro",0))+int(entry.get("pro_individual_sessions",0))+int(entry.get("pro_team_sessions",0))+int(entry.get("pro_scrims",0))
	total+=int(has_pro_activity>0)
	total+=int(int(entry.get("aim",0))>0 or int(entry.get("cups",0))>0)
	return total

static func _calendar_ru_word(count: int,one: String,few: String,many: String) -> String:
	var last_two:=posmod(count,100)
	if last_two>=11 and last_two<=14: return many
	var last:=posmod(count,10)
	if last==1: return one
	if last>=2 and last<=4: return few
	return many

static func _calendar_map_word(count: int) -> String:
	return _calendar_ru_word(count,"карта","карты","карт")

static func _calendar_detail(ui,day: int,entry: Dictionary) -> String:
	var calendar = preload("res://scripts/career_calendar.gd")
	var date: String=calendar.display_date(day,str(ui.ui_language))
	if entry.is_empty(): return date+" · "+"Нет доступных записей"
	var parts := PackedStringArray()
	if entry.has("faceit"):
		var matches_count:=maxi(0,int(entry["faceit"]))
		parts.append("FACEIT: %d %s."%[matches_count,_calendar_ru_word(matches_count,"матч","матча","матчей")])
	if entry.has("dm"): parts.append("DM: "+"%d мин."%int(entry["dm"]))
	if entry.has("aim"):
		var duels_count:=maxi(0,int(entry["aim"]))
		parts.append("AIM: %d %s"%[duels_count,_calendar_ru_word(duels_count,"дуэль","дуэли","дуэлей")])
	if entry.has("cups"):
		var cups_count:=maxi(0,int(entry["cups"]))
		parts.append("AIM: %d %s"%[cups_count,_calendar_ru_word(cups_count,"кубок","кубка","кубков")])
	if entry.has("pro"):
		var official_maps:=int(entry["pro"])
		parts.append("HLTV: %d %s"%[official_maps,_calendar_map_word(official_maps)])
	if entry.has("pro_individual_minutes"): parts.append("Инд. тренировка: %d мин."%int(entry["pro_individual_minutes"]))
	if entry.has("pro_team_minutes"): parts.append("Команда: %d мин."%int(entry["pro_team_minutes"]))
	if entry.has("pro_demo"): parts.append("Разбор демо: %d"%int(entry["pro_demo"]))
	if entry.has("pro_tactics"): parts.append("Тактика: %d"%int(entry["pro_tactics"]))
	if entry.has("pro_opponent"): parts.append("Подготовка соперника: %d"%int(entry["pro_opponent"]))
	if entry.has("pro_bootcamp"): parts.append("Буткемп: %d"%int(entry["pro_bootcamp"]))
	if entry.has("pro_scrims"):
		var scrim_maps:=int(entry["pro_scrims"])
		parts.append("Прак: %d %s"%[scrim_maps,_calendar_map_word(scrim_maps)])
	return date+" · "+" / ".join(parts)

static func _calendar_skin(tint: Color,level: int,focused: bool=false) -> StyleBoxFlat:
	var fill := Color("#202735") if level==0 else Color("#161e29").lerp(tint,0.22+0.19*level)
	var skin := style(fill,tint if focused else fill.lightened(0.10))
	skin.set_corner_radius_all(3)
	skin.set_content_margin_all(0)
	if focused:
		skin.draw_center=false
		skin.set_border_width_all(2)
	return skin

static func _calendar_archive_row(ui,parent: Control,name: String,title: String,summary: String,context: String,tint: Color,open: Callable) -> void:
	var item := button(ui,parent,"",open,tint)
	item.name=name
	item.custom_minimum_size.y=58
	item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	item.clip_contents=true
	item.tooltip_text="%s · %s\n%s\nОткрыть сохранённый отчёт"%[title,summary,context]
	item.accessibility_name="Открыть отчёт: %s, %s. %s"%[title,summary,context]
	var inset := MarginContainer.new()
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for edge in ["left","right"]: inset.add_theme_constant_override("margin_"+edge,12)
	for edge in ["top","bottom"]: inset.add_theme_constant_override("margin_"+edge,5)
	item.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := VBoxContainer.new()
	body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation",1)
	inset.add_child(body)
	var line := HBoxContainer.new()
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.add_child(line)
	var heading := label(line,title,15,INK,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.autowrap_mode=TextServer.AUTOWRAP_OFF
	heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var metric := label(line,summary+"   ›",14,tint,true)
	metric.autowrap_mode=TextServer.AUTOWRAP_OFF
	metric.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var context_line := label(body,context,12,MUTED)
	context_line.autowrap_mode=TextServer.AUTOWRAP_OFF
	context_line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	context_line.mouse_filter=Control.MOUSE_FILTER_IGNORE

static func _calendar_training_reports(ui,parent: Control,id: String,p: Dictionary,day: int,mode: int,counts: Dictionary) -> void:
	if mode not in [0,2,3]: return
	if id==str(p.get("id","")) and not id.is_empty() and not id.begins_with("npc_alt_") and not bool(p.get("is_alias",false)):
		var data = load("res://scripts/profile_mode_stats.gd")
		if mode in [0,2]:
			var visits: Array=data.dated_dm_visits(ui.career,id,day)
			var minutes:=int(counts.get("dm",0))
			if mode==2 or minutes>0 or not visits.is_empty():
				var heading := label(parent,"CYBERSHOKE · Отчёты: %d"%visits.size(),16,CYAN,true)
				heading.name="LinkActivityCalendarDMHeading"
				if minutes>0:
					label(parent,"Учтено за день: %d мин. Отчёты идут по дате начала захода."%minutes if not visits.is_empty() else "Учтено за день: %d мин."%minutes,12,MUTED)
				if visits.is_empty():
					var empty := "За этот день нет сохранённых сессий."
					if minutes>0: empty="Остался только дневной итог: отдельных отчётов в архиве нет." if id=="you" else "Доступно суммарное время. Личные отчёты игрока не публикуются."
					label(parent,empty,12,MUTED)
				else:
					var ui_report = load("res://scripts/dm_session_report_ui.gd")
					var arena = load("res://scripts/cybershoke.gd")
					var period = load("res://scripts/dm_period_view.gd")
					var open := func(session: Dictionary): ui_report.open_visit(ui,session)
					for i in range(visits.size()):
						var session: Dictionary=visits[i]
						var time: Dictionary=ui_report.visit_clock(session)
						var title: String=arena.Maps.history_label(session)
						var score: String=period.score(session)
						var detail: String="%s · Фраги / смерти %s"%[ui_report.visit_stamp(session),score]
						_calendar_archive_row(ui,parent,"LinkActivityCalendarDM_%d"%i,title,str(time["elapsed"]),detail,CYAN,open.bind(session))
		if mode in [0,3]:
			var duels: Array=data.dated_aim_duels(ui.career,p,day)
			var count:=int(counts.get("aim",0))
			if mode==3 or count>0 or int(counts.get("cups",0))>0 or not duels.is_empty():
				var heading := label(parent,"AIM HUB · Дуэли в архиве: %d"%duels.size(),16,PURPLE,true)
				heading.name="LinkActivityCalendarAimHeading"
				if duels.is_empty():
					label(parent,"Учтено за день: %d. Счёт и разбор дуэлей не сохранились."%count if count>0 else "За этот день в архиве нет дуэлей.",12,MUTED)
				else:
					if count>duels.size(): label(parent,"В календаре учтено %d, но доступен не весь архив дуэлей."%count,12,MUTED)
					var aim = load("res://scripts/aim_hub_ui.gd")
					var open := func(duel: Dictionary): aim.open_calendar_duel(ui,duel)
					for i in range(duels.size()):
						var duel: Dictionary=duels[i]
						var score: String="%d:%d"%[duel["our_score"],duel["enemy_score"]]
						var tint:=PURPLE if duel["our_score"]==duel["enemy_score"] else (Color("#73d5a1") if bool(duel["won"]) else RED)
						var detail:=PackedStringArray()
						for key in ["map","mode","calendar_kind"]:
							var value:=str(duel.get(key,"")).strip_edges()
							if not value.is_empty(): detail.append(value)
						if duel.has("elo_delta"): detail.append("Elo %+d"%int(duel["elo_delta"]))
						_calendar_archive_row(ui,parent,"LinkActivityCalendarAim_%d"%i,str(duel["name"]),score," · ".join(detail) if not detail.is_empty() else "Сохранённый результат",tint,open.bind(duel))

static func _activity_calendar(ui,parent: Control,id: String,p: Dictionary) -> void:
	if id.is_empty() or id.begins_with("npc_alt_") or bool(p.get("is_alias",false)): return
	var c: Dictionary=ui.career
	var today := int(c.get("day",1))
	var first := maxi(1,today-89)
	var faceit_matches:=_calendar_faceit_matches(c,id,p,first,today)
	var data := _calendar_data(c,id,p,first,today,faceit_matches)
	var card := _identity_card(parent,CYAN)
	card.name="LinkActivityCalendar"
	var heading:=Desk.h(card)
	label(heading,"Календарь активности",22,INK).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var calendar = preload("res://scripts/career_calendar.gd")
	var dates = preload("res://scripts/career_dates.gd")
	label(card,calendar.date_text(first)+" — "+calendar.date_text(today)+" · "+"до 90 игровых дней",13,MUTED)
	var filter := OptionButton.new()
	filter.name="LinkActivityCalendarFilter"
	for name in ["Все площадки","FACEIT","CYBERSHOKE","AIM HUB","HLTV / PRO"]: filter.add_item(name)
	filter.custom_minimum_size.x=204
	Desk.action(filter,false,"",204)
	heading.add_child(filter)
	var summary := label(card,"",15,INK)
	var detail := label(card,"",13,INK)
	detail.name="LinkActivityCalendarSelectedDay"
	var cells: Dictionary={}
	var selection:={"day":today,"mode":0}
	if not faceit_matches.is_empty(): selection["day"]=int(faceit_matches[0].get("day",today))
	# The pending clock refresh resumes after the report closes. Retain the
	# chosen date and filter only for that refresh of the same visible profile.
	var focus_key := &"link_calendar_refresh_focus"
	var pending: Variant=ui.get_meta(focus_key,{})
	if ui.has_meta(focus_key): ui.remove_meta(focus_key)
	if ui.get("live_page_refreshing")==true and pending is Dictionary and pending.get("id")==id and is_same(pending.get("career"),c):
		selection["day"]=clampi(int(pending["day"]),first,today)
		selection["mode"]=clampi(int(pending["mode"]),0,filter.item_count-1)
		filter.select(int(selection["mode"]))
	var remember := func():
		if is_instance_valid(ui) and ui.get("live_page_refreshing")==true and is_same(ui.career,c):
			ui.set_meta(focus_key,{"id":id,"career":c,"day":selection["day"],"mode":selection["mode"]})
	card.tree_exiting.connect(remember,Object.CONNECT_ONE_SHOT)
	var match_heading:=label(card,"",16,CYAN,true)
	match_heading.name="LinkActivityCalendarMatchHeading"
	var match_list:=VBoxContainer.new()
	match_list.name="LinkActivityCalendarMatchList"
	match_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	match_list.add_theme_constant_override("separation",6)
	card.add_child(match_list)
	var training := Desk.v(card,7)
	training.name="LinkActivityCalendarTrainingList"
	var render_matches := func(day: int):
		for child in match_list.get_children():
			match_list.remove_child(child)
			child.queue_free()
		var selected: Array=[]
		for entry in faceit_matches:
			if int(entry.get("day",0))==day: selected.append(entry)
		match_heading.text="FACEIT · матчи за "+calendar.date_text(day)+" · "+str(selected.size())
		if selected.is_empty():
			var empty_text: String="За выбранную дату матчей FACEIT в архиве нет."
			if faceit_matches.is_empty(): empty_text="За последние 90 игровых дней в этом сохранении не найдено доступных записей FACEIT."
			label(match_list,empty_text,12,MUTED)
			return
		var open_match := func(entry: Dictionary):
			load("res://scripts/profile_match_details_ui.gd").open(ui,{"id":id,"name":str(p.get("name",id))},entry)
		for index in range(selected.size()):
			var entry: Dictionary=load("res://scripts/profile_match_details_ui.gd").timed_entry(ui.career,id,selected[index])
			var won_value: Variant=entry.get("won")
			var tint:=CYAN
			var outcome: String="МАТЧ"
			if won_value is bool:
				if bool(won_value):
					tint=Color("#73d5a1")
					outcome="ПОБЕДА"
				else:
					tint=RED
					outcome="ПОРАЖЕНИЕ"
			var map_name:=str(entry.get("map","FACEIT MATCH")).to_upper()
			var score:=str(entry.get("score",""))
			if score.is_empty() and entry.has("our_score") and entry.has("enemy_score"):
				score="%d:%d"%[int(entry["our_score"]),int(entry["enemy_score"])]
			if score.is_empty(): score="— : —"
			var match_button:=button(ui,match_list,"",open_match.bind(entry.duplicate(true)),tint)
			match_button.name="LinkActivityCalendarMatch_%d"%index
			match_button.custom_minimum_size=Vector2(0,82)
			match_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			match_button.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
			match_button.clip_contents=true
			match_button.tooltip_text="Открыть сохранённую статистику матча"
			var inset:=MarginContainer.new()
			inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
			match_button.add_child(inset)
			inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			for edge in ["left","right"]: inset.add_theme_constant_override("margin_"+edge,8)
			for edge in ["top","bottom"]: inset.add_theme_constant_override("margin_"+edge,5)
			var line:=HBoxContainer.new()
			line.mouse_filter=Control.MOUSE_FILTER_IGNORE
			line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			line.add_theme_constant_override("separation",9)
			inset.add_child(line)
			var picture:=Art.view(Art.map_art(map_name),Vector2(62,42))
			picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
			picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
			picture.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			line.add_child(picture)
			var info:=VBoxContainer.new()
			info.mouse_filter=Control.MOUSE_FILTER_IGNORE
			info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			info.alignment=BoxContainer.ALIGNMENT_CENTER
			info.add_theme_constant_override("separation",2)
			line.add_child(info)
			var title_row:=HBoxContainer.new()
			title_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
			title_row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			title_row.add_theme_constant_override("separation",6)
			info.add_child(title_row)
			var outcome_label:=label(title_row,outcome,11,tint,true)
			outcome_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			outcome_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var map_label:=label(title_row,map_name,13,INK,true)
			map_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			map_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var score_label:=label(title_row,score,16,INK,true)
			score_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			score_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			var stats:=PackedStringArray()
			if entry.has("kills") and entry.has("deaths"):
				stats.append("K/D/A %d/%d/%d"%[int(entry.get("kills",0)),int(entry.get("deaths",0)),int(entry.get("assists",0))])
			var rating: Variant=entry.get("rating")
			if rating is int or rating is float:
				stats.append("RTG %.2f"%float(rating))
			var delta: Variant=entry.get("elo_delta_actual",entry.get("delta"))
			if delta==null and entry.has("elo_before") and entry.has("elo_after"):
				delta=int(entry["elo_after"])-int(entry["elo_before"])
			if delta is int or delta is float:
				stats.append("ELO %+d"%int(delta))
			if stats.is_empty(): stats.append("Открыть сохранённую статистику ›")
			var stats_label:=label(info," · ".join(stats),11,MUTED)
			stats_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			stats_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			stats_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var times_label:=label(info,preload("res://scripts/match_datetime.gd").interval(entry,ui.ui_language=="ru"),11,MUTED)
			times_label.name="LinkActivityMatchTime%d"%index
			times_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			times_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			times_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
			match_button.tooltip_text+="\n"+preload("res://scripts/match_datetime.gd").description(entry,ui.ui_language=="ru")
	var render_day := func(day: int,mode: int):
		var show_faceit:=mode in [0,1]
		match_heading.visible=show_faceit
		match_list.visible=show_faceit
		if show_faceit: render_matches.call(day)
		for child in training.get_children():
			training.remove_child(child)
			child.queue_free()
		_calendar_training_reports(ui,training,id,p,day,mode,data.get(day,{}))
	var legend := label(card,"",12,MUTED)
	legend.name="LinkActivityCalendarLegend"
	var refresh := func(mode: int):
		var tint: Color=[Color("#69d6a5"),Color("#ff864b"),CYAN,PURPLE,Color("#79b5e8")][clampi(mode,0,4)]
		var active := 0
		for day in cells:
			var cell: Button=cells[day]
			var level := _calendar_level(data.get(day,{}),mode)
			active+=int(level>0)
			var focused: bool=int(day)==int(selection["day"])
			cell.add_theme_stylebox_override("normal",_calendar_skin(tint,level,focused))
			cell.add_theme_stylebox_override("hover",_calendar_skin(tint,level,focused))
			cell.add_theme_stylebox_override("pressed",_calendar_skin(tint,level,focused))
			cell.add_theme_stylebox_override("focus",_calendar_skin(tint,level,true))
			var ink:=Color("#f4f6fb") if level>0 or focused else MUTED
			cell.add_theme_color_override("font_color",ink)
			cell.add_theme_color_override("font_hover_color",Color.WHITE)
			cell.add_theme_color_override("font_pressed_color",Color.WHITE)
			cell.add_theme_color_override("font_focus_color",Color.WHITE)
		summary.text="Дней с записями: %d / %d"%[active,today-first+1]
		var notes := ["Яркость: число площадок (1–4)","Яркость: 1–4+ матчей","Яркость: интервалы по 30 мин., максимум 4","Яркость: дуэли или кубки (1–4+)","Яркость: карты, тренировки и праки (1–4+)"]
		legend.text=str(notes[clampi(mode,0,4)])+" · "+"Серый: нет доступных записей, не обязательно отдых."
		legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var select_day := func(day: int):
		selection["day"]=day
		detail.text=_calendar_detail(ui,day,data.get(day,{}))
		render_day.call(day,filter.selected)
		refresh.call(filter.selected)
	var grid:=GridContainer.new()
	grid.name="LinkActivityCalendarGrid"
	grid.columns=7
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	card.add_child(grid)
	card.move_child(grid,summary.get_index()+1)
	card.move_child(legend,grid.get_index()+1)
	for name in (["Пн","Вт","Ср","Чт","Пт","Сб","Вс"] if ui.ui_language=="ru" else ["M","T","W","T","F","S","S"]):
		var day_header:=label(grid,name,11,MUTED,true)
		day_header.custom_minimum_size.y=20
		day_header.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		day_header.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		day_header.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	for offset in range(int(dates.weekday(first))):
		var leading_blank:=Control.new()
		leading_blank.custom_minimum_size.y=34
		leading_blank.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid.add_child(leading_blank)
	for day in range(first,today+1):
		var cell:=Button.new()
		cell.name="LinkActivityCalendarDay%d"%day
		cell.text=str(dates.date(day).get("day",day))
		cell.custom_minimum_size=Vector2(0,34)
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cell.add_theme_font_size_override("font_size",13)
		cell.alignment=HORIZONTAL_ALIGNMENT_CENTER
		cell.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		var tip:=_calendar_detail(ui,day,data.get(day,{}))
		cell.tooltip_text=tip
		cell.pressed.connect(select_day.bind(day))
		grid.add_child(cell)
		cells[day]=cell
	for offset in range(posmod(7-int(dates.weekday(first))-(today-first+1),7)):
		var trailing_blank:=Control.new()
		trailing_blank.custom_minimum_size.y=34
		trailing_blank.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid.add_child(trailing_blank)
	select_day.call(int(selection["day"]))
	filter.item_selected.connect(func(mode: int):
		selection["mode"]=mode
		refresh.call(mode)
		render_day.call(int(selection["day"]),mode))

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
	var card := _identity_card(parent,accent)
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
	var card := _identity_card(parent,accent)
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
	var card:=_identity_card(parent,accent)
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
		prev.disabled=page==0 or _link_busy(ui)
		next.disabled=page==pages-1 or _link_busy(ui)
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
	var card := _identity_card(parent,accent)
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
	var card := _identity_card(parent,accent)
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
			if _link_busy(ui) or target_choice.selected<0: return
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
	var card := _identity_card(parent,accent)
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
	var card := _identity_card(parent,PURPLE)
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
				var art := Art.view(_identity_banner(int(revision["accent"]),int(revision["banner"]),int(revision["motif"])),Vector2(0,82))
				art.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
				tile.add_child(art)
				label(tile,calendar.date_text(int(revision["updated"])),13,tint)
				label(tile,"После карьерного достижения" if revision["reason"]=="AWARD" else "После перехода в команду",12,MUTED)
		list.show()
		toggle.text="Свернуть историю")

static func _feed_follow_button(ui,parent: Control,id: String,accent: Color) -> void:
	var api = preload("res://scripts/link_personal_feed.gd")
	if LinkIdentity.player_author(ui.career.get("link_channels",{})).is_empty(): return
	var followed: bool = api.is_following(ui.career,id)
	var action := button(ui,parent,"В подписках" if followed else "Подписаться",func():
		if not _link_busy(ui) and api.toggle_follow(ui.career,id): ui._save_faceit_social(),accent,followed)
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
		label(tile,_wall_text(ui,data),16,INK)
		_wall_support_line(ui,tile,data,peer,tint)
		if bool(data.get("redesigned",false)): label(tile,"Также обновил оформление",12,MUTED)
	elif kind=="BIO":
		chip(tile,"ОБНОВИЛ ОПИСАНИЕ",tint)
		label(tile,str(data.get("ru" if ui.ui_language=="ru" else "en","")),16,INK)
		chip(tile,_bio_topic_label(ui,str(data.get("topic",""))),MUTED)
	elif kind=="COVER":
		chip(tile,"НОВОЕ ОФОРМЛЕНИЕ",tint)
		var art := Art.view(_identity_banner(int(data["accent"]),int(data["banner"]),int(data["motif"])),Vector2(0,86))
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
			if _link_busy(ui): return
			if api.toggle_like(ui.career,peer,serial):
				ui._save_faceit_social())

static func _personal_feed_card(ui,parent: Control,accent: Color) -> void:
	var api = preload("res://scripts/link_personal_feed.gd")
	if LinkIdentity.player_author(ui.career.get("link_channels",{})).is_empty(): return
	var card := _identity_card(parent,accent)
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
				if not _link_busy(ui) and api.toggle_follow(ui.career,peer): ui._save_faceit_social(),MUTED)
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
	var card := _identity_card(parent,PURPLE)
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
			if _link_busy(ui): return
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
			label(tile,_wall_text(ui,post),15,INK)
			_wall_support_line(ui,tile,post,id,tint)
			if bool(post.get("redesigned",false)):
				label(tile,"Обновил оформление профиля",12,MUTED)
			if own:
				var actions := HFlowContainer.new()
				tile.add_child(actions)
				button(ui,actions,"Открепить" if serial==pin else "Закрепить",func():
					if not _link_busy(ui) and LinkIdentity.pin_player(owner,serial,int(ui.career.get("day",1))): ui._save_faceit_social(),PURPLE)
				var remove := button(ui,actions,"Удалить",func(): pass,RED)
				remove.pressed.connect(func():
					if _link_busy(ui): return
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
	var card := _identity_card(parent,PURPLE)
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

static func _mode_metric_grid(body: Control,values: Array,bg: Color,accent: Color) -> void:
	var grid := GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	body.add_child(grid)
	for entry in values:
		var tile := panel(grid,bg)
		var skin := style(bg,accent.darkened(0.72))
		skin.set_corner_radius_all(7)
		skin.set_content_margin_all(7)
		skin.border_width_left=2
		tile.get_parent().add_theme_stylebox_override("panel",skin)
		tile.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.add_theme_constant_override("separation",2)
		label(tile,str(entry[0]),11,MUTED)
		var value := str(entry[1])
		var tint := accent if value!="—" else MUTED
		if str(entry[0])=="Δ ELO" and value!="—":
			tint=Color("#83d5a5") if value.begins_with("+") and value!="+0" else RED if value.begins_with("-") else INK
		var value_label := label(tile,value,20,tint)
		value_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		value_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		value_label.tooltip_text=value
		value_label.mouse_filter=Control.MOUSE_FILTER_PASS
	_responsive_grid(body,grid,3,2,340.0)

static func _dm_recent_metrics(ui,body: Control,id: String) -> void:
	var state: Dictionary=ui.career["cybershoke"] if ui.career.get("cybershoke") is Dictionary else {}
	var report: Dictionary=load("res://scripts/dm_period_view.gd").daily(state,id,int(ui.career.get("day",1)),30)
	var days: Dictionary=report.get("days",{})
	var kills := 0
	var deaths := 0
	var hs := 0
	var minutes := 0
	var best := -1
	var arena_best := -1
	var weapons := {}
	for day in days.values():
		for weapon in day.get("weapons",{}):
			var row: Array=day["weapons"][weapon]
			if row.size()<4: continue
			minutes+=int(row[0])
			kills+=int(row[1])
			deaths+=int(row[2])
			hs+=int(row[3])
			weapons[weapon]=int(weapons.get(weapon,0))+int(row[0])
		if day.has("best"): best=maxi(best,int(day["best"]["k"]))
		if day.has("arena_best"): arena_best=maxi(arena_best,int(day["arena_best"]["k"]))
	var favorite := "—"
	var favorite_minutes := 0
	for weapon in weapons:
		if int(weapons[weapon])>favorite_minutes:
			favorite=str(weapon)
			favorite_minutes=int(weapons[weapon])
	if days.is_empty():
		label(body,"Нет проверяемых записей за последние 30 дней." if report["incomplete"] else "Нет записей за последние 30 дней.",12,MUTED)
		return
	label(body,"ПОСЛЕДНИЕ 30 ДНЕЙ · %d дн. с данными"%days.size(),11,MUTED)
	if not weapons.is_empty(): label(body,"Фраги / смерти · %d / %d"%[kills,deaths],13,MUTED)
	if report["incomplete"]: label(body,"Сохранилась только часть данных.",12,MUTED)
	var can_rate: bool=minutes>0 and not report["pending"] and not report["incomplete"] and report["clockless"].is_empty()
	_mode_metric_grid(body,[
		["K/D","%.2f"%(float(kills)/deaths) if deaths>0 else "—"],
		["HS%","%.0f%%"%(100.0*hs/kills) if kills>0 else "—"],
		["K/MIN","%.1f"%(float(kills)/minutes) if can_rate else "—"],
		["МИН.",str(minutes) if minutes>0 else "—"],
		["КЛАССИКА 15М",str(best) if best>=0 else "—"],
		["ОРУЖИЕ",favorite]],Color("#153034"),CYAN)
	if arena_best>=0:
		label(body,"Арена · рекорд за 15 минут: %d K"%arena_best,13,CYAN)

static func _aim_recent_metrics(ui,body: Control,id: String,recorded: Dictionary) -> void:
	var source: Variant=recorded.get("history" if id=="you" else "recent",[])
	var recent: Array=source.slice(0,20) if source is Array else []
	var count := 0
	var wins := 0
	var rounds_for := 0
	var rounds_against := 0
	var delta := 0
	var delta_count := 0
	var form := HFlowContainer.new()
	form.add_theme_constant_override("h_separation",3)
	form.add_theme_constant_override("v_separation",3)
	for raw in recent:
		if not raw is Dictionary: continue
		var duel: Dictionary=raw
		if not duel.get("won") is bool: continue
		count+=1
		var won := bool(duel["won"])
		wins+=int(won)
		rounds_for+=int(duel.get("our_score" if id=="you" else "score",0))
		rounds_against+=int(duel.get("enemy_score" if id=="you" else "against",0))
		var delta_key := "elo_delta" if id=="you" else "delta"
		if duel.has(delta_key):
			delta+=int(duel[delta_key])
			delta_count+=1
		var tint := Color("#8cdfaf") if won else RED
		var token := PanelContainer.new()
		var token_skin := style(tint.darkened(0.82),tint.darkened(0.50))
		token_skin.set_corner_radius_all(4)
		token_skin.set_content_margin_all(3)
		token.add_theme_stylebox_override("panel",token_skin)
		form.add_child(token)
		var result := label(token,"W" if won else "L",12,tint)
		result.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		result.custom_minimum_size.x=12
		result.tooltip_text=str(duel.get("name",""))+" · "+str(duel.get("mode",""))
		token.tooltip_text=result.tooltip_text
	if count==0:
		form.free()
		label(body,"Нет сохранённых недавних дуэлей.",12,MUTED)
		return
	label(body,"ПОСЛЕДНИЕ ДУЭЛИ · %d/20"%count,11,MUTED)
	_mode_metric_grid(body,[
		["WR","%.0f%%"%(100.0*wins/count) if count>0 else "—"],
		["W / L","%d / %d"%[wins,count-wins] if count>0 else "—"],
		["Δ ELO","%+d"%delta if count>0 and delta_count==count else "—"],
		["РАУНДЫ +",str(rounds_for) if count>0 else "—"],
		["РАУНДЫ −",str(rounds_against) if count>0 else "—"],
		["СР. СЧЁТ","%.1f"%(float(rounds_for)/count) if count>0 else "—"]],Color("#2b203c"),PURPLE)
	if count>0:
		label(body,"ФОРМА · СВЕЖИЕ СЛЕВА",11,MUTED)
		body.add_child(form)
		var track := ProgressBar.new()
		track.max_value=1.0
		track.step=0.0
		track.value=float(wins)/count
		track.show_percentage=false
		track.custom_minimum_size.y=6
		var rail := style(Color("#5a293b"),Color("#5a293b"))
		rail.set_content_margin_all(0)
		rail.set_corner_radius_all(3)
		var fill := style(Color("#72cc9d"),Color("#72cc9d"))
		fill.set_content_margin_all(0)
		fill.set_corner_radius_all(3)
		track.add_theme_stylebox_override("background",rail)
		track.add_theme_stylebox_override("fill",fill)
		body.add_child(track)

# An empty state must not reveal whether a private account exists.
static func _platform_empty(ui,body: Control,title: String,detail: String,accent: Color) -> void:
	var state := panel(body,accent.darkened(0.90))
	state.get_parent().name="PlatformEmptyState"
	var skin := style(accent.darkened(0.90),accent.darkened(0.68))
	skin.set_corner_radius_all(7)
	skin.set_content_margin_all(10)
	skin.border_width_left=3
	state.get_parent().add_theme_stylebox_override("panel",skin)
	state.add_theme_constant_override("separation",4)
	label(state,title,16,INK)
	label(state,detail,12,MUTED)

static func _mode_connections(ui,parent: Control,id: String,p: Dictionary) -> void:
	var dm := _platform_card(parent,"cybershoke","CYBERSHOKE","Тренировки · DM",CYAN,Color("#102326"))
	if load("res://scripts/dm_contact_view.gd").profile(ui.career,id).is_empty():
		_platform_empty(ui,dm,"Профиль DM недоступен","Нет открытых данных о тренировках.",CYAN)
	else:
		var period=load("res://scripts/dm_period_view.gd")
		var state: Dictionary=ui.career["cybershoke"] if ui.career.get("cybershoke") is Dictionary else {}
		var coverage := {}
		var totals: Dictionary=period.lifetime(state,id,coverage)
		if period.present(totals):
			label(dm,"K/D ПО ИСТОРИИ" if coverage.get("retained",false) else "КАРЬЕРНЫЙ K/D",11,MUTED)
			label(dm,period.ratio(totals),32,CYAN)
			label(dm,"Убийства / смерти · "+period.score(totals),13,MUTED)
			label(dm,"Тренировки: "+period.duration(totals,id=="you"),13,MUTED)
		else:
			_platform_empty(ui,dm,"Нет карьерной статистики","Накопленные результаты тренировок пока отсутствуют.",CYAN)
		_dm_recent_metrics(ui,dm,id)
		_platform_action(ui,dm,"Профиль DM ↗",Callable(ui,"_dm_open_platform_profile").bind(id),CYAN)
	var aim := _platform_card(parent,"aim","AIM HUB","Дуэли · 1×1",PURPLE,Color("#20182d"))
	var aim_state: Dictionary=ui.career.get("aim_hub",{})
	var recorded: Dictionary=aim_state if id=="you" else aim_state.get("npc_stats",{}).get(id,{})
	var rating := int(load("res://scripts/aim_hub.gd").rating(ui.career,p))
	var played := int(recorded.get("played",0))
	var wins := int(recorded.get("wins",0))
	var cups := int(recorded.get("titles" if id=="you" else "cup_titles",0))
	var peak := maxi(rating,int(recorded.get("peak",0)))
	if rating>0 or played>0 or wins>0 or cups>0 or peak>0:
		label(aim,"РЕЙТИНГ ДУЭЛЕЙ",11,MUTED)
		label(aim,"%d ELO"%rating if rating>0 else "Без рейтинга",30,PURPLE)
		label(aim,"Записанные дуэли: %d"%played,13,MUTED)
		label(aim,"Победы: %d"%wins+(" · %.1f%% WR"%(100.0*wins/played) if played>0 else ""),13,MUTED)
		label(aim,"Кубки: %d"%cups,13,MUTED)
		label(aim,"Макс. ELO: %s"%(str(peak) if peak>0 else "—"),15,PURPLE)
	else:
		_platform_empty(ui,aim,"Без рейтинга","Записанных результатов дуэлей пока нет.",PURPLE)
	_aim_recent_metrics(ui,aim,id,recorded)
	_platform_action(ui,aim,"Профиль 1×1 ↗",Callable(ui,"_aim_open_platform_profile").bind(id),PURPLE)

# Eight reusable thumbnail controls, loaded only when the gallery opens.
# Lazy cover thumbnails use exactly the same artwork as the profile hero.
static func _cover_gallery(ui,parent: Control,palette: OptionButton,cover: OptionButton,motif: OptionButton) -> void:
	var toggle := button(ui,parent,"Галерея обложек",func(): pass,PURPLE)
	toggle.name="LinkCoverGalleryToggle"
	toggle.toggle_mode=true
	var gallery := GridContainer.new()
	gallery.name="LinkCoverGallery"
	gallery.columns=2
	gallery.add_theme_constant_override("h_separation",6)
	gallery.add_theme_constant_override("v_separation",6)
	parent.add_child(gallery)
	gallery.hide()
	var tiles: Array[Button]=[]
	var previews: Array[TextureRect]=[]
	for i in range(LINK_COVER_COUNT):
		var tile := Button.new()
		tile.custom_minimum_size=Vector2(90,60)
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		tile.tooltip_text=cover.get_item_text(i)
		gallery.add_child(tile)
		var art := TextureRect.new()
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tile.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_left=4
		art.offset_top=4
		art.offset_right=-4
		art.offset_bottom=-4
		tile.pressed.connect(func():
			cover.select(i)
			cover.item_selected.emit(i))
		tiles.append(tile)
		previews.append(art)
	var repaint := func():
		if not gallery.visible: return
		var tint: Color=LINK_ACCENTS[clampi(palette.selected,0,LINK_ACCENTS.size()-1)]
		for i in range(tiles.size()):
			previews[i].texture=_identity_banner(palette.selected,i,motif.selected)
			for state in ["normal","hover","pressed","focus"]:
				var skin := style(Color("#151b28"),tint if i==cover.selected or state!="normal" else Color("#39465b"))
				skin.set_content_margin_all(0)
				skin.set_corner_radius_all(5)
				skin.set_border_width_all(3 if i==cover.selected or state=="focus" else 1)
				if state=="focus": skin.draw_center=false
				tiles[i].add_theme_stylebox_override(state,skin)
	toggle.toggled.connect(func(open: bool):
		gallery.visible=open
		if open: repaint.call())
	palette.item_selected.connect(func(_index: int): repaint.call())
	cover.item_selected.connect(func(_index: int): repaint.call())
	motif.item_selected.connect(func(_index: int): repaint.call())

static func _avatar_gallery(ui,parent: Control,choice: OptionButton,accent: Color) -> void:
	var toggle:=button(ui,parent,"Галерея аватаров",func(): pass,accent)
	toggle.name="LinkAvatarGalleryToggle"
	toggle.toggle_mode=true
	LinkVisuals.decorate(toggle,"LINK_PROFILE",accent,18)
	var gallery:=VBoxContainer.new()
	gallery.name="LinkAvatarGallery"
	gallery.hide()
	parent.add_child(gallery)
	var grid:=GridContainer.new()
	grid.columns=4
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	gallery.add_child(grid)
	var tiles: Array[Button]=[]
	for i in range(8):
		var tile:=Button.new()
		tile.name="LinkAvatarTile%d"%i
		tile.custom_minimum_size=Vector2(42,58)
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.expand_icon=true
		tile.add_theme_constant_override("icon_max_width",48)
		tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		tile.pressed.connect(func():
			var index:=int(tile.get_meta("avatar_index",-1))
			if index<0 or index>=choice.item_count: return
			choice.select(index)
			choice.item_selected.emit(index))
		grid.add_child(tile)
		tiles.append(tile)
	var footer:=HBoxContainer.new()
	gallery.add_child(footer)
	var prev:=button(ui,footer,"‹",func(): pass,accent)
	var counter:=label(footer,"",12,MUTED)
	counter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	counter.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var next:=button(ui,footer,"›",func(): pass,accent)
	for control in [prev,next]:
		control.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		control.custom_minimum_size.x=38
	var repaint:=func(page: int):
		var pages:=ceili(float(choice.item_count)/8.0)
		page=clampi(page,0,pages-1)
		gallery.set_meta("avatar_page",page)
		counter.text="%d / %d"%[page+1,pages]
		prev.disabled=page==0
		next.disabled=page==pages-1
		for i in range(tiles.size()):
			var index:=page*8+i
			var tile:=tiles[i]
			tile.visible=index<choice.item_count
			if not tile.visible: continue
			tile.set_meta("avatar_index",index)
			tile.tooltip_text=choice.get_item_text(index)
			tile.icon=Art.avatar("link_player",index-1)
			for state in ["normal","hover","pressed","focus"]:
				var skin:=style(Color("#25314b") if index==choice.selected else Color("#172033"),accent if index==choice.selected or state!="normal" else Color("#37445a"))
				skin.set_content_margin_all(4)
				skin.set_border_width_all(2 if index==choice.selected or state=="focus" else 1)
				if state=="focus": skin.draw_center=false
				tile.add_theme_stylebox_override(state,skin)
	toggle.toggled.connect(func(open: bool):
		gallery.visible=open
		if open: repaint.call(floori(float(choice.selected)/8.0)))
	prev.pressed.connect(func(): repaint.call(int(gallery.get_meta("avatar_page",0))-1))
	next.pressed.connect(func(): repaint.call(int(gallery.get_meta("avatar_page",0))+1))
	choice.item_selected.connect(func(index: int):
		if gallery.visible: repaint.call(floori(float(index)/8.0)))

static func identity(ui, parent: Control) -> void:
	var target := str(ui.get_meta("link_public_identity","you"))
	if target!="you":
		public_identity(ui,parent,target)
		return
	var back: Button
	if str(ui.get_meta("character_platform_return_LINK",{}).get("id",""))=="you":
		back=button(ui,parent,"Назад",func(): ui._return_from_character_platform("LINK","you"),PURPLE)
	var s:=Channels.state(ui.career)
	var registered: bool=s["registered"]
	var config: Variant=s.get("profile_style",{})
	if not config is Dictionary: config={}
	var accent_index:=clampi(int(config.get("accent",0)),0,LINK_ACCENTS.size()-1)
	var avatar_index:=clampi(int(config.get("avatar",-1)),-1,29)
	var banner_index:=clampi(int(config.get("banner",0)),0,LINK_COVER_COUNT-1)
	var motif_index:=clampi(int(config.get("motif",0)),0,LINK_MOTIF_COUNT-1)
	var showcase_index:=clampi(int(config.get("showcase",0)),0,4)
	var accent: Color=LINK_ACCENTS[accent_index]
	var root:=VBoxContainer.new()
	root.name="LinkIdentityPanel"
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",12)
	parent.add_child(root)
	var hero:=_identity_card(root,accent)
	var banner:=_profile_cover(hero,_identity_banner(accent_index,banner_index,motif_index))
	var top:=HBoxContainer.new()
	top.add_theme_constant_override("separation",14)
	hero.add_child(top)
	var portrait_frame := PanelContainer.new()
	portrait_frame.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	portrait_frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	top.add_child(portrait_frame)
	var portrait:=LinkVisuals.avatar(Art.avatar("link_player",avatar_index),102)
	portrait_frame.add_child(portrait)
	var hero_photo:=portrait.get_child(0) as TextureRect
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(info)
	var identity_tag:=label(info,"МОЙ ПРОФИЛЬ" if registered else "ПРОФИЛЬ НЕ СОЗДАН",14,accent)
	var name_row:=HBoxContainer.new()
	name_row.add_theme_constant_override("separation",8)
	info.add_child(name_row)
	var name:=label(name_row,str(s["nickname"]) if registered else "Добро пожаловать в LINK",32)
	name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name.autowrap_mode=TextServer.AUTOWRAP_OFF
	name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text=true
	var own_club:=ClubBadge.current(ui,"you",true)
	ClubBadge.attach(ui,name,own_club,ClubBadge.PROFILE_SIZE)
	var settings_button:=button(ui,top,"Редактировать" if registered else "Создать профиль",func(): pass,accent)
	settings_button.name="LinkIdentitySettings"
	Desk.action(settings_button,true,"LINK_PROFILE",218)
	settings_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	settings_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	settings_button.tooltip_text="Редактировать личный профиль LINK"
	_identity_age_header(ui,info,ui.career,"LinkOwnAge",accent)
	var bio:=str(config.get("bio","")).strip_edges()
	var bio_label:=label(info,bio.left(240),16,INK)
	bio_label.visible=not bio.is_empty()
	var preview_status:=label(info,"",14,accent)
	preview_status.hide()
	if registered: _identity_highlights(ui,hero,"you")
	# The profile and its settings are separate views with a shared live header.
	var profile_body:=VBoxContainer.new()
	profile_body.name="LinkIdentityOverview"
	profile_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	profile_body.add_theme_constant_override("separation",12)
	root.add_child(profile_body)
	var inventory: Dictionary=Accounts.state(ui.career)["own"]
	var connected:=0
	for slot in inventory:
		if _link_connected(ui.career,str(slot)): connected+=1
	if LinkConnections.pro_member(ui.career,"you") and not LinkConnections.own_has_connection(ui.career):
		var requirement := _identity_card(profile_body,RED)
		label(requirement,"ПРОФЕССИОНАЛЬНАЯ КОМАНДА",14,RED,true)
		label(requirement,"Пока действует контракт, нужно привязать хотя бы один свой аккаунт FACEIT. Привязка остаётся приватной, если не включать публичность.",13,MUTED)
	var choices: Array=[["Overview","Обзор"],["Games","Площадки"],["People","Контакты"],["Career","Карьера"],["Activity","Активность"]]
	var views:=_profile_views(ui,profile_body,"you",choices,back)
	var overview:=_responsive_columns(ui,views["Overview"],1000.0,12)
	_identity_metric(overview,"ПРИВЯЗКИ FACEIT","%d / %d"%[connected,inventory.size()],Desk.ACCENT)
	_identity_metric(overview,"СООБЩЕСТВА","%d / %d"%[s["memberships"].size(),Rules.COMMUNITIES.size()],Desk.MINT)
	var saved_rows: Array=preload("res://scripts/link_profile_relationships.gd").saved_contacts(ui.career) if registered else []
	_identity_metric(overview,"КОНТАКТЫ LINK",str(saved_rows.size()),Desk.ACCENT)
	var summary:=_profile_split(ui,views["Overview"],1.18)
	var feed: Control=summary[0]
	var left: Control=summary[1]
	if registered:
		_personal_feed_card(ui,feed,accent)
		_profile_wall(ui,feed,"you",{})
	else:
		var welcome:=Desk.card(feed)
		Desk.glyph(welcome,"LINK",46)
		label(welcome,"Один профиль для всей карьеры",23)
		label(welcome,"Создай профиль, чтобы сохранять контакты, переписываться и вступать в сообщества. Если сменишь игровой аккаунт, диалоги останутся с тобой.",17,Desk.DIM)
	_club_identity_card(ui,left,own_club,accent)
	var people:=_profile_split(ui,views["People"],1.15)
	var platforms:=_profile_split(ui,views["Games"],0.76)
	var right: Control=platforms[0]
	var private_nav := HFlowContainer.new()
	private_nav.add_theme_constant_override("h_separation",8)
	private_nav.add_theme_constant_override("v_separation",6)
	views["Career"].add_child(private_nav)
	for entry in [["TRAINING","Развитие и состояние","Development & condition"],["CALENDAR","Календарь","Calendar"],["CAREER","HLTV · Контракт","HLTV · Contract"]]:
		var shortcut:=button(ui,private_nav,loc(ui,str(entry[1]),str(entry[2])),Callable(ui,"_open_career_page").bind(str(entry[0])),accent)
		Desk.action(shortcut,false,"ARROW",239)
	_career_view(ui,views["Career"],"you",World.profile(ui.career,"you"),{})
	_activity_view(ui,views["Activity"],"you",World.profile(ui.career,"you"))
	var editor:=_identity_card(root,accent)
	var editor_frame:=editor.get_parent() as PanelContainer
	editor_frame.name="LinkIdentitySettingsView"
	editor_frame.hide()
	label(editor,"Настройки профиля",22)
	label(editor,"Изменения видны в шапке. Сохрани профиль или вернись без изменений.",13,MUTED)
	var settings_columns:=_responsive_columns(ui,editor,1040.0,12)
	var personal:=Desk.card(settings_columns,1.0,Desk.WELL)
	var appearance:=Desk.card(settings_columns,1.0,Desk.WELL)
	label(personal,"Личные данные",16,INK)
	label(appearance,"Оформление",16,INK)
	label(personal,"Имя LINK",12,MUTED)
	var edit:=LineEdit.new()
	edit.name="LinkIdentityName"
	edit.text=str(s["nickname"])
	edit.max_length=32
	input_style(edit)
	personal.add_child(edit)
	label(personal,"Описание профиля LINK",12,MUTED)
	var about:=LineEdit.new()
	about.name="LinkIdentityBio"
	about.max_length=240
	about.text=bio.left(240)
	about.placeholder_text="Например: AWP · ищу стак"
	input_style(about)
	personal.add_child(about)
	var bio_count := label(personal,"%d / 240"%about.text.length(),12,MUTED)
	bio_count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	label(personal,"Описание сохраняется в твоём профиле. NPC обновляют свои описания самостоятельно.",12,MUTED)
	label(appearance,"Цвет оформления",12,MUTED)
	var palette:=OptionButton.new()
	palette.name="LinkIdentityAccent"
	for title in ["Аметист","Неон","Закат","Малина","Лёд","Изумруд","Золото","Титан"]: palette.add_item(title)
	palette.select(accent_index)
	input_style(palette)
	appearance.add_child(palette)
	var swatches:=GridContainer.new()
	swatches.columns=4
	swatches.add_theme_constant_override("h_separation",7)
	swatches.add_theme_constant_override("v_separation",7)
	appearance.add_child(swatches)
	var color_buttons: Array[Button]=[]
	for i in range(LINK_ACCENTS.size()):
		var swatch:=Button.new()
		swatch.name="LinkThemeSwatch%d"%i
		swatch.custom_minimum_size=Vector2(36,30)
		swatch.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		swatch.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		swatch.tooltip_text=palette.get_item_text(i)
		for state in ["normal","hover","pressed","focus"]:
			var skin:=style(LINK_ACCENTS[i].darkened(0.16) if state=="normal" else LINK_ACCENTS[i],LINK_ACCENTS[i].lightened(0.30))
			skin.set_content_margin_all(2)
			skin.set_corner_radius_all(7)
			if state=="focus":
				skin.draw_center=false
				skin.set_border_width_all(2)
			swatch.add_theme_stylebox_override(state,skin)
		swatch.add_theme_color_override("font_color",Color("#111827"))
		swatch.add_theme_color_override("font_hover_color",Color("#111827"))
		swatch.pressed.connect(func(): palette.select(i); palette.item_selected.emit(i))
		swatches.add_child(swatch)
		color_buttons.append(swatch)
	label(appearance,"Стиль обложки",12,MUTED)
	var cover:=OptionButton.new()
	cover.name="LinkIdentityCover"
	for caption in ["Орбита","Схема","Волна","Импульс","Прицел","Спектр"]:
		cover.add_item(caption)
	cover.select(banner_index)
	input_style(cover)
	appearance.add_child(cover)
	label(appearance,"Графический знак",12,MUTED)
	var motif:=OptionButton.new()
	motif.name="LinkIdentityMotif"
	for caption in ["Без знака","Гексагон","Вершина","Радар","Переплетение"]: motif.add_item(caption)
	motif.select(motif_index)
	input_style(motif)
	appearance.add_child(motif)
	_cover_gallery(ui,appearance,palette,cover,motif)
	label(personal,"Главная витрина",12,MUTED)
	var showcase:=OptionButton.new()
	showcase.name="LinkIdentityShowcasePreference"
	for caption in ["Все достижения","FACEIT","CYBERSHOKE","AIM HUB","HLTV / PRO"]: showcase.add_item(caption)
	showcase.select(showcase_index)
	input_style(showcase)
	personal.add_child(showcase)
	label(personal,"Выбранная площадка будет первой в витрине. Награды не скрываются.",12,MUTED)
	label(personal,"Аватар LINK",12,MUTED)
	var avatars:=HBoxContainer.new()
	personal.add_child(avatars)
	var preview:=Art.view(Art.avatar("link_player",avatar_index),Vector2(54,54))
	avatars.add_child(preview)
	var choice:=OptionButton.new()
	choice.name="LinkIdentityAvatar"
	choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	choice.add_item("По умолчанию")
	for i in range(30): choice.add_item("Аватар %d"%(i+1))
	choice.select(avatar_index+1)
	input_style(choice)
	avatars.add_child(choice)
	var arrows:=HBoxContainer.new()
	personal.add_child(arrows)
	var prev:=button(ui,arrows,"‹  Предыдущий",func():
		var index:=posmod(choice.selected-1,choice.item_count)
		choice.select(index)
		choice.item_selected.emit(index),accent)
	var next:=button(ui,arrows,"Следующий  ›",func():
		var index:=posmod(choice.selected+1,choice.item_count)
		choice.select(index)
		choice.item_selected.emit(index),accent)
	prev.alignment=HORIZONTAL_ALIGNMENT_CENTER
	next.alignment=HORIZONTAL_ALIGNMENT_CENTER
	_avatar_gallery(ui,personal,choice,accent)
	var notice:=label(editor,"",12,RED)
	notice.hide()
	var save_profile:=func():
		if _link_busy(ui): return
		if not Channels.register(ui.career,edit.text):
			notice.text="Имя: от 2 до 32 символов."
			notice.show()
			return
		Channels.state(ui.career)["profile_style"]={"accent":palette.selected,"avatar":choice.selected-1,"banner":cover.selected,"motif":motif.selected,"showcase":showcase.selected,"bio":about.text.strip_edges().left(240)}
		root.set_meta("link_edit_dirty",false)
		ui._save_faceit_social()
	divider(editor)
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	editor.add_child(actions)
	var save:=button(ui,actions,"Сохранить профиль" if registered else "Создать профиль",save_profile,accent,true)
	save.name="LinkIdentitySave"
	Desk.action(save,true,"BOOKMARK")
	var reset_changes:=func():
		edit.text=str(s["nickname"])
		about.text=bio.left(240)
		palette.select(accent_index)
		cover.select(banner_index)
		motif.select(motif_index)
		showcase.select(showcase_index)
		choice.select(avatar_index+1)
		palette.item_selected.emit(accent_index)
		cover.item_selected.emit(banner_index)
		motif.item_selected.emit(motif_index)
		choice.item_selected.emit(avatar_index+1)
		notice.hide()
	var close_settings:=func():
		reset_changes.call()
		editor_frame.hide()
		profile_body.show()
		private_nav.show()
		settings_button.text="Редактировать" if registered else "Создать профиль"
		root.set_meta("link_edit_dirty",false)
	var reset:=button(ui,actions,"Отменить и выйти",close_settings,MUTED)
	reset.name="LinkIdentityReset"
	Desk.action(reset,false,"BACK")
	var refresh_preview:=func():
		var selected:=clampi(palette.selected,0,LINK_ACCENTS.size()-1)
		var tint: Color=LINK_ACCENTS[selected]
		var dirty:=edit.text!=str(s["nickname"]) or about.text!=bio.left(240) or selected!=accent_index or choice.selected-1!=avatar_index or cover.selected!=banner_index or motif.selected!=motif_index or showcase.selected!=showcase_index
		# The existing refresh guard also protects an open, still unchanged editor.
		root.set_meta("link_edit_dirty",dirty or editor_frame.visible)
		name.text=edit.text.strip_edges() if not edit.text.strip_edges().is_empty() else ("—" if registered else "Добро пожаловать в LINK")
		bio_count.text="%d / 240"%about.text.length()
		bio_label.text=about.text
		bio_label.visible=not about.text.strip_edges().is_empty()
		# Do not recreate styleboxes or fetch art on every text keystroke.
		var visual_key: String="%d:%d:%d"%[selected,cover.selected,motif.selected]
		if str(root.get_meta("link_visual_key",""))!=visual_key:
			root.set_meta("link_visual_key",visual_key)
			banner.texture=_identity_banner(selected,cover.selected,motif.selected)
			identity_tag.add_theme_color_override("font_color",tint)
			var portrait_skin := style(Color("#151b28"),tint)
			portrait_skin.set_content_margin_all(3)
			portrait_skin.set_corner_radius_all(13)
			portrait_frame.add_theme_stylebox_override("panel",portrait_skin)
			var frame:=banner.get_parent() as PanelContainer
			var skin:=Desk.box(Desk.SURFACE,tint.darkened(0.48),8,8,12)
			skin.border_width_top=2
			frame.add_theme_stylebox_override("panel",skin)
			for i in range(color_buttons.size()): color_buttons[i].text="✓" if selected==i else ""
		if int(root.get_meta("link_avatar_preview",-99))!=choice.selected:
			root.set_meta("link_avatar_preview",choice.selected)
			var photo:=Art.avatar("link_player",choice.selected-1)
			preview.texture=photo
			hero_photo.texture=photo
		preview_status.text="ПРЕДПРОСМОТР · НЕ СОХРАНЕНО"
		preview_status.visible=dirty
		preview_status.add_theme_color_override("font_color",tint)
		save.disabled=_link_busy(ui) or (registered and not dirty)

	edit.text_changed.connect(func(_value: String): refresh_preview.call())
	about.text_changed.connect(func(_value: String): refresh_preview.call())
	palette.item_selected.connect(func(_index: int): refresh_preview.call())
	cover.item_selected.connect(func(_index: int): refresh_preview.call())
	motif.item_selected.connect(func(_index: int): refresh_preview.call())
	showcase.item_selected.connect(func(_index: int): refresh_preview.call())
	choice.item_selected.connect(func(_index: int): refresh_preview.call())
	refresh_preview.call()
	settings_button.pressed.connect(func():
		if editor_frame.visible:
			close_settings.call()
			return
		if _link_busy(ui): return
		profile_body.hide()
		private_nav.hide()
		editor_frame.show()
		settings_button.text="К профилю"
		refresh_preview.call()
		ui.page_scroll.scroll_vertical=0)
	edit.text_submitted.connect(func(_value: String): 
		if not save.disabled: save.pressed.emit())
	var community:=_identity_card(left,CYAN)
	label(community,"Мои сообщества",20)
	for group in Rules.COMMUNITIES:
		var row:=HBoxContainer.new()
		community.add_child(row)
		var title:=label(row,group,16,INK)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var joined:=Channels.member(ui.career,group)
		chip(row,"Участник" if joined else "Не вступил",CYAN if joined else MUTED)
		var go:=button(ui,row,"Открыть",func(): ui.set_meta("LinkClassicServer",group); ui._set_social_tab("COMMUNITY"),CYAN)
		Desk.action(go,false,"ARROW",136)
		go.size_flags_horizontal=Control.SIZE_SHRINK_END
		go.tooltip_text="Открыть сообщество"
	var accounts:=_identity_card(right,Color("#ff9454"))
	label(accounts,"Привязанные аккаунты",23)
	label(accounts,"Управляй личными связями FACEIT. Вход в нужный аккаунт подтверждает доступ к нему.",13,MUTED)
	var manage:=button(ui,accounts,"Войти / выбрать аккаунт FACEIT ↗",func():
		if _link_busy(ui): return
		ui.faceit_login_required=not ui._faceit_can_resume()
		ui._set_faceit_tab("ACCOUNTS"),Color("#ff9454"))
	manage.name="LinkManageFaceit"
	manage.disabled=manage.disabled or _link_busy(ui)
	Desk.action(manage,false,"FACEIT")
	if inventory.is_empty(): label(accounts,"У тебя пока нет аккаунтов FACEIT.",14,MUTED)
	var ordered_slots: Array=inventory.keys()
	ordered_slots.sort_custom(func(a,b):
		var a_active: bool=ui._faceit_can_resume() and Accounts.active_id(ui.career)==str(a)
		var b_active: bool=ui._faceit_can_resume() and Accounts.active_id(ui.career)==str(b)
		if a_active!=b_active: return a_active
		var a_connected:=_link_connected(ui.career,str(a))
		var b_connected:=_link_connected(ui.career,str(b))
		if a_connected!=b_connected: return a_connected
		return str(a)<str(b))
	for slot in ordered_slots:
		var record: Variant=inventory[slot]
		if record is Dictionary: _identity_account(ui,accounts,str(slot),record,registered)
	var modes:=_responsive_columns(ui,platforms[1],1610.0,12)
	_mode_connections(ui,modes,"you",World.profile(ui.career,"you"))
	_ambition_card(ui,left,"you",{},accent)
	_relationship_card(ui,people[1],"you",accent)
	if registered:
		_saved_contacts_card(ui,people[0],accent,saved_rows)
		_congratulations_card(ui,people[1],"you",{},accent)
	else:
		label(people[0],"Чтобы сохранять контакты LINK, создай профиль.",17,Desk.DIM)
	var privacy:=_identity_card(right,PURPLE)
	label(privacy,"Приватность и личность",19)
	chip(privacy,"ТОЛЬКО ТЕБЕ",PURPLE)
	label(privacy,"Привязки приватны по умолчанию. Ты можешь отдельно опубликовать связь конкретного аккаунта. ELO, друзья и история матчей не объединяются. Диалоги и приглашения FACEIT принадлежат аккаунту; личные сообщения LINK остаются с тобой.",13,MUTED)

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
	var hero:=_identity_card(workspace,Desk.ACCENT)
	_profile_cover(hero,_identity_banner(0,3,2))
	var head:=Desk.h(hero,22)
	if not tag.is_empty(): head.add_child(Art.view(Art.logo(tag),Vector2(74,74)))
	else: Desk.glyph(head,"PARTNERS",65)
	var intro:=Desk.v(head,5)
	Desk.line(intro,"ШТАБ КОМАНДЫ",14,Desk.ACCENT)
	label(intro,name,29)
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
	if not tag.is_empty():
		Desk.action(button(ui,actions,"Открыть клуб",Callable(ui,"_open_club_page").bind(tag),Desk.ACCENT),false,"ARROW",193)
	elif not amateur:
		Desk.action(button(ui,actions,"Найти тиммейтов",Callable(ui,"_open_faceit_social").bind("LFG"),Desk.ACCENT),true,"LFG",224)
	var team_chat:=button(ui,actions,"Чат микса" if amateur else ("Чат команды" if not key.is_empty() else "Доступ к чату"),func():
		var current:=groups.team_key(ui.career)
		ui.set_meta("LinkGroupRoom",current if not current.is_empty() else "team:none")
		ui._set_social_tab("GROUPS"),Desk.ACCENT)
	team_chat.name="LinkHQChat"
	Desk.action(team_chat,not key.is_empty(),"MESSAGES",195)
	var columns:=_profile_split(ui,workspace,1.13)
	var center: Control=columns[0]
	var roster: Control=columns[1]
	if amateur: preload("res://scripts/link_mix_ui.gd").next_game(ui.career,center)
	career_opportunities(ui,center)
	var next:=Desk.card(center)
	var title:=Desk.h(next)
	Desk.glyph(title,"EVENTS")
	label(title,"Совместные игры",21).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label(next,"Планы и напарники FACEIT зависят от выбранного игрового аккаунта.",16,Desk.DIM)
	var plans:=Desk.h(next)
	Desk.action(button(ui,plans,"Напарники FACEIT",Callable(ui,"_open_faceit_social").bind("PARTNERS"),Desk.ACCENT),false,"ARROW")
	Desk.action(button(ui,plans,"Календарь",Callable(ui,"_show_page").bind("CALENDAR"),Desk.ACCENT),false,"EVENTS")
	if not players.is_empty():
		var lineup:=Desk.card(roster)
		var heading:=Desk.h(lineup)
		label(heading,"Состав",22).size_flags_horizontal=Control.SIZE_EXPAND_FILL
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

# The very same component is used in the interactive Godot prototype.
const PartyFinderView = preload("res://scripts/faceit_party_finder_view.gd")
const CaptainLFGUI = preload("res://scripts/faceit_party_recruitment_ui.gd")
const PartyFinderBadge = preload("res://scripts/faceit_level_badge.gd")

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
	var body:=columns(ui,parent)
	body.name="LinkCommunicationGuide"
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var categories:=Desk.card(body,0.64)
	var title:=Desk.h(categories)
	Desk.glyph(title,"GUIDE",26)
	label(title,"Справочник",23).size_flags_horizontal=Control.SIZE_EXPAND_FILL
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
		nav.custom_minimum_size.y=47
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
		b.custom_minimum_size.y=82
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
		Desk.line(info,entry["topic"],18,entry["tint"])
		Desk.line(info,entry["phrases"][0],15,Desk.DIM)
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
		emblem(head,item[0],accent,38)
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
			emblem(line,step[0],PURPLE,44)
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
