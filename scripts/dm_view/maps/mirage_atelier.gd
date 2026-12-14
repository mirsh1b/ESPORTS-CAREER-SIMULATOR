extends "res://scripts/dm_view/maps/quarter.gd"

## Original carved joinery and paving for Mirage, built directly into
## Quarter's room batches. No prop nodes, runtime paint or procedural RNG.
const District = preload("res://scripts/dm_view/maps/mirage.gd")
const AZURE := Color("#397898")
const JADE := Color("#397569")
const DYE := Color("#ae563a")
const NIGHT := Color("#31404a")
const DATE := Color("#795038")
const SUN := Color("#d99242")
const PALE := Color("#f1dcbb")
const CEDAR := Color("#a77851")
const BLUE_WASH := Color("#7dacc0")

func _frame(centre: Vector2, normal: Vector2) -> void:
	super._frame(centre,normal)
	_face.origin.y = District.grade(centre)

func _paving_strip(x: float, xx: float, z: float, zz: float, offset: float, tint: Color) -> void:
	var y0 := District.grade(Vector2(x,z))+offset
	var y1 := District.grade(Vector2(x,zz))+offset
	stone.face(Vector3(x,y0,z),Vector3(x,y1,zz),Vector3(xx,y1,zz),Vector3(xx,y0,z),tint)

func _foundation() -> void:
	var north := District.NORTH
	var south := District.SOUTH
	var seams := [-38.0,north.x,north.y,south.x,south.y,38.0]
	for i in range(1,seams.size()):
		_paving_strip(-43,43,seams[i-1],seams[i],0.0,Color(paving,0.82))
	# Flush stair nosings on continuous slopes. No separate step collider.
	for strip: Vector2 in [north,south]:
		for i in 6:
			var z := lerpf(strip.x,strip.y,(i+0.5)/6.0)
			_paving_strip(-32,32,z-0.027,z+0.027,0.006,paving.darkened(0.19))

func _front(section: Dictionary, room: int, index: int) -> void:
	var a: Vector2 = section.a
	var b: Vector2 = section.b
	var low := minf(District.grade(a),District.grade(b))
	var high := maxf(District.grade(a),District.grade(b))
	if is_equal_approx(low,high) and District.normal((a+b)*0.5) == Vector3.UP:
		super._front(section,room,index)
		return
	# On the rising streets the footing extends down into the paving.
	# Omit the horizontal curb here: it would hang in the air downhill.
	var span := a.distance_to(b)
	_frame((a+b)*0.5,section.inward)
	_face.origin.y = low
	_clearance(Vector3(0,1.85+(high-low)*0.5,-0.065),Vector3(span,3.8+high-low,0.66))
	_facade(span,room,index)

func _square(plot: Rect2, room: int) -> void:
	var centre := plot.get_center()
	var p := Vector3(centre.x,District.grade(centre)+0.009,centre.y)
	if room in [0,7]:
		_court_stamp(p,room == 7)
	elif room in [1,3,8]:
		# Quiet glazed borders identify the covered rooms.
		for side: int in [-1,1]:
			var across := Vector3.BACK*(plot.size.y*0.5-1.11)*side
			var along := Vector3.RIGHT*(plot.size.x*0.5-1.11)*side
			var tone := JADE if room == 3 else DYE
			stone._panel(p+across,Vector3.BACK*0.065,Vector3.RIGHT*(plot.size.x*0.5-1.05),tone)
			stone._panel(p+along,Vector3.BACK*(plot.size.y*0.5-1.18),Vector3.RIGHT*0.065,tone)
	elif room == 6:
		# The window room has its own lapis and limestone at the edge,
		# distinct from the dusty ramp even if no character is in view.
		for j in 9:
			var at := p+Vector3((j-4)*0.672,0.003,2.48)
			stone._panel(at,Vector3.BACK*0.328,Vector3.RIGHT*0.317,AZURE if j%2 else PALE)
			var cut := at+Vector3.UP*0.003
			stone.face(cut+Vector3.LEFT*0.213,cut+Vector3.BACK*0.235,
				cut+Vector3.RIGHT*0.213,cut+Vector3.FORWARD*0.235,JADE if j%2 else SUN)
	elif room == 4:
		# Shallow central gutter; small breaks suggest repaired masonry.
		_paving_strip(plot.position.x+1.63,plot.end.x-1.32,-1.91,-1.62,0.006,NIGHT.lightened(0.13))
		for j in 10:
			var xx := plot.position.x+1.71+float(j)*1.21
			_paving_strip(xx,xx+0.052,-1.89,-1.64,0.009,PALE.darkened(0.14))

func _court_stamp(p: Vector3, first: bool) -> void:
	# Hand-painted seals read from the two northern entries. Geometry
	# stays in a plane rather than z-fighting the paving or casting a box.
	var tint := Color("#ac3d29") if first else Color("#347b77")
	for i in 32:
		if i in [3,12,22,25]: continue
		var turn := Basis(Vector3.UP,i*TAU/32.0)
		var arc := p+turn.z*(2.15+0.019*sin(2.2*i))
		stone._panel(arc,turn.z*(0.089+0.022*cos(i)),turn.x*0.206,tint.lightened(0.027*(i%3)))
		if i%6 == 1:
			var streak := arc+turn.z*0.141
			stone._panel(streak,turn.z*0.021,turn.x*0.149,tint.lightened(0.14))
	var outline: Array
	if first:
		outline = [
			[Vector2(-1.04,1.25),Vector2(-0.02,-1.34),Vector2(1.03,1.25)],
			[Vector2(-0.84,0.34),Vector2(0.84,0.34)]
		]
	else:
		outline = [[
			Vector2(-0.72,1.29),Vector2(-0.72,-1.29),Vector2(0.42,-1.29),
			Vector2(0.85,-0.96),Vector2(0.85,-0.42),Vector2(0.49,-0.07),
			Vector2(-0.72,-0.07)
		],[
			Vector2(0.49,-0.07),Vector2(0.93,0.27),Vector2(0.93,0.93),
			Vector2(0.45,1.29),Vector2(-0.72,1.29)
		]]
	for path: Array in outline:
		for i in range(1,path.size()):
			var a := Layout.lift(path[i-1])
			var b := Layout.lift(path[i])
			var line := a.direction_to(b)
			stone._panel(p-(a+b)*0.5,line*(a.distance_to(b)*0.5+0.077),Vector3.UP.cross(line)*0.138,tint)

func _shipping_case(foot: Vector3, tall: bool, shade: Color) -> void:
	# The pallet, hoops and corner plates all fit the single 1.724 m
	# footprint used for routes, line-of-sight and camera shortening.
	var h := 2.45 if tall else 1.0
	var p := foot+Vector3.UP*(h*0.5)
	wood.box(p,Vector3(1.618,h-0.023,1.618),Color(shade,0.52))
	for side: int in [-1,1]:
		var y := (h*0.5-0.073)*side
		wood.box(p+Vector3.UP*y,Vector3(1.663,0.133,1.663),Color(shade.darkened(0.16),0.52))
	if tall:
		wood.box(foot+Vector3.UP*1.14,Vector3(1.654,0.131,1.654),Color(DATE,0.52))
	var slats := 8 if tall else 3
	for i in 4:
		var frame := Basis(Vector3.UP,i*PI*0.5)
		var face := p+frame.z*0.812
		for j in slats:
			var offset := ((j+0.5)/slats-0.5)*(h-0.214)
			var tone := shade.lightened(0.042*((i+j)%3))
			wood._panel(face+Vector3.UP*offset,frame.x*0.798,Vector3.UP*((h-0.214)/slats*0.5-0.009),Color(tone,0.52))
		for sign_side: int in [-1,1]:
			var strap := p+frame*Vector3(sign_side*0.522,0,0.839)
			paint.box(strap,Vector3(0.071,h-0.004,0.017),STEEL,frame)
			paint._panel(strap+frame.z*0.01+Vector3.UP*(0.24*h),frame.x*0.061,Vector3.UP*0.059,GILT)
		if i%2 == 0:
			# A faded stencil, never a look-alike of a route plaque.
			var tag := face+frame.z*0.012+Vector3.UP*(h*0.206)
			wood._panel(tag,frame.x*0.237,Vector3.UP*0.129,PALE)
			for j in 3:
				wood._panel(tag+frame.z*0.006+frame.x*(0.113*(j-1)),frame.x*0.025,Vector3.UP*0.089,UMBER)
	for side: int in [-1,1]:
		var lid := foot+Vector3.UP*h+Vector3.RIGHT*(side*0.522)
		paint._panel(lid,Vector3.BACK*0.838,Vector3.RIGHT*0.036,STEEL)

func _ogive(t: float, size: float, depth: float) -> Vector3:
	# The two cedar leaves rise to a pointed transom above the courtyard.
	var x := cos(t*PI)
	var tip := 1.0-absf(x)
	return Vector3(1.82*x*size,2.24+(1.49*sin(t*PI)+0.67*tip*tip)*size,depth)

func _cedar_portal() -> void:
	# A closed monumental door, not a lane. The wood reaches all the
	# way to the ground and the hardware travels across both leaves.
	const COUNT := 18
	for j in COUNT:
		var a := float(j)/COUNT
		var b := float(j+1)/COUNT
		var right := _ogive(a,1,0.117)
		var left := _ogive(b,1,0.117)
		var tone := DATE.lerp(IRON,0.213).lightened(0.033*((j+1)%3))
		wood.face(_face*left,_face*Vector3(left.x,0,left.z),_face*Vector3(right.x,0,right.z),_face*right,tone)
		_bar(wood,left+Vector3.BACK*0.016,Vector3(left.x,0.07,0.133),0.026,0.031,DATE.darkened(0.41))
		var block := arch_stone.lightened(0.065*(j%3))
		_panel(_ogive(a,1.0,0.171),_ogive(a,1.09,0.171),_ogive(b,1.09,0.171),_ogive(b,1.0,0.171),UMBER)
		_panel(_ogive(a,1.09,0.19),_ogive(a,1.32,0.19),_ogive(b,1.32,0.19),_ogive(b,1.09,0.19),block)
		_panel(_ogive(a,1.32,0.204),_ogive(a,1.39,0.204),_ogive(b,1.39,0.204),_ogive(b,1.32,0.204),PALE)
		var accent := _ogive((a+b)*0.5,1.202,0.213)
		_box(stone,accent,Vector3(0.153,0.153,0.025),PALE if j%2 else GILT,Basis(Vector3.BACK,PI*0.25))
		var vine := _ogive(a,1.452,0.198)
		var turn := _ogive((a+b)*0.5,1.398,0.214)
		_bar(stone,vine,turn,0.04,0.042,PALE)
		_bar(stone,turn,_ogive(b,1.452,0.198),0.04,0.042,PALE)
	for s: int in [-1,1]:
		_box(wood,Vector3(s*1.895,1.12,0.128),Vector3(0.18,2.24,0.087),UMBER)
		_box(stone,Vector3(s*2.248,1.12,0.118),Vector3(0.558,2.24,0.155),arch_stone)
		_box(stone,Vector3(s*2.248,2.22,0.151),Vector3(0.653,0.152,0.213),PALE)
		_box(wood,Vector3(s*0.055,1.501,0.159),Vector3(0.085,3.002,0.052),DATE.darkened(0.2))
		for y: float in [0.58,2.02,2.93]:
			var span := 1.49 if y<2.1 else 1.16
			_box(paint,Vector3(s*(1.691-span*0.5),y,0.185),Vector3(span,0.084,0.044),IRON)
			for i in 3:
				_box(paint,Vector3(s*(1.59-i*span*0.38),y,0.211),Vector3(0.045,0.045,0.015),GILT)
		_box(paint,Vector3(s*0.288,1.307,0.208),Vector3(0.201,0.201,0.026),GILT,Basis(Vector3.BACK,PI*0.25))
		_box(paint,Vector3(s*0.288,1.189,0.24),Vector3(0.064,0.197,0.046),IRON)
		_box(stone,Vector3(s*3.13,2.781,0.098),Vector3(0.473,5.562,0.268),arch_stone)
		_box(stone,Vector3(s*3.13,5.29,0.166),Vector3(0.703,0.22,0.346),PALE)
	# Inset ventilation band over the doors against the skyline.
	for j in 11:
		_box(stone,Vector3((j-5)*0.541,6.338,0.049),Vector3(0.181,0.298,0.113),UMBER.darkened(0.25))
	_box(stone,Vector3(0,5.613,0.23),Vector3(7.21,0.262,0.579),PALE)
	_box(wood,Vector3(0,5.842,0.307),Vector3(7.45,0.188,0.887),Color(DATE,0.51))
	for i in 14:
		_box(wood,Vector3((i-6.5)*0.51,5.442,0.427),Vector3(0.116,0.152,0.492),DATE)
