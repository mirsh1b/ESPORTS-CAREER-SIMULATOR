## Sitting down on the edge, transferring weight to the hands and sliding
## towards the pillow. Distances are metres in the bed station's own layout.
## This is a body track: the position of the eyes is derived from the spine.
## The player keeps the ordinary live camera, lens, collider and room.
extends RefCounted

const Motion = preload("res://apartment_preview/player/furniture_motion.gd")
var take := Motion.Take.SPRING
const Fixture = preload("res://apartment_preview/player/fixture_frame.gd")
const Poses = preload("res://apartment_preview/player/poses.gd")
const LIE_SECONDS := 3.92
const RISE_SECONDS := 3.46
const UP := Vector3.UP
const DEG := PI / 180.
const FLOOR := .077
# Seconds, hip centre, sagittal tilt, yaw and roll in degrees. Arriving:
# pivot with the left foot, find the mattress, compress, sit for a beat.
const DOWN := [
	[.00,Vector3(1.734,.844,4.400),Vector3(-1,94,0)],
	[.25,Vector3(1.601,.837,4.397),Vector3(-7,60,-2.1)],
	[.49,Vector3(1.426,.817,4.381),Vector3(-10,16,-3.3)],
	[.73,Vector3(1.273,.759,4.379),Vector3(-13,-31,-2.1)],
	[.94,Vector3(1.123,.658,4.387),Vector3(-18,-64,-.6)],
	[1.13,Vector3(1.039,.572,4.387),Vector3(-15,-79,1.3)],
	[1.29,Vector3(1.026,.540,4.382),Vector3(-8,-81,1.7)],
	[1.46,Vector3(1.014,.553,4.370),Vector3(-3,-78,.8)]]
# Rising concludes with a push and a step away. Do not swivel back around
# towards the wall. The two halves meet with identical first derivatives.
const UP_FROM_EDGE := [
	[.00,Vector3(1.599,.846,4.381),Vector3(0,-74,0)],
	[.21,Vector3(1.536,.847,4.386),Vector3(-1,-74,-.5)],
	[.42,Vector3(1.387,.835,4.399),Vector3(-7,-77,-1.7)],
	[.66,Vector3(1.255,.776,4.400),Vector3(-17,-83,-1.1)],
	[.88,Vector3(1.149,.664,4.397),Vector3(-23,-87,.3)],
	[1.10,Vector3(1.064,.567,4.390),Vector3(-16,-85,1.1)],
	[1.29,Vector3(1.026,.540,4.382),Vector3(-8,-81,1.7)],
	[1.46,Vector3(1.014,.553,4.370),Vector3(-3,-78,.8)]]
const TURN := [
	[1.66,Vector3(.986,.561,4.348),Vector3(4,-69,-1.7)],
	[1.93,Vector3(.925,.568,4.313),Vector3(11,-53,-3.6)],
	[2.26,Vector3(.816,.583,4.276),Vector3(22,-30,-7.2)],
	[2.53,Vector3(.737,.584,4.240),Vector3(33,-14,-8.6)],
	[2.80,Vector3(.682,.578,4.218),Vector3(49,-4,-6.8)],
	[3.11,Vector3(.662,.576,4.208),Vector3(67,-1,-3.6)],
	[3.39,Vector3(.666,.572,4.208),Vector3(81,.4,-1.4)],
	[3.65,Vector3(.670,.570,4.210),Vector3(87.6,.1,.2)],
	[3.92,Vector3(.670,.571,4.210),Vector3(87,0,0)]]
# Ankles and the pitch/yaw of each sock. The heel leaves the parquet
# first. It rises outside the wooden rail; only then does it come inboard.
const L_PIVOT := [
	[0.,Vector3(1.734,FLOOR,4.494),Vector3(-4,95,0)],
	[.16,Vector3(1.674,.107,4.501),Vector3(-10,65,2)],
	[.38,Vector3(1.406,.138,4.369),Vector3(-12,14,4)],
	[.59,Vector3(1.388,FLOOR,4.236),Vector3(-4,-39,0)],
	[.84,Vector3(1.409,FLOOR,4.224),Vector3(-4,-71,0)],
	[1.16,Vector3(1.413,FLOOR,4.227),Vector3(-4,-77,0)]]
const R_PIVOT := [
	[0.,Vector3(1.734,FLOOR,4.306),Vector3(-4,83,0)],
	[.24,Vector3(1.739,FLOOR,4.304),Vector3(-4,35,0)],
	[.42,Vector3(1.690,.113,4.345),Vector3(-14,-16,-4)],
	[.67,Vector3(1.515,.137,4.479),Vector3(-16,-65,-4)],
	[.87,Vector3(1.444,FLOOR,4.505),Vector3(-4,-89,0)],
	[1.14,Vector3(1.446,FLOOR,4.508),Vector3(-4,-92,0)]]
const L_STEP := [
	[0.,Vector3(1.571,FLOOR,4.291),Vector3(-4,-69,0)],
	[.15,Vector3(1.577,FLOOR,4.291),Vector3(-4,-69,0)],
	[.42,Vector3(1.565,.111,4.270),Vector3(-7,-73,2)],
	[.74,Vector3(1.430,.092,4.216),Vector3(-7,-78,2)],
	[.93,Vector3(1.413,FLOOR,4.227),Vector3(-4,-77,0)],
	[1.16,Vector3(1.413,FLOOR,4.227),Vector3(-4,-77,0)]]
const R_STEP := [
	[0.,Vector3(1.626,FLOOR,4.471),Vector3(-4,-79,0)],
	[.29,Vector3(1.599,.085,4.481),Vector3(-5,-84,-2)],
	[.57,Vector3(1.484,.079,4.506),Vector3(-4,-89,0)],
	[.84,Vector3(1.442,FLOOR,4.508),Vector3(-4,-91,0)],
	[1.14,Vector3(1.446,FLOOR,4.508),Vector3(-4,-92,0)]]
const L_OVER := [
	[1.45,Vector3(1.413,FLOOR,4.227),Vector3(-4,-77,0)],
	[1.65,Vector3(1.474,.136,4.135),Vector3(-3,-63,-4)],
	[1.94,Vector3(1.490,.415,3.911),Vector3(17,-46,-6)],
	[2.16,Vector3(1.362,.657,3.784),Vector3(36,-27,-7)],
	[2.42,Vector3(1.079,.743,3.623),Vector3(55,-11,-6)],
	[2.65,Vector3(.794,.715,3.520),Vector3(68,3,-4)],
	[2.93,Vector3(.556,.600,3.456),Vector3(71,11,0)],
	[3.09,Vector3(.511,.553,3.456),Vector3(76,15,2)],
	[3.31,Vector3(.501,.558,3.471),Vector3(74,17,5)],
	[3.67,Vector3(.487,.556,3.468),Vector3(72,20,7)],
	[3.92,Vector3(.487,.556,3.468),Vector3(72,20,7)]]
const R_OVER := [
	[1.64,Vector3(1.446,FLOOR,4.508),Vector3(-4,-92,0)],
	[1.87,Vector3(1.498,.138,4.381),Vector3(-3,-72,4)],
	[2.13,Vector3(1.519,.308,4.161),Vector3(12,-54,8)],
	[2.36,Vector3(1.444,.521,3.927),Vector3(21,-40,9)],
	[2.58,Vector3(1.335,.701,3.735),Vector3(42,-30,6)],
	[2.85,Vector3(1.023,.693,3.546),Vector3(61,-11,2)],
	[3.10,Vector3(.888,.610,3.483),Vector3(68,-9,-1)],
	[3.30,Vector3(.842,.554,3.450),Vector3(76,-12,-4)],
	[3.57,Vector3(.832,.559,3.451),Vector3(74,-13,-6)],
	[3.92,Vector3(.823,.556,3.452),Vector3(74,-14,-7)]]
# Wrist motion is deliberately asymmetric: brace on the right, lift the
# left hand clear of the leading knee, rest it over the lower ribs.
const L_HAND := [
	[.00,Vector3(1.673,.829,4.672),Vector3(-79,95,86)],
	[.27,Vector3(1.344,.861,4.480),Vector3(-64,67,52)],
	[.51,Vector3(1.165,.806,4.226),Vector3(-38,49,25)],
	[.83,Vector3(1.031,.662,4.099),Vector3(-16,28,7)],
	[1.06,Vector3(.991,.520,4.065),Vector3(-5.3,25,-1)],
	[1.25,Vector3(.991,.505,4.065),Vector3(-5.3,25,-1)],
	[1.50,Vector3(.991,.510,4.065),Vector3(-5.3,25,-1)],
	[1.73,Vector3(.898,.627,4.064),Vector3(-12,16,-1.7)],
	[2.03,Vector3(.735,.763,4.012),Vector3(-11,-13,-10)],
	[2.37,Vector3(.542,.785,4.015),Vector3(-16,-29,-19)],
	[2.67,Vector3(.430,.747,4.098),Vector3(-8,-46,-21)],
	[2.98,Vector3(.410,.763,4.238),Vector3(-5,-67,-18)],
	[3.31,Vector3(.475,.744,4.350),Vector3(-4,-80,-12)],
	[3.58,Vector3(.508,.732,4.368),Vector3(-6,-76,-8)],
	[3.92,Vector3(.501,.737,4.364),Vector3(-5,-74,-9)]]
const R_HAND := [
	[.00,Vector3(1.667,.827,4.125),Vector3(-79,95,-86)],
	[.25,Vector3(1.848,.831,4.209),Vector3(-78,41,-62)],
	[.50,Vector3(1.707,.806,4.399),Vector3(-73,2,-45)],
	[.79,Vector3(1.478,.757,4.586),Vector3(-49,-29,-26)],
	[1.02,Vector3(1.212,.612,4.619),Vector3(-28,-71,-12)],
	[1.23,Vector3(1.008,.520,4.641),Vector3(-5.5,-85,2)],
	[1.48,Vector3(1.008,.504,4.641),Vector3(-5.5,-85,2)],
	[2.14,Vector3(1.008,.503,4.641),Vector3(-5.5,-85,2)],
	[2.49,Vector3(1.008,.505,4.641),Vector3(-5.5,-85,2)],
	[2.70,Vector3(1.013,.552,4.607),Vector3(-4,-44,8)],
	[2.98,Vector3(1.026,.662,4.474),Vector3(-11,7,17)],
	[3.31,Vector3(.973,.600,4.263),Vector3(-16,10,19)],
	[3.56,Vector3(.970,.533,4.187),Vector3(-5,5,12)],
	[3.92,Vector3(.964,.522,4.179),Vector3(-5,3,7)]]
const L_RELEASE := [
	[.00,Vector3(1.614,.829,4.130),Vector3(-79,-74,86)],
	[.38,Vector3(1.471,.814,4.125),Vector3(-69,-62,64)],
	[.65,Vector3(1.302,.722,4.115),Vector3(-45,-42,37)],
	[.97,Vector3(1.065,.560,4.088),Vector3(-9,6,6)],
	[1.15,Vector3(.991,.509,4.065),Vector3(-5.3,25,-1)],
	[1.40,Vector3(.991,.505,4.065),Vector3(-5.3,25,-1)]]
const R_RELEASE := [
	[.00,Vector3(1.727,.829,4.670),Vector3(-79,-74,-86)],
	[.38,Vector3(1.565,.858,4.647),Vector3(-72,-59,-65)],
	[.71,Vector3(1.378,.752,4.679),Vector3(-42,-47,-41)],
	[.96,Vector3(1.161,.584,4.664),Vector3(-20,-76,-15)],
	[1.15,Vector3(1.008,.524,4.641),Vector3(-5.5,-85,2)],
	[1.4,Vector3(1.008,.505,4.641),Vector3(-5.5,-85,2)]]

var _down := DOWN+TURN
var _up := UP_FROM_EDGE+TURN
var _leg_tracks := [[L_PIVOT+L_OVER,R_PIVOT+R_OVER],[L_STEP+L_OVER,R_STEP+R_OVER]]
# Keep the sleep pose through a separately randomized wake-up.
var _rest_take := -1
var _rising := false
var _frame:=Transform3D.IDENTITY
var clock := 0.
var amount := 0.
var waist := Vector3.ZERO
var collar := Vector3.ZERO
var side := Vector3.RIGHT
var forward := Vector3.FORWARD
var head := Vector3.ZERO
var y_turn := 0.
var hips := Vector3.RIGHT
var legs := [[],[]]
var arms := [[],[]]
var loads := PackedVector3Array()
var _plant := Vector2.ZERO
var _palm: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _ankle: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _sole: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY]
var _basis: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY]

func update(progress:float,rising:bool,station:Dictionary,look_yaw:float) -> void:
	if not rising or _rest_take<0:
		_rest_take = take
	_rising = rising
	_frame=Fixture.read(station)
	if _frame!=Transform3D.IDENTITY:
		station=Fixture.local_entry(station,_frame)
		look_yaw-=Fixture.yaw(_frame)
	var t := progress*LIE_SECONDS
	if rising:
		# Chin and shoulders lift first. Feet push off before the hips do.
		t = (1.-progress)*LIE_SECONDS-.076*sin(progress*PI)
	clock = clampf(t,0.,LIE_SECONDS)
	amount = Poses.span(0.,.160,t)
	var trunk := _interpolate(_up if rising else _down,t)
	var attitude:Vector3 = trunk[1]
	if rising:
		var push := Poses.span(1.39,2.39,t)-Poses.span(2.94,3.92,t)
		var rise := Poses.span(1.40,2.7,t)-Poses.span(3.47,3.92,t)
		attitude += Vector3(-7.3*rise,4.1*push,-2.8*push)
		trunk[0] += Vector3(.018,.012,-.004)*push
	y_turn = attitude.y*DEG
	hips = Basis(Vector3.UP,y_turn).x
	# Lower limbs pivot first, while the ribs and the neck stay behind to
	# watch the actual support palm. A rigid torso would occlude this view.
	var twist := Poses.span(.18,.93,t)-Poses.span(1.12,2.51,t)
	if not rising:
		attitude.y += 24.*twist
	else:
		attitude.y += 11.*twist
	# The pelvis loads the near edge before the shoulders settle.
	# The opposite shoulder leads when pushing up from the pillow.
	var contact:=Poses.span(1.05,1.255,t)-Poses.span(1.255,1.56,t)
	var transfer:=Poses.span(1.53,2.1,t)-Poses.span(2.1,2.72,t)
	if rising:
		attitude.x-=4.2*contact
		attitude.z-=2.2*transfer
	else:
		attitude.x-=1.9*contact
		trunk[0].y-=.009*contact
	attitude.z+=1.55*contact
	# Work in bed-local space before solving elbows and mattress pressure.
	var sweep := Poses.span(1.49,2.32,t)-Poses.span(2.42,3.54,t)
	match take:
		Motion.Take.SPRING:
			attitude.x -= 5.5*contact
			trunk[0].y += .022*(Poses.span(.24,.57,t)-Poses.span(.57,1.03,t))
		Motion.Take.SWING:
			attitude.y += 8.*sweep
			attitude.z -= 3.4*sweep
		Motion.Take.DRIVE:
			attitude.x -= (8. if rising else -5.)*sweep
			attitude.y -= 5.*twist
	var frame := Basis.from_euler(attitude*DEG)
	waist = trunk[0]
	waist.y += .015*(Poses.span(.75,1.227,t)-Poses.span(1.58,2.17,t))
	waist.y += .003*Poses.span(3.1,3.54,t)
	side = frame.x
	forward = -frame.z
	collar = waist+frame.y*lerpf(.554,.535,Poses.span(.37,1.19,t))
	var chin := Poses.span(.26,1.22,t)-Poses.span(2.67,3.65,t)
	var facing := -Basis(Vector3.UP,look_yaw).z
	var lead := Poses.span(.07,.61,t)-Poses.span(1.84,2.51,t)
	var reach := .057+.065*Poses.span(.12,.79,t)
	var offset := forward*reach*(1.-lead)+facing*lead*(.155+.033*chin)
	head = collar + offset + frame.y*(.222-.031*chin)
	# One small, damped pillow reaction. Both trajectories meet the exact
	# rest transform with zero slope, regardless of the free look angle.
	var pillow := Poses.span(3.34,3.65,t)
	var settle := Poses.span(3.44,3.91,t)
	head.y += .062*(Poses.span(2.78,3.45,t)-settle)
	head = head.lerp(station.eye,settle)
	head.y += .017*(Poses.span(3.27,3.54,t)-pillow)-.0047*(pillow-settle)
	if rising:
		head += Vector3(.018,.026,-.036)*(Poses.span(1.18,2.19,t)-Poses.span(3.18,3.92,t))
	var recline := Poses.span(2.93,3.8,t)
	waist.y += .006*recline
	collar.y -= .004*recline
	_prepare_support(t)
	_load(station._owner,t,pillow)
	for i in 2:
		_leg(i,t)
		_arm(i,t)
	if _frame!=Transform3D.IDENTITY:
		waist=_frame*waist
		collar=_frame*collar
		head=_frame*head
		hips=_frame.basis*hips
		side=_frame.basis*side
		forward=_frame.basis*forward
		y_turn+=Fixture.yaw(_frame)
		for i in 2:
			for j in 5:
				legs[i][j]=_frame*Vector3(legs[i][j])
			legs[i][5]=_frame.basis*Vector3(legs[i][5])
			arms[i][0]=_frame*Vector3(arms[i][0])
			arms[i][1]=_frame*Vector3(arms[i][1])
			arms[i][2]=_frame.basis*Basis(arms[i][2])

func _prepare_support(t:float) -> void:
	for i in 2:
		var n := 2.*i-1.
		var step := _interpolate(_leg_tracks[1 if _rising else 0][i],t)
		_ankle[i] = step[0]
		_ankle[i].y = maxf(.078,_ankle[i].y)
		if i==0 and not _rising:
			_ankle[i].x += .043*(Poses.span(.18,.45,t)-Poses.span(.57,.82,t))
		_sole[i] = Basis.from_euler(step[1]*DEG)
		var reach := _interpolate(L_HAND if i==0 else R_HAND,t)
		if _rising and t<1.50:
			var exit := _interpolate(L_RELEASE if i==0 else R_RELEASE,t)
			var v := Poses.span(1.14,1.50,t)
			reach[0] = exit[0].lerp(reach[0],v)
			reach[1] = exit[1].lerp(reach[1],v)
		_palm[i] = reach[0]
		# Free arm swings clear of the knee. Finish before the palm plants.
		var arc := Poses.span(1.73,2.57,t)-Poses.span(2.83,3.82,t)
		var swing := Poses.span(.06,.42,t)-Poses.span(.42,.91,t)
		if take == Motion.Take.SWING:
			_palm[i] += Vector3(.048,.065,.052*n)*swing
			if i==0:
				_palm[i] += Vector3(.038,.090,-.048)*arc
				reach[1].z -= 18.*arc
		elif take == Motion.Take.DRIVE and i==0:
			_palm[i] += Vector3(.085,.044,.032)*arc
			reach[1].x += 12.*arc
		elif take == Motion.Take.SPRING:
			_palm[i].y += .083*swing
			if i==0:
				_palm[i].y += .041*arc
		_basis[i] = Basis.from_euler(reach[1]*DEG)
		var begin := 1.06 if i==0 else 1.23
		if _rising:
			begin = 1.14
		var release := 1.52 if i==0 else 2.45
		_plant[i] = Poses.span(begin-.34,begin-.03,t)-Poses.span(release+.08,release+.36,t)
		var pin := Poses.span(begin-.163,begin,t)-Poses.span(release,release+.14,t)
		var locked := Vector3(.991,.530,4.065) if i==0 else Vector3(.986,.530,4.626)
		_palm[i] = _palm[i].lerp(locked,pin)
		var flat := Basis.from_euler(Vector3(-9.,55. if i==0 else -148.,0.)*DEG)
		_basis[i] = _basis[i].slerp(flat,pin)
		if i==0:
			# Clear the rising left knee, then open the thumb and lay the
			# hand on the ribs, following their turn rather than the bed.
			var cross := Poses.span(2.36,2.673,t)-Poses.span(2.738,3.154,t)
			var over := Poses.span(2.912,3.248,t)-Poses.span(3.389,3.905,t)
			_palm[i].y += .093*cross+.027*over
			if _rising:
				_palm[i].y += .030*(Poses.span(2.94,3.346,t)-Poses.span(3.527,3.906,t))
			var lay := Poses.span(2.852,3.686,t)
			_palm[i].y -= .013*lay
			_basis[i] = _basis[i]*Basis(Vector3.BACK,.341*lay)
			_plant[i] += .14*Poses.span(2.75,3.45,t)
		if i==1:
			# Sweep past the outside of the bent knee, not through the thigh.
			var clear := Poses.span(.55,.792,t)-Poses.span(.878,1.139,t)
			if not _rising:
				clear = Poses.span(.77,.991,t)-Poses.span(1.071,1.191,t)
			_palm[i] += Vector3(0.,.019,.024)*clear
			var loose := Poses.span(3.12,3.54,t)
			_plant[i] += .72*loose
			_palm[i].y += .022*loose
		var rest := Poses.span(2.86,3.78,t)
		var tucked := (_rest_take==Motion.Take.SWING and i==0) or (_rest_take==Motion.Take.DRIVE and i==1)
		var ease := Poses.span(3.13,3.88,t)
		var relaxed := Vector3(57.,28.,14.) if i==0 else Vector3(66.,-21.,-9.)
		if tucked:
			# Draw one heel up the sheet, knee falls a little to the outside.
			_ankle[i] += Vector3(.045*n,0.,.135)*ease
			relaxed = Vector3(38.,-24.*n,-11.*n)
		_sole[i] = _sole[i].slerp(Basis.from_euler(relaxed*DEG),ease)
		if i==0:
			_ankle[i] += Vector3(-.029,0.,-.076)*rest
			_palm[i] = _palm[i].lerp(Vector3(.548,.748,4.382),rest)
			_basis[i] = _basis[i].slerp(Basis.from_euler(Vector3(-2.,-79.,-7.)*DEG),rest)
		else:
			_ankle[i] += Vector3(.012,0.,.001)*rest
			_palm[i] = _palm[i].lerp(Vector3(.974,.519,4.148),rest)
			_basis[i] = _basis[i].slerp(Basis.from_euler(Vector3(-3.,8.,19.)*DEG),rest)
		if _rest_take==Motion.Take.SWING:
			if i==0:
				_palm[i] += Vector3(.013,.009,.091)*rest
			else:
				_palm[i] += Vector3(.076,0.,.075)*rest
		elif _rest_take==Motion.Take.DRIVE:
			if i==0:
				_palm[i] += Vector3(.026,.004,-.064)*rest
			else:
				_palm[i] += Vector3(-.049,.011,.036)*rest
		if _rising:
			var lead := Poses.span(1.7,2.52,t)-Poses.span(3.05,3.81,t)
			_palm[i] += Vector3(n*.011,-.014,-.027)*lead*(1.-_plant[i])
			_ankle[i] += Vector3(.023,.014,.024*n)*lead

func _load(room:Node,t:float,pillow_weight:float) -> void:
	if not is_instance_valid(room):
		return
	var seated := Poses.span(.995,1.223,t) if _rising else Poses.span(1.040,1.270,t)
	var back := Poses.span(2.92,3.54,t)
	var shift := Poses.span(1.59,2.39,t)
	var shoulders := waist.lerp(collar,.62)
	loads.resize(8)
	var rebound:=Poses.span(1.05,1.255,t)-Poses.span(1.255,1.56,t)
	loads[0] = Vector3(waist.x,seated*(.053-.012*shift+(.003 if _rising else .009)*rebound),waist.z)
	loads[1] = Vector3(shoulders.x,.034*back,shoulders.z)
	for i in 2:
		var begin := 1.060 if i==0 else 1.216
		if _rising:
			begin = 1.115
		var finish := 1.48 if i==0 else 2.47
		var support := Poses.span(begin-.055,begin+.145,t)-Poses.span(finish,finish+.15,t)
		var palm_centre := _palm[i]-_basis[i].z*.064
		loads[i+2] = Vector3(palm_centre.x,support*(.017 if i==0 else .019),palm_centre.z)
		var heel := _ankle[i]+_sole[i].z*.066-_sole[i].y*.021
		var contact := 3.09 if i==0 else 3.30
		var press := Poses.span(contact-.116,contact+.018,t)
		loads[i+4] = Vector3(heel.x,press*(.015 if i==0 else .013),heel.z)
		# The front roll under each thigh follows the pivot independently.
		var bearing := Poses.span(.916,1.147,t)-Poses.span(1.484+.211*i,1.90+.235*i,t)
		var upper := waist+hips*(.086*(2.*i-1.))
		var thigh := upper.lerp(_ankle[i],.44)
		var z := clampf(thigh.z-.047 if i==0 else thigh.z-.019,4.177,4.557)
		if _rising and i==0:
			# The last transfer to the feet is to the left thigh.
			var pivot := 1.-Poses.span(1.10,1.26,t)
			thigh.x -= .068*pivot
			z += .059*pivot
		loads[i+6] = Vector3(minf(1.195,thigh.x),(.031 if i==0 else .028)*bearing,z)
	if room.has_method("set_bed_pressures"):
		room.set_bed_pressures(Fixture.pressure(loads,_frame) if t>.001 else PackedVector3Array())
		for i in 2:
			var support := loads[i+2]
			var altitude:float = _surface(room,support.x,support.z)
			var contact := _plant[i]
			var touch := 1.062 if i==0 else 1.226
			if _rising:
				touch = 1.125
			contact *= Poses.span(touch-.121,touch,t)
			contact *= 1.-Poses.span(1.51 if i==0 else 2.51,1.63 if i==0 else 2.63,t)
			var pad := .026 if i==0 else (.026+.004*Poses.span(1.43,1.795,t))
			var support_y := altitude+pad
			if contact>.00001:
				# The bed is not a plane. Support the wrist heel and the soft
				# fingertips independently of the depressed palm centre.
				var roll := .019 if i==1 else -.019
				for pad_point in [Vector3(-.0757 if i==1 else .0757,-.0115,-.083),Vector3(roll,-.016,-.006),Vector3(-.0746,-.010,-.105),Vector3(-.0746,-.011,-.102),Vector3(-roll,-.017,-.008),Vector3(.013,-.003,-.157),Vector3(-.011,-.003,-.176),Vector3(-.041,-.003,-.163),Vector3(.04,-.003,-.147)]:
					var relative:Vector3 = _basis[i]*pad_point
					var p := _palm[i]+relative
					if p.x<1.225 and p.z<4.691:
						support_y = maxf(support_y,_surface(room,p.x,p.z)-relative.y)
			_palm[i].y = lerpf(_palm[i].y,support_y,contact)
			if _rising and i==0:
				_palm[i].y += .010*(Poses.span(1.00,1.06,t)-Poses.span(1.07,1.15,t))
			if i==1:
				var settle := Poses.span(2.51,2.643,t)-Poses.span(2.68,2.80,t)
				_palm[i].y += .011*settle if _rising else .002*settle
			var heel := loads[i+4]
			var edge:float = _surface(room,heel.x,heel.z)
			var w := Poses.span(2.84 if i==0 else 3.04,3.012 if i==0 else 3.216,t)
			_ankle[i].y = lerpf(_ankle[i].y,edge+.082,w)
	elif room.has_method("set_bed_weight"):
		room.set_bed_weight(seated)
	if room.has_method("set_pillow_weight"):
		room.set_pillow_weight(pillow_weight)

func _surface(room:Node,x:float,z:float)->float:
	var target:=_frame*Vector3(x,0.,z)
	return float(room.bed_surface_at(target.x,target.z))-_frame.origin.y

func _leg(i:int,t:float) -> void:
	var n := 2.*i-1.
	var foot := _ankle[i]
	var toes := -_sole[i].z
	var heel := foot-toes*.066-_sole[i].y*.021
	var toe := foot+toes*.191-_sole[i].y*.039
	var hip := waist+hips*(.086*n)
	var facing := -Basis(Vector3.UP,y_turn).z
	var lift := Poses.span(1.28,2.52,t)
	var out := .088+.151*lift+Poses.span(2.52,3.68,t)*(.48 if i==0 else .88)
	var pole := facing.lerp(UP,lift)+hips*n*out
	pole += hips*n*Poses.span(2.91,3.77,t)*(-.08 if i==0 else -.42)
	if (_rest_take==Motion.Take.SWING and i==0) or (_rest_take==Motion.Take.DRIVE and i==1):
		pole = pole.lerp(UP+hips*n*.32,Poses.span(3.13,3.88,t))
	var sit := Poses.span(.65,1.14,t)-Poses.span(1.67,2.33,t)
	var knee := _joint(hip,foot,.410,.416+.048*sit,pole)
	legs[i] = [hip,knee,foot,heel,toe,_sole[i].x]

func _arm(i:int,t:float) -> void:
	var n := 2.*i-1.
	var shoulder := collar.lerp(waist,.064)+side*(.194*n)
	var body_turn := Poses.span(1.42,2.6,t)
	var pole := side*n*.88-forward*.42
	var plane := Vector3(.96*n,-.45,.42)
	pole = pole.lerp(plane,body_turn)
	var wrist := _palm[i]
	var support := Poses.span(.65,1.08,t)-Poses.span(1.51 if i==0 else 2.45,1.89 if i==0 else 2.84,t)
	# On the edge the palms carry weight outside the hips. Guide the
	# elbows away from the ribs even while the thumbs turn inward.
	pole = pole.lerp(side*n*1.32-forward*.48+_basis[i].z*.18,support)
	var elbow := _joint(shoulder,wrist,.305,.296,pole,true)
	# Compress a sleeve a little, but never let the bend of the elbow pass
	# through the blanket plane while the hand is taking the body's weight.
	if t>1.68:
		elbow.y = maxf(elbow.y,.567)
	var release:=1.52 if i==0 else 2.45
	var curl := lerpf(.32,.08,Poses.span(.12,.99,t))
	curl += (.10 if i==0 else .13)*Poses.span(release+.06,release+.58,t)
	curl += (.061 if i==0 else .017)*Poses.span(1.65,2.16,t)
	# Relax fingers independently as each hand leaves the mattress.
	var flex:=Poses.span(release,release+.19,t)-Poses.span(release+.19,release+.50,t)
	curl+=.13*flex*(1.-_plant[i])
	arms[i] = [wrist,elbow,_basis[i],curl,_plant[i]]

static func _joint(a:Vector3,b:Vector3,upper:float,lower:float,bend:Vector3,soft:bool=false) -> Vector3:
	var d := a.distance_to(b)
	if d<.0001:
		return a+bend.normalized()*upper
	var axis := (b-a)/d
	var dir := bend-axis*bend.dot(axis)
	if dir.length_squared()<.0001:
		dir = Vector3.UP-axis*axis.y
	var h := (upper*upper-lower*lower+d*d)/(2.*d)
	var extent := upper*upper-h*h
	if soft:
		# A braced elbow bends through full extension rather than popping
		# between an exactly straight limb and the opposite IK branch.
		extent = .5*(extent+sqrt(extent*extent+.000043))
	return a+h*axis+sqrt(maxf(.000004,extent))*dir.normalized()

## Piecewise C¹ curve with time-scaled tangents, including real pauses.
static func _interpolate(keys:Array,t:float) -> Array:
	var i := 1
	while i<keys.size()-1 and t>keys[i][0]:
		i += 1
	var before:Array = keys[maxi(0,i-2)]
	var a:Array = keys[i-1]
	var b:Array = keys[i]
	var after:Array = keys[mini(keys.size()-1,i+1)]
	var f := clampf((t-float(a[0]))/(float(b[0])-float(a[0])),0.,1.)
	var p := Poses._curve(before[1],a[1],b[1],after[1],before[0],a[0],b[0],after[0],f)
	var r := Poses._curve(before[2],a[2],b[2],after[2],before[0],a[0],b[0],after[0],f)
	return [p,r]
