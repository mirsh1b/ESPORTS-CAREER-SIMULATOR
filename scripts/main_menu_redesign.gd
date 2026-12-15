extends "res://scripts/main_menu_polish.gd"
## Native Godot implementation of approved launch-menu designs 01–05.
## Presentation only: existing save, settings and world task callbacks remain authoritative.

const MENU_ACCENT := Color("#ff9563")
const MENU_BG := Color("#10151f")
const MENU_CARD := Color("#191e28")
const MENU_EDGE := Color("#354153")
const MENU_MUTED := Color("#aebacc")
const MENU_INK := Color("#eef2f8")
const HOME_BG := Color("#0a111a")
const HOME_PANEL := Color("#152230")
const HOME_LINE := Color("#2d4357")
const HOME_TEXT := Color("#f0f4f8")
const HOME_MUTED := Color("#9dafc0")
const HOME_ACCENT := Color("#ff824d")
const LoadingArt = preload("res://scripts/career_loading_art.gd")
const RestoreView = preload("res://scripts/career_restore_view.gd")
var restore_view: RestoreView
var restore_shell_hidden := false
const LOAD_IDLE := Color("#8c9eb2")
const LOAD_ROWS := ["Файл сохранения","Игровые модули","Сцена карьеры","Восстановление данных","Роли игроков","Мир FACEIT","Активные матчи","Социальные связи","Сезон FACEIT","Контракты","Финансы и почта","Турниры и история","Интерфейс","Главный экран"]
var load_timeline_key := ""
var load_status: Label


func _editorial_box(fill: Color, edge: Color, padding: int = 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_content_margin(side, padding)
	return box

func _build_shell() -> void:
	super._build_shell()
	InterfaceUI.apply_control_skin(theme, MENU_BG, MENU_CARD, MENU_EDGE, MENU_ACCENT, MENU_INK, MENU_MUTED)
	var frame := menu_shell.get_child(0).get_child(0) as VBoxContainer
	frame.add_theme_constant_override("separation", 14)
	var top := brand_top as HBoxContainer
	var mark := top.get_child(0) as Control
	mark.custom_minimum_size = Vector2(90, 45)
	var title := top.get_child(1) as Label
	title.text = "FROM FACEIT TO LEGEND"
	title.add_theme_color_override("font_color", MENU_INK)
	var badge := top.get_child(top.get_child_count()-1) as Label
	badge.text = _local("●  ОФЛАЙН-КАРЬЕРА", "●  OFFLINE CAREER")
	badge.add_theme_color_override("font_color", Color("#85c9a7"))
	brand_sidebar.custom_minimum_size.x = 205
	for key in nav:
		var button: Button = nav[key]
		button.custom_minimum_size.y = 49
	content.add_theme_constant_override("separation", 12)

func _show_view(view: String) -> void:
	super._show_view(view)
	# The approved launch screen is deliberately immersive: secondary
	# navigation chrome is hidden until the player opens another page.
	var home := current_view == "HOME"
	for control in [brand_top, brand_sidebar, brand_footer]:
		if is_instance_valid(control):
			control.visible = not home
	for key in nav:
		var item: Button = nav[key]
		var active: bool = key == current_view or (key == "SLOTS" and current_view == "CREATE")
		item.add_theme_stylebox_override("normal", _editorial_box(Color("#352a29") if active else MENU_CARD, MENU_ACCENT if active else MENU_EDGE, 10))
		item.add_theme_color_override("font_color", MENU_ACCENT if active else MENU_INK)
	if is_instance_valid(menu_shell):
		menu_shell.scroll_vertical = 0
		menu_shell.scroll_horizontal = 0
	queue_redraw()

func _home_box(fill: Color, edge: Color, radius: int = 12, padding: int = 12, border_width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	return box

func _home_label(value: String, pixels: int, tint: Color, bold: bool = false, wrap: bool = false, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", InterfaceUI.compact_font(pixels))
	item.add_theme_color_override("font_color", tint)
	if bold:
		var face := FontVariation.new()
		face.base_font = ThemeDB.fallback_font
		face.variation_embolden = 0.8
		item.add_theme_font_override("font", face)
	if wrap:
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.horizontal_alignment = alignment
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

func _home_gap(parent: Control, height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)

func _home_spacer(parent: Control, stretch_ratio: float = 1.0) -> void:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.size_flags_stretch_ratio = stretch_ratio
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)

func _home_badge(parent: Control) -> void:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(160, 50)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.add_theme_stylebox_override("panel", _home_box(HOME_ACCENT, HOME_ACCENT, 10, 0, 0))
	var caption := _home_label("FTL", 22, HOME_BG, true, false, HORIZONTAL_ALIGNMENT_CENTER)
	caption.custom_minimum_size.y = 50
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(caption)
	parent.add_child(badge)

func _home_button(value: String, action: Callable, primary: bool, height: float = 54.0, width: float = 370.0) -> Button:
	var item := Button.new()
	item.text = value
	item.tooltip_text = value
	item.custom_minimum_size = Vector2(width, height)
	item.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	item.alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.clip_text = true
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_font_size_override("font_size", InterfaceUI.compact_font(16))
	var normal_fill := HOME_ACCENT if primary else Color("#1b2b3b")
	var normal_edge := HOME_ACCENT if primary else HOME_LINE
	item.add_theme_stylebox_override("normal", _home_box(normal_fill, normal_edge, 10, 12))
	item.add_theme_stylebox_override("hover", _home_box(Color("#ff9a6d") if primary else Color("#26394a"), HOME_ACCENT, 10, 12))
	item.add_theme_stylebox_override("pressed", _home_box(Color("#e36f3e") if primary else Color("#203143"), HOME_ACCENT, 10, 12))
	item.add_theme_stylebox_override("disabled", _home_box(Color("#26313d"), Color("#354556"), 10, 12))
	item.add_theme_stylebox_override("focus", _home_box(Color.TRANSPARENT, HOME_ACCENT, 10, 12, 2))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		item.add_theme_color_override(state, HOME_BG if primary else HOME_TEXT)
	item.add_theme_color_override("font_disabled_color", Color("#7d8b99"))
	var face := FontVariation.new()
	face.base_font = ThemeDB.fallback_font
	face.variation_embolden = 0.55
	item.add_theme_font_override("font", face)
	item.pressed.connect(action)
	return item

func _home_surface_custom(parent: Control, min_height: float, fill: Color, edge: Color, radius: int, padding: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, min_height)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", _home_box(fill, edge, radius, padding))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	panel.add_child(column)
	return column

func _home_progress_track(parent: Control) -> void:
	var track := Control.new()
	track.custom_minimum_size = Vector2(0, 42)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(track)
	var line := ColorRect.new()
	line.color = Color("#40576b")
	line.anchor_left = 0.03
	line.anchor_right = 0.97
	line.anchor_top = 0.5
	line.anchor_bottom = 0.5
	line.offset_top = -1.0
	line.offset_bottom = 1.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(line)
	var nodes := HBoxContainer.new()
	nodes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nodes.add_theme_constant_override("separation", 0)
	track.add_child(nodes)
	for index in range(5):
		var holder := CenterContainer.new()
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nodes.add_child(holder)
		var node := PanelContainer.new()
		node.custom_minimum_size = Vector2(18, 18)
		var fill := HOME_ACCENT if index == 0 else HOME_PANEL
		node.add_theme_stylebox_override("panel", _home_box(fill, HOME_ACCENT, 9, 0, 2))
		holder.add_child(node)

func _button(value: String, action: Callable, primary: bool = false) -> Button:
	var item := super._button(value, action, primary)
	item.custom_minimum_size.y = 44
	item.add_theme_stylebox_override("normal", _editorial_box(MENU_ACCENT if primary else MENU_CARD, MENU_ACCENT if primary else MENU_EDGE, 10))
	item.add_theme_stylebox_override("hover", _editorial_box(Color("#ffb18b") if primary else Color("#283344"), MENU_ACCENT, 10))
	item.add_theme_stylebox_override("pressed", _editorial_box(Color("#e77b4c") if primary else Color("#352a29"), MENU_ACCENT, 10))
	item.add_theme_stylebox_override("focus", _editorial_box(Color.TRANSPARENT, MENU_ACCENT, 0))
	item.add_theme_stylebox_override("disabled", _editorial_box(Color("#242a34"), MENU_EDGE, 10))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		item.add_theme_color_override(state, MENU_BG if primary else MENU_INK)
	item.add_theme_color_override("font_disabled_color", MENU_MUTED)
	return item

func _panel(parent: Control, min_height: float = 0) -> VBoxContainer:
	var column := super._panel(parent, min_height)
	var panel := column.get_parent().get_parent() as PanelContainer
	panel.add_theme_stylebox_override("panel", _editorial_box(MENU_CARD, MENU_EDGE, 2))
	column.add_theme_constant_override("separation", 9)
	return column

func _page_heading(kicker: String, title: String, description: String) -> void:
	content.add_child(_label(kicker, 14, MENU_ACCENT))
	content.add_child(_label(title, 36, MENU_INK, true))
	content.add_child(_label(description, 17, MENU_MUTED, true))

func _section(parent: Control, title: String, detail: String) -> void:
	parent.add_child(_label(title, 21, MENU_INK, true))
	parent.add_child(_label(detail, 14, MENU_MUTED, true))

func _flow(parent: Control) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 14)
	parent.add_child(flow)
	return flow

func _column(parent: Control, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	parent.add_child(column)
	return column

func _gap(parent: Control, height: float = 8) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)

func _build_about() -> void:
	_page_heading("04 / FROM FACEIT TO LEGEND",_local("От новичка до легенды","From rookie to legend"),_local("Одиночный симулятор карьеры киберспортсмена.","A single-player esports career simulator."))
	var path := _panel(content)
	path.add_child(_label(_local("КАРЬЕРНЫЙ ПУТЬ","CAREER PATH"),14,MENU_ACCENT))
	var stages := _flow(path)
	for stage in ["FACEIT","T3","T2","T1"]:
		var tile := _panel(stages)
		(tile.get_parent().get_parent() as PanelContainer).custom_minimum_size.x=125
		var stage_title := _label(stage,34,MENU_INK)
		stage_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(stage_title)
	path.add_child(_label(_local("Развивай навыки, поднимай рейтинг и находи команду.","Build skills, climb the ladder and find a team."),18,MENU_MUTED,true))
	var sections := _flow(content)
	var offline := _column(sections,310)
	var privacy := _panel(offline)
	_section(privacy,_local("Локальная игра","Offline game"),_local("Все соперники симулируются. Реальный аккаунт FACEIT и интернет не нужны.","Opponents are simulated. No live FACEIT account or internet required."))
	privacy.add_child(_label(_local("Сохранения остаются на твоём ПК.","Saves stay on your PC."),17,MENU_INK,true))
	var build_column := _column(sections,310)
	var version := _panel(build_column)
	_section(version,_local("Версия игры","Game version"),BuildInfo.ID)

func _build_home() -> void:
	# Full-screen launch page matching the approved 1600x900 concept.
	# All buttons reuse the existing save, settings and navigation handlers.
	var page_margin := MarginContainer.new()
	page_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		page_margin.add_theme_constant_override("margin_" + side, 45)
	page_margin.add_theme_constant_override("margin_top", 28)
	page_margin.add_theme_constant_override("margin_bottom", 20)
	content.add_child(page_margin)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 0)
	page_margin.add_child(root)

	var viewport_width := get_viewport_rect().size.x
	var split: BoxContainer
	if viewport_width < 1120.0:
		var vertical := VBoxContainer.new()
		vertical.add_theme_constant_override("separation", 28)
		split = vertical
	else:
		var horizontal := HBoxContainer.new()
		horizontal.add_theme_constant_override("separation", int(clampf(viewport_width * 0.04, 32.0, 64.0)))
		split = horizontal
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(split)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 480
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0
	left.add_theme_constant_override("separation", 0)
	split.add_child(left)

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 500
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.add_theme_constant_override("separation", 0)
	split.add_child(right)

	_home_badge(left)
	_home_gap(left, 55)
	left.add_child(_home_label("FROM FACEIT", 20, HOME_MUTED, true))
	left.add_child(_home_label("TO LEGEND", 62, HOME_TEXT, true))
	_home_gap(left, 12)
	var intro := _home_label("Начни с нуля. Построй карьеру. Пройди путь от неизвестного игрока до профессиональной сцены.", 20, HOME_MUTED, false, true)
	intro.custom_minimum_size.x = 420
	left.add_child(intro)
	_home_gap(left, 48)

	var latest := 0
	var vacant := 0
	if not menu_boot_pending:
		latest = SaveManager.browser_latest_slot()
		for slot in range(1, SaveManager.SLOT_COUNT + 1):
			var info: Dictionary = SaveManager.browser_slot_info(slot)
			if not bool(info.get("occupied", false)) and not bool(info.get("damaged", false)) and vacant == 0:
				vacant = slot

	var continue_action: Callable = _show_view.bind("SLOTS")
	var continue_enabled := latest > 0
	if continue_enabled:
		continue_action = _open_slot.bind(latest)
	var continue_button := _home_button("ПРОДОЛЖИТЬ КАРЬЕРУ   →", continue_action, true, 60)
	continue_button.name = "PrimaryCareerAction"
	continue_button.disabled = menu_boot_pending or not continue_enabled
	if not continue_enabled and not menu_boot_pending:
		continue_button.tooltip_text = "Нет сохранённой карьеры. Создай новую или открой слоты."
	left.add_child(continue_button)

	_home_gap(left, 12)
	var new_action: Callable = _show_view.bind("SLOTS")
	if vacant > 0:
		new_action = _start_create.bind(vacant)
	var new_button := _home_button("НОВАЯ КАРЬЕРА", new_action, false, 54)
	new_button.name = "HomeNewCareer"
	# With no vacant slot, the action already points to the save browser.
	# Do not leave an unexplained dead button on the home screen.
	new_button.disabled = menu_boot_pending
	if not menu_boot_pending and vacant == 0:
		new_button.tooltip_text = "Свободных слотов нет. Открой список карьер; существующие сохранения не будут перезаписаны."
	left.add_child(new_button)

	_home_gap(left, 12)
	var slots_button := _home_button("СЛОТЫ СОХРАНЕНИЙ", _show_view.bind("SLOTS"), false, 54)
	slots_button.name = "HomeSaveSlots"
	slots_button.disabled = menu_boot_pending
	left.add_child(slots_button)

	_home_gap(left, 12)
	var settings_button := _home_button("НАСТРОЙКИ", _show_view.bind("SETTINGS"), false, 54)
	settings_button.name = "HomeSettings"
	settings_button.disabled = menu_boot_pending
	left.add_child(settings_button)

	_home_gap(left, 12)
	var about_button := _home_button("ОБ ИГРЕ", _show_view.bind("ABOUT"), false, 54)
	about_button.name = "HomeAbout"
	about_button.disabled = menu_boot_pending
	left.add_child(about_button)

	_home_gap(left, 12)
	var exit_button := _home_button("ВЫЙТИ ИЗ ИГРЫ", _quit_prompt, false, 54)
	exit_button.name = "HomeExitGame"
	left.add_child(exit_button)

	var footer := _home_label("FROM FACEIT TO LEGEND  ·  ЛОКАЛЬНАЯ КАРЬЕРА", 12, Color("#71869a"), true)
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(footer)

	_home_spacer(right, 0.85)
	var hero := _home_surface_custom(right, 560, HOME_PANEL, HOME_LINE, 18, 38)
	var hero_panel := hero.get_parent() as PanelContainer
	hero_panel.custom_minimum_size.x = 500
	hero.add_child(_home_label("ТВОЯ КАРЬЕРА", 13, HOME_ACCENT, true))
	_home_gap(hero, 18)
	hero.add_child(_home_label("ОТ 650 ELO", 40, HOME_TEXT, true))
	hero.add_child(_home_label("ДО ПРО-СЦЕНЫ", 27, HOME_ACCENT, true))
	_home_gap(hero, 58)

	_home_progress_track(hero)
	var stage_row := HBoxContainer.new()
	stage_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_row.add_theme_constant_override("separation", 0)
	hero.add_child(stage_row)
	for stage in ["НОВИЧОК", "FACEIT", "T3", "T2", "T1"]:
		var stage_label := _home_label(stage, 12, HOME_MUTED, true, false, HORIZONTAL_ALIGNMENT_CENTER)
		stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_row.add_child(stage_label)

	_home_gap(hero, 48)
	hero.add_child(_home_label("МИР ЖИВЁТ ДАЖЕ БЕЗ ТЕБЯ", 16, HOME_TEXT, true))
	_home_gap(hero, 12)
	var world_copy := _home_label("Симулируемые игроки тренируются, играют матчи, меняют команды и строят собственные карьеры.", 16, HOME_MUTED, false, true)
	world_copy.custom_minimum_size.y = 54
	hero.add_child(world_copy)
	_home_spacer(hero)

	var offline := PanelContainer.new()
	offline.custom_minimum_size = Vector2(190, 34)
	offline.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	offline.add_theme_stylebox_override("panel", _home_box(Color("#203b47"), Color("#203b47"), 17, 0, 0))
	var offline_label := _home_label("ОФЛАЙН-СИМУЛЯЦИЯ", 13, Color("#65c58f"), true, false, HORIZONTAL_ALIGNMENT_CENTER)
	offline_label.custom_minimum_size.y = 34
	offline_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	offline.add_child(offline_label)
	hero.add_child(offline)
	_home_spacer(right, 1.15)

func _build_slots() -> void:
	_page_heading(_local("02 / СОХРАНЕНИЯ", "02 / SAVES"), _local("Выбери свою карьеру", "Choose your career"), _local("Каждый слот — отдельный игрок, свой рейтинг и история матчей.", "Each slot has its own player, rating and match history."))
	var latest := SaveManager.browser_latest_slot()
	var used := 0
	var unavailable := 0
	var cards := _flow(content)
	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		var info := SaveManager.browser_slot_info(slot)
		var occupied := bool(info.get("occupied", false))
		var damaged := bool(info.get("damaged", false))
		var unverified := bool(info.get("unverified",false))
		if occupied:
			used += 1
		if occupied or damaged:
			unavailable += 1
		var card := _panel(cards)
		var surface := card.get_parent().get_parent() as PanelContainer
		surface.custom_minimum_size = Vector2(280, 350)
		surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(_label(_local("СЛОТ %02d", "SLOT %02d") % slot, 15, MENU_ACCENT))
		card.add_child(_label(_local("ПОВРЕЖДЁН", "DAMAGED") if damaged else (_local("ПОСЛЕДНЯЯ КАРЬЕРА", "LAST PLAYED") if occupied and latest == slot else (_local("ЗАНЯТ", "OCCUPIED") if occupied else _local("СВОБОДЕН", "AVAILABLE"))), 13, RED if damaged else MENU_MUTED, true))
		if unverified:
			if bool(info.get("preview_identity",false)):
				card.add_child(_label(str(info["name"]),25,MENU_INK,true))
				card.add_child(_label("%d ELO"%int(info["elo"]),19,MENU_ACCENT,true))
				card.add_child(_label("Читаем портрет, день и число матчей…",16,MENU_MUTED,true))
			else:
				card.add_child(_label("ЧТЕНИЕ КАРЬЕРЫ…",23,MENU_INK,true))
				card.add_child(_label("Читаем данные игрока. Сохранение и резервные копии не изменяются. Можно выбрать загрузку.",16,MENU_MUTED,true))
		elif occupied and not damaged:
			var portrait := _button("", _pick_slot_portrait.bind(slot, int(info.get("player_portrait", 0))))
			portrait.name = "MenuSlotPortrait%d" % slot
			portrait.icon = Portraits.texture(int(info.get("player_portrait", 0)))
			portrait.expand_icon = true
			portrait.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			portrait.custom_minimum_size = Vector2(0, 112)
			portrait.add_theme_constant_override("icon_max_width", 104)
			portrait.tooltip_text = _local("Изменить портрет", "Change portrait")
			card.add_child(portrait)
			card.add_child(_label(str(info["name"]), 25, MENU_INK, true))
			card.add_child(_label(_t("%d ELO  /  DAY %d  /  %d MATCHES") % [info["elo"], info["day"], info["matches"]], 16, MENU_MUTED, true))
		else:
			var glyph := _label("!" if damaged else "+", 72, RED if damaged else Color("#596779"))
			glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			glyph.custom_minimum_size.y = 112
			card.add_child(glyph)
			card.add_child(_label("SAVE UNREADABLE" if damaged else "EMPTY SLOT", 23, MENU_INK, true))
			card.add_child(_label("No valid backup found." if damaged else "Start a new career at 650 Elo.", 16, MENU_MUTED, true))
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(spacer)
		if occupied:
			if not damaged:
				var resume := _button("ЗАГРУЗИТЬ  →", _open_slot.bind(slot), true)
				resume.name = "MenuLoadSlot" + str(slot)
				card.add_child(resume)
			var erase := _button("DELETE", _delete_prompt.bind(slot))
			erase.name = "MenuDeleteSlot" + str(slot)
			card.add_child(erase)
		else:
			var create := _button("CREATE   +", _start_create.bind(slot), true)
			create.name = "MenuCreateSlot" + str(slot)
			card.add_child(create)
	var local := _panel(content)
	local.add_child(_label(_local("Локальные сохранения · %d / %d занято", "Local saves · %d / %d used") % [used, SaveManager.SLOT_COUNT], 19, MENU_INK, true))
	if unavailable == SaveManager.SLOT_COUNT:
		local.add_child(_label(_local("Свободных слотов нет. Новую карьеру можно начать только в свободном слоте. Существующие файлы и резервные копии не будут автоматически удалены или перезаписаны.", "No free slots. A new career requires a vacant slot. Existing saves and backups will not be automatically removed or overwritten."), 16, MENU_ACCENT, true))
	local.add_child(_label(_local("Интернет и реальный аккаунт FACEIT не нужны.", "No internet or real FACEIT account required."), 15, MENU_MUTED, true))

func _build_settings() -> void:
	super._build_settings()
	# Keep all original control instances, values, callbacks and music widget.
	var columns := content.get_child(3) as HBoxContainer
	if columns != null:
		columns.add_theme_constant_override("separation", 16)
		for child in columns.get_children():
			var column := child as VBoxContainer
			if column != null:
				column.add_theme_constant_override("separation", 14)
	for option in [display_options, resolution_options, fps_options]:
		option.add_theme_stylebox_override("normal", _editorial_box(MENU_BG, MENU_EDGE, 8))
		option.add_theme_stylebox_override("hover", _editorial_box(MENU_CARD, MENU_ACCENT, 8))
		option.add_theme_stylebox_override("focus", _editorial_box(Color.TRANSPARENT, MENU_ACCENT, 0))
	volume_slider.add_theme_stylebox_override("slider", _editorial_box(MENU_EDGE, MENU_EDGE, 5))
	volume_slider.add_theme_stylebox_override("grabber_area", _editorial_box(MENU_ACCENT, MENU_ACCENT, 5))
	volume_slider.add_theme_stylebox_override("grabber_area_highlight", _editorial_box(MENU_ACCENT.lightened(0.15), MENU_ACCENT, 5))

func _build_create() -> void:
	super._build_create()
	# Reparent the existing form controls, not their data or their callbacks.
	var old_surface := content.get_child(3) as PanelContainer
	if old_surface == null:
		return
	var form := old_surface.get_child(0).get_child(0) as VBoxContainer
	if form == null:
		return
	var nodes := form.get_children()
	# Nickname title, detail, input, hint; birth and world pickers; role label,
	# picker, description; portrait label, gallery; action row.
	if nodes.size() != 12 or nodes[4]!=creation_birth_picker:
		return
	var split := _flow(content)
	content.move_child(split, 3)
	var left := _column(split, 360)
	var right := _column(split, 510)
	var identity := _panel(left)
	for index in [0, 1, 2, 3, 4, 6, 7, 8]:
		nodes[index].reparent(identity)
	name_input.custom_minimum_size.y = 44
	creation_birth_picker.set_accent(MENU_ACCENT)
	nodes[5].reparent(left)
	var gallery := _panel(right)
	nodes[9].reparent(gallery)
	(nodes[6] as Label).add_theme_color_override("font_color", MENU_ACCENT)
	(nodes[9] as Label).add_theme_color_override("font_color", MENU_ACCENT)
	nodes[10].reparent(gallery)
	var preview := gallery.find_child("PlayerPortraitPreview", true, false) as TextureRect
	if preview != null:
		preview.custom_minimum_size = Vector2(144, 144)
		var preview_panel := preview.get_parent().get_parent() as PanelContainer
		preview_panel.custom_minimum_size.x = 164
		var caption := preview.get_parent().get_child(0) as Label
		caption.add_theme_color_override("font_color", MENU_ACCENT)
	var scroll := gallery.find_child("PlayerPortraitScroll", true, false) as ScrollContainer
	if scroll != null:
		scroll.custom_minimum_size.y = 350
	var portrait_grid := gallery.find_child("PlayerPortraitGrid", true, false) as GridContainer
	if portrait_grid != null:
		for tile in portrait_grid.get_children():
			if tile is Button:
				Portraits.style_button(tile, MENU_ACCENT)
	for series in range(3):
		var tab := gallery.find_child("PlayerPortraitSeries%d" % series, true, false) as Button
		if tab != null:
			Portraits.style_button(tab, MENU_ACCENT)
	var journey_surface := content.get_child(content.get_child_count()-1) as PanelContainer
	var actions := _panel(content)
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 12)
	actions.add_child(action_row)
	var path := _column(action_row, 0)
	path.add_child(_label(_local("ТВОЙ ПУТЬ", "YOUR JOURNEY"), 13, MENU_ACCENT))
	path.add_child(_label("650 ELO  →  FACEIT  →  PRO", 19, MENU_INK, true))
	nodes[11].reparent(action_row)
	content.remove_child(old_surface)
	old_surface.queue_free()
	if journey_surface != null:
		content.remove_child(journey_surface)
		journey_surface.queue_free()
	# Footer stays in document flow; narrow windows retain the outer scrollbar.

func _build_world_history_picker(parent: Control, ru: bool) -> void:
	var panel := _panel(parent)
	panel.add_theme_constant_override("separation", 6)
	panel.add_child(_label(_local("02 / ИСТОРИЯ МИРА", "02 / WORLD HISTORY"), 15, MENU_ACCENT))
	panel.add_child(_label(_local("Сколько дней проживёт мир до твоего появления?", "How many days will the world live before your arrival?"), 17, MENU_INK, true))
	var group := ButtonGroup.new()
	var options := GridContainer.new()
	options.columns = 3
	options.name = "MenuWorldDays"
	options.add_theme_constant_override("h_separation", 6)
	options.add_theme_constant_override("v_separation", 6)
	panel.add_child(options)
	var day_label := _label("", 17, MENU_INK, true)
	day_label.name = "MenuWorldStartDay"
	var detail := _label("", 13, MENU_MUTED, true)
	var timeline := ProgressBar.new()
	timeline.max_value = 360
	timeline.show_percentage = false
	timeline.custom_minimum_size.y = 7
	timeline.add_theme_stylebox_override("background", _editorial_box(MENU_BG, MENU_EDGE, 0))
	timeline.add_theme_stylebox_override("fill", _editorial_box(MENU_ACCENT, MENU_ACCENT, 0))
	var refresh := func():
		day_label.text = _local("Начало карьеры: день %d", "Career begins: day %d") % Dates.career_start_day(creation_world_days)
		timeline.value = creation_world_days
		detail.text = _local("NPC проживут %d дн. · Стартовый рейтинг 650 ELO", "NPCs will live %d days · Starting rating 650 ELO") % creation_world_days
	var names_ru := ["Мин. история", "Быстрый старт", "Стандарт", "Месяц", "Сезон", "Полный год"]
	var names_en := ["Minimal history", "Quick start", "Standard", "Month", "Season", "Full year"]
	for i in range(WorldTask.DAY_OPTIONS.size()):
		var days: int = WorldTask.DAY_OPTIONS[i]
		var item := Button.new()
		item.name = "WorldDays%d" % days
		item.text = (_local("1 день", "1 day") if days == 1 else (_local("%d дней", "%d days") % days)) + "\n" + (names_ru[i] if ru else names_en[i])
		item.tooltip_text = _local("%d дней реальной симуляции", "%d days of real simulation") % days
		item.custom_minimum_size.y = 56
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		item.toggle_mode = true
		item.button_group = group
		item.add_theme_font_size_override("font_size", 14)
		item.add_theme_stylebox_override("normal", _editorial_box(MENU_BG, MENU_EDGE, 6))
		item.add_theme_stylebox_override("hover", _editorial_box(MENU_CARD, MENU_ACCENT, 6))
		var selected := _editorial_box(Color("#352a29"), MENU_ACCENT, 6)
		selected.set_border_width_all(2)
		item.add_theme_stylebox_override("pressed", selected)
		item.add_theme_stylebox_override("hover_pressed", selected)
		item.add_theme_color_override("font_pressed_color", MENU_ACCENT)
		item.add_theme_color_override("font_hover_pressed_color", MENU_ACCENT)
		options.add_child(item)
		item.set_pressed_no_signal(days == creation_world_days)
		item.pressed.connect(func():
			_update_creation_history(days)
			refresh.call())
	panel.add_child(day_label)
	panel.add_child(detail)
	panel.add_child(timeline)
	panel.add_child(_label(_local("90 и 360 дней требуют больше времени и места на диске.", "90 and 360 days require more time and disk space."), 13, MENU_MUTED, true))
	refresh.call()

# The loading view is built from existing controls, so both new worlds and
# restored saves keep their actual progress source and failure handling.
func _show_loading(nickname: String, new_world: bool) -> void:
	restore_view=null
	load_timeline_key=""
	load_status=null
	super._show_loading(nickname,new_world)
	if not is_instance_valid(loading_overlay): return
	if not new_world:
		restore_view=RestoreView.new()
		restore_view.mount(self,LOAD_ROWS)
		# Do not draw the full animated title underneath an opaque overlay.
		restore_shell_hidden=is_instance_valid(menu_shell) and menu_shell.visible
		if restore_shell_hidden: menu_shell.hide()
		load_timeline_key=""
		_update_load_timeline(loading_phase_key)
		return
	(loading_overlay as ColorRect).color=MENU_BG
	var art:=LoadingArt.new()
	loading_overlay.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading_overlay.move_child(art,0)
	var progress_card:=loading_bar.get_parent().get_parent().get_parent() as PanelContainer
	var column:=progress_card.get_parent() as VBoxContainer
	var width:=minf(1080.0,maxf(260.0,size.x-72.0))
	column.custom_minimum_size.x=width
	column.add_theme_constant_override("separation",10)
	var brand:=column.find_child("LoadingBrand",true,false) as Control
	if brand!=null: brand.custom_minimum_size.y=74
	var hero_skin:=_editorial_box(Color("#142433"),Color("#41576a"),3)
	hero_skin.border_width_top=3
	hero_skin.border_color=MENU_ACCENT.darkened(0.30)
	hero_skin.shadow_color=Color(0,0,0,0.30)
	hero_skin.shadow_size=8
	hero_skin.shadow_offset=Vector2(0,4)
	progress_card.add_theme_stylebox_override("panel",hero_skin)
	var body:=loading_bar.get_parent() as VBoxContainer
	body.add_theme_constant_override("separation",12)
	load_status=_label("●  ЗАГРУЗКА",12,MENU_ACCENT)
	body.add_child(load_status)
	body.move_child(load_status,0)
	loading_percent.add_theme_font_size_override("font_size",46 if new_world else 30)
	loading_percent.add_theme_color_override("font_color",MENU_ACCENT)
	loading_stage.add_theme_font_size_override("font_size",24)
	loading_stage.add_theme_color_override("font_color",MENU_INK)
	loading_counts.add_theme_font_size_override("font_size",15)
	loading_counts.add_theme_color_override("font_color",MENU_MUTED)
	loading_bar.custom_minimum_size.y=10
	loading_bar.add_theme_stylebox_override("background",_editorial_box(Color("#0b1420"),Color("#30485d"),0))
	loading_bar.add_theme_stylebox_override("fill",_editorial_box(MENU_ACCENT,MENU_ACCENT,0))
	# Two distinct time tiles; never interpret elapsed time as progress.
	var clocks:=_flow(body)
	var clock_pos:=loading_elapsed.get_index()
	body.move_child(clocks,clock_pos)
	var total_tile:=_panel(clocks)
	total_tile.add_child(_label("ОБЩЕЕ ВРЕМЯ",11,LOAD_IDLE))
	loading_elapsed.reparent(total_tile)
	loading_elapsed.add_theme_font_size_override("font_size",22)
	loading_elapsed.add_theme_color_override("font_color",MENU_INK)
	var phase_tile:=_panel(clocks)
	phase_tile.add_child(_label("ТЕКУЩАЯ ОПЕРАЦИЯ",11,LOAD_IDLE))
	loading_phase_elapsed=_label("",20,MENU_INK,true)
	phase_tile.add_child(loading_phase_elapsed)
	(phase_tile.get_parent().get_parent() as Control).visible=not new_world
	if new_world and not loading_steps.is_empty():
		var steps_card:=loading_steps[0].get_parent().get_parent().get_parent() as PanelContainer
		var index:=progress_card.get_index()
		var columns:=_flow(column)
		column.move_child(columns,index)
		progress_card.custom_minimum_size.x=minf(480.0,width)
		steps_card.custom_minimum_size.x=minf(300.0,width)
		progress_card.reparent(columns)
		steps_card.reparent(columns)
		var steps_body:=loading_steps[0].get_parent() as VBoxContainer
		var heading:=_label("ЭТАПЫ СОЗДАНИЯ",15,MENU_ACCENT)
		steps_body.add_child(heading)
		steps_body.move_child(heading,0)
		for step in loading_steps: step.set_meta("original_caption",step.text)
	load_timeline_key=""
	_update_load_timeline(loading_phase_key)
	_update_stage_badges(str(loading_last.get("stage","population")))

func _hide_loading() -> void:
	if restore_shell_hidden and is_instance_valid(menu_shell): menu_shell.show()
	restore_shell_hidden=false
	super._hide_loading()

func _loading_phase(key: String,title: String,detail: String,caption: String="В процессе") -> void:
	var changed:=key!=loading_phase_key
	super._loading_phase(key,title,detail,caption)
	if changed and not loading_route_active:
		if is_instance_valid(loading_percent): loading_percent.add_theme_font_size_override("font_size",30)
		if is_instance_valid(loading_phase_elapsed):
			(loading_phase_elapsed.get_parent().get_parent().get_parent() as Control).show()
	_update_load_timeline(key)

func _update_loading(data: Dictionary) -> void:
	super._update_loading(data)
	var stage:=str(loading_last.get("stage","population"))
	if stage=="ready":
		_update_load_timeline("ready")
		if not loading_route_active and is_instance_valid(loading_percent): loading_percent.add_theme_font_size_override("font_size",46)
	_update_stage_badges(stage)

func _update_load_timeline(key: String) -> void:
	if key==load_timeline_key: return
	load_timeline_key=key
	if is_instance_valid(restore_view):
		restore_view.set_stage(LOAD_ROWS.size() if key=="ready" else loading_route_step)
	elif is_instance_valid(load_status):
		load_status.text="✓  КАРЬЕРА ГОТОВА" if key=="ready" else "●  ВЫПОЛНЯЕТСЯ"
		load_status.add_theme_color_override("font_color",Color("#85dfb7") if key=="ready" else MENU_ACCENT)

func _update_stage_badges(stage: String) -> void:
	# These labels mirror the engine's existing phase notifications; no fabricated ETA.
	var phase := 0
	match stage:
		"aim_history", "live_history", "live_minutes", "main_matches": phase = 1
		"aliases", "archive": phase = 2
		"validate", "save": phase = 3
		"enter": phase = 4
		"ready": phase = 5
		"failed": phase = -1
	for i in range(loading_steps.size()):
		var step := loading_steps[i]
		if not is_instance_valid(step) or not step.has_meta("original_caption"):
			continue
		var prefix := "✓  " if phase > i else ("●  " if phase == i else "○  ")
		step.text = prefix + str(step.get_meta("original_caption"))
		step.add_theme_color_override("font_color", Color("#85c9a7") if phase > i else (MENU_ACCENT if phase == i else MENU_MUTED))

func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	if current_view == "HOME":
		draw_rect(Rect2(Vector2.ZERO, size), HOME_BG)
		var arena := PackedVector2Array([
			Vector2(size.x * 0.43, 0.0),
			Vector2(size.x, 0.0),
			Vector2(size.x, size.y * 0.68),
			Vector2(size.x * 0.57, size.y * 0.68)
		])
		draw_colored_polygon(arena, Color("#101e2b"))
		for i in range(12):
			var x := size.x * 0.47 + float(i) * 78.0
			draw_line(Vector2(x, 0.0), Vector2(x - size.y * 0.40, size.y * 0.68), Color("#182938"), 2.0, true)
		var focus := Vector2(size.x * 0.80, size.y * 0.39)
		draw_arc(focus, size.y * 0.30, 0.0, TAU, 96, Color("#2a465a"), 2.0, true)
		draw_arc(focus, size.y * 0.21, 0.0, TAU, 96, Color("#294052"), 2.0, true)
		draw_line(Vector2(size.x * 0.575, size.y * 0.68), Vector2(size.x, size.y * 0.68), HOME_ACCENT, 3.0, true)
		return
	draw_rect(Rect2(Vector2.ZERO, size), MENU_BG)
	var focus := Vector2(size.x * 0.78, size.y * 0.24)
	var radius := maxf(size.x, size.y) * 0.48
	for i in range(12, 0, -1):
		draw_circle(focus, radius * float(i) / 12.0, Color(0.13, 0.20, 0.32, 0.022))
	draw_line(Vector2.ZERO, Vector2(size.x, 0.0), MENU_EDGE, 2.0)
