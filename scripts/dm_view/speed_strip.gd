extends HBoxContainer

# A second control surface for the existing activity clock, never a timer.
# The same button list owns pause/busy feedback and refreshes the selected
# value after a click in either toolbar, including while the view is hidden.
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const MINT := Color("#53f3c9")
const INK := Color("#10272a")

func setup(ui) -> void:
	name = "DMArenaSpeed"
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override("separation",3)
	var normal := _tile(INK,Color("#27494c"))
	var hover := _tile(Color("#1b403e"),MINT)
	var selected := _tile(MINT,MINT)
	var focus := _tile(Color.TRANSPARENT,Color("#ffe18e"))
	focus.set_border_width_all(2)
	# Practice supplies its own clock and keeps its original setter.
	var choose := Callable(ui,"_clock_speed_pressed") if ui.has_method("_clock_speed_pressed") else Callable(ui,"_set_clock_speed")
	var rates: Array = ui._dm_watch_speeds() if ui.has_method("_dm_watch_speeds") else [1,2,3,4]
	for rate in rates:
		var speed := float(rate)
		var value := int(rate)
		var b := Button.new()
		b.name = "DMArenaSpeed%d"%value
		b.custom_minimum_size = Vector2(45,40)
		b.text = "×%d"%value
		b.tooltip_text = "Скорость игрового времени: ×%d. Смена скорости не снимает паузу."%value
		b.toggle_mode = true
		b.set_meta("clock_speed",speed)
		b.set_pressed_no_signal(is_equal_approx(float(ui.dm_speed),speed))
		b.disabled = not ui._dm_clock_available()
		b.add_theme_font_override("font",BOLD)
		b.add_theme_font_size_override("font_size",17)
		b.add_theme_stylebox_override("normal",normal)
		b.add_theme_stylebox_override("disabled",normal)
		b.add_theme_stylebox_override("hover",hover)
		b.add_theme_stylebox_override("focus",focus)
		b.add_theme_stylebox_override("pressed",selected)
		b.add_theme_stylebox_override("hover_pressed",selected)
		b.add_theme_color_override("font_color",Color("#ebf5f2"))
		b.add_theme_color_override("font_hover_color",MINT)
		b.add_theme_color_override("font_pressed_color",INK)
		b.add_theme_color_override("font_hover_pressed_color",INK)
		b.add_theme_color_override("font_disabled_color",Color("#74938e"))
		b.pressed.connect(choose.bind(speed,true))
		ui.clock_speed_buttons.append(b)
		add_child(b)

func _tile(fill: Color,edge: Color) -> StyleBoxFlat:
	var tile := StyleBoxFlat.new()
	tile.bg_color = fill
	tile.border_color = edge
	tile.set_border_width_all(1)
	tile.set_corner_radius_all(7)
	tile.set_content_margin_all(4.0)
	return tile
