extends RefCounted
## A small, non-playable winter courtyard for the two real north windows.
## All solid scenery shares a vertex-colour batch; two featherweight batches
## translate the snow; eight tiny rigid pieces animate one distant pedestrian.
## No outside physics, navigation, career simulation or third-party assets.
var xyz := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var faces := PackedInt32Array()
var random := RandomNumberGenerator.new()
var ink := {}
var gallery: RefCounted

func _c(code: String) -> Color:
	if not ink.has(code):
		ink[code] = Color.html(code)
	return ink[code]

func _shade(c: Color, l: float) -> Color:
	return Color(c.r*l,c.g*l,c.b*l,1.)

# Snow and concrete keep their cool cast in the last blue light, without
# competing for the eye with electrical light indoors. Lit windows stay warm.
func _twilight(tone: Color) -> Color:
	var warm := smoothstep(.18,.295,tone.r-tone.b)*smoothstep(.72,.93,tone.r)
	var cool := Color(.635*tone.r+.034,.704*tone.g+.055,.838*tone.b+.041)
	return cool.lerp(tone,warm*.93).clamp()

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tone: Color) -> void:
	var start := xyz.size()
	var n := (b-a).cross(c-a).normalized()
	xyz.append(a)
	xyz.append(b)
	xyz.append(c)
	xyz.append(d)
	tone = _twilight(tone)
	for j in 4:
		colors.append(tone)
		normals.append(n)
	faces.append_array(PackedInt32Array([start,start+2,start+1,start,start+3,start+2]))

func _face(x: float, y: float, z: float, w: float, h: float, tone: Color) -> void:
	var a := Vector3(x-.5*w,y-.5*h,z)
	_quad(a,a+Vector3.RIGHT*w,a+Vector3(w,h,0),a+Vector3.UP*h,tone)

func _graded(x: float,y: float,z: float,w: float,h: float,base: Color,top: Color) -> void:
	_face(x,y,z,w,h,base)
	colors[-1] = _twilight(top)
	colors[-2] = _twilight(top)

func _prism(x: float,y: float,z: float,w: float,h: float,d: float,tone: Color,
		cap := Color.TRANSPARENT) -> void:
	var a := Vector3(x-w*.5,y-h*.5,z)
	var b := a+Vector3.RIGHT*w
	var hi := Vector3.UP*h
	var depth := Vector3.FORWARD*d
	_quad(a,b,b+hi,a+hi,tone)
	_quad(a+depth,a,a+hi,a+hi+depth,_shade(tone,.79))
	_quad(b,b+depth,b+hi+depth,b+hi,_shade(tone,.84))
	_quad(a+hi,b+hi,b+hi+depth,a+hi+depth,cap if cap.a else _shade(tone,1.08))
	_quad(a+depth,b+depth,b,a,_shade(tone,.63))

func _line(a: Vector3,b: Vector3,r: float,t: Color,end_width := -1.) -> void:
	var side := (b-a).cross(Vector3.BACK).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var e := r if end_width<0. else end_width
	_quad(a-side*r*.5,a+side*r*.5,b+side*e*.5,b-side*e*.5,t)

func build(parent: Node3D) -> void:
	random.seed = 19870322
	gallery=preload("res://apartment_preview/art/yard_facade.gd").new(self)
	_background()
	_block(-18.75, -24.4, 15, 5, _c("bec7c8"))
	_block(25.40, -30.7, 7, 6, _c("9eafbf"))
	# The side passage opens onto another row rather than an abrupt plane.
	var trees_seed:=random.state
	_block(-42.25, -31.3, 8, 5, _c("a7b6c0"))
	random.state=trees_seed
	gallery=null
	var yard_detail := preload("res://apartment_preview/art/yard_detail.gd").new(self)
	yard_detail.build()
	_power_lines()
	_birch(-.50,-6.27,12.88,.153,.65)
	_birch(6.39,-8.70,13.50,.144,-.13)
	_birch(10.24,-6.35,12.90,.17,-.28)
	_birch(-8.118,-6.15,11.50,.182,-.40)
	_birch(3.13,-16.10,10.10,.14,.08)
	_birch(13.13,-16.18,11.50,.17,.48)
	_birch(-16.09,-18.96,9.97,.156,.41)
	_birch(19.03,-19.08,11.36,.171,.72)
	_birch(-20.96,-21.52,10.43,.167,-.59)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = xyz
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_INDEX] = faces
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Outside • winter light"
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.
	var yard := MeshInstance3D.new()
	yard.name = "Beyond the glass"
	yard.mesh = surface
	yard.material_override = mat
	yard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(yard)
	for i in 2:
		var fall:=preload("res://apartment_preview/art/yard_snow.gd").new()
		fall.make(i,mat)
		parent.add_child(fall)

	var walker:=preload("res://apartment_preview/art/yard_walk.gd").new()
	walker.make(self,mat)
	parent.add_child(walker)

func _background() -> void:
	gallery.distance_layers()
	for j in 7:
		var x := -69.+j*23.
		var top := random.randf_range(3.,16.)
		var body := _c("b4c6d3").lerp(_c("d0d5d8"),random.randf())
		_face(x,top*.5-5.,-44.,22.,top+10.,body)
		_face(x,top,-43.9,22.1,.19,_c("9aaab6"))
		for i in 7:
			for floor_id in int((top+8.)/2.63):
				_face(x-9.+i*3.,top-1.6-floor_id*2.63,-43.80,1.45,1.17,
					_c("9eb1c5") if random.randf()>.09 else _c("ead9b9"))

func _block(start: float,z: float,bays: int,floors: int,body: Color) -> void:
	const W := 2.92
	const H := 2.74
	const BASE := -5.50
	var xmid := start+(bays-1)*W*.5
	var roof := BASE+floors*H
	var width := bays*W
	var mortar := _shade(body,.74)
	var snow := _c("ebf0f3")
	_prism(xmid,.5*(roof+BASE)-.50,z-.01,width,H*floors+1.,9.,mortar,snow)
	_prism(xmid,roof+.07,z+.21,width+.40,.25,9.20,_shade(body,.77),snow)
	_face(xmid,roof+.23,z+.225,width+.43,.118,snow)
	gallery.rooftop(start,z,bays,roof)
	for section in bays:
		var x := start+section*W
		var glassed := section%5 == 1 or section%5 == 2
		var stair := section%5 == 4
		var tier := body.lerp(_c("dbcdb8"),.32 if section%5<2 else .0)
		if stair:
			tier = _shade(body,.81)
			_prism(x,roof+.46,z-1.,1.73,.91,1.8,_c("b4bac0"),snow)
			_face(x,roof+.91,z-.9,1.96,.14,snow)
			_prism(x,-4.24,z+.32,1.66,2.50,.32,_c("778396"))
			_prism(x,-2.99,z+1.24,2.44,.15,1.36,_c("677783"),snow)
			_face(x,-4.39,z+.34,1.24,2.2,_c("475969"))
			_face(x+.06,-3.22,z+.36,.43,.134,_c("ffe6a9"))
			_face(x+.38,-4.04,z+.369,.044,.46,_c("bdc8cf"))
			_face(x+.795,-4.04,z+.365,.11,.21,_c("3f4d56"))
			_face(x-.86,-3.57,z+.345,.33,.23,_c("496072"))
			_face(x-.86,-3.57,z+.354,.15,.105,_c("e2e4e6"))
			# Stray TV aerials against the sky, with a lead to the roof hatch.
			var top := Vector3(x+.57,roof+1.93,z-1.11)
			_line(top-Vector3.UP*1.22,top,.048,_c("6c7684"))
			_line(top-Vector3.RIGHT*.63,top+Vector3.RIGHT*.63,.037,_c("61717e"))
			for j in 4:
				var rod := top+Vector3.RIGHT*(j-1.5)*.30
				_line(rod-Vector3(.075,.118,.24),rod+Vector3(.075,.118,.24),.029,_c("85929d"))
			_line(top-Vector3.UP*.34,top+Vector3(.52,-1.47,.16),.017,_c("626b74"))
		if section%5 == 0:
			_face(x-W*.46,1.23,z+.23,.082,13.2,_c("718698"))
			_face(x-W*.46-.018,1.23,z+.26,.022,13.2,_c("a7b3b7"))
		for level in floors:
			var y := BASE+level*H+H*.5
			if stair and level == 0:
				continue
			var cast := _shade(tier,random.randf_range(.927,1.015))
			cast = cast.lerp(_c("859caf"),(.25 if level < 2 else .085))
			_graded(x,y,z,W-.040,H-.052,_shade(cast,.91),_shade(cast,1.08))
			gallery.facade(x,y,z,W,H,cast,section,level,stair)
			# Dark joint and its little snowy lip separate the concrete slabs.
			_face(x,y-H*.5+.058,z+.006,W-.07,.035,_shade(cast,1.05))
			_face(x-W*.5+.047,y,z+.005,.040,H-.054,_shade(cast,.83))
			if level == floors-1:
				_graded(x,y+H*.5-.133,z+.006,W-.084,.23,cast,_shade(cast,.71))
			var wy := y+(.12 if not stair else -.47)
			var ww := 1.17 if stair else (1.84 if glassed else 1.56)
			var wh := 1.23 if stair else 1.38
			# Grey run-off directly beneath the sash, not uniform grunge.
			if not glassed and not stair:
				for s: int in [-1,1]:
					var drip := x+s*(ww*.48)
					_graded(drip,wy-wh*.5-.31,z+.008,.087,.53,_shade(cast,.934),_shade(cast,.75))
					_graded(drip+s*.105,wy-wh*.5-.196,z+.009,.064,.30,_shade(cast,.928),_shade(cast,.84))
			if glassed and level < floors-1:
				_graded(x-.113,y+.995,z+.010,W-.55,.66,_shade(cast,.96),_shade(cast,.58))
			_window(x,wy,z,ww,wh)
			if glassed and level>0:
				_balcony(x,y-.88,z,W-.63,level)
			elif not stair and random.randf()<.155:
				var cond := x+ww*.5+.36
				_prism(cond,wy-.50,z+.22,.50,.31,.23,_c("b9c3c6"),snow)
				_face(cond-.09,wy-.5,z+.23,.22,.21,_c("7d929e"))

func _window(x: float,y: float,z: float,w: float,h: float) -> void:
	var frame := _c("e1e4dc") if random.randf()<.54 else _c("a3a298")
	var tint := _c("344d64").lerp(_c("778b9f"),random.randf())
	var warm := random.randf()<.19
	if warm:
		tint = _c("e0a668").lerp(_c("ffeabb"),random.randf())
	var drapes := Vector2(random.randf_range(.075,.337),random.randf_range(.075,.337))
	var pivot := x+w*(.15 if random.randf()>.45 else -.134)
	var cross := random.randf()>.57
	gallery.window(x,y,z,w,h,frame,tint,warm,pivot,drapes,cross)

func _balcony(x:float,y:float,z:float,w:float,level:int) -> void:
	var finish: Color = [_c("7c958d"),_c("ad9787"),_c("8398a4"),_c("abb4b9")][random.randi_range(0,3)]
	var glazed := random.randf()<.48
	var glass := _c("728696")
	var carpet := false
	if glazed:
		glass = _c("728696") if random.randf()>.13 else _c("ccbb97")
	elif level>2:
		carpet = random.randf()<.32
	gallery.balcony(x,y,z,w,level,finish,glazed,glass,carpet)

func _power_lines() -> void:
	# Tv and communication cables under natural sag. Pillars stand clear of
	# the car lane, on the far grass border next to the hedge.
	const CABLE_Z:float=-17.429
	for offset:float in [.0,.21]:
		var last:=Vector3(-19.,6.+offset,CABLE_Z)
		for j in range(1,37):
			var t:=float(j)/36.
			var point:=Vector3(lerpf(-19.,27.,t),6.-2.31*4.*t*(1.-t)+offset,
				CABLE_Z+.163*sin(t*PI))
			_line(last,point,.021,_c("546471"))
			last=point
	# The two small groups resemble the birds on the old PC wallpaper.
	# Anchor feet to the rendered cable segments, not the analytic curve:
	# the two differ by a few millimetres between suspension points.
	for perch:Vector3 in [Vector3(-.84,.21,1.),Vector3(-.396,.21,-.91),
			Vector3(8.47,.21,.94),Vector3(8.932,.21,-1.),Vector3(9.411,.21,-.84)]:
		var step:float=(perch.x+19.)/46.*36.
		var arc:=floorf(step)/36.
		var other:=arc+1./36.
		var lo:=Vector3(lerpf(-19.,27.,arc),6.-2.31*4.*arc*(1.-arc),CABLE_Z+.163*sin(arc*PI))
		var hi:=Vector3(lerpf(-19.,27.,other),6.-2.31*4.*other*(1.-other),CABLE_Z+.163*sin(other*PI))
		_perch(lo.lerp(hi,step-floorf(step))+Vector3.UP*perch.y,perch.z)
	for x:float in [-19.,27.]:
		var p:=Vector3(x,-6.05,CABLE_Z-.199)
		var cap:=Vector3(x,6.485,p.z)
		_prism(x,.216,p.z,.243,12.531,.224,_c("8998a2"))
		_line(p-Vector3.RIGHT*.093,cap-Vector3.RIGHT*.093,.038,_c("c8cdd0"))
		_prism(x,-5.34,p.z+.044,.296,1.42,.313,_c("6d7983"))
		_prism(x,-4.974,p.z+.061,.319,.081,.343,_c("9a4943"))
		for i in 2:
			var q:=Vector3(x,5.953+i*.214,CABLE_Z)
			_prism(x,q.y-.029,q.z+.134,.672,.067,.381,_c("485768"))
			_line(q-Vector3(.0,.049,.0),q+Vector3(.0,.102,.0),.093,_c("748777"))
			for k in 3:
				_prism(x,q.y+.013+.035*k,q.z+.064,.128,.018,.128,_c("64746b"))

func _perch(point:Vector3, length:float) -> void:
	var ahead:=Vector3(length,.0,.105)
	var up:=Vector3.UP*absf(length)
	var side:=Vector3.BACK*absf(length)
	var dark:=_c("202d38")
	var back:=_c("33404a")
	for shift:float in [-.022,.025]:
		_line(point+ahead*shift,point+ahead*(shift+.007)+up*.061,.012,dark)
	_line(point-ahead*.055+up*.092,point-ahead*.188+up*.004,.067,dark,.033)
	# Soft winter plumage, folded wing, chin and short triangular bill.
	_plume(point+up*.105,ahead*.103+up*.045,up*.073,side*.063,back)
	_plume(point-ahead*.017+up*.107+side*.041,ahead*.091+up*.045,up*.048,side*.031,dark)
	_plume(point+up*.18+ahead*.074,ahead*.052,up*.047,side*.044,dark)
	_line(point+up*.176+ahead*.102,point+up*.165+ahead*.174,.029,dark,.003)

func _plume(origin:Vector3,dx:Vector3,dy:Vector3,dz:Vector3,tone:Color) -> void:
	var prior:=PackedVector3Array()
	for band in 5:
		var pitch:=lerpf(-1.535,1.535,float(band)/4.)
		var ring:=PackedVector3Array()
		for j in 8:
			var a:=TAU*j/8.
			ring.append(origin+dy*sin(pitch)+(dx*cos(a)+dz*sin(a))*cos(pitch))
		if band>0:
			for j in 8:
				var k:=(j+1)%8
				_quad(prior[j],prior[k],ring[k],ring[j],_shade(tone,.81+.073*band))
		prior=ring

func _birch(x: float,z: float,high: float,rad: float,drift: float) -> void:
	# Several visible trunks are nearer than the opposite facade. They are
	# genuinely round, so white bark and dark seams turn with the viewpoint.
	const RINGS := 24
	const FACES := 7
	var root := Vector3(x,-6.05,z)
	var low := root
	var dark := _c("4e5862")
	var deep := z < -13.
	var a0 := random.randf_range(-.3,.3)
	var r0 := rad
	var direction := random.randf_range(.0,TAU)
	var lean := random.randf_range(.05,.17)
	for j in range(1,RINGS+1):
		var t := float(j)/RINGS
		var wander := Vector3(lean*sin(t*9.5+a0)-lean*sin(a0),0.,.14*sin(6.1*t))
		var cur := root+Vector3(t*drift, high*t,0.)+wander
		var r1 := rad*pow(1.-t*.973,.77)
		var bark := _c("c8c9c4").lerp(dark,.12+random.randf()*.12)
		for f in FACES:
			var a := a0+TAU*f/FACES
			var b := a0+TAU*(f+1)/FACES
			var v := Vector3(cos(a),0.,sin(a))
			var w := Vector3(cos(b),0.,sin(b))
			var shade := .76+.22*maxf(0.,-.81*v.x+.58*v.z)
			_quad(low+v*r0,cur+v*r1,cur+w*r1,low+w*r0,_shade(bark,shade))
		for k in (3 if deep else 7):
			var s := random.randf()
			var knot := low.lerp(cur,s)
			var theta := random.randf_range(-1.30,1.30)
			var width := lerpf(r0,r1,s)*random.randf_range(.14,.73)
			var edge := Vector3(cos(theta),0.,-sin(theta))
			knot += Vector3(sin(theta),0.,cos(theta))*(lerpf(r0,r1,s)+.0023)
			var length := random.randf_range(.007,.032)
			if t < .32 and k < 2:
				length *= 1.63
			_quad(knot-edge*width,knot+edge*width*.74,knot+edge*width+Vector3.UP*length*.26,
				knot-edge*width*.34+Vector3.UP*length,_shade(dark,random.randf_range(.93,1.46)))
		if j>4 and j<RINGS:
			# Golden-angle phyllotaxis avoids alternating, flat ladder branches.
			direction += 2.40+random.randf_range(-.26,.26)
			var azimuth := Vector3(cos(direction),0.,sin(direction))
			var crown := smoothstep(.56,1.,t)
			var reach := random.randf_range(1.35,2.38)*(1.-.56*crown)
			var steepness := random.randf_range(.20,.78)+.90*crown
			var origin := low.lerp(cur,random.randf_range(.15,.83))
			_bough(origin,(azimuth+Vector3.UP*steepness).normalized(),reach,r0*.43,deep)
		low = cur
		r0 = r1

func _bough(origin: Vector3,heading: Vector3,reach: float,width: float,deep: bool) -> void:
	var p := origin
	var v := heading
	var tone := _c("434e57").lerp(_c("7c8893"),random.randf()*.44)
	var d := width
	var count := 5 if deep else 7
	for j in count:
		var s := float(j+1)/count
		var wobble := Vector3(random.randf_range(-.16,.16),random.randf_range(-.10,.14),random.randf_range(-.17,.17))
		v = (v+wobble+Vector3.UP*(.16*(1.-s)-.05)).normalized()
		var q := p+v*reach/count
		var w := maxf(.009,width*(1.-.84*s))
		_line(p-v*.01,q,d,tone,w)
		if j<2 and width>.034:
			var r := Vector3.UP*minf(.018,d*.31)
			_line(p+r,q+r*.74,d*.22,_c("9eacb8"),w*.16)
		if j >= 1:
			var angle := random.randf_range(.33,.86)*(-1. if j%2==0 else 1.)
			var fork := v.rotated(Vector3.BACK,angle)
			fork.z += random.randf_range(-.45,.45)
			var amount := reach*random.randf_range(.20,.49)*(1.13-.36*s)
			_spray(q,fork.normalized(),amount,maxf(w*.57,.008),deep)
		d = w
		p = q

func _spray(origin: Vector3,heading: Vector3,reach: float,width: float,deep: bool) -> void:
	var p := origin
	var v := heading
	var count := 3 if deep else 5
	var tone := _c("4e5964").lerp(_c("8b98a4"),random.randf()*.68)
	var droop := random.randf_range(.02,.29)
	for j in count:
		var s := float(j+1)/count
		var wobble := Vector3(random.randf_range(-.15,.15),random.randf_range(-.09,.12),random.randf_range(-.14,.14))
		v = (v+wobble-Vector3.UP*droop*s).normalized()
		var q := p+v*reach/count
		var w := maxf(width*(1.16-.76*s),.0077)
		_line(p-v*.003,q,w,tone,w*.77)
		if not deep and j in [1,3]:
			var fork := v.rotated(Vector3.BACK,random.randf_range(.23,.82)*(-1. if j==1 else 1.))
			var end := q+fork*reach*random.randf_range(.16,.33)
			var tip := end+(fork-Vector3.UP*.41).normalized()*reach*.17
			var fine := tone.lerp(_c("9ba9b3"),.25)
			_line(q,end,.0086,fine,.0074)
			_line(end,tip,.0075,fine,.004)
		p = q
