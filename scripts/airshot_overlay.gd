extends RefCounted

# A non-contact accent is light and an airborne streak. It has no endpoint
# spark, decal, hit text, signal, score or damage callback.
static func draw(canvas: CanvasItem,bounds: Rect2,source: Vector2,tip: Vector2,phase: float,weight: float) -> void:
	if phase<0.0 or phase>=1.0 or not bounds.grow(-4.0).has_point(source): return
	if not bounds.has_point(tip) or source.distance_squared_to(tip)<144.0: return
	var fade := (1.0-smoothstep(0.18,1.0,phase))*weight
	var head := source.lerp(tip,minf(1.0,0.43+phase*2.7))
	var tail := source.lerp(tip,smoothstep(0.0,0.97,phase)*0.84)
	var axis := source.direction_to(tip)
	var amber := Color(0.95,0.74,0.45,0.29*fade)
	canvas.draw_line(tail,head,amber,3.8,true)
	canvas.draw_line(tail,head,Color(1.0,0.90,0.73,0.79*fade),1.25,true)
	var flash := (1.0-smoothstep(0.0,0.43,phase))*weight
	if flash<=0.01: return
	canvas.draw_circle(source,8.0*flash,Color(1.0,0.64,0.28,0.28*flash),true,-1,true)
	canvas.draw_circle(source,3.2*flash,Color(1.0,0.91,0.62,0.85*flash),true,-1,true)
	var rim := axis.orthogonal()*2.2*flash
	canvas.draw_colored_polygon(PackedVector2Array([source-rim,source+axis*11.0*flash,source+rim]),Color(1.0,0.80,0.47,0.77*flash))
