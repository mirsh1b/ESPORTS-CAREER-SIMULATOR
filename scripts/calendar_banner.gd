extends Control
## Sunset over the training district. Drawn only on layout changes, not on ticks.
const K=preload("res://scripts/career_home_kit.gd")
const BASE := Color("#172232")
const GLOW := Color("#ffa372")

func _init() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	resized.connect(queue_redraw)

func _ramp(x: float, y: float, w: float, h: float, a: Color, b: Color, vertical: bool=false) -> void:
	draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),PackedColorArray([a,a if vertical else b,b,b if vertical else a]))

func _city(seed_value: int, horizon: int, color: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	var x := 0.0
	while x<900:
		var w := rng.randi_range(10,36)
		var y := horizon-rng.randi_range(0,39)
		draw_rect(Rect2(x,y,w,160-y),color)
		if rng.randf()<0.5:
			draw_rect(Rect2(x+w*0.25,y-3,w*0.5,4),color)
			draw_line(Vector2(x+w*0.5,y),Vector2(x+w*0.5,y-12),color)
		if horizon>133:
			for i in range(3):
				var z := rng.randi_range(1,maxi(2,w-7))
				draw_rect(Rect2(x+z,minf(158,y+4+i*6),5,1.4),Color(GLOW,rng.randf_range(0.1,0.65)))
		x+=w+rng.randf_range(0.0,5.0)

func _draw() -> void:
	if size.x<4 or size.y<4: return
	var bounds := Rect2(Vector2.ZERO,size)
	draw_style_box(K.skin(BASE,Color("#32435a"),16),bounds)
	if size.x<1160:
		# Stacked layouts keep the date readable instead of stretching the skyline.
		if size.x>=550:
			var dial := Vector2(size.x-72,53)
			draw_arc(dial,31,0,TAU,48,Color("#4c5362"),2,true)
			for i in range(12):
				var hand := Vector2.from_angle(i*TAU/12)
				draw_line(dial+hand*25,dial+hand*28,Color("#908273"),2,true)
			draw_line(dial,dial+Vector2(12,-10),GLOW,2.4,true)
			draw_line(dial,dial+Vector2(-13,-6),GLOW,2.4,true)
			draw_circle(dial,2,GLOW)
		return
	var zoom := minf(1.0,size.x/1430.0)
	var sy := (size.y-2.0)/160.0
	var center := size.x*(0.374 if size.x>=1170 else 0.62)
	draw_set_transform(Vector2(center-480*zoom,1),0,Vector2(zoom,sy))
	_ramp(0,0,960,106,Color("#233350"),Color("#bc6865"),true)
	_ramp(0,106,960,54,Color("#bc6865"),Color("#ffa45f"),true)
	for i in range(45,0,-1):
		draw_circle(Vector2(478,98),i*4.3,Color("#ff864307"))
	# Fragmented clouds and sun. Clock ticks are decorative, not time controls.
	for i in range(12):
		var x := 238+i*39
		var y := 27+posmod(i*43,45)
		_ramp(x,y,34+(i%4)*19,2+(i%3),Color("#ffb88900"),Color("#ffc8a343"))
	draw_circle(Vector2(478,94),43,Color("#ffe3a7"),true,-1,true)
	draw_arc(Vector2(478,94),63,PI,TAU,96,Color("#ffddae77"),1.3,true)
	for i in range(33):
		var dir := Vector2.from_angle(PI+i*PI/32)
		draw_line(Vector2(478,94)+dir*68,Vector2(478,94)+dir*(75 if i%4==0 else 71),Color("#ffd7bc88"),1.3,true)
	_city(1716,121,Color("#764455"))
	_city(4562,139,Color("#37304a"))
	# The suspension span gives the banner a distinct silhouette from the arena.
	for x in [370,576]:
		draw_line(Vector2(x,39),Vector2(x,153),Color("#1a2336"),6)
		draw_rect(Rect2(x-5,52,10,5),Color("#262a3d"))
		draw_circle(Vector2(x,39),2.1,Color("#ffad76"))
		for i in range(-5,6):
			if i==0: continue
			draw_line(Vector2(x,44+abs(i)*3),Vector2(x+20*i,118),Color("#252639d9"),1.6,true)
	draw_rect(Rect2(170,116,610,8),Color("#161d2e"))
	draw_line(Vector2(170,116),Vector2(780,116),Color("#f5a078"),1.6,true)
	for x in range(175,780,17):
		draw_rect(Rect2(x,111,1.5,5),Color("#202333"))
		draw_circle(Vector2(x,111),1.0,Color("#ffdd9e"))
	_ramp(0,124,960,36,Color("#33354a"),Color("#1a2334"),true)
	for i in range(6):
		var x := 426.0+(i%3)*20
		_ramp(x,127+i*5,94-i*9,2,Color("#ffbd805c"),Color("#ffbd8000"))
	_ramp(0,0,345,160,BASE,Color(BASE,0.0))
	_ramp(620,0,340,160,Color(BASE,0.0),BASE)
	_ramp(0,0,252,160,BASE,Color(BASE,0))
	_ramp(695,0,265,160,Color(BASE,0),BASE)
	_ramp(0,124,960,36,Color(BASE,0),Color(BASE,0.70),true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if size.x<1430: draw_style_box(K.skin(Color(BASE,0.58),Color.TRANSPARENT,16),bounds)
