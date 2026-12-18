extends Control
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
# Newest-first settlement feed becomes an oldest-first Elo series.
# No fabricated starting point or interpolation across missing records.
const GRID := Color("#353b49")
const MUTED := Color("#a6adbb")
const GREEN := Color("#83d3a3")
const RED := Color("#f35c66")
const LINE := Color("#83b9e8")
var series: Array = []
var target_elo := 0

static func samples(recent: Array) -> Array:
	var result: Array=[]
	for entry in recent.slice(0,12):
		if entry is Dictionary and entry.has("elo") and entry.has("delta"):
			result.push_front({"elo":int(entry["elo"]),"delta":int(entry["delta"]),"day":int(entry.get("day",0))})
	return result

static func bounds(points: Array,goal: int) -> Vector2i:
	var low:=goal
	var high:=goal
	for point in points:
		low=mini(low,int(point["elo"]))
		high=maxi(high,int(point["elo"]))
	low=floori(float(low-20)/25.0)*25
	high=ceili(float(high+20)/25.0)*25
	return Vector2i(low,maxi(low+50,high))

func setup(recent: Array,goal: int) -> void:
	name="DarknetEloChart"
	series=samples(recent)
	target_elo=goal
	custom_minimum_size.y=154
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _y(value: int,axis: Vector2i,plot: Rect2) -> float:
	return plot.end.y-plot.size.y*float(value-axis.x)/float(axis.y-axis.x)

func _draw() -> void:
	if series.is_empty() or size.x<160: return
	var font:=get_theme_default_font()
	var plot:=Rect2(Vector2(70,16),Vector2(size.x-86,size.y-48))
	var axis:=bounds(series,target_elo)
	for i in range(3):
		var value:=roundi(lerpf(float(axis.x),float(axis.y),float(i)/2.0))
		var y:=_y(value,axis,plot)
		draw_line(Vector2(plot.position.x,y),Vector2(plot.end.x,y),GRID,1)
		draw_string(font,Vector2(3,y+4),str(value),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
	var goal_y:=_y(target_elo,axis,plot)
	for x in range(int(plot.position.x),int(plot.end.x),12):
		draw_line(Vector2(x,goal_y),Vector2(minf(x+6,plot.end.x),goal_y),GREEN,1)
	var points:=PackedVector2Array()
	for i in range(series.size()):
		var x:=plot.get_center().x if series.size()==1 else lerpf(plot.position.x,plot.end.x,float(i)/float(series.size()-1))
		points.append(Vector2(x,_y(int(series[i]["elo"]),axis,plot)))
	if points.size()>1: draw_polyline(points,LINE,2.0,true)
	for i in range(points.size()):
		var delta:=int(series[i]["delta"])
		draw_circle(points[i],4.0,GREEN if delta>0 else (RED if delta<0 else MUTED),true,-1,true)
	var first:=str(series[0]["day"])
	var last:=str(series[-1]["day"])
	draw_string(font,Vector2(plot.position.x,size.y-5),first,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
	if series.size()>1:
		var width:=font.get_string_size(last,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x
		draw_string(font,Vector2(plot.end.x-width,size.y-5),last,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
