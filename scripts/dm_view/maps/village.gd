extends "res://scripts/dm_view/maps/quarter.gd"

## Inferno • a compact ochre hill town. Stepped terracotta eaves, wrought
## iron and a stone belfry distinguish this skyline from the flat-roofed riad.
const LEAF := Color("#405f44")
const LAUREL := Color("#607d42")
const ROSE := Color("#bd462d")
const EARTH := Color("#86543d")
const CLAY := Color("#bc5837")
const SILT := Color("#9c917f")
const LINEN := Color("#e9e3ce")
const GLASS := Color("#3d535a")
const PALE_BLUE := Color("#85b6cb")
const PLASTER := [
	Color("#e9b46b"), Color("#f0dcad"), Color("#e6a079"),
	Color("#ecbb7d"), Color("#edcd90"), Color("#e6ceac"),
	Color("#e2966c"), Color("#efcb92"), Color("#d88465")
]
const FRAME := [LEAF,EARTH,LEAF,GLASS,LEAF,EARTH,LEAF,Color("#496876"),LEAF]
const STORES := ["ФОНТАН","ЧАСОВНЯ","АРКА","ПЕКАРНЯ","ПЛОЩАДЬ","КНИГИ","ПОГРЕБ","КАФЕ","ЦВЕТЫ"]

func _init() -> void:
	paving = Color("#aaa59a")
	border = Color("#cfc9b5")
	joinery = LEAF
	arch_stone = Color("#d4c6a9")

func _facade(span: float, room: int, index: int) -> void:
	var local := room if room >= 0 else posmod(index*5+4,9)
	var interior := room in [1,5]
	var trim: Color = FRAME[local]
	var wash: Color = PLASTER[local]
	if room < 0: wash = wash.lerp(LINEN,0.19)
	var h := 4.65 if interior else 5.79+0.562*posmod(index+local,4)
	_box(stone,Vector3(0,h*0.5,-0.208),Vector3(span+0.017,h,0.416),wash)
	_box(stone,Vector3(0,0.354,0.028),Vector3(span,0.707,0.095),SILT)
	_box(stone,Vector3(0,0.771,0.052),Vector3(span,0.116,0.168),LINEN)
	if span >= 1.5:
		var stones := maxi(2,floori(span/0.85))
		for j in stones:
			var x := span*((j+0.5)/stones-0.5)
			_box(stone,Vector3(x,0.326,0.079),Vector3(span/stones-0.026,0.629,0.029),SILT.lightened(0.076*(j%3)))
	if span < 1.2: return
	if interior:
		_gallery(span,local,index)
		return
	_roof(span,h,index)
	if span < 2.25: return
	# Quoins and short downpipes on a few houses, not every stretch of wall.
	if room >= 0 or index%3 == 0:
		for j in 9:
			var block_width := 0.373 if j%2 else 0.593
			var x := -span*0.5+block_width*0.5
			_box(stone,Vector3(x,0.234+0.461*j,0.078),Vector3(block_width,0.438,0.143),arch_stone)
		var pipe_x := span*0.5-0.18
		_box(paint,Vector3(pipe_x,h*0.5,0.134),Vector3(0.108,h,0.111),EARTH)
		for y: float in [0.61,2.337,4.478]:
			_box(paint,Vector3(pipe_x,y,0.134),Vector3(0.151,0.052,0.163),IRON)
	var windows := maxi(1,floori(span/2.882))
	for j in windows:
		var x := span*((j+0.5)/windows-0.5)
		var elevated := room >= 0 and span>4.65 and j == floori(windows*0.5) and index%2 == 0
		_shutters(Vector3(x,4.147,0.064),trim,elevated)
		if room >= 0:
			_fanlight(Vector3(x,5.134 if elevated else 4.93,0.125),trim)
	if room in [0,3,6,7,8] and span > 3.91:
		_ivy(Vector3(-span*0.5+0.243,h-0.372,0.293),index)
	if span>3.32 and (room >= 0 or index%3 == 0):
		_portone(0,trim)
	if span>4.8 and room >= 0:
		var shop := Vector3(0,2.733,0.147)
		_box(wood,shop,Vector3(2.46,0.411,0.163),EARTH)
		_box(paint,shop+Vector3.BACK*0.093,Vector3(2.376,0.35,0.039),trim.darkened(0.17))
		_letters(STORES[local],shop+Vector3.BACK*0.121,0.207,LINEN)
		_wall_lamp(Vector3(-1.377,2.353,0.25))
	if span>6.05:
		_shutters(Vector3(span*0.31,1.81,0.061),trim,false)

func _roof(span: float, h: float, index: int) -> void:
	_box(stone,Vector3(0,h-0.225,-0.068),Vector3(span+0.163,0.352,0.529),LINEN)
	_box(wood,Vector3(0,h-0.012,0.108),Vector3(span+0.275,0.116,0.536),EARTH)
	var slope := Basis(Vector3.RIGHT,0.362)
	var tint := CLAY.lightened(0.048*(index%3))
	_box(stone,Vector3(0,h+0.373,-0.621),Vector3(span+0.416,0.132,2.216),tint,slope)
	if span > 2.385:
		var tiles := ceili((span+0.37)/0.38)
		for j in tiles:
			var x := (span+0.37)*((j+0.5)/tiles-0.5)
			var col := tint.lightened(0.066*(j%3))
			_box(stone,Vector3(x,h+0.463,-0.572),Vector3(0.153,0.121,2.307),col,slope)
		_box(stone,Vector3(0,h+0.836,-1.647),Vector3(span+0.475,0.19,0.21),tint.darkened(0.09))
		if index%3 == 1:
			var chimney := Vector3(span*0.207,h+1.092,-0.758)
			_box(stone,chimney,Vector3(0.558,1.474,0.55),SILT)
			_box(stone,chimney+Vector3.UP*0.725,Vector3(0.757,0.16,0.72),tint)

func _portone(x: float, trim: Color) -> void:
	_box(stone,Vector3(x,1.255,0.068),Vector3(1.963,2.508,0.168),LINEN)
	for side: int in [-1,1]:
		var p := Vector3(x+0.397*side,1.181,0.159)
		_box(wood,p,Vector3(0.774,2.355,0.092),EARTH)
		for row in 3:
			var panel := p+Vector3(0,(row-1)*0.756,0.048)
			_box(wood,panel,Vector3(0.637,0.611,0.061),EARTH.lightened(0.111))
			_box(wood,panel+Vector3.BACK*0.034,Vector3(0.541,0.511,0.023),EARTH.darkened(0.075))
		_box(paint,p+Vector3(-0.253*side,-0.143,0.117),Vector3(0.063,0.243,0.066),GILT)
	_box(stone,Vector3(x,2.454,0.133),Vector3(2.14,0.081,0.289),trim)

func _shutters(p: Vector3, trim: Color, balcony: bool) -> void:
	var size := 1.784 if balcony else 1.378
	_box(stone,p,Vector3(1.208,size+0.155,0.123),LINEN)
	_box(paint,p+Vector3.BACK*0.078,Vector3(1.051,size,0.047),Color(GLASS,0.48))
	_box(wood,p+Vector3.BACK*0.117,Vector3(0.082,size,0.054),LINEN)
	_box(wood,p+Vector3(0,0.189,0.12),Vector3(1.039,0.062,0.051),LINEN)
	for side: int in [-1,1]:
		var leaf := p+Vector3(side*0.798,0,0.095)
		_box(wood,leaf,Vector3(0.423,size+0.1,0.059),trim.darkened(0.19))
		for j in 7:
			_box(wood,leaf+Vector3(0,size*((j+0.5)/7-0.5),0.041),Vector3(0.372,size/9.3,0.034),trim,Basis(Vector3.RIGHT,-0.286))
	if not balcony:
		_box(stone,p+Vector3(0,-size*0.5-0.052,0.083),Vector3(1.39,0.104,0.268),LINEN)
		return
	var base := p+Vector3(0,-1.077,0.436)
	_clearance(base+Vector3.UP*0.46,Vector3(2.37,1.257,1.21))
	_box(stone,base,Vector3(2.351,0.191,1.107),LINEN)
	for side: int in [-1,1]:
		var support := base+Vector3(side*0.835,-0.387,-0.348)
		_bar(paint,support,support+Vector3(0,0.304,0.704),0.082,0.092,IRON)
		_box(paint,base+Vector3(side*1.078,0.904,0),Vector3(0.053,0.066,1.047),IRON)
	for i in 11:
		_box(paint,base+Vector3((i-5)*0.215,0.498,0.51),Vector3(0.035,0.806,0.035),IRON)
	for y: float in [0.197,0.887]:
		_box(paint,base+Vector3(0,y,0.51),Vector3(2.236,0.053,0.046),IRON)
	var pot := base+Vector3(0,0.77,0.665)
	_box(stone,pot,Vector3(1.263,0.215,0.286),CLAY)
	for j in 6:
		var sprig := pot+Vector3((j-2.5)*0.192,0.171,0)
		_box(wood,sprig,Vector3(0.234,0.166,0.245),LAUREL)
		_box(wood,sprig+Vector3(0.053,0.107,0.067),Vector3(0.103,0.127,0.127),ROSE if j%2 else CHALK)

func _fanlight(p: Vector3, trim: Color) -> void:
	# Splayed keystones and a recessed, glazed fan above upper shutters.
	for j in 9:
		var a := Vector3(cos(PI*j/9),sin(PI*j/9)*0.554,0)
		var b := Vector3(cos(PI*(j+1)/9),sin(PI*(j+1)/9)*0.554,0)
		_panel(p+a*0.514,p+a*0.672,p+b*0.672,p+b*0.514,LINEN if j!=4 else arch_stone)
		_panel(p+a*0.022,p+a*0.511,p+b*0.511,p+b*0.022,trim.darkened(0.29))
		if j%2:
			_bar(paint,p+Vector3.BACK*0.029,p+a*0.514+Vector3.BACK*0.029,0.023,0.019,GILT)

func _ivy(p: Vector3, index: int) -> void:
	# A folded leaf silhouette in the existing facade batch, never
	# alpha cards or a separate node. Lowest leaf stays over 3.6 m.
	var previous := p
	for j in 8:
		var anchor := p+Vector3(0.079*sin(index+j),-0.189*j,0.013*cos(j))
		if j > 0: _bar(wood,previous,anchor,0.021,0.016,EARTH)
		previous = anchor
		for side: int in [-1,1]:
			var leaf := anchor+Vector3(side*0.108,-0.096,0.038)
			var tilt := Basis(Vector3.BACK,side*(0.728+0.075*sin(index+j)))
			_box(wood,leaf,Vector3(0.316,0.151,0.058),LAUREL if j%2 else LEAF,tilt)
		if j%3 == 2:
			_box(wood,anchor+Vector3(0.073,-0.05,0.097),Vector3(0.127,0.127,0.121),ROSE)

func _wall_lamp(p: Vector3) -> void:
	_box(paint,p,Vector3(0.209,0.322,0.211),Color("#ffdd9c34"))
	_box(paint,p+Vector3(0,0.235,-0.106),Vector3(0.053,0.064,0.368),IRON)
	for side: int in [-1,1]:
		_box(paint,p+Vector3(0,side*0.177,0),Vector3(0.291,0.057,0.298),IRON)
		_box(paint,p+Vector3(0.101*side,0,0.098),Vector3(0.023,0.353,0.026),IRON)

func _gallery(span: float, room: int, index: int) -> void:
	_box(wood,Vector3(0,2.984,0.094),Vector3(span,0.161,0.186),EARTH)
	if span < 2.12: return
	var count := maxi(1,floori(span/2.253))
	for j in count:
		var x := span*((j+0.5)/count-0.5)
		if room == 5:
			_box(wood,Vector3(x,1.573,0.078),Vector3(1.858,2.51,0.169),EARTH.darkened(0.193))
			for shelf in 5:
				var p := Vector3(x,0.397+0.482*shelf,0.166)
				_box(wood,p,Vector3(1.858,0.072,0.182),EARTH)
				for k in 8:
					var hue: Color = [LEAF,CLAY,GILT,GLASS,EARTH][(k+j+shelf)%5]
					var h := 0.257+0.055*((index+shelf+3*k)%4)
					_box(wood,p+Vector3((k-3.5)*0.207,0.5*h+0.035,0.022),Vector3(0.195,h,0.105),hue)
		else:
			var p := Vector3(x,1.947,0.099)
			_box(stone,p,Vector3(1.221,1.821,0.178),LINEN)
			_box(paint,p+Vector3.BACK*0.101,Vector3(1.026,1.653,0.043),GLASS)
			for k in 5:
				var tint: Color = [PALE_BLUE,GILT,ROSE,GILT,PALE_BLUE][k]
				_box(paint,p+Vector3((k-2)*0.186,0,0.13),Vector3(0.15,1.519,0.024),tint)
			for k in 4:
				_box(paint,p+Vector3(0,(k-1.5)*0.364,0.157),Vector3(1.026,0.051,0.033),IRON)

func _cargo(index: int, foot: Vector3, tall: bool) -> void:
	if index == Layout.Inferno.FOUNTAIN:
		_fountain(foot)
		return
	if not tall:
		stone.box(foot+Vector3.UP*0.315,Vector3(1.581,0.63,1.581),CLAY.darkened(0.106))
		stone.box(foot+Vector3.UP*0.592,Vector3(1.695,0.135,1.695),arch_stone)
		wood.box(foot+Vector3.UP*0.745,Vector3(1.498,0.217,1.498),LEAF)
		for i in 4:
			for j in 4:
				var p := foot+Vector3((i-1.5)*0.351,0.857,(j-1.5)*0.351)
				wood.box(p,Vector3(0.376,0.142,0.376),LAUREL.darkened(0.073*((i+j)%3)))
				if (i+j)%2: wood.box(p+Vector3.UP*0.087,Vector3(0.198,0.092,0.194),ROSE)
		return
	for j in 3:
		var centre := foot+Vector3.UP*(0.814*j+0.407)
		var tone := WOOD.lightened(0.056*((index+j)%3))
		wood.box(centre,Vector3(1.605,0.801,1.605),tone)
		for s: int in [-1,1]:
			wood.box(centre+Vector3.UP*0.313*s,Vector3(1.671,0.105,1.671),EARTH)
			for t: int in [-1,1]:
				paint.box(centre+Vector3(0.759*s,0,0.759*t),Vector3(0.174,0.791,0.174),IRON)
			var label := centre+Vector3(0,0,0.813*s)
			wood.box(label,Vector3(0.526,0.293,0.025),LINEN)
			wood.box(label+Vector3(0,0,0.017*s),Vector3(0.137,0.137,0.019),CLAY,Basis(Vector3.BACK,PI*0.25))

func _fountain(p: Vector3) -> void:
	# B's octagonal basin is a low marker, not a tall blocker. All stone
	# and water remain below the same one-metre silhouette as the planters.
	stone.loft([[0,0.79,0.79,p.x,p.z],[0.12,0.85,0.85,p.x,p.z],
		[0.29,0.786,0.786,p.x,p.z],[0.455,0.856,0.856,p.x,p.z]],arch_stone,8)
	paint.loft([[0.456,0.711,0.711,p.x,p.z],[0.479,0.713,0.713,p.x,p.z]],Color("#449ba778"),16)
	stone.loft([[0.47,0.253,0.253,p.x,p.z],[0.614,0.138,0.138,p.x,p.z],
		[0.796,0.111,0.111,p.x,p.z],[0.884,0.276,0.276,p.x,p.z],
		[0.936,0.286,0.286,p.x,p.z]],LINEN,12)
	# Static highlights where each arc meets the water.
	for i in 8:
		var angle := TAU*(i+0.5)/8.0
		var axis := Vector3(cos(angle),0,sin(angle))
		var splash := p+axis*0.569+Vector3.UP*0.484
		var cross := axis.cross(Vector3.UP)
		for j in 8:
			var start := TAU*j/8.0
			var end := TAU*(j+1)/8.0
			var u := axis*cos(start)+cross*sin(start)
			var v := axis*cos(end)+cross*sin(end)
			paint.face(splash+u*0.079,splash+u*0.097,splash+v*0.097,splash+v*0.079,Color("#bfebeb79"))
		var a := p+axis*0.264+Vector3.UP*0.91
		for j in range(1,6):
			var t := j/5.0
			var b := p+axis*(0.264+0.305*t)+Vector3.UP*(0.91-0.43*t*t)
			paint.bar(a,b,0.019,0.017,PALE_BLUE)
			a = b

func _landmarks(plan: Layout) -> void:
	_campanile(Vector3(-16.1,0,-10.45))
	for p: Vector2 in [Vector2(-36.6,-21.5),Vector2(-31.25,-28.3),Vector2(-23.3,-27.5),Vector2(-18.9,-13.1),Vector2(-16.45,5.78),Vector2(-1.9,-30.3),Vector2(-7.3,-10.4),Vector2(-28.5,31.8),Vector2(-19.1,31.7),Vector2(12,26.8),Vector2(31.3,12.1),Vector2(20.3,29.8)]:
		_cypress(Layout.lift(p),6.1+fposmod(p.x,2.65))
	for room: int in [3,4,6,7,8]:
		var r: Rect2 = plan.zones[room]
		var a := Layout.lift(r.position)+Vector3(0.1,5.23,1.9)
		var b := a+Vector3(r.size.x-0.2,0,r.size.y*0.422)
		_clothes(a,b,room)
	for side: int in [-1,1]:
		for i in 8:
			var h := 6.42+posmod(i*5+side,4)*1.103
			var p := Vector3((i-3.5)*9.4,h*0.5,side*36.6)
			sky.box(p,Vector3(9.26,h,6.85),PLASTER[i])
			for slope: int in [-1,1]:
				var axes := Basis(Vector3.RIGHT,slope*0.461)
				var roof := p+Vector3(0,h*0.5+0.874,slope*1.784)
				sky.box(roof,Vector3(9.583,0.297,4.213),CLAY.darkened(0.019*i),axes)

func _cypress(p: Vector3, h: float) -> void:
	sky.box(p+Vector3.UP*h*0.31,Vector3(0.228,h*0.62,0.224),EARTH)
	var tone := LEAF.lerp(LAUREL,0.26)
	sky.loft([[0.24*h,0.14,0.13,p.x,p.z],[0.36*h,0.669,0.634,p.x,p.z],
		[0.55*h,0.763,0.717,p.x,p.z],[0.81*h,0.459,0.438,p.x+0.077,p.z],
		[h,0.047,0.047,p.x-0.052,p.z]],tone,9,1.0,0.42)

func _campanile(p: Vector3) -> void:
	var h := 13.1
	sky.box(p+Vector3.UP*(h*0.5),Vector3(3.887,h,3.887),PLASTER[1])
	for y: float in [6.283,10.586,12.979]:
		sky.box(p+Vector3.UP*y,Vector3(4.151,0.234,4.151),LINEN)
		sky.box(p+Vector3.UP*(y-0.192),Vector3(4.079,0.113,4.079),EARTH)
	for i in 4:
		var axes := Basis(Vector3.UP,i*PI*0.5)
		_face = Transform3D(axes,p)
		var clock_face := Vector3(0,8.448,1.966)
		for j in 24:
			var a := Vector3(cos(j*TAU/24),sin(j*TAU/24),0)
			var b := Vector3(cos((j+1)*TAU/24),sin((j+1)*TAU/24),0)
			_panel(clock_face+a*0.028,clock_face+a*1.235,clock_face+b*1.235,clock_face+b*0.028,LINEN)
			_bar(sky,clock_face+a*1.245,clock_face+b*1.245,0.097,0.093,EARTH)
			if j%2 == 0:
				var tick := clock_face+Vector3.BACK*0.037
				_bar(sky,tick+a*0.985,tick+a*1.125,0.06,0.046,IRON)
		_bar(sky,clock_face+Vector3.BACK*0.076,clock_face+Vector3(-0.54,0.31,0.076),0.111,0.07,IRON)
		_bar(sky,clock_face+Vector3.BACK*0.076,clock_face+Vector3(0.782,0.452,0.076),0.073,0.07,IRON)
		_box(sky,clock_face+Vector3.BACK*0.143,Vector3(0.204,0.204,0.102),GILT,Basis(Vector3.BACK,PI/4))
		for side: int in [-1,1]:
			var window := Vector3(side*0.717,11.728,1.98)
			_box(sky,window,Vector3(0.984,1.693,0.107),EARTH)
			_box(sky,window+Vector3.BACK*0.078,Vector3(0.782,1.524,0.091),IRON)
			for j in 6:
				_box(sky,window+Vector3(0,0.217*(j-2.5),0.156),Vector3(0.729,0.102,0.09),LEAF)
	_face = Transform3D.IDENTITY
	sky.loft([[h,2.266,2.266,p.x,p.z],[h+2.493,0.155,0.155,p.x,p.z]],CLAY,16,0.22)
	var weathercock := p+Vector3.UP*(h+3.038)
	sky.box(weathercock,Vector3(0.079,1.238,0.079),GILT)
	sky.box(weathercock,Vector3(1.413,0.066,0.065),IRON)
	var vane := weathercock+Vector3.RIGHT*0.54
	sky.box(vane,Vector3(0.451,0.32,0.06),GILT,Basis(Vector3.BACK,0.212))
	sky.box(weathercock-Vector3.RIGHT*0.672,Vector3(0.239,0.235,0.07),GILT,Basis(Vector3.BACK,PI*0.25))

func _clothes(a: Vector3, b: Vector3, number: int) -> void:
	_wire(a,b,0.489,0.021)
	var along := a.direction_to(b)
	for j in 8:
		var t := (j+1.75)/10.75
		var p := a.lerp(b,t)-Vector3.UP*(1.956*t*(1.0-t))
		var hue: Color = [LINEN,PALE_BLUE,CLAY,CHALK][(j+number)%4]
		var edge := along*(0.278+0.033*(j%3))
		var drop := Vector3(0.032,0.587+0.152*(j%3),0.127)
		wood.face(p-edge,p+edge,p+edge-drop,p-edge-drop,Color(hue,0.24))
		wood.face(p+edge,p-edge,p-edge-drop,p+edge-drop,Color(hue,0.24))
		for sign_side: int in [-1,1]:
			wood.box(p+edge*sign_side*0.844,Vector3(0.052,0.115,0.044),EARTH)
