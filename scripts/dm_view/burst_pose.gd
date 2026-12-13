extends RefCounted

# Read-only ornament on ONE revealed contact. No new cues, markers,
# trajectory or gameplay events. All samples use Runner's existing age.
const Costume = preload("res://scripts/dm_view/costume.gd")
const SPAN := 0.245
var serial: int
var slot: String
var peer: String
var life: int
var joined: int
var start: float
var _early: float
var _late: float
var _height: float
var _finish: float
var _weight: float
var _width: float

static func supports(key: String) -> bool:
	# Unknown items must not inherit the generic costume's fallback.
	var item: Array = Costume.LOOK.get(key,[])
	return not item.is_empty() and item[0]=="RIFLE"

func _init(contact: Dictionary, age: float, identity: int, style: String, skills: Vector4, affinity: float) -> void:
	serial = contact.id
	slot = contact.weapon
	peer = contact.b
	life = contact.life_b
	joined = contact.b_join
	start = age
	# Keep the two shoulder accents inside the same short audio envelope.
	# Actor, outfit and contact vary the follow-through, never the result.
	var bits := (identity ^ slot.hash() ^ ((serial & 0x7fffffff)*0x45d9f3b)) & 0x7fffffff
	bits = ((bits ^ (bits>>16))*0x45d9f3b) & 0x7fffffff
	var timing := float(bits & 255)/255.0-0.5
	var lift := float((bits>>8) & 255)/255.0-0.5
	var poise := clampf(0.52*skills.w+0.29*skills.x+0.19*affinity,0.0,1.0)
	var low := str(contact.zone)=="LEGS"
	_early = 0.088+0.013*timing
	_late = 0.179+0.011*lift+(0.003 if low else 0.0)
	_weight = 0.19+0.06*timing+(0.04 if low else 0.0)
	_width = lerpf(0.056,0.042,poise)
	_height = 0.69-0.18*poise+0.10*lift
	_finish = 0.52-0.15*poise-0.12*lift
	match style:
		"TAP":
			_width *= 0.86
			_finish *= 0.74
		"FLICK":
			_early -= 0.005
			_height += 0.06
			_finish *= 0.82
		"SPRAY":
			_weight += 0.07
			_finish += 0.10
		"MOVEMENT":
			_early += 0.004
			_weight *= 0.76
			_finish += 0.06

static func _lobe(t: float, peak: float, width: float) -> float:
	return smoothstep(peak-0.81*width,peak,t)*(1.0-smoothstep(peak,peak+width,t))

# X only carries the upper pose. Y modulates the glow at the source.
# The original flash still owns the single streak and end sparkle.
func sample(age: float) -> Vector2:
	var t := age-start
	if t<0.0 or t>=SPAN: return Vector2.ZERO
	var first := _lobe(t,_early,_width)
	var last := _lobe(t,_late,_width)
	var hold := _weight*smoothstep(0.017,0.061,t)*(1.0-smoothstep(0.153,SPAN,t))
	var body := minf(1.0,hold+_height*first+_finish*last)
	var glow := maxf(1.0-smoothstep(0.0,0.037,t),maxf(0.85*first,0.68*last))
	return Vector2(body,glow)
