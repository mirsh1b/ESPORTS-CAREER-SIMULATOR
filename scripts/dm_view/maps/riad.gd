extends "res://scripts/dm_view/maps/quarter.gd"

## Mirage • painted lime, indigo latticework, striped fabric and stepped
## roofs. The most saturated decoration sits above, not behind, silhouettes.
const AZURE := Color("#337598")
const JADE := Color("#27716d")
const DYE := Color("#aa5038")
const NIGHT := Color("#253e51")
const DATE := Color("#795038")
const SUN := Color("#d99242")
const PALE := Color("#f1d8ac")
const PLASTERS := [
	Color("#e4b580"), Color("#f1d6b1"), Color("#d48c64"),
	Color("#d2b98a"), Color("#afcfd5"), Color("#dea878"),
	Color("#e6bc8d"), Color("#e1ac79"), Color("#e6c594")
]
const LATTICE := [JADE,DYE,AZURE,JADE,AZURE,NIGHT,JADE,DYE,NIGHT]

func _init() -> void:
	paving = Color("#d2b98e")
	border = Color("#f1d7ad")
	joinery = AZURE
	arch_stone = Color("#efce9e")

func _facade(span: float, room: int, index: int) -> void:
	var local := room if room >= 0 else posmod(index*7+3,9)
	var interior := room in [1,3,8]
	var tone: Color = PLASTERS[local]
	if room < 0: tone = tone.lerp(PALE,0.42)
	if room == 4 and _face.basis.z.z < 0.1: tone = Color("#eac18c")
	var trim: Color = LATTICE[local]
	var h := 4.73 if interior else 5.36+0.51*posmod(index+local,4)
	_box(stone,Vector3(0,h*0.5,-0.226),Vector3(span+0.016,h,0.452),tone)
	_box(stone,Vector3(0,0.306,0.021),Vector3(span,0.61,0.055),tone.darkened(0.135))
	_box(stone,Vector3(0,0.652,0.036),Vector3(span,0.089,0.101),PALE)
	_box(stone,Vector3(0,h-0.18,-0.141),Vector3(span+0.043,0.18,0.65),PALE)
	_box(stone,Vector3(0,h-0.394,-0.072),Vector3(span+0.025,0.115,0.357),trim)
	if span < 1.15: return
	if room >= 0:
		# Offset diamond zellige around the base of each room.
		var count := maxi(2,floori(span/0.55))
		for j in count:
			var x := span*((j+0.5)/count-0.5)
			var col: Color = trim if j%2 == 0 else PALE
			_box(stone,Vector3(x,0.366,0.06),Vector3(0.194,0.194,0.023),col,Basis(Vector3.BACK,PI*0.25))
	if span < 2.6: return
	var edge := span*0.5-0.216
	for side: int in [-1,1]:
		_box(stone,Vector3(side*edge,h*0.5,0.036),Vector3(0.259,h-0.43,0.124),tone.lightened(0.12))
		_box(stone,Vector3(side*edge,h-0.62,0.081),Vector3(0.31,0.136,0.17),PALE)
	if interior:
		_inside(span,local,index,trim)
		return
	if span > 3.2 and (room >= 0 or index%3 == 0):
		_recess(0,trim)
	if span >= 4.4 and room >= 0:
		if local in [0,2,7] and index%2 == 0:
			_shade(span,trim)
		else:
			_screen(span,trim,index)
		if span > 5.9:
			_lantern(Vector3(-span*0.36,2.52,0.218))
	else:
		var repeat_count := maxi(1,floori(span/2.6))
		for j in repeat_count:
			var x := span*((j+0.5)/repeat_count-0.5)
			_niche(Vector3(x,h-1.482,0.06),trim)
	# Chunky parapets against the sky rather than sloping tiled roofs.
	var merlons := maxi(1,floori(span/1.53))
	for j in merlons:
		var x := span*((j+0.5)/merlons-0.5)
		_box(stone,Vector3(x,h+0.101,-0.176),Vector3(0.635,0.446,0.447),tone)
		_box(stone,Vector3(x,h+0.38,-0.176),Vector3(0.401,0.167,0.429),PALE)

func _inside(span: float, room: int, index: int, trim: Color) -> void:
	_box(wood,Vector3(0,3.519,0.068),Vector3(span,0.226,0.162),DATE)
	var count := maxi(1,floori(span/2.5))
	for j in count:
		var x := span*((j+0.5)/count-0.5)
		if (index+j)%2 and room != 3:
			_niche(Vector3(x,2.342,0.029),trim)
			_lantern(Vector3(x,3.234,0.233))
		else:
			var dye: Color = [DYE,JADE,NIGHT,SUN][(index+j)%4]
			_carpet(Vector3(x,2.06,0.084),dye)
			if room == 3:
				_box(wood,Vector3(x,0.83,0.114),Vector3(1.885,0.108,0.25),DATE)
				for k in 5:
					var cloth: Color = [NIGHT,JADE,SUN,DYE,PALE][k]
					_box(wood,Vector3(x+0.33*(k-2),1.032,0.142),Vector3(0.3,0.307,0.183),cloth)

func _recess(x: float, trim: Color) -> void:
	# A shallow, brightly painted recess; neither side is an open portal.
	_box(stone,Vector3(x,1.47,0.051),Vector3(1.978,2.94,0.139),PALE)
	_box(wood,Vector3(x,1.366,0.135),Vector3(1.68,2.732,0.065),trim.darkened(0.32))
	for i in 8:
		var offset := x+0.199*(i-3.5)
		_box(wood,Vector3(offset,1.321,0.175),Vector3(0.183,2.503,0.029),trim.lightened(0.042*(i%3)))
	for s: int in [-1,1]:
		for y: float in [0.417,1.976]:
			_box(paint,Vector3(x+0.449*s,y,0.213),Vector3(0.72,0.083,0.051),IRON)
		_box(paint,Vector3(x+0.127*s,1.055,0.225),Vector3(0.057,0.241,0.066),GILT)
	for i in 7:
		var pattern := Basis(Vector3.BACK,PI*0.25)
		_box(stone,Vector3(x+(i-3)*0.229,2.831,0.13),Vector3(0.118,0.118,0.023),trim,pattern)

func _niche(p: Vector3, trim: Color) -> void:
	_box(stone,p,Vector3(1.174,1.475,0.113),PALE)
	_box(wood,p+Vector3.BACK*0.067,Vector3(0.996,1.295,0.041),NIGHT)
	for side: int in [-1,1]:
		_box(wood,p+Vector3(0.459*side,0,0.115),Vector3(0.089,1.314,0.062),trim)
	for j in 6:
		_box(wood,p+Vector3(0,0.201*(j-2.5),0.125),Vector3(0.858,0.135,0.053),trim,Basis(Vector3.RIGHT,-0.413))
	_box(stone,p+Vector3(0,-0.763,0.108),Vector3(1.37,0.105,0.321),PALE)
	if p.y > 3.56:
		# Glazed voussoirs on the upper floor. Flush with the painted
		# reveals, so they cannot intrude into a passage.
		var spring := p+Vector3(0,0.695,0.143)
		for j in 9:
			var a := Vector3(cos(PI*j/9.0),sin(PI*j/9.0)*0.695,0)
			var b := Vector3(cos(PI*(j+1)/9.0),sin(PI*(j+1)/9.0)*0.695,0)
			_panel(spring+a*0.446,spring+a*0.602,spring+b*0.602,spring+b*0.446,trim if j%2 else PALE)

func _screen(span: float, trim: Color, index: int) -> void:
	# Offset wooden oriel, with a folded rug over the balustrade.
	var w := minf(4.7,span-0.81)
	var centre := Vector3(0,4.087,0.433)
	_clearance(centre,Vector3(w+0.25,1.95,1.15))
	_box(wood,centre,Vector3(w,1.64,0.89),NIGHT)
	for side: int in [-1,1]:
		_box(wood,centre+Vector3(0,0.818*side,0),Vector3(w+0.27,0.159,1.14),trim)
		_bar(wood,Vector3(side*w*0.37,2.684,0.046),Vector3(side*w*0.37,3.187,0.835),0.104,0.128,DATE)
	var count := floori(w/0.229)
	for i in count:
		var x := w*((i+0.5)/count-0.5)
		_box(wood,centre+Vector3(x,0,0.482),Vector3(0.102,1.617,0.126),trim)
	for j in 5:
		_box(wood,centre+Vector3(0,0.299*(j-2),0.538),Vector3(w,0.069,0.054),trim.lightened(0.12))
	var colour := DYE if index%2 else JADE
	var rug := Vector3(w*0.184,3.282,1.039)
	_box(wood,rug,Vector3(1.464,0.951,0.046),Color(colour,0.24))
	for side: int in [-1,1]:
		_box(wood,rug+Vector3(0,side*0.353,0.027),Vector3(1.438,0.063,0.02),PALE)
	for j in 3:
		_box(wood,rug+Vector3(0.414*(j-1),0,0.027),Vector3(0.274,0.274,0.02),SUN,Basis(Vector3.BACK,PI*0.25))

func _carpet(p: Vector3, dye: Color) -> void:
	_box(wood,p,Vector3(1.525,2.346,0.043),Color(dye,0.24))
	_box(wood,p+Vector3(0,1.191,0),Vector3(1.755,0.08,0.08),DATE)
	for s: int in [-1,1]:
		_box(wood,p+Vector3(0.648*s,0,0.031),Vector3(0.067,2.205,0.018),PALE)
		_box(wood,p+Vector3(0,1.051*s,0.031),Vector3(1.347,0.067,0.018),PALE)
	for j in 3:
		var at := p+Vector3(0,0.623*(j-1),0.031)
		var rot := Basis(Vector3.BACK,PI*0.25)
		_box(wood,at,Vector3(0.41,0.41,0.018),SUN,rot)
		_box(wood,at+Vector3.BACK*0.013,Vector3(0.282,0.282,0.015),NIGHT,rot)
	for j in 9:
		_box(wood,p+Vector3(0.162*(j-4),-1.247,0),Vector3(0.032,0.161,0.023),PALE)

func _lantern(p: Vector3) -> void:
	_box(paint,p,Vector3(0.244,0.41,0.195),Color("#ffce7836"))
	for s: int in [-1,1]:
		_box(paint,p+Vector3(0,s*0.224,0),Vector3(0.288,0.064,0.26),GILT)
		_box(paint,p+Vector3(s*0.09,0,0.099),Vector3(0.026,0.407,0.025),IRON)
	_box(paint,p+Vector3(0,0.32,-0.102),Vector3(0.047,0.076,0.279),IRON)

func _shade(span: float, trim: Color) -> void:
	var w := minf(5.5,span-0.67)
	var count := maxi(6,ceili(w/0.456))
	_clearance(Vector3(0,3.36,0.841),Vector3(w,0.841,1.79))
	for j in count:
		var tint := Color(PALE if j%2 else trim,0.24)
		var x := w*((j+0.5)/count-0.5)
		_box(wood,Vector3(x,3.47,0.828),Vector3(w/count,0.048,1.78),tint,Basis(Vector3.RIGHT,0.284))
		_box(wood,Vector3(x,3.098,1.677),Vector3(w/count,0.258,0.052),tint.darkened(0.09))
		_box(wood,Vector3(x,3.015,1.708),Vector3(w/count,0.034,0.018),SUN)
		_box(wood,Vector3(x,2.935,1.69),Vector3(0.039,0.084,0.041),PALE)
	for side: int in [-1,1]:
		_bar(wood,Vector3(w*0.47*side,2.631,0),Vector3(w*0.47*side,3.19,1.625),0.087,0.096,DATE)
	_niche(Vector3(0,4.66,0.046),trim)

func _cargo(index: int, foot: Vector3, tall: bool) -> void:
	# Bales with cloth bindings share the exact low/tall footprints from
	# the route data. No separate untracked props on the walking surface.
	var dye: Color = [DYE,AZURE,DATE,JADE][index%4]
	var count := 5 if tall else 2
	for j in count:
		var p := foot+Vector3.UP*(0.483*j+0.243)
		var fabric := dye.lightened(0.107*((j+index)%3))
		if j%3 == 1: fabric = PALE.darkened(0.095)
		wood.box(p,Vector3(1.628,0.47,1.628),Color(fabric,0.24))
		for s: int in [-1,1]:
			wood.box(p+Vector3(0.47*s,0,0),Vector3(0.083,0.477,1.659),UMBER)
			wood.box(p+Vector3(0,0,0.47*s),Vector3(1.659,0.477,0.083),UMBER)
	wood.box(foot+Vector3.UP*(count*0.483+0.016),Vector3(1.676,0.031,1.676),dye.darkened(0.08))

func _landmarks(plan: Layout) -> void:
	# The skyline is placed outside all walking rectangles. The high tower
	# faces Mid, the low blue cupola sits behind the palace.
	_tower(Vector3(-10.54,0,-10.84),11.35,AZURE)
	_tower(Vector3(11,0,-29),8.65,JADE)
	_dome(Vector3(18,6.69,30.85),2.35,JADE)
	_dome(Vector3(-23,6.9,-34),2.73,AZURE)
	for i in 7:
		var x := -33.0+11.0*i
		for side: int in [-1,1]:
			var h := 6.7+1.26*posmod(5*i+side,4)
			var origin := Vector3(x,h*0.5,37.1*side)
			var tone: Color = PLASTERS[posmod(i+side,9)]
			sky.box(origin,Vector3(10.47,h,6.5),tone)
			sky.box(origin+Vector3.UP*h*0.5,Vector3(10.79,0.198,6.75),PALE)
	for p: Vector2 in [Vector2(-36.4,-19),Vector2(-31,-24),Vector2(-35.6,11.8),Vector2(-9.75,-4.6),Vector2(14.1,-5.1),Vector2(-20.2,30.3),Vector2(-24.6,26.8),Vector2(9.7,12.3),Vector2(36.8,25.7)]:
		_palm(Layout.lift(p),1)
	for room: int in [0,2,5,6,7]:
		var r: Rect2 = plan.zones[room]
		var a := Layout.lift(r.position)+Vector3(0.11,4.75,1.18)
		var b := Layout.lift(r.end)+Vector3(-0.15,4.75,-2.16)
		_wire(a,b,0.385,0.019)
		if room in [0,6]: _sail(a,b,DYE if room == 0 else AZURE)

func _tower(origin: Vector3, h: float, trim: Color) -> void:
	sky.box(origin+Vector3.UP*(h*0.5),Vector3(3.43,h,3.43),arch_stone)
	for k in 3:
		var cap := Vector3.UP*(h-0.24*k)
		sky.box(origin+cap,Vector3(3.94-k*0.18,0.24,3.94-k*0.18),PALE if k!=1 else trim)
	for i in 4:
		var axes := Basis(Vector3.UP,i*PI*0.5)
		var seal := origin+axes*Vector3(0,h-4.348,1.736)
		var diamond := axes*Basis(Vector3.BACK,PI*0.25)
		sky.box(seal,Vector3(1.329,1.329,0.056),trim,diamond)
		sky.box(seal+axes.z*0.037,Vector3(1.288,1.288,0.054),trim,axes)
		sky.box(seal+axes.z*0.075,Vector3(1.035,1.035,0.044),PALE,diamond)
		sky.box(seal+axes.z*0.112,Vector3(0.847,0.847,0.035),NIGHT,axes)
		sky.box(seal+axes.z*0.143,Vector3(0.511,0.511,0.034),SUN,diamond)
		for s: int in [-1,1]:
			var offset := origin+axes*Vector3(s*0.649,h-2.136,1.739)
			sky.box(offset,Vector3(0.913,2.013,0.114),trim,axes)
			sky.box(offset+axes*Vector3(0,0,0.084),Vector3(0.621,1.715,0.083),NIGHT,axes)
			for j in 6:
				sky.box(offset+axes*Vector3(0,0.228*(j-2.5),0.137),Vector3(0.601,0.084,0.117),trim,axes)
	sky.box(origin+Vector3.UP*(h+0.82),Vector3(2.07,1.69,2.07),arch_stone)
	for j in 8:
		var frame := Basis(Vector3.UP,TAU*j/8.0)
		var tip := origin+frame*Vector3(0,h+0.58,1.584)
		sky.box(tip,Vector3(0.343,0.92,0.332),PALE,frame)
		sky.box(tip+Vector3.UP*0.455,Vector3(0.442,0.16,0.426),trim,frame)
		sky.box(tip+Vector3.UP*0.63,Vector3(0.185,0.246,0.176),GILT,frame)
	_dome(origin+Vector3.UP*(h+1.65),1.11,trim)

func _dome(p: Vector3, r: float, tint: Color) -> void:
	var rings := []
	for i in 7:
		var angle := PI*0.5*i/6.0
		var size := maxf(0.055,r*cos(angle))
		rings.append([p.y+sin(angle)*r*0.874,size,size,p.x,p.z])
	sky.loft(rings,tint,20)
	sky.box(p+Vector3.UP*(r*0.872+0.328),Vector3(0.07,0.776,0.07),GILT)
	if r>1.5: sky.box(Vector3(p.x,p.y*0.5,p.z),Vector3(2*r,p.y,2*r),PALE)
