extends "res://scripts/title_arena/settings_view.gd"

const Settings = preload("res://scripts/game_settings.gd")
var game: Control

func open(host: Control) -> void:
	game=host
	var values:=Settings.load_settings(game.settings_path)
	values.animations=game.animate_pages
	values[Settings.AUTOSAVE_INTERVAL_KEY]=game.autosave_interval_minutes
	build_live(values)
	resized.connect(_fit_board)
	_fit_board()
	defaults_requested.connect(_defaults)
	commit_requested.connect(_save)

func _fit_board() -> void:
	# Leave the browser and its clock accessible above the composition.
	board.pivot_offset=board.size*0.5
	board.scale=Vector2.ONE*minf(1.0,minf(size.x/board.size.x,size.y/board.size.y))

func _back_caption() -> String:
	return "В игру"

func _header_actions() -> Array[Control]:
	var back:=small_action("SettingsBack","В игру","back",_back)
	pos(back,RIGHT-45,100,170,64)
	var home:=small_action("SettingsReturnToMenu","В главное меню","save",game._confirm_return_to_menu,false,true)
	pos(home,RIGHT+143,100,260,64)
	home.tooltip_text="Сохранить карьеру и вернуться к выбору слота"
	var quit:=small_action("SettingsQuitGame","Закрыть игру","exit",game._confirm_quit_game,false,true)
	pos(quit,RIGHT+421,100,231,64)
	quit.tooltip_text="Сохранить карьеру и закрыть игру"
	quit.disabled=game.closing_career or game.close_requested or game._close_save_failed
	home.disabled=quit.disabled or game.match_busy or game.activity_busy or game.planner_running or game.clock_step_active
	var hint:=hbox(10)
	pos(hint,RIGHT+673,100,208,64)
	chip(hint,"F3")
	hint.add_child(label("Показатели",19,SUB))
	hint.tooltip_text="Показать или скрыть показатели производительности"
	return [back,home,quit]

func _back() -> void:
	if game.closing_career or game.close_requested or is_instance_valid(game.menu_return_confirmation): return
	game._show_page("OVERVIEW")

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()

func _defaults() -> void:
	var values:=Settings.defaults()
	display_options.select(values.mode)
	resolution_options.select(values.resolution)
	fps_options.select(values.fps)
	for option: OptionButton in [display_options,resolution_options,fps_options]:
		option.tooltip_text=option.get_item_text(option.selected)
	_display_changed(values.mode)
	vsync_toggle.button_pressed=values.vsync
	animation_toggle.button_pressed=true
	volume_slider.value=values.volume
	autosave_options.select(AutosavePreferencesUI.index_for(values[Settings.AUTOSAVE_INTERVAL_KEY]))
	status.text="Выбраны настройки по умолчанию. Нажми «Применить и сохранить»."

func _save(values: Dictionary) -> void:
	if game.closing_career or game.close_requested: return
	if not Settings.save_settings(values,game.settings_path):
		status.text="Не удалось сохранить настройки."
		return
	game._update_autosave_deadline(values[Settings.AUTOSAVE_INTERVAL_KEY])
	Settings.apply(values)
	if InterfaceUI.save_preferences("ru",InterfaceUI.SCALE_DEFAULT,values.animations,game.preferences_path)!=OK:
		status.text="Остальные настройки сохранены. Не удалось сохранить анимации."
		return
	game.animate_pages=values.animations
	status.text="Настройки сохранены."
