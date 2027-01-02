extends RefCounted

const GameBrand = preload("res://scripts/game_brand.gd")
const CyberDesign = preload("res://scripts/cyber_design.gd")
const BrowserShell = preload("res://scripts/browser_shell.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")
const FaceitAccounts = preload("res://scripts/faceit_accounts.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const VisualAssets = preload("res://scripts/visual_assets.gd")
const Views = preload("res://scripts/career_ui/views.gd")
const TEXT := InterfaceUI.TEXT
const ACCENT := InterfaceUI.ACCENT


static func build(ui: Control, startup: SceneTree=null) -> void:
	var background := ColorRect.new()
	ui.shell_background = background
	background.color = CyberDesign.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(background)

	var workspace := VBoxContainer.new()
	workspace.name = "CareerWorkspace"
	workspace.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	workspace.add_theme_constant_override("separation", 0)
	ui.add_child(workspace)
	var shell := HBoxContainer.new()
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_theme_constant_override("separation", 0)
	workspace.add_child(shell)

	var sidebar := PanelContainer.new()
	ui.shell_sidebar = sidebar
	sidebar.custom_minimum_size = Vector2(184, 0)
	sidebar.add_theme_stylebox_override("panel", ui._make_style(Color("#0d1626"), Color("#2a394f"), 0))
	shell.add_child(sidebar)

	var side_margin := MarginContainer.new()
	side_margin.add_theme_constant_override("margin_left", 10)
	side_margin.add_theme_constant_override("margin_right", 10)
	side_margin.add_theme_constant_override("margin_top", 12)
	side_margin.add_theme_constant_override("margin_bottom", 10)
	var side_scroll := ScrollContainer.new()
	ui.career_sidebar = side_scroll
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(side_scroll)
	side_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.add_child(side_margin)

	var side_column := VBoxContainer.new()
	side_column.add_theme_constant_override("separation", 4)
	side_margin.add_child(side_column)

	var brand := GameBrand.view(Vector2(0,64),false,"CareerBrand")
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_column.add_child(brand)

	var site_brand: Label = ui._label("HLTV",30,Color("#91bfff"),true)
	site_brand.name="PlatformSidebarBrand"
	site_brand.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	site_brand.hide()
	side_column.add_child(site_brand)
	var brand_rule := HSeparator.new()
	brand_rule.add_theme_stylebox_override("separator", InterfaceUI.surface(Color("#2a394f"), Color("#2a394f"), 0))
	side_column.add_child(brand_rule)

	var nav_items := InterfaceUI.NAV_ITEMS
	var batch_started:=Time.get_ticks_usec()
	for page in CyberDesign.NAV:
		if startup!=null and Time.get_ticks_usec()-batch_started>=4500:
			await startup.process_frame
			if not is_instance_valid(ui) or not ui.is_inside_tree(): return
			batch_started=Time.get_ticks_usec()
		if page=="SCENE":continue # Retired Teams destination; the ranking owns the club entry.
		var page_id := str(page)
		var caption: String = ui._t("MY PROFILE") if page_id == "PROFILE" else ui._t(page_id)
		for item in nav_items:
			if item[0] == page_id:
				caption = str(item[2] if ui.ui_language == "ru" else item[1])
				break
		if page_id == "PROFILE":
			caption = "МОЙ LINK"
		elif page_id == "MARKET":
			caption = "РЫНОК КЛУБОВ"
		elif page_id == "NEWS":
			caption = "ЛИЧНЫЕ СОБЫТИЯ"
		elif page_id == "CAREER":
			caption = "КОНТРАКТЫ"
		elif page_id == "CLUBS":
			caption = "РЕЙТИНГ КЛУБОВ"
		elif page_id == "PRO_STATS":
			caption = "СТАТИСТИКА"
		elif page_id == "LIVE":
			caption = "LIVE"
		elif page_id == "MENU":
			caption = ui._t("SETTINGS")
		var callback := Callable(ui,"_open_link_identity").bind("you") if page_id=="PROFILE" else Callable(ui,"_open_career_page").bind(page_id)
		var nav_button: Button = ui._button("", callback, false)
		nav_button.name = "CareerNav" + page_id
		nav_button.text = caption
		nav_button.tooltip_text = nav_button.text
		nav_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nav_button.custom_minimum_size = Vector2(0, 33)
		nav_button.clip_text = true
		nav_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nav_button.add_theme_font_size_override("font_size", InterfaceUI.TextReadability.CONTROL_TEXT)
		nav_button.add_theme_constant_override("h_separation", 7)
		nav_button.add_theme_constant_override("icon_max_width", 18)
		ui.nav_buttons[page_id] = nav_button
		side_column.add_child(nav_button)
		nav_button.visible = page_id in BrowserShell.local_pages(ui.active_page)
		style_nav(nav_button, page_id, page_id == ui.active_page)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_column.add_child(spacer)

	var footer_card: VBoxContainer = ui._card(side_column, "PLAYER STATUS", "", 84)
	# The global browser status line is now the sole persistent status strip.
	(footer_card.get_parent().get_parent() as Control).hide()
	ui.career_status_label = ui._label(InterfaceUI.career_status(ContractData.status(ui.career),ui.ui_language), 13, ACCENT, true)
	footer_card.add_child(ui.career_status_label)

	ui.faceit_sidebar = ScrollContainer.new()
	ui.faceit_sidebar.name = "FaceitSidebar"
	ui.faceit_sidebar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui.faceit_sidebar.hide()
	sidebar.add_child(ui.faceit_sidebar)

	var main_column := VBoxContainer.new()
	main_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_column.add_theme_constant_override("separation", 0)
	shell.add_child(main_column)
	ui.browser_shell = BrowserShell.new()
	workspace.add_child(ui.browser_shell)
	workspace.move_child(ui.browser_shell, 0)
	if startup!=null:
		await startup.process_frame
		if not is_instance_valid(ui) or not ui.is_inside_tree(): return
	await ui.browser_shell.setup(ui,ui.browser_state,startup)

	if startup!=null:
		await startup.process_frame
		if not is_instance_valid(ui) or not ui.is_inside_tree(): return
	var topbar := PanelContainer.new()
	ui.shell_topbar = topbar
	topbar.custom_minimum_size = Vector2(0, 34)
	topbar.add_theme_stylebox_override("panel", ui._make_style(Color("#111b2b"), Color("#2a394f"), 0))
	main_column.add_child(topbar)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 14)
	top_margin.add_theme_constant_override("margin_right", 14)
	top_margin.add_theme_constant_override("margin_top", 5)
	top_margin.add_theme_constant_override("margin_bottom", 5)
	topbar.add_child(top_margin)

	var top_row := HBoxContainer.new()
	ui.career_top = top_row
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 8)
	top_margin.add_child(top_row)

	ui.top_title = ui._label("CAREER HUB", 17, TEXT, true)
	ui.top_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(ui.top_title)

	ui.top_title.clip_text = true
	ui.faceit_top = HBoxContainer.new()
	ui.faceit_top.name = "FaceitTopbar"
	ui.faceit_top.add_theme_constant_override("separation",8)
	ui.faceit_top.hide()
	top_margin.add_child(ui.faceit_top)
	ui.faceit_top.alignment = BoxContainer.ALIGNMENT_END

	# One persistent clock, outside both workspace headers and page contents.
	var time_panel := PanelContainer.new()
	time_panel.name = "GlobalTimeControls"
	time_panel.add_theme_stylebox_override("panel", ui._make_style(Color("#090e19"), Color("#2a394f"), 0))
	workspace.add_child(time_panel)
	workspace.move_child(time_panel, 1)
	var time_margin := MarginContainer.new()
	time_margin.add_theme_constant_override("margin_left", 12)
	time_margin.add_theme_constant_override("margin_right", 12)
	time_margin.add_theme_constant_override("margin_top", 3)
	time_margin.add_theme_constant_override("margin_bottom", 3)
	time_panel.add_child(time_margin)
	var time_row := HFlowContainer.new()
	time_row.add_theme_constant_override("h_separation", 6)
	time_row.add_theme_constant_override("v_separation", 4)
	time_margin.add_child(time_row)
	ui.global_clock_status = ui._label("", 15, Color("#c7d7e5"), true)
	ui.global_clock_status.name = "GlobalTimeStatus"
	# Long activity and save messages can use a second line inside the clock.
	# Never let their natural width reflow the buttons to the right.
	ui.global_clock_status.custom_minimum_size = Vector2(700,52)
	ui.global_clock_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.global_clock_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	time_row.add_child(ui.global_clock_status)
	ui._build_clock_controls(time_row, true)
	if is_instance_valid(Soundtrack.mini_player):
		var radio: Button = ui._button("♫",Callable(Soundtrack,"toggle_radio"),false)
		radio.tooltip_text = "Радио · F8"
		radio.custom_minimum_size.x = 44.0
		radio.name="GlobalRadio"
		time_row.add_child(radio)
		Soundtrack.set_radio_embedded(true)

	ui.fixed_page_bar = VBoxContainer.new()
	ui.fixed_page_bar.name = "FixedPageBar"
	ui.fixed_page_bar.add_theme_constant_override("separation",4)
	ui.fixed_page_bar.hide()
	main_column.add_child(ui.fixed_page_bar)
	var scroll := ScrollContainer.new()
	ui.page_scroll = scroll
	scroll.name = "PageScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	main_column.add_child(scroll)

	var content_margin := MarginContainer.new()
	content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_margin.add_theme_constant_override("margin_left", 14)
	content_margin.add_theme_constant_override("margin_right", 14)
	content_margin.add_theme_constant_override("margin_top", 12)
	content_margin.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(content_margin)

	ui.page_container = VBoxContainer.new()
	ui.page_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.page_container.add_theme_constant_override("separation", 6)
	content_margin.add_child(ui.page_container)
	ui.page_scroll.resized.connect(Callable(ui, "_cyber_resize"))


static func style_nav(button: Button, page_id: String, selected: bool) -> void:
	# Each button owns its overrides; unchanged selection does not need new StyleBoxes.
	var accent := CyberDesign.page_accent(page_id)
	var signature := "%s:%s:%s" % [page_id,str(selected),accent.to_html()]
	if str(button.get_meta("career_nav_style",""))==signature: return
	button.set_meta("career_nav_style",signature)
	button.icon = CyberDesign.profile_icon() if page_id=="PROFILE" else VisualAssets.nav_icon("STATS" if page_id=="PRO_STATS" else page_id, false)
	button.add_theme_stylebox_override("normal", CyberDesign.navigation(selected, false,accent))
	button.add_theme_stylebox_override("hover", CyberDesign.navigation(selected, true,accent))
	button.add_theme_stylebox_override("pressed", CyberDesign.navigation(true, true,accent))
	button.add_theme_color_override("font_color", accent if selected else TEXT)
	button.add_theme_color_override("font_hover_color", accent)
	button.add_theme_color_override("font_pressed_color", accent)
	button.add_theme_color_override("icon_normal_color", accent if selected else Color.WHITE)
	button.add_theme_color_override("icon_hover_color", Color.WHITE)
	button.add_theme_color_override("icon_pressed_color", Color.WHITE)


static func prepare_page(ui: Control, page_id: String, changed_page: bool,waiting: bool=false) -> void:
	# Drop dashboard references before detaching outgoing page controls.
	ui.calendar_dashboard.clear()
	ui.calendar_status_label=null
	ui.calendar_progress_label=null
	ui.calendar_energy_bar=null
	ui.calendar_condition_label=null
	ui.calendar_fatigue_bar=null
	ui.calendar_strain_meter=null
	ui.map_cards.clear()
	ui.map_picker_ref = null
	ui.find_match_button = null
	ui.match_status_label = null
	ui.queue_count_label = null
	ui.queue_console.clear()
	ui.room_score_label = null
	ui.room_phase_label = null
	ui.room_note_label = null
	ui.room_position_label = null
	ui.room_pause_button = null
	ui.room_economy_label = null
	ui.room_cells.clear()
	ui.room_rows.clear()
	ui.room_journal = null
	ui.room_journal_round = -1
	ui.room_timeline = null
	ui.room_timeline_round = -1
	for child in ui.page_container.get_children():
		ui.page_container.remove_child(child)
		child.queue_free()
	# Keep page chrome compact on every workspace; preserve native font sizes.
	# Long data is paginated by its own controls, never clipped here.
	var compact_margin:=ui.page_container.get_parent() as MarginContainer
	var short_screen:=ui.get_viewport_rect().size.y<820.0
	var history: bool=ui.faceit_workspace and page_id=="FACEIT" and ui.faceit_tab=="MATCHES" and not ui.has_meta("faceit_archive_view")
	var season_page:bool=ui.faceit_workspace and page_id=="FACEIT_SEASON"
	var ladder_page:bool=ui.faceit_workspace and page_id in ["LADDER","FACEIT_MONTHLY"]
	compact_margin.add_theme_constant_override("margin_left",44 if season_page else (31 if ladder_page else (28 if history else 14)))
	compact_margin.add_theme_constant_override("margin_right",31 if season_page else (18 if ladder_page else (28 if history else 14)))
	compact_margin.add_theme_constant_override("margin_top",12 if season_page else (14 if history or ladder_page else (4 if short_screen or ui.room_open else 8)))
	compact_margin.add_theme_constant_override("margin_bottom",20 if history or season_page or ladder_page else (4 if short_screen or ui.room_open else 6))
	ui.page_container.add_theme_constant_override("separation",12 if history else (5 if short_screen or ui.room_open else 7))
	if page_id in ["MY_CAREER","ACHIEVEMENTS"]:
		for edge in ["left","right","top","bottom"]: compact_margin.add_theme_constant_override("margin_"+edge,0)
	ui.fixed_page_bar.add_theme_constant_override("separation",3 if short_screen or ui.room_open else 5)
	# Fill the available height only for the records workspace. Reset when
	# leaving it so other pages keep their established scrolling layout.
	var fill_records: bool = page_id=="CYBERSHOKE" and ui.dm_tab=="RECORDS"
	ui.page_container.size_flags_vertical=Control.SIZE_EXPAND_FILL if fill_records else Control.SIZE_FILL
	compact_margin.size_flags_vertical=Control.SIZE_EXPAND_FILL if fill_records else Control.SIZE_FILL
	# Detach the outgoing controls before propagating the incoming site theme.
	ui._apply_page_theme(page_id)
	# Standalone sites do not need an empty or unrelated career sidebar.
	var local_pages: Array = BrowserShell.local_pages(page_id)
	var site_brand := ui.career_sidebar.find_child("PlatformSidebarBrand",true,false) as Label
	var old_brand := ui.career_sidebar.find_child("CareerBrand",true,false) as Control
	if is_instance_valid(site_brand):
		site_brand.text="HLTV"
		site_brand.add_theme_color_override("font_color",CyberDesign.page_accent(page_id))
		site_brand.visible=not ui.faceit_workspace and not local_pages.is_empty()
	if is_instance_valid(old_brand): old_brand.hide()
	ui.shell_sidebar.visible = (FaceitAccounts.signed_in(ui.career) and not ui.faceit_login_required) if ui.faceit_workspace else not local_pages.is_empty()
	ui.shell_topbar.visible = page_id not in ["MY_CAREER","ACHIEVEMENTS","OVERVIEW","AIM","TRAINING","CYBERSHOKE","CS_UPDATES","DARKNET","HOUSING","PC_STORE","DELIVERY","CASE_RUSH","SKIN_MARKET"]
	# Avoid two full sidebars on the dossier. All site navigation/search
	# remains available via the mast, and restores normally on other pages.
	if ui.faceit_workspace and page_id=="PROFILE" and not ui.faceit_login_required:
		var tools_open:=bool(ui.get_meta("faceit_dossier_site_tools",false))
		ui.shell_sidebar.visible=tools_open and FaceitAccounts.signed_in(ui.career)
		ui.shell_topbar.visible=tools_open
	# A loading indicator must not request the pending site's own theme.
	if waiting: _set_background(ui,Color("#101722"))
	match "" if waiting else page_id:
		"OVERVIEW":
			_set_background(ui, Color("#101722"))
		"AIM", "TRAINING":
			_set_background(ui, Views.AimUI.BG, Views.AimUI.platform_theme())
		"CYBERSHOKE":
			_set_background(ui, Views.DMUI.BG, Views.DMUI.platform_theme())
		"DARKNET":
			var site = Views.DarknetUI
			_set_background(ui, site.BG, site.platform_theme())
		"HOUSING","PC_STORE","DELIVERY":
			_set_background(ui, Color("#101722"))
		"MY_CAREER":
			_set_background(ui, Color("#090e19"))
		"ACHIEVEMENTS":
			_set_background(ui, Color("#0e0d19"))
		"CASE_RUSH":
			_set_background(ui, Color("#161a23"))
		"SKIN_MARKET":
			var market = Views.SkinMarket
			_set_background(ui, market.BG, market.platform_theme())

	if changed_page:
		ui.page_scroll.set_deferred("scroll_vertical", 0)
		ui.page_scroll.set_deferred("scroll_horizontal", 0)

	var nav_page := page_id
	if page_id == "PROFILE" and ui.profile_id != "you":
		nav_page = ui.profile_return
	if not nav_page in local_pages and page_id in local_pages:
		nav_page = page_id
	for key in ui.nav_buttons.keys():
		var button: Button = ui.nav_buttons[key]
		button.visible = str(key) in local_pages
		var is_active: bool = str(key) == nav_page
		style_nav(button, str(key), is_active)


static func _set_background(ui: Control, color: Color, skin: Theme = null) -> void:
	ui.shell_background.color = color
	if skin != null:
		ui.page_container.theme = skin
		ui.page_scroll.theme = skin
	ui.page_scroll.add_theme_stylebox_override("panel", ui._make_style(color, color, 0))
