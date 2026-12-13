extends RefCounted

# A sample of a confirmed visual cue, not another stream of combat events.
# X: lift, Y: shoulder motion only, Z: lateral weight, W: lowering. Space
# owns visibility and facing. The single final accent stays with Runner.fired.
# The same actor and timeline position must give the same pose after a pause.
static func _mix(value: int) -> int:
	var x := value & 0x7fffffff
	x = ((x ^ (x>>16))*0x45d9f3b) & 0x7fffffff
	x = ((x ^ (x>>16))*0x45d9f3b) & 0x7fffffff
	return x ^ (x>>16)

static func _unit(bits: int, shift: int) -> float:
	return float((bits>>shift)&255)/255.0

static func _accent(t: float, peak: float, width: float) -> float:
	return smoothstep(peak-width*0.68,peak,t)*(1.0-smoothstep(peak,peak+width,t))

# Readable silhouettes: a held pose, one small adjustment, a pair, or a
# continuous rolling phrase. A short preparation never squeezes in all the
# peaks. Neither the number nor the timing of these curves represents shots.
static func _shoulders(beats: int, duration: float, raised_at: float, until: float, lift: float, steadiness: float, swing: float) -> float:
	if beats==0 or lift<=0.72 or until<=0.028: return 0.0
	var window := duration*(1.08-raised_at)-0.028
	if window<=0.046: return 0.0
	var t := 1.0-(until-0.028)/window
	if t<=0.0 or t>=1.0: return 0.0
	if window<0.13: beats=mini(beats,2)
	if window<0.085: beats=1
	var amount := 0.0
	match beats:
		1:
			amount=0.36*_accent(t,0.42+0.12*swing,0.35)
		2:
			amount=0.48*_accent(t,0.22+0.07*swing,0.25)
			amount+=(0.28+0.16*swing)*_accent(t,0.72-0.05*swing,0.26)
		_:
			amount=0.12*smoothstep(0.0,0.24,t)*(1.0-smoothstep(0.72,1.0,t))
			amount+=0.36*_accent(t,0.16+0.04*swing,0.22)
			amount+=0.29*_accent(t,0.45+0.06*swing,0.22)
			amount+=0.33*_accent(t,0.78-0.04*swing,0.21)
	return minf(0.55,amount*lerpf(1.09,0.70,steadiness))*smoothstep(0.72,0.98,lift)

# Keep the original argument list valid. Do not telegraph the result:
# the future impact zone, headshot flag and winner never shape anticipation.
static func cue(style: String, weapon: String, serial: int, code: int, precision: float, _zone: String, until: float,
		skill: Vector4=Vector4(0.5,0.5,0.5,0.5), affinity: float=0.5, footwork: float=0.5) -> Vector4:
	if until<0.0 or until>=0.817: return Vector4.ZERO
	# Identity persists across loadout changes. The selected cosmetic and
	# event ordinal vary the phrase without touching the simulation RNG.
	var person := _mix(code ^ 0x197e2bf)
	var phrase := _mix(person ^ weapon.hash() ^ ((serial & 0x7fffffff)*0x1e35a7bd))
	var accent := _mix(phrase ^ 0x5ca143)
	var habit := _unit(person,0)
	var rhythm := _unit(person,8)
	var carriage := _unit(person,16)
	var pace := _unit(phrase,0)
	var roll := _unit(phrase,8)
	var choice := _unit(phrase,16)
	var swing := _unit(accent,0)
	var side := -1.0 if (code & 2) else 1.0
	if ((phrase>>24)&3)==0: side = -side

	# Independent axes: quick to react need not mean precise, steady or
	# mobile. Skill distributions overlap; posture is a preference, not a rank.
	var aim := clampf(skill.x,0.0,1.0)
	var reaction := clampf(skill.y,0.0,1.0)
	var placement := clampf(skill.z,0.0,1.0)
	var sustained := clampf(skill.w,0.0,1.0)
	var movement := clampf(footwork,0.0,1.0)
	var fit := clampf(affinity,0.0,1.0)
	var duration := 0.217+0.231*reaction+0.065*clampf(precision,0.0,1.0)
	duration+=0.084*(rhythm-0.5)+0.089*(pace-0.5)+0.040*(fit-0.5)
	var start := 0.075+0.103*(1.0-reaction)+0.049*(swing-0.5)
	var raised_at := 0.481+0.179*(1.0-placement)+0.063*(1.0-aim)+0.055*(pace-0.5)
	var reach := 0.36+0.21*carriage+0.083*roll
	var recover := 0.36+0.26*movement+0.19*swing
	var low_threshold := 0.61
	var energy := 0.35*habit+0.65*choice+0.22*(sustained-0.5*(aim+placement))
	var beats := 0 if energy<0.25 else (1 if energy<0.52 else (2 if energy<0.81 else 3))
	match style:
		"TAP":
			# Clean held line. Only the authoritative event punctuates it.
			beats=0
			reach=0.11+0.10*carriage
			raised_at-=0.055
			low_threshold=0.81
		"FLICK":
			# Late lift and a single counter-lean through neutral.
			duration-=0.036
			start+=0.109
			raised_at+=0.078
			beats=0 if energy<0.52 else 1
			reach=0.44+0.26*carriage
			recover=1.04+0.18*roll
			low_threshold=0.74
		"SPRAY":
			duration+=0.071
			raised_at-=0.069
			beats=2 if energy<0.44 else 3
			reach=0.25+0.16*carriage
			recover*=0.69
			low_threshold=0.30
		"MOVEMENT":
			duration+=0.047
			beats=0 if energy<0.23 else (1 if energy<0.69 else 2)
			reach=0.75+0.23*carriage
			recover=0.95 if roll>0.71 else 0.46+0.45*movement
			low_threshold=0.68
	duration=clampf(duration,0.214,0.71)
	if until>=duration: return Vector4.ZERO
	var t := 1.0-until/duration

	# One small settling correction, not frame noise. Even the latest pose
	# reaches full alignment before the actual cue and has a quiet final gap.
	var lift := smoothstep(start,raised_at,t)
	var correction := (0.157*(1.0-aim)+0.055*(1.0-placement))*(0.62+0.46*swing)
	lift*=1.0-correction*_accent(t,0.689+0.039*roll,0.142)
	var steady := 0.58*sustained+0.24*aim+0.18*fit
	var shoulders := _shoulders(beats,duration,raised_at,until,lift,steady,swing)

	# A brief encounter can lean but must not ask Stride for a foot pickup:
	# even with Runner's trim, 0.208 stays below the 0.245 brace threshold.
	# Longer cues have one weight transfer, hold and return. The small
	# counter-lean never reaches a second pickup on the opposite side.
	var room_in_time := smoothstep(0.350,0.470,duration)
	reach=lerpf(minf(0.208,reach),reach,room_in_time)
	var transfer := 0.394+0.082*(1.0-movement)+0.031*pace
	var settle := smoothstep(0.691+0.048*carriage,0.987,t)
	var sway := side*reach*(smoothstep(0.034,transfer,t)-recover*settle)
	var posture := 0.38*carriage+0.62*_unit(accent,8)+0.112*(sustained-placement)
	var low := smoothstep(low_threshold-0.087,low_threshold+0.087,posture)
	var depth := lerpf(0.060+0.137*habit,0.746+0.221*roll,low)
	var lower := smoothstep(0.085+0.086*swing,0.571+0.186*(1.0-movement),t)
	var crouch := depth*lower*(1.0-0.067*settle)*lerpf(0.63,1.0,smoothstep(0.225,0.398,duration))
	return Vector4(lift,shoulders,clampf(sway,-1.0,1.0),crouch)
