extends Control
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT

var samples: Array = []
var column := 1
var tint := Color("#65d9e3")
var ru := true

func setup(data: Array, metric: int, language: String) -> void:
	samples = data
	column = metric
	ru = language=="ru"
	tint = Color("#65d9e3") if metric==1 else Color("#bcf06a")
	custom_minimum_size = Vector2(0,130)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _ready() -> void:
	resized.connect(queue_redraw)

func _draw() -> void:
	var rows: Array = samples.filter(func(row): return float(row[column])>=0.0)
	if rows.is_empty(): return
	var min_day := float(rows[0][0])
	var max_day := float(rows[-1][0])
	var divisor := 1.0 if column==1 else 10.0
	var low := INF
	var high := -INF
	for row in rows:
		low = minf(low,float(row[column])/divisor)
		high = maxf(high,float(row[column])/divisor)
	var step := 100.0 if column==1 else 5.0
	low = floorf(low/step)*step
	high = maxf(low+step,ceilf(high/step)*step)
	var left := 56.0
	var right := maxf(left+1,size.x-10)
	var top := 14.0
	var bottom := maxf(top+1,size.y-30)
	var font := ThemeDB.fallback_font
	for i in range(3):
		var ratio := float(i)/2.0
		var y := lerpf(bottom,top,ratio)
		draw_line(Vector2(left,y),Vector2(right,y),Color("#354353"),1)
		draw_string(font,Vector2(2,y+4),str(roundi(lerpf(low,high,ratio))),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#bac9da"))
	var line := PackedVector2Array()
	for row in rows:
		var x := lerpf(left,right,(float(row[0])-min_day)/maxf(1.0,max_day-min_day)) if max_day>min_day else (left+right)*0.5
		line.append(Vector2(x,lerpf(bottom,top,(float(row[column])/divisor-low)/(high-low))))
	if line.size()>1: draw_polyline(line,tint,2,true)
	for point in line:
		if line.size()<100: draw_circle(point,2.4,tint)
	var prefix := "День " if ru else "Day "
	draw_string(font,Vector2(left,bottom+20),prefix+str(int(min_day)),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#bac9da"))
	if max_day>min_day:
		var last := prefix+str(int(max_day))
		draw_string(font,Vector2(right-font.get_string_size(last,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x,bottom+20),last,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#bac9da"))
