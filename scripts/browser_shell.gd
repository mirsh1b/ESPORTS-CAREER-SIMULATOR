extends "res://scripts/browser_shell/routes.gd"

const DecisionUI = preload("res://scripts/decision_ui.gd")

func tr_ui(ru: String, _en: String) -> String:
	return ru

func setup(ui: Control, memory: Dictionary, startup: SceneTree=null) -> void:
	game = ui
	state = memory
	var saves := get_node_or_null("/root/SaveManager")
	if saves!=null:
		_memory_path = str(saves.get("save_path"))+MEMORY_SUFFIX
	if state.is_empty():
		# Start on Home alone. Restore only favorite site IDs
		# and their widths, never previous pages, accounts or history.
		var saved := read_memory(_memory_path)
		state.merge({"tabs":{},"order":[],"active":"home","aim_return":"home","tab_widths":saved.get("tab_widths",{}),"catalog_version":CATALOG_VERSION,"pinned":saved.get("pinned",[])})
		_ensure("home")

	state["pinned"] = _clean_pins(state.get("pinned",[]))
	state["tab_widths"] = _clean_tab_widths(state.get("tab_widths",{}),state["tabs"],state["pinned"])
	name = "BrowserShell"
	add_theme_constant_override("separation",0)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"BrowserFrame"
	add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	frame.add_child(stack)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",8)
	stack.add_child(top)
	tab_scroll = ScrollContainer.new()
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tab_scroll)
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation",4)
	tab_scroll.add_child(tabs)
	overflow = MenuButton.new()
	overflow.name = "BrowserOverflow"
	overflow.custom_minimum_size = Vector2(70,30)
	overflow.flat = false
	overflow.tooltip_text = "Управление вкладками и их размерами"
	overflow.add_theme_font_size_override("font_size",15)
	top.add_child(overflow)
	overflow.get_popup().id_pressed.connect(func(i: int):
		if i==MANAGE_TABS_ID:
			_show_tab_manager()
		elif i>=0 and i<_overflow_sites.size():
			open_site(str(_overflow_sites[i])))
	_tab_context = PopupMenu.new()
	_tab_context.name = "BrowserTabContext"
	add_child(_tab_context)
	_tab_context.id_pressed.connect(func(i: int): _tab_action(i,_context_site))
	_home_button = _tool("home","Стартовая страница",func(): game.call("_open_career_page","OVERVIEW"))
	_home_button.text = "Обзор"
	_home_button.custom_minimum_size.x = 116
	_home_button.name="BrowserHome"
	top.add_child(_home_button)
	top.move_child(_home_button,0)
	add = MenuButton.new()
	add.name = "BrowserNewTab"
	add.text = "+ Сайты"
	add.tooltip_text = "Открыть сайт или восстановить все вкладки"
	add.custom_minimum_size = Vector2(102,34)
	add.add_theme_font_override("font",Kit.BOLD)
	add.add_theme_font_size_override("font_size",17)
	add.flat = false
	top.add_child(add)
	# The site catalog stays leftmost, ahead of the home shortcut and scrollable tabs.
	top.move_child(add,0)
	# Visible even when the scrollable browser tabs overflow at narrow widths.
	skin_shortcut = _button("СКИНЫ","Открыть торговую площадку скинов",open_site.bind("skins"))
	skin_shortcut.name = "BrowserSkinShortcut"
	skin_shortcut.custom_minimum_size = Vector2(124,30)
	top.add_child(skin_shortcut)

	# Career utilities live in the browser's upper-right chrome, not in the
	# start-page content. Keep them compact and reachable from every site.
	var utility_actions := HBoxContainer.new()
	utility_actions.name = "BrowserUtilityShortcuts"
	utility_actions.add_theme_constant_override("separation",4)
	top.add_child(utility_actions)
	calendar_shortcut = _tool("calendar","Календарь карьеры",Callable(game,"_open_career_page").bind("CALENDAR"))
	calendar_shortcut.name = "BrowserCalendarShortcut"
	utility_actions.add_child(calendar_shortcut)
	settings_shortcut = _tool("settings","Настройки интерфейса",Callable(game,"_open_career_page").bind("MENU"))
	settings_shortcut.name = "BrowserSettingsShortcut"
	utility_actions.add_child(settings_shortcut)

	if startup!=null: await startup.process_frame
	var popup := add.get_popup()
	var keys: Array = []
	popup.add_item("Восстановить все вкладки",RESTORE_ALL_ID)
	popup.add_separator()
	var started:=Time.get_ticks_usec()
	for group in SITE_GROUPS:
		for id in group[2]:
			if startup!=null and Time.get_ticks_usec()-started>=4000:
				await startup.process_frame
				started=Time.get_ticks_usec()
			if SITES.has(id) and not keys.has(id):
				popup.add_icon_item(SiteArt.icon(str(id)),tr_ui(str(group[0]),str(group[1]))+" · "+_title(id),keys.size())
				keys.append(id)
	# Future sites remain reachable even if uncategorized.
	for id in SITES:
		if id!="home" and not keys.has(id):
			popup.add_icon_item(SiteArt.icon(str(id)),_title(id),keys.size())
			keys.append(id)
	popup.id_pressed.connect(func(i: int):
		if i==RESTORE_ALL_ID:
			restore_all_sites()
		elif i>=0 and i<keys.size():
			open_site(str(keys[i])))
	add.about_to_popup.connect(func():
		popup.set_item_disabled(popup.get_item_index(RESTORE_ALL_ID),state["tabs"].size()==SITES.size() or _busy())
		for index in popup.item_count:
			var key := popup.get_item_id(index)
			if popup.is_item_separator(index) or key<0 or key>=keys.size(): continue
			var title := popup.get_item_text(index).trim_prefix("★ ")
			popup.set_item_text(index,("★ " if state["pinned"].has(keys[key]) else "")+title))
	var tools_row := HFlowContainer.new()
	tools_row.add_theme_constant_override("h_separation",10)
	tools_row.add_theme_constant_override("v_separation",3)
	stack.add_child(tools_row)
	var row := HBoxContainer.new()
	row.custom_minimum_size.x=460
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.size_flags_stretch_ratio=1.15
	row.add_theme_constant_override("separation",3)
	tools_row.add_child(row)
	back = _tool("back","Назад",go.bind(-1))
	back.name = "BrowserBack"
	row.add_child(back)
	forward = _tool("arrow","Вперёд",go.bind(1))
	forward.name = "BrowserForward"
	row.add_child(forward)
	reload = _tool("reload","Обновить страницу",refresh)
	reload.name = "BrowserReload"
	row.add_child(reload)
	address = LineEdit.new()
	address.name = "BrowserAddress"
	address.custom_minimum_size.y = 31
	address.add_theme_font_size_override("font_size",16)
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.placeholder_text = "Введите адрес площадки"
	address.text_submitted.connect(_address_entered)
	row.add_child(address)
	go_button = _tool("open","Перейти",func(): _address_entered(address.text))
	go_button.name = "BrowserGo"
	row.add_child(go_button)
	address.text_changed.connect(func(_value: String): _hint_error=false; hint.hide())
	if startup!=null: await startup.process_frame
	var status_row := HFlowContainer.new()
	status_row.add_theme_constant_override("h_separation",8)
	status_row.add_theme_constant_override("v_separation",3)
	status_row.custom_minimum_size.x=500
	status_row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status_row.size_flags_stretch_ratio=1.5
	tools_row.add_child(status_row)
	var identity := HBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation",6)
	status_row.add_child(identity)
	career_badge = LevelBadge.make(int(game.career.get("elo",650)),true,32)
	career_badge.name = "BrowserCareerLevel"
	identity.add_child(career_badge)
	career_status = Label.new()
	career_status.name = "BrowserCareerStatus"
	career_status.add_theme_font_size_override("font_size",16)
	career_status.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	career_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	career_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	identity.add_child(career_status)
	_watch_practice(status_row)
	notification_button = _button("Почта","Входящие письма",open_inbox)
	notification_button.name = "BrowserNotifications"
	notification_button.custom_minimum_size.y = 29
	notification_button.icon=SiteArt.icon("mail")
	notification_button.add_theme_constant_override("icon_max_width",16)
	status_row.add_child(notification_button)
	social_notification_button = _button("Приглашения","Заявки и приглашения FACEIT",open_social_invites)
	social_notification_button.name = "BrowserSocialNotifications"
	social_notification_button.custom_minimum_size.y = 29
	social_notification_button.icon=SiteArt.icon("messages")
	social_notification_button.add_theme_constant_override("icon_max_width",16)
	status_row.add_child(social_notification_button)
	social_notification_button.hide()
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color",Chrome.WARNING)
	hint.hide()
	stack.add_child(hint)
	_update(true)

# The persistent clock can replace only its contextual speed buttons.
# Retheme those newly mounted controls without rebuilding browser chrome.
func repaint_clock_controls() -> void:
	if is_instance_valid(_clock_strip): _chrome.paint_clock(_clock_strip)

func _watch_practice(status_row: HFlowContainer) -> void:
	var permit = get_node_or_null("/root/PracticePermit")
	if not is_instance_valid(permit): return
	if permit.available():
		_install_practice(status_row)
	elif permit.is_processing():
		permit.granted.connect(_install_practice.bind(status_row),CONNECT_ONE_SHOT)

func _install_practice(status_row: HFlowContainer) -> void:
	if not is_instance_valid(status_row) or is_instance_valid(_practice_button): return
	var permit = get_node_or_null("/root/PracticePermit")
	if not is_instance_valid(permit) or not permit.available(): return
	_practice_button=_button("Редактор","Характеристики и проба CYBERSHOKE · правки применяются после подтверждения",_open_practice)
	_practice_button.name="BrowserPractice"
	_practice_button.custom_minimum_size.y=29
	_practice_button.add_theme_color_override("font_color",Color("#66efc9"))
	_practice_button.disabled=_busy()
	status_row.add_child(_practice_button)
	status_row.move_child(_practice_button,1)

func _open_practice() -> void:
	var permit = get_node_or_null("/root/PracticePermit")
	if not is_instance_valid(permit) or not permit.available() or _busy(): return
	var studio = load("res://scripts/practice/studio.gd")
	var reason: String = "Редактор временно недоступен."
	if studio!=null and studio.can_instantiate():
		if not studio.can_enter(game):
			reason="Завершите текущую активность и дождитесь окончания шага времени."
		else:
			var stats: Dictionary = studio.read_stats(game.career)
			if not stats.is_empty():
				var view: CanvasLayer = studio.new()
				game.add_child(view)
				var editor = load("res://scripts/career_attribute_edit.gd")
				if editor!=null and editor.can_instantiate():
					editor.attach(game,view,stats)
				else:
					view.call("present",stats)
				return
			reason="Для пробы нужны все семь характеристик персонажа. В этой карьере часть значений недоступна."
	var message := AcceptDialog.new()
	message.title="Редактор персонажа"
	message.dialog_text=reason
	message.canceled.connect(message.queue_free)
	message.confirmed.connect(message.queue_free)
	add_child(message)
	DecisionUI.ask(message,"КАРЬЕРА",DecisionUI.MINT,"Закрыть",504)

func _tool(glyph: String, tip: String, action: Callable) -> Button:
	var button := _button("",tip,action)
	button.accessibility_name = tip
	button.theme_type_variation = &"BrowserTool"
	button.icon = Kit.icon(glyph,Color.WHITE)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width",21)
	button.add_theme_constant_override("h_separation",8)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.custom_minimum_size = Vector2(38,36)
	button.focus_mode = Control.FOCUS_ALL
	return button

# Site tabs own global navigation; the sidebar contains only local pages.
static func local_pages(page: String) -> Array:
	# LINK routes all mount the same full social rail inside LinkWorkspace.
	if page in ["SOCIAL","NEWS","AWARDS","AIM"]: return []
	match str(ROUTES.get(page,"home")):
		"scene": return ["CLUBS","PRO_STATS","TOURNAMENTS","CAREER","ROSTER","MARKET"]
		"faceit": return ["LADDER","STATS","LIVE","FACEIT_SEASON","FACEIT_MONTHLY"]
		_: return []

# A different FACEIT account must not reopen the previous account's
# conversation, search filter, or hidden profile through browser history.
# All other sites (in particular LINK) retain their own history.
func reset_faceit_routes() -> void:
	if not state.get("tabs",{}).has("faceit"): return
	state["tabs"]["faceit"]={"history":[_default("faceit")],"index":0}

func set_tab_width(site: String, requested_width: int, persist: bool = true) -> bool:
	var opened: Dictionary = state.get("tabs",{})
	if _busy() or site=="home" or not opened.has(site):
		return false
	var width := clampi(requested_width,TAB_WIDTH_MIN,TAB_WIDTH_MAX)
	var widths: Dictionary = state.get("tab_widths",{})
	if tab_width(site)==width:
		return false
	if width==_default_tab_width(site):
		widths.erase(site)
	else:
		widths[site] = width
	state["tab_widths"] = widths
	var row := find_child("BrowserTabRow_"+site,true,false) as HBoxContainer
	if is_instance_valid(row):
		row.custom_minimum_size.x = width
	if is_instance_valid(tabs):
		tabs.queue_sort()
	if persist:
		flush_memory()
	return true

func reset_tab_width(site: String) -> bool:
	return set_tab_width(site,_default_tab_width(site))

func _manager_width_changed(value: float, site: String) -> void:
	# Apply every step on screen. Persist only after the control settles,
	# or when the dialog closes. Career/exit flushes remain authoritative.
	if set_tab_width(site,roundi(value),false):
		_manager_save.start()

func _manager_visibility_changed() -> void:
	if not _manager.visible and is_instance_valid(_manager_save) and not _manager_save.is_stopped():
		flush_memory()

func _manager_reset_width(site: String, counter: SpinBox) -> void:
	reset_tab_width(site)
	counter.set_value_no_signal(tab_width(site))

func toggle_pin(site: String) -> bool:
	if _busy() or site=="home" or not state["tabs"].has(site): return false
	var pins: Array = state["pinned"]
	if pins.has(site): pins.erase(site)
	elif pins.size()<MAX_PINNED_TABS: pins.append(site)
	else: return false
	_update()
	flush_memory()
	return true

func move_tab_step(site: String, step: int) -> bool:
	var order: Array = state["order"]
	var index := order.find(site)
	var target := index+step
	if index<0 or target<0 or target>=order.size() or step==0: return false
	return move_tab(site,str(order[target]),step>0)

func _show_tab_context(site: String) -> void:
	if _busy() or not state["tabs"].has(site): return
	_context_site = site
	_tab_context.clear()
	var pinned: bool = state["pinned"].has(site)
	_tab_context.add_item("Открепить" if pinned else "Закрепить",0)
	_tab_context.set_item_disabled(0,not pinned and state["pinned"].size()>=MAX_PINNED_TABS)
	_tab_context.add_item("Переместить влево",1)
	_tab_context.add_item("Переместить вправо",2)
	_tab_context.set_item_disabled(1,state["order"].find(site)==0)
	_tab_context.set_item_disabled(2,state["order"].find(site)==state["order"].size()-1)
	if _can_close(site): _tab_context.add_item("Закрыть",3)
	_tab_context.add_separator()
	_tab_context.add_item("Все вкладки…",4)
	_tab_context.position = Vector2i(get_viewport().get_mouse_position())
	_tab_context.popup()

func _tab_action(action: int, site: String) -> void:
	if _busy(): return
	match action:
		0: toggle_pin(site)
		1: move_tab_step(site,-1)
		2: move_tab_step(site,1)
		3: close_site(site)
		4:
			_show_tab_manager()
			return
	if is_instance_valid(_manager) and _manager.visible: _refresh_manager.call_deferred()

func _show_tab_manager() -> void:
	if _busy(): return
	if not is_instance_valid(_manager):
		_manager = AcceptDialog.new()
		_manager.name = "BrowserTabManager"
		_manager.title = "Управление вкладками"
		_manager.ok_button_text = "Готово"
		_manager_save = Timer.new()
		_manager_save.one_shot = true
		_manager_save.wait_time = 0.4
		add_child(_manager_save)
		_manager_save.timeout.connect(flush_memory)
		_manager.visibility_changed.connect(_manager_visibility_changed)
		add_child(_manager)
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(780,116)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_manager.add_child(scroll)
		_manager_rows = VBoxContainer.new()
		_manager_rows.add_theme_constant_override("separation",7)
		_manager_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(_manager_rows)
		_manager_help = Label.new()
		_manager_help.add_theme_font_size_override("font_size",17)
		_manager_help.add_theme_color_override("font_color",DecisionUI.SUB)
		_manager_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_manager_rows.add_child(_manager_help)
	if _manager.theme != theme: _manager.theme = theme
	_refresh_manager()
	DecisionUI.action(_manager.get_ok_button(),DecisionUI.MINT,true)
	_manager.popup_centered_clamped(Vector2i(900,clampi(110+(_manager_rows.get_child_count()-1)*49,212,720)))

func _refresh_manager() -> void:
	if not is_instance_valid(_manager_rows): return
	# Keep stable widgets (including focus) when moving or pinning a tab.
	var retained := {}
	for child in _manager_rows.get_children():
		if child == _manager_help: continue
		var site := str(child.get_meta("manager_site",""))
		if state["order"].has(site):
			retained[site] = child
		else:
			_manager_rows.remove_child(child)
			child.queue_free()
	_manager_help.text = "Закреплено %d из %d    ·    Стрелки меняют порядок вкладок, поле с числом — ширину." % [state["pinned"].size(),MAX_PINNED_TABS]
	var order: Array = state["order"].filter(func(id): return id!="home")
	_manager_help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if order.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	_manager_help.size_flags_vertical=Control.SIZE_EXPAND_FILL if order.is_empty() else Control.SIZE_FILL
	_manager_help.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if order.is_empty():
		_manager_help.text="Открыта только стартовая страница.\nДобавь сайт через «+ Сайты», чтобы закрепить вкладку или изменить её ширину."
	var visible := visible_sites()
	for i in range(order.size()):
		var id := str(order[i])
		var pinned: bool = state["pinned"].has(id)
		var signature := [pinned,not pinned and state["pinned"].size()>=MAX_PINNED_TABS,i==0,i==order.size()-1,visible.has(id),_title(id),_chrome.site]
		var old := retained.get(id) as HBoxContainer
		if is_instance_valid(old):
			if old.get_meta("manager_signature",[]) == signature:
				if old.get_index() != i+1: _manager_rows.move_child(old,i+1)
				var counter := old.get_node("BrowserManagerWidth_"+id) as SpinBox
				if roundi(counter.value) != tab_width(id): counter.set_value_no_signal(tab_width(id))
				continue
			_manager_rows.remove_child(old)
			old.queue_free()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",9)
		row.set_meta("manager_site",id)
		row.set_meta("manager_signature",signature)
		_manager_rows.add_child(row)
		if row.get_index() != i+1: _manager_rows.move_child(row,i+1)
		var emblem := TextureRect.new()
		emblem.texture=SiteArt.icon(id)
		emblem.custom_minimum_size=Vector2(30,30)
		emblem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emblem.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(emblem)
		var label := Label.new()
		label.add_theme_font_size_override("font_size",18)
		label.text = _title(id)+( " · "+"скрыта" if not visible.has(id) else "")
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_color_override("font_color",_chrome.muted if not visible.has(id) else Chrome.INK)
		row.add_child(label)
		var width_control := SpinBox.new()
		width_control.name = "BrowserManagerWidth_"+id
		width_control.min_value = TAB_WIDTH_MIN
		width_control.max_value = TAB_WIDTH_MAX
		width_control.step = 4
		width_control.value = tab_width(id)
		width_control.suffix = " px"
		width_control.custom_minimum_size = Vector2(115,42)
		width_control.tooltip_text = "Ширина вкладки в пикселях"
		width_control.value_changed.connect(_manager_width_changed.bind(id))
		row.add_child(width_control)
		var reset_width := _button("↺","Вернуть стандартную ширину",_manager_reset_width.bind(id,width_control))
		reset_width.name = "BrowserManagerResetWidth_"+id
		row.add_child(reset_width)
		var pin := _button("★" if pinned else "☆","Открепить" if pinned else "Закрепить",_tab_action.bind(0,id))
		pin.name = "BrowserManagerPin_"+id
		if pinned: pin.add_theme_color_override("font_color",Color("#f5c66a"))
		pin.disabled = not pinned and state["pinned"].size()>=MAX_PINNED_TABS
		SharedUI.set_button_hint(pin,"Лимит избранного. Открой сайт со ★ через «+ Сайты» и открепи его.",pin.tooltip_text)
		row.add_child(pin)
		var up := _button("↑","Выше",_tab_action.bind(1,id))
		up.name = "BrowserManagerUp_"+id
		up.disabled = i==0
		SharedUI.set_button_hint(up,"Это первая вкладка.",up.tooltip_text)
		row.add_child(up)
		var down := _button("↓","Ниже",_tab_action.bind(2,id))
		down.disabled = i==order.size()-1
		SharedUI.set_button_hint(down,"Это последняя вкладка.",down.tooltip_text)
		row.add_child(down)
		if _can_close(id):
			row.add_child(_button("×","Закрыть",_tab_action.bind(3,id)))
		else:
			var spacer := Control.new()
			spacer.custom_minimum_size.x=44
			row.add_child(spacer)
		for control in row.get_children():
			if control is Button:
				control.custom_minimum_size=Vector2(44,42)
				control.add_theme_font_size_override("font_size",21)

func move_tab(source: String, target: String, after: bool = false) -> bool:
	var order: Array = state["order"]
	if _busy() or source==target or not order.has(source) or not order.has(target):
		return false
	var previous := order.duplicate()
	order.erase(source)
	order.insert(order.find(target)+(1 if after else 0),source)
	if order==previous:
		return false
	_update()
	return true
