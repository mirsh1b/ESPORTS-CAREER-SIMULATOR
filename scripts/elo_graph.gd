extends Control
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
const UI = preload("res://scripts/interface_ui.gd")
var language := "ru"

var values: Array[float] = []

func set_values(history: Array) -> void:
	values.clear()
	for i in range(maxi(0, history.size()-50), history.size()):
		var entry: Variant = history[i]
		if entry is Dictionary and (entry.get("elo") is int or entry.get("elo") is float) and is_finite(float(entry["elo"])):
			values.append(float(entry["elo"]))
	queue_redraw()

func _ready() -> void:
	custom_minimum_size = Vector2(0, 150)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var font: Font = UI.make_theme().default_font if UI.make_theme().default_font != null else ThemeDB.fallback_font
	var color := Color("#bac9da")
	if values.size() < 2:
		draw_string(font, Vector2(16, 40), UI.translate("Complete two tracked matches to see your ELO trend.",language), HORIZONTAL_ALIGNMENT_LEFT, -1, CHART_FONT_SIZE, color)
		return
	var bounds := chart_bounds()
	var low := bounds.x
	var high := bounds.y
	var plot := Rect2(Vector2(68, 18), Vector2(maxf(1.0, size.x-92.0), maxf(1.0, size.y-49.0)))
	for j in range(5):
		var frac := float(j) / 4.0
		var y := plot.position.y + frac * plot.size.y
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color(0.15, 0.18, 0.22))
		draw_string(font, Vector2(5, y+5), str(roundi(lerpf(high, low, frac))), HORIZONTAL_ALIGNMENT_LEFT, -1, CHART_FONT_SIZE, color)
	var points := PackedVector2Array()
	for i in range(values.size()):
		var x := plot.position.x + float(i) / float(values.size()-1) * plot.size.x
		var y := plot.position.y + (high-values[i])/(high-low)*plot.size.y
		points.append(Vector2(x,y))
	# Fill individual non-degenerate trapezoids: no duplicate baseline vertices.
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		if a.y >= plot.end.y-0.01 and b.y >= plot.end.y-0.01:
			continue
		var area := PackedVector2Array([a,b])
		if b.y < plot.end.y-0.01:
			area.append(Vector2(b.x,plot.end.y))
		if a.y < plot.end.y-0.01:
			area.append(Vector2(a.x,plot.end.y))
		draw_colored_polygon(area,Color(0.12,0.82,0.91,0.09))
	draw_polyline(points, Color(0.14,0.89,0.96,0.16), 6.0, true)
	draw_polyline(points, Color("#29e8f4"), 2.1, true)
	for point in points:
		draw_circle(point, 2.4, Color("#29e8f4"))
	draw_circle(points[points.size()-1], 4.0, Color("#b5faff"))
	draw_string(font, Vector2(plot.position.x, size.y-5), UI.translate("EARLIER",language), HORIZONTAL_ALIGNMENT_LEFT, -1, CHART_FONT_SIZE, color)
	var now := UI.translate("NOW",language)
	draw_string(font, Vector2(plot.end.x-font.get_string_size(now,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x, size.y-5), now, HORIZONTAL_ALIGNMENT_LEFT, -1, CHART_FONT_SIZE, color)


func chart_bounds() -> Vector2:
	if values.is_empty():
		return Vector2(0,25)
	var low := floorf(float(values.min())/25.0)*25.0
	var high := ceilf(float(values.max())/25.0)*25.0
	if high <= low:
		low -= 25.0
		high += 25.0
	return Vector2(low,high)
