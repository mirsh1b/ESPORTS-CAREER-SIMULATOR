## Crouch beside the desk, draw the tower out of its niche and lower the
## side panel. Room provides the live trajectory in metres; the camera and
## both hands share that clock through the entire turn, including reversal.
extends "res://apartment_preview/player/reach.gd"

var opening := true
var body_time := 0.
var pose:Dictionary
var _kneel := 0.
var _rest := 0.
var _reach := 0.
var _retreat := 0.
var _end := 2.45
var _sweep := 0.
var _hinged:=false

func configure(entry:Dictionary, position:Vector3, rotation:Vector3, lens:float,
		end_eye:Vector3, end_angles:Vector3, end_lens:float) -> void:
	station = entry
	id = entry.id
	_fixture=Fixture.read(entry)
	_hinged=entry.get("panel_profile","")=="premium_hinge"
	_initial_eye = position
	_initial_angles = rotation
	_initial_fov = lens
	_home_eye = end_eye
	_home_angles = end_angles
	_home_fov = end_lens
	opening = not entry.opened
	_end = entry.duration
	var first := end_angles if opening else Poses.seated_view(entry)
	var gap := Vector2(first.x-rotation.x,wrapf(first.y-rotation.y,-PI,PI)).length()
	_gesture_start = .100+gap*.46 if gap>.31 else 0.
	trigger = _gesture_start+((.965 if opening else .506) if _hinged else (1.65 if opening else .79))
	duration = trigger+_end+((.69 if opening else 1.12) if _hinged else (.87 if opening else 1.68))
	sample(0.)

func sample(clock:float) -> void:
	elapsed = clock
	_time = elapsed-trigger
	_contact = elapsed-contact_start if fired else minf(_time,0.)
	var t := _contact if opening else _end-_contact
	body_time = clampf(t,0.,_end)
	pose = station._owner.get_case_pose(body_time)
	if _hinged:
		_hinge_view(t)
		return
	_kneel = Poses.span(-1.65,-.264,t)
	_reach = Poses.span(-.78,.008,t)
	_rest = Poses.span(_end-.045,_end+.758,t)
	_lift = _reach-Poses.span(_end-.093,_end+.552,t)
	_retreat = Poses.span(.031,1.232,t)
	weight = _kneel
	_sweep = Poses.span(1.41,2.348,t)
	var initial := _home_angles if opening else Poses.seated_view(station)
	var align := Poses.span(0.,maxf(_gesture_start,.30),elapsed)
	var base := Poses.blend_angles(_initial_angles,initial,align)
	var entry := _home_eye if opening else Vector3(station.eye)
	var pedestal := _initial_eye.lerp(entry,align) if opening else _home_eye
	var above := Vector3(1.115,.603,.575)
	above.x += .624*smoothstep(.04,1.072,t)
	above.y -= .065*_retreat
	above.z += .063*_retreat
	var focal:Vector3 = pose.center+_v(Vector3(.122,.046,-.002))
	focal = focal.lerp(Vector3(pose.panel)+_v(Vector3(0.,.062,.0)),_sweep*.68)
	var knee_eye := _p(above).lerp(station.eye,_rest)
	var deep := Poses.direction(knee_eye,focal.lerp(station.focus,_rest))
	# Lower first so the view is underneath the desktop before advancing.
	var lowered := Poses.span(-1.62,-.51,t)
	var forward := Poses.span(-1.4,-.17,t)
	var local_forward:=_fixture.affine_inverse()*(knee_eye-pedestal+_fixture.origin)
	eye=pedestal+_v(Vector3(local_forward.x*forward,local_forward.y*lowered,local_forward.z*forward))
	var bend := sin(_kneel*PI)
	var aim := Poses.direction(eye,station.target)
	var standing := base if opening else _home_angles
	angles = Poses.blend_angles(standing,aim,Poses.span(-1.615,-.811,t))
	angles = Poses.blend_angles(angles,deep,Poses.span(-.91,-.24,t))
	angles.z += -.027*bend
	fov = lerpf(_home_fov,lerpf(64.,float(station.fov),_rest),_kneel)
	if not opening:
		eye = _initial_eye.lerp(eye,align)
		angles = Poses.blend_angles(_initial_angles,angles,align)
		fov = lerpf(_initial_fov,fov,align)
	else:
		fov = lerpf(_initial_fov,fov,align)

func _hinge_view(t:float)->void:
	_kneel=Poses.span(-.942,-.080,t)
	_reach=Poses.span(-.647,.00,t)
	_rest=Poses.span(_end-.111,_end+.586,t)
	_lift=_reach-Poses.span(_end-.115,_end+.567,t)
	_retreat=Poses.span(.033,1.29,t)
	weight=_kneel
	var align:=Poses.span(0.,maxf(_gesture_start,.33),elapsed)
	var seed:=_home_eye if opening else Vector3(station.eye)
	var brief:=_p(Vector3(1.096,1.221,.912))
	var home:=seed.lerp(brief,_kneel).lerp(station.eye,_rest)
	if opening:
		eye=_initial_eye.lerp(home,align)
	else:
		eye=_initial_eye.lerp(home,align).lerp(_home_eye,1.-_kneel)
	var aim:Vector3=Vector3(pose.right).lerp(station.focus,.38+.62*_rest)
	var observed:=Poses.direction(eye,aim)
	var still:=_home_angles if opening else Poses.seated_view(station)
	angles=Poses.blend_angles(_initial_angles,Poses.blend_angles(still,observed,_kneel),align)
	if not opening:
		angles=Poses.blend_angles(angles,_home_angles,(1.-_kneel)*align)
	angles.z-=.016*sin(_kneel*PI)
	fov=lerpf(_initial_fov,lerpf(_home_fov,float(station.fov),_kneel),align)

func collar(previous:Vector3) -> Vector3:
	var h := _v(Vector3(.129,-.168,-.016) if not _hinged else Vector3(.015,-.189,-.039))
	return previous.lerp(eye+h,_kneel)

func waist(previous:Vector3) -> Vector3:
	var hips := _p(Vector3(1.717+.184*_retreat,.313,.563) if not _hinged else Vector3(1.374,.711,.742))
	return previous.lerp(hips,_kneel)

func side(previous:Vector3) -> Vector3:
	return previous.slerp(_fixture.basis*Basis(Vector3.UP,1.495 if not _hinged else 1.382).x,_kneel).normalized()

func shoulder_offset(n:float) -> Vector3:
	return _v(Vector3(.013,.032,.042*n))*_kneel

func drives_fingers(_n:float) -> bool:
	return _kneel>.00001

func fold_leg(n:float,knee:Vector3,ankle:Vector3,heel:Vector3,toe:Vector3) -> Array:
	if _hinged:
		var bent:=_p(Vector3(1.235,.452,.735-n*.135))
		return [knee.lerp(bent,_kneel*.78),ankle,heel,toe]
	var y := Vector3.UP*(.108*sin(_kneel*PI))
	var kneeling := _p(Vector3(1.647+.041*_retreat,.107,.563-n*.141))
	var behind := _p(Vector3(2.022,.094,.563-n*.138))
	return [knee.lerp(kneeling,_kneel)+y,ankle.lerp(behind,_kneel),heel.lerp(behind+_v(Vector3(.045,.037,.0)),_kneel),toe.lerp(behind+_v(Vector3(.169,-.052,-n*.028)),_kneel)]

func arm(hand:Hand,n:float,shoulder:Vector3,wrist:Vector3,elbow:Vector3,basis:Basis) -> Array:
	if _kneel<=.00001:
		return [wrist,elbow,basis]
	if _hinged:
		return _hinge_arm(hand,n,shoulder,wrist,elbow,basis)
	var t := body_time
	var hold:Vector3 = pose.right if n>0. else pose.left
	var switching := smoothstep(.675,.98,t) if n>0. else smoothstep(.827,1.304,t)
	var opening_lip := smoothstep(1.32,1.59,t)
	var laid:float = pose.flat
	var down := lerpf(.043,.452,switching)+.614*laid
	# Rotate onto the finger pads while lowering the steel cover. Leaving
	# the hands edge-on would put the little fingers underneath its rim.
	var wrist_roll := -n*PI*.5*(1.-smoothstep(.0,.82,laid))
	var rotate := _fixture.basis*Basis(Vector3.BACK,down)*Basis(Vector3.UP,PI*.5)*Basis(Vector3.BACK,wrist_roll)
	if n>0.:
		var roll_front := smoothstep(.87,1.235,t)-smoothstep(1.34,1.563,t)
		rotate = Basis(Vector3.UP,roll_front*.381)*rotate
	var grip := lerpf(.325,.0,_lift)
	hand.pose(grip)
	var local := hand.middle_pad()
	var palm := hold-rotate*local
	var flex := sin(PI*opening_lip)
	var body:Basis = _fixture.basis*pose.body_transform.basis
	# The left hand stays on the side wall. The other rolls around the
	# fascia, then both transfer to the cover at the latch.
	var bevel := body.z*(-n*.0061)
	if n<0.:
		bevel += body.z*(.0058*(smoothstep(.837,.924,t)-smoothstep(.927,.992,t))-.0029*smoothstep(.957,1.31,t))
	if n>0.:
		var transfer := smoothstep(.708,.921,t)
		var touch := .012+.007*smoothstep(1.05,1.224,t)
		bevel = bevel.lerp(body.x*touch,transfer)
		bevel += _v(Vector3(.018,.006,-.007))*sin(transfer*PI)
	palm += bevel*(1.-opening_lip)
	palm += _v(Vector3(.012,.012,.0))*flex
	palm += _v(Vector3(.0034,.002,0.))*opening_lip
	var contact_elbow := shoulder.lerp(palm,.54)+_v(Vector3(.031,-.084,-.041*n))
	var authored_elbow := _fixture.affine_inverse()*contact_elbow
	authored_elbow.z = clampf(authored_elbow.z,.287,.711)
	authored_elbow.y = maxf(.115,authored_elbow.y)
	contact_elbow = _p(authored_elbow)
	var idle := _p(Vector3(1.699,.202,.574-.169*n))
	var tucked := _p(Vector3(1.894,.307,.574-.178*n))
	var relaxed := _fixture.basis*Basis.from_euler(Vector3(-.474,1.55,-n*.43))
	var bent := basis.slerp(relaxed,_kneel)
	var arc := sin(_lift*PI)
	var approach_z := -.013*n
	if n<0.:
		approach_z -= .023*(1.-_retreat)
	wrist = wrist.lerp(idle,_kneel).lerp(palm,_lift)+_v(Vector3(.0,.114,approach_z))*arc
	elbow = elbow.lerp(tucked,_kneel).lerp(contact_elbow,_lift)+_v(Vector3(.027,.053,.0))*arc
	basis = bent.slerp(rotate,_lift)
	return [wrist,elbow,basis]

func _hinge_arm(hand:Hand,n:float,shoulder:Vector3,wrist:Vector3,elbow:Vector3,basis:Basis)->Array:
	var influence:=_lift
	# One hand controls the small handle. The other supports the outside of
	# the lower rim before the main hand takes over; it never crosses glass.
	if n<0.:
		influence*=.88*(1.-Poses.span(.290,.975,body_time))
	hand.pose(lerpf(.325,.19,influence),influence*(.86 if n>0. else .26))
	if influence<.00001:
		return [wrist,elbow,basis]
	var norm:Vector3=pose.normal
	var spot:Vector3=pose.right if n>0. else pose.left
	# The rear hinge opens away from the inspection viewpoint. Follow the
	# line from the shoulder to the outer handle so the wrist has no flip
	# when the edge passes on to the hand's inboard side.
	var alignment:=(spot-shoulder+_v(Vector3(.015,.029,-.021))).normalized()
	var rotate:=Basis.looking_at(alignment,Vector3.UP)*Basis(Vector3.BACK,-n*.87)
	var grip:=hand.middle_pad()
	var palm:=spot-rotate*grip+_v(Vector3(.005,0.,.002)) if n>0. else spot-rotate*grip+norm*.008
	var tucked:=shoulder.lerp(palm,.54)+_v(Vector3(.012,-.129,.032*n))
	var arc:=sin(PI*influence)
	return [wrist.lerp(palm,influence)+_v(Vector3(.153,.098,.032*n))*arc,
		elbow.lerp(tucked,influence)+_v(Vector3(.048,-.025,.027*n))*arc,
		basis.slerp(rotate,influence).orthonormalized()]
