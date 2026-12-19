extends RefCounted
## View helpers only. The settings file and autosave deadline belong to Main.
const KEY := "autosave_interval_minutes"
const MINUTES := [5,10,15]
const DEFAULT_MINUTES := 10
const TITLE := "Автосохранение"
const SHORT_HINT := "Минуты реального времени"
const HINT := "Интервал в реальном времени. Сохранение при выходе не зависит от него."

static func labels() -> Array[String]:
	var result: Array[String] = []
	for minutes in MINUTES:
		result.append("%d минут" % minutes)
	return result

static func index_for(minutes: int) -> int:
	var found := MINUTES.find(minutes)
	return found if found>=0 else MINUTES.find(DEFAULT_MINUTES)

static func selected_minutes(option: OptionButton) -> int:
	if option.selected<0 or option.selected>=option.item_count: return DEFAULT_MINUTES
	var minutes := option.get_item_id(option.selected)
	return minutes if minutes in MINUTES else DEFAULT_MINUTES

static func _describe(option: OptionButton,extra: String = "") -> void:
	option.tooltip_text = HINT if extra.is_empty() else HINT+"\n"+extra
	option.accessibility_description = option.tooltip_text

static func prepare(option: OptionButton) -> void:
	option.accessibility_name = TITLE
	option.focus_mode = Control.FOCUS_ALL
	option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for index in MINUTES.size():
		option.set_item_id(index,MINUTES[index])
	_describe(option)

static func title_tooltip(option: OptionButton) -> void:
	# The existing title style sets an item tooltip first; retain the
	# real-time explanation without persisting the staged choice.
	option.item_selected.connect(func(_index: int) -> void: _describe(option))

static func career_option(get_current: Callable,set_current: Callable) -> OptionButton:
	var option := OptionButton.new()
	option.name = "CareerAutosaveInterval"
	option.custom_minimum_size = Vector2(158,44)
	option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for caption in labels():
		option.add_item(caption)
	prepare(option)
	var can_edit := get_current.is_valid() and set_current.is_valid()
	option.select(index_for(int(get_current.call()) if can_edit else DEFAULT_MINUTES))
	option.disabled = not can_edit
	if not can_edit:
		_describe(option,"Настройка недоступна.")
		return option
	# Connect after selecting so construction and navigation never save or
	# move the timer. On write failure show the actual retained choice.
	option.item_selected.connect(func(index: int) -> void:
		if index<0 or index>=option.item_count or not get_current.is_valid() or not set_current.is_valid(): return
		var requested := option.get_item_id(index)
		if not requested in MINUTES: return
		if requested!=int(get_current.call()): set_current.call(requested)
		var saved := int(get_current.call())
		option.select(index_for(saved))
		_describe(option,"Не удалось изменить интервал." if saved!=requested else "")
	)
	return option
