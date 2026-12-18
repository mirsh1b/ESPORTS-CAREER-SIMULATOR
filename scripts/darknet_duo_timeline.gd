extends Control
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
# A read-only daily timeline. Layout is derived from actual planner windows.
const TRACK:=Color("#26313e")
const GRID:=Color("#495566")
const AVAILABLE:=Color("#83d3a3")
const NOW:=Color("#eab875")
const MUTED:=Color("#a6adbb")
var windows: Array=[]
var current_minute: int=-1

func setup(ranges: Array,minute: int=-1) -> void:
	name="DarknetDuoTimeline"
	windows=ranges.duplicate(true)
	current_minute=minute
	custom_minimum_size.y=46
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	if size.x<50: return
	var width:=size.x-40.0
	var left:=20.0
	var y:=10.0
	var track:=StyleBoxFlat.new()
	track.bg_color=TRACK
	track.set_corner_radius_all(4)
	draw_style_box(track,Rect2(left,y,width,12.0))
	var window_skin:=StyleBoxFlat.new()
	window_skin.bg_color=AVAILABLE
	window_skin.set_corner_radius_all(3)
	for row in windows:
		if not row is Dictionary: continue
		var a:=clampi(int(row.get("start",0)),0,1440)
		var b:=clampi(int(row.get("end",0)),a,1440)
		if b>a:
			draw_style_box(window_skin,Rect2(left+width*float(a)/1440.0,y,width*float(b-a)/1440.0,12.0))
	var font:=get_theme_default_font()
	var hours: Array=[0,6,12,18,24] if size.x>=300 else [0,12,24]
	for hour in hours:
		var x:=left+width*float(hour)/24.0
		draw_line(Vector2(x,y+13),Vector2(x,y+17),GRID,1)
		var label:="%02d:00"%hour
		var length:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x
		draw_string(font,Vector2(clampf(x-length/2.0,0.0,maxf(0.0,size.x-length)),39),label,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
	if current_minute>=0 and current_minute<1440:
		var x:=left+width*float(current_minute)/1440.0
		draw_line(Vector2(x,y-4),Vector2(x,y+15),NOW,2.0)
		draw_circle(Vector2(x,y-4),2.5,NOW,true,-1,true)
