extends Control
## Entry point for scenes/menu.tscn. Page construction lives in MenuPages.

const MenuPages = preload("res://scripts/title_arena/menu_pages.gd")
const GenerationProgress = preload("res://scripts/title_arena/generation_progress.gd")
var pages := MenuPages.new(self)
var generation_progress := GenerationProgress.new()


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


const Motion = preload("res://scripts/ui_motion.gd")

const Portraits = preload("res://scripts/player_portraits.gd")
const GameBrand = preload("res://scripts/game_brand.gd")

const Settings = preload("res://scripts/game_settings.gd")
const MENU_ACCENT := MenuPages.MENU_ACCENT
const MENU_BG := MenuPages.MENU_BG
const MENU_CARD := MenuPages.MENU_CARD
const MENU_EDGE := MenuPages.MENU_EDGE
const MENU_MUTED := MenuPages.MENU_MUTED
const MENU_INK := MenuPages.MENU_INK
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const MainScene = "res://scenes/main.tscn"
const WorldTask = preload("res://scripts/world_generation_task.gd")
const Dates = preload("res://scripts/career_dates.gd")
const CreationBirth = preload("res://scripts/career_creation_birth.gd")
const BirthPicker = preload("res://scripts/career_birth_picker.gd")
const StartupErrorCapture = preload("res://scripts/startup_error_capture.gd")
const BuildInfo = preload("res://scripts/build_info.gd")
const RoleChoice = preload("res://scripts/role_choice.gd")
const LINE := Color("#30435e")
const TEXT := Color("#edf3fa")
const MUTED := Color("#aabbd3")
const ORANGE := Color("#74a8ff")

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
var loading_steps: Array[Label] = []
var loading_started := 0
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
var shell_margin: MarginContainer
var brand_top: HBoxContainer
var brand_sidebar: PanelContainer
var brand_footer: Label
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
	var boot_brand := GameBrand.view(Vector2(338,110),true,"BootBrand")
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
	pages.build_shell()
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
		item.add_theme_stylebox_override("normal", pages.editorial_box(Color("#143839") if active else MENU_CARD, MENU_ACCENT if active else MENU_EDGE, 10))
		item.add_theme_color_override("font_color", MENU_ACCENT if active else MENU_INK)
	var immersive := view == "HOME" or view == "SETTINGS"
	match view:
		"SLOTS": pages.build_slots()
		"CREATE": pages.build_create()
		"SETTINGS": _build_settings()
		"ABOUT": pages.build_about()
		_: _build_home()
	if view == "SLOTS" and changed and not _slot_preview_running:
		_refresh_slot_previews.call_deferred()
	if not immersive and not status.is_empty():
		var notice := pages.make_panel(content)
		var message := pages.make_label(status, 15, ORANGE, true)
		message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		notice.add_child(message)
		content.move_child(notice.get_parent().get_parent(), 0)
	InterfaceUI.stabilize_layout(content)
	if changed and animate_pages:
		view_tween=Motion.reveal(content,0.12,0.86)
	elif not animate_pages:
		Motion.reset(content)
	for bar in [brand_top,brand_sidebar,brand_footer]:
		if is_instance_valid(bar): bar.visible=not immersive
	menu_shell.scroll_vertical = 0
	menu_shell.scroll_horizontal = 0
	queue_redraw()
	for key in ["margin_left","margin_right","margin_top","margin_bottom"]:
		shell_margin.add_theme_constant_override(key,0 if immersive else 15)
	var radio:=get_node_or_null("/root/Soundtrack")
	if radio: radio.set_radio_embedded(immersive)
	if not immersive or status.is_empty(): return
	var line: Label
	if view == "HOME" and is_instance_valid(arena_home):
		line = arena_home.local_status
		line.custom_minimum_size.x = 634
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif view == "SETTINGS" and is_instance_valid(arena_options):
		line = arena_options.status
	if is_instance_valid(line):
		line.max_lines_visible = 3
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		line.text = status
		line.tooltip_text = status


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
	var interval := -1
	if settings_values.has(Settings.AUTOSAVE_INTERVAL_KEY):
		interval = int(values.get(Settings.AUTOSAVE_INTERVAL_KEY, 10))
	_apply_settings(interval)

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
	loading_compute = null
	loading_phase_elapsed = null
	generation_progress = GenerationProgress.new()
	restore_view = null
	load_timeline_key = ""
	load_status = null
	loading_target = 0.0
	loading_steps.clear()
	var overlay := ColorRect.new()
	overlay.name = "WorldLoadingOverlay"
	overlay.color = MENU_BG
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
	column.add_child(pages.make_label("СИМУЛЯЦИЯ МИРА" if new_world else "ВОССТАНОВЛЕНИЕ СОХРАНЕНИЯ",16,MENU_ACCENT))
	column.add_child(pages.make_label("СОЗДАНИЕ МИРА" if new_world else "ЗАГРУЗКА КАРЬЕРЫ", 36, TEXT, true))
	if not nickname.is_empty():
		column.add_child(pages.make_label("Карьера" + " / " + nickname, 17, MUTED, true))
	var panel := pages.make_panel(column)
	panel.add_theme_constant_override("separation", 12)
	loading_stage = pages.make_label("", 19, TEXT, true)
	loading_stage.name = "GenerationStage"
	panel.add_child(loading_stage)
	loading_percent = pages.make_label("0%", 32, MENU_ACCENT)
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
	loading_bar.add_theme_stylebox_override("background", pages.make_style(Color("#281316"), LINE, 5))
	loading_bar.add_theme_stylebox_override("fill", pages.make_style(MENU_ACCENT, MENU_ACCENT, 5))
	panel.add_child(loading_bar)
	loading_counts = pages.make_label("", 15, MUTED, true)
	loading_counts.name = "GenerationCounts"
	loading_counts.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(loading_counts)
	loading_elapsed = pages.make_label("", 14, MUTED)
	panel.add_child(loading_elapsed)
	if new_world:
		loading_compute = pages.make_label("Подготовка вычислителей… · F3: CPU / GPU / ОЗУ",13,MUTED,true)
		loading_compute.name="GenerationCompute"
		panel.add_child(loading_compute)
		var step_panel := pages.make_panel(column)
		for line in ["01  Игроки и аккаунты", "02  Жизнь мира · %d игровых дней" % creation_world_days, "03  Архив завершённых матчей", "04  Проверка истории и сохранение", "05  Подготовка интерфейса"]:
			var step := pages.make_label(line, 15, MUTED, true)
			step_panel.add_child(step)
			loading_steps.append(step)
		column.add_child(pages.make_label("Каждый матч рассчитывается движком. Новый сейв будет записан после проверки истории.", 14, MUTED, true))
	_update_loading({"stage":"population" if new_world else "slot_check"})
	# The opaque loading background keeps blocking input immediately.
	if animate_pages: Motion.reveal(column,0.15,0.82)
	_present_loading(new_world)


func _present_loading(new_world: bool) -> void:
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
	var hero_skin:=pages.editorial_box(Color("#142433"),Color("#41576a"),3)
	hero_skin.border_width_top=3
	hero_skin.border_color=MENU_ACCENT.darkened(0.30)
	hero_skin.shadow_color=Color(0,0,0,0.30)
	hero_skin.shadow_size=8
	hero_skin.shadow_offset=Vector2(0,4)
	progress_card.add_theme_stylebox_override("panel",hero_skin)
	var body:=loading_bar.get_parent() as VBoxContainer
	body.add_theme_constant_override("separation",12)
	load_status=pages.make_label("●  ЗАГРУЗКА",12,MENU_ACCENT)
	body.add_child(load_status)
	body.move_child(load_status,0)
	loading_percent.add_theme_font_size_override("font_size",46)
	loading_percent.add_theme_color_override("font_color",MENU_ACCENT)
	loading_stage.add_theme_font_size_override("font_size",24)
	loading_stage.add_theme_color_override("font_color",MENU_INK)
	loading_counts.add_theme_font_size_override("font_size",15)
	loading_counts.add_theme_color_override("font_color",MENU_MUTED)
	loading_bar.custom_minimum_size.y=10
	loading_bar.add_theme_stylebox_override("background",pages.editorial_box(Color("#0b1420"),Color("#30485d"),0))
	loading_bar.add_theme_stylebox_override("fill",pages.editorial_box(MENU_ACCENT,MENU_ACCENT,0))
	# Two distinct time tiles; never interpret elapsed time as progress.
	var clocks:=pages.make_flow(body)
	var clock_pos:=loading_elapsed.get_index()
	body.move_child(clocks,clock_pos)
	var total_tile:=pages.make_panel(clocks)
	total_tile.add_child(pages.make_label("ОБЩЕЕ ВРЕМЯ",11,LOAD_IDLE))
	loading_elapsed.reparent(total_tile)
	loading_elapsed.add_theme_font_size_override("font_size",22)
	loading_elapsed.add_theme_color_override("font_color",MENU_INK)
	var phase_tile:=pages.make_panel(clocks)
	phase_tile.add_child(pages.make_label("ТЕКУЩАЯ ОПЕРАЦИЯ",11,LOAD_IDLE))
	loading_phase_elapsed=pages.make_label("",20,MENU_INK,true)
	phase_tile.add_child(loading_phase_elapsed)
	(phase_tile.get_parent().get_parent() as Control).visible=false
	if not loading_steps.is_empty():
		var steps_card:=loading_steps[0].get_parent().get_parent().get_parent() as PanelContainer
		var index:=progress_card.get_index()
		var columns:=pages.make_flow(column)
		column.move_child(columns,index)
		progress_card.custom_minimum_size.x=minf(480.0,width)
		steps_card.custom_minimum_size.x=minf(300.0,width)
		progress_card.reparent(columns)
		steps_card.reparent(columns)
		var steps_body:=loading_steps[0].get_parent() as VBoxContainer
		var heading:=pages.make_label("ЭТАПЫ СОЗДАНИЯ",15,MENU_ACCENT)
		steps_body.add_child(heading)
		steps_body.move_child(heading,0)
		for step in loading_steps: step.set_meta("original_caption",step.text)
	load_timeline_key=""
	_update_load_timeline(loading_phase_key)
	_update_stage_badges(generation_progress.phase)


# A phase number is not an estimate of total time. Never pretend that an
# unmeasured disk read, script compile or migration is almost finished.
func _loading_phase(key: String,title: String,detail: String,caption: String="В процессе") -> void:
	if not is_instance_valid(loading_overlay): return
	var changed := loading_phase_key != key
	if changed:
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
	if changed and not loading_route_active:
		if is_instance_valid(loading_percent): loading_percent.add_theme_font_size_override("font_size",30)
		if is_instance_valid(loading_phase_elapsed):
			(loading_phase_elapsed.get_parent().get_parent().get_parent() as Control).show()
	_update_load_timeline(key)


func _update_loading(data: Dictionary) -> void:
	if not is_instance_valid(loading_overlay): return
	var old_stage := generation_progress.stage
	if not generation_progress.accept(data): return
	if generation_progress.stage == "slot_check":
		_loading_phase("slot_check","Проверка выбранного сохранения…","Чтение и проверка файла. Время зависит от размера карьеры.")
	elif generation_progress.stage == "enter":
		_loading_phase("enter","Подготовка карьеры…","Проверка модулей и восстановление игрового мира.")
	elif generation_progress.stage == "ready":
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
		_update_load_timeline("ready")
		if not loading_route_active:
			loading_percent.add_theme_font_size_override("font_size",46)
	else:
		if generation_progress.has_live_history() and loading_live_started == 0:
			loading_live_started = Time.get_ticks_msec()
		loading_stage.text = generation_progress.title
		loading_target = maxf(loading_target, generation_progress.percent)
		loading_counts.text = generation_progress.counts_text()
	if old_stage != generation_progress.stage:
		_update_stage_badges(generation_progress.phase)


func _update_load_timeline(key: String) -> void:
	if key==load_timeline_key: return
	load_timeline_key=key
	if is_instance_valid(restore_view):
		restore_view.set_stage(LOAD_ROWS.size() if key=="ready" else loading_route_step)
	elif is_instance_valid(load_status):
		load_status.text="✓  КАРЬЕРА ГОТОВА" if key=="ready" else "●  ВЫПОЛНЯЕТСЯ"
		load_status.add_theme_color_override("font_color",Color("#85dfb7") if key=="ready" else MENU_ACCENT)


func _update_stage_badges(phase: int) -> void:
	for i in range(loading_steps.size()):
		var step := loading_steps[i]
		if not is_instance_valid(step) or not step.has_meta("original_caption"):
			continue
		var prefix := "✓  " if phase > i else ("●  " if phase == i else "○  ")
		step.text = prefix + str(step.get_meta("original_caption"))
		step.add_theme_color_override("font_color", Color("#85c9a7") if phase > i else (MENU_ACCENT if phase == i else MENU_MUTED))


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
		if loading_live_started>0 and generation_progress.has_live_history():
			var live_seconds := maxf(0.001,float(Time.get_ticks_msec()-loading_live_started)/1000.0)
			if live_seconds>=5.0 and generation_progress.live_done>0:
				var left := maxi(0,ceili(live_seconds*float(maxi(0,generation_progress.live_total-generation_progress.live_done))/float(generation_progress.live_done)))
				line += "\n%.1f раундов/с (завершённые матчи) · ~%02d:%02d до конца симуляции" % [float(generation_progress.live_rounds)/live_seconds,floori(float(left)/60.0),left%60]
		line += "\nF3: CPU / GPU / ОЗУ"
		if loading_compute.text!=line: loading_compute.text=line


func _hide_loading() -> void:
	if restore_shell_hidden and is_instance_valid(menu_shell): menu_shell.show()
	restore_shell_hidden=false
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
	if OS.get_environment("ECS_APARTMENTS")=="1" or "--apartments" in OS.get_cmdline_user_args():
		var room_script := load("res://apartment_preview/career_room.gd") as Script
		if room_script and room_script.can_instantiate():
			var layer := CanvasLayer.new()
			layer.name="ApartmentLayer"
			layer.layer=120
			layer.process_mode=Node.PROCESS_MODE_PAUSABLE
			candidate.add_child(layer)
			layer.add_child(room_script.new())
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


func _career_script_paths() -> PackedStringArray:
	var paths := PackedStringArray()
	var directory := DirAccess.open("res://scripts")
	if directory != null:
		for file in directory.get_files():
			if file.ends_with(".gd") and file != "main_menu_arena.gd":
				paths.append(file)
	return paths


func _career_dependency(file: String) -> Script:
	var dependency := ResourceLoader.load("res://scripts/" + file, "Script") as Script
	return dependency if dependency != null and dependency.can_instantiate() else null


func _career_compile_cooperative(keepalive: Array[Script]) -> String:
	var paths := _career_script_paths()
	var failed:=PackedStringArray()
	var checked:=0
	var slice_started:=Time.get_ticks_msec()
	_loading_phase("compile","Проверка игровых модулей…","Проверено файлов: 0 / %d"%paths.size())
	await get_tree().process_frame
	await get_tree().process_frame
	for file in paths:
		if _menu_closing: return ""
		var dependency := _career_dependency(file)
		if dependency == null: failed.append(file)
		else: keepalive.append(dependency)
		checked+=1
		if Time.get_ticks_msec()-slice_started>=12:
			_loading_phase("compile","Проверка игровых модулей…","Проверено файлов: %d / %d"%[checked,paths.size()])
			await get_tree().process_frame
			slice_started=Time.get_ticks_msec()
	_loading_phase("compile","Проверка игровых модулей…","Проверено файлов: %d / %d"%[checked,paths.size()])
	return "" if failed.is_empty() else "Check Godot output. Affected scripts: "+", ".join(failed)


func _career_compile_diagnostic(only_failures: bool = false) -> String:
	var failed := PackedStringArray()
	for file in _career_script_paths():
		if _career_dependency(file) == null:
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
	pages.build_shell()
	_show_view("SETTINGS")


func _restore_defaults() -> void:
	settings_values = Settings.defaults()
	status = "Выбраны настройки по умолчанию. Нажми «Применить и сохранить»."
	_show_view("SETTINGS")
	animation_toggle.set_pressed_no_signal(true)


func _t(value: String) -> String:
	return InterfaceUI.translate(value, ui_language)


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
