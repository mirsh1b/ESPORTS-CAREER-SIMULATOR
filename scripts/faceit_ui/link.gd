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

static func _link_nav_item(ui, nav: VBoxContainer, title: String, icon: String, node_name: String, action: Callable, selected: bool=false) -> void:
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
	button.accessibility_name=("Текущий раздел: " if selected else "")+title
	button.add_theme_constant_override("h_separation",12)
	button.add_theme_color_override("font_color",LinkDesk.TEXT if selected else Color("#cec9d9"))
	button.add_theme_color_override("icon_normal_color",LinkDesk.ACCENT if selected else LinkDesk.DIM)
	if selected:
		var skin:=LinkDesk.box(Color("#3c3156"),Color("#544275"))
		skin.border_width_left=3
		skin.border_color=Color("#8164af")
		button.add_theme_stylebox_override("normal",skin)
		button.add_theme_font_override("font",LinkSections.heading_font())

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
	LinkDesk.glyph(brand,"LINK",44)
	var wordmark:=LinkDesk.v(brand,0)
	wordmark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	wordmark.add_child(_link_label("LINK",29,LinkDesk.TEXT))
	wordmark.add_child(_link_label("Социальная сеть",14,LinkDesk.DIM))
	nav.add_child(_link_divider())
	var private_inbox=preload("res://scripts/link_private_inbox.gd")
	var total:=Dialogue.total_unread(private_inbox.existing_state(ui.career))
	var groups:=LinkGroupsUI.G.invite_count(ui.career)+LinkGroupsUI.G.total_unread(ui.career)
	var tab:=Callable(ui,"_set_social_tab")
	_link_nav_item(ui,nav,"Сообщения"+("  ·  %d"%total if total else ""),"MESSAGES","LinkPrivateNav",tab.bind("LINK_DM"),selected=="LINK_DM")
	_link_nav_item(ui,nav,"Поиск людей","LFG","LinkPeopleNav",tab.bind("LINK_PEOPLE"),selected=="LINK_PEOPLE")
	_link_nav_item(ui,nav,"Группы"+("  ·  %d"%groups if groups else ""),"GROUPS","LinkGroupsNav",tab.bind("GROUPS"),selected=="GROUPS")
	_link_nav_item(ui,nav,"Мой профиль","LINK_PROFILE","LinkIdentityNav",tab.bind("LINK_PROFILE"),selected=="LINK_PROFILE")
	_link_nav_item(ui,nav,"Справочник","GUIDE","LinkGuideNav",tab.bind("LINK_GUIDE"),selected=="LINK_GUIDE")
	nav.add_child(_link_divider())
	nav.add_child(_link_label("   СООБЩЕСТВА",12,LinkDesk.DIM))
	_link_nav_item(ui,nav,"LINK Classic","COMMUNITY","LinkSection_CLASSIC",tab.bind("COMMUNITY"),selected=="COMMUNITY")
	_link_nav_item(ui,nav,"Штаб команды","PARTNERS","LinkSection_HQ",tab.bind("LINK_HQ"),selected=="LINK_HQ")
	nav.add_child(_link_divider())
	nav.add_child(_link_label("   КАРЬЕРА",12,LinkDesk.DIM))
	_link_nav_item(ui,nav,"Личные события","EVENTS","LinkOpenNEWS",Callable(ui,"_open_career_page").bind("NEWS"),selected=="NEWS")
	_link_nav_item(ui,nav,"Награды","AWARDS","LinkOpenAWARDS",Callable(ui,"_open_career_page").bind("AWARDS"),selected=="AWARDS")
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	nav.add_child(spacer)
	nav.add_child(_link_divider())
	nav.add_child(_link_label("   FACEIT   ↗",12,Color("#edb487")))
	_link_nav_item(ui,nav,"Друзья FACEIT","FRIENDS","FaceitSocialBack",Callable(ui,"_open_faceit_social").bind("FRIENDS"))
	_link_nav_item(ui,nav,"Заявки в друзья","INCOMING","LinkFaceitRequests",Callable(ui,"_open_faceit_social").bind("INCOMING"))

# Every LINK route gets the same brand, sidebar, content inset and theme.
# This is a view factory only: no route, role, identity or inbox state writes.
static func link_page(ui, page: String) -> VBoxContainer:
	ui.shell_topbar.hide()
	ui.shell_background.color=LinkDesk.BG
	ui.page_scroll.add_theme_stylebox_override("panel",LinkDesk.box(LinkDesk.BG,LinkDesk.BG,0,0,0))
	var root := HBoxContainer.new()
	root.name="LinkWorkspace"
	root.theme=preload("res://scripts/cyber_design.gd").page_theme("SOCIAL")
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",10)
	root.custom_minimum_size.y=maxf(320.0,ui.page_scroll.size.y-16.0)
	ui.page_container.add_child(root)
	var view_width: float=ui.get_viewport_rect().size.x
	var rail_width := 248.0 if view_width>=1180.0 else (214.0 if view_width>=900.0 else 188.0)
	var nav_scroll := ScrollContainer.new()
	nav_scroll.name="LinkNavigationScroll"
	nav_scroll.custom_minimum_size.x=rail_width
	nav_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	nav_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	nav_scroll.follow_focus=true
	root.add_child(nav_scroll)
	var nav := _link_panel(nav_scroll,LinkDesk.SURFACE,0.20)
	_link_navigation(ui,nav,page)
	var content := VBoxContainer.new()
	content.name="LinkContent"
	content.set_meta("link_content_width",maxf(300.0,view_width-40.0-10.0-rail_width))
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",8)
	root.add_child(content)
	return content

static func _link_social(ui) -> void:
	# Old browser history can contain the former combined workspace.
	if ui.social_tab=="PARTNERS": ui.social_tab="LINK_HQ"
	if not ui.social_tab in ["COMMUNITY","LINK_PROFILE","GROUPS","LINK_GUIDE","LINK_DM","LINK_HQ","LINK_PEOPLE"]: ui.social_tab="LINK_DM"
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

static func link_guest(ui) -> void:
	_link_social(ui)
