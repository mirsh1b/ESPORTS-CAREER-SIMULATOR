extends "res://scripts/aim_arena/athlete.gd"

# DM only. +X is forward. Space owns the unmodified route, heading, gait
# clock and movement events. All corrections below are local mesh poses.
# Two steps per cycle, at the same spacing as the recorded footsteps.
const CYCLE_METRES := 1.652
const SOLE_REACH := 0.438
var gait := 0.0
var gait_vector := Vector2.ZERO
var gait_plants: Array[Vector3] = [Vector3.INF,Vector3.INF]
var _shade_step := PackedInt32Array([-1,-1])
var _contact_yaw := PackedFloat32Array([0.0,0.0])
var _last_phase := PackedFloat32Array([-1.0,-1.0])
var _release := PackedFloat32Array([0.0,0.0])
var _lift_from: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _flat: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _sole_yaw := PackedFloat32Array([0.0,0.0])
var _lift := PackedFloat32Array([0.0,0.0])
var _rock := PackedFloat32Array([0.0,0.0])
var _prior := Vector3.ZERO
var _prior_yaw := 0.0
var _prior_age := 0.0
var _phase := 0.0
var _pivot := 0.0
var _moving := 0.0
var _running := 0.0
var _bank := 0.0
var _drive := Vector3.RIGHT
var _bearing := 0.0
var _bearing_valid := false
var _travel := 0.0
var _parked := false
var _settling := 0.0
var _balance := 0.5
var _brake := 0.0
var _shift := Vector3.ZERO
var _tilt := Basis.IDENTITY
var _arrival := 0.0
var _lead := 1.0
var _land := 0.0
var _tumble := 0.0
var _caught := false
var _drift := Vector3.ZERO
var _held_shift := Vector3.ZERO
var _held_tilt := Basis.IDENTITY

# Runner supplies the smoothed visual cue, including any clearance limit.
# Side is local +Z, depth is independent: a change of side never implies
# a crouch. No new movement events, camera offsets or playback clock.
var _brace := Vector2.ZERO
var _brace_side := 0.0
var _brace_dt := 0.0
var _shoe_bias: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _pickup := -1
var _pickup_from := Vector3.ZERO
var _pickup_to := Vector3.ZERO
var _pickup_phase := 0.0
var _pickup_height := 0.0

func contact_pose(sign_step: float, squat: float) -> void:
	_brace = Vector2(clampf(sign_step,-1.0,1.0),clampf(squat,0.0,1.0))
	# A small cue only shifts weight. Hysteresis prevents shuffling on a
	# long hold and permits an immediate reversal across the neutral zone.
	if absf(_brace.x)>=0.245:
		_brace_side = signf(_brace.x)
	elif _brace_side*_brace.x<=0.105:
		_brace_side = 0.0

func _release_brace() -> void:
	_shoe_bias.fill(Vector3.ZERO)
	_pickup = -1
	_pickup_phase = 0.0

func reset_stride(identity: int, generation: int) -> void:
	# A generation change cuts to a new route. Do not slide either planted
	# foot from the old street or play a second arrival on a quality change.
	contact_pose(0.0,0.0)
	_release_brace()
	gait = 0.0
	gait_plants.fill(Vector3.INF)
	_last_phase.fill(-1.0)
	_release.fill(0.0)
	_prior = position
	_prior_yaw = rotation.y
	_prior_age = 0.0
	_phase = 0.0
	_pivot = 0.0
	_running = 0.0
	_moving = 0.0
	_bank = 0.0
	_drive = Vector3.RIGHT
	_bearing_valid = false
	_travel = 0.0
	_parked = false
	_brake = 0.0
	_shift = Vector3.ZERO
	_tilt = Basis.IDENTITY
	_caught = false
	_drift = Vector3.ZERO
	_tumble = 0.0
	_land = 0.0
	_lead = -1.0 if ((identity ^ generation) & 1) != 0 else 1.0
	_arrival = 0.148 + 0.024 * posmod(identity+generation*3,5)

func catch_stride(serial: int, momentum: Vector3) -> float:
	# A down event captures the last real stance, including a raised foot.
	# There is no second event for these variations and no random draw.
	_caught = true
	_drift = transform.basis.transposed()*momentum.limit_length(4.65)*0.024
	_held_shift = _shift
	_held_tilt = _tilt
	# The route has already advanced once since the previous render.
	var previous := Transform3D(Basis(Vector3.UP,_prior_yaw),_prior)
	if _prior.distance_squared_to(position)>0.26: previous = transform
	for i in 2:
		_lift_from[i] = previous * feet[i].transform
	_land = _lead * (0.5 + 0.125*posmod(serial,5))
	_tumble = (float(posmod(serial*3+roundi(_arrival*1000),7))-3.0)/3.0
	return 1.0 + _tumble*0.076

func sample_stride(age: float, agility: float, control: float, attention: float, sink: float, is_down: bool) -> void:
	# age includes skipped far-LOD frames. Express smoothing in presentation
	# seconds, not render calls, and never write back into the playback clock.
	var dt := maxf(0.0,age-_prior_age)
	var delta := position-_prior
	var metres := delta.length()
	var turn := angle_difference(_prior_yaw,rotation.y)
	_prior = position
	_prior_yaw = rotation.y
	_prior_age = age
	_balance = clampf(agility,0.0,1.0)
	if is_down:
		var settle := smoothstep(0.0,0.58,sink)
		var dip := sin(PI*smoothstep(0.0,0.63,sink))
		_shift = _held_shift*(1.0-settle) + (Vector3(-0.027,-0.025+0.013*_tumble,0.034*_land)+_drift)*dip
		_tilt = _held_tilt.slerp(Basis.IDENTITY,settle)*Basis(Vector3.RIGHT,0.133*_land*dip)
		if not _caught:
			# Catch-up can first see a player already down; no extra reaction.
			_shift = Vector3.ZERO
			_tilt = Basis.IDENTITY
		return
	_brace_dt = dt
	if metres>0.79 or dt>0.255 or (dt<=0.0 and metres>0.001):
		_release_brace()
		# A missed support phase cannot be reconstructed by stretching a leg.
		gait_plants.fill(Vector3.INF)
		_last_phase.fill(-1.0)
		_bank = 0.0
		_pivot = 0.0
		_bearing_valid = false
	var seconds := maxf(0.001,dt)
	var speed := minf(4.65,metres/seconds)
	var spin := clampf(turn/seconds,-7.5,7.5)
	var rise := 1.0-exp(-lerpf(12.0,23.0,_balance)*dt)
	var fast := smoothstep(1.70,3.83,speed)
	_brake = maxf(_brake*exp(-13.0*dt),maxf(0.0,_running-fast)*0.82)
	_running = lerpf(_running,fast,rise)
	_moving = lerpf(_moving,smoothstep(0.06,1.20,speed+0.27*absf(spin)),rise)
	_bank = lerpf(_bank,spin/7.5,1.0-exp(-lerpf(8.5,19.5,control)*dt))
	_travel = lerpf(_travel,smoothstep(0.055,1.17,speed),rise)
	_parked = metres<0.0001 and absf(turn)<0.0001
	_settling = 1.0-rise
	if metres>=0.0001:
		var requested := atan2(-delta.z,delta.x)
		_bearing = lerp_angle(_bearing,requested,rise) if _bearing_valid else requested
		_bearing_valid = true
	if _bearing_valid:
		var relative := _bearing-rotation.y
		_drive = Vector3(cos(relative),0.0,-sin(relative))
	# Short pivot steps only when turning in place. Blend back to the
	# recorded phase gradually, and never reverse the gait on a slow start.
	if speed<0.24:
		_pivot = wrapf(_pivot+absf(turn)/2.54,-0.5,0.5)
	else:
		_pivot = move_toward(_pivot,0.0,metres*0.18)
	_phase = fposmod(gait+_pivot,1.0)
	var contact := sin(TAU*(_phase+0.068))
	var rebound := 0.5-0.5*cos(2.0*TAU*(_phase-0.153))
	var novice := 1.0-_balance
	var inset := 1.0-smoothstep(0.0,_arrival,age)
	_shift.y = _moving*(-0.019-_running*0.014 + rebound*(0.024+0.023*_running+0.012*novice))
	# At speed release the deep duel crouch instead of bowing both knees.
	_shift.y += 0.016*_moving+0.032*_running
	_shift.y -= 0.031*_brake+0.057*inset
	_shift.x = _drive.x*0.021*_running + 0.018*_brake - 0.012*inset
	_shift.z = -near_side*contact*_moving*(0.013+0.011*novice) - 0.027*_bank + 0.018*_lead*inset
	# Balanced movers settle quickly. Less practiced movers transfer more
	# weight at a stop and carry the shoulders a little farther into a bend.
	var looseness := 1.0-0.6*clampf(attention,0.0,1.0)
	var roll := -_bank*(0.057+0.046*novice) - 0.045*_drive.z*_running + 0.044*_lead*inset
	var pitch := -0.106*_running*_drive.x + 0.067*_brake - 0.069*inset
	var twist := (_bank*(0.086+0.048*novice)+near_side*contact*_moving*0.043)*looseness
	if not _brace.is_zero_approx():
		# Sit back into the hips. Both knees bend against the actual soles;
		# the upper body, hands and existing visual markers move together.
		var side := _brace.x*(1.0-0.31*_running)
		var lower := _brace.y*(1.0-0.24*_running)
		_shift.x -= 0.029*lower
		_shift.y = maxf(-0.15,_shift.y-0.14*lower)
		_shift.z = clampf(_shift.z+0.125*side,-0.133,0.133)
		_shift = _shift.limit_length(0.184)
		pitch -= 0.043*lower
		roll += 0.045*side
	_tilt = Basis(Vector3.UP,twist)*Basis(Vector3.BACK,pitch)*Basis(Vector3.RIGHT,roll)

func pose(number: int, seconds: float, approach: float, pulse: float, stagger: float, sink: float, relax: float, zone: String, mode: String) -> void:
	super.pose(number,seconds,approach,pulse,stagger,sink,relax,zone,mode)
	if sink>=0.64: return
	# Move the upper-body rig as one assembly around the hips; both hands
	# stay attached. The legs solve separately against the planted soles.
	var hip := body.position
	var carry := Transform3D(_tilt,hip+_shift-_tilt*hip)
	body.transform = carry*body.transform
	helmet.transform = carry*helmet.transform
	marker.transform = carry*marker.transform
	tip = carry*tip
	if zone!="LEGS": target = carry*target
	for i in 2:
		arms[i].transform = carry*arms[i].transform
		sleeves[i].transform = carry*sleeves[i].transform
		gloves[i].transform = carry*gloves[i].transform

func _sole(i: int, side: float, hip: Vector3) -> void:
	# Support and recovery share a world-space anchor. A turn shortens
	# support rather than re-snapping an ankle on the ground.
	if _parked and _last_phase[i]>=0.0:
		# Lower a foot caught mid-swing without moving either footprint.
		_lift[i] *= _settling
		_rock[i] *= _settling
		return
	var p := fposmod(_phase + (0.5 if i==0 else 0.0),1.0)
	var lateral := absf(_drive.z)
	var support := 0.458 - 0.041*_running - 0.241*lateral
	var spread := 0.146+0.043*lateral
	# Shorter cross-steps at right angles to the route. Reserve one boot
	# width for each foot even while switching direction on a tight corner.
	var outside := 0.221+0.051*lateral
	var offset := -1.0 if i==0 else 1.0
	var home_mark := Vector3(0.033+0.223*offset,0.0,side*0.153)
	var line := home_mark.lerp(Vector3(0.022+offset*0.077*lateral,0.0,side*spread),_travel)
	var travel := _drive*(CYCLE_METRES*_travel)
	travel.z *= 1.0-0.412*lateral
	var toes := rotation.y-side*(0.095+0.08*(1.0-_moving)) - _drive.z*0.158*_moving
	var from_floor := transform.basis.transposed()
	if not gait_plants[i].is_finite() or p+0.0001<_last_phase[i]:
		var stance := line+travel*(support*0.5-minf(support,p))
		stance.z = side*clampf(side*stance.z,0.118,outside)
		gait_plants[i] = transform*home_mark.lerp(stance,_moving)
		_contact_yaw[i] = toes
		_release[i] = support
	_last_phase[i] = p
	var lock := from_floor*(gait_plants[i]-position)
	var reach := Vector2(lock.x-hip.x,lock.z-side*0.094)
	var trailing := reach.dot(Vector2(_drive.x,_drive.z))<0.0
	var limit_sq := 0.112 if trailing else SOLE_REACH*SOLE_REACH
	var leave_lane := lock.z*side<0.109 or lock.z*side>outside+0.007
	if p<_release[i] and (reach.length_squared()>limit_sq or leave_lane or absf(angle_difference(_contact_yaw[i],toes))>0.69):
		_release[i] = p
	var swing := clampf((p-_release[i])/(1.0-_release[i]),0.0,1.0)
	var arc := sin(PI*swing)
	var u := smoothstep(0.0,1.0,swing)
	var follow := line + travel*(support*0.5+1.0-p)
	var mark := lock.lerp(home_mark.lerp(follow,_moving),u)
	mark.y = 0.0
	# Allow a released foot to correct its path. Prevent a side-step from
	# crossing through the other shin on a tight switchback.
	if swing>0.0 or leave_lane:
		var along := Vector2(mark.x-hip.x,mark.z-side*0.094)
		var limit := along.limit_length(SOLE_REACH+0.063*arc)
		mark.x = hip.x+limit.x
		mark.z = side*clampf(0.094+side*limit.y,0.112,outside)
	_flat[i] = mark
	_sole_yaw[i] = angle_difference(rotation.y,lerp_angle(_contact_yaw[i],toes,u))
	_lift[i] = arc*arc*(0.084+0.069*_running+0.012*(1.0-_balance))*_moving*(1.0-lateral*0.49)
	_rock[i] = -sin(TAU*swing)*arc*(0.178+0.103*_running)*_moving*_drive.x

# Additional footprint offsets live in stage space, independently of the
# gait anchors. A planted sole does not follow a hip lean or a turn. In a
# running stride reuse the airborne phase instead of adding a second hop.
func _brace_foot(i: int, side: float) -> Vector3:
	var leading := _brace_side==side
	var bias := _shoe_bias[i]
	if not leading and _pickup!=i and bias.is_zero_approx(): return Vector3.ZERO
	var lift := 0.0
	if _pickup<0 and _brace_dt>0.0:
		# Leave more space on an already long stride, never pull a boot
		# through its partner, never stack a full shuffle on a wide turn.
		var room := clampf(0.284-side*_flat[i].z,0.0,lerpf(0.079,0.106,_balance))
		room *= 1.0-smoothstep(0.24,0.414,absf(_flat[i].x))
		var goal := transform.basis.z*(side*room) if leading else Vector3.ZERO
		var opening := leading and bias.is_zero_approx() and room>0.012
		var returning := not leading and not bias.is_zero_approx()
		if _lift[i]>0.014:
			_shoe_bias[i] = bias.move_toward(goal,1.42*_brace_dt)
		elif _moving<0.44 and _lift[1-i]<0.027 and (opening or returning):
			# One boot at a time while stationary. Capture both endpoints
			# once: a held cue is a stance, not an endless marching loop.
			_pickup = i
			_pickup_from = bias
			_pickup_to = goal
			_pickup_height = minf(0.046,0.56*bias.distance_to(goal))
			_pickup_phase = 0.0
	if _pickup==i:
		_pickup_phase = minf(1.0,_pickup_phase+_brace_dt*lerpf(7.8,10.4,_balance))
		var t := smoothstep(0.0,1.0,_pickup_phase)
		_shoe_bias[i] = _pickup_from.lerp(_pickup_to,t)
		lift = maxf(0.0,_pickup_height*sin(PI*t)-_lift[i])
		if _pickup_phase>=1.0: _pickup = -1
	var offset := transform.basis.transposed()*_shoe_bias[i]
	offset.z = side*clampf(side*(_flat[i].z+offset.z),0.109,0.284)-_flat[i].z
	offset.y = lift
	return offset

# Land with both ankles trailing the direction of the torso. In the
# side-on duel rig the forward collapse left a boot ahead of the chest.
# That would hide the whole shin in a rear camera. One bent leg gives a
# distinct silhouette without opening the knees into a side split.
func _resting_boot(i: int, side: float, style: int) -> Transform3D:
	var bent := side*(_land if _caught else _lead)>0.0
	var x := 0.303 if bent else 0.582
	var z := side*(0.173 if bent else 0.139)
	var pitch := 0.369 if bent else 0.713
	var yaw := -side*(0.356 if bent else 0.214)
	var lift := 0.0
	if style==1:
		# Quarter turn: stagger the heels to the side opposite the shoulders.
		x = 0.433 if i==0 else 0.595
		z = side*0.157-near_side*0.119
		pitch = 0.188 if i==0 else 0.43
		yaw = near_side*0.526-side*0.151
	elif style==2:
		# Knees make contact first. Keep both heels behind the pelvis.
		x = (-0.799 if bent else -0.927) + (-0.034 if i==0 else 0.034)
		z = side*(0.183 if bent else 0.148)
		pitch = -1.087 if bent else -0.798
		yaw = -side*0.173
		lift = 0.146 if bent else 0.0
	var sole := Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,pitch)
	var toe := Vector3(0.195 if pitch<0.0 else -0.084,0.0,0.0)
	var collar := sole*Vector3(-0.013,0.103,0)
	return Transform3D(sole,Vector3(x-collar.x,lift-(sole*toe).y,z-collar.z))

func _falling_boot(i: int, side: float, style: int, sink: float) -> void:
	var rest := _resting_boot(i,side,style)
	if not _caught or sink>=0.878:
		feet[i].transform = rest
		return
	var source := transform.affine_inverse()*_lift_from[i]
	# During a forward fall the leading boot has further to travel. Tuck it
	# before the hips drop, not straight through the knee at ground contact.
	var reach := smoothstep(-0.25,0.36,source.origin.x) if style==2 else 0.0
	var delay := 0.108 if side*_land>0.0 else 0.028
	var travel := smoothstep(delay*(1.0-0.6*reach),0.846-0.208*reach,sink)
	var boot := source.interpolate_with(rest,travel)
	# Keep the boot's toe out of the floor as the ankle rolls over.
	var sole_edge := -0.084 if boot.basis.x.y>0.0 else 0.195
	boot.origin.y = maxf(boot.origin.y,-sole_edge*boot.basis.x.y)
	boot.origin.y += sin(PI*travel)*(0.058 if i==0 else 0.089)
	feet[i].transform = boot

func _sole_shadow(i: int) -> void:
	# Two feet share a mesh, not an opacity. Keep a soft contact patch at
	# full size and fade it once the boot leaves the ground, never a dot.
	var patch := contacts[i]
	var boot := feet[i].transform
	var slope := boot.basis.x.y
	var edge := -0.077 if slope>0.0 else 0.18
	var ground := boot.origin.y+slope*edge
	var alpha := 1.0-smoothstep(0.003,0.143,ground)
	var level := roundi(alpha*24.0)
	if level!=_shade_step[i]:
		_shade_step[i] = level
		patch.visible = level>0
		if patch.visible:
			var shade := patch.material_override as StandardMaterial3D
			if shade==null:
				shade = patch.get_active_material(0).duplicate() as StandardMaterial3D
				patch.material_override = shade
			shade.albedo_color = Color(1.0,1.0,1.0,0.69*level/24.0)
	if level==0: return
	var centre := boot*Vector3(lerpf(0.052,edge,smoothstep(0.0,0.731,absf(slope))),0.0,0.0)
	patch.position = Vector3(centre.x,0.007,centre.z)
	patch.rotation.y = atan2(-boot.basis.x.z,boot.basis.x.x)

func _pose_leg(i: int, _number: int, _seconds: float, hip: Vector3, crouch: float, sink: float, style: int, zone: String) -> void:
	var side := near_side if i==0 else -near_side
	if sink>0.0 or _caught:
		_falling_boot(i,side,style,sink)
	else:
		_sole(i,side,hip+_shift)
		var swivel := Basis(Vector3.UP,_sole_yaw[i])
		var sole := swivel*Basis(Vector3.BACK,_rock[i])
		var pivot := Vector3(0.159 if _rock[i]<0.0 else -0.071,0,0)
		var base := _flat[i]+Vector3.UP*_lift[i]+swivel*pivot-sole*pivot
		feet[i].transform = Transform3D(sole,base+_brace_foot(i,side))
	_sole_shadow(i)
	var socket := Vector3(-side*near_side*0.034,0,side*0.094)
	var thigh := hip+_shift+_tilt*socket
	var ankle := feet[i].transform*Vector3(-0.013,0.103,0)
	# A sagittal bend: the knee follows the shin rather than projecting
	# the side-on rig's pole into the rear camera. Keep the pole perpendicular
	# when the leg turns horizontal, including at the end of the fall.
	var outward := 0.045+0.038*crouch
	var pole := Vector3(thigh.y-ankle.y,ankle.x-thigh.x,side*outward)
	if style==1:
		pole.z += near_side*0.176*smoothstep(0.31,0.86,sink)
	var knee := _joint(thigh,ankle,pole,0.439)
	knee.y = maxf(knee.y,0.101)
	if i==1 and zone=="LEGS": target = knee
	_span(thighs[i],thigh,knee)
	_span(shins[i],knee,ankle)
	_span(gaiters[i],ankle.lerp(knee,0.327),feet[i].transform*Vector3(-0.013,0.149,0))
