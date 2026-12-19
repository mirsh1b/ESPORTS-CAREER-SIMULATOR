extends Control
## Static side lighting for the new-career progress view. The existing overlay
## owns the logo, loading stages, feedback, and both clocks.
const Kit = preload("res://scripts/career_home_kit.gd")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)
	queue_redraw()

func _beam(x: float, width: float, tint: Color, upper: bool) -> void:
	var skew := minf(size.y*0.36,size.x*0.25)
	var corners := PackedVector2Array([Vector2(x+skew,0),Vector2(x+skew+width,0),
		Vector2(x+width,size.y),Vector2(x,size.y)])
	var faint := Color(tint,0)
	var a := tint if upper else faint
	var b := faint if upper else tint
	draw_polygon(corners,PackedColorArray([a,a,b,b]))

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w<4.0 or h<4.0: return
	var vertices := PackedVector2Array([Vector2.ZERO,Vector2(w,0),Vector2(w,h),Vector2(0,h)])
	draw_polygon(vertices,PackedColorArray([Kit.BG,Color("#152e4c"),Kit.BG,Color("#102333")]))
	# Keep the middle of the canvas dark for the progress timeline.
	for i in range(3):
		_beam(w*(0.62+i*0.047),w*0.035,Color(Kit.ACCENT,0.07+i*0.028),true)
		_beam(w*(0.05+i*0.047),w*0.035,Color(Kit.BLUE,0.17-i*0.034),false)
	for i in range(8):
		var x := w*(0.58+i*0.042)
		_beam(x,1.4,Color(Kit.BLUE,0.36),true)
		_beam(w*(0.26-i*0.042),1.4,Color(Kit.ACCENT,0.22),false)
	for corner in [Vector2(w*0.05,h*0.09),Vector2(w*0.95-45,h*0.91)]:
		for i in range(3):
			var p: Vector2 = corner+Vector2(14*i,0)
			draw_line(p,p+Vector2(7,-19),Color(Kit.ACCENT,0.86-i*0.18),7,true)
