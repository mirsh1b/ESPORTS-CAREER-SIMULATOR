extends RefCounted
## Pure presentation clock for a *finished* round. No input, random rolls or
## writes to the match. The longest clip fits inside main's 0.86 s round.
const DURATION := 0.84
const WARMUP := 3.2
const TRAVEL := 0.054
const END_OF_VOLLEY := 0.576

var round_number := 0
var winner := -1
var zone := "BODY"
var mode := ""
var target_hp := 100
var shots := 1
var per_hit := 0
var reaction_ms := 0
var first := 0.0
var interval := 0.0
var swapped := false

var time := 0.0
var landed := 0
var last_impact := 0.0
var damage := 0
var latest_damage := 0
var approach := 0.0
var pulse := 0.0
var stagger := 0.0
# Staging only. No opposing hit ever enters the event, health or score.
var reply_glint := 0.0
var reply_pose := 0.0
var flinch := 0.0
var drop := 0.0
var relax := 0.0


static func effective_damage(hp: int, amount: int, hits: int) -> int:
	return mini(maxi(0, hp), maxi(0, amount) * maxi(0, hits))


static func effective_hit_damage(hp: int, amount: int, hits: int) -> int:
	if hits <= 0:
		return 0
	return effective_damage(hp, amount, hits) - effective_damage(hp, amount, hits - 1)


func begin(event: Dictionary, weapon: String) -> void:
	round_number = int(event.get("round", 0))
	swapped = round_number > 12
	winner = int(event.get("winner", -1))
	zone = str(event.get("zone", "BODY"))
	mode = weapon
	target_hp = maxi(1, int(event.get("target_hp", 100)))
	shots = maxi(1, int(event.get("shots", 1)))
	per_hit = maxi(1, int(event.get("damage_per_shot", ceili(float(target_hp) / shots))))
	reaction_ms = maxi(0, int(event.get("reaction_ms", 0)))
	# Preserve the recorded reaction, then distribute even a five-hit sequence
	# before the landing deadline. Positions derive from absolute clip time.
	first = minf(reaction_ms * 0.001, END_OF_VOLLEY - TRAVEL)
	interval = minf(0.181, (END_OF_VOLLEY - TRAVEL - first) / maxi(1, shots - 1))
	sample(0.0)


func sample(elapsed: float) -> void:
	time = elapsed
	pulse = 0.0
	stagger = 0.0
	reply_glint = 0.0
	reply_pose = 0.0
	flinch = 0.0
	landed = 0
	last_impact = 0.0
	if winner not in [0, 1]:
		latest_damage = 0
		damage = 0
		drop = 0.0
		approach = 0.0
		relax = 0.81 - 0.55 * smoothstep(0.45, 2.85, time)
		return
	# A brief counter-gesture is possible only between distinct impacts.
	if shots > 1 and per_hit < target_hp and interval > 0.045:
		var age_reply := time - first - 0.515 * interval
		var span := minf(0.097, interval)
		reply_glint = _impulse(age_reply, span * 0.83)
		reply_pose = _impulse(age_reply, span) * 0.68
		flinch = _impulse(age_reply - span * 0.41, span) * 0.49
	for i in shots:
		var age := time - first - i * interval
		if age < 0:
			break
		pulse = maxf(pulse, _impulse(age, 0.103))
		if age >= TRAVEL:
			landed += 1
			last_impact = first + i * interval + TRAVEL
			stagger = maxf(stagger, _impulse(age - TRAVEL, 0.138))
	damage = effective_damage(target_hp, per_hit, landed)
	latest_damage = effective_hit_damage(target_hp, per_hit, landed)
	var since := time - last_impact
	drop = clampf((since - 0.008) / 0.248, 0.0, 1.0) if damage >= target_hp else 0.0
	relax = smoothstep(0.081, 0.251, since) if landed == shots else 0.0
	approach = smoothstep(0.0, maxf(0.12, first), time) * (1.0 - relax)


static func _impulse(age: float, length: float) -> float:
	return smoothstep(0.0, 0.025, age) * (1.0 - smoothstep(0.025, length, age))
