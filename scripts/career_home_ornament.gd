extends Control
## Thin, individually drawn motifs. They represent no invented gameplay data.
var kind := ""
var hue := Color.WHITE
var progress := -1.0

func _init(id: String, accent: Color) -> void:
	kind = id
	hue = accent
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)

func set_percentage(percent: float) -> void:
	percent = clampf(percent, -1.0, 100.0)
	if percent == progress: return
	progress = percent
	queue_redraw()

func _bar() -> void:
	var count := clampi(roundi(size.x/16.0),12,36)
	var unit := (size.x+3.0)/count
	for i in range(count):
		var x := roundf(i*unit)
		var width := roundf((i+1)*unit)-x-3.0
		draw_rect(Rect2(x,0,width,size.y),Color("#354052"))
		var part := clampf(progress*0.01*count-i,0.0,1.0)
		if part > 0.0: draw_rect(Rect2(x,0,roundf(width*part),size.y),hue)

func _stroke(a: Vector2, b: Vector2, opacity: float, width: float = 1.5) -> void:
	draw_line(a,b,Color(hue,opacity),width,true)

func _draw() -> void:
	if size.x < 5 or size.y < 2: return
	if kind == "bar":
		_bar()
		return
	var o := Vector2(size.x-33.0,108.0)
	var s := minf(0.82,size.x/465.0)
	# Top-right light wash constrained to this card, no animation/processing.
	draw_set_transform(o,0,Vector2(s,s))
	for i in range(24,0,-1):
		draw_circle(Vector2(24,-46),i*10.0,Color(hue,0.0033))
	match kind:
		"messages":
			var pts := [Vector2(-164,9),Vector2(-121,-25),Vector2(-103,34),Vector2(-51,4),Vector2(-36,62),Vector2(7,24),Vector2(20,-25),Vector2(71,14),Vector2(-46,-48)]
			for edge in [[0,1],[0,2],[1,2],[2,3],[1,3],[1,8],[3,8],[2,4],[3,4],[3,5],[4,5],[3,6],[5,6],[5,7],[6,7],[6,8]]:
				_stroke(pts[edge[0]],pts[edge[1]],0.19,1.3)
			for i in range(pts.size()):
				draw_circle(pts[i],5.0 if i in [3,5,8] else 3.2,Color(hue,0.35),true,-1,true)
		"faceit":
			for i in range(6):
				var x := -172.0 + i*37.0
				var shape := PackedVector2Array([Vector2(x,-83),Vector2(x+83,0),Vector2(x,83),Vector2(x+14,83),Vector2(x+97,0),Vector2(x+14,-83)])
				draw_colored_polygon(shape,Color(hue,0.035+i*0.022))
				_stroke(Vector2(x+14,-83),Vector2(x+97,0),0.11)
		"scene":
			for i in range(12):
				var x := -174.0 + i*19.0
				var y := 38.0 - i*6.4
				_stroke(Vector2(x,76),Vector2(x+21,y),0.085,7.0)
				_stroke(Vector2(x+21,y),Vector2(x+30,y-2.5),0.23,1.6)
			for j in range(3):
				_stroke(Vector2(-178,32+j*5.0),Vector2(54,-45+j*5.0),0.12,2)
			for i in range(11):
				for j in range(3):
					draw_circle(Vector2(-138+i*15,-10+j*5-i*5),1.6,Color(hue,0.26))
		"aim":
			var center := Vector2(-27,1)
			for i in range(1,5):
				draw_arc(center,i*22,0,TAU,92,Color(hue,0.15 if i!=2 else 0.22),1.6,true)
			for i in range(36):
				var ray := Vector2.RIGHT.rotated(TAU*i/36)
				_stroke(center+ray*61,center+ray*66,0.29)
			for i in range(4):
				var ray := Vector2.RIGHT.rotated(TAU*i/4)
				_stroke(center+ray*14,center+ray*96,0.19)
			draw_circle(center,4.0,Color(hue,0.24),true,-1,true)
		"cybershoke":
			for i in range(15):
				var x := -196.0 + i*17.0
				var y := 43.0 - (i%5)*14.0
				_stroke(Vector2(x,74),Vector2(x+102,-89),0.075 if i%4 != 0 else 0.19,8.0 if i%4 == 0 else 2.0)
				_stroke(Vector2(x,74),Vector2(x+(74-y)*0.63,y),0.14,2)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
