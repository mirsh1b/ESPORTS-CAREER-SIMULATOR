extends RefCounted

# Local pose layer, one per existing rig. Only displayed movement, public
# route profiles and the receipt's pose controls. No actor lookup, look-
# ahead, timer, scene node or simulation dependency.
const PRESS := 0
const ROAM := 1
const WAIT := 2
const NEUTRAL := Vector3(0.0,0.0,1.0)
enum Carriage { ROLL, OPEN, GLIDE }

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

# Additional *mesh* cues. Neither this turn nor these four offsets feed
# the shared hip, contact, support or step clocks.
var individual := false
var shoulder := 0.0
var recovery: Array[Vector4] = [Vector4.ZERO,Vector4.ZERO]
var _arc: Array[Vector4] = [Vector4.ZERO,Vector4.ZERO]
var _carriage: int = Carriage.ROLL
var _reaction := 0.5
var _control := 0.5
var _braked := false
var _bend := 0.0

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
	_carriage = (signature>>16)%3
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
	_clear_detail()

func _clear_detail() -> void:
	shoulder = 0.0
	recovery.fill(Vector4.ZERO)
	_arc.fill(Vector4.ZERO)
	_braked = false
	_bend = 0.0

# These are values from the same receipt, not a second profile lookup.
# Refreshes do not interrupt a recovery already in progress.
func set_traits(npc: bool, reaction: float) -> void:
	if individual!=npc: _clear_detail()
	individual = npc
	_reaction = clampf(reaction,0.0,1.0) if is_finite(reaction) else 0.5

func set_input(profile: int, alert: bool, moving: float) -> void:
	_profile = profile if profile>=PRESS and profile<=WAIT and is_finite(moving) else -1
	_alert = alert
	_moving = clampf(moving,0.0,1.0)

func sample(dt: float, delta: Vector3, axes: Basis, spin: float, skill: float, attention: float, gap: bool, support: float = 0.0, local_axes: bool=false) -> float:
	var profile := _profile
	_profile = -1 # Missing input must fall back, not keep a stale alert.
	var focused := profile>=0 and (_alert or attention>0.0)
	if profile<0 or gap:
		if enabled: _neutral()
		restraint = 1.0 if focused else 0.0
		return 0.0
	var target := Vector3.RIGHT if profile==PRESS else (Vector3.UP if profile==ROAM else Vector3.BACK)
	_skill = clampf(skill,0.0,1.0)
	if individual:
		# Footwork dominates the recovery; reaction matters more at a turn.
		var poise := 0.78*_skill+0.22*_reaction
		_control = lerpf(poise,smoothstep(0.08,0.92,poise),0.66)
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
	if dt<=0.0: return 0.0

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
	var local := axes if local_axes else axes.transposed()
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
		_braked = _loaded # Not an actor who first appeared at rest.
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
	# Counter-turn uses the same post-smoothing flow in this pose.
	return travel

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
	if not individual: return
	# Latch the free foot's silhouette, never a new duration or endpoint.
	# Roll off the heel, open the outside knee, or skim close to the floor.
	var loose := 1.0-_control
	var early := 0.17*_mix.x-0.13*_mix.z+0.32*(_control-0.5)+0.11*bias
	var rise := 0.32*(loose-0.5)+0.09*accent+0.07*lead
	var toe_out := 0.028+0.051*_mix.y+0.052*loose+0.028*lead
	var knee := 0.013*_mix.y+0.026*loose+0.009*lead
	match _carriage:
		Carriage.ROLL:
			early += 0.22
		Carriage.OPEN:
			rise += 0.055
			toe_out += 0.044
			knee += 0.019
		Carriage.GLIDE:
			early -= 0.16
			rise -= 0.106
			knee -= 0.014
	_arc[i] = Vector4(early,rise,-side*toe_out,knee)

func airborne(i: int, side: float, swing: float, lift: float, room: float, sampled_arc: float = -1.0) -> void:
	if not enabled or swing<=0.0 or lift<=0.004:
		recovery[i] = Vector4.ZERO
		return
	var form := _arc[i]
	var weight := smoothstep(0.004,0.032,lift)*room*(1.0-0.56*_focus)
	var arc := (sin(PI*swing) if sampled_arc<0.0 else sampled_arc)*weight
	var roll := form.x*(1.0-2.0*swing)
	# In a pivot the outside knee travels around the support side. The
	# inside boot stays low. A trained mover turns the free toe earlier.
	var outside := side*_bend
	var rise := lift*clampf(form.y+roll+0.105*outside,-0.30,0.27)*weight
	var point := clampf(form.z+_bend*(0.058+0.101*_control),-0.21,0.21)
	# Height in metres, toe yaw, heel roll bias and lateral knee opening.
	recovery[i] = Vector4(clampf(rise,-0.036,0.031),point*arc,0.54*roll*arc,(form.w+0.026*outside)*arc)

func settle_foot(i: int, lift: float, decay: float) -> void:
	# A stop can catch a raised toe. Settle with the existing heel instead
	# of popping back to the original pose or turning a planted boot.
	recovery[i] = recovery[i]*decay if lift>0.004 else Vector4.ZERO

func counter_turn(dt: float, phase: float, side: float, spin: float, brace: float, attention: float, sampled_travel: float = -1.0) -> void:
	if not enabled or dt<=0.0: return
	var loose := 1.0-_control
	var speed := _moving*smoothstep(0.03,0.55,_flow.length()) if sampled_travel<0.0 else sampled_travel
	var lag := 0.018+0.068*loose+0.034*(_rhythm-0.5)
	var swing := sin(TAU*(phase+0.068-lag))*side*speed
	var amplitude := 0.042+0.069*loose+0.023*_mix.x-0.011*_mix.z+0.017*_reserve
	if _carriage==Carriage.GLIDE: amplitude *= 0.78
	elif _carriage==Carriage.OPEN: amplitude *= 1.12
	# Precision shortens the follow-through. A quick reaction picks up the
	# current pivot earlier, including a change of heading without travel.
	var change := spin/7.5-_turn
	var bend := _turn+change*(0.14+0.65*_reaction)
	var corner := bend*(0.071+0.063*_mix.y+0.013*loose)
	var carry := swing*amplitude+corner+0.034*_rest_side*_mix.z
	if _stop<0.0:
		# Release off the last supporting side only while its existing
		# weight is decaying. No extra step or new clock on departure.
		carry -= _rest_side*(0.055+0.060*_mix.x)
	elif _braked:
		# One catch on the supporting leg, with a smaller return for a
		# less composed stop. No bobbing or alternating feet at rest.
		var catch_at := 0.066+0.065*loose+0.025*_mix.z
		var back := catch_at+0.11+0.101*loose
		var release := smoothstep(catch_at,back,_stop)
		var catch_weight := smoothstep(0.0,catch_at,_stop)-release
		var return_weight := release-smoothstep(back,back+0.17,_stop)
		carry += _side*((0.048+0.082*loose)*catch_weight-0.044*loose*return_weight)
	# On a real cue, square the shoulders instead of walking through it.
	# Defer to an existing weight transfer or low stance.
	var ready := side*(0.012+0.066*_control)*_focus*(1.0-0.4*speed)
	var engaged := smoothstep(0.06,0.72,attention)
	var freedom := (1.0-0.78*clampf(brace,0.0,1.0))*(1.0-engaged)
	var target := clampf(carry*(1.0-0.80*restraint)+ready,-0.157,0.157)
	var rate := lerpf(10.0,24.0,0.61*_reaction+0.39*_control)+11.0*engaged
	var follow := 1.0-exp(-rate*dt)
	_bend = lerpf(_bend,bend*(1.0-0.44*speed),follow)
	shoulder = lerpf(shoulder,target*freedom,follow)
