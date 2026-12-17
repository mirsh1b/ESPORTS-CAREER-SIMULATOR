extends Control
## Собственная 2D-сцена арены. Только декоративный слой.
## Нет _process, кадровой генерации частиц, внешних изображений и обращений к миру.
const Cup = preload("res://scripts/title_arena/trophy.gd")
var background_only := false
var halo: GradientTexture2D
var rng := RandomNumberGenerator.new()
const BLUE := Color("#699bff")
const AMBER := Color("#ff782e")
const ICE := Color("#caeaff")
const INK := Color("#080d16")

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color.WHITE, Color(1,1,1,.74),Color(1,1,1,.33),Color(1,1,1,.1),Color(1,1,1,0)])
	gr.offsets = PackedFloat32Array([0,.12,.38,.66,1])
	halo = GradientTexture2D.new()
	halo.gradient = gr
	halo.width = 256
	halo.height = 256
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(.5,.5)
	halo.fill_to = Vector2(1,.5)
	resized.connect(queue_redraw)

func glow(x:float,y:float,w:float,h:float,col:Color) -> void:
	draw_texture_rect(halo,Rect2(x-w,y-h,w*2,h*2),false,col)

func quad(a:Vector2,b:Vector2,c:Vector2,d:Vector2,top:Color,low:Color) -> void:
	draw_polygon(PackedVector2Array([a,b,c,d]),PackedColorArray([top,top,low,low]))

func haze(x:float, y:float, width:float, height:float, top:Color, low:Color) -> void:
	quad(Vector2(x,y),Vector2(x+width,y),Vector2(x+width,y+height),Vector2(x,y+height),top,low)

func fade(x:float, width:float, start:Color, finish:Color) -> void:
	quad(Vector2(x,-1400),Vector2(x,2400),Vector2(x+width,2400),Vector2(x+width,-1400),start,finish)

func flash(x:float,y:float,p:float,hue:Color) -> void:
	glow(x,y,p*2,p*2,Color(hue,.26))
	glow(x,y,p*.44,p*.44,Color(hue,.9))
	glow(x,y,p*1.6,p*.025,Color(hue,.9))
	glow(x,y,p*.27,p*.07,Color.WHITE)
	draw_circle(Vector2(x,y),p*.038,Color.WHITE,true,-1,true)

func _truss_y(x:float) -> float:
	return 83.0 - pow((x - 1520.0)/700.0,2.0)*143.0

func _rig() -> void:
	for i in range(-1,43):
		var x := 550.0 + i*48.0
		var y := _truss_y(x)
		var y2 := _truss_y(x+48)
		quad(Vector2(x,y-60),Vector2(x+48,y2-60),Vector2(x+48,y2+4),Vector2(x,y+4),Color("#101a30"),Color("#0b172b"))
		for j in [-49,-12,-6,3]:
			draw_line(Vector2(x,y+j),Vector2(x+48,y2+j),Color("#294568"),2.5,true)
		draw_line(Vector2(x,y-45),Vector2(x+48,y2-15),Color("#1a355a"),3,true)
		draw_line(Vector2(x,y-15),Vector2(x+48,y2-45),Color("#1a355a"),3,true)
		if i % 2 == 0:
			draw_line(Vector2(x,y-8),Vector2(x+40,y2-8),Color("#376eac"),2.0,true)
	for k in range(13):
		var x := 587.0 + k*157
		var y := _truss_y(x)+8
		var lit := ICE if k % 5 != 0 else AMBER
		var target := 1500.0+(x-1500)*.44+rng.randf_range(-400,400)
		quad(Vector2(x-8,y),Vector2(x+8,y),Vector2(target+210,850),Vector2(target-210,850),Color(lit,.155),Color(lit,0))
		quad(Vector2(x-11,y),Vector2(x+9,y),Vector2(target+77,800),Vector2(target-77,800),Color(lit,.09),Color(lit,0))
		for q in [-1,0,1]:
			var lamp := Vector2(x+q*23,y+q*2)
			draw_rect(Rect2(lamp.x-9,lamp.y-10,18,18),Color("#071022"))
			draw_circle(lamp,6,Color(lit,.73),true,-1,true)
			flash(lamp.x,lamp.y,42,lit)
		glow(x,y+4,149,136,Color(lit,.22))

func _bowl_y(x:float) -> float:
	return 595.0 - pow((x - 1510)/715,2.0)*197

func _arena() -> void:
	# Three raked spectator tiers with angled LED strips.
	for tier in 3:
		var step := 112.0+tier*20
		for i in range(88):
			var x := 325.0+i*26
			var y := _bowl_y(x)+tier*step
			var y2 := _bowl_y(x+26)+tier*step
			var base := Color("#0c182d") if tier != 1 else Color("#0e213b")
			quad(Vector2(x,y-10),Vector2(x+26,y2-10),Vector2(x+26,y2+step+32),Vector2(x,y+step+32),base,Color("#040913"))
			for j in range(14):
				var u := rng.randf_range(0,26)
				var v := rng.randf_range(16,step+6)
				var tint := [Color("#80d5ff"),Color("#569cf5"),Color("#cfdaf4"),Color("#f8ae6f")][rng.randi()%4] as Color
				var s := rng.randf_range(.8,2.7)
				draw_circle(Vector2(x+u,y+v),s,Color(tint,rng.randf_range(.1,.55)))
				if j==0 and i%2==0:
					glow(x+u,y+v,13,13,Color(tint,.52))
			var hue := Color("#527fdd") if tier==1 else Color("#ff8c43")
			var bright := i%9 != 0 and i%9 != 1
			for offset in [-9,12]:
				draw_line(Vector2(x,y+offset),Vector2(x+26,y2+offset),Color(hue,.47),1.25,true)
			draw_line(Vector2(x,y),Vector2(x+25,y2),Color(hue,.78 if bright else .28),5,true)
			if i%6==0:
				flash(x,y,30,hue)
	# Two jumbotron wings with strip lighting.
	for side in [-1,1]:
		var inner :float = 1510.0+side*337
		var outer :float = 1510.0+side*598
		var a := Vector2(inner,477)
		var b := Vector2(outer,370)
		var c := Vector2(outer,678)
		var d := Vector2(inner,707)
		quad(a,b,c,d,Color("#11294c"),Color("#151727"))
		for i in range(51):
			var u := i/50.0
			draw_line(a.lerp(d,u),b.lerp(c,u),Color("#6b91db42"),1.8,true)
		for f in [0.09,0.31,0.53]:
			var p1 := a.lerp(b,f)
			var p2 := d.lerp(c,f)
			quad(p1,p1.lerp(b,.125),p2.lerp(c,.125)+Vector2(side*75,0),p2+Vector2(side*75,0),Color("#ed6323dd"),Color("#ffac4738"))
		for l in [[a,b],[d,c],[a,d],[b,c]]:
			draw_line(l[0],l[1],Color("#4074af"),3,true)
		draw_line(a,b,Color("#d3f0ff"),3,true)
		flash(b.x,b.y,70,ICE)
		flash(a.x,a.y,39,AMBER)
		for light in range(3):
			var xx :float = 1510+side*(308+light*143)
			quad(Vector2(xx-7,896),Vector2(xx+7,896),Vector2(xx+side*302+109,161),Vector2(xx+side*302-109,161),Color("#fd893064"),Color("#fa702a00"))
			flash(xx,896,94,AMBER)
		glow(inner,677,338,328,Color("#3472db6c"))

func _stage() -> void:
	haze(410,884,2440,320,Color("#162a46"),Color("#050811"))
	for i in range(-13,15):
		draw_line(Vector2(1510+i*78,882),Vector2(1510+i*215,1200),Color("#2b49768e"),2.3,true)
	for i in [903,927,973,1057,1164]:
		draw_line(Vector2(472,i),Vector2(2550,i),Color("#36538070"),1.75,true)
	for i in range(28):
		var xx :float = 456 + i*73
		var hue := ICE if i % 3==0 else AMBER
		draw_rect(Rect2(xx,881,63,6),Color(hue,.68))
		glow(xx+32,882,86,33,Color(hue,.41))
		glow(xx+32,946,29,149,Color(hue,.21))
	# Luminous plinth, clipped by bottom of key art.
	glow(1510,898,632,155,Color("#ff8e4c92"))
	for y in range(12):
		var r := 444+y*17
		var level := 945+y*25
		var edge := Color("#f7823c") if y in [2,3,7] else Color("#1b3350")
		quad(Vector2(1510-r,level-48),Vector2(1510+r,level-48),Vector2(1510+r,level),Vector2(1510-r,level),Color("#101e32"),Color("#040812"))
		draw_line(Vector2(1510-r,level),Vector2(1510+r,level),edge,5.0)
		if y==2:
			glow(1510,level,620,60,Color("#e469355a"))
	# upper platform
	quad(Vector2(1148,872),Vector2(1872,872),Vector2(1960,930),Vector2(1060,930),Color("#6085a4"),Color("#111b27"))
	draw_line(Vector2(1060,930),Vector2(1960,930),Color("#ffa35f"),5.25)
	glow(1510,930,570,21,Color("#ff7b32df"))
	draw_line(Vector2(1060,944),Vector2(1960,944),Color("#da5c2880"),2)
	for x in [1060,1960]:
		flash(x,930,70,AMBER)
	draw_set_transform(Vector2(1510,899),0,Vector2(1,.11))
	draw_circle(Vector2.ZERO,299,Color("#010710aa"))
	glow(0,0,446,214,Color("#030711"))
	draw_set_transform(_offset(),0,Vector2.ONE*_unit())

func _confetti(front:bool) -> void:
	for i in range(45 if front else 186):
		var x := rng.randf_range(755,2390)
		var y := rng.randf_range(0,994)
		if front and absf(x-1510)<293: continue
		var a := rng.randf_range(-1,1)
		var s := rng.randf_range(5,19) if front else rng.randf_range(.9,6)
		var p := Vector2(x,y)
		var color := AMBER if rng.randf()>.4 else ICE
		var w := Vector2(s*.33,0).rotated(a)
		var h := Vector2(0,s).rotated(a)
		quad(p,p+w,p+w+h,p+h,Color(color,.83),Color(color,.14))
		if front: glow(x,y,21,21,Color(color,.14))

func _unit() -> float:
	# Match the fixed, centered controls in surface.gd on a larger viewport.
	return minf(1.0,minf(size.x/2133.,size.y/1200.))

func _offset() -> Vector2:
	return (size-Vector2(2133,1200)*_unit())*.5

func _draw() -> void:
	if not halo: return
	rng.seed = 419209
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	draw_set_transform(_offset(),0,Vector2.ONE*_unit())
	haze(-1800,-1400,6000,3600,Color("#040812"),Color("#0c1a31"))
	glow(1520,422,1046,860,Color("#2f66a7"))
	glow(1490,438,670,550,Color("#7597be"))
	glow(1510,648,725,427,Color("#ffa561"))
	_rig()
	_arena()
	glow(1510,624,576,315,Color("#ff8634ae"))
	_stage()
	_confetti(false)
	if not background_only:
		Cup.paint(self)
		_confetti(true)
	fade(-1800,2140,INK,Color("#080d16fe"))
	fade(340,381,Color("#080d16fe"),Color("#080d16ed"))
	fade(721,498,Color("#080d16ed"),Color("#080d1600"))
	haze(-1800,968,6000,275,Color("#080d1600"),Color("#080d16fb"))
	haze(-1800,0,6000,-360,Color("#080d1600"),INK)
	haze(-1800,1239,6000,1200,Color("#080d16fb"),INK)
	if background_only: draw_rect(Rect2(-2250,-1800,6850,5200),Color("#080d16e0"))
	draw_set_transform(Vector2.ZERO)
