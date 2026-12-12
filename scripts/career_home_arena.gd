extends Control
## Original native vector artwork, painted once by CanvasItem. The seed belongs to
## the illustration only: it never touches the simulation's random stream.
const Kit = preload("res://scripts/career_home_kit.gd")
const BASE := Color("#161e2a")

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)

func _rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)

func _line(a: Vector2, b: Vector2, color: Color, width: float = 1.0) -> void:
	draw_line(a, b, color, width, true)

func _poly(numbers: Array, color: Color) -> void:
	var p := PackedVector2Array()
	for i in range(0, numbers.size(), 2):
		p.append(Vector2(numbers[i], numbers[i+1]))
	draw_colored_polygon(p, color)
	p.append(p[0])
	draw_polyline(p, Color(color, color.a*0.68), 0.9, true)

func _ramp(x: float, y: float, w: float, h: float, c: Color, d: Color, vertical: bool = false) -> void:
	var v := PackedVector2Array([Vector2(x,y), Vector2(x+w,y), Vector2(x+w,y+h), Vector2(x,y+h)])
	draw_polygon(v,PackedColorArray([c, c if vertical else d, d, d if vertical else c]))

func _tower(x: float, y: float, width: float, foot: float, tone: Color, rng: RandomNumberGenerator, light: Color) -> void:
	if foot <= y: return
	_rect(x,y,width,foot-y,tone)
	_rect(x+width*0.68,y,width*0.32,foot-y,tone.darkened(0.13))
	var top := rng.randf_range(3.0,12.0)
	_rect(x+width*0.17,y-top,width*0.43,top+1,tone)
	if width > 28 and rng.randf() > 0.4:
		_rect(x+width*0.36,y-top-12,1,13,tone)
		_rect(x+width*0.36,y-top-13,1.5,1.5,Color("#ffc4a0"))
	for col in range(maxi(0, int((width-5)/6))):
		for floor_index in range(maxi(0,int((foot-y-3)/7))):
			if rng.randf() < 0.30:
				_rect(x+3.0+col*6.0,y+3.0+floor_index*7.0,3.0,2.4,Color(light, rng.randf_range(0.13,0.65)))

func _skyline(rng: RandomNumberGenerator) -> void:
	_ramp(0,0,1100,105,Color("#354d76"), Color("#967c91"),true)
	_ramp(0,105,1100,113,Color("#967c91"),Color("#f8ac80"),true)
	_ramp(0,218,1100,165,Color("#f8ac80"),Color("#b0766c"),true)
	# Low horizontal glow, silhouetted clouds and a clean, warm solar disc.
	var sun := Vector2(586,144)
	for i in range(48,0,-1):
		draw_circle(sun,71.0+float(i)*3.3,Color(1.0,0.53,0.25,0.008),true,-1.0,true)
	draw_circle(sun,77,Color("#ffdd96"),true,-1.0,true)
	draw_circle(sun,72,Color("#ffe6aa"),true,-1.0,true)
	for i in range(8):
		var y := 144.0 + i * 8.0
		var span := sqrt(maxf(0.0,77.0*77.0-(y-144)*(y-144)))
		_rect(586-span,y,span*2.0,0.6+i*0.5,Color(0.97,0.57,0.38,0.46))
	for i in range(32):
		var x := rng.randf_range(120,1030)
		var y := rng.randf_range(12,178)
		var w := rng.randf_range(16,123)
		var h := rng.randf_range(0.7,5.5)
		var shade := Color("#ffc6a5") if y >= 65 else Color("#dbc8c8")
		_poly([x,y,x+w*0.37,y-h,x+w*0.54,y-h*0.87,x+w,y-2,x+w*0.68,y+1,x+w*0.17,y+h*0.22],Color(shade,rng.randf_range(0.08,0.34)))
	# Warm, slanted light through distant layered forms.
	_poly([0,202,130,179,240,195,302,175,407,188,492,172,545,191,650,160,737,182,871,148,990,174,1100,149,1100,328,0,328],Color("#977b84"))
	_poly([0,236,190,204,258,198,350,210,442,207,578,192,665,209,740,174,845,191,947,176,1100,197,1100,350,0,350],Color("#756779"))
	for layer in range(2):
		var x := 80.0
		var rate := 0.0
		while x < 1110:
			var width := rng.randf_range(12,40) if layer == 0 else rng.randf_range(22,52)
			var line := (216.0 if layer==0 else 263.0) + 10.0*sin(rate)
			var ht := rng.randf_range(15.0,70.0) if layer==0 else rng.randf_range(24.0,87.0)
			var shade := Color("#736777") if layer==0 else Color("#424e68")
			_tower(x,line-ht,width,310,shade.lerp(Color("#ffb189"),rng.randf_range(0.02,0.18)),rng,Color("#ffcb97"))
			x += width + rng.randf_range(0,3)
			rate += 1.0
	# Landmark silhouettes beyond the stadium.
	_tower(317,104,42,293,Color("#45546a"),rng,Color("#f4b086"))
	_tower(361,137,26,293,Color("#596075"),rng,Color("#e9b28a"))
	_tower(933,87,46,289,Color("#34455f"),rng,Color("#ffb687"))
	_tower(984,49,49,289,Color("#2b3c58"),rng,Color("#ffbe94"))
	_tower(1040,99,42,289,Color("#43536e"),rng,Color("#ffc685"))
	_rect(1000,18,1.4,35,Color("#283955"))
	_rect(1000,15,2,3,Color("#ffad77"))
	# Contrail and birds, each a few quiet brushstrokes.
	_line(Vector2(312,103),Vector2(545,34),Color("#efd6c588"),1.1)
	_line(Vector2(364,90),Vector2(548,34),Color("#ecd9ce33"),0.7)
	for p in [Vector2(672,50),Vector2(697,61),Vector2(713,41),Vector2(688,38),Vector2(742,57)]:
		var s := rng.randf_range(2.2,5.5)
		_line(p-Vector2(s,s*0.45),p,Color("#29334ab0"),1.3)
		_line(p,p+Vector2(s,-s*0.55),Color("#29334ab0"),1.3)

func _light_tower(x: float, y: float, s: float) -> void:
	var ink := Color("#213049")
	var side := Color("#44516a")
	_line(Vector2(x,y),Vector2(x-8*s,270),ink,4.0*s)
	_line(Vector2(x+8*s,y),Vector2(x+15*s,270),ink,4.0*s)
	for i in range(10):
		var q := y+float(i)*15.0*s
		_line(Vector2(x-0.8*i*s,q),Vector2(x+(8+i*0.7)*s,q+13*s),ink,1.6*s)
		_line(Vector2(x-0.8*i*s,q+13*s),Vector2(x+(8+i*0.7)*s,q),ink,1.6*s)
	_poly([x-23*s,y+1,x-21*s,y-27*s,x+34*s,y-31*s,x+30*s,y-3*s],ink)
	_line(Vector2(x-21*s,y-27*s),Vector2(x+34*s,y-31*s),side,2)
	for col in range(6):
		for row in range(3):
			var p := Vector2(x+(-16.0+col*8.0)*s,y+(-21.0+row*7.4-col*0.55)*s)
			draw_circle(p,3.4*s,Color("#fbd8aa24"))
			draw_circle(p,1.9*s,Color("#ffdfae"),true,-1,true)

func _stadium() -> void:
	# Two raking banks of glass, concrete, and burnt-orange ribbon boards.
	var ink := Color("#101d30")
	var steel := Color("#34485f")
	var signal_color := Color("#ff8b49")
	_light_tower(480,134,0.72)
	_light_tower(892,98,1.02)
	_poly([372,256,727,145,1150,211,1130,383,371,383],ink)
	_poly([390,259,719,172,714,334,390,347],Color("#27384e"))
	_poly([719,172,1100,216,1100,352,714,334],Color("#1c2a40"))
	# Roof spine and light-catching structural folds.
	_poly([345,244,722,133,1090,182,1115,204,723,161,371,263],Color("#24354e"))
	_poly([345,244,722,133,758,137,390,247],Color("#728197"))
	_poly([345,245,391,247,375,265],Color("#131f34"))
	_poly([390,247,722,151,1088,194,1108,206,722,166,374,265],Color("#182a40"))
	_poly([378,261,722,163,1110,202,1110,206,723,168,378,265],signal_color)
	_poly([386,266,722,174,1100,214,1100,247,722,219,394,294],Color("#172538"))
	for i in range(23):
		var t := float(i)/23.0
		var x := lerpf(389,722,t)
		var x2 := lerpf(722,1120,t)
		_line(Vector2(x,lerpf(266,174,t)),Vector2(x+7,lerpf(294,219,t)),steel,2.6)
		_line(Vector2(x2,lerpf(174,217,t)),Vector2(x2-3,lerpf(220,247,t)),steel,2.7)
		_line(Vector2(x+4,lerpf(266,175,t)),Vector2(x+12,lerpf(264,173,t)),Color("#ffd99f"),1.6)
		_line(Vector2(x2+3,lerpf(177,220,t)),Vector2(x2+12,lerpf(178,221,t)),Color("#ffce93"),2)
	# The main entrance has a receding smoked-glass curtain wall.
	_poly([396,302,720,227,1110,257,1110,337,720,347,416,346],Color("#111c2c"))
	for k in range(9):
		var t := k/9.0
		var x := lerpf(410,730,t)
		var y := lerpf(302,225,t)
		_poly([x,y,x+25,y-5,x+43,340,x+24,340],Color("#36475a"))
		_line(Vector2(x+3,y+1),Vector2(x+24,340),Color("#738092"),1.4)
		_line(Vector2(x+17,y+2),Vector2(x+34,341),Color("#f1925d"),2.5)
	for k in range(14):
		var t := k/14.0
		var x := lerpf(739,1110,t)
		var y := lerpf(228,257,t)
		_poly([x,y,x+11,y+1,x-4,350,x-15,350],Color("#34445a"))
		_line(Vector2(x+1,y),Vector2(x-15,350),Color("#65728a"),1.2)
		_line(Vector2(x-7,y+6),Vector2(x-21,350),Color("#fb854a"),2)
	# Upper access ribbon and warm facade bevel.
	_poly([382,294,720,214,1100,243,1100,255,721,227,389,305],Color("#42536c"))
	_poly([385,295,720,214,1100,243,1100,247,721,218,386,298],Color("#f29a5f"))
	_poly([656,166,725,139,823,151,804,288,732,312,668,299],Color("#101b2c"))
	_poly([661,170,725,145,817,156,800,285,731,307,674,294],Color("#33465d"))
	_poly([667,173,725,150,811,160,794,280,729,301,678,289],Color("#172239"))
	for k in range(15):
		var x := 684+k*7.1
		_line(Vector2(x,176),Vector2(x-0.8,277),Color("#7290ae20"),1.1)
	# Use the actual game-owned identity, not a fictional sponsor.
	draw_texture_rect(Kit.crest(),Rect2(680,163,105,112),false)
	_line(Vector2(683,287),Vector2(731,297),Color("#f39c62"),2)
	_line(Vector2(732,297),Vector2(791,278),Color("#ff9d59"),2)
	# Near concourse: reflections, guard rails, access lighting.
	_poly([0,348,356,299,575,330,763,318,1080,324,1130,390,0,390],Color("#101928"))
	_poly([475,335,775,316,1100,325,1100,366,790,341,565,354],Color("#2a394f"))
	for i in range(7):
		var y := 318.0 + i*4.8
		_line(Vector2(543-i*6.0,y+12),Vector2(759,y),Color("#70819b70"),1)
		_line(Vector2(759,y),Vector2(1006+i*6,y+5),Color("#72839a70"),1)
	for p in [Vector2(457,270),Vector2(605,258),Vector2(883,242),Vector2(1001,250)]:
		_line(p,p+Vector2(0,90),Color("#101b2b"),3.2)
		_line(p,p+Vector2(14,-5),Color("#101b2b"),3.2)
		_rect(p.x+8,p.y-4,8,2,Color("#ffcf99"))
	_poly([0,332,205,317,490,344,646,336,844,351,993,330,1130,346,1130,380,0,380],Color("#0c1523"))
	_line(Vector2(872,335),Vector2(1100,315),Color("#101e30"),3)
	for i in range(10):
		var x := 878.0+i*25.0
		_line(Vector2(x,335-i*2),Vector2(x,373),Color("#101e30"),2.5)

func _draw() -> void:
	if size.x < 5 or size.y < 5: return
	draw_rect(Rect2(Vector2.ZERO,size),BASE)
	var sy := size.y/360.0
	var sx := minf(sy, size.x/850.0)
	var pos_x := size.x-1080.0*sx
	draw_set_transform(Vector2(pos_x,0),0,Vector2(sx,sy))
	var rng := RandomNumberGenerator.new()
	rng.seed = 78326
	_skyline(rng)
	_stadium()
	# Integrate the illustration with the text surface without raster overlays.
	_ramp(0,0,325,361,BASE,Color(BASE,0.76))
	_ramp(325,0,242,361,Color(BASE,0.76),Color(BASE,0.0))
	_ramp(0,292,1100,68,Color(BASE,0.0),Color("#0e1726a3"),true)
	_rect(-10,0,14,360,BASE)
	_ramp(0,0,180,360,BASE,Color(BASE,0.0))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if size.x < 1130:
		_ramp(0,0,size.x*0.78,size.y,BASE, Color(BASE,0.06))
		if size.x < 780: draw_rect(Rect2(Vector2.ZERO,size),Color(BASE,0.57))
