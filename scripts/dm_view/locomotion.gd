extends RefCounted

# Local pose layer, one per existing rig. It sees only past displacement,
# the displayed heading and three public movement profiles. No actor lookup,
# look-ahead, timer, scene node or simulation dependency.
const PRESS := 0
const ROAM := 1
const WAIT := 2
const NEUTRAL := Vector3(0.0,0.0,1.0)

var enabled := false
var restraint := 0.0
var response := 1.0
var steering := 1.0
var pivot_span := 2.54
var bounce := 1.0
var width := 0.0
var stance_bias := 0.0
var turn_out := 0.0
var first_foot := 0.0
var transfer := Vector3.ZERO
var lean := Vector3.ZERO
var shoe: Array[Vector3] = [NEUTRAL,NEUTRAL]

var _profile := -1
var _alert := false
var _moving := 0.0
var _stamp := 0
var _rhythm := 0.5
var _reserve := 0.5
var _side := 1.0
var _mix := Vector3.ZERO
var _flow := Vector3.ZERO
var _inertia := Vector3.ZERO
var _check := 0.0
var _turn := 0.0
var _focus := 0.0
var _skill := 0.5
var _stop := -1.0
var _rest := 0.0
var _rest_side := 0.0
var _accent := 1.0
var _next_accent := 1.0
var _loaded := false
var _count := 0

# Stable identity and generation give the same person recognizable timing
# without stepping out with the same foot every time. Bounded integer mix.
static func _fold(value: int) -> int:
	var bits := value & 0x7fffffff
	bits = ((bits ^ (bits>>16))*0x45d9f3b) & 0x7fffffff
	return bits ^ (bits>>16)

func reset(identity: int, generation: int) -> void:
	_neutral()
	_profile = -1
	var signature := _fold(identity)
	_stamp = _fold(signature ^ ((generation & 0xffff)*0x1e35a7bd))
	_rhythm = float(signature & 255)/255.0
	_reserve = float((signature>>8) & 255)/255.0
	_side = -1.0 if (_stamp & 1) else 1.0
	first_foot = 0.5 if (_stamp & 4) else 0.0
	_count = 0

func _neutral() -> void:
	enabled = false
	restraint = 0.0
	response = 1.0
	steering = 1.0
	pivot_span = 2.54
	bounce = 1.0
	width = 0.0
	stance_bias = 0.0
	turn_out = 0.0
	transfer = Vector3.ZERO
	lean = Vector3.ZERO
	shoe.fill(NEUTRAL)
	_flow = Vector3.ZERO
	_inertia = Vector3.ZERO
	_check = 0.0
	_turn = 0.0
	_focus = 0.0
	_loaded = false
	_stop = -1.0
	_rest = 0.0
	_rest_side = 0.0
	_accent = 1.0
	_next_accent = 1.0

func set_input(profile: int, alert: bool, moving: float) -> void:
	_profile = profile if profile>=PRESS and profile<=WAIT and is_finite(moving) else -1
	_alert = alert
	_moving = clampf(moving,0.0,1.0)

func sample(dt: float, delta: Vector3, axes: Basis, spin: float, skill: float, attention: float, gap: bool, support: float = 0.0) -> void:
	var profile := _profile
	_profile = -1 # Missing input must fall back, not keep a stale alert.
	var focused := profile>=0 and (_alert or attention>0.0)
	if profile<0 or gap:
		if enabled: _neutral()
		restraint = 1.0 if focused else 0.0
		return
	var target := Vector3.RIGHT if profile==PRESS else (Vector3.UP if profile==ROAM else Vector3.BACK)
	_skill = clampf(skill,0.0,1.0)
	var follow := 1.0-exp(-lerpf(5.1,9.3,_skill)*dt)
	# Tighten the local angle envelope on the very first alert sample,
	# but release it smoothly when the actor returns to their route.
	restraint = 1.0 if focused else restraint*(1.0-follow)
	_mix = _mix.lerp(target,follow) if enabled else target
	enabled = true
	# Press: a quicker forward drive. Roam: a wider base and faster
	# pivots. Wait: longer floor contact and less vertical travel.
	var push := _mix.x
	var weave := _mix.y
	var hold := _mix.z
	response = (0.90+0.20*_rhythm)*(1.0+0.15*push-0.18*hold)
	steering = lerpf(0.83,1.13,_skill)*(1.0+0.19*weave-0.11*hold)
	pivot_span = 2.53+0.21*hold-0.25*weave+0.18*(_reserve-0.5)
	_accent = lerpf(_accent,_next_accent,follow)
	bounce = (0.87+0.14*_reserve+0.11*push-0.31*hold)*_accent
	width = 0.043*weave+0.015*hold-0.017*push
	stance_bias = 0.043*push-0.055*weave-0.036*hold
	if dt<=0.0: return

	# Two response times in world space distinguish real changes of travel
	# from looking around in place. Their difference fades on a straight
	# run, reverses on braking and points across the body on a cut.
	var fast := 1.0-exp(-lerpf(13.0,26.0,_skill)*response*dt)
	var drive := (delta/(4.65*dt)).limit_length(1.0)
	# Compress only when travelling against the old momentum. Rotating
	# the view, coasting and starting from rest cannot trigger this dip.
	_check = lerpf(_check,maxf(0.0,-_inertia.dot(drive)),fast)
	_flow = _flow.lerp(drive,fast)
	_inertia = _inertia.lerp(drive,follow)
	_turn = lerpf(_turn,spin/7.5,follow)
	_focus = lerpf(_focus,1.0 if focused else 0.0,fast)
	var local := axes.transposed()
	var velocity := local*_flow
	var change := local*(_flow-_inertia).limit_length(0.5)*2.0
	var travel := _moving*smoothstep(0.03,0.55,_flow.length())

	# Settle once after real travel. A held stop never cycles weight from
	# left to right. Short checks need not reach the full waiting stance.
	var effort := drive.length_squared()
	if effort>0.008:
		_stop = -1.0
		if effort>0.047: _loaded = true
	elif effort<0.004 and absf(spin)<1.9 and (_loaded or (_stop<0.0 and hold>0.5)):
		_loaded = false
		_stop = 0.0
		# Resolve direction once from the previous support, never from a
		# cycling foot phase after the stop.
		if support!=0.0: _side = support
		elif absf(velocity.z)>0.09: _side = signf(velocity.z)
		else: _side = -1.0 if (_fold(_stamp+_count) & 1) else 1.0
	if _stop>=0.0: _stop = minf(1.0,_stop+dt)
	var lag := 0.024+0.053*_reserve+0.034*(1.0-_skill)
	var settle := smoothstep(lag,lag+0.13+0.09*hold,_stop)
	_rest = lerpf(_rest,settle,fast)
	_rest_side = lerpf(_rest_side,_side*settle,fast)
	var free_weight := 1.0-0.82*_focus
	var carry := lerpf(1.13,0.72,_skill)
	# On a path-aligned bend local lateral velocity may be close to zero.
	# The change of heading then carries the outside step. In-place looks
	# never create the body lean of an actual moving turn.
	var curve := -weave*clampf(1.42*_turn*travel,-1.0,1.0)
	var corner := clampf(weave*velocity.z+curve,-1.0,1.0)
	var low := (0.012+0.046*hold+0.009*_reserve)*_rest
	transfer.x = free_weight*(0.038*push*velocity.x+0.024*change.x*carry-0.023*hold*_rest)
	transfer.y = -free_weight*(low+0.041*hold*travel+0.017*absf(change.x)+0.015*absf(corner)+0.011*absf(change.z)+0.038*carry*_check)
	transfer.z = free_weight*(0.049*corner+0.042*change.z*carry+_rest_side*(0.013+0.027*weave))
	lean.x = free_weight*(0.068*curve-0.046*weave*velocity.z-0.057*change.z*carry+0.018*_rest_side)
	lean.y = free_weight*(0.044*weave*_turn-0.029*change.z)
	lean.z = free_weight*(-0.054*push*velocity.x-0.062*change.x*carry+0.032*hold*_rest+0.023*hold*travel)
	turn_out = free_weight*clampf((0.07+0.04*weave)*_turn-0.048*change.z,-0.12,0.12)

# Latch each recovery at plant time. The leading and trailing foot do not
# share a curve. Variation is keyed to actual plants, not rendered frames.
func plant(i: int, side: float, lateral: float) -> void:
	if not enabled: return
	_count += 1
	var bits := _fold(_stamp ^ (_count*0x45d9f3b))
	var accent := float(bits & 255)/255.0-0.5
	var bias := float((bits>>8) & 255)/255.0-0.5
	# A stationary pivot is not a continuation of the last lateral run.
	var lead := side*lerpf(-_turn,lateral,_moving)*(0.63+0.37*_mix.y)
	_next_accent = 1.0+0.14*accent+0.046*lead
	var support := 0.037*_mix.z-0.026*_mix.x-0.039*lead+0.022*accent
	var timing := 0.22*_mix.x-0.21*_mix.z+0.29*lead+0.23*bias+0.10*(_skill-0.5)
	var height := 1.0+0.064*_mix.x-0.205*_mix.z+0.148*lead+0.14*accent
	shoe[i] = Vector3(support,clampf(timing,-0.52,0.52),clampf(height,0.66,1.16))
