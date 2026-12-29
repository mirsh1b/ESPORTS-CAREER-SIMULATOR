## Separate cosmetic RNG. Keep the last take for each action across returns
## to the apartment, including mornings that spawn a new player.
extends RefCounted

enum Take { SPRING, SWING, DRIVE }
const SPEED := [1.32, 1.16, 1.24]
const ACCENT := [0.075, -0.055, 0.035]
static var _random := RandomNumberGenerator.new()
static var _last := {}
var take := Take.SPRING
var elapsed := 0.

func begin(action:String) -> void:
	var previous:int = _last.get(action, -1)
	var next := _random.randi_range(0, 2 if previous < 0 else 1)
	if previous >= 0 and next >= previous:
		next += 1
	_last[action] = next
	take = next as Take
	elapsed = 0.

## Warp the shared clock, including sounds and contacts. The polynomial
## changes the middle beat without shifting either endpoint.
func advance(delta:float, duration:float) -> float:
	elapsed += delta
	var u := minf(1., elapsed * float(SPEED[take]) / duration)
	return duration * (u + float(ACCENT[take]) * 4. * u * (1.-u) * (2.*u-1.))
