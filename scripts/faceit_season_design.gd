extends RefCounted
## Season-only presentation. Every value and navigation callback belongs to the caller.
const BODY := preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD := preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const DISPLAY := preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
const BG := Color("#101116")
const PANEL := Color("#191c22")
const RAISED := Color("#242831")
const EDGE := Color("#343944")
const INK := Color("#f4f7fa")
const MUTED := Color("#b4bcc9")
const ORANGE := Color("#ff7735")
const GREEN := Color("#77ddb0")
const RED := Color("#ff8b89")
const GOLD := Color("#f5c568")
const BLUE := Color("#6db8ff")

# A small native season crest. No bitmap, animation, or hit target over the controls.
class Crest extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(52, 48)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in range(3):
			var x := 1.0 + 14.0 * i
			var y := 27.0 - 11.0 * i
			var points := PackedVector2Array([Vector2(x, 43), Vector2(x+10, 43),
				Vector2(x+10+(43-y)*0.27, y), Vector2(x+(43-y)*0.27, y)])
			draw_colored_polygon(points, Color("#ff782d").darkened((2-i)*0.26))

static func skin(bg: Color, edge: Color = EDGE, radius: int = 7, pad: int = 10, inset: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_meta("lobby_surface", true)
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(0 if edge == Color.TRANSPARENT else 1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = inset
	s.content_margin_bottom = inset
	return s

static func frame(parent: Control, bg: Color = PANEL, pad: int = 14, inset: int = 10) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", skin(bg, EDGE, 8, pad, inset))
	parent.add_child(panel)
	return panel

static func row(parent: Control, gap: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(h)
	return h

static func column(parent: Control, gap: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	return v

static func flow(parent: Control, gap: int = 8) -> HFlowContainer:
	var wrap := HFlowContainer.new()
	wrap.add_theme_constant_override("h_separation", gap)
	wrap.add_theme_constant_override("v_separation", 6)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(wrap)
	return wrap

static func text(parent: Control, value: String, px: int = 14, ink: Color = INK, heavy: bool = false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", DISPLAY if px >= 19 else BOLD if heavy else BODY)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", ink)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

static func rule(parent: Control, vertical: bool = false, ink: Color = EDGE) -> void:
	var line := Panel.new()
	line.add_theme_stylebox_override("panel", skin(ink, Color.TRANSPARENT, 0, 0))
	line.custom_minimum_size = Vector2(1, 0) if vertical else Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

static func metric(parent: Control, caption: String, value: String, ink: Color = INK) -> VBoxContainer:
	var section := row(parent, 16)
	if section.get_index() > 0: rule(section, true)
	var fact := column(section, 1)
	fact.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text(fact, caption, 13, MUTED, true)
	text(fact, value, 21, ink, true)
	return fact

static func action(button: Button, active: bool = false, pad: int = 10) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", BOLD)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", skin(ORANGE if active else RAISED, ORANGE if active else EDGE, 5, pad))
	button.add_theme_stylebox_override("hover", skin(Color("#ff9756") if active else Color("#2c3949"), ORANGE, 5, pad))
	button.add_theme_stylebox_override("pressed", skin(Color("#4b3127"), ORANGE, 5, pad))
	button.add_theme_stylebox_override("hover_pressed", skin(Color("#4b3127"), ORANGE, 5, pad))
	button.add_theme_stylebox_override("disabled", skin(BG, EDGE, 5, pad))
	button.add_theme_stylebox_override("focus", skin(Color.TRANSPARENT, INK, 5, pad))
	button.add_theme_color_override("font_color", BG if active else INK)
	button.add_theme_color_override("font_focus_color", BG if active else INK)
	button.add_theme_color_override("font_hover_color", BG if active else INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_hover_pressed_color", INK)
	button.add_theme_color_override("font_disabled_color", Color("#899099"))

static func option(button: OptionButton) -> void:
	action(button)
	button.fit_to_longest_item = true
	button.add_theme_stylebox_override("normal", skin(BG, EDGE, 5, 10))
	var popup := button.get_popup()
	popup.add_theme_font_override("font", BODY)
	popup.add_theme_font_size_override("font_size", 14)
	popup.add_theme_stylebox_override("panel", skin(PANEL, EDGE, 5, 8, 6))
	popup.add_theme_stylebox_override("hover", skin(RAISED, EDGE, 4, 6))
	popup.add_theme_color_override("font_color", INK)
	popup.add_theme_color_override("font_hover_color", ORANGE)

static func heading(parent: Control, back: Button) -> void:
	var line := row(frame(parent, PANEL, 16, 9), 14)
	line.add_child(Crest.new())
	var copy := column(line, 1)
	text(copy, "Сезонный рейтинг FACEIT", 25, INK, true)
	var sub := text(copy, "Топ-200 по итоговому ELO  ·  Минимум 10 матчей  ·  Награды за топ-20", 14, MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action(back)
	back.custom_minimum_size = Vector2(194, 36)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(back)
