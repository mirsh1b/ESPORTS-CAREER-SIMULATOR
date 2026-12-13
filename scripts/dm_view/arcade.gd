extends "res://scripts/aim_arena/hall.gd"
# One frontage of the original courtyard. Each face is built in its own local
# coordinates so windows and stone reveals always face into the playing area.
const LIME := Color("#ebd1a7")
const UMBER := Color("#855d43")
const OLIVE := Color("#646543")
const OXIDE := Color("#a84429")
const SHUTTER := Color("#32545a")
const Layout = preload("res://scripts/dm_view/layout.gd")
const FACADES := [0xd4b380ff,0xd4b18bff,0xc39775ff,0xcaba98ff,0xb9a890ff,0xbe8661ff,0xd1bb93ff,0xc79568ff,0xd2c3adff]
var block := 0
var plaster := Color("#cba47c")

func stripe(section: Dictionary, index: int, materials: Array) -> void:
	var a: Vector2 = section.a
	var b: Vector2 = section.b
	var n: Vector2 = section.inward
	var span := a.distance_to(b)
	position = Layout.lift((a+b)*0.5)
	rotation.y = atan2(n.x,n.y)
	var room := int(section.room)
	block = room if room>=0 else posmod(index,9)
	var interior := room in [0,4]
	var exterior := absf(position.x)>43 or absf(position.z)>29 or (span>8.5 and room>=0)
	var height := 4.31+0.572*posmod(index*19+block,4) if not interior else 4.416
	plaster = Color.hex(FACADES[block])
	var accent: Color = [OXIDE,SHUTTER,Color("#874d32"),OLIVE][block%4]
	var shade := plaster.darkened(0.13 if room>=0 else 0.05)
	stone.box(Vector3(0,height*0.5,-0.196),Vector3(span+0.012,height,0.392),plaster)
	stone.box(Vector3(0,0.337,-0.03),Vector3(span,0.676,0.143),shade)
	stone.box(Vector3(0,0.682,0.03),Vector3(span,0.072,0.13),LIME)
	stone.box(Vector3(0,0.095,0.034),Vector3(span,0.19,0.096),UMBER)
	stone.box(Vector3(0,height,-0.141),Vector3(span+0.024,0.187,0.71),LIME)
	if span >= 1.2:
		for j in floori(span):
			var x := fposmod((j*7.51+index)*0.878,span-0.54)-span*0.5+0.27
			var h := 0.161+0.152*posmod(j*3+index,13)
			stone.box(Vector3(x,h,0.043 if h<0.665 else 0.001),Vector3(0.237+0.061*(j%3),0.129,0.011),plaster.darkened(0.12+0.037*(j%3)))
	if span>2.66:
		var x := -span*0.5+0.437
		paint.box(Vector3(x,1.96,0.081),Vector3(0.088,3.911,0.078),STEEL)
		for y in [0.573,1.932,3.635]:
			paint.box(Vector3(x,y,0.112),Vector3(0.162,0.044,0.109),INK)
	if span>4.4:
		if interior:
			for j in floori(span/2.63):
				var x := -span*0.5+1.238+j*2.636
				wood.box(Vector3(x,2.088,0.055),Vector3(0.21,4.2,0.164),UMBER)
				wood.bar(Vector3(x,3.076,0.08),Vector3(x,4.17,1.028),0.128,0.146,WOOD)
		else:
			var windows := floori(span/2.91)
			for j in windows:
				var x := (j-0.5*(windows-1))*span/windows
				_window(x,height-0.846,SHUTTER if j%3 else accent)
	if span>6.9 and room>=0:
		match block:
			1,3,8: _shop(-span*0.156,accent,1)
			2,6,7: _door(-span*0.187,-1)
			_: _shutter(-span*0.123,accent)
		_sign("%02d"%(block+1),Vector3(0.32*span,1.562,0.196 if interior else 0.125),0.655,OXIDE)
		if span > 9.0:
			_sign(Layout.DISTRICTS[block].to_upper(),Vector3(span*0.312,0.987,0.197 if interior else 0.124),0.215,SHUTTER)
			_wire(Vector3(-span/2+0.27,height,0.237),Vector3(span/2-0.26,height-0.182,0.61),0.797,0.017)
			_wire(Vector3(-span/2+0.25,height,0.277),Vector3(span/2-0.22,height-0.221,0.647),0.871,0.011)
	if exterior and not interior:
		var center := Vector3(0,height+1.407,-2.564)
		sky.box(center,Vector3(span*0.85,3.603,4.037),plaster.lightened(0.093))
		sky.box(center+Vector3.UP*1.823,Vector3(span*0.856+0.111,0.138,4.213),LIME)
		for j in floori(span/1.94):
			sky.box(center+Vector3((j-0.5*(floori(span/1.94)-1))*1.485,0.131,2.064),Vector3(0.576,1.061,0.108),SHUTTER)
		if index%3==0:
			paint.box(center+Vector3.UP*2.8,Vector3(0.069,2.558,0.067),INK)
			for j in 4:
				paint.box(center+Vector3(0,3.262+j*0.172,0),Vector3(1.142-0.186*j,0.039,0.047),STEEL)
	finish(materials)

func finish(materials: Array) -> void:
	var parts := [stone,paint,wood,sky]
	for index in parts.size():
		var brush: Geo = parts[index]
		if brush._vertices.is_empty(): continue
		var piece := brush.attach(self,"flat")
		piece.material_override = materials[index]
		if index!=3: piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	stone = null
	paint = null
	wood = null
	sky = null

func _shutter(x: float, accent: Color) -> void:
	var p := Vector3(x,1.513,0.082)
	stone.box(p,Vector3(4.382,3.18,0.173),LIME)
	paint.box(p+Vector3.BACK*0.127,Vector3(4.153,3.074,0.121),accent.darkened(0.423))
	for j in 17:
		paint.box(p+Vector3(0,-1.401+j*0.173,0.183),Vector3(4.031,0.152,0.071),accent.darkened(0.031*(j%4)))
	for j in [-1,1]:
		paint.box(p+Vector3(j*1.86,0,0.245),Vector3(0.044,3.005,0.063),STEEL)
	paint.box(p+Vector3(0,-1.003,0.233),Vector3(0.54,0.047,0.161),INK)

func _window(x: float, y: float, accent: Color) -> void:
	var p := Vector3(x,y,0.198)
	stone.box(p,Vector3(0.799,1.148,0.129),LIME)
	wood.box(p+Vector3.BACK*0.079,Vector3(0.673,1.022,0.069),Color("#1c3033"))
	for j in 8:
		wood.box(p+Vector3(0.0,-0.412+j*0.116,0.138),Vector3(0.602,0.074,0.038),accent,Basis(Vector3.RIGHT,-0.346))
	for s in [-1,1]:
		wood.box(p+Vector3(s*0.323,0,0.127),Vector3(0.061,1.006,0.043),accent.darkened(0.23))
	stone.box(p+Vector3(0,-0.599,0.026),Vector3(1.0,0.083,0.445),LIME)

func _shop(x: float, accent: Color, _side: int) -> void:
	var p := Vector3(x,0,0.26)
	stone.box(p+Vector3.UP*1.259,Vector3(3.96,2.52,0.22),LIME)
	paint.box(p+Vector3(0,1.213,0.14),Vector3(3.64,2.43,0.073),accent.darkened(0.49))
	for j in 16:
		paint.box(p+Vector3(0,0.101+j*0.147,0.191),Vector3(3.58,0.129,0.036),accent.darkened(0.068*(j%3)))
	for s in [-1,1]:
		wood.box(p+Vector3(s*1.94,2.101,1.414),Vector3(0.101,0.86,0.1),UMBER)
		wood.bar(p+Vector3(s*1.94,1.923,1.415),p+Vector3(s*1.94,2.569,0.525),0.086,0.086,WOOD)
	var tilt := Basis(Vector3.RIGHT,0.286)
	for j in 12:
		var col := LIME if j%2 else accent.lightened(0.055)
		var strip := p+Vector3((j-5.5)*0.356,2.708,0.803)
		stone.box(strip,Vector3(0.356,0.034,1.815),col,tilt)
		stone.box(strip+Vector3(0,-0.354,0.855),Vector3(0.355,0.221,0.045),col)

func _door(x: float, side: int) -> void:
	stone.box(Vector3(x,1.326,0.259),Vector3(2.1,2.65,0.371),LIME)
	for j in 9:
		wood.box(Vector3(x+0.189*(j-4),1.22,0.49),Vector3(0.183,2.445,0.128),UMBER.lightened(0.041*(j%3)))
	for s in [-1,1]:
		paint.box(Vector3(x,1.236+s*0.773,0.568),Vector3(1.71,0.114,0.036),INK)
	paint.box(Vector3(x+side*0.608,1.125,0.598),Vector3(0.202,0.057,0.089),WOOD)
	stone.box(Vector3(x+1.452,1.75,0.27),Vector3(0.489,0.681,0.137),SHUTTER)
	_sign(str(27+block*4),Vector3(x+1.452,1.75,0.347),0.181,LIME)

func opening(point: Vector2, axis: Vector2, half_width: float, index: int, materials: Array) -> void:
	position = Layout.lift(point)
	rotation.y = atan2(axis.x,axis.y)
	var hue := Color.hex(FACADES[index % 9])
	if index%3 != 1:
		_arch(0,0,half_width-0.125,1.959,hue.lightened(0.13))
		stone.box(Vector3(0,4.582,0),Vector3(half_width*2.7,0.358,0.831),LIME)
		for s in [-1,1]:
			stone.box(Vector3(s*(half_width+0.236),3.397,0),Vector3(0.767,2.185,0.68),hue)
	else:
		for s in [-1,1]:
			var p := Vector3((half_width-0.016)*s,1.86,0)
			stone.box(p,Vector3(0.322,3.719,0.663),LIME)
			for i in 4:
				stone.box(p+Vector3.UP*(i-1.6)*0.921,Vector3(0.398,0.137,0.689),hue)
		wood.box(Vector3(0,3.641,0),Vector3(half_width*2.358,0.42,0.739),WOOD.darkened(0.16))
		stone.box(Vector3(0,4.23,0),Vector3(half_width*2.476,0.914,0.59),hue)
		_sign("%02d"%(index+1),Vector3(0,4.177,0.337),0.411,OXIDE)
	finish(materials)
