extends Control
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT

# Profile-only charts: real samples, no textures, timers or invented values.
const INK := Color("#dbe6f2")
const MUTED := Color("#bdcbdc")
const GRID := Color("#344253")
const CYAN := Color("#44d4de")
const LIME := Color("#b9f447")
const BLUE := Color("#8cb3d7")
var mode := "RADAR"
var values: Array[float] = []
var captions := PackedStringArray()
var gauge_color := LIME
var faceit_palette := false

func set_faceit_palette() -> void:
	if faceit_palette: return
	faceit_palette=true
	queue_redraw()

func _surface_ink(legacy: Color,graphite: Color) -> Color:
	return graphite if faceit_palette else legacy

func _accent_ink() -> Color:
	return Color("#ff5500") if faceit_palette else CYAN

func configure(kind: String, data: Array, names: PackedStringArray = PackedStringArray(), tint: Color = LIME) -> void:
	mode = kind
	values.clear()
	# Missing or invalid samples remain gaps, never zero-rated matches.
	for value in data:
		values.append(float(value) if (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0 else NAN)
	captions = names
	gauge_color = tint
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 174 if mode == "RADAR" else (104 if mode == "TREND" else 102))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	queue_redraw()

func _ready() -> void:
	resized.connect(queue_redraw)

# Text fitting is measured in actual font pixels, including Cyrillic glyphs.
# Chart labels never claim more space than the control can provide.
static func fit_text(value: String, max_width: float, preferred: int, minimum: int = 9) -> Dictionary:
	var font := ThemeDB.fallback_font
	var font_size := maxi(minimum,preferred)
	while font_size>minimum and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>max_width:
		font_size-=1
	var text := value
	if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>max_width:
		if font.get_string_size("…",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>max_width:
			return {"text":"","size":font_size,"width":0.0}
		while not text.is_empty() and font.get_string_size(text+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>max_width:
			text=text.left(text.length()-1)
		text+="…"
	return {"text":text,"size":font_size,"width":font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x}

func _center_text(value: String, point: Vector2, font_size: int, color: Color, max_width: float = -1.0, minimum: int = 9) -> void:
	var limit := maxf(0.0,size.x-8.0) if max_width<0.0 else maxf(0.0,max_width)
	var fit := fit_text(value,limit,font_size,minimum)
	var width: float = fit["width"]
	if str(fit["text"]).is_empty(): return
	var x := clampf(point.x-width*0.5,4.0,maxf(4.0,size.x-4.0-width))
	var y := clampf(point.y,float(fit["size"]),maxf(float(fit["size"]),size.y-3.0))
	draw_string(ThemeDB.fallback_font,Vector2(x,y),fit["text"],HORIZONTAL_ALIGNMENT_LEFT,-1,int(fit["size"]),color)

func _draw() -> void:
	if size.x<=1.0 or size.y<=1.0: return
	match mode:
		"RADAR": _radar()
		"TREND", "RATING_TREND": _trend()
		_: _gauge()

func _empty_text() -> String:
	return captions[0] if not captions.is_empty() and not captions[0].is_empty() else "—"

func _radar() -> void:
	if values.size()!=5:
		_center_text("—",size*0.5,16,MUTED)
		return
	for value in values:
		if not is_finite(value):
			_center_text("—",size*0.5,16,MUTED)
			return
	var center := Vector2(size.x*0.5,size.y*0.48)
	var radius := maxf(6.0,minf(size.x*0.27,size.y*0.31))
	var axes := PackedVector2Array()
	for i in range(5):
		var angle := -PI*0.5+TAU*float(i)/5.0
		axes.append(Vector2.from_angle(angle))
	# A subdued outer surface separates the role envelope from card background.
	var outer := PackedVector2Array()
	for axis in axes: outer.append(center+axis*radius)
	draw_colored_polygon(outer,_surface_ink(Color("#1b2b3b"),Color("#252525")))
	for level in [0.25,0.5,0.75,1.0]:
		var ring := PackedVector2Array()
		for axis in axes: ring.append(center+axis*radius*float(level))
		ring.append(ring[0])
		draw_polyline(ring,_surface_ink(GRID,Color("#383838")).lightened(0.12) if level==1.0 else _surface_ink(GRID,Color("#383838")),1.0,true)
	var polygon := PackedVector2Array()
	for i in range(5):
		draw_line(center,outer[i],_surface_ink(GRID,Color("#383838")),1.0,true)
		polygon.append(center+axes[i]*radius*clampf(values[i]/100.0,0.0,1.0))
	var area := 0.0
	for i in range(polygon.size()): area+=polygon[i].cross(polygon[(i+1)%polygon.size()])
	if absf(area)>0.01: draw_colored_polygon(polygon,Color(_accent_ink(),0.19))
	polygon.append(polygon[0])
	draw_polyline(polygon,_accent_ink(),2.4,true)
	for i in range(5):
		draw_circle(polygon[i],4.0,_surface_ink(Color("#162431"),Color("#1a1a1a")),true,-1.0,true)
		draw_circle(polygon[i],2.7,_accent_ink(),true,-1.0,true)
		var name := captions[i] if i<captions.size() else ""
		var label_center := center+axes[i]*(radius+21.0)+Vector2(0,4)
		var max_width := size.x*0.42 if i!=0 else size.x-8.0
		# Values already appear in the adjacent role table. Show them here only
		# when there is enough room to avoid overlapping neighbouring axes.
		var show_values := size.x>=280.0 and size.y>=224.0
		_center_text(name,label_center,CHART_FONT_SIZE,INK,max_width,15)
		if show_values:
			var y_offset := 19.0
			_center_text("%.0f"%values[i],label_center+Vector2(0,y_offset),CHART_FONT_SIZE,_accent_ink(),max_width,15)

func _gauge() -> void:
	var valid := not values.is_empty() and is_finite(values[0])
	var value := clampf(values[0],0.0,100.0) if valid else 0.0
	var center := Vector2(size.x*0.5,minf(41.0,size.y*0.42))
	var radius := maxf(5.0,minf(35.0,(size.x-12.0)*0.5))
	var thickness := minf(6.0,radius*0.20)
	var start := PI*0.70
	var sweep := PI*1.60
	var track := _surface_ink(Color("#35414e"),Color("#393939"))
	# A single arc and fine graduations, with no misleading colour when unknown.
	draw_arc(center,radius,start,start+sweep,80,track,thickness,true)
	for i in range(11):
		var direction := Vector2.from_angle(start+sweep*float(i)/10.0)
		var inner := maxf(1.0,radius-thickness-4.0)
		var outer := maxf(inner+1.0,radius-thickness-1.0)
		draw_line(center+direction*inner,center+direction*outer,track.lightened(0.17),1.0,true)
	for angle in [start,start+sweep]:
		draw_circle(center+Vector2.from_angle(angle)*radius,thickness*0.5,track,true,-1.0,true)
	if valid and value>0.0:
		var end := start+sweep*value/100.0
		draw_arc(center,radius,start,end,80,gauge_color,thickness,true)
		for angle in [start,end]: draw_circle(center+Vector2.from_angle(angle)*radius,thickness*0.5,gauge_color,true,-1.0,true)
	var text := "%d%%"%roundi(value) if valid else "—"
	var width := maxf(0.0,(radius-thickness-3.0)*2.0)
	var font_size := clampi(roundi(radius*0.76),9,25)
	var fit := fit_text(text,width,font_size,8)
	var baseline := center.y+ThemeDB.fallback_font.get_ascent(int(fit["size"]))*0.40
	_center_text(text,Vector2(center.x,baseline),font_size,INK if valid else MUTED,width,8)
	var caption := captions[0] if not captions.is_empty() else ""
	_center_text(caption,Vector2(center.x,minf(91.0,size.y-5.0)),CHART_FONT_SIZE,MUTED,size.x-8.0,16)

# The two existing trend modes retain their original scale semantics. Invalid
# entries stay gaps at their original positions rather than shifting history.
static func trend_range(data: Array, local_scale: bool) -> Vector2:
	var low := 0.75 if local_scale else 0.0
	var high := 1.25 if local_scale else 2.0
	for sample in data:
		if not (sample is int or sample is float) or not is_finite(float(sample)) or float(sample)<0.0: continue
		var value := float(sample)
		if local_scale: low=minf(low,floorf(value*4.0)/4.0)
		high=maxf(high,ceilf(value*(4.0 if local_scale else 2.0))/(4.0 if local_scale else 2.0))
	return Vector2(low,high)

# Choose familiar quarter/half rating increments, keeping a visible 1.00
# reference and enough physical spacing between tick labels at compact sizes.
static func trend_ticks(limits: Vector2, height: float, local_scale: bool) -> Array[float]:
	var span := limits.y-limits.x
	var ticks: Array[float] = [1.0]
	if span<=0.0 or height<=0.0: return ticks
	var step := 0.25 if local_scale else 0.5
	while span/step>maxf(2.0,floorf(height/24.0)): step*=2.0
	var candidates: Array[float] = [limits.x,limits.y]
	var next := ceilf(limits.x/step)*step
	while next<limits.y:
		candidates.append(next)
		next+=step
	for candidate in candidates:
		var available := true
		for tick in ticks:
			if absf(candidate-tick)*height/span<15.0:
				available=false
				break
		if available: ticks.append(candidate)
	ticks.sort()
	return ticks

func _trend() -> void:
	var valid_count := 0
	for sample in values:
		if is_finite(sample): valid_count+=1
	if valid_count==0:
		_center_text(_empty_text(),size*0.5,CHART_FONT_SIZE,MUTED)
		return
	var local_scale := mode=="RATING_TREND"
	var limits := trend_range(values,local_scale)
	var span := limits.y-limits.x
	var left := 62.0 if local_scale else 52.0
	var right := size.x-12.0
	var top := 15.0
	var bottom := size.y-30.0
	if right-left<12.0 or bottom-top<18.0:
		_center_text("—",size*0.5,CHART_FONT_SIZE,MUTED)
		return
	var tint := Color("#ff5500") if faceit_palette else (Color("#54cbd0") if local_scale else (_accent_ink() if gauge_color==LIME else gauge_color))
	var reference := lerpf(bottom,top,(1.0-limits.x)/span)
	# Subtle region above the 1.00 reference; underlying data remains unchanged.
	draw_rect(Rect2(Vector2(left,top),Vector2(right-left,reference-top)),Color(tint,0.045))
	if local_scale:
		draw_rect(Rect2(Vector2(left,reference),Vector2(right-left,bottom-reference)),Color("#ef7885",0.035))
	for tick in trend_ticks(limits,bottom-top,local_scale):
		var y := lerpf(bottom,top,(tick-limits.x)/span)
		var reference_tick := is_equal_approx(tick,1.0)
		if not reference_tick: draw_line(Vector2(left,y),Vector2(right,y),_surface_ink(GRID,Color("#383838")),1.0,true)
		draw_string(ThemeDB.fallback_font,Vector2(2,y+4.0),"%.2f"%tick if local_scale else "%.1f"%tick,HORIZONTAL_ALIGNMENT_LEFT,left-4.0,CHART_FONT_SIZE,INK if reference_tick else MUTED)
	for x in range(int(left),int(right),10):
		draw_line(Vector2(x,reference),Vector2(minf(x+5.0,right),reference),_surface_ink(Color("#718599"),Color("#888888")),1.0,true)
	var points := PackedVector2Array()
	for i in range(values.size()):
		if not is_finite(values[i]):
			_draw_segment(points,bottom,tint)
			points.clear()
			continue
		var x := (left+right)*0.5 if values.size()==1 else lerpf(left,right,float(i)/float(values.size()-1))
		var y := lerpf(bottom,top,clampf((values[i]-limits.x)/span,0.0,1.0))
		points.append(Vector2(x,y))
	_draw_segment(points,bottom,tint)
	if local_scale:
		for i in range(values.size()):
			if not is_finite(values[i]): continue
			var x := (left+right)*0.5 if values.size()==1 else lerpf(left,right,float(i)/float(values.size()-1))
			var y := lerpf(bottom,top,clampf((values[i]-limits.x)/span,0.0,1.0))
			var ink := Color("#ef7885") if values[i]<0.85 else (Color("#e9ad72") if values[i]<1.0 else (Color("#aabed1") if values[i]<1.15 else (Color("#62d5a5") if values[i]<1.35 else Color("#91f5bd"))))
			draw_circle(Vector2(x,y),4.4,_surface_ink(Color("#102131"),Color("#1a1a1a")),true,-1.0,true)
			draw_circle(Vector2(x,y),3.1,ink,true,-1.0,true)
	_center_text(captions[1] if captions.size()>1 else "RECENT MATCHES",Vector2((left+right)*0.5,size.y-5.0),CHART_FONT_SIZE,MUTED,right-left,16)

func _draw_segment(points: PackedVector2Array,bottom: float,tint: Color) -> void:
	if points.is_empty(): return
	if points.size()>1:
		var area := points.duplicate()
		area.append(Vector2(points[-1].x,bottom))
		area.append(Vector2(points[0].x,bottom))
		var extent := 0.0
		for point in points: extent=maxf(extent,bottom-point.y)
		if extent>0.01: draw_colored_polygon(area,Color(tint,0.12))
		draw_polyline(points,tint,2.4,true)
	for point in points:
		draw_circle(point,4.0,_surface_ink(Color("#102131"),Color("#1a1a1a")),true,-1.0,true)
		draw_circle(point,2.8,tint,true,-1.0,true)
