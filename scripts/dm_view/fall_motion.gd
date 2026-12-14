extends RefCounted

# A DM-only take on the existing three articulated end poses. Capture once,
# after the receipt is revealed. All sampling is absolute in the given span.
const Layout = preload("res://scripts/dm_view/layout.gd")
enum Landing { BACK, SIDE, KNEES }

# Gather, release, yaw start, yaw finish. Adjacent pairs share an end pose.
const TIMING := [
	Vector4(0.68,0.10,0.09,0.66), # Back: weight holds, then the shoulders go.
	Vector4(0.27,0.45,0.16,0.74), # Seated: the heels come through sooner.
	Vector4(0.45,0.30,0.04,0.54), # Shoulder first, across the planted leg.
	Vector4(0.61,0.18,0.19,0.82), # Longer side roll, delayed pivot.
	Vector4(-0.09,0.23,0.09,0.66), # Tuck: early knee bend, short follow.
	Vector4(0.33,0.47,0.11,0.77) # One knee takes the weight before the chest.
]

# Axial carry, lateral carry, roll and compression. Metres and radians.
const CARRY := [
	Vector4(-0.073,0.028,0.112,0.045),
	Vector4(-0.040,0.042,0.146,0.093),
	Vector4(-0.014,0.075,0.231,0.050),
	Vector4(0.010,0.064,0.178,0.071),
	Vector4(0.045,0.020,0.078,0.083),
	Vector4(0.026,0.063,0.164,0.064)
]

var style := Landing.BACK
var turn := 0.0
var heel_delay := 0.0
var heel_lift := 1.0
var _timing := Vector4.ZERO
var _carry := Vector4.ZERO
var _side := 0.0
var _peak := 0.25
var _twist := 0.0
var _yaw := 0.0
var _grade := Quaternion.IDENTITY

func begin(identity: int, generation: int, event: Dictionary, frame: Transform3D,
		origin: Vector3, near_side: float, support: float, plan: Layout) -> void:
	# The variant comes only from stable IDs and the published zone. Stance
	# and terrain shape its execution; no RNG, view-clock seed or new result.
	var key := hash(Vector3i(identity,generation,int(event.id))) & 0x7fffffff
	var take := key & 1
	var preferred := (key >> 4) % 3
	if event.zone=="LEGS" and (key & 6)!=0: preferred = Landing.KNEES
	elif event.head and preferred==Landing.KNEES: preferred = Landing.BACK
	_yaw = atan2(-frame.basis.x.z,frame.basis.x.x)
	var delta := origin-frame.origin
	var lateral := frame.basis.x.cross(delta.normalized()).y
	var bias := (0.117 if take else 0.052)*support
	# A folded event without a visible source has no directional impulse.
	turn = clampf(lateral*0.49+bias,-0.51,0.51) if not delta.is_zero_approx() else 0.0
	style = preferred as Landing
	_grade = Quaternion.IDENTITY
	if plan:
		var foot := Layout.ground(frame.origin)
		_grade = Quaternion(Vector3.UP,plan.floor_normal(foot))
		if not _fits(plan,foot,near_side,_yaw+turn,preferred):
			# Don't move the route to make room. Cancel the turn, then
			# prefer another silhouette if a wall would catch the head.
			turn = 0.0
			for i in 3:
				var candidate := (preferred+i)%3
				if _fits(plan,foot,near_side,_yaw,candidate):
					style = candidate as Landing
					break
	var index := 2*int(style)+take
	_timing = TIMING[index]
	_carry = CARRY[index]
	_side = near_side if style==Landing.SIDE else signf(support)
	_peak = 0.19 if style==Landing.KNEES else (0.32 if take else 0.25)
	_twist = (0.090 if take else -0.052)*_side
	heel_delay = 0.041 if take else -0.024
	heel_lift = (1.14 if take else 0.82) if style!=Landing.KNEES else 0.72

# Approximate footprints of the existing floor poses, sampled once only.
func _fits(plan: Layout, centre: Vector2, side: float, yaw: float, candidate: int) -> bool:
	var ahead := Vector2(cos(yaw),-sin(yaw))
	var across := Vector2(-ahead.y,ahead.x)*side
	var crown := -ahead*0.92
	var heels := ahead*0.60
	if candidate==Landing.SIDE:
		crown = -ahead*0.22+across*0.68
		heels = ahead*0.60-across*0.19
	elif candidate==Landing.KNEES:
		crown = ahead*0.61
		heels = -ahead*0.94
	return plan.walkable(centre+crown,0.23) and plan.walkable(centre+heels,0.23)

func facing(t: float, angle: float) -> Basis:
	var swivel := Basis(Vector3.UP,_yaw+angle*smoothstep(_timing.z,_timing.w,t))
	if _grade==Quaternion.IDENTITY: return swivel
	# Keep the standing frame vertical and let the pose rest on the ramp.
	return Basis(Quaternion.IDENTITY.slerp(_grade,smoothstep(0.36,0.92,t)))*swivel

func phase(t: float, accent: float) -> float:
	# Cubic with ordered control points. No reverse travel or extra frames.
	var hold := _timing.x+0.07*accent
	return t+t*(1.0-t)*lerpf(-hold,_timing.y,t)

func transfer(t: float, drift: Vector3, depth: float) -> Transform3D:
	var bend := smoothstep(0.0,_peak,t)*(1.0-smoothstep(_peak,0.61,t))
	var follow := smoothstep(0.0,_peak+0.12,t)*(1.0-smoothstep(_peak+0.12,0.74,t))
	var shift := (drift+Vector3(_carry.x,0.0,_carry.y*_side))*follow
	shift.y -= _carry.w*depth*bend
	var turn_in := Basis(Vector3.UP,_twist*bend)
	var shoulder := Basis(Vector3.RIGHT,_carry.z*_side*follow)
	var lean := -0.114 if style==Landing.KNEES else -0.040
	return Transform3D(turn_in*shoulder*Basis(Vector3.BACK,lean*bend),shift)
