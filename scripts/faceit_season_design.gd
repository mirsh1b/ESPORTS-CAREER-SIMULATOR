extends RefCounted
## Season-only presentation. Every value and navigation callback belongs to the caller.
const BODY := preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD := preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const DISPLAY := preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
const BG := Color("#111113")
const PANEL := Color("#181a1e")
const RAISED := Color("#202227")
const EDGE := Color("#2d3036")
const INK := Color("#f3f4f6")
const MUTED := Color("#92959f")
const ORANGE := Color("#ff5900")
const GREEN := Color("#30c97b")
const RED := Color("#e05a5e")
const GOLD := Color("#d8ae5d")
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
	button.add_theme_stylebox_override("normal", skin(Color("#2c231e") if active else RAISED, Color("#744021") if active else EDGE, 5, pad))
	button.add_theme_stylebox_override("hover", skin(Color("#38281f") if active else Color("#292c31"), ORANGE, 5, pad))
	button.add_theme_stylebox_override("pressed", skin(Color("#4b3127"), ORANGE, 5, pad))
	button.add_theme_stylebox_override("hover_pressed", skin(Color("#4b3127"), ORANGE, 5, pad))
	button.add_theme_stylebox_override("disabled", skin(BG, EDGE, 5, pad))
	button.add_theme_stylebox_override("focus", skin(Color.TRANSPARENT, INK, 5, pad))
	button.add_theme_color_override("font_color", Color("#ff995f") if active else INK)
	button.add_theme_color_override("font_focus_color", Color("#ff995f") if active else INK)
	button.add_theme_color_override("font_hover_color", Color("#ff995f") if active else INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_hover_pressed_color", INK)
	button.add_theme_color_override("font_disabled_color", Color("#62666e"))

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

static func heading(parent: Control, sections: HFlowContainer, back: Button) -> void:
	var line := flow(parent, 24)
	text(line, "Сезонный рейтинг FACEIT", 30, INK, true)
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
		var normal:=skin(Color("#24221f") if b.button_pressed else Color.TRANSPARENT,Color.TRANSPARENT,4,14)
		if b.button_pressed:
			normal.border_color=ORANGE
			normal.border_width_bottom=3
		b.add_theme_stylebox_override("normal",normal)
		b.add_theme_stylebox_override("pressed",normal)
		b.add_theme_stylebox_override("hover",skin(Color("#24221f"),Color.TRANSPARENT,4,14))
		b.add_theme_stylebox_override("hover_pressed",normal)
		b.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,4,14))
		var ink:=Color("#ff8a46") if b.button_pressed else Color("#a7aab3")
		for state in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_hover_pressed_color"]:
			b.add_theme_color_override(state,ink)

# Native procedural decorative layer, not a bitmap. It never handles input.
class HeroArt extends Control:
	var accent := GOLD
	var champion := false
	var personal := false
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var w:=size.x
		var h:=size.y
		if w<12 or h<12: return
		var base:=Color("#211d1a") if champion else (Color("#201d1b") if personal else Color("#17191d"))
		var top:=Color("#4e3822") if champion else (Color("#3a271b") if personal else Color("#33383e"))
		var s:=StyleBoxFlat.new()
		s.bg_color=base
		s.border_color=accent.darkened(0.52) if champion or personal else EDGE
		s.set_border_width_all(1)
		s.set_corner_radius_all(7)
		draw_style_box(s,Rect2(Vector2.ZERO,size))
		for y in range(24):
			var t:=float(y)/24.0
			var yy:=3.0+t*(h-6.0)
			var col:=base.lerp(top,pow(1.0-t,1.4)*0.66)
			draw_rect(Rect2(3.0,yy,w-6.0,(h-6.0)/24.0+1),col)
		var sheen:=Color("#302921") if champion else (Color("#2b251e") if personal else Color("#22252a"))
		var shade:=Color("#261f1b") if champion else (Color("#211e1b") if personal else Color("#1c2025"))
		draw_colored_polygon(PackedVector2Array([Vector2(w*.48,3),Vector2(w*.62,3),Vector2(w*.38,h-3),Vector2(w*.24,h-3)]),sheen)
		draw_colored_polygon(PackedVector2Array([Vector2(w*.64,3),Vector2(w*.67,3),Vector2(w*.44,h-3),Vector2(w*.41,h-3)]),shade)
		draw_line(Vector2(8,1.5),Vector2(w-8,1.5),accent,2.0 if champion else 1.0,true)
		if champion:
			draw_line(Vector2(8,4),Vector2(w-8,4),Color("#76532d"),1.0,true)
			draw_colored_polygon(PackedVector2Array([Vector2(w-50,3),Vector2(w-8,3),Vector2(w-8,16),Vector2(w-20,16)]),Color("#7e582b"))
			draw_line(Vector2(w-50,3),Vector2(w-20,16),accent,1.0,true)
		if personal:
			draw_rect(Rect2(1,12,3,36),ORANGE)

class Crown extends Control:
	func _ready() -> void: mouse_filter=Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_polyline(PackedVector2Array([Vector2(1,6),Vector2(4,14),Vector2(18,14),Vector2(21,6),Vector2(14,9),Vector2(11,2),Vector2(7,9),Vector2(1,6)]),GOLD,1.6,true)
		draw_line(Vector2(4,17),Vector2(18,17),GOLD,1.4,true)

class ChaseBar extends Control:
	var ratio:=0.0
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var xx:=clampf(ratio,0.0,1.0)*size.x
		draw_line(Vector2(0,7),Vector2(size.x,7),Color("#303238"),5,true)
		draw_line(Vector2(0,7),Vector2(xx,7),ORANGE,5,true)
		draw_circle(Vector2(xx,7),4,Color("#ffb37d"))
		draw_circle(Vector2(xx,7),2.8,ORANGE)
		draw_line(Vector2(size.x,1),Vector2(size.x,13),GOLD,1,true)
