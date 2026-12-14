extends RefCounted
## Pure presentation clock for a *finished* round. No input, random rolls or
## writes to the match. The longest clip fits inside main's 0.86 s round.
const DURATION := 0.84
const WARMUP := 3.2
const TRAVEL := 0.054
const END_OF_VOLLEY := 0.576
const AIRSHOT_SPAN := 0.118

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
var miss_pose := 0.0
var airshots: Array[Vector3] = [] # shooter, clip time, free-lane angle
var _air_floor := -1.0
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
	_air_floor = -1.0
	_plan_airshots()
	sample(0.0)


# Reserve decorative time only inside the existing clip. Keep the fixture
# and round outcome read-only. A true one-shot never adds a shot.
func _plan_airshots() -> void:
	airshots.clear()
	if winner not in [0,1] or shots<=1 or per_hit>=target_hp: return
	var rhythm := posmod(round_number*37+mode.hash(),96)
	var bend := -1.0 if rhythm%3!=0 else 0.72
	var before := -1
	if first>=0.163:
		before = posmod(round_number+(rhythm>>3),2)
		var at := maxf(0.041,first-lerpf(0.084,0.131,float(rhythm%7)/6.0))
		airshots.append(Vector3(float(before),at,bend))
	# Leave visible room for the original hit to land and for the next
	# confirmed muzzle pose. Don't squeeze a miss into a compact burst.
	if interval>=0.103 and (before<0 or rhythm%3!=0):
		var slot := posmod(rhythm>>2,mini(2,shots-1))
		var at := first+float(slot)*interval+maxf(TRAVEL+0.018,interval*0.52)
		if at<first+float(slot+1)*interval-0.026:
			var side := 1-before if before>=0 else posmod(rhythm>>1,2)
			airshots.append(Vector3(float(side),at,-1.0 if bend>0.0 else (0.66 if rhythm%5==0 else -0.78)))

func skip_airshots_through(point: float) -> void:
	_air_floor = maxf(_air_floor,point)

func airshot_phase(mark: Vector3) -> float:
	if mark.y<=_air_floor or time<mark.y: return -1.0
	return (time-mark.y)/AIRSHOT_SPAN


func sample(elapsed: float) -> void:
	time = elapsed
	pulse = 0.0
	stagger = 0.0
	reply_glint = 0.0
	reply_pose = 0.0
	miss_pose = 0.0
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
	# Air movement is sampled on the same display clock, not the impact
	# sequence below. A response can read as a feint without damaging anyone.
	for mark in airshots:
		var phase := airshot_phase(mark)
		if phase<0.0 or phase>=1.0: continue
		var pulse_now := _impulse(phase*AIRSHOT_SPAN,AIRSHOT_SPAN)
		if int(mark.x)==winner:
			miss_pose = maxf(miss_pose,pulse_now*0.68)
		else:
			reply_glint = maxf(reply_glint,pulse_now)
			reply_pose = maxf(reply_pose,pulse_now*0.68)
			flinch = maxf(flinch,_impulse(phase*AIRSHOT_SPAN-0.028,AIRSHOT_SPAN)*0.13)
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
