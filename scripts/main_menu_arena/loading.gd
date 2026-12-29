extends Control

## Entry point for scenes/menu.tscn. Page construction lives in MenuPages.

const MenuPages = preload("res://scripts/title_arena/menu_pages.gd")
const GenerationProgress = preload("res://scripts/title_arena/generation_progress.gd")
var pages := MenuPages.new(self)
var generation_progress := GenerationProgress.new()


const ArenaHome = preload("res://scripts/title_arena/home.gd")
var arena_home:ArenaHome
var arena_options:Control
const RestoreView = preload("res://scripts/career_restore_view.gd")
var restore_fonts: RestoreView.Typefaces
const CHECK_SLOT_TITLE := "Проверка выбранного сохранения…"
var restore_view: Control
var restore_shell_hidden := false
const LOAD_IDLE := Color("#8c9eb2")
const LOAD_ROWS := ["Файл сохранения","Игровые модули","Сцена карьеры","Восстановление данных","Роли игроков","Мир FACEIT","Активные матчи","Социальные связи","Сезон FACEIT","Контракты","Финансы и почта","Турниры и история","Интерфейс","Главный экран"]
var load_timeline_key := ""
var load_status: Label


const Motion = preload("res://scripts/ui_motion.gd")

# Creation and slot cards are the only pages using the portrait gallery.
var portraits: Script:
	get:
		if portraits==null: portraits=load("res://scripts/player_portraits.gd")
		return portraits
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
const Dates = preload("res://scripts/career_dates.gd")
const CreationBirth = preload("res://scripts/career_creation_birth.gd")
const StartupErrorCapture = preload("res://scripts/startup_error_capture.gd")
const BuildInfo = preload("res://scripts/build_info.gd")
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
var creation_world_days: int = Dates.WORLD_HISTORY_DAYS[0]
var creation_birth_date := CreationBirth.default_date(Dates.career_start_day(creation_world_days))
var creation_birth_picker: Control
var selected_slot := 0
var transitioning := false
var _menu_closing := false
var _slot_preview_running := false
var generation_task: RefCounted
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
var loading_clock_seconds := -1
var loading_clock_phase := -1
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
var directory_migration_worker: Thread
var menu_boot_pending := true
var menu_boot_failed := false
var display_options: OptionButton
var resolution_options: OptionButton
var fps_options: OptionButton
var vsync_toggle: CheckButton
var volume_slider: HSlider


func _prepare_restore_text() -> void:
	var fonts:=RestoreView.Typefaces.new(get_theme_default_font())
	restore_fonts=fonts
	for line in [[fonts.display,"ЗАГРУЗКА КАРЬЕРЫ",115],[fonts.face," ".join(LOAD_ROWS),24],
		[fonts.strong,CHECK_SLOT_TITLE,39],[fonts.strong,"Прошло Текущий этап: 0123456789",30],
		[fonts.strong,"ESPORTS CAREER SIMULATOR",23],[fonts.strong,"ЗАВЕРШЕНО ЭТАПОВ",27]]:
		await get_tree().process_frame
		if transitioning or _menu_closing: return
		fonts.prepare(line[0],line[1],line[2])

func _show_loading(nickname: String, new_world: bool) -> void:
	_hide_loading()
	loading_route_active=not new_world
	loading_route_step=0
	loading_route_detail=""
	loading_route_sample_at=0
	loading_clock_seconds=-1
	loading_clock_phase=-1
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
	loading_stage = pages.make_label("", 19, TEXT, true)
	loading_stage.name = "GenerationStage"
	loading_percent = pages.make_label("0%", 32, MENU_ACCENT)
	loading_percent.name = "GenerationPercent"
	loading_bar = ProgressBar.new()
	loading_bar.name = "GenerationProgress"
	loading_counts = pages.make_label("", 15, MUTED, true)
	loading_counts.name = "GenerationCounts"
	loading_elapsed = pages.make_label("", 14, MUTED)
	if not new_world:
		# Mount the controls directly instead of constructing a hidden
		# world-generation page only to reparent and discard it.
		_present_loading(false)
		_update_loading({"stage":"slot_check"})
		return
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
	column.add_child(pages.make_label("СИМУЛЯЦИЯ МИРА",16,MENU_ACCENT))
	column.add_child(pages.make_label("СОЗДАНИЕ МИРА", 36, TEXT, true))
	if not nickname.is_empty():
		column.add_child(pages.make_label("Карьера" + " / " + nickname, 17, MUTED, true))
	var panel := pages.make_panel(column)
	panel.add_theme_constant_override("separation", 12)
	panel.add_child(loading_stage)
	loading_percent.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(loading_percent)
	loading_bar.min_value = 0
	loading_bar.max_value = 100
	loading_bar.step = 0.0
	loading_bar.show_percentage = false
	loading_bar.custom_minimum_size.y = 14
	loading_bar.add_theme_stylebox_override("background", pages.make_style(Color("#281316"), LINE, 5))
	loading_bar.add_theme_stylebox_override("fill", pages.make_style(MENU_ACCENT, MENU_ACCENT, 5))
	panel.add_child(loading_bar)
	loading_counts.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(loading_counts)
	panel.add_child(loading_elapsed)
	loading_compute = pages.make_label("Подготовка вычислителей… · F3: CPU / GPU / ОЗУ",13,MUTED,true)
	loading_compute.name="GenerationCompute"
	panel.add_child(loading_compute)
	var step_panel := pages.make_panel(column)
	for line in ["01  Игроки и аккаунты", "02  Жизнь мира · %d игровых дней" % creation_world_days, "03  Архив завершённых матчей", "04  Проверка истории и сохранение", "05  Подготовка интерфейса"]:
		var step := pages.make_label(line, 15, MUTED, true)
		step_panel.add_child(step)
		loading_steps.append(step)
	column.add_child(pages.make_label("Каждый матч рассчитывается движком. Новый сейв будет записан после проверки истории.", 14, MUTED, true))
	_update_loading({"stage":"population"})
	# The opaque loading background keeps blocking input immediately.
	if animate_pages: Motion.reveal(column,0.15,0.82)
	_present_loading(new_world)


func _present_loading(new_world: bool) -> void:
	if not is_instance_valid(loading_overlay): return
	if not new_world:
		# The main scene may still be compiling when Continue is clicked.
		# A synchronous script load here would wait for that entire graph.
		restore_view=RestoreView.new()
		restore_view.mount(self,LOAD_ROWS,restore_fonts)
		# Do not draw the full animated title underneath an opaque overlay.
		restore_shell_hidden=is_instance_valid(menu_shell) and menu_shell.visible
		if restore_shell_hidden: menu_shell.hide()
		load_timeline_key=""
		_update_load_timeline(loading_phase_key)
		return
	(loading_overlay as ColorRect).color=MENU_BG
	var art: Control=load("res://scripts/career_loading_art.gd").new()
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
		_loading_phase("slot_check",CHECK_SLOT_TITLE,"Чтение и проверка файла. Время зависит от размера карьеры.")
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
