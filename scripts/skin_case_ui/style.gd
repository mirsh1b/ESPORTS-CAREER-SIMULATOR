extends RefCounted

const DISPLAY = preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const FIRE := Color("#ff994f")
const BASE := Color("#0c0f16")
const PANEL := Color("#171c27")
const EDGE := Color("#2a3241")
const TEXT := Color("#f3f5ff")
const MUTED := Color("#a9b5c8")

static func box(fill: Color,border: Color,padding: int=10,radius: int=10) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color=fill
	shape.border_color=border
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(radius)
	shape.set_content_margin_all(padding)
	return shape

static func focus_ring(tint: Color) -> StyleBoxFlat:
	var ring := box(Color.TRANSPARENT,tint.lightened(.32),0)
	ring.set_border_width_all(2)
	return ring

static func action(b: Button,selected: bool=false,primary: bool=false,tint: Color=FIRE) -> void:
	var fill := tint if primary else (BASE.lerp(tint,.16) if selected else PANEL)
	var border := tint if primary else (Color(tint,.55) if selected else EDGE)
	var ink := BASE if primary else (tint if selected else TEXT)
	b.begin_bulk_theme_override()
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y=maxf(40,b.custom_minimum_size.y)
	b.add_theme_font_override("font",BOLD)
	b.add_theme_stylebox_override("normal",box(fill,border,10,8))
	b.add_theme_stylebox_override("hover",box(fill.lightened(.13) if primary else fill.lerp(tint,.12),tint,10,8))
	var pressed := box(fill.darkened(.14) if primary else fill.lerp(tint,.2),tint,10,8)
	b.add_theme_stylebox_override("pressed",pressed)
	b.add_theme_stylebox_override("hover_pressed",pressed)
	b.add_theme_stylebox_override("disabled",box(BASE,EDGE,10,8))
	for state in ["normal","hover","pressed","disabled"]:
		var shape := b.get_theme_stylebox(state)
		shape.content_margin_left=16
		shape.content_margin_right=16
	b.add_theme_stylebox_override("focus",focus_ring(tint))
	for prefix in ["font","icon"]:
		b.add_theme_color_override("font_color" if prefix=="font" else "icon_normal_color",ink)
		for state in ["hover","pressed","hover_pressed","focus"]:
			b.add_theme_color_override(prefix+"_"+state+"_color",BASE if primary else tint.lightened(.32))
		b.add_theme_color_override(prefix+"_disabled_color",Color("#929db5"))
	b.end_bulk_theme_override()

static func search(field: LineEdit) -> void:
	field.custom_minimum_size.y=42
	field.add_theme_stylebox_override("normal",box(BASE,EDGE,11))
	field.add_theme_stylebox_override("focus",focus_ring(FIRE))
	field.add_theme_color_override("font_placeholder_color",MUTED)
	field.add_theme_color_override("font_color",TEXT)
	field.add_theme_color_override("caret_color",FIRE)

static func tile(b: Button,tint: Color) -> void:
	b.add_theme_stylebox_override("normal",box(PANEL,EDGE,0,14))
	b.add_theme_stylebox_override("hover",box(PANEL.lerp(tint,.08),tint,0,14))
	b.add_theme_stylebox_override("pressed",box(BASE.lerp(tint,.12),tint,0,14))
	b.add_theme_stylebox_override("focus",focus_ring(tint))

static func navigation(b: Button,selected: bool) -> void:
	action(b,selected)
	var normal := box(Color.TRANSPARENT,FIRE,13,0)
	normal.set_border_width_all(0)
	if selected: normal.border_width_bottom=3
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",box(Color(FIRE,.09),Color.TRANSPARENT,13,8))
	b.add_theme_font_size_override("font_size",17)
	b.add_theme_constant_override("h_separation",10)

static func spotlight(parent: Control,tint: Color,banner: bool=false,center: float=.5) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var light := ShaderMaterial.new()
	light.shader=preload("res://scripts/skin_case_ui/spotlight.gdshader")
	light.set_shader_parameter("tint",tint)
	light.set_shader_parameter("banner",banner)
	light.set_shader_parameter("center",center)
	rect.material=light
	parent.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect

static func empty_results(parent: Container,caption: String,reset: Callable) -> CenterContainer:
	var center := CenterContainer.new()
	center.custom_minimum_size.y=200
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",16)
	center.add_child(column)
	var label := Label.new()
	label.text="Ничего не найдено"
	label.add_theme_font_override("font",BOLD)
	label.add_theme_font_size_override("font_size",24)
	label.add_theme_color_override("font_color",TEXT)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var show_all := Button.new()
	show_all.name="ShowAllResults"
	show_all.text=caption
	show_all.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	action(show_all,true)
	show_all.pressed.connect(reset)
	column.add_child(show_all)
	return center
