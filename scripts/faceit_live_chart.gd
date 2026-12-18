extends Control
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT

signal round_selected(number: int)
const ORANGE := Color("#ff8b45")
const BLUE := Color("#69c8e8")
const MUTED := Color("#bac9da")
const GRID := Color("#343944")
var samples: Array = []
var mode := "SCORE"
var selected := 0
var ru := true
var upper := 1.0
var our_ct := false

# Read recorded round data only. Missing historical economy is not zero cash.
static func series(rounds: Array, metric: String) -> Array:
	var points: Array = []
	for r in rounds:
		var pair: Array = []
		if metric=="CASH":
			var budgets: Variant = r.get("team_budgets",[])
			if budgets is Array and budgets.size()==2:
				for budget in budgets:
					var cash: Variant = budget.get("cash") if budget is Dictionary else null
					pair.append(float(cash) if (cash is int or cash is float) and is_finite(float(cash)) and float(cash)>=0.0 else null)
		else:
			pair=[float(r["our_score"]),float(r["enemy_score"])]
		if pair.size()!=2: pair=[null,null]
		points.append({"number":int(r["number"]),"values":pair})
	return points

func configure(rounds: Array, metric: String, chosen: int, russian: bool, team_zero_ct: bool=false) -> void:
	our_ct=team_zero_ct
	mode=metric
	selected=chosen
	ru=russian
	samples=series(rounds,mode)
	upper=0.0
	for point in samples:
		for value in point["values"]:
			if value!=null: upper=maxf(upper,float(value))
	upper=maxf(10000.0,ceilf(upper/10000.0)*10000.0) if mode=="CASH" else maxf(4.0,ceilf(upper/4.0)*4.0)
	custom_minimum_size=Vector2(0,190)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	tooltip_text=" "
	queue_redraw()

func plot_rect() -> Rect2:
	return Rect2(56,16,maxf(1.0,size.x-70),maxf(1.0,size.y-46))

func point_position(index: int, value: float) -> Vector2:
	var area:=plot_rect()
	var x:=area.get_center().x if samples.size()==1 else area.position.x+area.size.x*float(index)/maxi(1,samples.size()-1)
	return Vector2(x,area.end.y-area.size.y*value/upper)

func index_at(x: float) -> int:
	if samples.is_empty(): return -1
	var area:=plot_rect()
	return clampi(roundi((x-area.position.x)/area.size.x*maxi(0,samples.size()-1)),0,samples.size()-1)

func _draw() -> void:
	var area:=plot_rect()
	var font:=get_theme_default_font()
	draw_rect(area,Color("#12151b"))
	var divisions := 2 if mode=="CASH" else 4
	for tick in range(divisions+1):
		var y:=area.end.y-area.size.y*float(tick)/float(divisions)
		var value:=upper*float(tick)/float(divisions)
		draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),GRID,1.0)
		var tick_label: String = "%dk"%roundi(value/1000.0) if mode=="CASH" else str(roundi(value))
		draw_string(font,Vector2(1,y+4),tick_label,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
	if samples.is_empty():
		draw_string(font,Vector2(area.position.x+8,area.get_center().y),"Нет раундов" if ru else "No rounds",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		return
	for i in range(samples.size()):
		if int(samples[i]["number"])==selected:
			var x:=point_position(i,0).x
			draw_rect(Rect2(x-3,area.position.y,6,area.size.y),Color(1,1,1,0.07))
			draw_line(Vector2(x,area.position.y),Vector2(x,area.end.y),Color("#777d85"),1.0)
	var has_data:=false
	# Shade only adjacent known samples; gaps remain gaps.
	for side in range(2):
		var tint:=BLUE if (our_ct if side==0 else not our_ct) else ORANGE
		for i in range(1,samples.size()):
			var before: Variant=samples[i-1]["values"][side]
			var after: Variant=samples[i]["values"][side]
			if before==null or after==null: continue
			var p0:=point_position(i-1,float(before))
			var p1:=point_position(i,float(after))
			if is_equal_approx(p0.y,area.end.y) and is_equal_approx(p1.y,area.end.y): continue
			var polygon := PackedVector2Array([p0,p1])
			if not is_equal_approx(p1.y,area.end.y): polygon.append(Vector2(p1.x,area.end.y))
			if not is_equal_approx(p0.y,area.end.y): polygon.append(Vector2(p0.x,area.end.y))
			draw_colored_polygon(polygon,Color(tint,0.065))
	for side in range(2):
		var tint:=BLUE if (our_ct if side==0 else not our_ct) else ORANGE
		var prev:=Vector2.ZERO
		var connected:=false
		for i in range(samples.size()):
			var value: Variant=samples[i]["values"][side]
			if value==null:
				connected=false
				continue
			has_data=true
			var pos:=point_position(i,float(value))
			if connected: draw_line(prev,pos,tint,2.6,true)
			if int(samples[i]["number"])==selected:
				draw_circle(pos,6.0,Color(tint,0.22),true,-1,true)
				draw_circle(pos,3.5,tint,true,-1,true)
			else:
				draw_circle(pos,1.8,tint,true,-1,true)
			prev=pos
			connected=true
	if not has_data:
		draw_string(font,Vector2(area.position.x+8,area.get_center().y),"Нет данных экономики" if ru else "No economy data",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
	var first: String="R%d"%int(samples.front()["number"])
	var last: String="R%d"%int(samples.back()["number"])
	draw_string(font,Vector2(area.position.x,area.end.y+19),first,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
	if samples.size()>1:
		draw_string(font,Vector2(area.end.x-font.get_string_size(last,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x,area.end.y+19),last,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)

func _get_tooltip(at_position: Vector2) -> String:
	var i:=index_at(at_position.x)
	if i<0: return ""
	var sample: Dictionary=samples[i]
	var labels: Array[String]=[]
	for value in sample["values"]:
		labels.append("—" if value==null else (("$%d" if mode=="CASH" else "%d")%int(value)))
	return ("Раунд %d" if ru else "Round %d")%sample["number"]+" · "+labels[0]+" / "+labels[1]

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		var i:=index_at(event.position.x)
		if i>=0:
			accept_event()
			round_selected.emit(int(samples[i]["number"]))
