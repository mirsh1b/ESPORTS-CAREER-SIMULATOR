extends "res://scripts/main_menu_brand.gd"
## All changes are scoped to the launch menu, not the career workspace.

const SURFACE := Color("#191d25")
const EDGE := Color("#343b46")
const FAINT := Color("#aeb6c4")
const HOT := Color("#e48b7d")

func _skin_box(fill: Color, outline: Color, width: int = 1) -> StyleBoxFlat:
	var s := _style(fill, outline, 7)
	s.set_border_width_all(width)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s

func _build_shell() -> void:
	var skin := Theme.new()
	skin.default_font_size = 16
	for kind in ["Button", "OptionButton", "CheckButton", "LineEdit", "PopupMenu"]:
		skin.set_color("font_color",kind,BRAND_WHITE)
		skin.set_color("font_hover_color",kind,BRAND_WHITE)
		skin.set_color("font_pressed_color",kind,BRAND_WHITE)
		skin.set_color("font_disabled_color",kind,FAINT.darkened(0.3))
		skin.set_stylebox("normal",kind,_skin_box(Color("#10141b"),EDGE))
		skin.set_stylebox("hover",kind,_skin_box(Color("#282c36"),HOT))
		skin.set_stylebox("pressed",kind,_skin_box(Color("#452a30"),HOT))
		skin.set_stylebox("disabled",kind,_skin_box(Color("#171a20"),Color("#303641")))
		skin.set_stylebox("focus",kind,_skin_box(Color.TRANSPARENT,HOT,2))
	skin.set_stylebox("panel","PopupMenu",_skin_box(Color("#191d25"),EDGE))
	skin.set_stylebox("panel","AcceptDialog",_skin_box(SURFACE,HOT))
	skin.set_stylebox("embedded_border","Window",_skin_box(SURFACE,EDGE,2))
	skin.set_stylebox("embedded_unfocused_border","Window",_skin_box(SURFACE,EDGE))
	skin.set_stylebox("slider","HSlider",_skin_box(Color("#343b46"),Color("#343b46")))
	skin.set_stylebox("grabber_area","HSlider",_skin_box(Color("#b72830"),HOT))
	skin.set_stylebox("grabber_area_highlight","HSlider",_skin_box(HOT,HOT))
	InterfaceUI.apply_control_skin(skin,Color("#10141b"),SURFACE,EDGE,HOT,BRAND_WHITE,FAINT)
	theme = skin
	super._build_shell()
	for key in nav:
		var button: Button = nav[key]
		button.custom_minimum_size.y = 48
		button.add_theme_font_size_override("font_size",17)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var exit := find_child("MenuExit",true,false) as Button
	if exit != null:
		exit.custom_minimum_size.y = 44
		exit.add_theme_font_size_override("font_size",16)

func _show_view(view: String) -> void:
	super._show_view(view)
	for key in nav:
		var item: Button=nav[key]
		var active: bool=key==current_view or (key=="SLOTS" and current_view=="CREATE")
		item.add_theme_stylebox_override("normal",_skin_box(Color("#35252a") if active else Color("#1c222c"),HOT if active else EDGE))
		item.add_theme_color_override("font_color",Color("#f4b4a6") if active else BRAND_WHITE)

func _button(value: String, action: Callable, primary: bool = false) -> Button:
	var button := super._button(value,action,primary)
	button.custom_minimum_size.y = 43
	button.clip_text = false
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	button.add_theme_font_size_override("font_size",16)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color",BRAND_WHITE)
	button.add_theme_color_override("font_hover_color",BRAND_WHITE)
	button.add_theme_color_override("font_pressed_color",BRAND_WHITE)
	var normal := _skin_box(Color("#b72830") if primary else Color("#1c222c"),HOT if primary else EDGE)
	if primary: normal.border_width_bottom=2
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",_skin_box(Color("#d03940") if primary else Color("#282c36"),HOT))
	button.add_theme_stylebox_override("pressed",_skin_box(Color("#92232b"),HOT))
	InterfaceUI.SurfaceDetails.action(button,HOT)
	return button

func _panel(parent: Control, min_height: float = 0) -> VBoxContainer:
	var column := super._panel(parent,min_height)
	var panel := column.get_parent().get_parent() as PanelContainer
	var surface := _skin_box(SURFACE,EDGE)
	surface.border_width_left = 3
	InterfaceUI.SurfaceDetails.card(surface,EDGE,HOT,true)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		surface.set_content_margin(side,2)
	panel.add_theme_stylebox_override("panel",surface)
	column.add_theme_constant_override("separation",5)
	return column

func _local(ru: String, _en: String) -> String:
	return ru

func _page_heading(kicker: String, title: String, description: String) -> void:
	content.add_child(_label(kicker,14,HOT))
	content.add_child(_label(title,36,BRAND_WHITE,true))
	content.add_child(_label(description,17,FAINT,true))

func _section(parent: Control, title: String, detail: String) -> void:
	parent.add_child(_label(title,22,BRAND_WHITE,true))
	parent.add_child(_label(detail,14,FAINT,true))

func _option(parent: Control, title: String, choices: Array, selected: int) -> OptionButton:
	var option := super._option(parent,title,choices,selected)
	option.custom_minimum_size.y = 39
	option.add_theme_font_size_override("font_size",16)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return option

func _build_settings() -> void:
	_page_heading("03 / ПАРАМЕТРЫ","Настройки","Настрой игру под себя. Параметры общие для всех карьер.")
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",14)
	content.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation",8)
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation",8)
	columns.add_child(right)
	var display := _panel(left)
	_section(display,"01   ЭКРАН И FPS","Режим окна и плавность игры")
	var display_row := HBoxContainer.new()
	display.add_child(display_row)
	var window_col := VBoxContainer.new()
	window_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display_row.add_child(window_col)
	var resolution_col := VBoxContainer.new()
	resolution_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display_row.add_child(resolution_col)
	display_options = _option(window_col,"Window mode",["Windowed","Maximized","Fullscreen"],int(settings_values["mode"]))
	var resolutions: Array = []
	for resolution in Settings.RESOLUTIONS:
		resolutions.append("%d × %d" % [resolution.x,resolution.y])
	resolution_options = _option(resolution_col,"Windowed resolution",resolutions,int(settings_values["resolution"]))
	resolution_options.disabled = int(settings_values["mode"]) != 0
	InterfaceUI.set_button_hint(resolution_options,_t("Resolution is available only in windowed mode."),_t("Windowed resolution"))
	display_options.item_selected.connect(func(index: int) -> void:
		resolution_options.disabled = index != 0
		InterfaceUI.set_button_hint(resolution_options,_t("Resolution is available only in windowed mode."),_t("Windowed resolution")))
	fps_options = _option(display,"FPS limit",["60","120","144","240","Unlimited"],int(settings_values["fps"]))
	vsync_toggle = CheckButton.new()
	vsync_toggle.text = _t("Vertical sync")
	vsync_toggle.button_pressed = bool(settings_values["vsync"])
	display.add_child(vsync_toggle)
	var interface := _panel(left)
	_section(interface,"02   ИНТЕРФЕЙС","Масштаб и переходы")
	interface.add_child(_label("Масштаб интерфейса · %d%%"%roundi(InterfaceUI.SCALE_DEFAULT*100.0),16,BRAND_WHITE))
	animation_toggle = CheckButton.new()
	animation_toggle.text = _t("PAGE ANIMATIONS")
	animation_toggle.button_pressed = animate_pages
	interface.add_child(animation_toggle)
	var audio := _panel(right)
	_section(audio,"03   ЗВУК","Общая громкость игры")
	var volume_label := _label(_t("Master volume · %d%%") % int(settings_values["volume"]),17,BRAND_WHITE)
	audio.add_child(volume_label)
	volume_slider = HSlider.new()
	volume_slider.max_value = 100
	volume_slider.step = 1
	volume_slider.value = float(settings_values["volume"])
	volume_slider.custom_minimum_size.y = 30
	volume_slider.value_changed.connect(func(value: float) -> void: volume_label.text = _t("Master volume · %d%%") % roundi(value))
	audio.add_child(volume_slider)
	var music_panel := _panel(right)
	var music_ui := MusicUI.new()
	music_ui.language = ui_language
	music_panel.add_child(music_ui)
	var actions := _panel(content)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	actions.add_child(row)
	var note := _label("Экран и общая громкость — после сохранения. Музыка — сразу.",14,FAINT,true)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(note)
	var defaults := _button("RESTORE DEFAULTS",_restore_defaults)
	defaults.name = "MenuRestoreDefaults"
	defaults.custom_minimum_size.x = 180
	row.add_child(defaults)
	var apply := _button("APPLY & SAVE",_apply_settings,true)
	apply.name = "MenuApplySettings"
	apply.custom_minimum_size.x = 280
	row.add_child(apply)

func _build_slots() -> void:
	_page_heading("02 / СОХРАНЕНИЯ","Выбери свою карьеру","Каждый слот — отдельный игрок, свой рейтинг и история матчей.")
	var latest := SaveManager.browser_latest_slot()
	for slot in range(1,SaveManager.SLOT_COUNT+1):
		var info := SaveManager.browser_slot_info(slot)
		var card := _panel(content,126)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",20)
		card.add_child(row)
		var number := _brand_title("%02d" % slot,42,HOT)
		number.custom_minimum_size.x = 68
		row.add_child(number)
		if bool(info.get("occupied", false)) and not bool(info.get("damaged", false)):
			var portrait := _button("", _pick_slot_portrait.bind(slot, int(info.get("player_portrait", 0))))
			portrait.name = "MenuSlotPortrait%d" % slot
			portrait.icon = Portraits.texture(int(info.get("player_portrait", 0)))
			portrait.expand_icon = true
			portrait.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			portrait.custom_minimum_size = Vector2(76,76)
			portrait.add_theme_constant_override("icon_max_width", 68)
			portrait.tooltip_text = "Изменить портрет"
			row.add_child(portrait)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		var occupied := bool(info.get("occupied",false))
		var damaged := bool(info.get("damaged",false))
		if damaged:
			details.add_child(_label("SAVE UNREADABLE",22,RED,true))
			details.add_child(_label("No valid backup found.",15,FAINT,true))
		elif occupied:
			details.add_child(_label(str(info["name"]),26,BRAND_WHITE,true))
			details.add_child(_label(_t("%d ELO  /  DAY %d  /  %d MATCHES") % [info["elo"],info["day"],info["matches"]],16,FAINT,true))
			if slot == latest:
				details.add_child(_label("ПОСЛЕДНЯЯ КАРЬЕРА",13,HOT))
		else:
			details.add_child(_label("EMPTY SLOT",22,BRAND_WHITE))
			details.add_child(_label("Start a new career at 650 Elo.",16,FAINT,true))
		var actions := HBoxContainer.new()
		actions.alignment = BoxContainer.ALIGNMENT_END
		actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(actions)
		if occupied:
			if not damaged:
				var resume := _button("LOAD   →",_open_slot.bind(slot),true)
				resume.name = "MenuLoadSlot"+str(slot)
				resume.custom_minimum_size.x = 150
				actions.add_child(resume)
			var erase := _button("DELETE",_delete_prompt.bind(slot))
			erase.name = "MenuDeleteSlot"+str(slot)
			erase.custom_minimum_size.x = 112
			actions.add_child(erase)
		else:
			var create := _button("CREATE   +",_start_create.bind(slot),true)
			create.name = "MenuCreateSlot"+str(slot)
			create.custom_minimum_size.x = 180
			actions.add_child(create)

func _build_create() -> void:
	_page_heading("02 / НОВАЯ КАРЬЕРА","Создай игрока",_local("Слот %02d. Здесь начинается твой путь к профессиональной сцене." % selected_slot,"Slot %02d. Your road to pro starts here." % selected_slot))
	var form := _panel(content)
	_section(form,"НИКНЕЙМ ИГРОКА","Имя будет видно в рейтинге, матчах и профиле.")
	name_input = LineEdit.new()
	name_input.placeholder_text = _t("e.g. rook1e")
	name_input.max_length = 20
	name_input.custom_minimum_size.y = 58
	name_input.add_theme_font_size_override("font_size",24)
	form.add_child(name_input)
	var hint := _label("2–20 символов • Стартовый рейтинг 650 Elo",16,FAINT,true)
	form.add_child(hint)
	_build_birth_picker(form,HOT,BRAND_WHITE,FAINT,RED)
	var ru := ui_language == "ru"
	# Reuse the base history picker in the actual polished creation screen.
	_build_world_history_picker(form, ru)
	form.add_child(_label("ИГРОВАЯ РОЛЬ",15,HOT,true))
	creation_role_picker = RoleChoice.picker(creation_role,ru)
	creation_role_picker.name = "MenuRolePicker"
	form.add_child(creation_role_picker)
	var role_description := _label(RoleChoice.description(creation_role,ru),14,FAINT,true)
	role_description.name = "MenuRoleDescription"
	role_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(role_description)
	creation_role_picker.item_selected.connect(func(index: int):
		creation_role = str(RoleChoice.ROLES[index])
		role_description.text = RoleChoice.description(creation_role,ru))
	form.add_child(_label("ПОРТРЕТ ПЕРСОНАЖА",15,HOT,true))
	Portraits.picker(form, creation_portrait, ru, func(index: int): creation_portrait = index, 100, Color("#ff605c"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	form.add_child(row)
	var back := _button("BACK TO SLOTS",_show_view.bind("SLOTS"))
	back.name = "MenuCreateBack"
	back.custom_minimum_size.x = 190
	row.add_child(back)
	var start := _button("START CAREER   →",_create_from_input,true)
	start.name = "MenuCreateConfirm"
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.disabled = true
	row.add_child(start)
	_wire_create_validation(start,hint)
	name_input.call_deferred("grab_focus")
	var journey := _panel(content)
	_section(journey,"ТВОЙ ПУТЬ","Тренировки, FACEIT, команды и профессиональная сцена.")
	journey.add_child(_brand_title("650 ELO   /   FACEIT   /   PRO",34,HOT))

func _build_about() -> void:
	_page_heading("04 / FROM FACEIT TO LEGEND","От новичка до легенды","Одиночный симулятор карьеры киберспортсмена.")
	var card := _panel(content)
	_section(card,"КАРЬЕРА","Развивай навыки, поднимай рейтинг и находи команду.")
	card.add_child(_brand_title("FACEIT    /    T3    /    T2    /    T1",34,HOT))
	var privacy := _panel(content)
	_section(privacy,"ЛОКАЛЬНАЯ ИГРА","Все соперники симулируются. Реальный аккаунт FACEIT и интернет не нужны.")
	privacy.add_child(_label("Сохранения остаются на твоём ПК.",17,BRAND_WHITE,true))
	privacy.add_child(_label(BuildInfo.diagnostic(),13,FAINT,true))
