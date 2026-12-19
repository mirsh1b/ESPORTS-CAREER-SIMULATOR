extends "res://scripts/main_menu.gd"
## Главное меню и настройки. Контроллеры создания карьеры, восстановления и загрузки наследуются.
## Текущие механики сохранений и сервиса музыки остаются в родительской сцене.
const ArenaHome = preload("res://scripts/title_arena/home.gd")
const ArenaOptions = preload("res://scripts/title_arena/settings_view.gd")
const ArenaMusic = preload("res://scripts/soundtrack.gd")
var arena_home:ArenaHome
var arena_options:ArenaOptions
const LoadingArt = preload("res://scripts/career_loading_art.gd")
const RestoreView = preload("res://scripts/career_restore_view.gd")
var restore_view: RestoreView
var restore_shell_hidden := false
const LOAD_IDLE := Color("#8c9eb2")
const LOAD_ROWS := ["Файл сохранения","Игровые модули","Сцена карьеры","Восстановление данных","Роли игроков","Мир FACEIT","Активные матчи","Социальные связи","Сезон FACEIT","Контракты","Финансы и почта","Турниры и история","Интерфейс","Главный экран"]
var load_timeline_key := ""
var load_status: Label


func _init() -> void:
	page_requested.connect(_build_page)


func _build_page(view: String) -> void:
	match view:
		"SLOTS": _build_slots()
		"CREATE": _build_create()
		"SETTINGS": _build_settings()
		"ABOUT": _build_about()
		_: _build_home()


func _show_view(view:String) -> void:
	if transitioning or menu_boot_failed or (menu_boot_pending and view!="HOME"): return
	var immersive := view=="HOME" or view=="SETTINGS"
	var previous_status := status
	if immersive: status=""
	super._show_view(view)
	if immersive: status=previous_status
	for bar in [brand_top,brand_sidebar,brand_footer]:
		if is_instance_valid(bar): bar.visible=not immersive
	menu_shell.scroll_vertical = 0
	menu_shell.scroll_horizontal = 0
	queue_redraw()
	for key in ["margin_left","margin_right","margin_top","margin_bottom"]:
		shell_margin.add_theme_constant_override(key,0 if immersive else 15)
	var radio:=get_node_or_null("/root/Soundtrack")
	if radio: radio.set_radio_embedded(immersive)
	if immersive and not status.is_empty():
		if view=="HOME" and is_instance_valid(arena_home):
			var line:=arena_home.local_status
			line.custom_minimum_size.x=634
			line.max_lines_visible=3
			line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			line.mouse_filter=Control.MOUSE_FILTER_PASS
			line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			line.text=status
			line.tooltip_text=status
		if view=="SETTINGS" and is_instance_valid(arena_options):
			arena_options.status.text=status
			arena_options.status.max_lines_visible=3
			arena_options.status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			arena_options.status.tooltip_text=status
			arena_options.status.mouse_filter=Control.MOUSE_FILTER_PASS


func _mount(page:Control) -> void:
	page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	page.size_flags_vertical=Control.SIZE_EXPAND_FILL
	page.custom_minimum_size=Vector2(2133,1200)
	content.add_child(page)

func _build_home() -> void:
	arena_home=ArenaHome.new()
	_mount(arena_home)
	var snapshots:=[]
	var latest:=0
	if not menu_boot_pending:
		latest=SaveManager.browser_latest_slot()
		for slot in range(1,SaveManager.SLOT_COUNT+1):
			snapshots.append(SaveManager.browser_slot_info(slot))
	arena_home.action_requested.connect(_route_arena)
	arena_home.build(snapshots,latest,menu_boot_pending)

func _route_arena(kind:String,slot:int) -> void:
	if transitioning or _menu_closing: return
	if kind=="QUIT":
		_quit_prompt()
		return
	if kind=="RADIO":
		var radio:=get_node_or_null("/root/Soundtrack")
		if radio: radio.toggle_radio()
		return
	if menu_boot_pending or menu_boot_failed: return
	match kind:
		"OPEN":
			if slot>0 and slot<=SaveManager.SLOT_COUNT: _open_slot(slot)
		"CREATE":
			if slot<=0 or slot>SaveManager.SLOT_COUNT:
				_show_view("SLOTS")
				return
			var data:=SaveManager.browser_slot_info(slot)
			if data.is_empty() or data.get("occupied",false) or data.get("damaged",false) or data.get("unverified",false):
				_show_view("SLOTS")
			else: _start_create(slot)
		"HOME","SETTINGS","ABOUT","SLOTS": _navigate_view(kind)

func _build_settings() -> void:
	arena_options=ArenaOptions.new()
	_mount(arena_options)
	var values:=settings_values.duplicate()
	values.animations=animate_pages
	var options:=[]
	for resolution in Settings.RESOLUTIONS:
		options.append("%d × %d"%[resolution.x,resolution.y])
	var radio:=get_node_or_null("/root/Soundtrack")
	var state:=_music_state(radio)
	arena_options.action_requested.connect(_route_arena)
	arena_options.defaults_requested.connect(_restore_defaults)
	arena_options.commit_requested.connect(_commit_arena)
	arena_options.radio_requested.connect(_change_music)
	arena_options.build(values,options,ArenaMusic.TRACKS,state)
	if radio and not radio.changed.is_connected(_refresh_arena_music):
		radio.changed.connect(_refresh_arena_music)
	# Keep the original save/restore handlers, including their failure messages.
	display_options=arena_options.display_options
	fps_options=arena_options.fps_options
	resolution_options=arena_options.resolution_options
	vsync_toggle=arena_options.vsync_toggle
	volume_slider=arena_options.volume_slider
	animation_toggle=arena_options.animation_toggle

func _commit_arena(values:Dictionary) -> void:
	# The title keeps the selection staged until its existing Apply button.
	if settings_values.has(Settings.AUTOSAVE_INTERVAL_KEY):
		_apply_settings(int(values.get(Settings.AUTOSAVE_INTERVAL_KEY, 10)))
	else:
		_apply_settings()

func _music_state(radio:Node) -> Dictionary:
	if not is_instance_valid(radio): return {}
	return {"enabled":radio.enabled,"index":radio.track_index,"mode":radio.play_mode,"volume":radio.music_volume,"available":radio.audio_available,"playback_caption":radio.call("playback_caption")}

func _refresh_arena_music() -> void:
	if current_view!="SETTINGS" or not is_instance_valid(arena_options) or not arena_options.is_inside_tree(): return
	var radio:=get_node_or_null("/root/Soundtrack")
	if radio: arena_options.refresh_music(_music_state(radio))

func _change_music(method:String,value:int) -> void:
	var radio:=get_node_or_null("/root/Soundtrack")
	if not radio: return
	match method:
		"select_track": radio.select_track(value)
		"previous_track": radio.previous_track()
		"next_track": radio.next_track()
		"set_enabled": radio.set_enabled(bool(value))
		"set_music_volume": radio.set_music_volume(value)
		"set_play_mode": radio.set_play_mode(value)

func _unhandled_key_input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode!=KEY_ESCAPE: return
	if current_view not in ["HOME","SETTINGS"] or transitioning or _menu_closing: return
	if menu_boot_pending or menu_boot_failed or get_node_or_null("MenuConfirmation")!=null: return
	get_viewport().set_input_as_handled()
	if current_view=="SETTINGS": _navigate_view("HOME")
	else: _quit_prompt()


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


func _build_about() -> void:
	_page_heading("04 / ESPORTS CAREER SIMULATOR","От новичка до легенды","Одиночный симулятор карьеры киберспортсмена.")
	var path := _panel(content)
	path.add_child(_label("КАРЬЕРНЫЙ ПУТЬ",14,MENU_ACCENT))
	var stages := _flow(path)
	for stage in ["FACEIT","T3","T2","T1"]:
		var tile := _panel(stages)
		(tile.get_parent().get_parent() as PanelContainer).custom_minimum_size.x=125
		var stage_title := _label(stage,34,MENU_INK)
		stage_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(stage_title)
	path.add_child(_label("Развивай навыки, поднимай рейтинг и находи команду.",18,MENU_MUTED,true))
	var sections := _flow(content)
	var offline := _column(sections,310)
	var privacy := _panel(offline)
	_section(privacy,"Локальная игра","Все соперники симулируются. Реальный аккаунт FACEIT и интернет не нужны.")
	privacy.add_child(_label("Сохранения остаются на твоём ПК.",17,MENU_INK,true))
	var build_column := _column(sections,310)
	var version := _panel(build_column)
	_section(version,"Версия игры",BuildInfo.ID)


func _build_slots() -> void:
	_page_heading("02 / СОХРАНЕНИЯ", "Выбери свою карьеру", "Каждый слот — отдельный игрок, свой рейтинг и история матчей.")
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
		card.add_child(_label("СЛОТ %02d" % slot, 15, MENU_ACCENT))
		card.add_child(_label("ПОВРЕЖДЁН" if damaged else ("ПОСЛЕДНЯЯ КАРЬЕРА" if occupied and latest == slot else ("ЗАНЯТ" if occupied else "СВОБОДЕН")), 13, RED if damaged else MENU_MUTED, true))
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
			portrait.tooltip_text = "Изменить портрет"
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
	local.add_child(_label("Локальные сохранения · %d / %d занято" % [used, SaveManager.SLOT_COUNT], 19, MENU_INK, true))
	if unavailable == SaveManager.SLOT_COUNT:
		local.add_child(_label("Свободных слотов нет. Новую карьеру можно начать только в свободном слоте. Существующие файлы и резервные копии не будут автоматически удалены или перезаписаны.", 16, MENU_ACCENT, true))
	local.add_child(_label("Интернет и реальный аккаунт FACEIT не нужны.", 15, MENU_MUTED, true))


func _build_create() -> void:
	_page_heading("02 / НОВАЯ КАРЬЕРА","Создай игрока","Слот %02d. Здесь начинается твой путь к профессиональной сцене." % selected_slot)
	var split := _flow(content)
	var left := _column(split, 360)
	var right := _column(split, 510)
	var form := _panel(left)
	_section(form,"НИКНЕЙМ ИГРОКА","Имя будет видно в рейтинге, матчах и профиле.")
	name_input = LineEdit.new()
	name_input.placeholder_text = _t("e.g. rook1e")
	name_input.max_length = 20
	name_input.custom_minimum_size.y = 44
	name_input.add_theme_font_size_override("font_size",24)
	form.add_child(name_input)
	var hint := _label("2–20 символов • Стартовый рейтинг 650 Elo",16,FAINT,true)
	form.add_child(hint)
	_build_birth_picker(form,MENU_ACCENT,BRAND_WHITE,FAINT,RED)
	var ru := ui_language == "ru"
	_build_world_history_picker(left, ru)
	form.add_child(_label("ИГРОВАЯ РОЛЬ",15,MENU_ACCENT,true))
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
	var gallery := _panel(right)
	gallery.add_child(_label("ПОРТРЕТ ПЕРСОНАЖА",15,MENU_ACCENT,true))
	Portraits.picker(gallery, creation_portrait, ru, func(index: int): creation_portrait = index, 100, MENU_ACCENT)
	_style_portrait_gallery(gallery)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	_panel(right).add_child(row)
	var back := _button("BACK TO SLOTS",_show_view.bind("SLOTS"))
	back.name = "MenuCreateBack"
	back.custom_minimum_size.x = 190
	row.add_child(back)
	var start := _button("START CAREER   →",_create_from_input,true)
	start.name = "MenuCreateConfirm"
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.disabled = true
	row.add_child(start)
	for action in [back, start]:
		action.custom_minimum_size.y = 62
		action.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wire_create_validation(start,hint)
	name_input.call_deferred("grab_focus")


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
				Portraits.style_button(tile, MENU_ACCENT)
	for series in range(3):
		var tab := gallery.find_child("PlayerPortraitSeries%d" % series, true, false) as Button
		if tab != null:
			Portraits.style_button(tab, MENU_ACCENT)


func _build_world_history_picker(parent: Control, ru: bool) -> void:
	var panel := _panel(parent)
	panel.add_theme_constant_override("separation", 6)
	panel.add_child(_label("02 / ИСТОРИЯ МИРА", 15, MENU_ACCENT))
	panel.add_child(_label("Сколько дней проживёт мир до твоего появления?", 17, MENU_INK, true))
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
		day_label.text = "Начало карьеры: день %d" % Dates.career_start_day(creation_world_days)
		timeline.value = creation_world_days
		detail.text = "NPC проживут %d дн. · Стартовый рейтинг 650 ELO" % creation_world_days
	var names_ru := ["Мин. история", "Быстрый старт", "Стандарт", "Месяц", "Сезон", "Полный год"]
	var names_en := ["Minimal history", "Quick start", "Standard", "Month", "Season", "Full year"]
	for i in range(WorldTask.DAY_OPTIONS.size()):
		var days: int = WorldTask.DAY_OPTIONS[i]
		var item := Button.new()
		item.name = "WorldDays%d" % days
		item.text = ("1 день" if days == 1 else ("%d дней" % days)) + "\n" + (names_ru[i] if ru else names_en[i])
		item.tooltip_text = "%d дней реальной симуляции" % days
		item.custom_minimum_size.y = 56
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		item.toggle_mode = true
		item.button_group = group
		item.add_theme_font_size_override("font_size", 14)
		item.add_theme_stylebox_override("normal", _editorial_box(MENU_BG, MENU_EDGE, 6))
		item.add_theme_stylebox_override("hover", _editorial_box(MENU_CARD, MENU_ACCENT, 6))
		var selected := _editorial_box(Color("#143839"), MENU_ACCENT, 6)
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
	panel.add_child(_label("90 и 360 дней требуют больше времени и места на диске.", 13, MENU_MUTED, true))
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
		draw_rect(Rect2(Vector2.ZERO, size), MENU_BG)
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
		draw_line(Vector2(size.x * 0.575, size.y * 0.68), Vector2(size.x, size.y * 0.68), MENU_ACCENT, 3.0, true)
		return
	draw_rect(Rect2(Vector2.ZERO, size), MENU_BG)
	var focus := Vector2(size.x * 0.78, size.y * 0.24)
	var radius := maxf(size.x, size.y) * 0.48
	for i in range(12, 0, -1):
		draw_circle(focus, radius * float(i) / 12.0, Color(0.13, 0.20, 0.32, 0.022))
	draw_line(Vector2.ZERO, Vector2(size.x, 0.0), MENU_EDGE, 2.0)
