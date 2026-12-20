## Four identical momentary gestures, one real rocker per wall.
## Lighting owns the hinge and click. Player owns navigation and the one
## contact event; this reusable action only poses its existing hand and lens.
extends "res://apartment_preview/player/reach.gd"

var _rocker:Node3D
var _face:Basis
var _switch_on:=false
var _impact:=0.
var _point:=0.

func configure(entry:Dictionary, position:Vector3, rotation:Vector3, lens:float,
		end_eye:Vector3, end_angles:Vector3, end_lens:float) -> void:
	station=entry
	id=entry.id
	_rocker=entry.rocker
	_face=_rocker.get_parent_node_3d().global_basis.orthonormalized()
	_switch_on=entry.on
	_initial_eye=position
	_initial_angles=rotation
	_initial_fov=lens
	_home_eye=end_eye
	_home_angles=end_angles
	_home_fov=end_lens
	var heading:=absf(wrapf(rotation.y-end_angles.y,-PI,PI))
	_gesture_start=.09+heading*.38 if heading>.32 else 0.
	trigger=_gesture_start+.504
	duration=trigger+.607
	sample(0.)

func sample(clock:float) -> void:
	elapsed=clock
	_time=clock-trigger
	_contact=clock-contact_start if fired else minf(_time,0.)
	# Approach the raised half, compress slightly as the rocker snaps
	# through its centre, wait for the spring to settle, and release.
	_lift=Poses.span(-.504,0.,_time)-Poses.span(.127,.599,_contact)
	_impact=smoothstep(.0,.052,_contact)-smoothstep(.064,.145,_contact)
	_point=Poses.span(-.462,-.082,_time)-Poses.span(.182,.546,_contact)
	weight=Poses.span(-.502,-.049,_time)-Poses.span(.158,.607,_contact)
	var turn:=Poses.span(0.,maxf(.32,_gesture_start),clock)
	eye=_initial_eye.lerp(_home_eye,turn)+_face*Vector3(-.022,-.033,-.023)*weight
	var base:=Poses.blend_angles(_initial_angles,_home_angles,turn)
	var focus:=Poses.direction(eye,station.target)
	angles=Poses.blend_angles(base,focus+Vector3(-.071,-.034,.022),weight)
	fov=lerpf(lerpf(_initial_fov,_home_fov,turn),63.4,weight)

func collar(previous:Vector3)->Vector3:
	return previous+_face*Vector3(-.026,-.018,-.042)*weight

func side(previous:Vector3)->Vector3:
	return previous.slerp(_face.x,weight*.84).normalized()

func shoulder_offset(n:float)->Vector3:
	return _face*Vector3(-.01,.018,-.019)*weight if n>0. else Vector3.ZERO

func drives_fingers(n:float)->bool:
	return n>0. and _lift>.00001

func arm(hand:Hand,n:float,shoulder:Vector3,wrist:Vector3,elbow:Vector3,basis:Basis) -> Array:
	if n<0. or _lift<=.00001 or not is_instance_valid(_rocker):
		return [wrist,elbow,basis]
	var tip:=hand.indicate(_point,_impact)
	var pose:=_face*Basis(Vector3.UP,.23)*Basis(Vector3.RIGHT,.32-.065*_impact)*Basis(Vector3.BACK,-.54)
	# Follow the *actual* plate through its 94 ms mechanical stroke. The
	# sign is determined once, before the independent circuit toggles.
	var rest:=Vector3(-.0044,-.020 if _switch_on else .0113,.00632)
	var contact:=_rocker.to_global(rest)
	# indicate() returns a centre in the animated pad, not its skin.
	# Account for the measured skin depth at this approach angle.
	var depth:=.00436+.00322*_rocker.rotation.x+.000412*_impact
	var pad:=contact+_face.z*depth
	var curve:=sin(PI*_lift)
	var goal:=pad-pose*tip
	wrist=wrist.lerp(goal,_lift)+_face*Vector3(.061,.108,.031)*curve
	var bend:=_arm_bend(shoulder,wrist,n)
	elbow=elbow.lerp(bend,_lift)
	basis=basis.slerp(pose,_lift)
	return [wrist,elbow,basis]
