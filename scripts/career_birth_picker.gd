extends VBoxContainer

const Dates = preload("res://scripts/career_dates.gd")
const Birth = preload("res://scripts/career_creation_birth.gd")
const MONTHS := ["Январь","Февраль","Март","Апрель","Май","Июнь","Июль","Август","Сентябрь","Октябрь","Ноябрь","Декабрь"]

signal selection_changed(value: Vector3i)

var _value: Vector3i
var _start_day := 1
var _ages: OptionButton
var _follow_start := false
var _ink: Color
var _error: Color
var _title: Label
var _summary: Label
var _days: OptionButton
var _months: OptionButton
var _years: OptionButton

func setup(value: Vector3i, start_day: int, accent: Color, ink: Color, muted: Color, error: Color) -> void:
	_value=value
	_ink=ink
	_error=error
	add_theme_constant_override("separation",4)
	var heading := HBoxContainer.new()
	add_child(heading)
	_title=_label("ВОЗРАСТ НА СТАРТЕ",15,accent)
	_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(_title)
	_ages=OptionButton.new()
	_ages.name="MenuStartAge"
	_ages.allow_reselect=true
	_ages.accessibility_name="Возраст на старте карьеры"
	_ages.custom_minimum_size=Vector2(112,37)
	_ages.focus_mode=Control.FOCUS_ALL
	heading.add_child(_ages)
	for age in range(Birth.MIN_AGE,Birth.MAX_AGE+1):
		_ages.add_item(Dates.years_text(age),age)
		if value==Birth.default_date(start_day,age):
			_ages.select(_ages.get_item_index(age))
			_follow_start=true
	_ages.item_selected.connect(func(_index: int):
		_follow_start=true
		set_start_day(_start_day))
	add_child(_label("Дата рождения",14,muted))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",8)
	row.add_theme_constant_override("v_separation",4)
	add_child(row)
	_days=_field(row,"День","MenuBirthDay",68,muted)
	_months=_field(row,"Месяц","MenuBirthMonth",114,muted)
	_years=_field(row,"Год","MenuBirthYear",83,muted)
	for day in range(1,32): _days.add_item("%02d" % day,day)
	for month in range(1,13): _months.add_item(MONTHS[month-1],month)
	_summary=_label("",14,ink)
	_summary.name="MenuBirthStatus"
	_summary.accessibility_live=AccessibilityServer.LIVE_POLITE
	add_child(_summary)
	_days.item_selected.connect(func(index: int):
		_follow_start=false
		_value.z=_days.get_item_id(index)
		_refresh())
	_months.item_selected.connect(func(index: int):
		_follow_start=false
		_value.y=_months.get_item_id(index)
		_refresh())
	_years.item_selected.connect(func(index: int):
		_follow_start=false
		_value.x=_years.get_item_id(index)
		_refresh())
	set_start_day(start_day)

func set_accent(color: Color) -> void:
	_title.add_theme_color_override("font_color",color)

func set_start_day(day: int) -> void:
	_start_day=day
	if _follow_start:
		_value=Birth.default_date(day,_ages.get_selected_id())
	_days.select(_days.get_item_index(_value.z))
	_months.select(_months.get_item_index(_value.y))
	var current_year := int(Dates.date(_start_day)["year"])
	var newest := current_year-Birth.MIN_AGE
	var oldest := current_year-Birth.MAX_AGE-1
	# Manual dates stay fixed. A selected age follows the day of arrival.
	# Include a selected out-of-range year so the user can see what to change.
	_years.clear()
	for year in range(maxi(newest,_value.x),mini(oldest,_value.x)-1,-1):
		_years.add_item(str(year),year)
		_years.set_item_disabled(_years.item_count-1,year<oldest or year>newest)
	_years.select(_years.get_item_index(_value.x))
	_refresh()

func _field(parent: Control, title: String, key: String, width: float, color: Color) -> OptionButton:
	var column := VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",2)
	parent.add_child(column)
	column.add_child(_label(title,12,color))
	var picker := OptionButton.new()
	picker.name=key
	picker.custom_minimum_size=Vector2(width,37)
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	picker.focus_mode=Control.FOCUS_ALL
	picker.accessibility_name=title+" рождения персонажа"
	picker.tooltip_text=picker.accessibility_name
	column.add_child(picker)
	return picker

func _label(text: String, pixels: int, color: Color) -> Label:
	var label := Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	return label

func validation_error() -> String:
	var birth_day := Dates.day_from_date(_value)
	if birth_day==Dates.INVALID_DAY: return "Такой даты нет. Проверь день, месяц и год."
	if not Birth.valid_day(birth_day,_start_day): return "На старте должно быть от %d до %d лет." % [Birth.MIN_AGE,Birth.MAX_AGE]
	return ""

func _refresh() -> void:
	var length := Dates.days_in_month(_value.x,_value.y)
	for index in range(_days.item_count):
		_days.set_item_disabled(index,_days.get_item_id(index)>length)
	var birthday := Dates.day_from_date(_value)
	var age := Dates.completed_years(Dates.date(birthday),Dates.date(_start_day)) if birthday!=Dates.INVALID_DAY else -1
	var issue := validation_error()
	_ages.select(_ages.get_item_index(age) if issue.is_empty() else -1)
	_summary.text="На старте %s%s" % [Dates.date_text(_start_day),": "+Dates.years_text(age) if age>=0 else ""]
	_summary.text+=" · от %d до %d лет" % [Birth.MIN_AGE,Birth.MAX_AGE] if issue.is_empty() else "\n"+issue
	_summary.add_theme_color_override("font_color",_ink if issue.is_empty() else _error)
	selection_changed.emit(_value)
