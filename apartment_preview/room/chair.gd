extends "res://apartment_preview/room/kit.gd"

## Separated from the desk batch so that guard, casters and collision travel
## together when sitting down. Local +Z points towards the backrest.
const Setup=preload("res://apartment_preview/room/setup_art.gd")
const SportSeat=preload("res://apartment_preview/room/sport_seat.gd")
const Remodel=preload("res://apartment_preview/room/chair_remodel.gd")
const DARK := Color("292b29")
const SHELL := Color("353734")
const CLOTH := Color("506475")
const THREAD := Color("938e79")

var _travel:=SLIDE
var _mono:=false
var _starter:=false
var _volt:=false
var _swivel: Node3D
var _foam: Node3D
var _neck:Node3D
var _lumbar:Node3D
var _wheels: Array[Node3D] = []
var _wheel_origins: Array[Transform3D] = []
const ROLL_R := .026
const SLIDE := Vector3(.120,0,.018)
const BASE := Vector3(1.03,0,1.075)

func populate() -> void:
	var level:=int(Setup.read(root).get("chair",0))
	_mono=level==2
	_starter=level==1
	if _starter:_travel=Vector3(.158,0,-.415)
	_volt=level==4
	if _volt:_travel=Vector3(.035,0,.665)
	if _mono:_travel=Vector3(.20,0,-.39)
	_spider()
	_flush("RunningGear")
	_swivel = Node3D.new()
	_swivel.name = "Swivel"
	root.add_child(_swivel)
	var undercarriage := root
	root = _swivel
	if level>0:
		SportSeat.new().build(self,level)
	else:
		_seat()
		_back()
	collider("Seat", Vector3(0,.239,0), Vector3(.426,.45,.406))
	collider("Backrest",Vector3(0,.644,.228),Vector3(.405,.473,.064))
	marker("Seat_centre",Vector3(0,.463,0))
	_flush("Upholstery")
	if _volt:
		var cushions:=preload("res://apartment_preview/room/eclipse_cushions.gd")
		_neck=cushions.build(self,true)
		_lumbar=cushions.build(self,false)
	root = undercarriage
	Remodel.attach(root,level)
	if level == 0:
		preload("res://apartment_preview/room/accessory_remodel.gd").base_chair(root,get_script().resource_path)
	pose(0.0)

# Keep the standing player clear of the parked chair on the left.
func approach() -> Vector3:
	return Vector3(1.63,0,1.17) if _volt else Vector3(1.34,0,1.80)

func pose(weight: float) -> void:
	var free := 1.0-clampf(weight,0,1)
	root.position = BASE + _travel*free
	root.rotation.y = PI*.5
	# The seat swivels independently while the five-legged base rolls straight.
	# Its foam and short pneumatic column take up 8 mm as weight settles.
	_swivel.rotation.y = (-1.88 if _volt else 1.64 if _mono else (1.68 if _starter else .197))*free
	_swivel.position.y = .008*smoothstep(.24,1.0,free)
	# Upholstery settles 3.8 mm while the rigid seat frame and its
	# collision/interaction anchors retain their original D positions.
	# Scale about the underside of the cushion; the piping follows it.
	var collapse := .076*smoothstep(.17,.95,1.-free)
	_foam.scale.y = 1.-collapse
	_foam.position.y = .4109*collapse
	if _volt:
		var load_back:=smoothstep(.55,1.,1.-free)
		_lumbar.scale=Vector3(1.,1.,1.-.16*load_back)
		_neck.scale=Vector3(1.,1.,1.-.09*load_back)
	var angle := _travel.length()*free/ROLL_R
	for i in _wheels.size():
		var wheel := _wheels[i]
		var at := _wheel_origins[i]
		wheel.transform = Transform3D(at.basis*Basis(RIGHT,angle),at.origin)

func _caster(index: int,leg_yaw: float) -> void:
	# Positive local Z follows the sliding direction. Each axle remains under
	# its own fork, even while the seat turns toward the standing position.
	var motion_direction := atan2(-_travel.z,_travel.x)
	push(Vector3(0,0,.26),Basis(UP,motion_direction-leg_yaw))
	box(Vector3(0,.052,.007),Vector3(.023,.014,.044),"plastic",DARK,.004)
	shade(Vector3(0,.00178,.015),.084,.078,.50,true)
	var stationary := root
	var before := _batches
	var transform := _place
	var wheel := Node3D.new()
	wheel.name = "Axle_%02d" % index
	wheel.transform = _place*Transform3D(Basis.IDENTITY, Vector3(0,.027,.014))
	root.add_child(wheel)
	_wheels.append(wheel)
	_wheel_origins.append(wheel.transform)
	root = wheel
	_place = Transform3D.IDENTITY
	_batches = {}
	for k in [-1,1]:
		var sign_x := float(k)
		var c := RIGHT*(sign_x*.011)
		cylinder(c-RIGHT*.006,c+RIGHT*.006,ROLL_R,"rubber",DARK,16)
		cylinder(c-RIGHT*.007,c+RIGHT*.007,.017,"plastic",Color("575852"),12)
		cylinder(c-RIGHT*.008,c+RIGHT*.008,.005,"metal",Color("909489"),10)
		if _starter:
			ring(c+RIGHT*sign_x*.006,RIGHT,.022,.0036,"rubber",Color("252632"),28,7)
			ring(c+RIGHT*sign_x*.007,RIGHT,.015,.0014,"starter_satin",SportSeat.CRIMSON,28,6)
			cylinder(c+RIGHT*sign_x*.007,c+RIGHT*sign_x*.009,.011,"starter_satin",DARK,20)
			continue
		if _volt:
			var hub:=c+RIGHT*sign_x*.008
			ring(hub,RIGHT,.017,.0018,"volt_metal",SportSeat.PEARL,28,6)
			ring(hub,RIGHT,.023,.0023,"rubber",SportSeat.TRIM,28,6)
			continue
		if _mono:
			ring(c+RIGHT*sign_x*.007,RIGHT,.0145,.0014,"metal",SportSeat.Mono.SILVER,20,6)
			continue
		for j in 3:
			var a := TAU*float(j)/3.0
			var spot := c + RIGHT*sign_x*.007 + Vector3(0,cos(a),sin(a))*.011
			cylinder(spot,spot+RIGHT*sign_x*.0009,.0028,"rubber",DARK,6)
	_flush("Roller")
	root = stationary
	_place = transform
	_batches = before
	pop()

func _spider() -> void:
	shade(Vector3(0,.00115,0),.61,.62,.20,true)
	for j in 5:
		var leg_yaw := float(j)*TAU/5.0+.12
		push(Vector3.ZERO,Basis(UP,leg_yaw))
		var a := Vector3(0,.135,.02)
		var b := Vector3(0,.079,.261)
		if _starter:
			push((a+b)*.5,Basis.looking_at(b-a,UP))
			box(Vector3.ZERO,Vector3(.048,.034,.258),"starter_satin",DARK,.008)
			box(UP*.017,Vector3(.026,.004,.244),"metal",Color("66676e"),.0018)
			box(UP*.019,Vector3(.017,.002,.237),"starter_lacquer",SportSeat.CRIMSON,.00095)
			pop()
			cylinder(b-UP*.024,b+UP*.017,.019,"starter_satin",DARK,24)
			ring(b+UP*.013,UP,.019,.0014,"metal",Color("777b86"),24,6)
		elif _volt:
			push((a+b)*.5,Basis.looking_at(b-a,UP))
			box(Vector3.ZERO,Vector3(.048,.031,.262),"case_powder",SportSeat.TRIM,.009)
			box(UP*.015,Vector3(.028,.004,.229),"volt_metal",Color("a6a8b8"),.0016)
			box(UP*.017,Vector3(.015,.002,.212),"rubber",SportSeat.TRIM,.0009)
			pop()
			cylinder(b-UP*.024,b+UP*.017,.022,"metal",SportSeat.TRIM,24)
			ring(b+UP*.014,UP,.021,.0017,"volt_metal",SportSeat.PEARL,28,6)
		elif _mono:
			SportSeat.Mono.spoke(self)
		else:
			cylinder(a,b,.029,"plastic",SHELL,12,.019)
			tube([a+UP*.024,Vector3(0,.141,.129),b+UP*.015],.008,"rubber",DARK,6,3)
			cylinder(Vector3(0,.055,.26),Vector3(0,.091,.26),.018,"plastic",DARK,12)
		_caster(j,leg_yaw)
		pop()
	if _mono or _volt:
		for h in [.146,.236,.302]:
			ring(UP*h,UP,.046 if h<.3 else .031,.002,"metal",SportSeat.Mono.SILVER,32,6)
	cylinder(UP*.076,UP*.246,.048,"plastic",SHELL,20,.039)
	cylinder(UP*.245,UP*.309,.036,"rubber",DARK,20,.03)
	cylinder(UP*.308,UP*.38,.024,"metal",Color("b1aca4"),20)
	cylinder(UP*.22,UP*.24,.046,"rubber",DARK,20)
	box(Vector3(0,.367,0),Vector3(.195,.035,.23),"iron",DARK,.009)
	cylinder(Vector3(.048,.355,.009),Vector3(.228,.326,.032),.007,"iron",Color("7d7e74"),10)
	box(Vector3(.22,.327,.033),Vector3(.064,.021,.042),"plastic",SHELL,.006)

const SEAT_GRID := 35
const EDGE_MAT := Color("3c5061")
const SEAT_FABRIC := "chair_twill"

func _seat_point(a: float,b: float) -> Vector3:
	var x := a*.213*(1.-.065*pow(absf(b),9.))
	var z := b*.2004*(1.-.069*pow(absf(a),9.))
	var edge := maxf(absf(a),absf(b))
	var hollow := exp(-3.85*(pow(a*.96-.05,2.)+pow((b-.064)*1.12,2.)))
	var ripple := .0013*sin(a*22.+b*4.6)*(pow(absf(b),8.)+.16*absf(a))
	var skin := .4658-.0056*hollow-.0303*pow(edge,7.)+ripple
	# A sewn repair at the near corner puckers the top very slightly.
	skin -= exp(-19.*pow(a-.76,2.)-99.*pow(b+.94,2.))*.0038
	return Vector3(x,skin,z)

func _seat_color(a: float,b: float) -> Color:
	var wear := .325*exp(-3.55*(pow(a-.19,2.)+pow((b+.14)*1.53,2.)))
	wear += .105*exp(-6.3*pow(a-.54,2.)-17.5*pow(b+.77,2.))
	var blotch := .025*sin(a*14.1+b*5.2)+.018*cos(a*7.9-b*13.8)
	return CLOTH.lerp(Color("94958b"),clampf(wear+blotch+.045,.02,.57))

func _seat() -> void:
	box(UP*.393,Vector3(.432,.047,.409),"plastic",Color("303430"),.017)
	# Flush the frame separately. The visible cover is one continuous
	# shaped foam volume, replacing the former intersecting seat box.
	_flush("SeatFrame")
	var frame := root
	_foam = Node3D.new()
	_foam.name = "FoamCushion"
	frame.add_child(_foam)
	root = _foam
	var surface := PackedVector3Array()
	var wear := PackedColorArray()
	for j in SEAT_GRID:
		var b := 2.*float(j)/float(SEAT_GRID-1)-1.
		for i in SEAT_GRID:
			var a := 2.*float(i)/float(SEAT_GRID-1)-1.
			surface.append(_seat_point(a,b))
			wear.append(_seat_color(a,b))
	drape(surface,SEAT_GRID,SEAT_FABRIC,CLOTH,Rect2(0,0,1.33,1.23),false,wear)
	var edge := PackedVector3Array()
	# Perimeter order is clockwise viewed from the top. Each loop has a
	# repeated first sample to keep woven edge UVs and tangent normals closed.
	for i in SEAT_GRID: edge.append(surface[i])
	for j in range(1,SEAT_GRID): edge.append(surface[j*SEAT_GRID+SEAT_GRID-1])
	for i in range(SEAT_GRID-2,-1,-1): edge.append(surface[(SEAT_GRID-1)*SEAT_GRID+i])
	for j in range(SEAT_GRID-2,-1,-1): edge.append(surface[j*SEAT_GRID])
	var sides := PackedVector3Array()
	var tones := PackedColorArray()
	var piping := PackedVector3Array()
	for band in 6:
		var amt := float(band)/5.
		for i in edge.size():
			var p := edge[i]
			var seam_y := .417 + .00075*sin(float(i)*.27)+.00031*cos(float(i)*.73)
			var swell := .00356*sin(amt*PI) + .002*pow(1.-amt,4.)
			swell += .00132*sin(.57*float(i)+1.4)*sin(amt*PI)*pow(maxf(absf(p.x)/.215,absf(p.z)/.201),6.)
			var radial := Vector3(p.x,0.,p.z).normalized()
			var q := p+radial*swell
			q.y=lerpf(seam_y,p.y,amt)
			sides.append(q)
			var stain := .075+.069*cos(.113*float(i))+.051*sin(.29*float(i)+2.)+.105*amt
			tones.append(EDGE_MAT.lerp(Color("83887e"),clampf(stain,0.,.33)))
			if band==1: piping.append(q-Vector3.UP*.00084+radial*.00068)
	drape(sides,edge.size(),SEAT_FABRIC,EDGE_MAT,Rect2(0,0,4.92,.109),true,tones)
	tube(piping,.00167,SEAT_FABRIC,Color("3d4c50"),6)
	# Frayed yarn/cross-stitches following one old repair, fused into the
	# same cushion batch. No fibers along the player collision edge.
	for i in 16:
		var a := .37+.027*float(i)
		var upper := _seat_point(a,-1.)
		var st := .0008*cos(float(i)*1.8)
		var lower := Vector3(upper.x+st,.422+st,-.2002+.011*pow(a,9.))
		var thick := .00036+.00008*pow(sin(float(i)*.91),2.)
		var upper_tip := upper+Vector3(.00031,.0009,-.00059)
		var thread := PackedVector3Array()
		for q in 9:
			var u := float(q)/8.
			var p := upper_tip.lerp(lower,u)
			var bow := sin(u*PI)
			p.z -= .00138*bow
			p.x += .00038*sin(u*TAU+float(i)*.32)*bow
			thread.append(p)
		tube(thread,thick,"paper",THREAD.lerp(Color("b2a898"),.17*float(i)/15.),6,1)
	for i in 7:
		var a:=.735+.012*float(i)
		var p := _seat_point(a,-1.)
		tube([p,p+Vector3(.00183,.00156,-.00117),p+Vector3(.0036,.00112,-.00135)],.00019,
			"paper",Color("a2a19a"),4,3)
	_flush("SeatTextile")
	root = frame

func _back() -> void:
	# Two steel uprights and a moulded adjustment handwheel.
	for x in [-.071,.071]:
		tube([Vector3(x,.368,.092),Vector3(x,.354,.197),Vector3(x,.384,.243),
			Vector3(x,.499,.248),Vector3(x,.61,.262)],.012,"iron",Color("454444"),9,3)
	box(Vector3(0,.583,.26),Vector3(.185,.103,.037),"plastic",DARK,.012)
	cylinder(Vector3(0,.577,.264),Vector3(0,.577,.298),.018,"metal",Color("74746e"),16)
	cylinder(Vector3(0,.577,.291),Vector3(0,.577,.312),.032,"plastic",DARK,14)
	# Curved, slightly reclined plywood shell. The back is visible from the doorway.
	var shell := PackedVector3Array()
	var pad := PackedVector3Array()
	var front := PackedVector3Array()
	var colors := PackedColorArray()
	for j in 21:
		var t := float(j)/20.0
		var b := t*2-1.0
		for i in 29:
			var a := float(i)/14.0-1.0
			var x := .209*a*(1-.105*pow(b,6))
			var y := .535+t*.345+.018*pow(a,6)*(1-2*t)
			var z := .259+.042*t-.042*a*a
			var c := Vector3(x,y,z)
			shell.append(c)
			pad.append(c-FRONT*(.044+.011*(1-b*b)-.032*pow(maxf(absf(a),absf(b)),8)))
			colors.append(CLOTH.lerp(Color("ac9f85"),.16*(1.0-b*b)+rng.randf()*.048))
	for j in 21:
		for i in 29:
			front.append(shell[j*29+28-i])
	# Grid rows grow upward, so the first array's front points toward -Z.
	drape(front,29,"plastic",SHELL)
	drape(pad,29,SEAT_FABRIC,CLOTH,Rect2(0,0,1.25,1.16),false,colors)
	var edge := PackedVector3Array()
	var seam := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in 29: indices.append(i)
	for j in range(1,21): indices.append(j*29+28)
	for i in range(27,-1,-1): indices.append(20*29+i)
	for j in range(19,-1,-1): indices.append(j*29)
	for index in indices:
		edge.append(shell[index])
		seam.append(pad[index])
	edge.append_array(seam)
	drape(edge,indices.size(),SEAT_FABRIC,Color("33485a"),Rect2(0,0,3.8,.11))
	tube(seam,.00197,SEAT_FABRIC,Color("526060"),6)
	for x in [-.071,.071]:
		cylinder(Vector3(x,.635,.252),Vector3(x,.635,.272),.008,"iron",Color("6d7069"),12)

	# Heat-transfer repair tag, fitted to the same curved injection mould.
	# It only reads when standing fairly close behind the chair.
	var repair := PackedVector3Array()
	for j in 8:
		var v:=float(j)/7.
		for i in 12:
			var u:=float(i)/11.
			var x := .043+(.5-u)*.071
			var y := .744-v*.0316
			var t := (y-.535)/.345
			var a := x/(.209*(1.-.105*pow(absf(2.*t-1.),6.)))
			var z := .259+.042*t-.042*a*a+.00075 + .0013*pow(u,7.)*pow(v,4.)
			repair.append(Vector3(x,y,z))
	# x runs left to right when viewed from behind.
	var flipped := PackedVector3Array()
	for j in 8:
		for i in 12: flipped.append(repair[j*12+11-i])
	drape(flipped,12,"workshop",Color("abac97"),Rect2(20./1536.,506./1024.,655./1536.,298./1024.))
	for k in [-1,1]:
		var x := .156*float(k)
		var r := Vector3(x,.692,.255)
		var end := r+FRONT*.00241
		cylinder(r,end,.0068,"plastic",Color("3b3f3d"),14,.00565)
		panel(end+FRONT*.0001,RIGHT*.0041,-UP*.00067,"rubber",Color("62645e"))
