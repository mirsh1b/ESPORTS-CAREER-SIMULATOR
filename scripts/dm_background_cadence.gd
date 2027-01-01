extends RefCounted

# Aggregate NPC-server encounter rate, in GAME seconds. This is a population
# estimate, not the live arena's minimum delay and not a per-player kill target.
# No viewport, real clock, physics loop, world RNG, or unoccupied seats.
const FRACTION := "dm_pair_carry"
const WINDOW_KEY := "dm_contact_window"
const SCALE := 1000000 # integer millionths of a pair; JSON-safe
const SIGHT := 15.6
const WALK_SPEED := 3.742 + 6.0*0.065
const TURN := (PI*0.5)/5.34
const BEND := 0.43
const SIGHTING := 0.52
const RESPAWN_LOSS := 0.85*0.5

static func seconds_per_contact(n: int, total_weight: float) -> float:
	# Same crowd curve, average search jitter and tempo response as the
	# live route. The existing weights include style, loadout and focus.
	var density := clampf((n-4.0)/16.0,0.0,1.0)
	var tempo := clampf(sqrt(total_weight/n),0.73,1.21)
	var recovery := (lerpf(3.12,2.52,density)+8.0*0.074)/tempo
	# The street network opens roughly 3 districts at five, 9 at twenty.
	# Scale search distance with the square root of area per available
	# opponent. Smooth district transitions: adding one person shouldn't
	# abruptly lower the entire server's rate.
	var districts := clampf(3.0+(n-5)*0.4,2.0,9.0)
	var spacing := sqrt((districts/9.0)*(19.0/(n-1)))
	# Conservative allowance for one sight-length of travel, a quarter
	# turn, a bend, obtaining clear sight and lost movement on a respawn
	# (one of two participants). Overlap varies in live play. At 20 and
	# weight 1 this estimates ~8.56 s, close to the old full-server mean.
	return recovery + SIGHT/WALK_SPEED*spacing + TURN + BEND + SIGHTING + RESPAWN_LOSS

# Quote only. The coordinator publishes the remainder alongside the actual
# outcomes once, so preparing, deferring or retrying a worker consumes none.
static func remainder(server: Dictionary) -> int:
	var raw: Variant = server.get(FRACTION,0)
	if (raw is int or raw is float) and float(raw)>=0.0 and float(raw)<SCALE:
		return int(raw)
	return 0

static func rate_per_minute(n: int,total_weight: float) -> int:
	if n<2: return 0
	# Two participants per contact, one actual kill. Round only the rate,
	# never the slice: at constant inputs 15×1, 5×3 and 1×15 agree exactly.
	return roundi(SCALE*30.0*n/seconds_per_contact(n,total_weight))

static func budget(server: Dictionary,n: int,total_weight: float,minutes: int) -> Vector2i:
	var carry := remainder(server)
	if minutes<=0 or n<2: return Vector2i(0,carry)
	var units := carry+minutes*rate_per_minute(n,total_weight)
	return Vector2i(floori(float(units)/SCALE),units%SCALE)

# Ordered take, not a balance. Only the coordinator writes this optional
# save field. Reject stale or malformed windows rather than minting time for
# a new roster. The caller either closes it once or extends it in place.
static func take_window(server: Dictionary,until: int,width: int) -> Dictionary:
	if not server.has(WINDOW_KEY): return {}
	var saved: Variant = server[WINDOW_KEY]
	server.erase(WINDOW_KEY)
	if not saved is Dictionary or not saved.get("contacts") is Dictionary: return {}
	var start: Variant = saved.get("start")
	if not (start is int or start is float) or not is_finite(float(start)): return {}
	if saved.get("end")!=until or float(start)<0 or float(start)>=until: return {}
	if float(start)<until-1-posmod(until-1,width) or float(start)!=floorf(float(start)): return {}
	return saved
