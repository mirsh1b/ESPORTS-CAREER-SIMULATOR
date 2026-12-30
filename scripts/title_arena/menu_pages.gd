extends RefCounted
## Layout and controls for the career menu. Navigation and disk operations
## belong to the scene and are invoked only through its callbacks.

const GameBrand = preload("res://scripts/game_brand.gd")
const MENU_ACCENT := Color("#56f5c5")
const MENU_BG := Color("#090e19")
const MENU_CARD := Color("#111b2b")
const MENU_EDGE := Color("#2c405c")
const MENU_MUTED := Color("#aebacc")
const MENU_INK := Color("#eef2f8")
const BRAND_WHITE := Color("#f5f2f1")
const FAINT := Color("#aeb6c4")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const CreationBirth = preload("res://scripts/career_creation_birth.gd")
const Dates = preload("res://scripts/career_dates.gd")
const BuildInfo = preload("res://scripts/build_info.gd")
const TEXT := Color("#edf3fa")
const MUTED := Color("#aabbd3")
const RED := Color("#ff7781")

const Arena = preload("res://scripts/title_arena/arena.gd")
const Fonts = preload("res://scripts/title_arena/surface.gd")
var backdrop: Arena
var menu: Control


func _init(scene: Control) -> void:
	menu = scene


func _t(value: String) -> String:
	return InterfaceUI.translate(value, menu.ui_language)


func make_style(fill: Color, outline: Color, radius: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = InterfaceUI.surface_tint(fill)
	s.border_color = InterfaceUI.surface_tint(outline)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


func make_label(value: String, font_size: int, color: Color = TEXT, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = _t(value)
	label.add_theme_font_override("font",Fonts.BOLD if font_size>=20 or color==MENU_ACCENT else Fonts.REG)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap or label.text.length() > 36:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func editorial_box(fill: Color, edge: Color, padding: int = 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_content_margin(side, padding)
	return box


func _button(value: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = _t(value)
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	button.clip_text = false
	button.custom_minimum_size.x = 84
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font",Fonts.BOLD)
	button.add_theme_font_size_override("font_size", 18)
	button.tooltip_text = button.text
	button.pressed.connect(action)
	# SurfaceDetails derives hover_pressed from the pressed style.
	button.add_theme_stylebox_override("pressed", _skin_box(Color("#164c48"), MENU_ACCENT))
	InterfaceUI.SurfaceDetails.action(button, MENU_ACCENT)
	button.custom_minimum_size.y = 56
	button.add_theme_stylebox_override("normal", editorial_box(MENU_ACCENT if primary else MENU_CARD, MENU_ACCENT if primary else MENU_EDGE, 10))
	button.add_theme_stylebox_override("hover", editorial_box(Color("#97ffdf") if primary else Color("#283344"), MENU_ACCENT, 10))
	button.add_theme_stylebox_override("pressed", editorial_box(Color("#3bc9a7") if primary else Color("#143839"), MENU_ACCENT, 10))
	button.add_theme_stylebox_override("focus", editorial_box(Color.TRANSPARENT, MENU_ACCENT, 0))
	button.add_theme_stylebox_override("disabled", editorial_box(Color("#242a34"), MENU_EDGE, 10))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, MENU_BG if primary else MENU_INK)
	button.add_theme_color_override("font_disabled_color", MENU_MUTED)
	return button


func make_panel(parent: Control, min_height: float = 0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.y = InterfaceUI.compact_card_height(min_height)
	panel.add_theme_stylebox_override("panel", editorial_box(Color("#101a29ee"), MENU_EDGE, 10))
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 13)
	margin.add_child(column)
	return column


func _skin_box(fill: Color, outline: Color, width: int = 1) -> StyleBoxFlat:
	var s := make_style(fill, outline, 7)
	s.set_border_width_all(width)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s

func _apply_menu_theme() -> void:
	var skin := Theme.new()
	skin.default_font_size = 16
	for kind in ["Button", "OptionButton", "CheckButton", "LineEdit", "PopupMenu"]:
		skin.set_color("font_color",kind,BRAND_WHITE)
		skin.set_color("font_hover_color",kind,BRAND_WHITE)
		skin.set_color("font_pressed_color",kind,BRAND_WHITE)
		skin.set_color("font_disabled_color",kind,FAINT.darkened(0.3))
		skin.set_stylebox("normal",kind,_skin_box(Color("#0b1220"),MENU_EDGE))
		skin.set_stylebox("hover",kind,_skin_box(Color("#192b41"),MENU_ACCENT))
		skin.set_stylebox("pressed",kind,_skin_box(Color("#163e3e"),MENU_ACCENT))
		skin.set_stylebox("disabled",kind,_skin_box(Color("#0c1524"),Color("#2a3b54")))
		skin.set_stylebox("focus",kind,_skin_box(Color.TRANSPARENT,MENU_ACCENT,2))
	skin.set_stylebox("panel","PopupMenu",_skin_box(Color("#111b2b"),MENU_EDGE))
	skin.set_stylebox("panel","AcceptDialog",_skin_box(MENU_CARD,MENU_ACCENT))
	skin.set_stylebox("embedded_border","Window",_skin_box(MENU_CARD,MENU_EDGE,2))
	skin.set_stylebox("embedded_unfocused_border","Window",_skin_box(MENU_CARD,MENU_EDGE))
	skin.set_stylebox("slider","HSlider",_skin_box(Color("#2c405c"),Color("#2c405c")))
	skin.set_stylebox("grabber_area","HSlider",_skin_box(Color("#13675b"),MENU_ACCENT))
	skin.set_stylebox("grabber_area_highlight","HSlider",_skin_box(MENU_ACCENT,MENU_ACCENT))
	InterfaceUI.apply_control_skin(skin, MENU_BG, MENU_CARD, MENU_EDGE, MENU_ACCENT, MENU_INK, MENU_MUTED)
	menu.theme = skin


func build_shell() -> void:
	_apply_menu_theme()
	menu.get_window().title = GameBrand.TITLE
	backdrop=Arena.new()
	menu.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.hide()
	var scroll := ScrollContainer.new()
	menu.menu_shell = scroll
	scroll.name = "MainMenuShell"
	menu.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 15)
	scroll.add_child(margin)
	menu.shell_margin = margin
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 14)
	margin.add_child(frame)
	var top := HBoxContainer.new()
	frame.add_child(top)
	menu.brand_top = top
	top.add_child(GameBrand.view(Vector2(90,45),false,"MenuHeaderBrand"))
	top.add_child(make_label(GameBrand.TITLE, 20, MENU_INK))
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(space)
	var links:=HBoxContainer.new()
	links.add_theme_constant_override("separation",12)
	menu.brand_sidebar=links
	top.add_child(links)
	for entry in [["HOME","Главная"],["SLOTS","Сохранения"],["SETTINGS","Настройки"],["ABOUT","Об игре"]]:
		var id: String=entry[0]
		var item:=_button(entry[1],Callable(menu,"_navigate_view").bind(id))
		item.name="MenuNav"+id
		item.alignment=HORIZONTAL_ALIGNMENT_CENTER
		item.custom_minimum_size.x=155
		item.disabled=menu.menu_boot_pending and id!="HOME"
		links.add_child(item)
		menu.nav[id]=item
	var exit:=_button("Выйти из игры",Callable(menu,"_quit_prompt"))
	exit.name="MenuExit"
	exit.alignment=HORIZONTAL_ALIGNMENT_CENTER
	exit.custom_minimum_size.x=174
	links.add_child(exit)
	var body:=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.add_child(body)
	menu.content = VBoxContainer.new()
	menu.content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.content.add_theme_constant_override("separation", 18)
	body.add_child(menu.content)
	var build_label := make_label("ОФЛАЙН-КАРЬЕРА     /     Прогресс сохраняется на этом ПК", 12, MUTED, true)
	build_label.tooltip_text = ProjectSettings.globalize_path("res://")
	menu.brand_footer = build_label
	frame.add_child(build_label)
	print("FTL BUILD: ", BuildInfo.diagnostic(), " | project: ", ProjectSettings.globalize_path("res://"))


func _page_heading(kicker: String, title: String, description: String) -> void:
	var heading:=VBoxContainer.new()
	heading.add_theme_constant_override("separation",6)
	menu.content.add_child(heading)
	heading.add_child(make_label(kicker,17,MENU_ACCENT))
	heading.add_child(make_label(title,52,MENU_INK,true))
	heading.add_child(make_label(description,21,MENU_MUTED,true))

func _section(parent: Control, title: String, detail: String) -> void:
	parent.add_child(make_label(title, 21, MENU_INK, true))
	parent.add_child(make_label(detail, 14, MENU_MUTED, true))

func make_flow(parent: Control) -> HFlowContainer:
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


func build_about() -> void:
	_page_heading("ОБ ИГРЕ","От новичка до легенды","Начни с 650 ELO и пройди путь до профессиональной сцены.")
	var stack:=_column(menu.content,900)
	stack.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	stack.add_theme_constant_override("separation",14)
	for entry in [["FACEIT","Поднимай рейтинг и находи напарников."],["T3","Собери микс и попади на просмотр в клуб."],["T2","Закрепись в составе и играй на турнирах."],["T1","Борись за титулы с сильнейшими командами."]]:
		var bar:=HBoxContainer.new()
		bar.add_theme_constant_override("separation",22)
		make_panel(stack).add_child(bar)
		var stage:=make_label(entry[0],28,MENU_ACCENT)
		stage.custom_minimum_size.x=155
		bar.add_child(stage)
		var note:=make_label(entry[1],20,MENU_INK,true)
		note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		bar.add_child(note)
	var info:=make_panel(stack)
	_section(info,"Одиночная игра","Соперниками управляет игра. Интернет и реальный аккаунт FACEIT не нужны.")
	info.add_child(make_label("Версия игры    "+BuildInfo.ID,16,MENU_MUTED))
	var start:=_button("К сохранениям   →",Callable(menu,"_navigate_view").bind("SLOTS"),true)
	start.name="MenuAboutSlots"
	start.alignment=HORIZONTAL_ALIGNMENT_CENTER
	start.custom_minimum_size=Vector2(320,64)
	start.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	stack.add_child(start)


func build_slots() -> void:
	_page_heading("СОХРАНЕНИЯ", "Выбери свою карьеру", "Каждый слот — отдельный игрок, свой рейтинг и история матчей.")
	var snapshots := SaveManager.browser_slots()
	var latest := SaveManager.browser_latest_slot(snapshots)
	var used := 0
	var unavailable := 0
	var cards := make_flow(menu.content)
	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		var info: Dictionary = snapshots[slot-1]
		var occupied := bool(info.get("occupied", false))
		var damaged := bool(info.get("damaged", false))
		var unverified := bool(info.get("unverified",false))
		if occupied:
			used += 1
		if occupied or damaged:
			unavailable += 1
		var card := make_panel(cards)
		var surface := card.get_parent().get_parent() as PanelContainer
		surface.custom_minimum_size = Vector2(360, 610)
		if occupied and latest==slot and not damaged:
			surface.add_theme_stylebox_override("panel",editorial_box(Color("#112530ed"),MENU_ACCENT,10))
		surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(make_label("СЛОТ %02d" % slot, 19, MENU_ACCENT))
		card.add_child(make_label("ПОВРЕЖДЁН" if damaged else ("ПОСЛЕДНЯЯ КАРЬЕРА" if occupied and latest == slot else ("ЗАНЯТ" if occupied else "СВОБОДЕН")), 13, RED if damaged else MENU_MUTED, true))
		if unverified:
			if bool(info.get("preview_identity",false)):
				card.add_child(make_label(str(info["name"]),25,MENU_INK,true))
				card.add_child(make_label("%d ELO"%int(info["elo"]),19,MENU_ACCENT,true))
				card.add_child(make_label("Читаем портрет, день и число матчей…",16,MENU_MUTED,true))
			else:
				card.add_child(make_label("ЧТЕНИЕ КАРЬЕРЫ…",23,MENU_INK,true))
				card.add_child(make_label("Читаем данные игрока. Можно выбрать загрузку.",16,MENU_MUTED,true))
		elif occupied and not damaged:
			var portrait := _button("", Callable(menu, "_pick_slot_portrait").bind(slot, int(info.get("player_portrait", 0))))
			portrait.name = "MenuSlotPortrait%d" % slot
			portrait.icon = menu.portraits.texture(int(info.get("player_portrait", 0)))
			portrait.expand_icon = true
			portrait.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			portrait.custom_minimum_size = Vector2(0, 228)
			portrait.add_theme_constant_override("icon_max_width", 216)
			portrait.tooltip_text = "Изменить портрет"
			card.add_child(portrait)
			card.add_child(make_label(str(info["name"]), 25, MENU_INK, true))
			card.add_child(make_label(_t("%d ELO  /  DAY %d  /  %d MATCHES") % [info["elo"], info["day"], info["matches"]], 16, MENU_MUTED, true))
		else:
			var glyph := make_label("!" if damaged else "+", 72, RED if damaged else Color("#596779"))
			glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			glyph.custom_minimum_size.y = 228
			glyph.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			card.add_child(glyph)
			card.add_child(make_label("SAVE UNREADABLE" if damaged else "EMPTY SLOT", 23, MENU_INK, true))
			card.add_child(make_label("Не удалось прочитать сохранение." if damaged else "Start a new career at 650 Elo.", 16, MENU_MUTED, true))
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(spacer)
		if occupied:
			if not damaged:
				var resume := _button("ЗАГРУЗИТЬ  →", Callable(menu, "_open_slot").bind(slot), true)
				resume.name = "MenuLoadSlot" + str(slot)
				card.add_child(resume)
			var erase := _button("Удалить сохранение", Callable(menu, "_delete_prompt").bind(slot))
			erase.name = "MenuDeleteSlot" + str(slot)
			erase.add_theme_color_override("font_color",Color("#ffc0c9"))
			card.add_child(erase)
		else:
			var create := _button("CREATE   +", Callable(menu, "_start_create").bind(slot), true)
			create.name = "MenuCreateSlot" + str(slot)
			card.add_child(create)
			var footer_space:=Control.new()
			footer_space.custom_minimum_size.y=56
			card.add_child(footer_space)
		for action in card.get_children():
			if action is Button: action.alignment=HORIZONTAL_ALIGNMENT_CENTER
	var local := make_panel(menu.content)
	local.add_child(make_label("Локальные сохранения · %d / %d занято" % [used, SaveManager.SLOT_COUNT], 19, MENU_INK, true))
	if unavailable == SaveManager.SLOT_COUNT:
		local.add_child(make_label("Свободных слотов нет. Чтобы начать новую карьеру, освободите один из слотов.", 16, MENU_ACCENT, true))
	local.add_child(make_label("Интернет и реальный аккаунт FACEIT не нужны.", 15, MENU_MUTED, true))


func build_create() -> void:
	var role_choice: Script=load("res://scripts/role_choice.gd")
	_page_heading("НОВАЯ КАРЬЕРА","Создай игрока","Слот %02d. Здесь начинается твой путь к профессиональной сцене." % menu.selected_slot)
	var split := make_flow(menu.content)
	var left := _column(split, 360)
	var right := _column(split, 510)
	var form := make_panel(left)
	_section(form,"НИКНЕЙМ ИГРОКА","Имя будет видно в рейтинге, матчах и профиле.")
	menu.name_input = LineEdit.new()
	menu.name_input.placeholder_text = _t("e.g. rook1e")
	menu.name_input.max_length = 20
	menu.name_input.custom_minimum_size.y = 60
	menu.name_input.add_theme_font_size_override("font_size",24)
	form.add_child(menu.name_input)
	var hint := make_label("2–20 символов • Стартовый рейтинг 650 Elo",16,FAINT,true)
	form.add_child(hint)
	var ru: bool = menu.ui_language == "ru"
	_build_world_history_picker(left)
	form.add_child(make_label("ИГРОВАЯ РОЛЬ",15,MENU_ACCENT,true))
	menu.creation_role_picker = role_choice.picker(menu.creation_role,ru)
	menu.creation_role_picker.custom_minimum_size.y = 54
	menu.creation_role_picker.name = "MenuRolePicker"
	form.add_child(menu.creation_role_picker)
	var role_description := make_label(role_choice.description(menu.creation_role,ru),14,FAINT,true)
	role_description.name = "MenuRoleDescription"
	role_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(role_description)
	menu.creation_role_picker.item_selected.connect(func(index: int):
		menu.creation_role = str(role_choice.ROLES[index])
		role_description.text = role_choice.description(menu.creation_role,ru))
	var gallery := make_panel(right)
	gallery.add_child(make_label("ПОРТРЕТ ПЕРСОНАЖА",15,MENU_ACCENT,true))
	menu.portraits.picker(gallery, menu.creation_portrait, ru, func(index: int): menu.creation_portrait = index, 100, MENU_ACCENT)
	_style_portrait_gallery(gallery)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	make_panel(right).add_child(row)
	var back := _button("BACK TO SLOTS",Callable(menu, "_show_view").bind("SLOTS"))
	back.name = "MenuCreateBack"
	back.custom_minimum_size.x = 190
	row.add_child(back)
	var start := _button("START CAREER   →",Callable(menu, "_create_from_input"),true)
	start.name = "MenuCreateConfirm"
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.disabled = true
	row.add_child(start)
	for action in [back, start]:
		action.custom_minimum_size.y = 62
		action.alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu._wire_create_validation(start,hint)
	menu.name_input.call_deferred("grab_focus")


func _style_portrait_gallery(gallery: Control) -> void:
	var preview := gallery.find_child("PlayerPortraitPreview", true, false) as TextureRect
	if preview != null:
		preview.custom_minimum_size = Vector2(144, 144)
		var preview_panel := preview.get_parent().get_parent() as PanelContainer
		preview_panel.custom_minimum_size.x = 164
		var caption := preview.get_parent().get_child(0) as Label
		caption.add_theme_color_override("font_color", MENU_ACCENT)
	var scroll := gallery.find_child("PlayerPortraitScroll", true, false) as ScrollContainer
	if scroll != null:
		scroll.custom_minimum_size.y = 604
	var portrait_grid := gallery.find_child("PlayerPortraitGrid", true, false) as GridContainer
	if portrait_grid != null:
		for tile in portrait_grid.get_children():
			if tile is Button:
				menu.portraits.style_button(tile, MENU_ACCENT)
	for series in range(3):
		var tab := gallery.find_child("PlayerPortraitSeries%d" % series, true, false) as Button
		if tab != null:
			menu.portraits.style_button(tab, MENU_ACCENT)


func _build_world_history_picker(parent: Control) -> void:
	var panel := make_panel(parent)
	panel.add_theme_constant_override("separation", 6)
	panel.add_child(make_label("ИСТОРИЯ МИРА", 15, MENU_ACCENT))
	panel.add_child(make_label("Сколько дней проживёт мир до твоего появления?", 17, MENU_INK, true))
	var group := ButtonGroup.new()
	var options := GridContainer.new()
	options.columns = 3
	options.name = "MenuWorldDays"
	options.add_theme_constant_override("h_separation", 6)
	options.add_theme_constant_override("v_separation", 6)
	panel.add_child(options)
	var day_label := make_label("", 17, MENU_INK, true)
	day_label.name = "MenuWorldStartDay"
	var birth := make_label("", 15, MENU_ACCENT, true)
	birth.name = "MenuBirthStatus"
	var detail := make_label("", 13, MENU_MUTED, true)
	var timeline := ProgressBar.new()
	timeline.max_value = 360
	timeline.show_percentage = false
	timeline.custom_minimum_size.y = 7
	timeline.add_theme_stylebox_override("background", editorial_box(MENU_BG, MENU_EDGE, 0))
	timeline.add_theme_stylebox_override("fill", editorial_box(MENU_ACCENT, MENU_ACCENT, 0))
	var refresh := func():
		var start := Dates.career_start_day(menu.creation_world_days)
		day_label.text = "Начало карьеры: день %d" % start
		birth.text = "%s на старте · Дата рождения %s" % [Dates.years_text(CreationBirth.START_AGE),Dates.date_text(CreationBirth.resolved_day(null,start))]
		timeline.value = menu.creation_world_days
		detail.text = "NPC проживут %d дн. · Стартовый рейтинг 650 ELO" % menu.creation_world_days
	var names_ru := ["Мин. история", "Быстрый старт", "Стандарт", "Месяц", "Сезон", "Полный год"]
	for i in range(Dates.WORLD_HISTORY_DAYS.size()):
		var days: int = Dates.WORLD_HISTORY_DAYS[i]
		var item := Button.new()
		item.name = "WorldDays%d" % days
		item.text = ("1 день" if days == 1 else ("%d дней" % days)) + "\n" + names_ru[i]
		item.tooltip_text = "%d дней реальной симуляции" % days
		item.custom_minimum_size.y = 72
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		item.toggle_mode = true
		item.button_group = group
		item.add_theme_font_size_override("font_size", 17)
		item.add_theme_stylebox_override("normal", editorial_box(MENU_BG, MENU_EDGE, 6))
		item.add_theme_stylebox_override("hover", editorial_box(MENU_CARD, MENU_ACCENT, 6))
		var selected := editorial_box(Color("#143839"), MENU_ACCENT, 6)
		selected.set_border_width_all(2)
		item.add_theme_stylebox_override("pressed", selected)
		item.add_theme_stylebox_override("hover_pressed", selected)
		item.add_theme_color_override("font_pressed_color", MENU_ACCENT)
		item.add_theme_color_override("font_hover_pressed_color", MENU_ACCENT)
		options.add_child(item)
		item.set_pressed_no_signal(days == menu.creation_world_days)
		item.pressed.connect(func():
			menu.creation_world_days=days
			refresh.call())
	panel.add_child(day_label)
	panel.add_child(birth)
	panel.add_child(detail)
	panel.add_child(timeline)
	panel.add_child(make_label("90 и 360 дней требуют больше времени и места на диске.", 13, MENU_MUTED, true))
	refresh.call()
