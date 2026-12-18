extends Control
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
var samples: Array = []
const LINE := Color("#b9f447")
const GRID := Color("#344051")
const MUTED := Color("#a5b5c5")

func setup(values: Array) -> void:
	samples=values
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(0,116)
	queue_redraw()

func _draw() -> void:
	if size.x<20 or size.y<20 or samples.size()<2: return
	var first_day := int(samples[0][0])
	var last_day := int(samples[-1][0])
	var low := int(samples[0][1])
	var high := low
	for sample in samples:
		low=mini(low,int(sample[1]))
		high=maxi(high,int(sample[1]))
	var margin := maxi(maxi(1,roundi(float(high-low)*0.12)),roundi(float(high)*0.005))
	low=maxi(0,low-margin)
	high+=margin
	var rect := Rect2(90,16,maxf(1.0,size.x-96),maxf(1.0,size.y-46))
	var font := get_theme_default_font()
	for i in range(3):
		var y := rect.position.y+rect.size.y*float(i)/2.0
		draw_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),GRID,1)
		var label := "$%d"%roundi(lerpf(float(high),float(low),float(i)/2.0))
		draw_string(font,Vector2(1,y+4),label,HORIZONTAL_ALIGNMENT_LEFT,86,CHART_FONT_SIZE,MUTED)
	var points := PackedVector2Array()
	for sample in samples:
		var x := rect.position.x+rect.size.x*float(int(sample[0])-first_day)/float(maxi(1,last_day-first_day))
		var y := rect.end.y-rect.size.y*float(int(sample[1])-low)/float(maxi(1,high-low))
		points.append(Vector2(x,y))
	var fill := PackedVector2Array(points)
	fill.append(Vector2(points[-1].x,rect.end.y))
	fill.append(Vector2(points[0].x,rect.end.y))
	draw_colored_polygon(fill,Color(0.73,0.96,0.28,0.10))
	draw_polyline(points,LINE,2.0,true)
	draw_circle(points[-1],3.5,LINE)
	var left := str(first_day)
	var right := str(last_day)
	draw_string(font,Vector2(rect.position.x,size.y-3),left,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
	var right_w := font.get_string_size(right,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x
	draw_string(font,Vector2(size.x-right_w-4,size.y-3),right,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
