extends RefCounted

# A receipt is already settled. Re-time only the pixels BETWEEN its 10 Hz
# knots, never their positions, ticks, flags, sound cues or route ownership.
# One pair of slopes for distance and another for the shortest yaw arc.
const Trail = preload("res://scripts/dm_view/trail.gd")
const Ledger = preload("res://scripts/dm_view/ledger.gd")
const Beat = preload("res://scripts/dm_view/beat.gd")
const HALF_GAP := 0.425
const MAX_SHIFT := 0.030 # metres along the original segment
const MAX_ARC := 0.040 # radians
const MAX_STEP := 4.6/Trail.HZ # the presentation velocity cap in Space._follow

var _knots := 0
var _slopes := PackedVector4Array()

func _init(receipt: Ledger.Receipt, beat: Beat) -> void:
	var frames := receipt.path.frames
	var count := receipt.roster.size()
	_knots = frames.size()
	_slopes.resize(count*_knots)
	_slopes.fill(Vector4.ZERO)
	if _knots<3: return
	# Compare against every other person's entire swept box. This is
	# conservative even if Beat accelerates a neighbour or a life changes.
	var swept: Array[Rect2] = []
	var tracked := {}
	for i in count:
		var p: Vector3 = frames[0].pose[i]
		var area := Rect2(p.x,p.z,0,0)
		var local: bool = receipt.roster[i].id=="you"
		for f: Trail.Frame in frames:
			area = area.expand(Vector2(f.pose[i].x,f.pose[i].z))
			# Stage also frames the other root in the local sighting.
			if local and i<f.attention.size() and not f.attention[i].is_empty():
				tracked[f.attention[i]] = true
		swept.append(area.grow(HALF_GAP))
	var peers: Array[Rect2] = []
	for i in count:
		# Camera anchor, event participants and shared catch-up clocks
		# stay on the original interpolation for this entire receipt.
		var id: String = receipt.roster[i].id
		if id=="you" or tracked.has(id) or beat.roles[i]: continue
		# Probe before tick one; a first-tick catch-up is already over at 1.0.
		if beat.sample(i,0.5)!=0.5: continue
		peers.clear()
		for j in count:
			if j!=i and swept[i].intersects(swept[j]): peers.append(swept[j])
		_prepare(frames,i,peers)

static func _clear(p: Vector3,q: Vector3,peers: Array[Rect2]) -> bool:
	if peers.is_empty(): return true
	var leg := Rect2(p.x,p.z,q.x-p.x,q.z-p.z).abs().grow(HALF_GAP)
	for area in peers:
		if area.intersects(leg): return false
	return true

# Relative endpoint tangent minus one. The harmonic mean eases unequal
# speeds together, with less carry through a bend and none on a reversal.
# Slopes in [0,1.4] keep the cubic monotone. The correction contains a
# t*(1-t) factor <= 1/4, so a fourfold limit bounds the actual excursion.
static func _slope(length: float,adjacent: float,alignment: float,limit: float) -> float:
	if length<=0.0001: return 0.0
	var slope := minf(1.4,2.0*adjacent*alignment/(length+adjacent))
	return clampf(slope-1.0,-limit/length,limit/length)

static func _speed_limit(length: float) -> float:
	return clampf(MAX_STEP-length,0.0,4.0*MAX_SHIFT)

func _prepare(frames: Array,i: int,peers: Array[Rect2]) -> void:
	var open := _clear(frames[0].pose[i],frames[1].pose[i],peers)
	for t in range(1,_knots-1):
		var a: Trail.Frame = frames[t-1]
		var b: Trail.Frame = frames[t]
		var c: Trail.Frame = frames[t+1]
		var previous := open
		open = _clear(b.pose[i],c.pose[i],peers)
		var mask := a.states[i]|b.states[i]|c.states[i]
		var edges := (a.states[i]^b.states[i])|(b.states[i]^c.states[i])
		if mask&Trail.DOWN or edges>>Trail.GENERATION: continue
		var now := i*_knots+t
		var left := _slopes[now-1]
		var right := _slopes[now]
		if previous and open:
			var u := Vector2(b.pose[i].x-a.pose[i].x,b.pose[i].z-a.pose[i].z)
			var v := Vector2(c.pose[i].x-b.pose[i].x,c.pose[i].z-b.pose[i].z)
			var x := u.length()
			var y := v.length()
			var carry := clampf(0.5+0.5*u.dot(v)/maxf(0.000001,x*y),0.0,1.0)
			left.y = _slope(x,y,carry,_speed_limit(x))
			right.x = _slope(y,x,carry,_speed_limit(y))
		# Never anticipate a new focus, sound or visual lock. A constant
		# heading remains constant, including at the -PI/PI seam.
		if (not (mask&Trail.FOCUS or edges&Trail.ALERT)
				and i<a.attention.size() and i<b.attention.size() and i<c.attention.size()
				and a.attention[i]==b.attention[i] and b.attention[i]==c.attention[i]):
			var incoming := angle_difference(a.pose[i].y,b.pose[i].y)
			var outgoing := angle_difference(b.pose[i].y,c.pose[i].y)
			var turn := 1.0 if incoming*outgoing>0.0 else 0.0
			left.w = _slope(absf(incoming),absf(outgoing),turn,4.0*MAX_ARC)
			right.z = _slope(absf(outgoing),absf(incoming),turn,4.0*MAX_ARC)
		_slopes[now-1] = left
		_slopes[now] = right

func correction(i: int,tick: int,t: float) -> Vector2:
	var m := _slopes[i*_knots+tick]
	var weight := t*(1.0-t)
	return Vector2(weight*lerpf(m.x,-m.y,t),weight*lerpf(m.z,-m.w,t))
