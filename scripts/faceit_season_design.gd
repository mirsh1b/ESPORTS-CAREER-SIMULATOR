extends RefCounted
## Season-only presentation. Every value and navigation callback belongs to the caller.
const BODY := preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD := preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const DISPLAY := preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
const Insignia := preload("res://scripts/faceit_season/insignia.gd")
const BG := Color("#101114")
const PANEL := Color("#15181e")
const RAISED := Color("#21252d")
const EDGE := Color("#2a2f38")
const INK := Color("#f3f4f6")
const MUTED := Color("#a2aab9")
const ORANGE := Color("#ff7135")
const GREEN := Color("#50d8a7")
const RED := Color("#fa777e")
const GOLD := Color("#ffd27c")
const BLUE := Color("#6db8ff")

# Stroke icons share a 24-unit grid and scale with the interface.
class Mark extends Control:
	var glyph: String
	var ink: Color

	func _init(kind: String, tint: Color, extent: int = 20) -> void:
		glyph = kind
		ink = tint
		custom_minimum_size = Vector2(extent, extent)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0, size / 24.0)
		match glyph:
			"cup":
				draw_polyline(PackedVector2Array([Vector2(6,5),Vector2(2,5),Vector2(2,8),Vector2(4,11),Vector2(8,12)]),ink,1.8,true)
				draw_polyline(PackedVector2Array([Vector2(18,5),Vector2(22,5),Vector2(22,8),Vector2(20,11),Vector2(16,12)]),ink,1.8,true)
				draw_colored_polygon(PackedVector2Array([Vector2(5,2),Vector2(19,2),Vector2(18,10),Vector2(15,14),Vector2(12,16),Vector2(9,14),Vector2(6,10)]),ink)
				draw_line(Vector2(12,14),Vector2(12,20),ink,2.4,true)
				draw_line(Vector2(7,21),Vector2(17,21),ink,2.4,true)
				draw_line(Vector2(8,4),Vector2(9,10),Color.WHITE,1.4,true)
			"СНАЙПЕР":
				draw_arc(Vector2(12,12),8,0,TAU,32,ink,2,true)
				for axis in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT]:
					draw_line(Vector2(12,12)+axis*4,Vector2(12,12)+axis*12,ink,2,true)
			"ЭНТРИ":
				draw_colored_polygon(PackedVector2Array([Vector2(13,1),Vector2(4,14),Vector2(11,14),
					Vector2(8,23),Vector2(21,9),Vector2(13,9),Vector2(17,1)]),ink)
			"САППОРТ":
				draw_polyline(PackedVector2Array([Vector2(12,2),Vector2(21,5),Vector2(19,15),
					Vector2(12,22),Vector2(5,15),Vector2(3,5),Vector2(12,2)]),ink,2,true)
				draw_line(Vector2(12,7),Vector2(12,15),ink,2,true)
				draw_line(Vector2(8,11),Vector2(16,11),ink,2,true)
			"КАПИТАН":
				for y in [4,11]:
					draw_polyline(PackedVector2Array([Vector2(3,y+6),Vector2(12,y),Vector2(21,y+6)]),ink,3,true)
			"РИФЛЕР":
				for x in [5,12,19]:
					draw_colored_polygon(PackedVector2Array([Vector2(x-2,19),Vector2(x-2,7),
						Vector2(x,2),Vector2(x+2,7),Vector2(x+2,19)]),ink)
					draw_line(Vector2(x-2,21),Vector2(x+2,21),ink,1.5,true)
			"clock":
				draw_arc(Vector2(12,12),9,0,TAU,36,ink,1.8,true)
				draw_polyline(PackedVector2Array([Vector2(12,6),Vector2(12,12),Vector2(16,14)]),ink,1.8,true)
			"people":
				draw_circle(Vector2(9,8),4,ink,false,1.8,true)
				draw_arc(Vector2(9,21),7,PI,TAU,20,ink,1.8,true)
				draw_arc(Vector2(15,8),4,-1.2,1.2,16,ink,1.8,true)
				draw_arc(Vector2(15,21),7,-1.25,0,12,ink,1.8,true)
			"chart":
				for i in 3:
					draw_line(Vector2(5+7*i,20),Vector2(5+7*i,14-5*i),ink,3.8,true)
			"target":
				for r in [4,9]: draw_arc(Vector2(12,12),r,0,TAU,32,ink,1.8,true)
				draw_line(Vector2(12,12),Vector2(22,2),ink,2,true)

static func figures(base: Font) -> FontVariation:
	var numbers := FontVariation.new()
	numbers.base_font = base
	numbers.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	return numbers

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
	label.set_meta(&"nr_exact_design",true)
	label.text = value
	label.add_theme_font_override("font", BOLD if heavy else BODY)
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
	button.set_meta(&"nr_exact_design",true)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", BOLD)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", skin(ORANGE if active else RAISED, Color.TRANSPARENT, 6, pad))
	button.add_theme_stylebox_override("hover", skin(Color("#38281f") if active else Color("#292c31"), ORANGE, 5, pad))
	button.add_theme_stylebox_override("pressed", skin(Color("#4b3127"), ORANGE, 5, pad))
	button.add_theme_stylebox_override("hover_pressed", skin(Color("#4b3127"), ORANGE, 5, pad))
	button.add_theme_stylebox_override("disabled", skin(Color("#1b1e24"), Color.TRANSPARENT, 6, pad))
	button.add_theme_stylebox_override("focus", skin(Color.TRANSPARENT, INK, 5, pad))
	button.add_theme_color_override("font_color", BG if active else INK)
	button.add_theme_color_override("font_focus_color", Color("#ff995f") if active else INK)
	button.add_theme_color_override("font_hover_color", Color("#ff995f") if active else INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_hover_pressed_color", INK)
	button.add_theme_color_override("font_disabled_color", Color("#79808e"))

static func option(button: OptionButton) -> void:
	action(button)
	button.fit_to_longest_item = true
	button.add_theme_stylebox_override("normal", skin(RAISED, Color.TRANSPARENT, 6, 10))
	var popup := button.get_popup()
	popup.add_theme_font_override("font", BODY)
	popup.add_theme_font_size_override("font_size", 14)
	popup.add_theme_stylebox_override("panel", skin(PANEL, EDGE, 5, 8, 6))
	popup.add_theme_stylebox_override("hover", skin(RAISED, EDGE, 4, 6))
	popup.add_theme_color_override("font_color", INK)
	popup.add_theme_color_override("font_hover_color", ORANGE)

static func heading(parent: Control, sections: HFlowContainer, back: Button) -> void:
	var line := flow(parent, 24)
	var heading_row := row(line, 12)
	heading_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	heading_row.add_child(Mark.new("cup", ORANGE, 32))
	text(heading_row, "Сезонный рейтинг FACEIT", 30, INK, true).add_theme_font_override("font", DISPLAY)
	sections.reparent(line)
	sections.custom_minimum_size.x = 420
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sections.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action(back)
	back.custom_minimum_size = Vector2(201, 40)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(back)

# Season tabs retain native section navigation and selected state. Restore their
# approved border-bottom treatment after the common workspace toggle handler.
static func tabs(bar: HFlowContainer) -> void:
	for child in bar.get_children():
		if not child is Button: continue
		var b:=child as Button
		b.set_meta(&"nr_exact_design",true)
		b.custom_minimum_size=Vector2(122 if b.name!="PageSection_MINE" else 168,42)
		b.add_theme_font_override("font", BOLD if b.button_pressed else BODY)
		b.add_theme_font_size_override("font_size",17)
		var normal:=skin(Color.TRANSPARENT,Color.TRANSPARENT,0,14)
		if b.button_pressed:
			normal.border_color=ORANGE
			normal.border_width_bottom=3
		b.add_theme_stylebox_override("normal",normal)
		b.add_theme_stylebox_override("pressed",normal)
		b.add_theme_stylebox_override("hover",skin(Color("#24221f"),Color.TRANSPARENT,4,14))
		b.add_theme_stylebox_override("hover_pressed",normal)
		b.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,4,14))
		var ink:=INK if b.button_pressed else MUTED
		for state in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_hover_pressed_color"]:
			b.add_theme_color_override(state,ink)

class HeroArt extends ColorRect:
	const LIGHT = preload("res://scripts/faceit_season/podium.gdshader")

	func _init(accent: Color, light_x: float, intensity: float, banner: bool = false) -> void:
		color = accent
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lighting := ShaderMaterial.new()
		lighting.shader = LIGHT
		lighting.set_shader_parameter("light_x", light_x)
		lighting.set_shader_parameter("intensity", intensity)
		lighting.set_shader_parameter("banner", banner)
		material = lighting
		resized.connect(func(): lighting.set_shader_parameter("extent", size))

class ChaseBar extends Control:
	var ratio:=0.0
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var xx:=clampf(ratio,0.0,1.0)*size.x
		draw_line(Vector2(0,7),Vector2(size.x,7),Color("#454047"),4,true)
		draw_line(Vector2(0,7),Vector2(xx,7),ORANGE,4,true)
		draw_circle(Vector2(xx,7),4,Color("#ffb37d"))
		draw_circle(Vector2(xx,7),2.8,ORANGE)
		draw_line(Vector2(size.x,1),Vector2(size.x,13),GOLD,1,true)
