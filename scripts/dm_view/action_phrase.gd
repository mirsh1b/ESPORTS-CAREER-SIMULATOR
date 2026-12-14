extends RefCounted

# Local upper-body flourish on a pose that Space has already allowed.
# X: shoulder yaw; Y: change in relaxed carry; Z: wrist bank. No actor
# lookup, outcome, extra action, timer or draw from the simulation RNG.
enum { COMPACT, GATHER, SHELF, SWEEP }

var _serial := -1
var _kind := COMPACT
var _reaction := 0.5
var _control := 0.5
var _balance := 0.5
var _scale := 1.0
var _previous := 0.0
var _blend := Vector3.ZERO
var _confirmed := -1.0
var _entry := 0.0

func reset() -> void:
	_serial = -1
	_blend = Vector3.ZERO
	_confirmed = -1.0

# Both participants use their own public cues, never their role in the pair.
# Choose once per visible gesture, not each time its pose is sampled.
func select(identity: int, serial: int, style: String, skills: Vector4, movement: float) -> void:
	if _serial==serial: return
	_serial = serial
	_confirmed = -1.0
	_reaction = smoothstep(0.08,0.82,skills.y)
	_control = smoothstep(0.08,0.82,0.55*skills.w+0.27*skills.z+0.18*skills.x)
	_balance = clampf(movement,0.0,1.0)
	var bits := (identity ^ 0x587a31 ^ ((serial & 0x7fffffff)*0x1e35a7bd)) & 0x7fffffff
	bits = ((bits ^ (bits>>16))*0x45d9f3b) & 0x7fffffff
	_scale = 0.90+0.20*float((bits>>8)&255)/255.0
	_kind = bits&3
	# A recognizable preference, with an occasional alternate phrase.
	if (bits&12)!=0:
		match style:
			"TAP": _kind = COMPACT
			"FLICK": _kind = GATHER
			"SPRAY": _kind = SHELF
			"MOVEMENT": _kind = SWEEP

func confirm(age: float) -> void:
	_confirmed = age
	_entry = _blend.x

func _prepare(ready: float, brace: Vector2, u: float, arc: float) -> Vector3:
	# A quicker reaction settles the upper body sooner. A low stance already
	# has a strong silhouette; don't wind it up a second time.
	var phase := ready+0.44*(_reaction-0.5)*ready*(1.0-ready)
	var up := smoothstep(0.0,0.78,phase)
	var shape := Vector3.ZERO
	match _kind:
		COMPACT: # One early lift into a quiet, squared hold.
			shape = Vector3(0.073*smoothstep(0.0,0.57,phase),-0.058,0.047)
		GATHER: # Tuck first, then open the shoulders in one clean sweep.
			shape = Vector3(0.104*smoothstep(0.30,0.88,phase)-0.055*arc,0.059,-0.121)
		SHELF: # Two linked stages, with a brief shelf rather than a bob.
			var shelf := 0.057*smoothstep(0.0,0.32,phase)+0.051*smoothstep(0.41,0.82,phase)
			shape = Vector3(shelf,0.063*(2.0*u-1.0),0.108)
		SWEEP: # Mirror the real lateral transfer; no invented step.
			shape = Vector3(up*(0.059-0.087*brace.x*_balance),-0.019,-0.154)
	shape.x *= _scale*(1.0-0.31*brace.y)
	shape.y -= 0.050*(_reaction-0.5)
	shape.z *= lerpf(1.0,0.53,_control)
	return shape

func _finish(t: float, accent: float, depth: float) -> float:
	# A single release from the pose actually reached. Keep the existing
	# accent; no new beats and no changes to the first, validated frame.
	var peak := lerpf(0.069,0.038,_control)
	var end := lerpf(0.313,0.202,0.65*_control+0.35*_balance)
	var swing := smoothstep(0.0,peak,t)*(1.0-smoothstep(peak,end,t))
	var size := lerpf(0.128,0.049,_control)*_scale*(1.0-0.26*depth)
	if _kind==COMPACT: size *= 0.76
	if _kind==SHELF: size *= 1.12
	var hold := 1.0-smoothstep(peak+0.034,end,t)
	return _entry*hold-size*swing*(0.81+0.19*accent)

func sample(age: float, ready: float, brace: Vector2, accent: float, fresh: bool) -> Vector3:
	# spawn_age includes skipped mesh samples and stops while paused.
	var dt := age-_previous
	_previous = age
	if age<=0.0 or dt<0.0:
		reset()
		return Vector3.ZERO
	if _serial<0: return Vector3.ZERO
	if fresh: return Vector3(_blend.x,0.0,0.0)
	if _confirmed>=0.0:
		var t := age-_confirmed
		if t>=0.313:
			reset()
			return Vector3.ZERO
		_blend = Vector3(_finish(t,accent,brace.y),0.0,0.0)
		return _blend
	# If the view lost this preparation, let the shoulders settle without
	# playing a follow-through. A switch of partner starts from that blend.
	var u := smoothstep(0.0,0.71,ready)
	var arc := 4.0*u*(1.0-u)
	var shape := _prepare(ready,brace,u,arc) if ready>0.0 else Vector3.ZERO
	_blend = _blend.lerp(shape,1.0-exp(-lerpf(15.0,36.0,_reaction)*dt))
	if ready<=0.0 and absf(_blend.x)<0.0001:
		reset()
		return Vector3.ZERO
	# Blend the coefficients, not the envelope: both wrists return exactly
	# to the original sockets before the first eligible MissAccent sample.
	return Vector3(_blend.x,_blend.y*arc,_blend.z*arc)
