extends Control
const Motion = preload("res://scripts/ui_motion.gd")

const Portraits = preload("res://scripts/player_portraits.gd")
const GameBrand = preload("res://scripts/game_brand.gd")

const Settings = preload("res://scripts/game_settings.gd")
const MusicUI = preload("res://scripts/music_settings_ui.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const MainScene = "res://scenes/main.tscn"
const WorldTask = preload("res://scripts/world_generation_task.gd")
const Dates = preload("res://scripts/career_dates.gd")
const CreationBirth = preload("res://scripts/career_creation_birth.gd")
const BirthPicker = preload("res://scripts/career_birth_picker.gd")
const StartupErrorCapture = preload("res://scripts/startup_error_capture.gd")
const BuildInfo = preload("res://scripts/build_info.gd")
const RoleChoice = preload("res://scripts/role_choice.gd")
const BG := Color("#100b0d")
const PANEL := Color("#1b1114")
const LINE := Color("#603038")
const TEXT := Color("#edf3fa")
const MUTED := Color("#b5a2a3")
const LIME := Color("#ff605c")
const ORANGE := Color("#ff904d")
const RED := Color("#ff7781")

var current_view := "HOME"
var content: VBoxContainer
var nav: Dictionary = {}
var settings_values: Dictionary = {}
var settings_path := Settings.PATH
var preferences_path := InterfaceUI.PREFS_PATH
var ui_language := "ru"
var ui_scale := InterfaceUI.SCALE_DEFAULT
var animate_pages := true
var animation_toggle: CheckButton
var view_tween: Tween
var status := ""
var name_input: LineEdit
var creation_role := "ENTRY"
var creation_portrait := 0
var creation_role_picker: OptionButton
var creation_world_days: int = WorldTask.DAY_OPTIONS[0]
var creation_birth_date := CreationBirth.DEFAULT_DATE
var creation_birth_picker: BirthPicker
var selected_slot := 0
var transitioning := false
var _menu_closing := false
var _slot_preview_running := false
var generation_task: WorldTask
signal restore_bytes_progress(done: int, total: int)
var loading_overlay: Control
var loading_bar: ProgressBar
var loading_stage: Label
var loading_percent: Label
var loading_counts: Label
var loading_elapsed: Label
var loading_phase_elapsed: Label
var loading_compute: Label
var loading_sample_at := 0
var loading_live_started := 0
var loading_live_done := 0
var loading_live_total := 0
var loading_live_rounds := 0
var loading_steps: Array[Label] = []
var loading_started := 0
var loading_last: Dictionary = {}
var loading_target := 0.0
var loading_phase_started := 0
var loading_phase_key := ""
var loading_route_active := false
var loading_route_step := 0
var loading_route_detail := ""
var loading_route_sample_at := 0
var startup_capture: Logger
var startup_log_offset: int = 0
var menu_boot_stage := "Starting main menu"
var menu_boot_complete := false
var menu_boot_notice: PanelContainer
var menu_boot_label: Label
var menu_shell: ScrollContainer
const CareerDirectoryMigration = preload("res://scripts/career_directory_migration.gd")
var directory_migration_worker: Thread
var menu_boot_pending := true
var menu_boot_failed := false
var display_options: OptionButton
var resolution_options: OptionButton
var fps_options: OptionButton
var vsync_toggle: CheckButton
var volume_slider: HSlider


func _dispatch_compute_benchmark() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=3 or args[0]!="--ftl-benchmark" or not args[1] in ["cpu","cuda"] or not args[2].is_absolute_path():
		push_error("Benchmark startup: invalid headless arguments")
		get_tree().quit(2)
		return
	var status := get_tree().change_scene_to_file("res://scenes/compute_benchmark.tscn")
	if status!=OK:
		push_error("Benchmark startup: cannot load packaged benchmark scene: "+error_string(status))
		get_tree().quit(2)

func _ready() -> void:
	# Exported release binaries cannot override the main scene via --scene.
	# Dispatch before any menu initialization or career discovery.
	if DisplayServer.get_name()=="headless" and "--ftl-benchmark" in OS.get_cmdline_user_args():
		_dispatch_compute_benchmark.call_deferred()
		return
	# Apply the shared interface density before visible controls.
	# This keeps the boot notice and the finished menu on the same first-frame scale.
	ui_scale = InterfaceUI.SCALE_DEFAULT
	get_window().content_scale_factor = ui_scale
	# The very first visible frame uses native controls only. Never let a
	# save migration, theme resource or display setting leave a blank window.
	var text_pass := InterfaceUI.TextReadability.new()
	text_pass.name="MenuTextReadability"
	add_child(text_pass)
	_build_boot_notice()
	_finish_menu_boot.call_deferred()
	_menu_boot_watchdog.call_deferred()

func _build_boot_notice() -> void:
	menu_boot_notice = PanelContainer.new()
	menu_boot_notice.name = "MenuBootNotice"
	add_child(menu_boot_notice)
	menu_boot_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu_boot_notice.offset_left = -260
	menu_boot_notice.offset_right = 260
	menu_boot_notice.offset_top = -130
	menu_boot_notice.offset_bottom = 130
	var box := VBoxContainer.new()
	menu_boot_notice.add_child(box)
	var boot_brand := GameBrand.view(Vector2(230,110),false,"BootBrand")
	boot_brand.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(boot_brand)
	menu_boot_label = Label.new()
	menu_boot_label.text = "Загрузка главного меню…"
	menu_boot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_boot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(menu_boot_label)
	var quit_button := Button.new()
	quit_button.text = "ВЫХОД"
	quit_button.pressed.connect(_quit_safely)
	box.add_child(quit_button)

func _menu_boot_error(reason: String) -> void:
	if menu_boot_failed:
		return
	menu_boot_failed = true
	menu_boot_pending = false
	menu_boot_complete = false
	var detail: String = _stop_startup_capture()
	var health: Node = get_node_or_null("/root/StartupHealth")
	if health != null:
		health.call("mark","Menu failed: "+reason)
		var first_errors: String = str(health.call("details"))
		if not first_errors.is_empty():
			detail = first_errors + "\n" + detail
	if is_instance_valid(menu_boot_notice):
		menu_boot_notice.show()
		move_child(menu_boot_notice,get_child_count()-1)
		menu_boot_label.text = "Ошибка запуска меню\n" + _t(reason) + ("\n"+detail.left(900) if not detail.is_empty() else "") + "\nСохранения не удалены."
	push_error("MENU STARTUP: "+reason)

func _finish_menu_boot() -> void:
	# Let the loading notice reach the renderer before any file access.
	await get_tree().process_frame
	if _menu_closing: return
	_begin_startup_capture()
	menu_boot_stage = "Перенос сохранений в новую папку"
	menu_boot_label.text="Проверка старых карьер…\nПри первом запуске перенос может занять время. Исходные файлы сохраняются."
	directory_migration_worker=Thread.new()
	if directory_migration_worker.start(Callable(CareerDirectoryMigration,"migrate_current"))!=OK:
		directory_migration_worker=null
		_menu_boot_error("Не удалось начать перенос сохранений")
		return
	while directory_migration_worker.is_alive(): await get_tree().process_frame
	var migration: Dictionary=directory_migration_worker.wait_to_finish()
	directory_migration_worker=null
	if _menu_closing: return
	if not bool(migration.get("ok",false)):
		_menu_boot_error(str(migration.get("error","Не удалось перенести сохранения")))
		return
	if int(migration.get("copied",0))>0:
		print("CAREER DIRECTORY MIGRATION: ",JSON.stringify(migration))
	if int(migration.get("conflicts",0))>0:
		status="Старые конфликтующие карьеры сохранены в recovered-careers. Новые слоты не перезаписаны."
	menu_boot_stage = "Загрузка настроек интерфейса"
	var prefs := InterfaceUI.load_preferences(preferences_path)
	ui_language = "ru"
	ui_scale = float(prefs.get("scale",InterfaceUI.SCALE_DEFAULT))
	if not is_finite(ui_scale):
		ui_scale = InterfaceUI.SCALE_DEFAULT
	animate_pages = bool(prefs.get("animations",true))
	menu_boot_stage = "Создание навигации"
	# Native theme and the menu's own overrides suffice even without the career theme.
	_build_shell()
	if not is_instance_valid(content) or nav.size()!=4:
		_menu_boot_error(menu_boot_stage)
		return
	if not resized.is_connected(queue_redraw):
		resized.connect(queue_redraw)
	# Paint the full menu before inspecting potentially large save files.
	_show_view("HOME")
	if not is_instance_valid(content) or content.get_child_count()==0:
		_menu_boot_error("Создание главной страницы")
		return
	if is_instance_valid(menu_boot_notice):
		menu_boot_notice.hide()
	await get_tree().process_frame
	if _menu_closing: return
	menu_boot_stage = "Чтение слотов сохранений"
	var saves := get_node_or_null("/root/SaveManager")
	if saves == null or not saves.has_method("slot_info") or not saves.has_method("migrate_legacy"):
		_menu_boot_error("Модуль сохранений недоступен. Подробности: user://logs/startup-health.txt")
		return
	saves.call("leave_slot")
	# Drawing the main menu must never depend on decoding or rewriting careers.
	# Selected slots are validated on demand, with an explicit loading screen.
	settings_values = Settings.load_settings(settings_path)
	menu_boot_pending = false
	if current_view == "HOME":
		_show_view("HOME")
	if content.find_child("PrimaryCareerAction",true,false)==null:
		_menu_boot_error("После проверки сохранений нет доступной кнопки карьеры")
		return
	menu_boot_stage = "Применение настроек экрана"
	_apply_boot_display.call_deferred()
	menu_boot_complete = true
	menu_boot_stage = "Ready"
	var health: Node = get_node_or_null("/root/StartupHealth")
	if health != null:
		health.call("mark","Menu ready")
	_stop_startup_capture()
	if is_instance_valid(menu_boot_notice):
		menu_boot_notice.queue_free()
	print("MENU READY: ",BuildInfo.diagnostic())

func _menu_boot_watchdog() -> void:
	await get_tree().create_timer(15.0).timeout
	# Large verified save copies may take longer than ordinary menu boot.
	while directory_migration_worker!=null and not _menu_closing and not menu_boot_failed:
		await get_tree().create_timer(1.0).timeout
	if not _menu_closing and not menu_boot_complete and not menu_boot_failed:
		_menu_boot_error(menu_boot_stage)

func _apply_boot_display() -> void:
	if transitioning or not menu_boot_complete:
		return
	# UI scale is already active from _ready; only display settings remain here.
	Settings.apply(settings_values)
	# Window mode/resolution changes can trigger a later layout pass after the
	# home view was built. Re-anchor the fresh menu after the viewport settles.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(menu_shell) and current_view == "HOME":
		menu_shell.scroll_horizontal = 0
		menu_shell.scroll_vertical = 0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var center := Vector2(size.x * 0.79, size.y * 0.42)
	var radius := maxf(size.x, size.y) * 0.5
	for i in range(12, 0, -1):
		draw_circle(center, radius * float(i) / 12.0, Color(0.22, 0.04, 0.06, 0.10))
	for i in range(-3, 10):
		var x := size.x * 0.56 + float(i) * 75.0
		draw_line(Vector2(x, 0), Vector2(x - size.y * 0.40, size.y), Color(0.43, 0.13, 0.15, 0.12), 1.0)
	draw_line(Vector2(size.x * 0.59, 0), Vector2(size.x * 0.35, size.y), Color(0.93, 0.10, 0.13, 0.27), 3.0)


func _style(fill: Color, outline: Color, radius: int = 12) -> StyleBoxFlat:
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


func _label(value: String, font_size: int, color: Color = TEXT, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = _t(value)
	label.add_theme_font_size_override("font_size", InterfaceUI.compact_font(font_size))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap or label.text.length() > 36:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _button(value: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = _t(value)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.clip_text = true
	button.custom_minimum_size.x = 84
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 38
	button.add_theme_font_size_override("font_size", InterfaceUI.TextReadability.CONTROL_TEXT)
	button.tooltip_text = button.text
	button.add_theme_color_override("font_color", BG if primary else TEXT)
	button.add_theme_color_override("font_hover_color", BG if primary else LIME)
	button.add_theme_color_override("font_pressed_color", BG if primary else TEXT)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_stylebox_override("normal", _style(LIME if primary else PANEL, LIME if primary else LINE, 8))
	button.add_theme_stylebox_override("hover", _style(Color("#ff9b72") if primary else Color("#39171b"), LIME, 8))
	button.add_theme_stylebox_override("pressed", _style(LIME if primary else PANEL, LIME, 8))
	button.add_theme_stylebox_override("disabled", _style(Color("#24191c"), LINE, 8))
	button.pressed.connect(action)
	return button


func _panel(parent: Control, min_height: float = 0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.y = InterfaceUI.compact_card_height(min_height)
	panel.add_theme_stylebox_override("panel", _style(PANEL, LINE))
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	return column


func _build_shell() -> void:
	var scroll := ScrollContainer.new()
	menu_shell = scroll
	scroll.name = "MainMenuShell"
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 15)
	scroll.add_child(margin)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 12)
	margin.add_child(frame)
	var top := HBoxContainer.new()
	frame.add_child(top)
	top.add_child(GameBrand.view(Vector2(116,58),false,"MenuHeaderBrand"))
	top.add_child(_label("From FACEIT to Legend", 20, TEXT))
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(space)
	top.add_child(_label("CAREER SIMULATOR    /    SEASON 01", 14, MUTED))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	frame.add_child(body)
	var sidebar := _panel(body)
	var sidebar_panel := sidebar.get_parent().get_parent() as PanelContainer
	sidebar_panel.size_flags_horizontal = Control.SIZE_FILL
	sidebar_panel.custom_minimum_size.x = 190
	sidebar.add_child(_label("MAIN MENU", 13, MUTED))
	for entry in [["HOME", "01   HOME"], ["SLOTS", "02   CAREERS"], ["SETTINGS", "03   SETTINGS"], ["ABOUT", "04   ABOUT"]]:
		var id: String = entry[0]
		var item := _button(entry[1], _navigate_view.bind(id))
		item.name = "MenuNav" + id
		item.disabled = menu_boot_pending and id!="HOME"
		sidebar.add_child(item)
		nav[id] = item
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(spacer)
	sidebar.add_child(_label("OFFLINE CAREER", 13, LIME))
	sidebar.add_child(_label("Progress saved locally", 14, MUTED))
	var exit := _button("EXIT GAME", _quit_prompt)
	exit.name = "MenuExit"
	sidebar.add_child(exit)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	body.add_child(content)
	var build_label := _label("FROM FACEIT TO LEGEND  /  ЛОКАЛЬНАЯ КАРЬЕРА", 12, MUTED, true)
	build_label.tooltip_text = ProjectSettings.globalize_path("res://")
	frame.add_child(build_label)
	print("FTL BUILD: ", BuildInfo.diagnostic(), " | project: ", ProjectSettings.globalize_path("res://"))


func _navigate_view(view: String) -> void:
	# Re-clicking the current tab must not discard unsaved input.
	if current_view==view:
		return
	_show_view(view)


func _show_view(view: String) -> void:
	if transitioning or menu_boot_failed or (menu_boot_pending and view!="HOME"):
		return
	if current_view == "SETTINGS" and view != "SETTINGS":
		settings_values = Settings.load_settings(settings_path)
	var changed := current_view != view
	current_view = view
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	for key in nav:
		var item: Button = nav[key]
		var active: bool = key == view or (key == "SLOTS" and view == "CREATE")
		item.disabled = menu_boot_pending and key!="HOME"
		item.add_theme_color_override("font_color", LIME if active else TEXT)
		item.add_theme_stylebox_override("normal", _style(Color("#3c151c") if active else PANEL, LIME if active else LINE, 8))
	match view:
		"SLOTS":
			_build_slots()
			if changed and not _slot_preview_running: _refresh_slot_previews.call_deferred()
		"CREATE":
			_build_create()
		"SETTINGS":
			_build_settings()
		"ABOUT":
			_build_about()
		_:
			_build_home()
	if not status.is_empty():
		var notice := _panel(content)
		var message := _label(status, 15, ORANGE, true)
		message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		notice.add_child(message)
		content.move_child(notice.get_parent().get_parent(), 0)
	InterfaceUI.stabilize_layout(content)
	if changed and animate_pages:
		view_tween=Motion.reveal(content,0.12,0.86)
	elif not animate_pages:
		Motion.reset(content)


# Old saves may not have display metadata. Read only one slot at a time
# on the existing disk worker; leave the main menu and rendering responsive.
# Opening a career or changing a slot joins the preview before disk mutation.
func _refresh_slot_previews() -> void:
	if _slot_preview_running or transitioning or _menu_closing or current_view!="SLOTS": return
	_slot_preview_running=true
	for slot in range(1,SaveManager.SLOT_COUNT+1):
		if transitioning or _menu_closing or current_view!="SLOTS": break
		var info:=SaveManager.browser_slot_info(slot)
		if not bool(info.get("unverified",false)): continue
		# No complete parse of a large world just to render a slot card.
		if SaveManager.slot_preview_is_expensive(slot): continue
		# A legacy-only slot is imported only by explicit loading.
		var path:=SaveManager.slot_path(slot)
		if not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak") and not FileAccess.file_exists(path+".tmp") and not FileAccess.file_exists(path+".migration-older-tmp"): continue
		await SaveManager.prime_slot_summaries(slot,true)
		if not transitioning and not _menu_closing and is_inside_tree() and current_view=="SLOTS":
			_show_view("SLOTS")
	_slot_preview_running=false

func _await_slot_preview() -> void:
	while _slot_preview_running:
		await get_tree().process_frame

func _header(kicker: String, heading: String, description: String) -> void:
	content.add_child(_label(kicker, 14, LIME))
	content.add_child(_label(heading, 42, TEXT, true))
	content.add_child(_label(description, 19, MUTED, true))


func _build_home() -> void:
	_header("01 / НУЛЕВОЙ СЕЗОН", "ТВОЙ ПУТЬ К ЛЕГЕНДЕ", "От неизвестного новичка до профессиональной сцены. Заработай себе имя.")
	var hero := _panel(content, 330)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 24)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.add_child(split)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 12)
	split.add_child(copy)
	copy.add_child(_label("THE CAREER  /  5V5", 14, LIME))
	copy.add_child(_label("MAKE IT TO THE TOP.", 39, TEXT, true))
	copy.add_child(_label("Тренируйся, играй на FACEIT, получай контракты и соревнуйся с живым игровым миром.", 17, MUTED, true))
	var latest := 0
	var vacant := 0
	if not menu_boot_pending:
		latest = SaveManager.browser_latest_slot()
		for slot in range(1, SaveManager.SLOT_COUNT + 1):
			if not bool(SaveManager.browser_slot_info(slot).get("occupied", false)):
				vacant = slot
				break
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	copy.add_child(gap)
	if menu_boot_pending:
		copy.add_child(_label("Загрузка списка сохранений… / Reading save slots…",15,MUTED,true))
	elif latest > 0:
		var info := SaveManager.browser_slot_info(latest)
		copy.add_child(_label("LAST PLAYED", 12, LIME))
		copy.add_child(_label("%s  /  %d ELO  /  %s %d" % [info["name"], info["elo"], _t("DAY"), info["day"]], 16, TEXT, true))
		var resume := _button("CONTINUE CAREER   →", _open_slot.bind(latest), true)
		resume.name = "PrimaryCareerAction"
		copy.add_child(resume)
	elif vacant > 0:
		copy.add_child(_label("No career yet. Choose a slot to get started.", 15, MUTED, true))
		var start := _button("START CAREER   →", _start_create.bind(vacant), true)
		start.name = "PrimaryCareerAction"
		copy.add_child(start)
	else:
		var recover := _button("MANAGE CAREERS", _show_view.bind("SLOTS"), true)
		recover.name = "PrimaryCareerAction"
		copy.add_child(recover)
	var manage := _button("NEW CAREER / LOAD GAME", _show_view.bind("SLOTS"))
	manage.disabled = menu_boot_pending
	copy.add_child(manage)
	var art := GameBrand.view(Vector2(180,175),true,"BaseHomeBrand")
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.size_flags_stretch_ratio = 0.8
	split.add_child(art)
	var features := HFlowContainer.new()
	features.add_theme_constant_override("h_separation",14)
	features.add_theme_constant_override("v_separation",8)
	content.add_child(features)
	for data in [["1,000", "FACEIT COMPETITORS", "01"], [str(SaveManager.SLOT_COUNT), "CAREER SLOTS", "02"], ["T3 → T1", "PROGRESSION", "03"]]:
		var feature := _panel(features, 112)
		(feature.get_parent().get_parent() as Control).custom_minimum_size.x = 150
		feature.add_child(_label(data[2] + "  /  " + _t(data[1]), 12, MUTED, true))
		feature.add_child(_label(data[0], 32, LIME))
	var journey := _panel(content)
	journey.add_child(_label("THE ROAD TO PRO", 13, LIME))
	var stages := HBoxContainer.new()
	stages.add_theme_constant_override("separation", 12)
	journey.add_child(stages)
	for stage in ["ROOKIE", "FACEIT", "T3", "T2", "T1"]:
		var chip := _label(stage, 17, TEXT if stage != "T1" else LIME)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stages.add_child(chip)

func _build_slots() -> void:
	_header("02 / СОХРАНЕНИЯ", "Выбери карьеру.", "Три независимые карьеры. У каждого слота свой прогресс, статистика и мир FACEIT.")
	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		var info := SaveManager.browser_slot_info(slot)
		var card := _panel(content, 110)
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 14)
		row.add_theme_constant_override("v_separation", 8)
		card.add_child(row)
		var number := _label("%02d" % slot, 34, LIME)
		number.custom_minimum_size.x = 57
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
		details.custom_minimum_size.x = 170
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		if bool(info.get("damaged", false)):
			details.add_child(_label("SAVE UNREADABLE", 22, RED))
			details.add_child(_label("No valid backup found.", 15, MUTED, true))
		elif bool(info.get("occupied", false)):
			details.add_child(_label(str(info["name"]), 24, TEXT, true))
			if bool(info.get("unverified",false)):
				details.add_child(_label("Данные карьеры уточнятся при загрузке",15,MUTED,true))
			else:
				details.add_child(_label(_t("%d ELO  /  DAY %d  /  %d MATCHES") % [info["elo"], info["day"], info["matches"]], 15, MUTED, true))
		else:
			details.add_child(_label("EMPTY SLOT", 22, TEXT))
			details.add_child(_label("Start a new career at 650 Elo.", 15, MUTED, true))
		var actions := HBoxContainer.new()
		row.add_child(actions)
		if bool(info.get("occupied", false)):
			if not bool(info.get("damaged", false)):
				var load_button := _button("LOAD   →", _open_slot.bind(slot), true)
				load_button.name = "MenuLoadSlot" + str(slot)
				load_button.clip_text = false
				load_button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
				actions.add_child(load_button)
			var delete_button := _button("DELETE", _delete_prompt.bind(slot))
			delete_button.name = "MenuDeleteSlot" + str(slot)
			delete_button.clip_text = false
			delete_button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			actions.add_child(delete_button)
		else:
			var create_button := _button("CREATE   +", _start_create.bind(slot), true)
			create_button.name = "MenuCreateSlot" + str(slot)
			create_button.clip_text = false
			create_button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			actions.add_child(create_button)


func _pick_slot_portrait(slot: int, selected: int) -> void:
	if transitioning: return
	Portraits.open_picker(self, selected, ui_language == "ru", func(index: int):
		if transitioning: return
		transitioning=true
		await _await_slot_preview()
		if _menu_closing: return
		transitioning=false
		if not SaveManager.set_slot_portrait(slot, index):
			status = "Не удалось сохранить портрет."
		else: status = ""
		_show_view("SLOTS"))


func _start_create(slot: int) -> void:
	if transitioning or not menu_boot_complete:
		return
	if _slot_preview_running:
		transitioning=true
		await _await_slot_preview()
		if _menu_closing: return
		transitioning=false
	var info := SaveManager.browser_slot_info(slot)
	if info.is_empty() or bool(info.get("occupied",false)) or bool(info.get("damaged",false)):
		status = "Слот недоступен для новой карьеры. Выбери свободный слот. Существующие сохранения не изменены."
		_show_view("SLOTS")
		return
	selected_slot = slot
	creation_role = "ENTRY"
	# The shortest real history is the default in both desktop and headless menus.
	creation_world_days = WorldTask.DAY_OPTIONS[0]
	creation_birth_date = CreationBirth.default_date(Dates.career_start_day(creation_world_days))
	creation_portrait = 0
	status = ""
	_show_view("CREATE")


func _build_create() -> void:
	_header("02 / СЛОТ %02d" % selected_slot, "Создай игрока.", "Этот никнейм будет отображаться в рейтинге, комнатах матчей и профиле карьеры.")
	var form := _panel(content, 230)
	form.add_child(_label("PLAYER NICKNAME", 15, LIME))
	name_input = LineEdit.new()
	name_input.placeholder_text = _t("e.g. rook1e")
	name_input.max_length = 20
	name_input.custom_minimum_size.y = 38
	name_input.add_theme_font_size_override("font_size", 18)
	name_input.add_theme_stylebox_override("normal", _style(BG, LINE, 8))
	name_input.add_theme_stylebox_override("focus", _style(BG, LIME, 8))
	form.add_child(name_input)
	var error_label := _label("2–20 characters. Your career starts at 650 Elo.", 15, MUTED, true)
	form.add_child(error_label)
	_build_birth_picker(form,LIME,TEXT,MUTED,RED)
	var ru := ui_language=="ru"
	# History length is a primary creation choice, not hidden below portraits.
	_build_world_history_picker(form, ru)
	form.add_child(_label("ИГРОВАЯ РОЛЬ" if ru else "PLAYING ROLE",15,LIME))
	creation_role_picker = RoleChoice.picker(creation_role,ru)
	creation_role_picker.name = "MenuRolePicker"
	form.add_child(creation_role_picker)
	var role_description := _label(RoleChoice.description(creation_role,ru),15,TEXT,true)
	role_description.name = "MenuRoleDescription"
	form.add_child(role_description)
	form.add_child(_label("Роль можно изменить в профиле персонажа. Прокачка сохраняется." if ru else "You can change your role in your character profile. Mastery is retained.",14,MUTED,true))
	creation_role_picker.item_selected.connect(func(index: int):
		creation_role = str(RoleChoice.ROLES[index])
		role_description.text = RoleChoice.description(creation_role,ru))
	form.add_child(_label("ПОРТРЕТ ПЕРСОНАЖА" if ru else "CHARACTER PORTRAIT",15,LIME))
	Portraits.picker(form, creation_portrait, ru, func(index: int): creation_portrait = index, 100, Color("#ff605c"))
	var start := _button("START CAREER   →", _create_from_input, true)
	start.name = "MenuCreateConfirm"
	start.disabled = true
	form.add_child(start)
	_wire_create_validation(start)
	var back := _button("BACK TO SLOTS", _show_view.bind("SLOTS"))
	back.name = "MenuCreateBack"
	form.add_child(back)
	name_input.call_deferred("grab_focus")



func _build_birth_picker(parent: Control, accent: Color, ink: Color, muted: Color, error: Color) -> void:
	creation_birth_picker = BirthPicker.new()
	creation_birth_picker.name = "MenuBirthDate"
	parent.add_child(creation_birth_picker)
	creation_birth_picker.setup(creation_birth_date,Dates.career_start_day(creation_world_days),accent,ink,muted,error)

func _update_creation_history(days: int) -> void:
	creation_world_days=days
	if is_instance_valid(creation_birth_picker):
		creation_birth_picker.set_start_day(Dates.career_start_day(days))

func _wire_create_validation(start: Button, nickname_hint: Label = null) -> void:
	var refresh := func():
		var valid_name := SaveManager.valid_name(name_input.text)
		var birth_error := creation_birth_picker.validation_error()
		start.disabled=not valid_name or not birth_error.is_empty()
		var reason := "Никнейм должен содержать от 2 до 20 символов." if not valid_name else birth_error
		InterfaceUI.set_button_hint(start,reason)
		start.accessibility_description=reason
		if nickname_hint!=null:
			nickname_hint.text="Никнейм принят · 650 Elo" if valid_name else "2–20 символов · Стартовый рейтинг 650 Elo"
	name_input.text_changed.connect(func(_value: String): refresh.call())
	name_input.text_submitted.connect(func(_value: String):
		if not start.disabled: _create_from_input())
	creation_birth_picker.selection_changed.connect(func(value: Vector3i):
		creation_birth_date=value
		refresh.call())
	refresh.call()

func _build_world_history_picker(parent: Control, ru: bool) -> void:
	var panel := _panel(parent)
	panel.add_theme_constant_override("separation", 10)
	panel.add_child(_label("FROM FACEIT TO LEGEND    /    СИМУЛЯЦИЯ МИРА    /    03", 12, LIME))
	panel.add_child(_label("Сколько дней симулировать?" if ru else "How many days to simulate?", 26, TEXT, true))
	panel.add_child(_label("1 день — быстрый старт. Выбери больше дней для глубокой истории мира." if ru else "1 day is the quick start. Choose more days for deeper world history.", 14, MUTED, true))
	var group := ButtonGroup.new()
	var options := HFlowContainer.new()
	options.name = "MenuWorldDays"
	options.add_theme_constant_override("h_separation", 8)
	options.add_theme_constant_override("v_separation", 8)
	panel.add_child(options)
	var preview := _panel(panel)
	preview.add_child(_label("КАРЬЕРА    /    ТОЧКА СТАРТА", 12, LIME))
	var day_label := _label("", 24, TEXT, true)
	day_label.name = "MenuWorldStartDay"
	preview.add_child(day_label)
	var detail := _label("", 15, MUTED, true)
	preview.add_child(detail)
	var timeline := ProgressBar.new()
	timeline.max_value = 360
	timeline.show_percentage = false
	timeline.custom_minimum_size.y = 7
	timeline.add_theme_stylebox_override("background", _style(BG, LINE, 4))
	timeline.add_theme_stylebox_override("fill", _style(LIME, LIME, 4))
	preview.add_child(timeline)
	var names_ru := ["Минимальная история", "Быстрый старт", "Стандарт", "Месяц", "Сезон", "Полный год"]
	var names_en := ["Minimal history", "Quick start", "Standard", "Month", "Season", "Full year"]
	var refresh := func():
		day_label.text = ("Начало карьеры: день %d" if ru else "Career begins: day %d") % Dates.career_start_day(creation_world_days)
		timeline.value = creation_world_days
		var duration := ("1 день" if ru else "1 day") if creation_world_days == 1 else (("%d дней" if ru else "%d days") % creation_world_days)
		detail.text = ("До твоего появления NPC проживут %s. Твой стартовый рейтинг — 650 ELO." if ru else "NPCs will live through %s before you enter. Your starting rating is 650 ELO.") % duration
	for i in range(WorldTask.DAY_OPTIONS.size()):
		var days: int = WorldTask.DAY_OPTIONS[i]
		var button := Button.new()
		button.name = "WorldDays%d" % days
		button.custom_minimum_size = Vector2(120, 84)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = group
		button.tooltip_text = ("1 день реальной симуляции" if ru else "1 day of real simulation") if days == 1 else (("%d дней реальной симуляции" if ru else "%d days of real simulation") % days)
		button.add_theme_stylebox_override("normal", _style(BG, LINE, 10))
		button.add_theme_stylebox_override("hover", _style(Color("#39171b"), LIME, 10))
		var selected_style := _style(Color("#39171b"), LIME, 10)
		selected_style.set_border_width_all(2)
		button.add_theme_stylebox_override("pressed", selected_style)
		button.add_theme_stylebox_override("hover_pressed", selected_style)
		options.add_child(button)
		var stack := VBoxContainer.new()
		button.add_child(stack)
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.offset_left = 10
		stack.offset_right = -10
		stack.offset_top = 8
		stack.offset_bottom = -8
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", 3)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Keep the entire tile clickable; the labels are decorative.
		var number := _label(("1 день" if ru else "1 day") if days == 1 else (("%d дней" if ru else "%d days") % days), 24, TEXT)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(number)
		var name_label := _label(names_ru[i] if ru else names_en[i], 13, MUTED, true)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(name_label)
		InterfaceUI.fit_anchored_button(button,stack,Vector2(20,16),true)
		button.set_pressed_no_signal(days == creation_world_days)
		number.add_theme_color_override("font_color", LIME if button.button_pressed else TEXT)
		button.toggled.connect(func(active: bool):
			number.add_theme_color_override("font_color", LIME if active else TEXT))
		button.pressed.connect(func():
			_update_creation_history(days)
			refresh.call())
	refresh.call()
	panel.add_child(_label("90 и 360 дней требуют больше времени и места на диске." if ru else "90 and 360 days require more time and disk space.", 14, MUTED, true))


func _loading_text(ru: String, _en: String) -> String:
	return ru


func _show_loading(nickname: String, new_world: bool) -> void:
	_hide_loading()
	loading_route_active=not new_world
	loading_route_step=0
	loading_route_detail=""
	loading_route_sample_at=0
	loading_started = Time.get_ticks_msec()
	loading_phase_started = loading_started
	loading_phase_key = ""
	loading_sample_at = 0
	loading_live_started = 0
	loading_live_done = 0
	loading_live_total = 0
	loading_live_rounds = 0
	loading_compute = null
	loading_phase_elapsed = null
	loading_last = {}
	loading_target = 0.0
	loading_steps.clear()
	var overlay := ColorRect.new()
	overlay.name = "WorldLoadingOverlay"
	overlay.color = BG
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100
	add_child(overlay)
	loading_overlay = overlay
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	center.add_child(margin)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = minf(680.0, maxf(260.0, size.x - 72.0))
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	var loading_brand := GameBrand.view(Vector2(0,104),false,"LoadingBrand")
	loading_brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(loading_brand)
	column.add_child(_label("СИМУЛЯЦИЯ МИРА" if new_world else "ВОССТАНОВЛЕНИЕ СОХРАНЕНИЯ",16,LIME))
	column.add_child(_label("СОЗДАНИЕ МИРА" if new_world else "ЗАГРУЗКА КАРЬЕРЫ", 36, TEXT, true))
	if not nickname.is_empty():
		column.add_child(_label("Карьера" + " / " + nickname, 17, MUTED, true))
	var panel := _panel(column)
	panel.add_theme_constant_override("separation", 12)
	loading_stage = _label("", 19, TEXT, true)
	loading_stage.name = "GenerationStage"
	panel.add_child(loading_stage)
	loading_percent = _label("0%", 32, LIME)
	loading_percent.name = "GenerationPercent"
	loading_percent.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(loading_percent)
	loading_bar = ProgressBar.new()
	loading_bar.name = "GenerationProgress"
	loading_bar.min_value = 0
	loading_bar.max_value = 100
	loading_bar.step = 0.0
	loading_bar.show_percentage = false
	loading_bar.custom_minimum_size.y = 14
	loading_bar.add_theme_stylebox_override("background", _style(Color("#281316"), LINE, 5))
	loading_bar.add_theme_stylebox_override("fill", _style(LIME, LIME, 5))
	panel.add_child(loading_bar)
	loading_counts = _label("", 15, MUTED, true)
	loading_counts.name = "GenerationCounts"
	loading_counts.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(loading_counts)
	loading_elapsed = _label("", 14, MUTED)
	panel.add_child(loading_elapsed)
	if new_world:
		loading_compute = _label("Подготовка вычислителей… · F3: CPU / GPU / ОЗУ",13,MUTED,true)
		loading_compute.name="GenerationCompute"
		panel.add_child(loading_compute)
	if new_world:
		var step_panel := _panel(column)
		for line in ["01  Игроки и аккаунты", "02  Жизнь мира · %d игровых дней" % creation_world_days, "03  Архив завершённых матчей", "04  Проверка истории и сохранение", "05  Подготовка интерфейса"]:
			var step := _label(line, 15, MUTED, true)
			step_panel.add_child(step)
			loading_steps.append(step)
		column.add_child(_label("Каждый матч рассчитывается движком. Новый сейв будет записан после проверки истории.", 14, MUTED, true))
	_update_loading({"stage":"population" if new_world else "slot_check"})
	# The opaque loading background keeps blocking input immediately.
	if animate_pages: Motion.reveal(column,0.15,0.82)


# A phase number is not an estimate of total time. Never pretend that an
# unmeasured disk read, script compile or migration is almost finished.
func _loading_phase(key: String,title: String,detail: String,caption: String="В процессе") -> void:
	if not is_instance_valid(loading_overlay): return
	if loading_phase_key!=key:
		if loading_route_active: restore_bytes_progress.emit(0,0)
		var now := Time.get_ticks_msec()
		if not loading_phase_key.is_empty(): print("CAREER LOAD | ",loading_phase_key," | ",now-loading_phase_started," ms")
		loading_phase_key=key
		loading_phase_started=now
	if loading_stage.text!=title: loading_stage.text=title
	if loading_route_active:
		var detail_changed:=loading_route_detail!=detail
		loading_route_detail=detail
		if (detail_changed or key not in ["slot_verify","slot_import","startup_0"]) and loading_counts.text!=detail: loading_counts.text=detail
		var step:=0
		if key=="compile": step=1
		elif key=="scene": step=2
		elif key.begins_with("startup_"): step=3+clampi(int(key.trim_prefix("startup_")),0,10)
		loading_route_step=maxi(loading_route_step,step)
		if loading_bar.indeterminate: loading_bar.indeterminate=false
		var completed:=float(loading_route_step)*100.0/14.0
		if not is_equal_approx(loading_bar.value,completed): loading_bar.value=completed
		loading_target=completed
		var progress_caption:="%d / 14"%loading_route_step
		if loading_percent.text!=progress_caption: loading_percent.text=progress_caption
	else:
		if not loading_bar.indeterminate: loading_bar.indeterminate=true
		if loading_percent.text!=caption: loading_percent.text=caption
		if loading_counts.text!=detail: loading_counts.text=detail

func _update_loading(data: Dictionary) -> void:
	if not is_instance_valid(loading_overlay):
		return
	var stage := str(data.get("stage", "population"))
	var done := int(data.get("done", loading_last.get("done", 0)))
	var total := int(data.get("total", loading_last.get("total", 0)))
	var rounds := int(data.get("rounds", loading_last.get("rounds", 0)))
	var snapshot := {"stage": stage, "done": done, "total": total, "rounds": rounds}
	if snapshot==loading_last: return
	loading_last = snapshot
	if stage=="slot_check":
		_loading_phase("slot_check","Проверка выбранного сохранения…","Чтение и проверка файла. Время зависит от размера карьеры.")
		return
	if stage=="enter":
		_loading_phase("enter","Подготовка карьеры…","Проверка модулей и восстановление игрового мира.")
		return
	if stage=="ready":
		if not loading_phase_key.is_empty(): print("CAREER LOAD | ",loading_phase_key," | ",Time.get_ticks_msec()-loading_phase_started," ms")
		print("CAREER LOAD | total | ",Time.get_ticks_msec()-loading_started," ms")
		loading_phase_key="ready"
		loading_phase_started=Time.get_ticks_msec()
		loading_bar.indeterminate=false
		loading_bar.value=100.0
		loading_target=100.0
		loading_percent.text="14 / 14" if loading_route_active else "100%"
		loading_stage.text="Карьера готова"
		loading_counts.text="Все стадии загрузки завершены."
		return
	if stage in ["live_minutes","live_history"]:
		if loading_live_started==0: loading_live_started=Time.get_ticks_msec()
		var unit := 1440 if stage=="live_history" else 1
		loading_live_total=total*unit
		loading_live_done=maxi(loading_live_done,done*unit)
		loading_live_rounds=maxi(loading_live_rounds,rounds)
	var fraction := clampf(float(done) / maxf(1.0, total), 0.0, 1.0)
	var progress := 2.0
	var active := 0
	var text := "Создание персонажей и рейтингов"
	match stage:
		"accounts":
			progress = 5
			text = "Создание команд и аккаунтов"
		"aim_history":
			progress = 5 + floori(4.0*fraction)
			active = 1
			text = "Симуляция предыстории AIM HUB"
		"live_history", "live_minutes":
			progress = 10.0 + 78.0 * fraction
			active = 1
			text = "Симуляция жизни NPC · FACEIT, тренировки, турниры"
		"main_matches", "aliases":
			progress = 10 + floori(78.0 * fraction)
			active = 1 if stage == "main_matches" else 2
			text = "Симуляция основных матчей FACEIT" if active == 1 else "Симуляция дополнительных аккаунтов"
		"archive":
			progress = 88.0 + 4.0*fraction
			active = 2
			text = "Сбор и проверка архива матчей"
		"validate":
			progress = 94
			active = 3
			text = "Проверка архива и состояния мира"
		"save":
			progress = 96
			active = 3
			text = "Запись нового сохранения"
		"failed":
			text = "Не удалось создать мир"
	loading_stage.text = text
	# Only real completed work raises the target. Presentation catches up
	# smoothly in _process rather than jumping directly to the new value.
	loading_target = maxf(loading_target,progress)
	if stage=="live_minutes":
		var completed_days := floori(float(done)/1440.0)
		var total_days := ceili(float(total)/1440.0)
		var within_day := done%1440
		loading_counts.text = "Дни: %d / %d · +%02d:%02d · Раунды: %d" % [completed_days,total_days,floori(float(within_day)/60.0),within_day%60,rounds]
	elif stage in ["aim_history","live_history"]:
		loading_counts.text = "Дни: %d / %d    •    Раунды: %d" % [done,total,rounds]
	else:
		loading_counts.text = "Матчи: %d / %d    •    Раунды: %d" % [done, total, rounds] if total > 0 else "Подготовка данных…"
	for i in range(loading_steps.size()):
		loading_steps[i].add_theme_color_override("font_color", LIME if i <= active else MUTED)


func _process(delta: float) -> void:
	if not is_instance_valid(loading_overlay): return
	if not loading_bar.indeterminate and not loading_route_active:
		var gap := maxf(0.0,loading_target-loading_bar.value)
		if gap>0.0:
			# Bound movement even after a stalled frame; never invent progress.
			var rate := clampf(gap*5.0,12.0,80.0)
			loading_bar.value = move_toward(loading_bar.value,loading_target,rate*minf(delta,0.1))
		var caption := "%d%%"%floori(loading_bar.value)
		if loading_percent.text!=caption: loading_percent.text=caption
	var seconds := maxi(0, floori(float(Time.get_ticks_msec() - loading_started) / 1000.0))
	var elapsed := "Прошло: %02d:%02d" % [floori(float(seconds) / 60.0), seconds % 60]
	if loading_bar.indeterminate or (loading_route_active and loading_phase_key!="ready"):
		var phase_seconds:=maxi(0,floori(float(Time.get_ticks_msec()-loading_phase_started)/1000.0))
		var phase_time:="Текущий этап: %02d:%02d"%[floori(float(phase_seconds)/60.0),phase_seconds%60]
		if is_instance_valid(loading_phase_elapsed):
			if loading_phase_elapsed.text!=phase_time: loading_phase_elapsed.text=phase_time
		else: elapsed+="  ·  "+phase_time
	elif is_instance_valid(loading_phase_elapsed):
		if not loading_phase_elapsed.text.is_empty(): loading_phase_elapsed.text=""
	if loading_elapsed.text!=elapsed: loading_elapsed.text=elapsed
	if loading_route_active and loading_phase_key in ["slot_verify","slot_import","startup_0"] and Time.get_ticks_msec()>=loading_route_sample_at:
		loading_route_sample_at=Time.get_ticks_msec()+100
		var progress:=SaveManager.load_progress()
		var phase:=str(progress.get("stage",""))
		var done:=int(progress.get("done",0))
		var total:=int(progress.get("total",0))
		var phases: Dictionary={"verify":"Проверка контрольной суммы","recovery":"Чтение резервной копии","decode":"Распаковка данных","sections":"Распаковка и чтение разделов","json":"Разбор JSON","handover":"Передача проверенного сохранения","backups":"Защита резервных копий","migrate":"Миграция истории матчей","normalize":"Восстановление данных и NPC","repair":"Восстановление статистики и индексов","history":"Проверка архива истории","checkpoint":"Запись проверенного сохранения","retention":"Проверка резервных копий","legacy":"Импорт старого сохранения"}
		restore_bytes_progress.emit(done,total)
		var detail:=str(phases.get(phase,loading_route_detail))
		if total>0:
			detail+=" · %d%% (%.1f / %.1f МиБ без сжатия)"%[mini(100,floori(float(done)*100.0/float(total))),float(done)/1048576.0,float(total)/1048576.0]
		if loading_counts.text!=detail: loading_counts.text=detail
	if generation_task!=null and is_instance_valid(loading_compute) and Time.get_ticks_msec()>=loading_sample_at:
		loading_sample_at=Time.get_ticks_msec()+500
		var stats := WorldTask.compute_metrics()
		var native_ready := ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_exists(&"NRNativeRoundV1")
		var line := "CPU MAX · %s · пул %d/%d · пик %d" % ["C++ доступен" if native_ready else "GDScript",int(stats["assigned"]),int(stats["capacity"]),int(stats["peak"])]
		if loading_live_started>0 and str(loading_last.get("stage","")) in ["live_minutes","live_history"]:
			var live_seconds := maxf(0.001,float(Time.get_ticks_msec()-loading_live_started)/1000.0)
			if live_seconds>=5.0 and loading_live_done>0:
				var left := maxi(0,ceili(live_seconds*float(maxi(0,loading_live_total-loading_live_done))/float(loading_live_done)))
				line += "\n%.1f раундов/с (завершённые матчи) · ~%02d:%02d до конца симуляции" % [float(loading_live_rounds)/live_seconds,floori(float(left)/60.0),left%60]
		line += "\nF3: CPU / GPU / ОЗУ"
		if loading_compute.text!=line: loading_compute.text=line


func _hide_loading() -> void:
	if is_instance_valid(loading_overlay):
		# Stop intercepting clicks immediately; deletion is deferred by Godot.
		loading_overlay.hide()
		loading_overlay.queue_free()
	loading_overlay = null
	loading_compute = null
	loading_phase_elapsed = null
	loading_steps.clear()


func _exit_tree() -> void:
	if directory_migration_worker!=null and directory_migration_worker.is_started():
		directory_migration_worker.wait_to_finish()
		directory_migration_worker=null
	# Do not free a live Thread or its private career if the application closes.
	if generation_task != null:
		generation_task.request_cancel()
		generation_task.join()
		generation_task = null
	if startup_capture != null:
		_stop_startup_capture()


func _create_from_input() -> void:
	if transitioning or not is_instance_valid(name_input):
		return
	var nickname := name_input.text.strip_edges()
	var slot := selected_slot
	var world_days := creation_world_days
	if CreationBirth.resolved_day(creation_birth_date,Dates.career_start_day(world_days))==Dates.INVALID_DAY:
		return
	var fresh: Dictionary = SaveManager.prepare_new_slot(slot,nickname,RoleChoice.selected(creation_role_picker,creation_role),creation_birth_date,world_days)
	if fresh.is_empty():
		status = "Не удалось создать карьеру. Проверьте имя и слот."
		_show_view("CREATE")
		return
	fresh[Portraits.FIELD] = creation_portrait
	transitioning = true
	_begin_startup_capture()
	_show_loading(nickname, true)
	await get_tree().process_frame
	await get_tree().process_frame
	if _menu_closing: return
	var dependency_errors := _career_compile_diagnostic(true)
	if not dependency_errors.is_empty():
		_load_failed("Не удалось скомпилировать модули карьеры. " + dependency_errors + _recent_script_error())
		return
	var world := load("res://scripts/faceit_world.gd") as Script
	if world == null or not world.can_instantiate():
		_load_failed("Не удалось загрузить модуль игрового мира." + _career_compile_diagnostic())
		return
	generation_task = WorldTask.new()
	if generation_task.start(world, fresh, world_days) != OK:
		generation_task = null
		_load_failed("Не удалось начать создание мира.")
		return
	# The worker owns the dictionary after successful start.
	fresh={}
	# Poll only the immutable progress snapshot. No shared career reads here.
	while generation_task.running():
		_update_loading(generation_task.progress())
		await get_tree().process_frame
	_update_loading(generation_task.progress())
	var generated := generation_task.join()
	generation_task = null
	if _menu_closing: return
	if generated.is_empty():
		_load_failed("Не удалось создать начальную историю матчей.")
		return
	_update_loading({"stage": "save", "done": int(generated["world_prehistory"]["match_count"]), "total": int(generated["world_prehistory"]["match_count"]), "rounds": int(generated["world_prehistory"]["rounds"])})
	if is_instance_valid(loading_compute): loading_compute.text="Симуляция завершена · запись проверенного мира\nF3: CPU / GPU / ОЗУ"
	await get_tree().process_frame
	await get_tree().process_frame
	if _menu_closing: return
	var created := await SaveManager.commit_new_slot_cooperative(slot, generated)
	generated={}
	if _menu_closing: return
	var creation_error := _stop_startup_capture()
	transitioning = false
	if not created:
		_hide_loading()
		status = "Не удалось записать сохранение. Проверьте свободное место."
		if not creation_error.is_empty():
			status += "\n" + creation_error.left(1400)
		_show_view("CREATE")
		return
	status = ""
	_enter_game()


func _open_slot(slot: int) -> void:
	if transitioning or not menu_boot_complete:
		return
	# A click immediately opens the loading screen; only this slot is decoded.
	transitioning = true
	_show_loading("", false)
	_update_loading({"stage":"slot_check"})
	await get_tree().process_frame
	await get_tree().process_frame
	if _slot_preview_running:
		_loading_phase("slot_wait","Ожидание завершения чтения…","Дожидаемся текущей дисковой операции, чтобы не читать два сохранения одновременно.")
	await _await_slot_preview()
	if _menu_closing: return
	if slot==1 and SaveManager._has_unimported_legacy():
		_loading_phase("slot_import","Перенос старого сохранения…","Сохранение исходных файлов перед импортом.")
		await get_tree().process_frame
		await get_tree().process_frame
		if _menu_closing: return
		await SaveManager.migrate_legacy_cooperative()
		if _menu_closing: return
	_loading_phase("slot_verify","Чтение сохранения…","Распаковка и проверка файла в отдельном потоке. Повторно читать его при входе не нужно.")
	# Overlap the read-only scene resource with the independent slot worker.
	# The scene is never instantiated until the checked slot is accepted.
	_begin_startup_capture()
	var requested := ResourceLoader.load_threaded_request(MainScene,"PackedScene")==OK
	var opened := await SaveManager.open_slot_for_load(slot)
	var prepared: PackedScene
	if requested and is_inside_tree():
		if opened and not _menu_closing:
			_loading_phase("compile","Подготовка игровых модулей…","Проверка ресурсов сцены карьеры.")
		var state := ResourceLoader.load_threaded_get_status(MainScene)
		while state==ResourceLoader.THREAD_LOAD_IN_PROGRESS and not _menu_closing:
			await get_tree().process_frame
			state=ResourceLoader.load_threaded_get_status(MainScene)
		# Consume our request even on a rejected slot. Failed preparation
		# falls back to the existing loader and its full diagnostics.
		if state in [ResourceLoader.THREAD_LOAD_LOADED,ResourceLoader.THREAD_LOAD_FAILED]:
			prepared=ResourceLoader.load_threaded_get(MainScene) as PackedScene
	if _menu_closing or not is_inside_tree():
		if opened: SaveManager.leave_slot()
		return
	if not opened:
		_stop_startup_capture()
		transitioning = false
		_hide_loading()
		status = "Не удалось загрузить этот слот. Исходные файлы сохранены."
		_show_view("SLOTS")
		return
	transitioning = false
	status = ""
	_enter_game(prepared)


func _enter_game(prepared: PackedScene = null) -> void:
	if transitioning:
		return
	transitioning = true
	if startup_capture==null: _begin_startup_capture()
	if not is_instance_valid(loading_overlay):
		_show_loading("", false)
	_update_loading({"stage": "enter"})
	# Keep the menu visible until the new scene proves that it initialized.
	_finish_enter_game.call_deferred(prepared)


func _finish_enter_game(prepared: PackedScene = null) -> void:
	await get_tree().process_frame
	# Give the loading label an actual draw before blocking resource compilation.
	await get_tree().process_frame
	if _menu_closing: return
	# Production build-only already compiles every script. Normal startup
	# loads just the scene dependency graph, not every unrelated feature.
	# Keep exhaustive diagnostics on the error path.
	_loading_phase("scene","Загрузка сцены карьеры…","Подготовка ресурсов в отдельном потоке.")
	var packed: PackedScene = prepared
	if packed==null:
		var request:=ResourceLoader.load_threaded_request(MainScene,"PackedScene")
		if request==OK or request==ERR_BUSY:
			var state:=ResourceLoader.load_threaded_get_status(MainScene)
			while state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if _menu_closing: return
				await get_tree().process_frame
				state=ResourceLoader.load_threaded_get_status(MainScene)
			if state==ResourceLoader.THREAD_LOAD_LOADED:
				packed=ResourceLoader.load_threaded_get(MainScene) as PackedScene
		else:
			await get_tree().process_frame
			if _menu_closing: return
			packed=ResourceLoader.load(MainScene) as PackedScene
	if _menu_closing: return
	if packed == null or not packed.can_instantiate():
		_load_failed("Не удалось загрузить сцену карьеры. " + _career_compile_diagnostic() + _recent_script_error())
		return
	var node := packed.instantiate()
	var candidate := node as Control
	if candidate == null:
		if is_instance_valid(node):
			node.free()
		_load_failed("Не удалось создать сцену карьеры. " + _recent_script_error())
		return
	var script: Script = candidate.get_script()
	if script == null or not script.can_instantiate():
		candidate.free()
		_load_failed("Не удалось скомпилировать модуль карьеры. " + _career_compile_diagnostic() + _recent_script_error())
		return
	var tree := get_tree()
	# A rejected candidate must not leave the menu at a different UI scale.
	var previous_scale := get_window().content_scale_factor
	candidate.hide()
	candidate.set("preferences_path", preferences_path)
	candidate.set("settings_path",settings_path)
	_loading_phase("startup_0","Чтение и восстановление сохранения…","Декодирование данных, проверка и необходимые миграции.","Этап 1 / 11")
	tree.root.add_child(candidate)
	# _ready now yields during the staged career initialization. A single
	# process frame is not a completion signal; keep the menu until ready.
	# This is a no-progress watchdog, not a 120-second limit on a valid
	# large career. A long blocking migration may complete between frames;
	# observe its new stage before judging the timeout.
	var previous_step := -1
	var deadline := Time.get_ticks_msec()+120000
	while is_instance_valid(candidate) and not bool(candidate.get("startup_complete")):
		if _menu_closing: return
		if bool(candidate.get("startup_finished")): break
		var step := clampi(int(candidate.get("startup_progress")),0,10)
		if step!=previous_step:
			previous_step=step
			_show_career_startup_phase(step)
			deadline=Time.get_ticks_msec()+120000
		elif Time.get_ticks_msec()>=deadline:
			# An active verified disk transaction must join before abandoning its scene.
			if SaveManager.restore_in_progress(): deadline=Time.get_ticks_msec()+120000
			else: break
		await tree.process_frame
	if not is_instance_valid(candidate):
		get_window().content_scale_factor = previous_scale
		_load_failed("Сцена карьеры исчезла во время загрузки." + _recent_script_error())
		return
	if not bool(candidate.get("startup_complete")):
		var stage := str(candidate.get("startup_stage"))
		candidate.queue_free()
		get_window().content_scale_factor = previous_scale
		_load_failed("Загрузка карьеры остановлена: " + _t(stage) + _recent_script_error())
		return
	_stop_startup_capture()
	var health: Node = get_node_or_null("/root/StartupHealth")
	if health != null:
		health.call("mark","Career ready")
	_update_loading({"stage": "ready"})
	# For both existing and newly generated careers, show real completion rather than
	# removing the overlay in the same frame as the final progress update.
	if is_instance_valid(loading_overlay) and not loading_bar.indeterminate:
		while loading_bar.value<100.0:
			if _menu_closing: return
			await tree.process_frame
	await tree.process_frame
	if _menu_closing: return
	candidate.show()
	tree.current_scene = candidate
	hide()
	queue_free()


func _recent_script_error() -> String:
	var path := "user://logs/godot.log"
	if not FileAccess.file_exists(path):
		return ""
	var log := FileAccess.open(path, FileAccess.READ)
	if log == null:
		return ""
	var offset := startup_log_offset if startup_log_offset <= log.get_length() else 0
	log.seek(maxi(offset, log.get_length() - 131072))
	var lines := log.get_as_text().split("\n")
	log.close()
	var candidates: Array[int] = []
	for i in range(lines.size()):
		var entry := str(lines[i])
		if entry.contains("Parse Error:") or entry.contains("Compile Error:") or entry.contains("Parser Error:"):
			candidates.append(i)
	for i in range(lines.size() - 1, -1, -1):
		if str(lines[i]).contains("SCRIPT ERROR:") and not candidates.has(i):
			candidates.append(i)
	for i in candidates:
		var line := str(lines[i]).strip_edges()
		if not line.is_empty():
			var detail := line
			for j in range(i + 1, mini(i + 4, lines.size())):
				if str(lines[j]).contains(".gd:") or str(lines[j]).contains(".gd") and str(lines[j]).contains("at:"):
					detail += " " + str(lines[j]).strip_edges()
					break
			return "\n" + detail.left(360)
	return ""


func _show_career_startup_phase(step: int) -> void:
	var titles:=["Чтение и восстановление сохранения…","Восстановление ролей…","Загрузка мира FACEIT…","Восстановление активных матчей…","Социальные связи и очереди…","Восстановление сезона FACEIT…","Профессиональные контракты…","Финансы и сообщения NPC…","Календарь турниров и история…","Подготовка интерфейса…","Построение главного экрана…"]
	_loading_phase("startup_%d"%step,titles[step],"Время загрузки зависит от объёма данных карьеры.","Этап %d / %d"%[step+1,titles.size()])

# Keep the existing preflight's exact validation coverage. Yield between
# resources so the user sees measured file counts, not a fictional ETA.
func _career_compile_cooperative(keepalive: Array[Script]) -> String:
	var directory:=DirAccess.open("res://scripts")
	var paths:=PackedStringArray()
	if directory!=null:
		for file in directory.get_files():
			if file.ends_with(".gd") and file!="main_menu.gd": paths.append(file)
	var failed:=PackedStringArray()
	var checked:=0
	var slice_started:=Time.get_ticks_msec()
	_loading_phase("compile","Проверка игровых модулей…","Проверено файлов: 0 / %d"%paths.size())
	await get_tree().process_frame
	await get_tree().process_frame
	for file in paths:
		if _menu_closing: return ""
		var dependency:=ResourceLoader.load("res://scripts/"+file,"Script") as Script
		if dependency==null or not dependency.can_instantiate(): failed.append(file)
		else: keepalive.append(dependency)
		checked+=1
		if Time.get_ticks_msec()-slice_started>=12:
			_loading_phase("compile","Проверка игровых модулей…","Проверено файлов: %d / %d"%[checked,paths.size()])
			await get_tree().process_frame
			slice_started=Time.get_ticks_msec()
	_loading_phase("compile","Проверка игровых модулей…","Проверено файлов: %d / %d"%[checked,paths.size()])
	return "" if failed.is_empty() else "Check Godot output. Affected scripts: "+", ".join(failed)

func _career_compile_diagnostic(only_failures: bool = false) -> String:
	# Report the actual failing dependency paths, rather than suggesting that a save is damaged.
	var failed := PackedStringArray()
	var directory := DirAccess.open("res://scripts")
	if directory != null:
		for file in directory.get_files():
			if not file.ends_with(".gd") or file == "main_menu.gd":
				continue
			var path := "res://scripts/" + file
			var dependency := ResourceLoader.load(path, "Script") as Script
			if dependency == null or not dependency.can_instantiate():
				failed.append(file)
	if failed.is_empty():
		return "" if only_failures else "Check Godot output for the first SCRIPT ERROR."
	return "Check Godot output. Affected scripts: " + ", ".join(failed)


func _begin_startup_capture() -> void:
	var log := FileAccess.open("user://logs/godot.log",FileAccess.READ)
	startup_log_offset = log.get_length() if log != null else 0
	if log != null:
		log.close()
	startup_capture = StartupErrorCapture.new()
	OS.add_logger(startup_capture)


func _stop_startup_capture() -> String:
	if startup_capture == null:
		return ""
	var detail: String = startup_capture.call("details")
	OS.remove_logger(startup_capture)
	startup_capture = null
	return detail


func _load_failed(reason: String) -> void:
	var original_error := _stop_startup_capture()
	var health: Node = get_node_or_null("/root/StartupHealth")
	if health != null:
		health.call("mark","Career failed: "+reason.left(250))
	if not original_error.is_empty():
		reason += "\n" + original_error.left(1400)
	transitioning = false
	_hide_loading()
	SaveManager.leave_slot()
	status = "ОШИБКА ЗАГРУЗКИ: " + reason + "\nФайлы карьеры сохранены.\n" + BuildInfo.diagnostic()
	push_error(status)
	_show_view("SLOTS")


func _confirm(title: String, message: String, action: Callable) -> void:
	if is_instance_valid(get_node_or_null("MenuConfirmation")): return
	var dialog := preload("res://scripts/career_modal.gd").new()
	dialog.name="MenuConfirmation"
	dialog.destructive=title=="DELETE CAREER?"
	dialog.eyebrow_text="КАРЬЕРА / УДАЛЕНИЕ" if dialog.destructive else "ИГРА / ЗАВЕРШЕНИЕ СЕССИИ"
	dialog.heading_text=_t(title)
	dialog.message_text=_t(message)
	dialog.accept_text="Удалить карьеру" if dialog.destructive else "Выйти из игры"
	dialog.cancel_text="Отмена"
	dialog.confirmed.connect(func():
		dialog.queue_free()
		action.call())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()


func _delete_prompt(slot: int) -> void:
	if transitioning:
		return
	_confirm("DELETE CAREER?", "Удалить слот %02d и его резервную копию? Это действие нельзя отменить." % slot, _delete_slot.bind(slot))


func _delete_slot(slot: int) -> void:
	if transitioning: return
	transitioning=true
	await _await_slot_preview()
	if _menu_closing: return
	transitioning=false
	status = "Карьера удалена." if SaveManager.delete_slot(slot) else "Не удалось удалить слот."
	_show_view("SLOTS")


# Stop private unfinished generation; never abandon a checkpoint being written.
func prepare_close() -> bool:
	_menu_closing = true
	transitioning = true
	get_tree().root.gui_disable_input = true
	if generation_task != null:
		generation_task.request_cancel()
		if is_instance_valid(loading_stage): loading_stage.text = "Отмена создания мира…"
		while generation_task != null and generation_task.running():
			await get_tree().process_frame
	await _await_slot_preview()
	if SaveManager.slot_scan_running():
		if is_instance_valid(loading_stage): loading_stage.text = "Завершение проверки сохранения…"
		while SaveManager.slot_scan_running():
			await get_tree().process_frame
	while SaveManager.restore_in_progress():
		if is_instance_valid(loading_stage): loading_stage.text="Завершение восстановления сохранения…"
		await get_tree().process_frame
	await SaveManager.flush_queued_saves()
	return true

func _quit_safely() -> void:
	var music := get_node_or_null("/root/Soundtrack")
	if is_instance_valid(music) and music.has_method("request_quit"):
		music.call("request_quit")
	else:
		get_tree().quit()

func _quit_prompt() -> void:
	if transitioning:
		return
	_confirm("ВЫЙТИ ИЗ ИГРЫ?", "Выйти из игры? Прогресс карьеры хранится на этом компьютере.", _quit_safely)


func _option(parent: Control, title: String, choices: Array, selected: int) -> OptionButton:
	parent.add_child(_label(title, 15, MUTED))
	var option := OptionButton.new()
	option.custom_minimum_size.y = 31
	option.add_theme_font_size_override("font_size", 14)
	for choice in choices:
		option.add_item(_t(str(choice)))
	option.select(selected)
	parent.add_child(option)
	return option


func _build_settings() -> void:
	_header("03 / НАСТРОЙКИ", "Настройки игры", "Экран, частота кадров и громкость. Настройки общие для всех трёх карьер.")
	var panel := _panel(content)
	var columns := HFlowContainer.new()
	columns.add_theme_constant_override("h_separation",16)
	columns.add_theme_constant_override("v_separation",12)
	panel.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.custom_minimum_size.x = 230
	left.add_theme_constant_override("separation", 12)
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 230
	right.add_theme_constant_override("separation", 12)
	columns.add_child(right)
	left.add_child(_label("DISPLAY", 18, LIME))
	display_options = _option(left, "Window mode", ["Windowed", "Maximized", "Fullscreen"], int(settings_values["mode"]))
	var resolutions: Array = []
	for resolution in Settings.RESOLUTIONS:
		resolutions.append("%d × %d" % [resolution.x, resolution.y])
	resolution_options = _option(left, "Windowed resolution", resolutions, int(settings_values["resolution"]))
	resolution_options.disabled = int(settings_values["mode"]) != 0
	display_options.item_selected.connect(func(index: int) -> void: resolution_options.disabled = index != 0)
	right.add_child(_label("PERFORMANCE / AUDIO", 18, LIME))
	fps_options = _option(right, "FPS limit", ["60", "120", "144", "240", "Unlimited"], int(settings_values["fps"]))
	vsync_toggle = CheckButton.new()
	vsync_toggle.text = _t("Vertical sync")
	vsync_toggle.button_pressed = bool(settings_values["vsync"])
	right.add_child(vsync_toggle)
	var volume_label := _label(_t("Master volume · %d%%") % int(settings_values["volume"]), 15, MUTED)
	right.add_child(volume_label)
	volume_slider = HSlider.new()
	volume_slider.max_value = 100
	volume_slider.step = 1
	volume_slider.value = float(settings_values["volume"])
	volume_slider.custom_minimum_size.y = 26
	volume_slider.value_changed.connect(func(value: float) -> void: volume_label.text = _t("Master volume · %d%%") % roundi(value))
	right.add_child(volume_slider)
	panel.add_child(_label("Resolution applies in windowed mode. Fullscreen uses the desktop resolution. VSync may cap FPS to your display refresh rate.", 14, MUTED, true))
	panel.add_child(_label("ИНТЕРФЕЙС", 18, LIME))
	panel.add_child(_label("Масштаб интерфейса · " + InterfaceUI.SCALE_LABELS[0], 16, MUTED))
	animation_toggle = CheckButton.new()
	animation_toggle.text = _t("PAGE ANIMATIONS")
	animation_toggle.button_pressed = animate_pages
	panel.add_child(animation_toggle)
	var apply := _button("APPLY & SAVE", _apply_settings, true)
	apply.name = "MenuApplySettings"
	panel.add_child(apply)
	var defaults := _button("RESTORE DEFAULTS", _restore_defaults)
	defaults.name = "MenuRestoreDefaults"
	panel.add_child(defaults)
	var music_panel := _panel(content)
	var music_ui := MusicUI.new()
	music_ui.language = ui_language
	music_panel.add_child(music_ui)


func _apply_settings(autosave_minutes: int=-1) -> void:
	var chosen: Variant=autosave_minutes if Settings.valid_autosave_interval(autosave_minutes) else settings_values.get(Settings.AUTOSAVE_INTERVAL_KEY)
	var values := {"mode": display_options.selected, "resolution": resolution_options.selected, "fps": fps_options.selected, "vsync": vsync_toggle.button_pressed, "volume": roundi(volume_slider.value),
		Settings.AUTOSAVE_INTERVAL_KEY:Settings.normalize_autosave_interval(chosen)}
	if not Settings.save_settings(values, settings_path):
		status = "Не удалось сохранить настройки."
		_show_view("SETTINGS")
		return
	settings_values = values
	Settings.apply(settings_values)
	var language := "ru"
	var scale := InterfaceUI.SCALE_DEFAULT
	var animations := animation_toggle.button_pressed
	if InterfaceUI.save_preferences(language, scale, animations, preferences_path) != OK:
		status = "Не удалось сохранить настройки."
		_show_view("SETTINGS")
		return
	ui_language = language
	ui_scale = scale
	animate_pages = animations
	get_window().content_scale_factor = ui_scale
	status = "Настройки сохранены."
	for child in get_children():
		if child is ScrollContainer:
			remove_child(child)
			child.queue_free()
	nav.clear()
	_build_shell()
	_show_view("SETTINGS")


func _restore_defaults() -> void:
	settings_values = Settings.defaults()
	status = "Выбраны настройки по умолчанию. Нажми «Применить и сохранить»."
	_show_view("SETTINGS")
	animation_toggle.set_pressed_no_signal(true)


func _build_about() -> void:
	_header("04 / ОБ ИГРЕ", "Путь в профессиональный киберспорт", "Одиночный симулятор карьеры киберспортсмена.")
	var panel := _panel(content)
	panel.add_child(_label("CAREER LOOP", 18, LIME))
	panel.add_child(_label("Develop your skills, climb the simulated FACEIT leaderboard, earn trials and join professional teams.", 19, TEXT, true))
	panel.add_child(_label("All opponents and teams are simulated. No live FACEIT account, server or internet connection is required.", 16, MUTED, true))
	panel.add_child(_label("Your saves are stored locally in the Godot user data folder.", 16, MUTED, true))


func _t(value: String) -> String:
	return InterfaceUI.translate(value, ui_language)


# Resolution-independent, original vector art. No external asset or runtime download.
class HeroArt extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var accent := Color("#c4f447")
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0b1420"))
		for j in range(1, 10):
			var x := w * float(j) / 10.0
			draw_line(Vector2(x, 0), Vector2(x, h), Color("#182838"), 1.0)
		for j in range(1, 7):
			var y := h * float(j) / 7.0
			draw_line(Vector2(0, y), Vector2(w, y), Color("#182838"), 1.0)
		var center := Vector2(w * 0.53, h * 0.46)
		var r := minf(w, h) * 0.32
		draw_circle(center, r * 1.20, Color(0.42, 0.62, 0.25, 0.06))
		draw_arc(center, r * 1.12, 0.0, TAU, 72, Color("#304154"), 1.0, true)
		draw_arc(center, r * 0.87, -PI * 0.88, PI * 0.35, 48, accent, 3.0, true)
		draw_arc(center, r * 0.68, PI * 0.15, PI * 1.50, 48, Color("#426754"), 2.0, true)
		var shape := PackedVector2Array([center + Vector2(-0.49, 0.53) * r, center + Vector2(-0.49, -0.53) * r, center + Vector2(-0.18, -0.53) * r, center + Vector2(0.28, 0.09) * r, center + Vector2(0.28, -0.53) * r, center + Vector2(0.53, -0.53) * r, center + Vector2(0.53, 0.53) * r, center + Vector2(0.23, 0.53) * r, center + Vector2(-0.22, -0.09) * r, center + Vector2(-0.22, 0.53) * r])
		draw_colored_polygon(shape, accent)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(16, 27), "FL / СОРЕВНОВАНИЯ", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#a5b5c5"))
		draw_string(font, Vector2(16, h - 17), "MR12   //   5V5   //   EU", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, accent)
		draw_line(Vector2(12, h - 42), Vector2(w - 12, h - 42), Color("#304154"), 1.0)
