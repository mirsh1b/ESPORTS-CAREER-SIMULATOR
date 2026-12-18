extends Control
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
# Daily measurements; missing rates are gaps, not zeros or interpolations.
var points: Array=[]
var metric := 0
var unit := ""
var studio_mode := false
const Studio = preload("res://scripts/dm_studio.gd")
const SessionClock = preload("res://scripts/dm_session_clock.gd")
const View = preload("res://scripts/dm_progress_view.gd")
var hover_index := -1
var empty_message := ""

func _ready() -> void:
	mouse_exited.connect(func():
		hover_index=-1
		queue_redraw())

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var area := _plot()
		var next := clampi(floori((event.position.x-area.position.x)/area.size.x*points.size()),0,points.size()-1) if not points.is_empty() and area.has_point(event.position) else -1
		if next!=hover_index:
			hover_index=next
			queue_redraw()

func configure(data: Array,kind: int,suffix: String) -> void:
	points=data
	hover_index=-1
	metric=kind
	unit=suffix
	custom_minimum_size.y=158
	mouse_filter=Control.MOUSE_FILTER_PASS
	queue_redraw()

func _value(p: Dictionary) -> float:
	if not bool(p.get("known",false)): return -1.0
	if metric in [0,1] and not View.known(p,"minutes"): return -1.0
	if metric in [1,2] and not View.known(p,"k"): return -1.0
	if metric==2 and not View.known(p,"hs"): return -1.0
	if metric==3 and not View.known(p,"gain"): return -1.0
	var minutes := float(SessionClock.total_ticks(p))/SessionClock.MINUTE
	var kills := int(p.get("k",0))
	match metric:
		0: return -1.0 if minutes<=0 and int(p.get("sessions",0))>0 else minutes
		1: return float(kills)/minutes if minutes>0 and not SessionClock.partly_measured(p) else -1.0
		2: return 100.0*float(p.get("hs",0))/kills if kills>0 else -1.0
		3:
			var gain := 0.0
			for v in p.get("gain",{}).values(): gain+=float(v)
			return gain
	return -1.0

func _format(v: float) -> String:
	if metric==0: return SessionClock.format_ticks(roundi(v*SessionClock.MINUTE))
	return ("%.0f" if metric==2 else ("%.3f" if metric==3 else "%.2f"))%v+unit

func _plot() -> Rect2:
	return Rect2(86,25,maxf(1.0,size.x-99),maxf(1.0,size.y-55))

func _draw() -> void:
	var area := _plot()
	var font := get_theme_default_font()
	var accent := Studio.ICE if metric in [1,3] else Studio.MINT
	var peak := 0.0
	var peak_idx := -1
	var measured := false
	var values := PackedFloat64Array()
	for p in points:
		var value := _value(p)
		values.append(value)
		if value>peak:
			peak=value
			peak_idx=values.size()-1
		measured=measured or value>0.0 or (value==0.0 and metric!=0 and (SessionClock.total_ticks(p)>0 or (metric==2 and int(p.get("k",0))>0)))
	if not measured:
		draw_string(font,Vector2(0,area.get_center().y+4),empty_message,HORIZONTAL_ALIGNMENT_CENTER,size.x,CHART_FONT_SIZE,Studio.MUTE)
		return
	# At short durations keep a visible seconds-scale axis; ordinary days
	# still carry an integral minute step.
	var ticks := 4 if area.size.y>=140 else 2
	var scale_y := 100.0 if metric==2 else (0.01 if metric==3 else 1.0)
	scale_y=maxf(peak,scale_y)
	if metric==0:
		if peak>0.0 and peak<1.0:
			var quantum := 1.0/SessionClock.MINUTE if peak<0.1 else 1.0/60.0
			scale_y=ceilf(peak/(quantum*ticks))*quantum*ticks
		else:
			scale_y=ceilf(scale_y/ticks)*ticks
	for i in range(ticks+1):
		var y := area.end.y-area.size.y*float(i)/ticks
		draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),Studio.EDGE)
		draw_string(font,Vector2(0,y+5),_format(scale_y*float(i)/ticks),HORIZONTAL_ALIGNMENT_RIGHT,76,CHART_FONT_SIZE,Studio.MUTE)
	var step := area.size.x/points.size()
	var prev := Vector2.ZERO
	var has_prev := false
	var dates := clampi(floori(area.size.x/126.0),2,8)
	var stride := maxi(1,ceili(float(points.size()-1)/(dates-1)))
	for i in range(points.size()):
		var x := area.position.x+step*(float(i)+0.5)
		var last := points.size()-1
		if i==0 or i==last or (i%stride==0 and (last-i)*step>74):
			var label_x := clampf(x-34,area.position.x,maxf(area.position.x,area.end.x-68))
			var date := str(points[i].get("label",points[i]["day"]))
			draw_string(font,Vector2(label_x,size.y-5),date,HORIZONTAL_ALIGNMENT_CENTER,68,CHART_FONT_SIZE,Studio.MUTE)
		var v := values[i]
		var hover := i==hover_index
		if hover:
			draw_rect(Rect2(x-step*0.5,area.position.y,step,area.size.y),Color(accent,0.07))
			draw_line(Vector2(x,area.position.y),Vector2(x,area.end.y),Color(accent,0.7),1.0,true)
		if v<0:
			has_prev=false
			continue
		var point := Vector2(x,area.end.y-area.size.y*v/scale_y)
		var tone := Studio.INK if hover else accent
		if metric in [0,3]:
			var width := minf(82.0,maxf(1.0,step*0.66))
			if v>0:
				var bounds := Rect2(x-width/2,point.y,width,maxf(1.0,area.end.y-point.y))
				draw_rect(bounds,Color(tone,0.82 if hover or i==peak_idx else 0.45))
				draw_rect(Rect2(bounds.position,Vector2(width,minf(4,bounds.size.y))),tone)
			elif bool(points[i].get("known",false)):
				draw_line(point-Vector2(width*0.4,0),point+Vector2(width*0.4,0),Studio.MUTE,1.5)
		else:
			if has_prev:
				if studio_mode and (point.y<area.end.y or prev.y<area.end.y):
					var area_fill := PackedVector2Array([prev,point])
					if point.y<area.end.y: area_fill.append(Vector2(x,area.end.y))
					if prev.y<area.end.y: area_fill.append(Vector2(prev.x,area.end.y))
					draw_colored_polygon(area_fill,Color(accent,0.12))
				draw_line(prev,point,accent,2.4,true)
			draw_circle(point,4.0 if hover else clampf(step*0.26,1.75,3.8),tone)
		if hover or (hover_index<0 and i==peak_idx and size.x>=420):
			var label_x := clampf(x-42,area.position.x,maxf(area.position.x,area.end.x-84))
			draw_string(font,Vector2(label_x,point.y-7),_format(v),HORIZONTAL_ALIGNMENT_CENTER,84,CHART_FONT_SIZE,tone)
		prev=point
		has_prev=true

func _get_tooltip(at_position: Vector2) -> String:
	if points.is_empty(): return ""
	var area := _plot()
	if not area.has_point(at_position): return ""
	var i := clampi(floori((at_position.x-area.position.x)/area.size.x*points.size()),0,points.size()-1)
	var p: Dictionary=points[i]
	var v := _value(p)
	var caption := str(p.get("label",p["day"]))
	if v<0: return caption+"  ·  Нет данных"
	var description: String=["Время (мин:сек)","K/min","HS","Прирост навыков"][metric]
	var note := "%s  ·  %s: %s"%[caption,description,_format(v)]
	if p.has("sessions"): note+="\nСессии: %d  ·  K / D: %s / %s"%[p["sessions"],View.count_text(p,"k"),View.count_text(p,"d")]
	if metric==0 and SessionClock.partly_measured(p): note+="\n"+SessionClock.PARTIAL_HINT
	return note
