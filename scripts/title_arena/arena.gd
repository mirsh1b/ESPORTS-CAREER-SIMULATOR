extends Control
## Painted stage and native gradients. Keep the player beside the centered
## control board even in tall windows and on ultrawide monitors.
const STAGE := preload("res://assets/ui/title_arena/stage.png")
const INK := Color("#070d17")
var background_only := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _wash(rect: Rect2, a: Color, b: Color, vertical := false) -> void:
	var p := rect.position
	var q := rect.end
	var colors := [a,a,b,b] if vertical else [a,b,b,a]
	draw_polygon(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),PackedColorArray(colors))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	var extent := STAGE.get_size()
	var factor := maxf(size.x / extent.x, minf(size.y, 1350.0) / extent.y)
	var span := extent * factor
	var origin := (size-span)*0.5
	draw_texture_rect(STAGE,Rect2(origin,span),false)
	if origin.y>0.0:
		_wash(Rect2(0,origin.y,size.x,184),INK,Color(INK,0),true)
	_wash(Rect2(0,origin.y+span.y-264,size.x,264),Color(INK,0),INK,true)
	_wash(Rect2(0,0,size.x*0.52,size.y),Color(INK,0.64),Color(INK,0))
	if background_only:
		draw_rect(Rect2(Vector2.ZERO,size),Color(INK,0.91))
