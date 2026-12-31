extends "res://scripts/faceit_ui/kit.gd"

# Social hub: render only the selected section. Search and contact selection
# update locally instead of rebuilding the entire page.
static func _link_style(bg: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style

static func _link_button(ui, label_text: String, action: Callable, selected: bool, accent: Color) -> Button:
	var button: Button = ui._button(label_text,action,false)
	var normal := _link_style(accent.darkened(0.72) if selected else Color("#171a25"),accent.darkened(0.40) if selected else Color("#2b303d"))
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",_link_style(accent.darkened(0.58) if selected else Color("#272b39"),accent.darkened(0.25)))
	var pressed := _link_style(accent.darkened(0.55),accent)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",pressed)
	button.add_theme_color_override("font_color",Color("#eeeaff") if selected else Color("#c4cbdc"))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_color_override("font_pressed_color",Color.WHITE)
	button.add_theme_color_override("font_hover_pressed_color",Color.WHITE)
	button.add_theme_color_override("font_focus_color",Color("#eeeaff") if selected else Color("#c4cbdc"))
	button.disabled = ui.match_busy or ui.activity_busy
	return button

static func _link_divider() -> HSeparator:
	var separator := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color=Color("#2b3345")
	line.thickness=1
	separator.add_theme_stylebox_override("separator",line)
	separator.add_theme_constant_override("separation",8)
	return separator

static func _link_label(value: String, font_size: int, color: Color = WHITE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	if font_size>=17: label.add_theme_font_override("font",LinkSections.heading_font())
	label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static func _link_panel(parent: Control, bg: Color, ratio: float = 1.0) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = ratio
	frame.add_theme_stylebox_override("panel",_link_style(bg,Color("#252b3b")))
	parent.add_child(frame)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",10)
	frame.add_child(body)
	return body

static func _link_nav_item(ui, nav: Container, title: String, icon: String, node_name: String, action: Callable, selected: bool=false) -> Button:
	var button:=_link_button(ui,title,action,selected,LinkDesk.ACCENT)
	button.name=node_name
	nav.add_child(button)
	LinkDesk.action(button,false,icon,0,true)
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y=43
	button.clip_text=true
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text=title
	button.set_meta("link_active",selected)
	button.set_meta("relay_label",title)
	button.add_theme_font_override("font",LinkDesk.BOLD if selected else LinkDesk.REGULAR)
	button.accessibility_name=("Текущий раздел: " if selected else "")+title
	button.add_theme_constant_override("h_separation",12)
	button.add_theme_color_override("font_color",LinkDesk.TEXT if selected else LinkDesk.DIM)
	button.add_theme_color_override("icon_normal_color",LinkDesk.ACCENT)
	if selected:
		button.add_theme_stylebox_override("normal",LinkDesk.box(LinkDesk.PICK,Color.TRANSPARENT,11,8,8))
	return button

static func _rail_caption(nav: Control, title: String) -> void:
	var l:=_link_label(title,14,LinkDesk.DIM)
	l.name="RelayNavLabel"
	l.set_meta("relay_wide",true)
	l.add_theme_stylebox_override("normal",LinkDesk.box(Color.TRANSPARENT,Color.TRANSPARENT,10,5,0))
	nav.add_child(l)

static func _rail_account(ui,nav: Control,title: String,key: String,tab: String,icon: String,old_name: String) -> void:
	var row:=LinkDesk.h(nav,1)
	var main:=_link_nav_item(ui,row,title,icon,"LinkRelayFriends" if tab=="FRIENDS" else "LinkRelayRequests",Callable(ui,"_set_social_tab").bind(key),ui.social_tab==key and ui.active_page=="SOCIAL")
	main.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var jump:=_link_nav_item(ui,row,"","ARROW",old_name,Callable(ui,"_open_faceit_social").bind(tab))
	jump.custom_minimum_size.x=29
	jump.size_flags_horizontal=Control.SIZE_SHRINK_END
	jump.tooltip_text="Открыть в FACEIT: "+title
	jump.accessibility_name=jump.tooltip_text
	for mode in ["normal","hover","pressed","focus"]:
		var shape:=jump.get_theme_stylebox(mode).duplicate() as StyleBoxFlat
		if shape!=null:
			shape.content_margin_left=3
			shape.content_margin_right=3
			jump.add_theme_stylebox_override(mode,shape)
	jump.set_meta("relay_jump",true)

# An identity opened from a LINK list is a drill-in, not the user's own
# profile. Keep the originating route highlighted without changing that route.
static func _link_selection(ui, page: String) -> String:
	if page!="SOCIAL": return page
	var tab := str(ui.social_tab)
	if tab!="LINK_PROFILE" or str(ui.get_meta("link_public_identity","you"))=="you": return tab
	var origin: Dictionary=ui.get_meta("link_identity_origin",{})
	if bool(origin.get("faceit_workspace",false)): return ""
	var route := str(origin.get("page",""))
	if route in ["NEWS","AWARDS"]: return route
	var origin_tab := str(origin.get("tab",""))
	return origin_tab if route=="SOCIAL" and origin_tab!="LINK_PROFILE" else ""

static func _link_navigation(ui, nav: VBoxContainer, page: String) -> void:
	nav.name="LinkNavigation"
	var selected := _link_selection(ui,page)
	nav.add_theme_constant_override("separation",5)
	var brand:=LinkDesk.h(nav,10)
	brand.custom_minimum_size.y=73
	var symbol:=_link_label("∞",43,LinkDesk.ACCENT)
	symbol.name="RelayMark"
	symbol.add_theme_font_override("font",LinkDesk.BOLD)
	brand.add_child(symbol)
	var wordmark:=LinkDesk.v(brand,0)
	wordmark.set_meta("relay_wide",true)
	wordmark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	wordmark.add_child(_link_label("LINK",29,LinkDesk.TEXT))
	wordmark.add_child(_link_label("Социальная сеть",14,LinkDesk.DIM))
	_rail_caption(nav,"ОБЩЕНИЕ")
	var private_inbox=preload("res://scripts/link_private_inbox.gd")
	var total:=Dialogue.total_unread(private_inbox.existing_state(ui.career))
	var groups:=LinkGroupsUI.G.invite_count(ui.career)+LinkGroupsUI.G.total_unread(ui.career)
	var tab:=Callable(ui,"_set_social_tab")
	_link_nav_item(ui,nav,"Сообщения"+("  ·  %d"%total if total else ""),"MESSAGES","LinkPrivateNav",tab.bind("LINK_DM"),selected=="LINK_DM")
	_link_nav_item(ui,nav,"Поиск людей","LFG","LinkPeopleNav",tab.bind("LINK_PEOPLE"),selected=="LINK_PEOPLE")
	_link_nav_item(ui,nav,"Группы"+("  ·  %d"%groups if groups else ""),"GROUPS","LinkGroupsNav",tab.bind("GROUPS"),selected=="GROUPS")
	_link_nav_item(ui,nav,"Мой профиль","LINK_PROFILE","LinkIdentityNav",tab.bind("LINK_PROFILE"),selected=="LINK_PROFILE")
	_link_nav_item(ui,nav,"Справочник","GUIDE","LinkGuideNav",tab.bind("LINK_GUIDE"),selected=="LINK_GUIDE")
	_rail_caption(nav,"СООБЩЕСТВА")
	_link_nav_item(ui,nav,"LINK Classic","COMMUNITY","LinkSection_CLASSIC",tab.bind("COMMUNITY"),selected=="COMMUNITY")
	_link_nav_item(ui,nav,"Штаб команды","PARTNERS","LinkSection_HQ",tab.bind("LINK_HQ"),selected=="LINK_HQ")
	_rail_caption(nav,"КАРЬЕРА")
	_link_nav_item(ui,nav,"Личные события","EVENTS","LinkOpenNEWS",Callable(ui,"_open_career_page").bind("NEWS"),selected=="NEWS")
	_link_nav_item(ui,nav,"Награды","AWARDS","LinkOpenAWARDS",Callable(ui,"_open_career_page").bind("AWARDS"),selected=="AWARDS")
	_rail_caption(nav,"FACEIT")
	_rail_account(ui,nav,"Друзья FACEIT","LINK_FRIENDS","FRIENDS","FRIENDS","FaceitSocialBack")
	_rail_account(ui,nav,"Заявки в друзья","LINK_REQUESTS","INCOMING","INCOMING","LinkFaceitRequests")

const HEADINGS := {
	"LINK_DM":["Сообщения","Диалоги, знакомства и общий контекст"],
	"LINK_PEOPLE":["Поиск людей","Игроки, знакомые и профессиональное сообщество"],
	"GROUPS":["Группы","Командные чаты, организация встреч и общение"],
	"LINK_PROFILE":["Мой профиль","Управление публичным профилем, активность и связи"],
	"LINK_GUIDE":["Справочник общения","Все возможности LINK и правила взаимодействия"],
	"LINK_HQ":["Штаб команды","Единое пространство состава и ближайших задач"],
	"NEWS":["Личные события","Карьерные события и запланированные встречи"],
	"AWARDS":["Награды","Достижения и история полученных наград"],
	"LINK_FRIENDS":["Друзья FACEIT","Контакты, сетевой статус и быстрые действия"],
	"LINK_REQUESTS":["Заявки в друзья","Входящие и исходящие заявки"],
}

static func _relay_header(ui,content: VBoxContainer, key: String) -> Control:
	var head:=LinkDesk.h(content,12)
	head.name="LinkRelayPageHeader"
	var info:=LinkDesk.v(head,3)
	var eyebrow:="LINK / СОЦИАЛЬНАЯ СЕТЬ"
	var copy: Array=HEADINGS.get(key,["LINK","Социальная сеть"])
	if key=="COMMUNITY":
		var active:=str(ui.get_meta("LinkClassicServer",""))
		if not active in Rules.COMMUNITIES: active=Rules.COMMUNITIES[0]
		eyebrow="LINK CLASSIC"
		var briefs:={"OPEN MIX":"Открытые матчи и поиск пятёрки","TACTICAL HUB":"Тактика, тренировки, общение","NIGHT OWLS":"Вечерние игры и обсуждения"}
		copy=[active,briefs.get(active,"Сообщество игроков")]
	elif key=="LINK_HQ": eyebrow="LINK / КОМАНДА"
	elif key=="LINK_PROFILE" and str(ui.get_meta("link_public_identity","you"))!="you":
		copy=["Профиль игрока","Публичная страница в LINK"]
	var kicker:=LinkDesk.line(info,eyebrow,14,LinkDesk.ACCENT)
	kicker.add_theme_font_override("font",LinkDesk.BOLD)
	var h1:=LinkDesk.line(info,copy[0],31,LinkDesk.TEXT)
	h1.name="LinkRelayPageTitle"
	h1.add_theme_font_override("font",LinkDesk.BOLD)
	var summary:=LinkDesk.line(info,copy[1],16,LinkDesk.DIM)
	summary.autowrap_mode=TextServer.AUTOWRAP_OFF
	summary.tooltip_text=copy[1]
	var dm:=key=="LINK_DM"
	if dm:
		kicker.hide()
		summary.hide()
		head.custom_minimum_size.y=66
		info.alignment=BoxContainer.ALIGNMENT_CENTER
		h1.add_theme_font_override("font",preload("res://scripts/ui_cover_panel.gd").HEADING)
		h1.add_theme_font_size_override("font_size",36)
	var account:=LinkDesk.h(head,17 if dm else 11)
	account.name="LinkRelayOwnChip"
	account.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var channel: Variant=ui.career.get("link_channels",{})
	var own:=preload("res://scripts/identity_link.gd").player_author(channel) if channel is Dictionary else {}
	if own.is_empty():
		LinkDesk.glyph(account,"LINK_PROFILE",31)
		LinkDesk.line(account,"Гость",16,LinkDesk.DIM,false)
	else:
		account.add_child(LinkDesk.portrait(ui.career,"you",52 if dm else 42,dm))
		var who:=LinkDesk.v(account,1)
		who.custom_minimum_size.x=clampf(ceilf(LinkDesk.BOLD.get_string_size(str(own.name),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)+8,85,220)
		var nickname:=LinkDesk.line(who,own.name,17,LinkDesk.TEXT)
		nickname.name="LinkRelayOwnName"
		nickname.add_theme_font_override("font",LinkDesk.BOLD)
		nickname.tooltip_text=own.name
		if dm:
			nickname.add_theme_font_size_override("font_size",23)
			who.custom_minimum_size.x=clampf(ceilf(LinkDesk.BOLD.get_string_size(str(own.name),HORIZONTAL_ALIGNMENT_LEFT,-1,23).x)+4,60,220)
			who.alignment=BoxContainer.ALIGNMENT_CENTER
			LinkDesk.line(account,"● В сети",23,LinkDesk.MINT,false).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		else: LinkDesk.line(who,"В сети",14,LinkDesk.MINT)
	return account

static func _fit_shell(ui,nav: Control, nav_scroll: ScrollContainer,content: VBoxContainer,
		margin: MarginContainer,account: Control, root: HBoxContainer) -> void:
	if not is_instance_valid(nav) or not nav.is_inside_tree() or root.is_queued_for_deletion(): return
	var vp:=ui.page_scroll as ScrollContainer
	var w:=vp.size.x
	var scale_factor:=LinkDesk.RelayColumns.display_scale(vp)
	var physical:=w*scale_factor
	var icons:=physical<=1050.0 or w<1080
	var rail:=clampf((64.0 if icons else (190.0 if physical<=1300 else 224.0))/scale_factor,64.0,w*(0.12 if icons else 0.21))
	if physical>2200.0: rail=maxf(rail,206)
	var xpad:=12 if icons else (19 if physical<=1300 else 26)
	nav_scroll.custom_minimum_size.x=rail
	nav_scroll.custom_minimum_size.y=0
	root.custom_minimum_size.y=maxf(340.0,vp.size.y-24.0)
	for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,xpad)
	for edge in ["top","bottom"]: margin.add_theme_constant_override("margin_"+edge,12 if icons else 18)
	if ui.active_page=="SOCIAL" and ui.social_tab=="LINK_DM":
		margin.add_theme_constant_override("margin_bottom",80)
		if not icons:
			for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,36)
	content.set_meta("link_content_width",maxf(280.0,w-40.0-rail-2*xpad))
	account.visible=physical>620.0
	for child in nav.find_children("*","Control",true,false):
		if child.has_meta("relay_wide"): child.visible=not icons
		if child is Button and child.has_meta("relay_label"):
			child.set_meta("relay_icons",icons)
			child.add_theme_constant_override("icon_max_width",clampi(roundi(20.0/scale_factor),18,52) if icons else 22)
			if not child.has_meta("relay_jump"): child.custom_minimum_size.y=maxf(43.0,ceilf(35.0/scale_factor)) if icons else 43.0
			child.text="" if icons else str(child.get_meta("relay_label"))
			child.alignment=HORIZONTAL_ALIGNMENT_CENTER if icons else HORIZONTAL_ALIGNMENT_LEFT
			if child.has_meta("relay_jump"): child.visible=not icons

# Every LINK route gets the same brand, sidebar, content inset and theme.
# This is a view factory only: no route, role, identity or inbox state writes.
static func link_page(ui, page: String) -> VBoxContainer:
	ui.shell_topbar.hide()
	ui.shell_background.color=LinkDesk.BG
	ui.page_scroll.add_theme_stylebox_override("panel",LinkDesk.box(LinkDesk.BG,LinkDesk.BG,0,0,0))
	var root:=preload("res://scripts/link_relay_shell.gd").new()
	root.name="LinkWorkspace"
	root.theme=LinkDesk.relay_theme()
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",0)
	ui.page_container.add_child(root)
	var nav_scroll := ScrollContainer.new()
	nav_scroll.name="LinkNavigationScroll"
	nav_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	nav_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	nav_scroll.follow_focus=true
	root.add_child(nav_scroll)
	var nav:=_link_panel(nav_scroll,LinkDesk.SURFACE)
	var edge:=LinkDesk.box(LinkDesk.SURFACE,LinkDesk.LINE,10,11,0)
	edge.set_border_width_all(0)
	edge.border_width_right=1
	nav.get_parent().add_theme_stylebox_override("panel",edge)
	_link_navigation(ui,nav,page)
	var margin:=MarginContainer.new()
	margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(margin)
	var content := VBoxContainer.new()
	content.name="LinkContent"
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",16)
	margin.add_child(content)
	var account:=_relay_header(ui,content,str(ui.social_tab) if page=="SOCIAL" else page)
	var update:=_fit_shell.bind(ui,nav,nav_scroll,content,margin,account,root)
	root.bind_layout(update,ui.page_scroll)
	return content

static func _link_social(ui) -> void:
	# Old browser history can contain the former combined workspace.
	if ui.social_tab=="PARTNERS": ui.social_tab="LINK_HQ"
	if not ui.social_tab in ["COMMUNITY","LINK_PROFILE","GROUPS","LINK_GUIDE","LINK_DM","LINK_HQ","LINK_PEOPLE","LINK_FRIENDS","LINK_REQUESTS"]: ui.social_tab="LINK_DM"
	var content := link_page(ui,"SOCIAL")
	if not ui.social_notice.is_empty():
		var notice := _link_label(ui._t(ui.social_notice),13,Color("#73e7c7"))
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(notice)
	match ui.social_tab:
		"LINK_DM": load("res://scripts/link_private_ui.gd").build(ui,content)
		"LINK_PEOPLE":
			var directory = load("res://scripts/link_people.gd").new()
			content.add_child(directory)
			directory.setup(ui)
		"LINK_PROFILE": LinkSections.identity(ui,content)
		"LINK_GUIDE": LinkSections.communication_guide(ui,content)
		"GROUPS": LinkGroupsUI.build(ui,content,{})
		"COMMUNITY": LinkSections.classic(ui,content,{})
		"LINK_HQ": LinkSections.hq(ui,content)
		"LINK_FRIENDS","LINK_REQUESTS": load("res://scripts/link_relay_connections_ui.gd").build(ui,content,ui.social_tab=="LINK_REQUESTS")

static func link_guest(ui) -> void:
	_link_social(ui)
