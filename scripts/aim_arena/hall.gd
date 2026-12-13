extends Node3D
## Standalone scenery made for the AIM viewport. No imported Workshop art.
## A single stationary camera bakes a layer of static architecture on demand.
const Geo = preload("res://scripts/aim_arena/geometry.gd")
const FONT = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const INK := Color("#26282a")
const STEEL := Color("#42484b")
const WOOD := Color("#ae8456")
var mode := "AWP"
var alternate := false
var stone := Geo.new()
var paint := Geo.new()
var wood := Geo.new()
var sky := Geo.new()


func select(weapon_class: String, map_name: String) -> void:
	mode = weapon_class
	alternate = map_name in ["1v1 aim map", "aim_pistol_cs2", "AWP LEGO 2 (official)"]


func build() -> void:
	_court()
	for brush: Geo in [stone,paint,wood]:
		var texture := "stone" if brush == stone else "metal" if brush == paint else "wood"
		var piece := brush.attach(self, texture)
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sky.attach(self,"stone")
	stone = null
	paint = null
	wood = null
	sky = null


func _sign(value: String, pos: Vector3, height: float, color: Color, tilt := 0.0) -> void:
	var letters := Label3D.new()
	letters.text = value
	letters.font = FONT
	letters.font_size = 92
	letters.pixel_size = height / 69.0
	letters.modulate = color
	letters.outline_size = 0
	letters.shaded = true
	letters.position = pos
	letters.rotation.y = tilt
	letters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(letters)


func _wire(a: Vector3, b: Vector3, dip: float, width := 0.018) -> void:
	var first := a
	for i in range(1,17):
		var r := i / 16.0
		var point := a.lerp(b,r) - Vector3.UP * 4.0 * r * (1.0 - r) * dip
		paint.bar(first,point,width,width,INK)
		first = point


func _ground(base: Color, step: float) -> void:
	stone.box(Vector3(0,-0.062,-6.0),Vector3(38,0.106,26),base.darkened(0.36))
	for i in range(-5,5):
		for j in range(-6,3):
			var x := (i+0.5)*step
			var z := (j+0.5)*step
			var shade := base.darkened(0.016*posmod(i*11+j*7,4))
			stone.box(Vector3(x,-0.052,z),Vector3(step-0.009,0.104,step-0.011),shade)
	# Dry seam and small aggregate at the foreground verge.
	for i in 83:
		var x := sin(i*187.132)*4.3
		var z := -0.91 + 2.5 * cos(i*32.54)
		var w := 0.005 + 0.027 * (0.5+0.5*cos(57*i))
		stone.box(Vector3(x,0.002,z),Vector3(w,0.004,w*0.59),base.darkened(0.30),Basis(Vector3.UP,x*5.7))


func _crate(center: Vector3, size: float, angle: float) -> void:
	var b := Basis(Vector3.UP,angle)
	var middle := center + Vector3.UP*size*0.5
	wood.box(middle, Vector3(1.02,0.93,0.93)*size, Color("#60452e"), b)
	for side in [0,1,-1]:
		var dir := Basis(Vector3.UP, side*PI/2.0)
		var axis := b * dir
		var radius := 0.534 if side else 0.488
		var span := 0.96 if side else 1.04
		var base := middle + axis.z*radius*size
		for i in 8:
			var shade := WOOD.darkened(0.034 * posmod(i*7+int(center.x*100),4))
			wood.box(base + axis.x*(i-3.5)*size*span/8.0, Vector3(span/8-0.007,0.906,0.046)*size,shade,axis)
		for s in [-1,1]:
			wood.box(base + (axis.y*0.436*s + axis.z*0.038)*size,Vector3(span+0.008,0.11,0.068)*size,WOOD.lightened(0.11),axis)
			wood.box(base + (axis.x*0.429*span*s + axis.z*0.038)*size,Vector3(0.121,0.769,0.074)*size,WOOD,axis)
		wood.box(base + axis.z*0.043*size,Vector3(1.033,0.106,0.05)*size,WOOD.lightened(0.09),axis*Basis(Vector3.BACK,-0.753 if side else 0.753))
		for s in [-1,1]:
			paint.box(base+(axis.x*0.33*s + axis.z*0.079)*size,Vector3(0.032,0.98,0.012)*size, STEEL,axis)
			for k in [-1,1]:
				paint.box(base+(axis.x*0.43*s+axis.y*0.426*k+axis.z*0.08)*size,Vector3(0.026,0.026,0.009)*size, INK,axis)


func _arch(x: float, z: float, radius: float, spring: float, tint: Color) -> void:
	var width := radius*0.255
	for s in [-1,1]:
		var xx: float = x + s*(radius + width/2)
		for i in 5:
			var y := spring * (i+0.5)/5.0
			stone.box(Vector3(xx,y,z),Vector3(width,spring/5.0-0.008,0.74),tint.darkened(0.027*((i+1)%3)))
		for y in [0.08,spring-0.028]:
			stone.box(Vector3(xx,y,z),Vector3(width+0.104,0.113,0.87),tint.lightened(0.04))
	var count := 19
	for i in count:
		var start := PI*(i+0.012)/count
		var end := PI*(i+0.988)/count
		var a := Vector3(cos(start),sin(start),0)
		var b := Vector3(cos(end),sin(end),0)
		var p := Vector3(x,spring,z+0.371)
		var depth := Vector3.FORWARD*0.74
		var color := tint.darkened(0.036*(i%3))
		var outer := radius + width + (0.064 if i == 9 else 0.0)
		stone.face(p+a*radius,p+a*outer,p+b*outer,p+b*radius,color)
		stone.face(p+a*radius,p+b*radius,p+b*radius+depth,p+a*radius+depth,color.darkened(0.18))
		stone.face(p+a*outer,p+a*outer+depth,p+b*outer+depth,p+b*outer,color)
		# Continuous spandrel behind each cut stone.
		var row := p+Vector3.FORWARD*0.152
		stone.face(row+a*(outer-0.03),row+Vector3(a.x*outer,2.74,0),row+Vector3(b.x*outer,2.74,0),row+b*(outer-0.03),tint.darkened(0.16))


func _pot(x: float, z: float, radius: float) -> void:
	var r := radius
	var clay := Color("#b35c34")
	stone.loft([[0,r*0.66,r*0.66,x,z],[r*0.12,r*0.76,r*0.76,x,z],[r*1.06,r,r,x,z],[r*1.35,r*0.90,r*0.90,x,z],[r*1.63,r*0.72,r*0.72,x,z],[r*1.68,r*0.84,r*0.84,x,z],[r*1.82,r*0.84,r*0.84,x,z]],clay,16)
	stone.loft([[r*1.821,r*0.73,r*0.73,x,z],[r*1.824,r*0.73,r*0.73,x,z]],Color("#503924"),14)
	for i in 18:
		var a := i*2.4
		var base := Vector3(x,1.761*r,z)
		var dir := Vector3(cos(a),0,sin(a))
		var cross := dir.cross(Vector3.UP)
		var mid := base + Vector3.UP*r*(0.78+0.38*cos(a*3.7)) + dir*r*0.59
		var top := mid + Vector3.UP*r*(0.53+0.72*sin(a*1.3)) + dir*r*0.53
		var hue := Color("#658040").darkened(0.053*posmod(i,5))
		stone.face(base,mid+cross*0.126*r,top,mid-cross*0.126*r,hue)
		stone.face(base,mid-cross*0.126*r,top,mid+cross*0.126*r,hue.darkened(0.16))


func _court() -> void:
	_ground(Color("#b7a38a"),1.51)
	var brick := Color("#ae8058") if not alternate else Color("#b17854")
	var facade := Color("#ae784e") if not alternate else Color("#aa6946")
	var teal := Color("#28605c")
	var trim := Color("#d3b48b")
	# A shared architectural language. The arch and horizon are always on
	# the same sightline, including in the shorter cup viewport.
	if mode == "PISTOL":
		brick = Color("#a07659") if not alternate else Color("#92644b")
		facade = Color("#bc9068") if not alternate else Color("#ba7959")
		teal = Color("#2e5678")
		trim = Color("#d8c29e")
	elif mode == "RIFLE":
		brick = Color("#996946") if not alternate else Color("#ae7750")
		facade = Color("#b06b4d") if not alternate else Color("#ab8057")
		teal = Color("#336563")
		trim = Color("#d1ac7f")
	_arch(0,-5.01,1.15,1.152,trim)
	for s in [-1,1]:
		stone.box(Vector3(s*4.071,1.83,-5.232),Vector3(5.31,3.66,0.87),facade)
		stone.box(Vector3(s*4.124,0.315,-4.738),Vector3(5.438,0.63,0.162),brick)
		stone.box(Vector3(s*4.124,0.661,-4.702),Vector3(5.477,0.077,0.205),trim)
		for i in 31:
			var x:float = s*(1.561 + absf(cos(i*7.8))*4.3)
			var y := 0.123 + posmod(i,4)*0.129
			stone.box(Vector3(x,y,-4.642),Vector3(0.2+0.066*sin(i),0.115,0.035),brick.darkened(0.073*posmod(i,3)))
		for j in 2:
			var x:float = s*(2.04+j*2.686)
			stone.box(Vector3(x,1.262,-4.682),Vector3(0.784,1.241,0.318),trim)
			wood.box(Vector3(x,1.294,-4.481),Vector3(0.658,1.024,0.126),teal.darkened(0.56))
			wood.box(Vector3(x,0.789,-4.43),Vector3(0.755,0.11,0.282),WOOD)
			for k in 6:
				wood.box(Vector3(x+0.098*(k-2.5),1.30,-4.392),Vector3(0.025,0.919,0.022),teal)
			for k in 9:
				wood.box(Vector3(x,0.894+0.101*k,-4.385),Vector3(0.658,0.031,0.022),teal.lightened(0.13))
			wood.box(Vector3(x,1.965,-4.508),Vector3(1.012,0.076,0.690),Color("#735239"),Basis(Vector3.RIGHT,0.119))
			for k in [-1,1]:
				wood.bar(Vector3(x+k*0.3,1.7,-4.52),Vector3(x+k*0.3,1.921,-4.242),0.036,0.044,WOOD)
		for i in 4:
			var x:float=s*(3.46 + i*0.51)
			stone.box(Vector3(x,2.855,-4.79),Vector3(0.44,0.5,0.147),brick)
		stone.box(Vector3(s*2.96,2.304,-4.701),Vector3(3.026,0.091,0.284),trim)
		# Painted boundary markers on actual structures rather than floating UI.
		var where := Vector3(s*5.69,1.773,-4.694)
		_sign("A" if s==-1 else "B",where,0.562,Color("#95371e"))
		_sign("←" if s==-1 else "→", where-Vector3.UP*0.471,0.367,Color("#95371e"))
		for i in 4:
			var corner := Vector3(s*3.944,(i+0.5)*0.288,-0.962)
			stone.box(corner,Vector3(1.28,0.278,1.263),brick.lightened(0.05*(i%2)))
		stone.box(Vector3(s*3.944,1.157,-0.962),Vector3(1.363,0.093,1.306),trim)
		stone.box(Vector3(s*3.944,0.233,-0.962),Vector3(1.359,0.463,1.32),brick.darkened(0.17))
		_pot(s*4.11,-0.979,0.22)
		_pot(s*3.34,-0.297,0.163)
	var mirror := -1.0 if mode == "PISTOL" else 1.0
	_crate(Vector3(-1.238 * mirror,0,-3.793),0.883,-0.23 * mirror)
	_crate(Vector3(-0.577 * mirror,0,-4.182),0.524,-0.036 * mirror)
	_pot(1.188 * mirror,-3.825,0.324)
	if mode == "RIFLE":
		_pot(0.79,-4.019,0.21)
		_pot(-1.477,-3.015,0.167)
	elif mode == "PISTOL":
		_pot(-0.83,-3.55,0.185)
	# A second arcade deepens the view through the narrow centre.
	_arch(0.262,-9.66,1.84,1.546,Color("#b48259"))
	stone.box(Vector3(0.31,0.38,-11.233),Vector3(9.8,0.76,1.85),Color("#a46b46"))
	sky.box(Vector3(0.38,0.472,-20.4),Vector3(8.2,0.945,4),Color("#bfa585"))
	# Layered, distant rooftop silhouettes within the opening.
	for n in 3:
		var x := -2.0 + n*1.65
		var h := 2.691 + sin(n*5.7)*0.476
		var tint := Color("#bc9474").lightened(n*0.085)
		sky.box(Vector3(x,h*0.5,-17),Vector3(1.307,h,1.51),tint)
		sky.box(Vector3(x,h-0.177,-16.188),Vector3(1.398,0.067,0.19),tint.darkened(0.07))
		for k in 3:
			sky.box(Vector3(x+(k-1)*0.36,h-0.555,-16.212),Vector3(0.17,0.333,0.090),tint.darkened(0.26))
		sky.loft([[h,0.47,0.47,x,-16.85],[h+0.2,0.456,0.456,x,-16.85],[h+0.356,0.312,0.312,x,-16.85],[h+0.459,0.112,0.112,x,-16.85],[h+0.541,0.018,0.018,x,-16.85]],Color("#847f6a").lightened(n*0.1),16)
	# A crooked awning, a few offset shuttered windows and a palm on
	# the far roofs turn the opening into a deep, occupied-looking lane.
	for i in 3:
		var p := Vector3(-1.63+i*1.53,1.132+i*0.206,-14.53)
		stone.box(p,Vector3(1.443,1.494,0.423),Color("#bd9165").lightened(0.025*i))
		stone.box(p+Vector3(0,0.728,0.26),Vector3(1.506,0.069,0.12),Color("#dca96d"))
		for j in 4:
			wood.box(p+Vector3((j-1.5)*0.279,0.256,0.225),Vector3(0.141,0.44,0.06),Color("#59422e"))
			wood.box(p+Vector3((j-1.5)*0.279,0.497,0.235),Vector3(0.212,0.064,0.15),Color("#876340"))
	wood.bar(Vector3(-1.276,0.0,-11.71),Vector3(-1.149,2.349,-11.71),0.106,0.122,Color("#68492e"))
	for i in 10:
		var palm := Vector3(-1.149,2.349,-11.71)
		var angle := 0.567 * i
		var mid := palm + Vector3.RIGHT*cos(angle)*0.386 + Vector3.UP*(0.154 + 0.14*sin(angle*3.0)) + Vector3.BACK*sin(angle)*0.32
		var end := palm + Vector3.RIGHT*cos(angle)*0.751 + Vector3.UP*(0.287*sin(angle*3.0)-0.07) + Vector3.BACK*sin(angle)*0.674
		var tint := Color("#426443").darkened((i%3)*0.1)
		wood.face(palm,mid+Vector3.UP*0.069,end,mid-Vector3.UP*0.069,tint)
		wood.face(palm,mid-Vector3.UP*0.067,end,mid+Vector3.UP*0.067,tint)
	_wire(Vector3(-2.2,2.1,-13),Vector3(2.0,2.62,-13),0.642,0.015)
	for i in 7:
		var x:float = i*1.24-3.95
		var h := 2.42+sin(i)*0.35
		sky.box(Vector3(x,h*0.50,-21.59),Vector3(1.281,h,2.28),Color("#d4be9e").darkened(0.042*(i%4)))
	_wire(Vector3(-2.06,2.676,-4.754),Vector3(2.093,2.836,-4.763),0.466)
	_wire(Vector3(-2.076,2.631,-4.674),Vector3(2.114,2.566,-4.621),0.626)
	for i in 11:
		var x := -1.933+i*0.387
		var z := -4.4
		var y := 2.045+0.134*x*x
		var tone := teal if i%2 else Color("#cd592b")
		stone.face(Vector3(x-0.109,y,z),Vector3(x,y-0.232,z+0.044),Vector3(x+0.104,y,z),Vector3(x+0.05,y+0.009,z-0.005),tone)
