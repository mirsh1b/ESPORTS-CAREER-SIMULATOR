extends RefCounted

# A single knee bend on the existing runner clock. No actor lookup, combat
# state, new event or timer. Depth is the same normalized input as Gesture.w.
var _start := -1.0
var _ready_at := 0.0
var _entry := 0.0
var _depth := 0.0
var _settled := 0.0
var _release := 0.0
var _end := 0.0

func reset() -> void:
	_start = -1.0
	_ready_at = 0.0

# Only a visible, confirmed contact can start a new bend. A prepared low
# pose follows through; upright poses vary instead of dipping on every cue.
func confirm(age: float, identity: int, serial: int, prepared: float, movement: float, reaction: float) -> void:
	if age<_ready_at: return
	var poise := smoothstep(0.20,0.80,0.60*movement+0.40*reaction)
	# Reproducible phrasing from the same public identity and contact ordinal.
	var bits := (identity ^ ((serial & 0x7fffffff)*0x1e35a7bd)) & 0x7fffffff
	bits = ((bits ^ (bits>>16))*0x45d9f3b) & 0x7fffffff
	var choice := float(bits & 255)/255.0
	if prepared<0.52 and choice>=lerpf(0.06,0.42,poise): return
	var weight := float((bits>>8) & 255)/255.0
	var rhythm := float((bits>>16) & 255)/255.0
	_start = age
	_entry = clampf(prepared,0.0,1.0)
	_depth = maxf(_entry,lerpf(0.43,0.95,poise)+0.09*(weight-0.5))
	# Less distance to settle if preparation already lowered the pelvis.
	# Hold through one short accent, then let stride take over smoothly.
	_settled = lerpf(0.142,0.087,poise)*(1.0-0.36*_entry)
	_release = _settled+lerpf(0.035,0.116,poise)+0.024*rhythm
	_end = _release+lerpf(0.173,0.138,poise)
	_ready_at = age+1.25+0.65*rhythm

func sample(age: float) -> float:
	var t := age-_start
	if _start<0.0 or t<0.0 or t>=_end: return 0.0
	var lower := lerpf(_entry,_depth,smoothstep(0.0,_settled,t))
	return lower*(1.0-smoothstep(_release,_end,t))
