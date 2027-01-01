extends VBoxContainer

const Attributes = preload("res://scripts/player_attributes.gd")
const LIMIT := Attributes.DAILY_PRACTICE_LIMIT
var _amount := Label.new()
var _bar := ProgressBar.new()
var _fill := StyleBoxFlat.new()
var _used := -1.0

func _init() -> void:
	name = "GlobalPracticeMeter"
	# Keep the adjacent radio button in place through 10,00 / 10,00.
	custom_minimum_size.x = 288
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override("separation",2)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation",12)
	add_child(line)
	var title := Label.new()
	title.text = "Прокачка за день"
	title.add_theme_color_override("font_color",Color("#cfdef0"))
	for label: Label in [title,_amount]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size",19)
		line.add_child(label)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.custom_minimum_size.y = 5
	_bar.show_percentage = false
	_bar.max_value = LIMIT
	_bar.step = 0.0
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#33465d")
	track.set_corner_radius_all(3)
	_fill.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("background",track)
	_bar.add_theme_stylebox_override("fill",_fill)
	add_child(_bar)

func sync(career: Dictionary,day: int) -> void:
	var used := Attributes.practice_used_on(career,day)
	if used==_used: return
	_used = used
	var full := used>=LIMIT-0.00001
	var late := used>=Attributes.FULL_QUALITY_BUDGET
	var tint := Color("#ff998c") if full else (Color("#ffce78") if late else Color("#58edc3"))
	_fill.bg_color = tint
	_bar.value = used
	_amount.text = ("%.2f / %.2f"%[used,LIMIT]).replace(".",",")
	_amount.add_theme_color_override("font_color",tint)
	var left := "Дневной лимит исчерпан" if full else ("Осталось %.2f из %.2f"%[LIMIT-used,LIMIT]).replace(".",",")
	var rate := ("После %.1f темп плавно снижается со 100%% до %d%% у лимита"%[Attributes.FULL_QUALITY_BUDGET,roundi(100*Attributes.LATE_SESSION_FACTOR)]).replace(".",",")
	if not full:
		var current := ("%.1f%%"%(100.0*Attributes.practice_rate(used))).replace(".",",")
		rate="Темп по дневной нагрузке — "+current+".\n"+rate
	tooltip_text = left+".\n"+rate+".\nЛимит обновится в полночь. Полные матчи могут дать дополнительный рост."
	accessibility_name = "Прокачка за день. "+tooltip_text
