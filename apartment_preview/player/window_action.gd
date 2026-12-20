## The arm follows the moving handle, not the sash. The vent itself owns
## hinge angle, hard stops, light, collision and the curtain interlock.
extends "res://apartment_preview/player/reach.gd"

var opening := true
var tip := Vector3.ZERO
var _turn := 0.
var _end := 1.38

func configure(entry:Dictionary, position:Vector3, rotation:Vector3, lens:float,
		end_eye:Vector3, end_angles:Vector3, end_lens:float) -> void:
	station = entry
	id = entry.id
	_initial_eye = position
	_initial_angles = rotation
	_initial_fov = lens
	_home_eye = end_eye
	_home_angles = end_angles
	_home_fov = end_lens
	opening = not entry.open
	_end = entry.duration
	var deviation := Vector2(end_angles.x-rotation.x,wrapf(end_angles.y-rotation.y,-PI,PI)).length()
	_gesture_start = .122+deviation*.45 if deviation>.32 else 0.
	trigger = _gesture_start+.67
	duration = trigger+_end+.74
	sample(0.)

func sample(clock:float) -> void:
	elapsed = clock
	_time = elapsed-trigger
	_contact = elapsed-contact_start if fired else minf(_time,0.)
	tip = station._owner.window_grip(clampf(_contact,0.,_end),opening)
	var u := Poses.span(-.67,.0,_time)
	var v := Poses.span(_end+.05,_end+.74,_time)
	weight = u-v
	_lift = Poses.span(-.655,-.105,_time)-Poses.span(_end+.072,_end+.691,_time)
	_pinch = Poses.span(-.243,-.012,_time)-Poses.span(_end+.024,_end+.201,_time)
	_turn = smoothstep(.0,.34,_contact) if opening else 1.-smoothstep(1.04,_end,_contact)
	var first := Poses.span(0.,maxf(_gesture_start,.33),elapsed)
	var steady := Poses.blend_angles(_initial_angles,_home_angles,first)
	eye = _initial_eye.lerp(_home_eye,first)+Vector3(.026,.023,-.026)*weight
	var focus := tip+Vector3(.016,.093,-.035)
	angles = Poses.blend_angles(steady,Poses.direction(eye,focus),weight*.72)
	fov = lerpf(lerpf(_initial_fov,_home_fov,first),67.6,weight)

func collar(previous:Vector3) -> Vector3:
	return previous+Vector3(.036,.024,-.062)*weight

func side(previous:Vector3) -> Vector3:
	return previous.slerp(Basis(Vector3.UP,-.128).x,weight).normalized()

func shoulder_offset(n:float) -> Vector3:
	return Vector3(.001,.043,-.043)*weight if n>0. else Vector3.ZERO

func drives_fingers(n:float) -> bool:
	return n>0. and _lift>.00001

func arm(hand:Hand,n:float,shoulder:Vector3,wrist:Vector3,elbow:Vector3,basis:Basis) -> Array:
	if not drives_fingers(n):
		return [wrist,elbow,basis]
	# Roll below the knob instead of jamming the three folded fingertips
	# into the painted sash. Pressure follows the oval brass underside.
	var direction := Vector3(-.4445,.033,-1.).normalized()
	var rotate := Basis.looking_at(direction,Vector3.UP)*Basis(Vector3.BACK,-1.2944-.9296*_turn)
	var pinch_center := Vector3(-.032956,-.035403,-.116327)
	var pad := smoothstep(.0,.21,_turn)-smoothstep(.27,.75,_turn)
	var contact := Vector3(-.00283,-.02173+.00152*pad-.00069*smoothstep(.57,.91,_turn),.01186)
	var grip := tip+contact-Vector3.UP*(.0065*(1.-_pinch)*_turn)-rotate*pinch_center
	var forearm := _arm_bend(shoulder,grip,.29)
	var swing := sin(PI*_lift)
	wrist = wrist.lerp(grip,_lift)+Vector3(.038,.016,.024)*swing
	elbow = elbow.lerp(forearm,_lift)+Vector3(.023,.0,-.041)*swing
	basis = basis.slerp(rotate,_lift)
	hand.pose(lerpf(.325,.46,_lift),_pinch)
	return [wrist,elbow,basis]
