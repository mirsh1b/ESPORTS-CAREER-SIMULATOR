## Body and lens tracks shared by the wall curtains and case power switch.
## The station owns its state. This rig moves to that station, not the reverse.
extends RefCounted

const Fixture = preload("res://apartment_preview/player/fixture_frame.gd")
const PcHands = preload("res://apartment_preview/player/pc_hands.gd")
const Poses = preload("res://apartment_preview/player/poses.gd")
const Hand = preload("res://apartment_preview/player/hand.gd")
const SWITCH := "power_desk"
const DRAPES := "curtain_room"
const ROLLER := "curtain_kitchen"

var id:String
var station:Dictionary
var elapsed := 0.
var trigger := 0.
var duration := 0.
var fired := false
var contact_start := 0.
var _contact := 0.
var weight := 0.
var eye := Vector3.ZERO
var angles := Vector3.ZERO
var fov := 66.
var _initial_eye:Vector3
var _initial_angles:Vector3
var _initial_fov:float
var _home_eye:Vector3
var _home_angles:Vector3
var _home_fov:float
var _gesture_start := 0.
var _time := 0.
var _lift := 0.
var _pinch := 0.
var _pull := 0.
var _far_release := 0.
var _fixture:=Transform3D.IDENTITY
var _tabletop:=false

func _p(local:Vector3)->Vector3:
	return _fixture*local

func _v(local:Vector3)->Vector3:
	return _fixture.basis*local

func configure(entry:Dictionary, position:Vector3, rotation:Vector3, lens:float,
		end_eye:Vector3, end_angles:Vector3, end_lens:float) -> void:
	station = entry
	id = str(entry.id)
	_fixture=Fixture.read(entry)
	_tabletop=entry.get("power_profile","")=="tabletop"
	# A directly mounted roll shade supplies its own real grip; translation
	# follows the installed frame rather than the old flat's window recess.
	if _fixture==Transform3D.IDENTITY and id==ROLLER and entry.has("approach"):
		_fixture.origin=Vector3(entry.approach)-Vector3(5.54,0.,.84)
	if _fixture==Transform3D.IDENTITY and id==DRAPES and entry.has("approach"):
		_fixture.origin=Vector3(entry.approach)-Vector3(1.96,0.,.83)
	_initial_eye = position
	_initial_angles = rotation
	_initial_fov = lens
	_home_eye = end_eye
	_home_angles = end_angles
	_home_fov = end_lens
	# If the player was facing away, first turn into the workspace. The
	# hands start to lift only when the shoulders are roughly lined up.
	var heading := Vector2(end_angles.x-rotation.x,wrapf(end_angles.y-rotation.y,-PI,PI)).length()
	_gesture_start = .122+heading*.53 if heading>.32 else 0.
	match id:
		SWITCH:
			trigger = _gesture_start+(.883 if _tabletop else 1.068)
			duration = trigger+(.842 if _tabletop else 1.152)
		DRAPES:
			trigger = _gesture_start+.31
			duration = trigger+1.881
		ROLLER:
			trigger = _gesture_start+.441
			duration = trigger+2.665
	sample(0.)

func sample(clock:float) -> void:
	elapsed = clock
	_time = elapsed - trigger
	# A physical action starts on the first actual physics tick at or
	# after the cue, not at the fractional nominal cue time.
	_contact = elapsed-contact_start if fired else minf(_time,0.)
	if elapsed < _gesture_start:
		var enter := Poses.calm(elapsed/_gesture_start)
		eye = _initial_eye.lerp(_home_eye,enter)
		angles = Poses.blend_angles(_initial_angles,_home_angles,enter)
		fov = lerpf(_initial_fov,_home_fov,enter)
		weight = 0.
		_lift = 0.
		return
	var t := _time
	var origin := _home_eye if _gesture_start > 0. else _initial_eye
	var initial := _home_angles if _gesture_start > 0. else _initial_angles
	var start_fov := _home_fov if _gesture_start > 0. else _initial_fov
	var blend := Poses.span(-.08,.24,t)
	var base := origin.lerp(_home_eye,blend)
	var rotation := Poses.blend_angles(initial,_home_angles,blend)
	var lens := lerpf(start_fov,_home_fov,blend)
	if id == SWITCH and _tabletop:
		weight=Poses.span(-.883,-.052,t)-Poses.span(.177,.819,t)
		var focus:=Poses.span(-.824,-.07,t)-Poses.span(.220,.842,t)
		_lift=Poses.span(-.883,-.01,t)-Poses.span(.160,.835,t)
		eye=base+_v(Vector3(.026,.030,-.122))*weight
		var goal:=Poses.direction(eye,station.target)
		goal+=Vector3(-.086,.034,-.012)
		angles=Poses.blend_angles(rotation,goal,focus)
		fov=lerpf(lens,62.,weight)
	elif id == SWITCH:
		weight = Poses.span(-1.033,-.027,t)-Poses.span(.182,1.139,t)
		var focus := Poses.span(-1.068,-.126,t)-Poses.span(.252,1.152,t)
		_lift = clampf((t+1.068)/1.068,0.,1.)-clampf((t-.18)/.955,0.,1.)
		eye = base.lerp(_p(Vector3(.922,1.008,.775)),weight)
		var look := Poses.direction(eye,station.target)
		look += Vector3(.057,-.048,.096)
		angles = Poses.blend_angles(rotation,look,focus)
		fov = lerpf(lens,64.,weight)
	elif id == DRAPES:
		weight = Poses.span(-.31,.27,t)-Poses.span(1.31,1.881,t)
		_lift = Poses.span(-.31,.16,t)-Poses.span(1.39,1.881,t)
		_pinch = Poses.span(.088,.217,t)-Poses.span(1.30,1.458,t)
		_pull = smoothstep(.22,1.30,_contact)
		var left:Vector3 = station.edges[0].lerp(station.to_edges[0],_pull)
		var right:Vector3 = station.edges[1].lerp(station.to_edges[1],_pull)
		_far_release = smoothstep(-.117,.027,(left-right).dot(_fixture.basis.x))
		eye = base.lerp(_p(Vector3(1.96,1.565,.86)),weight)
		eye += _v(Vector3(.008,-.011,.020))*sin(_pull*PI)
		angles = Poses.blend_angles(rotation,Fixture.world_angles(Vector3(-.223,.051-.104*_pull,-.012+.019*_pull),_fixture),weight)
		fov = lerpf(lens,72.3,weight)
	else:
		weight = Poses.span(-.441,.104,t)-Poses.span(2.07,2.665,t)
		_lift = Poses.span(-.441,.045,t)-Poses.span(2.143,2.656,t)
		_pinch = Poses.span(-.032,.13,t)-Poses.span(.94,1.057,t)
		_pinch += Poses.span(1.135,1.24,t)-Poses.span(2.05,2.18,t)
		_pull = smoothstep(.13,.94,_contact)-Poses.span(.968,1.223,_contact)+smoothstep(1.24,2.05,_contact)
		eye = base.lerp(_p(Vector3(5.596,1.565,.793)),weight)
		eye += _v(Vector3(.012,-.037,.018))*_pull*weight
		angles = Poses.blend_angles(rotation,Fixture.world_angles(Vector3(-.133-.125*_pull,-.404,.031),_fixture),weight)
		fov = lerpf(lens,68.,weight)

func collar(previous:Vector3) -> Vector3:
	var point := Vector3(1.96,1.364,.805)
	if id == ROLLER:
		point = Vector3(5.624,1.379-.040*_pull,.826)
	elif id == SWITCH:
		point = Vector3(1.013,1.024,.945) if _tabletop else Vector3(1.041,.835,.869)
	return previous.lerp(_p(point),weight)

func side(previous:Vector3) -> Vector3:
	var turn := 0.
	if id == ROLLER:
		turn = -.368
	elif id == SWITCH:
		turn = 1.22 if _tabletop else .993
	return previous.slerp(_fixture.basis*Basis(Vector3.UP,turn).x,weight).normalized()

func shoulder_offset(n:float) -> Vector3:
	if id == DRAPES:
		return _v(Vector3(n*.044,0.,-.044))*weight
	if id == ROLLER and n>0.:
		return _v(Vector3(.026,.015,-.034))*weight
	return Vector3.ZERO

## Only one finger solver owns a hand per physics tick. When the arm is
## grasping fabric, don't also solve the relaxed pose immediately before it.
func drives_fingers(n:float) -> bool:
	if id==SWITCH:
		return n>0.
	return _lift>.00001 and (id!=ROLLER or n>0.)

func arm(hand:Hand,n:float,shoulder:Vector3,wrist:Vector3,elbow:Vector3,basis:Basis) -> Array:
	if id==SWITCH:
		if n<0.:
			return [wrist,elbow if _tabletop else elbow.lerp(_p(Vector3(.950,.810,1.27)),weight),basis]
		return _press_tabletop(hand,wrist,elbow,basis) if _tabletop else _case(hand,wrist,elbow,basis)
	if id == ROLLER and n<0.:
		return [wrist,elbow,basis]
	if _lift<=.00001:
		return [wrist,elbow,basis]
	# Bring the pads together on the edge of the cloth / ball chain.
	# Follow the actual easing of the prop, including the second regrip.
	var point := _drape(n) if id==DRAPES else _chain()
	var reaching := (point-shoulder).normalized()
	var rotate := Basis.looking_at(reaching,Vector3.UP) * Basis(Vector3.BACK,-1.23*n)
	# Midpoint of the closest skinned vertices of thumb and index when
	# pinched. The 7.2 mm gap holds either a folded seam or a 6.6 mm bead.
	var pinch_center := Vector3(-n*.032956,-.035403,-.116327)
	var palm := point-rotate*pinch_center
	var forearm := _arm_bend(shoulder,palm,n)
	var arc := sin(PI*_lift)
	var swing := _v(Vector3(n*.043,.016,-.153))*arc
	wrist = wrist.lerp(palm,_lift)+swing
	elbow = elbow.lerp(forearm,_lift)+_v(Vector3(n*.051,.010,.043))*arc
	basis = basis.slerp(rotate,_lift)
	hand.pose(lerpf(.325,.052,_lift),_pinch*(1.-_far_release if n>0. else 1.))
	return [wrist,elbow,basis]

func _drape(n:float) -> Vector3:
	var i := 1 if n>0. else 0
	var a:Vector3 = station.edges[i]
	var b:Vector3 = station.to_edges[i]
	var edge := a.lerp(b,_pull)
	# The leading hem of the left panel is 45 mm in front of the right.
	# Let go of the far edge a moment before the two folds overlap, then
	# clear the outer fold with the right thumb instead of passing through.
	if n>0.:
		edge += _v(Vector3(.085,-.026,.117))*_far_release
	return edge

func _chain() -> Vector3:
	var x := 6.011 if station.get("closed",false) else 5.977
	var back := sin(PI*Poses.span(.968,1.223,_contact))
	# Follow the actual moving bead chain when the owner exposes it. The
	# small outward arc is only for the open-hand regrip between pulls.
	if station._owner.has_method("curtain_grip"):
		var t:=_contact
		if t>=.968 and t<1.223:
			# The mechanism remains stopped; preserve the authored upstroke
			# as the player slides to the next link.
			return _p(Vector3(x,1.585-.272*_pull,.318+.018*sin(PI*_pull)+back*.073))
		var tracked:Vector3=station._owner.curtain_grip(t,not station.get("closed",false))
		return tracked
	return _p(Vector3(x,1.585-.272*_pull,.318+.018*sin(PI*_pull)+back*.073))

func _case(hand:Hand,wrist:Vector3,elbow:Vector3,basis:Basis) -> Array:
	var retract := Poses.span(0.,.319,_lift)
	var lower := Poses.span(.232,.68,_lift)
	var push := Poses.span(.597,1.,_lift)
	var pressure := smoothstep(0.,.06,_contact)-smoothstep(.064,.18,_contact)
	var point := hand.indicate(Poses.span(.385,.925,_lift),pressure)
	var direction := _fixture.basis*Basis.from_euler(Vector3(-.621,PI*.5,.028))
	var goal:Vector3 = station.target + _v(Vector3(.00964-.003*pressure,-.00712,-.00037))-direction*point
	# Clear both the overhang and its underside before pointing at the case.
	wrist.y += PcHands.switch_release(hand,_lift)
	wrist = wrist.lerp(_p(Vector3(1.004,.849,.740)),retract)
	wrist = wrist.lerp(_p(Vector3(.915,.439,.545)),lower)
	wrist = wrist.lerp(goal,push)
	elbow = elbow.lerp(_p(Vector3(1.222,.824,.733)),retract)
	elbow = elbow.lerp(_p(Vector3(1.11,.595,.464)),lower)
	elbow = elbow.lerp(_p(Vector3(.945,.599,.455)),push)
	var relaxed := _fixture.basis*Basis.from_euler(Vector3(-.733,1.257,.13))
	basis = basis.slerp(relaxed,Poses.span(.235,.643,_lift)).slerp(direction,push)
	return [wrist,elbow,basis]

func _press_tabletop(hand:Hand,wrist:Vector3,elbow:Vector3,basis:Basis) -> Array:
	var raised:=Poses.span(.011,.64,_lift)
	var pointing:=Poses.span(.296,.84,_lift)
	var pressing:=Poses.span(.586,.991,_lift)
	var pressure:=smoothstep(0.,.06,_contact)-smoothstep(.087,.180,_contact)
	var fingertip:=hand.indicate(pointing,pressure)
	var aimed:=_fixture.basis*Basis.from_euler(Vector3(-.19,1.40,.053))
	var contact:Vector3=station.target+_v(Vector3(.00065-.003*pressure,-.0017,-.0003))
	var goal:=contact-aimed*fingertip
	wrist.y+=PcHands.switch_release(hand,_lift)
	wrist=wrist.lerp(_p(Vector3(1.011,.970,.733)),raised)
	wrist=wrist.lerp(goal,pressing)
	elbow=elbow.lerp(_p(Vector3(1.145,.914,.709)),raised)
	elbow=elbow.lerp(goal+_v(Vector3(.173,-.101,.104)),pressing)
	basis=basis.slerp(aimed,Poses.span(.20,.99,_lift))
	return [wrist,elbow,basis]

static func _arm_bend(shoulder:Vector3,wrist:Vector3,n:float) -> Vector3:
	var gap := wrist-shoulder
	var d := maxf(.001,gap.length())
	var axis := gap/d
	var pole := Vector3(n*.58,-1.,.34)
	var lift := (pole-axis*pole.dot(axis)).normalized()
	var upper := .317
	var lower := .274
	var reach := minf(d,upper+lower-.002)
	var projection := (reach*reach+upper*upper-lower*lower)/(2.*reach)
	return shoulder + axis*(d*projection/reach) + lift*sqrt(maxf(.0001,upper*upper-projection*projection))
