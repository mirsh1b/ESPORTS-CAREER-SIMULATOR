extends RefCounted

const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const FIRE := Color("#ffab63")
const BASE := Color("#10131e")
const PANEL := Color("#1b2030")
const EDGE := Color("#333b51")
const TEXT := Color("#f3f5ff")
const MUTED := Color("#aeb8cf")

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
	var border := tint if primary or selected else EDGE
	var ink := BASE if primary else (tint if selected else TEXT)
	b.begin_bulk_theme_override()
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y=maxf(40,b.custom_minimum_size.y)
	b.add_theme_font_override("font",BOLD)
	b.add_theme_stylebox_override("normal",box(fill,border))
	b.add_theme_stylebox_override("hover",box(fill.lightened(.13) if primary else fill.lerp(tint,.12),tint))
	var pressed := box(fill.darkened(.14) if primary else fill.lerp(tint,.2),tint)
	b.add_theme_stylebox_override("pressed",pressed)
	b.add_theme_stylebox_override("hover_pressed",pressed)
	b.add_theme_stylebox_override("disabled",box(BASE,EDGE))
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
	b.add_theme_stylebox_override("normal",box(PANEL.lerp(tint,.045),EDGE.lerp(tint,.16),0,14))
	b.add_theme_stylebox_override("hover",box(PANEL.lerp(tint,.115),tint,0,14))
	b.add_theme_stylebox_override("pressed",box(BASE.lerp(tint,.12),tint,0,14))
	b.add_theme_stylebox_override("focus",focus_ring(tint))
