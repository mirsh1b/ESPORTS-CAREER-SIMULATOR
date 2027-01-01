extends "res://scripts/career_modal.gd"

signal stay_requested
signal wait_requested
signal emergency_exit_requested
signal stay_after_save_changed(value: bool)
signal force_exit_requested

var _activity_value: Label
var _status_title: Label
var _status_body: Label
var _status_panel: PanelContainer
var _status_dot: ColorRect
var _progress: ProgressBar
var _elapsed: Label
var _warning: Label
var _stay_button: Button
var _wait_button: Button
var _emergency_button: Button
var _saving := false
var _emergency_saving := false
var _finalizing := false
var _stay_after := false
var _force_armed := false
var _force_armed_ms := 0
var _started_ms := 0

func _init() -> void:
	heading_text="Завершение сессии"
	eyebrow_text="ECS  /  КАРЬЕРА"
	# Reserve room for two warning lines while the write progresses.
	desired_size=Vector2(814,454)

func _build_content() -> void:
	_status_panel=PanelContainer.new()
	_status_panel.name="ExitStatusCard"
	_body.add_child(_status_panel)
	var margin := MarginContainer.new()
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,16)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,12)
	_status_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	margin.add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	column.add_child(row)
	_status_dot=ColorRect.new()
	_status_dot.custom_minimum_size=Vector2(8,8)
	_status_dot.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_status_dot.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(_status_dot)
	_status_title=caption("",15,AMBER,true)
	row.add_child(_status_title)
	_elapsed=caption("",15,MUTED)
	_elapsed.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_elapsed)
	_activity_value=caption("",25,INK,true)
	column.add_child(_activity_value)
	_status_body=caption("",19,MUTED)
	column.add_child(_status_body)
	_progress=ProgressBar.new()
	_progress.name="ExitSaveProgress"
	_progress.show_percentage=false
	_progress.indeterminate=true
	_progress.custom_minimum_size.y=7
	_progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("background",surface(Color("#20364e"),Color("#20364e"),4))
	_progress.add_theme_stylebox_override("fill",surface(BLUE,BLUE,4))
	column.add_child(_progress)
	# Keep the warning in the fixed footer, not below the scroll fold.
	_warning=caption("",17,AMBER)
	_warning.custom_minimum_size.y=46
	_warning.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_footer.add_child(_warning)
	_footer.move_child(_warning,0)
	_stay_button=action("Остаться в игре","secondary",_cancel)
	_stay_button.name="ExitStay"
	_safe_button=_stay_button
	_actions.add_child(_stay_button)
	_wait_button=action("Дождаться завершения","primary",_wait)
	_wait_button.name="ExitWait"
	_actions.add_child(_wait_button)
	_emergency_button=action("Выйти без сохранения","danger",_emergency)
	_emergency_button.name="ExitEmergency"
	_footer.add_child(_emergency_button)
	for b in [_stay_button,_wait_button,_emergency_button]:
		b.custom_minimum_size.y=44
		b.add_theme_font_size_override("font_size",18)
	set_activity_label("Текущая активность")
	set_process(false)

func _state(title: String,detail: String,body: String,tint: Color) -> void:
	_eyebrow.add_theme_color_override("font_color",tint)
	_status_title.text=title
	_status_title.add_theme_color_override("font_color",tint)
	_status_dot.color=tint
	_status_panel.add_theme_stylebox_override("panel",surface(Color("#14283e"),tint.darkened(0.58),11))
	_activity_value.text=detail
	_status_body.text=body

func _reset() -> void:
	_saving=false
	_emergency_saving=false
	_finalizing=false
	_stay_after=false
	_force_armed=false
	_started_ms=0
	_elapsed.text=""
	_progress.hide()
	close_allowed=true
	_actions.show()
	for b in _focus_buttons:
		b.show()
		b.disabled=false
	_stay_button.text="Остаться в игре"
	_wait_button.text="Дождаться завершения"
	_emergency_button.text="Выйти без сохранения"
	_update_tooltips()
	set_process(false)
	_schedule_layout()

func set_activity_label(value: String) -> void:
	_reset()
	_heading.text="Завершение сессии"
	_state("ОЖИДАНИЕ АКТИВНОСТИ",value if not value.is_empty() else "Текущая активность","Дождись завершения действия, чтобы безопасно сохранить карьеру.",AMBER)
	_warning.text="Выход без сохранения прервёт активность. Последние изменения могут быть потеряны."

func set_save_failure() -> void:
	_reset()
	_heading.text="Не удалось сохранить карьеру"
	_state("ОШИБКА ЗАПИСИ","Контрольная точка не подтверждена","Повтори запись или вернись в игру. Не удаляй файлы карьеры.",RED)
	_wait_button.text="Повторить сохранение"
	_warning.text="Выход без сохранения не создаст новую запись."
	_update_tooltips()
	_focus_safe.call_deferred()

func set_saving(emergency: bool=true,returning_to_menu: bool=false) -> void:
	_reset()
	_saving=true
	_emergency_saving=emergency
	_heading.text="Возвращение в меню" if returning_to_menu else "Завершение сессии"
	if emergency:
		_state("ВЫХОД БЕЗ СОХРАНЕНИЯ","Новая запись не создаётся","Если запись уже началась, игра дождётся её завершения.",AMBER)
	else:
		_state("СОХРАНЕНИЕ КАРЬЕРЫ","Готовим данные","Игровое время на паузе. Собираем последние изменения.",BLUE)
	_started_ms=Time.get_ticks_msec()
	_progress.show()
	_stay_button.visible=not emergency
	_wait_button.text="Продолжить ожидание"
	_emergency_button.text="Закрыть без ожидания"
	_warning.text="Если закрыть игру до конца записи, можно потерять последние изменения." if not emergency else "Будет доступна последняя подтверждённая запись."
	_update_tooltips()
	set_process(true)
	_schedule_layout()
	_focus_safe.call_deferred()

func set_writing() -> void:
	# Do not reset the timer, focus, pending Stay or explicit force confirmation.
	_state("СОХРАНЕНИЕ КАРЬЕРЫ","Записываем прогресс","Начинаем запись сохранения.",BLUE)

func set_write_stage(stage: String) -> void:
	if _saving and not _emergency_saving and not _finalizing:
		_status_body.text=stage

func set_save_result(report: Dictionary) -> void:
	_finalizing=true
	_saving=true
	_emergency_saving=true
	_stay_after=false
	_force_armed=false
	_progress.hide()
	_stay_button.hide()
	_wait_button.text="Дождаться закрытия"
	_emergency_button.text="Закрыть без ожидания"
	if bool(report.get("saved",false)):
		_state("ЗАПИСЬ ПОДТВЕРЖДЕНА","Карьера сохранена","Завершаем фоновые задачи и закрываем игру.",GREEN)
		_warning.text="Запись подтверждена. Если закрытие зависнет, можно завершить процесс принудительно."
	elif bool(report.get("recoverable",false)):
		_state("ЕСТЬ КОПИЯ ДЛЯ ВОССТАНОВЛЕНИЯ","Новая запись не завершилась","При следующем запуске будет проверена последняя доступная точка.",AMBER)
		_warning.text="Последние действия могут быть потеряны."
	else:
		_state("ОШИБКА СОХРАНЕНИЯ","Проверенная копия не найдена","Завершаем сессию. Есть риск потери прогресса.",RED)
		_warning.text="Не удаляй оставшиеся файлы карьеры."
	_update_tooltips()
	_schedule_layout()
	_focus_safe.call_deferred()

func _update_tooltips() -> void:
	_warning.add_theme_color_override("font_color",RED if _force_armed else AMBER)
	for b in [_stay_button,_wait_button,_emergency_button]:
		b.tooltip_text=b.text

func _process(_delta: float) -> void:
	if not visible or _started_ms<=0: return
	var seconds:=maxi(0,floori(float(Time.get_ticks_msec()-_started_ms)/1000.0))
	var value:="%02d:%02d"%[floori(float(seconds)/60.0),seconds%60]
	if _elapsed.text!=value: _elapsed.text=value
	if seconds>=15 and _saving and not _emergency_saving and not _finalizing and not _force_armed and not _stay_after:
		_warning.text="Запись занимает больше времени. Можно дождаться её или закрыть процесс с риском потери последних действий."

func _set_stay_after(value: bool) -> void:
	_stay_after=value
	_force_armed=false
	_emergency_button.text="Закрыть без ожидания"
	_stay_button.text="✓ Остаться после записи" if value else "Остаться после записи"
	_wait_button.text="Всё-таки выйти" if value else "Продолжить ожидание"
	_warning.text="После завершения записи игра останется открытой. Текущая запись не прерывается." if value else "Запись продолжится. Принудительное закрытие может потерять несохранённый прогресс."
	_update_tooltips()
	stay_after_save_changed.emit(value)

func _cancel() -> void:
	if not visible: return
	if _saving:
		if not _emergency_saving and not _finalizing: _set_stay_after(true)
		elif _force_armed: _wait()
		return
	hide()
	stay_requested.emit()

func _wait() -> void:
	if not visible: return
	if _saving:
		if not _emergency_saving and not _finalizing:
			_set_stay_after(false)
		else:
			_force_armed=false
			_emergency_button.text="Закрыть без ожидания"
			_warning.text="Ожидание продолжается. При принудительном закрытии последние действия могут быть потеряны."
			_update_tooltips()
		return
	# Waiting also disarms the explicit no-save exit.
	if _force_armed:
		_force_armed=false
		_emergency_button.text="Выйти без сохранения"
		_warning.text="Ожидание продолжается. Можно дождаться безопасного сохранения."
		_update_tooltips()
	wait_requested.emit()

func _emergency() -> void:
	if not visible: return
	if not _saving:
		if not _force_armed:
			_force_armed=true
			_force_armed_ms=Time.get_ticks_msec()
			_emergency_button.text="Подтвердить выход без сохранения"
			_warning.text="Повторное нажатие закроет игру без новой записи. Последние изменения могут быть потеряны."
			_update_tooltips()
			return
		if Time.get_ticks_msec()-_force_armed_ms<650: return
		emergency_exit_requested.emit()
		return
	if not _force_armed:
		_force_armed=true
		_force_armed_ms=Time.get_ticks_msec()
		_emergency_button.text="Подтвердить принудительный выход"
		_warning.text="ВНИМАНИЕ: повторное нажатие немедленно завершит процесс. Незавершённая запись и последние действия могут быть потеряны."
		_update_tooltips()
		return
	# A double-click or key repeat must not confirm destructive termination.
	if Time.get_ticks_msec()-_force_armed_ms<650: return
	force_exit_requested.emit()

func set_force_failure() -> void:
	_force_armed=false
	_emergency_button.text="Закрыть без ожидания"
	_warning.text="ОС не смогла завершить процесс. Можно дождаться записи или повторить принудительный выход."
	_update_tooltips()

func _focus_safe() -> void:
	if not visible: return
	if _saving:
		if is_instance_valid(_wait_button) and _wait_button.is_visible_in_tree() and not _wait_button.disabled: _wait_button.grab_focus()
		return
	super._focus_safe()
