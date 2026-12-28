extends Control
## Career stage. Rendered once into the overview viewport on layout changes.
## All lighting and silhouettes are decorative, with a private visual seed.
const Kit = preload("res://scripts/career_home_kit.gd")
const BASE := Color("#101c30")
const BLUE := Color("#609bff")
const LIGHT := Color("#bffff6")

# Retained canvas commands can be recorded independently once the viewport
# has its final size. All layers share the same subpixel transform and seed.
enum Layer { LIGHTS, STAGE, CROWD }
var _layer: Layer

func _init(layer: Layer) -> void:
	_layer=layer
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _rect(x: float, y: float, w: float, h: float, tint: Color) -> void:
	draw_rect(Rect2(x,y,w,h),tint)

func _line(a: Vector2, b: Vector2, tint: Color, width: float = 1.0) -> void:
	draw_line(a,b,tint,width,true)

func _ramp(x: float, y: float, w: float, h: float, a: Color, b: Color, vertical: bool = false) -> void:
	draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),
		PackedColorArray([a,a if vertical else b,b,b if vertical else a]))

func _glow(p: Vector2, radius: float, tint: Color) -> void:
	for i in range(16,0,-1):
		draw_circle(p,radius*i/16,Color(tint,0.038))

func _beam(a: Vector2, b: Vector2, spread: float, tint: Color) -> void:
	var side := (b-a).normalized().orthogonal()
	var near := Color(tint,0.50)
	var far := Color(tint,0.015)
	draw_polygon(PackedVector2Array([a-side*2,a+side*2,b+side*spread,b-side*spread]),
		PackedColorArray([near,near,far,far]))
	_line(a,b,Color(tint,0.16),1.2)
	_glow(a,13,tint)
	draw_circle(a,2.4,LIGHT,true,-1,true)

func _rig(side: float) -> void:
	# Two trusses above each side of the arena.
	for row in range(2):
		var a := Vector2(510+side*48,-10+row*34)
		var b := Vector2(510+side*394,77+row*56)
		_line(a,b,Color("#08132b"),11)
		for j in range(14):
			var p := a.lerp(b,j/14.0)
			var q := a.lerp(b,(j+1)/14.0)
			_line(p+Vector2(0,4),q+Vector2(0,-4),Color("#26457a"),1.2)
			_line(p+Vector2(0,6),q+Vector2(0,6),Color(BLUE,0.6))
			if j%2 == row:
				_line(p+Vector2(0,6),p+Vector2(side*10,8.5),Color(LIGHT,0.75),2.0)
	# Outward and crossing searchlights.
	for i in range(4):
		var source := Vector2(510+side*(115+48*i),47+i*15)
		_beam(source,Vector2(510+side*(250-96*i),270),28+i*4,BLUE if i%2 else Kit.ACCENT)
	for i in range(5):
		_beam(Vector2(510+side*(112+30*i),238),Vector2(510+side*(180+66*i),-15),18,BLUE)

func _wings(side: float) -> void:
	# A perspective bank of angled LED fins and raised player desks.
	for i in range(6):
		var x := 510+side*(95+33*i)
		var y := 130-i*6
		var top := Vector2(x+side*24,y)
		var foot := Vector2(x,226+i*3)
		_line(top,foot,Color("#0c1931"),27)
		_line(top,foot,Color(BLUE,0.40 if i%2 else 0.12),22)
		_line(top+Vector2(side*10,0),foot+Vector2(side*10,0),Kit.ACCENT if i%3==0 else BLUE,2)
		for j in range(4):
			var tick := top.lerp(foot,0.08+j*0.047)
			_line(tick-Vector2(5,0),tick+Vector2(5,0),Color(LIGHT,0.58),1.4)
	var a := Vector2(510+side*63,226)
	var b := Vector2(510+side*307,213)
	for i in range(5):
		var p := a.lerp(b,0.12+i*0.165)
		_rect(p.x-12,p.y-16,24,17,Color("#081427"))
		_rect(p.x-12,p.y-16,24,1.7,LIGHT)
		_rect(p.x-7,p.y-11,14,7,Color("#203e67"))
	draw_colored_polygon(PackedVector2Array([a,b,b+Vector2(-side*9,33),a+Vector2(side*9,29)]),Color("#0a1429"))
	_line(a,b,Kit.ACCENT,3.8)
	_line(a+Vector2(side*8,24),b+Vector2(-side*7,27),BLUE,2.0)
	for i in range(13):
		var p := a.lerp(b,0.065+i*0.067)
		_line(p+Vector2(0,6),p+Vector2(-5,17),Color(BLUE,0.45),3.0)

func _screen() -> void:
	# A hanging six-sided scoreboard, actual game mark in its central panel.
	var center := Vector2(510,132)
	for x in [454,566]:
		_line(Vector2(x,0),Vector2(x,57),Color("#10213a"),3)
		_line(Vector2(x+2,0),Vector2(x+2,57),BLUE)
	var frame := PackedVector2Array([Vector2(413,58),Vector2(510,35),Vector2(607,58),
		Vector2(583,201),Vector2(510,222),Vector2(437,201),Vector2(413,58)])
	draw_colored_polygon(frame.slice(0,6),Color("#081323"))
	draw_polyline(frame,Color("#244975"),8,true)
	draw_polyline(frame,Kit.ACCENT,2,true)
	for j in range(7):
		var x := 446+j*21
		_line(Vector2(x,63),Vector2(x-30,199),Color(BLUE,0.08),6.0)
	_glow(center,91,Color("#145469"))
	var logo := Kit.crest()
	if logo != null: draw_texture_rect(logo,Rect2(447,66,126,126),false)
	for i in range(4):
		_rect(483+i*14,201,10,2,Color(LIGHT,0.87))
	# Podium, stairs and ribbons of light.
	for i in range(5):
		var half := 71.0+12*i
		_rect(510-half,239+i*7,half*2,8,Color("#101b38"))
		_rect(510-half,239+i*7,half*2,1.5,Kit.ACCENT if i==0 else BLUE)

func _audience(rng: RandomNumberGenerator) -> void:
	# Scatter glints, then overlap near and far silhouettes. No per-frame work.
	for i in range(92):
		var p := Vector2(rng.randf_range(145,840),rng.randf_range(28,289))
		if p.distance_to(Vector2(510,132))<110: continue
		_line(p,p+Vector2(rng.randf_range(-4,4),rng.randf_range(1,6)),
			Color(LIGHT if i%3 else BLUE,rng.randf_range(0.35,0.9)),rng.randf_range(1,2.5))
	for row in range(3):
		var tone: Color = [Color("#193760"),Color("#0e213e"),Color("#071022")][row]
		var x := 60.0
		while x<850.0:
			var r := rng.randf_range(2.4,4.0)+row*2.7
			var y := 262.0+row*23+rng.randf_range(-13,15)+12*sin(x/74)
			draw_circle(Vector2(x,y),r,tone,true,-1,true)
			draw_circle(Vector2(x,y+r*2.7),r*1.95,tone,true,-1,true)
			_rect(x-r*1.78,y+r*2.5,r*3.6,365-y-r*2.5,tone)
			if rng.randf()<0.37:
				var hand := Vector2(x+r*rng.randf_range(-2,2),y-r*rng.randf_range(2,4.4))
				_line(Vector2(x-r,y+r*2.1),hand,tone,r*0.77)
				draw_circle(hand,r*0.57,tone)
				if rng.randf()<0.38:
					_line(hand,hand+Vector2(r*0.58,-r*2.5),Kit.ACCENT if row==1 else BLUE,2.1)
			x += r*rng.randf_range(1.7,3.1)

func _draw() -> void:
	if size.x<5 or size.y<5: return
	if _layer==Layer.LIGHTS: draw_rect(Rect2(Vector2.ZERO,size),BASE)
	var scale_factor := minf(size.y/360.0,size.x/890.0)
	# Anchor the stage at the right edge, keeping the crest undistorted.
	var origin := Vector2(size.x-800*scale_factor,size.y-360*scale_factor)
	draw_set_transform(origin,0,Vector2.ONE*scale_factor)
	if _layer==Layer.LIGHTS:
		_ramp(0,0,804,360,Color("#101830"),Color("#204d94"),true)
		_glow(Vector2(510,230),275,BLUE)
		for side in [-1.0,1.0]: _rig(side)
		return
	if _layer==Layer.STAGE:
		for side in [-1.0,1.0]: _wings(side)
		_screen()
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 78326
	_audience(rng)
	_ramp(0,294,804,66,Color(BASE,0),Color("#07112299"),true)
	_ramp(0,0,432,360,BASE,Color(BASE,0))
	_ramp(0,0,280,360,BASE,Color(BASE,0))
	if origin.y>0.0: _ramp(0,0,804,72,BASE,Color(BASE,0),true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	# Long copy and CTA labels must remain legible on a stacked layout.
	_ramp(0,0,size.x*0.72,size.y,BASE,Color(BASE,0))
	if size.x < 1140: draw_rect(Rect2(Vector2.ZERO,size),Color(BASE,0.45 if size.x>=780 else 0.68))
