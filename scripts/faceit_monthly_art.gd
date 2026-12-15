extends Control

# Native, non-interactive ornaments. No raster imports, polling or per-frame animation.
enum Mark { CUP, MEDAL, BOARD, SEARCH, PROGRESS, PODIUM, RULES, HISTORY }
var kind := Mark.CUP
var tint := Color.WHITE

static func make(parent: Control, symbol: Mark, ink: Color, extent: float) -> Control:
	var glyph := new()
	glyph.kind = symbol
	glyph.tint = ink
	glyph.custom_minimum_size = Vector2.ONE * extent
	glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(glyph)
	return glyph

func _draw() -> void:
	var scale_factor := minf(size.x, size.y) / 100.0
	draw_set_transform((size - Vector2.ONE * 100.0 * scale_factor) * 0.5, 0.0, Vector2.ONE * scale_factor)
	match kind:
		Mark.CUP: _cup()
		Mark.MEDAL: _medal()
		Mark.BOARD:
			for y in [22, 50, 78]:
				draw_circle(Vector2(15, y), 6, tint, true, -1, true)
				draw_line(Vector2(32, y), Vector2(90, y), tint, 9, true)
		Mark.SEARCH:
			draw_arc(Vector2(42, 42), 30, 0.0, TAU, 28, tint, 9, true)
			draw_line(Vector2(63, 63), Vector2(90, 90), tint, 10, true)
		Mark.PROGRESS:
			draw_polyline(PackedVector2Array([Vector2(7, 76), Vector2(35, 44), Vector2(55, 59), Vector2(89, 19)]), tint, 9, true)
			draw_polyline(PackedVector2Array([Vector2(58, 19), Vector2(89, 19), Vector2(89, 50)]), tint, 9, true)
		Mark.PODIUM:
			draw_rect(Rect2(7, 45, 22, 38), Color(tint, 0.72))
			draw_rect(Rect2(39, 16, 22, 67), tint)
			draw_rect(Rect2(71, 57, 22, 26), Color(tint, 0.54))
		Mark.RULES:
			draw_rect(Rect2(19, 13, 62, 74), tint, false, 8, true)
			for y in [36, 52, 68]:
				draw_line(Vector2(33, y), Vector2(67 if y < 68 else 53, y), tint, 7, true)
		Mark.HISTORY:
			draw_arc(Vector2(52, 51), 37, -2.63, 2.71, 36, tint, 8, true)
			draw_polyline(PackedVector2Array([Vector2(18, 11), Vector2(18, 34), Vector2(41, 34)]), tint, 8, true)
			draw_polyline(PackedVector2Array([Vector2(52, 27), Vector2(52, 52), Vector2(68, 61)]), tint, 8, true)

func _medal() -> void:
	var center := Vector2(50, 45)
	draw_colored_polygon(PackedVector2Array([Vector2(22, 63), Vector2(51, 74), Vector2(38, 99), Vector2(29, 88), Vector2(14, 89)]), tint.darkened(0.35))
	draw_colored_polygon(PackedVector2Array([Vector2(78, 63), Vector2(49, 74), Vector2(62, 99), Vector2(71, 88), Vector2(86, 89)]), tint.darkened(0.22))
	draw_circle(center, 41, tint.darkened(0.28), true, -1, true)
	draw_circle(center, 38, tint, true, -1, true)
	draw_arc(center, 33, 2.85, 5.84, 24, tint.lightened(0.65), 4, true)
	draw_arc(center, 33, 0.05, 2.42, 24, tint.darkened(0.20), 3, true)

func _cup() -> void:
	var light := tint.lightened(0.58)
	var shade := tint.darkened(0.37)
	var base := Color("#121820")
	var center := Vector2(50, 49)
	draw_circle(center, 46, Color(tint, 0.08), true, -1, true)
	for side in [-1, 1]:
		var alpha := 0.34 if side == 1 else 0.68
		var start := 0.20 if side == 1 else PI + 0.20
		draw_arc(center, 47, start, start + PI - 0.40, 40, Color(tint, alpha), 1.4, true)
		# Folded handles, separate highlights on each facet.
		var a := Vector2(50 + side * 23, 27)
		var b := Vector2(50 + side * 37, 27)
		var c := Vector2(50 + side * 34, 41)
		var d := Vector2(50 + side * 20, 52)
		draw_polyline(PackedVector2Array([a, b, c, d]), shade, 5, true)
		draw_polyline(PackedVector2Array([a, b, c, d]), light, 2, true)
	draw_colored_polygon(PackedVector2Array([Vector2(44, 58), Vector2(56, 58), Vector2(54, 72), Vector2(66, 78), Vector2(34, 78), Vector2(46, 72)]), tint)
	draw_colored_polygon(PackedVector2Array([Vector2(50, 59), Vector2(56, 59), Vector2(54, 72), Vector2(66, 78), Vector2(50, 78)]), shade)
	draw_colored_polygon(PackedVector2Array([Vector2(24, 21), Vector2(76, 21), Vector2(70, 49), Vector2(60, 59), Vector2(50, 64), Vector2(40, 59), Vector2(30, 49)]), tint)
	draw_colored_polygon(PackedVector2Array([Vector2(24, 21), Vector2(34, 21), Vector2(41, 53), Vector2(50, 64), Vector2(30, 49)]), light)
	draw_colored_polygon(PackedVector2Array([Vector2(66, 21), Vector2(76, 21), Vector2(70, 49), Vector2(50, 64), Vector2(60, 52)]), shade)
	draw_line(Vector2(22, 21), Vector2(78, 21), light, 4, true)
	draw_colored_polygon(PackedVector2Array([Vector2(40, 40), Vector2(50, 29), Vector2(60, 40), Vector2(50, 52)]), base)
	draw_colored_polygon(PackedVector2Array([Vector2(45, 40), Vector2(50, 35), Vector2(55, 40), Vector2(50, 46)]), light)
	draw_rect(Rect2(32, 78, 36, 6), base)
	draw_line(Vector2(32, 78), Vector2(68, 78), light, 2, true)
	draw_line(Vector2(30, 84), Vector2(70, 84), tint, 2, true)
