extends Control
## Shared, non-interactive place marker. A missing rank is not a fourth medal.
const MEDALS := [Color("#FFD177"), Color("#C7D9F0"), Color("#ECA379")]
const MUTED := Color("#9CAFC6")
const AMBER := Color("#FF993D")
var _place: int

static func create(rank: int, own: bool, side: int = 42) -> Control:
	var badge := new()
	badge._place = rank
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.custom_minimum_size = Vector2(side, side)
	var number := Label.new()
	number.text = str(rank) if rank > 0 else "—"
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.add_theme_font_size_override("font_size", clampi(roundi(side * 0.49), 14, 21) if rank in [1, 2, 3] else (16 if rank >= 1000 else 18))
	number.add_theme_color_override("font_color", MEDALS[rank - 1] if rank in [1, 2, 3] else (AMBER if own else MUTED))
	badge.add_child(number)
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	badge.custom_minimum_size.x = maxf(side, number.get_combined_minimum_size().x)
	return badge

func _draw() -> void:
	if _place not in [1, 2, 3]:
		return
	var tint: Color = MEDALS[_place - 1]
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.48
	var points := PackedVector2Array()
	for i in 6:
		points.append(center + Vector2.UP.rotated(i * TAU / 6) * radius)
	draw_colored_polygon(points, Color("#0C131F").lerp(tint, 0.15))
	# Faceted metallic rim. Only three of these are drawn on a page.
	for i in 6:
		var a := points[i]
		var b := points[(i + 1) % 6]
		var light := [0.26, -0.18, -0.32, 0.04, -0.10, 0.40]
		var face := tint.lightened(light[i]) if light[i] >= 0.0 else tint.darkened(-light[i])
		draw_colored_polygon(PackedVector2Array([a, b, b.lerp(center, 0.14), a.lerp(center, 0.14)]), face)
	points.append(points[0])
	draw_polyline(points, Color(tint, 0.78), 1.0, true)
