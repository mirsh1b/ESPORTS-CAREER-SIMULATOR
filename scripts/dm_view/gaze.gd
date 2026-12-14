extends RefCounted

# Local head pose only. No target, future sample or wall-clock time is kept.
const Layout = preload("res://scripts/dm_view/layout.gd")
const Runner = preload("res://scripts/dm_view/runner.gd")
const ANGLE := 0.46
const SETTLE := 0.09
var _life := -1
var _age := 0.0
var _heading := 0.0
var _still := 0.0
var _side := 0.0
var _offset := 0.0

func _opening(person: Runner, plan: Layout) -> float:
	# Sample the room once per stop, not the positions of other actors.
	var origin := Layout.ground(person.position)
	var left := plan.fraction(origin,origin+Vector2.from_angle(-_heading-ANGLE)*4.0)
	var right := plan.fraction(origin,origin+Vector2.from_angle(-_heading+ANGLE)*4.0)
	if maxf(left,right)<0.30: return 0.0
	if absf(left-right)<0.08: return person.near_side*ANGLE
	return ANGLE if left>right else -ANGLE

func pose(person: Runner, recorded_yaw: float, plan: Layout) -> void:
	# Mesh poses can be throttled; use the elapsed presentation age since
	# the previous mesh pose, not the duration of a single display frame.
	var dt := person.spawn_age-_age
	var heading := person.rotation.y
	var prior_heading := _heading
	_age = person.spawn_age
	_heading = heading
	if _life!=person.life or dt<0.0 or dt>0.255 or person.fired>0.0 or person.burst!=null:
		_life = person.life
		_still = 0.0
		_offset = 0.0
		return
	var head := Transform3D.IDENTITY
	var have_head := false
	var want := 0.0
	if person.guiding or person.readiness>0.0 or person.warm>0.0:
		_still = 0.0
	elif person.listening or person.engagement>0.0:
		# The shared rig faces slightly sideways. Let the eyes follow
		# this actor's own recorded turn, including a remembered sound.
		_still = 0.0
		head = person.helmet.transform
		have_head = true
		var rest := atan2(-head.basis.x.z,head.basis.x.x)
		want = clampf(angle_difference(_heading,-recorded_yaw),-ANGLE,ANGLE)-rest
	elif person.velocity.length_squared()<0.015 and absf(angle_difference(prior_heading,heading))<=0.75*dt:
		# One short check after settling; no repeating idle oscillator.
		var previous := _still
		_still += dt
		if previous<SETTLE and _still>=SETTLE: _side = _opening(person,plan)
		if _still>=SETTLE and _side!=0.0:
			var weight := smoothstep(SETTLE,0.24,_still)-smoothstep(0.34,0.58,_still)
			head = person.helmet.transform
			have_head = true
			var rest := atan2(-head.basis.x.z,head.basis.x.x)
			want = (_side-rest)*weight
	else:
		_still = 0.0
	if _offset==0.0 and want==0.0: return
	var eased := lerpf(_offset,want,1.0-exp(-17.0*dt))
	_offset = move_toward(_offset,eased,5.3*dt)
	# Runner freshly rebuilt the rig. Rotate its basis about the existing
	# neck only; the anchor, root, feet and all event transforms stay put.
	if absf(_offset)>0.0001:
		if not have_head: head = person.helmet.transform
		head.basis = Basis(Vector3.UP,_offset)*head.basis
		person.helmet.transform = head
