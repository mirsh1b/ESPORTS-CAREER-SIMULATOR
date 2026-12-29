## Approach ends at the outside edge of the chair, not at an invisible
## camera marker inside the cushion. This profile leaves space to put one
## hand out first, carry the hips over the seat, then take weight.
extends RefCounted

const Motion = preload("res://apartment_preview/player/furniture_motion.gd")
var take := Motion.Take.SPRING
const Fixture = preload("res://apartment_preview/player/fixture_frame.gd")
const Poses = preload("res://apartment_preview/player/poses.gd")
const SIT_SECONDS := 2.45
const STAND_SECONDS := 2.23

var eye := Vector3.ZERO
var angles := Vector3.ZERO
var fov := Poses.DESK_FOV
var kin := 0.
var arm := 0.
var chair := 0.
var brace := 0.
var compression:=0.
var released := 0.
var clock := 0.
var departing := false

var _frame:=Transform3D.IDENTITY
var _keys: Array = []
var shift := Vector3.ZERO
var _rest_time := 0.
var _rest_take := Motion.new()

# Brief shoulders-forward focus, sideways readjustment or a relaxed lean.
# The hands remain on their devices. Fade out before monitor framing.
func rest(delta:float,locked:bool) -> void:
	if locked:
		_rest_time = 0.
		shift = shift.move_toward(Vector3.ZERO,delta*.23)
		return
	if _rest_time == 0.:
		_rest_take.begin("seated")
	_rest_time += delta
	var lean := pressure(.65,1.48,2.95,_rest_time)
	var offset:Vector3 = [Vector3(-.026,-.009,0.),Vector3(-.008,.003,.022),Vector3(.017,.009,-.012)][_rest_take.take]
	shift = shift.move_toward(_frame.basis*offset*lean,delta*.23)
	if _rest_time > 5.:
		_rest_time = 0.
var _brace_frame := Basis.IDENTITY
var _brace_wrist := Vector3.ZERO
var _brace_elbow := Vector3.ZERO

# A small staggered release, never a click or a simulated keypress.
func finger_lift(right:bool) -> Vector4:
	var t := _rest_time - (.31 if right else 0.) - .12*_rest_take.take
	var first := pressure(.72,1.10,1.61,t)
	var second := pressure(.94,1.32,1.93,t)
	if right:
		return Vector4(first*.65,second,0.,0.)
	return Vector4(second,first,.36*first,.62*second)

func configure(station:Dictionary,leaving:bool,start:Vector3,rotation:Vector3,lens:float) -> void:
	_frame=Fixture.read(station)
	station=Fixture.local_entry(station,_frame)
	if _frame!=Transform3D.IDENTITY:
		start=_frame.affine_inverse()*start
		rotation=Fixture.local_angles(rotation,_frame)
	departing = leaving
	shift = Vector3.ZERO
	_rest_time = 0.
	var seat:Vector3 = station.eye
	var base:Vector3 = station.approach+Vector3.UP*Poses.STANDING_EYE
	var handpad:Vector3 = station.get("brace",seat+Vector3(-.263,-.42083,.395))
	_brace_frame = Basis.from_euler(Vector3(-.062,PI*.5-.089,.025))
	_brace_wrist = handpad+Vector3(.108,.01886,.028)
	_brace_elbow = _brace_wrist+Vector3(.257,.147,.079)
	_brace_wrist=_frame*_brace_wrist
	_brace_elbow=_frame*_brace_elbow
	_brace_frame=_frame.basis*_brace_frame
	var begin := [0.,start,rotation,lens]
	if departing:
		# Tip the shoulders toward the table before lifting off. Only then
		# look for the open side of the chair. This is not a reversed sit.
		var first := _tilt(-31.,101.,-.29)
		first.y = lerp_angle(rotation.y,first.y,.66)
		_keys = [
			begin,
			[.155,seat+Vector3(.043,-.021,.031),first,65.],
			[.330,seat+Vector3(.128,.065,.115),_tilt(-42.,122.,.66),65.2],
			[.489,seat+Vector3(.165,.228,.255),_tilt(-41.,148.,1.02),65.6],
			[.665,seat+Vector3(.207,.390,.433),_tilt(-29.,177.,-.28),65.85],
			[.841,base+Vector3(-.072,-.009,-.092),_tilt(-14.,201.,-.31),66.],
			[1.,base,_tilt(-7.,207.,0.),Poses.STANDING_FOV]]
	else:
		var first := _tilt(-46.,53.,-.31)
		first.y = lerp_angle(rotation.y,first.y,.44)
		_keys = [
			begin,
			[.148,base+Vector3(-.071,-.011,-.102),first,66.],
			[.303,seat+Vector3(.293,.369,.403),_tilt(-53.,62.,.54),65.9],
			[.482,seat+Vector3(.179,.233,.267),_tilt(-47.,76.,1.01),65.55],
			[.651,seat+Vector3(.111,.046,.122),_tilt(-34.,87.,-.1),65.28],
			[.774,seat+Vector3(.058,-.014,.042),_tilt(-27.,91.,-.45),65.13],
			[.913,seat+Vector3(.016,-.004,.006),_tilt(-23.1,90.4,.08),65.],
			[1.,seat,Poses.seated_view(station),Poses.DESK_FOV]]
	sample(0.,0.)

func sample(t:float,breath:float) -> void:
	clock = t
	var pose := Poses.sample(_keys,t)
	eye = _frame*Vector3(pose[0])
	angles = Fixture.world_angles(pose[1],_frame)
	fov = pose[2]
	var end := Poses.span(.88,1.,t)
	eye.y += end*breath
	if departing:
		kin = 1.-Poses.span(.225,.815,t)
		arm = 1.-Poses.span(.062,.735,t)
		# The casters roll as the weight comes off the column, not before.
		chair = 1.-Poses.span(.265,.74,t)
		brace = Poses.span(.106,.29,t)-Poses.span(.426,.65,t)
	else:
		kin = Poses.span(.139,.765,t)
		arm = Poses.span(.299,.985,t)
		chair = Poses.span(.575,.945,t)
		brace = Poses.span(.21,.435,t)-Poses.span(.673,.878,t)
	# The moving column follows the seat, then the upper body catches up.
	# Each pulse has zero velocity at both ends, including interrupted turns.
	if departing:
		compression=.006*pressure(.079,.184,.302,t)
	else:
		compression=.011*pressure(.634,.753,.864,t)-.003*pressure(.759,.846,.972,t)
	# Follow the loaded shoulder on the turn and settle on the chair spring.
	var turn := pressure(.06,.38,.76,t)
	var settle := pressure(.63,.77,.94,t)
	match take:
		Motion.Take.SPRING:
			compression *= 1.45
			eye.y += .029*pressure(.43,.69,.97,t) if departing else .016*pressure(.77,.87,.99,t)
			angles.x -= deg_to_rad(3.2)*pressure(.04,.22,.52,t) if departing else deg_to_rad(2.6)*settle
		Motion.Take.SWING:
			eye += _frame.basis*Vector3(.012,0.,.042)*turn
			angles.y += deg_to_rad(5.5 if departing else -5.5)*turn
			angles.z -= deg_to_rad(1.7)*turn
		Motion.Take.DRIVE:
			eye += _frame.basis*Vector3(-.036,-.018,0.)*turn
			angles.x -= deg_to_rad(4.)*turn
			angles.y += deg_to_rad(3.)*settle
	eye.y-=compression*.71
	angles.z+=compression*.26
	released = end

static func pressure(a:float,b:float,c:float,t:float) -> float:
	return Poses.span(a,b,t)-Poses.span(b,c,t)

func hand_progress(right:bool) -> float:
	# Leave the support palm pinned while the mouse hand clears the edge.
	if departing:
		return 1.-Poses.span(.029 if right else .088,.681 if right else .765,clock)
	return Poses.span(.285 if right else .351,.917 if right else .985,clock)

func _tilt(p:float,y:float,r:float) -> Vector3:
	return Vector3(deg_to_rad(p),deg_to_rad(y),deg_to_rad(r))

## Left palm only. The table edge has its own passive support, independently
## of key presses, chair-pan movement and eye. Follow with the elbow; it
## never teleports underneath the writing surface.
func table_hand(h:Node3D,wrist:Vector3,elbow:Vector3,rotation:Basis) -> Array:
	var load := Poses.span(.57,.975,brace)
	var forearm_rise := sin(PI*brace)
	var load_shift:=pressure(.108,.256,.474,clock) if departing else pressure(.423,.636,.758,clock)
	var planted := _brace_wrist+Vector3.UP*(.0028*(1.-load))
	var w := wrist.lerp(planted,brace)+_frame.basis*Vector3(-.009,.086,.013)*forearm_rise
	var e := elbow.lerp(_brace_elbow,brace)+_frame.basis*Vector3(-.018,.060,.013)*forearm_rise
	e+=_frame.basis*Vector3(.007,-.021,.014)*load_shift*load
	h.table_press(Poses.span(.03,.944,brace))
	return [w,e,rotation.slerp(_brace_frame,brace).orthonormalized()]


## The unweighted leg passes in front of the five casters, never through
## the seat or across the loaded foot. Keep the camera and collar controls
## separate from this low, slower plant.
func guide_leg(n:float,knee:Vector3,ankle:Vector3,heel:Vector3,toe:Vector3) -> Array:
	var t := clock
	if n<0.:
		var step := Poses.span(.17,.30,t)-Poses.span(.305,.433,t)
		if departing:
			step = Poses.span(.256,.387,t)-Poses.span(.420,.502,t)
		var rise := Vector3.UP*.029*step
		return [knee+Vector3.UP*.009*step,ankle+rise,heel+rise,toe+rise]
	var leg := Poses.span(.251,.424,t)-Poses.span(.503,.711,t)
	var backwards := .253
	var sideways := .058
	if departing:
		leg = Poses.span(.287,.456,t)-Poses.span(.522,.722,t)
		backwards = .230
		sideways = .064
	var foot_up := Poses.span(.363,.448,t)-Poses.span(.529,.674,t)
	var corner := 0.
	if departing:
		foot_up = Poses.span(.478,.552,t)-Poses.span(.593,.708,t)
		# Skirt the exposed drawer corner before placing the unweighted foot.
		corner = Poses.span(.464,.530,t)-Poses.span(.559,.630,t)
	var arc := Vector3(-backwards*leg,.031*foot_up,sideways*leg-.081*corner)
	var knee_arc := Vector3(-backwards*.94*leg,.023*leg,sideways*.99*leg-.037*corner)
	arc=_frame.basis*arc
	return [knee+_frame.basis*knee_arc,ankle+arc,heel+arc,toe+arc]
