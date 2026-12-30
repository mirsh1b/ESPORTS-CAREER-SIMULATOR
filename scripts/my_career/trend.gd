extends Control

signal selected(index:int)
signal pointed(index:int,location:Vector2)
signal left
const K=preload("res://scripts/career_home_kit.gd")
const R=preload("res://scripts/my_career/results.gd")
var points:PackedVector2Array
var ids:Array[int]=[]
var cursor:=-1
var pro:=false
var minimum:=0.0
var maximum:=0.0

func configure(rows:Array,official:bool) -> void:
	pro=official
	var key:="rating" if pro else "elo"
	for i in range(rows.size()-1,-1,-1):
		var value:Variant=rows[i].get(key)
		if value==null: continue
		if ids.is_empty():
			minimum=value
			maximum=value
		minimum=minf(minimum,value)
		maximum=maxf(maximum,value)
		ids.append(i)
	var unit:=0.1 if pro else (50.0 if maximum-minimum>80 else 10.0)
	minimum=floorf(minimum/unit)*unit
	maximum=ceilf(maximum/unit)*unit
	if maximum<=minimum: maximum=minimum+unit
	if not pro and unit==50.0 and int(maximum-minimum)%100!=0: minimum-=unit
	for i in ids.size():
		var v:=float(rows[ids[i]][key])
		points.append(Vector2(53+(size.x-60)*i/maxi(1,ids.size()-1),10+(size.y-20)*(maximum-v)/(maximum-minimum)))
	if ids.is_empty(): return
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	focus_mode=FOCUS_ALL
	mouse_exited.connect(_clear)
	focus_exited.connect(_clear)
	focus_entered.connect(_point.bind(ids.size()-1))

func _clear() -> void:
	cursor=-1
	left.emit()
	queue_redraw()

func _point(i:int) -> void:
	if i==cursor or i<0: return
	cursor=i
	pointed.emit(ids[i],points[i]+global_position)
	queue_redraw()

func _gui_input(event:InputEvent) -> void:
	if ids.is_empty(): return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		_point(clampi(roundi((event.position.x-53)/(size.x-60)*(ids.size()-1)),0,ids.size()-1))
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			selected.emit(ids[cursor])
			accept_event()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_point(clampi(cursor+(1 if event.is_action_pressed("ui_right") else -1),0,ids.size()-1))
		accept_event()
	elif event.is_action_pressed("ui_accept") and cursor>=0:
		selected.emit(ids[cursor])
		accept_event()

func _draw() -> void:
	if ids.is_empty(): return
	for i in 3:
		var y:=10+(size.y-20)*i/2
		draw_dashed_line(Vector2(53,y),Vector2(size.x,y),Color("#25354b"),1,4)
		draw_string(K.FONT,Vector2(0,y+5),R.fmt(lerpf(maximum,minimum,i/2.0),2 if pro else 0),HORIZONTAL_ALIGNMENT_LEFT,52,15,K.MUTED)
	if points.size()>1:
		# Two triangles per segment avoid expensive triangulation of long archives.
		var mesh:=PackedVector2Array()
		var colors:=PackedColorArray()
		for i in range(1,points.size()):
			var a:=points[i-1]
			var b:=points[i]
			for v in [a,b,Vector2(b.x,size.y),a,Vector2(b.x,size.y),Vector2(a.x,size.y)]:
				mesh.append(v)
				colors.append(Color(K.ACCENT,0.35*(1.0-v.y/size.y)))
		var indices:=PackedInt32Array()
		indices.resize(mesh.size())
		for i in mesh.size(): indices[i]=i
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,mesh,colors)
		draw_polyline(points,K.ACCENT,3.8,true)
	if points.size()<50:
		for p in points: draw_circle(p,3.5,K.ACCENT,true,-1,true)
	var mark:=points[cursor]
	draw_circle(mark,11,K.ACCENT,true,-1,true)
	draw_circle(mark,9,K.PANEL,true,-1,true)
	draw_circle(mark,6.5,K.ACCENT,true,-1,true)
