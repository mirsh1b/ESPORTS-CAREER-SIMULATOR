extends "res://scripts/aim_arena/athlete.gd"

# DM only. +X is forward. Space owns the unmodified route, heading, gait
# clock and movement events. All corrections below are local mesh poses.
# Two steps per cycle, at the same spacing as the recorded footsteps.
const CYCLE_METRES := 1.652
const SOLE_REACH := 0.438
const Locomotion = preload("res://scripts/dm_view/locomotion.gd")
var _motion := Locomotion.new()
var _first_foot := 0.0
var gait := 0.0
var gait_vector := Vector2.ZERO
var gait_plants: Array[Vector3] = [Vector3.INF,Vector3.INF]
var _shade_step := PackedInt32Array([-1,-1])
var _shadow_ready: Array[bool] = [false,false]
var _shadow_boot: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
# Both legs see the same local-to-stage transform during a pose. These
# are refreshed at the first leg, never carried across an animation tick.
var _plant_frame := Transform3D.IDENTITY
var _plant_yaw := 0.0
var _plant_local := Basis.IDENTITY
var _sampled_plant := false
var _landing_local := Transform3D.IDENTITY
# Only the fixed, local landing endpoints, not world-space footholds.
var _rest_style := -1
var _rest_near := 0.0
var _rest_load := 0.0
var _rest_frames: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _contact_yaw := PackedFloat32Array([0.0,0.0])
var _last_phase := PackedFloat32Array([-1.0,-1.0])
var _release := PackedFloat32Array([0.0,0.0])
var _locked: Array[bool] = [false,false]
var _lift_from: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _tuck := PackedFloat32Array([0.0,0.0])
var _flat: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _sole_yaw := PackedFloat32Array([0.0,0.0])
var _lift := PackedFloat32Array([0.0,0.0])
var _rock := PackedFloat32Array([0.0,0.0])
var _prior := Vector3.ZERO
var _prior_yaw := 0.0
var _prior_age := 0.0
var _paused_sway := 0.0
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
const FallMotion = preload("res://scripts/dm_view/fall_motion.gd")
const FallFade = preload("res://scripts/dm_view/fall_fade.gd")
var _landing: FallMotion
var _veil: FallFade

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

# Current route profile, not a weapon or a player/NPC class. Optional:
# callers without the extra context keep the original stride curves.
func set_locomotion(profile: int, alert: bool, moving: float) -> void:
	_motion.set_input(profile,alert,moving)

func set_stride_traits(npc: bool, reaction: float) -> void:
	_motion.set_traits(npc,reaction)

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
	_motion.reset(identity,generation)
	_shadow_ready.fill(false)
	_sampled_plant = false
	_rest_style = -1
	_first_foot = 0.0
	gait = 0.0
	gait_plants.fill(Vector3.INF)
	_last_phase.fill(-1.0)
	_release.fill(0.0)
	_locked.fill(false)
	_lift.fill(0.0)
	_rock.fill(0.0)
	_prior = position
	_prior_yaw = rotation.y
	_prior_age = 0.0
	_paused_sway = 0.0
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

# The previous rendered support determines which hip carries the stop
# and which heel leaves last. A short lateral pickup also frees one leg.
# When both feet are flat, do not invent a side from a cycling clock.
func _support_side() -> float:
	if _pickup>=0: return -near_side if _pickup==0 else near_side
	if absf(_lift[1]-_lift[0])>0.009:
		return near_side if _lift[0]<_lift[1] else -near_side
	if absf(_shift.z)>0.018: return signf(_shift.z)
	return 0.0

func catch_stride(serial: int, momentum: Vector3) -> float:
	# A down event captures the last real stance, including a raised foot.
	# There is no second event for these variations and no random draw.
	_caught = true
	_rest_style = -1
	_drift = transform.basis.transposed()*momentum.limit_length(4.65)*0.024
	_held_shift = _shift
	_held_tilt = _tilt
	# The route has already advanced once since the previous render.
	var previous := Transform3D(Basis(Vector3.UP,_prior_yaw),_prior)
	if _prior.distance_squared_to(position)>0.26: previous = transform
	for i in 2:
		_lift_from[i] = previous * feet[i].transform
		# Freeze timing before the landing turn rotates the local frame.
		_tuck[i] = smoothstep(-0.25,0.36,feet[i].position.x)
	var support := _support_side()
	_land = (support if support!=0.0 else _lead) * (0.5 + 0.125*posmod(serial,5))
	_tumble = (float(posmod(serial*3+roundi(_arrival*1000),7))-3.0)/3.0
	return 1.0 + _tumble*0.076

# Capture -> compress -> carry the last displacement -> yield to the
# shared ground pose. A low stance already has most of its bend. All
# offsets are gone before the inherited floor-contact and settling pose.
func _fold_stance(t: float) -> void:
	var retain := 1.0-smoothstep(0.04,0.52,t)
	var depth := 1.0-0.64*clampf(-_held_shift.y/0.15,0.0,1.0)
	if _landing:
		var transfer := _landing.transfer(t,_drift,depth)
		_shift = _held_shift*retain+transfer.origin
		_tilt = _held_tilt.slerp(Basis.IDENTITY,1.0-retain)*transfer.basis
		return
	var compression := smoothstep(0.0,0.25,t)*(1.0-smoothstep(0.25,0.62,t))
	var carry := smoothstep(0.0,0.33,t)*(1.0-smoothstep(0.33,0.74,t))
	_shift = _held_shift*retain + (_drift+Vector3(-0.022,0.0,0.040*_land))*carry
	_shift.y -= (0.055+0.013*_tumble)*depth*compression
	var tip_over := Basis(Vector3.RIGHT,0.156*_land*carry)
	_tilt = _held_tilt.slerp(Basis.IDENTITY,1.0-retain)*tip_over*Basis(Vector3.BACK,-0.052*compression)

# Only retime the local pose inside Runner's given interval. All variants
# share both endpoints and a positive slope. The knees-first variant folds
# sooner; a longer upright catch builds speed before touching down.
func _fall_phase(t: float, number: int) -> float:
	if not _caught or t<=0.0 or t>=1.0: return t
	if _landing: return _landing.phase(t,_tumble)
	var style := posmod(number+int(home),3)
	var gather := (0.23 if style==2 else (0.43 if style==1 else 0.60))+0.12*_tumble
	return t-gather*t*(1.0-t)*(1.0-t)

func sample_stride(age: float, agility: float, control: float, attention: float, sink: float, is_down: bool, immediate_pose: bool=false) -> void:
	# age includes skipped far-LOD frames. Express smoothing in presentation
	# seconds, not render calls, and never write back into the playback clock.
	_sampled_plant = false
	var dt := maxf(0.0,age-_prior_age)
	var origin := position
	var bearing_y := rotation.y
	var delta := origin-_prior
	var metres := delta.length()
	var turn := angle_difference(_prior_yaw,bearing_y)
	_prior = origin
	_prior_yaw = bearing_y
	_prior_age = age
	_balance = clampf(agility,0.0,1.0)
	if is_down:
		# Let the captured stance, not another breath cycle, lead the fall.
		_paused_sway += dt
		if _caught and sink<0.74:
			_fold_stance(sink)
		else:
			# Catch-up can first see a player already down; no extra reaction.
			_shift = Vector3.ZERO
			_tilt = Basis.IDENTITY
		return
	_brace_dt = dt
	var gap := metres>0.79 or dt>0.255 or (dt<=0.0 and metres>0.001)
	if gap:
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
	var root := transform
	var axes := root.basis
	if immediate_pose and sink==0.0 and not _caught:
		# Runner is about to pose synchronously; that call never changes
		# this root. Both legs and locomotion used this exact transpose.
		_plant_frame = root
		_plant_yaw = bearing_y
		_plant_local = axes.transposed()
		axes = _plant_local
		_sampled_plant = true
	var sampled_travel := _motion.sample(dt,delta,axes,spin,_balance,attention,gap,_support_side(),_sampled_plant)
	if _motion.enabled:
		# The shared arena rig adds a perpetual hip and waist oscillator.
		# Ease that *local* phase to rest, without freezing pivots, cues,
		# the real presentation clock or the first step back into motion.
		_paused_sway += dt*(1.0-smoothstep(0.036,0.49,speed+0.12*absf(spin)))
	# Only swap which boot leads at spawn. Keep both support boundaries
	# and the audio clock tied to the same two steps per recorded cycle.
	if _motion.enabled and _last_phase[0]<0.0 and _last_phase[1]<0.0:
		_first_foot = _motion.first_foot
	var rise := 1.0-exp(-lerpf(12.0,23.0,_balance)*_motion.response*dt)
	var fast := smoothstep(1.70,3.83,speed)
	_brake = maxf(_brake*exp(-13.0*dt),maxf(0.0,_running-fast)*0.82)
	_running = lerpf(_running,fast,rise)
	_moving = lerpf(_moving,smoothstep(0.06,1.20,speed+0.27*absf(spin)),rise)
	_bank = lerpf(_bank,spin/7.5,1.0-exp(-lerpf(8.5,19.5,control)*_motion.steering*dt))
	_travel = lerpf(_travel,smoothstep(0.055,1.17,speed),rise)
	_parked = metres<=0.000001 and absf(turn)<0.00001
	_settling = 1.0-rise
	if metres>=0.0001:
		var requested := atan2(-delta.z,delta.x)
		_bearing = lerp_angle(_bearing,requested,rise) if _bearing_valid else requested
		_bearing_valid = true
	if _bearing_valid:
		var relative := _bearing-bearing_y
		_drive = Vector3(cos(relative),0.0,-sin(relative))
	# Short pivot steps only when turning in place. Blend back to the
	# recorded phase gradually, and never reverse the gait on a slow start.
	if speed<0.24:
		_pivot = wrapf(_pivot+absf(turn)/_motion.pivot_span,-0.5,0.5)
	else:
		_pivot = move_toward(_pivot,0.0,metres*0.18)
	_phase = fposmod(gait+_pivot+_first_foot,1.0)
	if _motion.individual: _motion.counter_turn(dt,_phase,near_side,spin,_brace.length(),attention,sampled_travel)
	var contact := sin(TAU*(_phase+0.068))
	var rebound := (0.5-0.5*cos(2.0*TAU*(_phase-0.153)))*_motion.bounce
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
	_shift += _motion.transfer
	roll += _motion.lean.x
	twist += _motion.lean.y
	pitch += _motion.lean.z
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
	if _motion.enabled or _motion.restraint>0.0:
		# Keep the entire upper rig together. Only the local carry changes;
		# a confirmed focus takes precedence over expressive cornering.
		_shift.y = maxf(-0.15,_shift.y)
		_shift.z = clampf(_shift.z,-0.133,0.133)
		_shift = _shift.limit_length(0.184)
		var yaw_limit := lerpf(0.092,0.032,_motion.restraint)
		var roll_limit := lerpf(0.147,0.055,_motion.restraint)
		var pitch_limit := lerpf(0.185,0.115,_motion.restraint)
		twist = clampf(twist,-yaw_limit,yaw_limit)
		roll = clampf(roll,-roll_limit,roll_limit)
		pitch = clampf(pitch,-pitch_limit,pitch_limit)
	_tilt = Basis(Vector3.UP,twist)*Basis(Vector3.BACK,pitch)*Basis(Vector3.RIGHT,roll)

func pose(number: int, seconds: float, approach: float, pulse: float, stagger: float, sink: float, relax: float, zone: String, mode: String) -> void:
	_carry_arms = not (sink>=0.74)
	super.pose(number,seconds-_paused_sway,approach,pulse,stagger,_fall_phase(sink,number),relax,zone,mode)
	_carry_arms = false
	_sampled_plant = false
	if sink>=0.74: return
	# Move the upper-body rig as one assembly around the hips; both hands
	# stay attached. The legs solve separately against the planted soles.
	var carry := _arm_carry
	body.transform = carry*_torso_local
	helmet.transform = carry*_head_local
	marker.transform = carry*_prop_local
	# Finish the current prop after its bank and look adjustment. Keep
	# the two multiplies separate, in the original order of operations.
	tip = carry*(_prop_local*marker.flash)
	if zone!="LEGS": target = carry*target

func _pose_arm(i: int, hip: Vector3, turn: Basis, fold: float) -> void:
	if _motion.individual and _motion.enabled and not _caught and fold<=0.0 and absf(_motion.shoulder)>0.0001:
		# Rotate just the shirt and shoulder sockets about the hip-to-neck
		# line, once on top of the supplied turn. Both arms still solve
		# to the unchanged wrist anchors using the same final shoulder pose.
		if i==0:
			var axis := hip.direction_to(_head_local.origin if _carry_arms else helmet.position)
			_torso_local = Transform3D(Basis(axis,_motion.shoulder)*turn,hip)
			if not _carry_arms: body.transform = _torso_local
		turn = _torso_local.basis if _carry_arms else body.transform.basis
	# Hip, shift and tilt are fixed throughout both limb solves. Bake
	# exactly this carry at publication, not into the intermediate joints.
	if i==0 and _carry_arms:
		_arm_carry = Transform3D(_tilt,hip+_shift-_tilt*hip)
	super._pose_arm(i,hip,turn,fold)

func _track_point(i: int, side: float, lateral: float, phase: float, outside: float, planting: bool) -> Vector3:
	# Active support uses the old ground anchor. A new lane/step endpoint
	# is needed only for a replant or recovery, never for that support.
	var spread := 0.146+0.043*lateral+_motion.width
	var offset := -1.0 if i==0 else 1.0
	var home_mark := Vector3(0.033+(0.223+_motion.stance_bias)*offset,0.0,side*(0.153+_motion.width))
	var line := home_mark.lerp(Vector3(0.022+offset*0.077*lateral,0.0,side*spread),_travel)
	var travel := _drive*(CYCLE_METRES*_travel)
	travel.z *= 1.0-0.412*lateral
	var point := line+travel*phase
	if planting: point.z = side*clampf(side*point.z,0.118,outside)
	return home_mark.lerp(point,_moving)

func _sole(i: int, side: float, hip: Vector3) -> void:
	# Support and recovery share a world-space anchor. A turn shortens
	# support rather than re-snapping an ankle on the ground.
	if _parked and _last_phase[i]>=0.0:
		# Lower a foot caught mid-swing without moving either footprint.
		_locked[i] = true
		_lift[i] *= _settling
		_rock[i] *= _settling
		if _motion.individual: _motion.settle_foot(i,_lift[i],_settling)
		# Once down, resume from this sole rather than the old take-off
		# point. The separate contact step keeps its own offset.
		if _motion.enabled and _pickup!=i and _lift[i]<0.007 and absf(_rock[i])<0.015:
			if _last_phase[i]>_release[i]:
				gait_plants[i] = _plant_frame*_flat[i]
				_contact_yaw[i] = _plant_yaw+_sole_yaw[i]
				# This foot effectively landed early. If there is no room
				# for a new swing, carry its print across the cycle seam.
				_release[i] = 1.0 if _last_phase[i]>0.93 else _last_phase[i]
		return
	var p := fposmod(_phase + (0.5 if i==0 else 0.0),1.0)
	var lateral := absf(_drive.z)
	var planting := not gait_plants[i].is_finite() or p+0.0001<_last_phase[i]
	if planting: _motion.plant(i,side,_drive.z)
	var curve: Vector3 = _motion.shoe[i]
	# Vary the time on the ground, not the next landing point. Crossing
	# a support boundary must not jump the footprint to a new curve.
	var support := 0.458-0.041*_running-0.241*lateral
	# Shorter cross-steps at right angles to the route. Reserve one boot
	# width for each foot even while switching direction on a tight corner.
	var outside := 0.221+0.051*lateral
	var toes := _plant_yaw-side*(0.095+0.08*(1.0-_moving)) - _drive.z*0.158*_moving + _motion.turn_out
	var from_floor := _plant_local
	var replant := planting
	if planting:
		if _release[i]>=1.0 and gait_plants[i].is_finite():
			var held := from_floor*(gait_plants[i]-_plant_frame.origin)
			replant = side*held.z<0.112 or side*held.z>outside or absf(held.x-hip.x)>SOLE_REACH
		if replant:
			var phase := support*0.5-minf(support,p)
			gait_plants[i] = _plant_frame*_track_point(i,side,lateral,phase,outside,true)
			_contact_yaw[i] = toes
		_release[i] = clampf(support+curve.x,0.142,0.52)
	var lock := from_floor*(gait_plants[i]-_plant_frame.origin)
	var reach := Vector2(lock.x-hip.x,lock.z-side*0.094)
	var trailing := reach.dot(Vector2(_drive.x,_drive.z))<0.0
	var limit_sq := 0.112 if trailing else SOLE_REACH*SOLE_REACH
	var contact_z := side*(lock.z+(from_floor*_shoe_bias[i]).z)
	var leave_lane := lock.z*side<0.114 or lock.z*side>outside+0.007 or contact_z<0.112 or contact_z>0.284
	if p<_release[i] and (reach.length_squared()>limit_sq or leave_lane or absf(angle_difference(_contact_yaw[i],toes))>0.69):
		# A fast lateral move can already have crossed the safe lane since
		# the previous sample. Release from that contact, never slide a
		# planted boot or leave it pinned across the opposite ankle.
		_release[i] = minf(_last_phase[i],p) if leave_lane and not planting else p
	_last_phase[i] = p
	# Release times are packed floats. Preserve the exact support sample
	# even when narrowing p rounded the release just below this frame.
	var supported := p<=_release[i]+0.000001
	_locked[i] = not replant and supported
	if supported:
		# The original curve has swing, arc and interpolation weight
		# exactly zero here. Keep the same print and clear recovery,
		# including when a release rounded onto this support sample.
		_flat[i] = Vector3(lock.x,0.0,lock.z)
		_sole_yaw[i] = angle_difference(_plant_yaw,lerp_angle(_contact_yaw[i],toes,0.0))
		_lift[i] = 0.0
		_rock[i] = -0.0*_drive.x  # Sign of -sin(0) times the travel direction.
		if _motion.individual: _motion.airborne(i,side,0.0,0.0,0.0)
		return
	var swing := clampf((p-_release[i])/maxf(0.000001,1.0-_release[i]),0.0,1.0)
	# Bend recovery only: u(0)=0, u(1)=1 and du/dt stays positive.
	swing += curve.y*swing*(1.0-swing)
	var arc := sin(PI*swing)
	var u := smoothstep(0.0,1.0,swing)
	var follow := _track_point(i,side,lateral,support*0.5+1.0-p,outside,false)
	var mark := lock.lerp(follow,u)
	mark.y = 0.0
	# Allow a released foot to correct its path. Prevent a side-step from
	# crossing through the other shin on a tight switchback.
	var clearance := 0.0
	if swing>0.0:
		var unconstrained := mark
		var along := Vector2(mark.x-hip.x,mark.z-side*0.094)
		var limit := along.limit_length(SOLE_REACH+0.063*arc)
		mark.x = hip.x+limit.x
		mark.z = side*clampf(0.094+side*limit.y,0.112,outside)
		clearance = minf(0.043,unconstrained.distance_to(mark)*0.63)*(1.0-smoothstep(0.37,0.82,swing))
	_flat[i] = mark
	_sole_yaw[i] = angle_difference(_plant_yaw,lerp_angle(_contact_yaw[i],toes,u))
	# A resumed half-step only has room for part of its original arc.
	var room := smoothstep(0.0,0.48,1.0-_release[i])
	# A slow correction still clears the floor if the sole has to travel.
	var lift_weight := _moving
	if _motion.enabled and swing>0.0:
		lift_weight = maxf(lift_weight,0.61*smoothstep(0.022,0.16,lock.distance_to(mark)))
	var height := (0.084+0.069*_running+0.012*(1.0-_balance))*lift_weight*(1.0-lateral*0.49)
	_lift[i] = maxf(clearance,arc*arc*height*curve.z*room)
	_rock[i] = -sin(TAU*swing)*arc*(0.178+0.103*_running)*_moving*_drive.x*room
	if _motion.individual: _motion.airborne(i,side,swing,_lift[i],room,arc)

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
		var goal := _plant_frame.basis.z*(side*room) if leading else Vector3.ZERO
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
	var offset := _plant_local*_shoe_bias[i]
	# Limit a moving foot, not the planted footprint. Clip once and store
	# the offset in stage space, so rotating hips cannot drag the sole.
	if not _locked[i] or lift>0.0:
		var bounded := clampf(side*(_flat[i].z+offset.z),0.109,0.284)
		if not is_equal_approx(bounded,side*(_flat[i].z+offset.z)):
			offset.z = side*bounded-_flat[i].z
			_shoe_bias[i] = _plant_frame.basis*offset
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

func _falling_boot(i: int, side: float, style: int, sink: float) -> Transform3D:
	if not _caught: return _resting_boot(i,side,style)
	# With a captured step the local end pose depends only on the style,
	# handedness, support side and leg. No model or scale participates;
	# world placement, source sole and interpolation are not cached.
	if _rest_style!=style or _rest_near!=near_side or _rest_load!=_land:
		_rest_frames[0] = _resting_boot(0,near_side,style)
		_rest_frames[1] = _resting_boot(1,-near_side,style)
		_rest_style = style
		_rest_near = near_side
		_rest_load = _land
	var rest := _rest_frames[i] if side==(near_side if i==0 else -near_side) else _resting_boot(i,side,style)
	if sink>=1.0: return rest
	if i==0: _landing_local = transform.affine_inverse()
	var source := _landing_local*_lift_from[i]
	# Leave the loaded sole on its actual print through the first bend.
	# The free leg recovers earlier. A forward landing must still tuck a
	# leading boot before the hip folds, not push it through the knee.
	var loaded := side*_land>0.0
	var reach := _tuck[i] if style==2 else 0.0
	var delay := 0.216+0.044*_tumble if loaded else 0.025
	if _landing and loaded: delay += _landing.heel_delay
	var arrival := 0.942+0.026*_tumble if loaded else 0.804-0.034*_tumble
	var travel := smoothstep(delay*(1.0-0.73*reach),arrival-0.205*reach,sink)
	if travel<=0.0:
		return source
	if travel>=1.0:
		return rest
	var boot := source.interpolate_with(rest,travel)
	# Interpolate clearance, not raw ankle height: tipping a sole changes
	# which edge touches ground. Avoid a simultaneous two-foot bounce.
	var initial_clearance := maxf(0.0,source.origin.y-_floor_y(source.basis))
	var rest_clearance := maxf(0.0,rest.origin.y-_floor_y(rest.basis))
	var arc := 0.018 if loaded else 0.056+0.30*_drift.length()
	if _landing and not loaded: arc *= _landing.heel_lift
	boot.origin.y = _floor_y(boot.basis)+lerpf(initial_clearance,rest_clearance,travel)+arc*sin(PI*travel)
	return boot

func _floor_y(sole: Basis) -> float:
	return sole.x.y*(0.084 if sole.x.y>0.0 else -0.195)

func _sole_shadow(i: int, boot: Transform3D) -> void:
	# Two feet share a mesh, not an opacity. Keep a soft contact patch at
	# full size and fade it once the boot leaves the ground, never a dot.
	var previous := _shadow_boot[i]
	var same_pose := _shadow_ready[i] and previous==boot
	# A zero level refers to the previous (possibly hidden) sole, not
	# necessarily the last visible patch. Always resample on reveal or fade.
	if same_pose and not _caught and _shade_step[i]>0 and boot.is_finite(): return
	var patch := contacts[i]
	var axis := boot.basis.x
	var slope := axis.y
	var edge := -0.077 if slope>0.0 else 0.18
	var ground := boot.origin.y+slope*edge
	var alpha := 1.0-smoothstep(0.003,0.143,ground)
	if _caught and _veil: alpha *= _veil.alpha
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
	if level==0 or same_pose: return
	var before := previous.basis.x
	# A changed centre does not require the exact same yaw notification.
	# Signed zero in atan2 and unusual inputs keep the original setter.
	var same_heading := (not _caught and _shadow_ready[i] and axis.x!=0.0 and axis.z!=0.0
		and axis.x==before.x and axis.z==before.z and boot.is_finite())
	_shadow_ready[i] = true
	_shadow_boot[i] = boot
	var centre := boot*Vector3(lerpf(0.052,edge,smoothstep(0.0,0.731,absf(slope))),0.0,0.0)
	patch.position = Vector3(centre.x,0.007,centre.z)
	if not same_heading: patch.rotation.y = atan2(-axis.z,axis.x)

func _pose_leg(i: int, _number: int, _seconds: float, hip: Vector3, crouch: float, sink: float, style: int, zone: String) -> void:
	var side := near_side if i==0 else -near_side
	var boot: Transform3D
	if sink>0.0 or _caught:
		boot = _falling_boot(i,side,style,sink)
	else:
		if i==0 and not _sampled_plant:
			_plant_frame = transform
			_plant_yaw = rotation.y
			_plant_local = _plant_frame.basis.transposed()
		_sole(i,side,hip+_shift)
		var toe := _sole_yaw[i]
		var rock := _rock[i]
		var lift := _lift[i]
		var detailed := _motion.individual and _motion.enabled and _lift[i]>0.004
		if detailed:
			var shape := _motion.recovery[i]
			lift += shape.x
			toe += shape.y
			rock *= 1.0+shape.z
		var swivel := Basis(Vector3.UP,toe)
		var sole := swivel*Basis(Vector3.BACK,rock)
		var pivot := Vector3(0.159 if _rock[i]<0.0 else -0.071,0,0)
		var base := _flat[i]+Vector3.UP*lift+swivel*pivot-sole*pivot
		if detailed: base.y = maxf(base.y,_floor_y(sole))
		boot = Transform3D(sole,base+_brace_foot(i,side))
	feet[i].transform = boot
	_sole_shadow(i,boot)
	var socket := Vector3(-side*near_side*0.034,0,side*0.094)
	var thigh := hip+_shift+_tilt*socket
	var ankle := boot*Vector3(-0.013,0.103,0)
	# A sagittal bend: the knee follows the shin rather than projecting
	# the side-on rig's pole into the rear camera. Keep the pole perpendicular
	# when the leg turns horizontal, including at the end of the fall.
	var outward := 0.045+0.038*crouch
	if _motion.enabled and sink<=0.0 and not _caught:
		# Follow the actual boot angle and open the recovering knee on
		# lateral steps. Never rotate the hip socket or the planted sole.
		outward += 0.85*_motion.width+0.34*_lift[i]*absf(_drive.z)
		outward += clampf(-0.06*side*_sole_yaw[i],-0.018,0.032)
		if _motion.individual: outward += _motion.recovery[i].w
		outward = clampf(outward,0.022,0.156)
	var pole := Vector3(thigh.y-ankle.y,ankle.x-thigh.x,side*outward)
	if style==1:
		pole.z += near_side*0.176*smoothstep(0.31,0.86,sink)
	var knee := _joint(thigh,ankle,pole,0.439)
	knee.y = maxf(knee.y,0.101)
	if i==1 and zone=="LEGS": target = knee
	_span(thighs[i],thigh,knee)
	_span(shins[i],knee,ankle)
	_span(gaiters[i],ankle.lerp(knee,0.327),boot*Vector3(-0.013,0.149,0))
