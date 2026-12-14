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
	# Compare against every other person's entire swept box. Keep the
	# original gap even when an adjacent handoff or a new life begins.
	var swept: Array[Rect2] = []
	var tracked := {}
	for i in count:
		var p: Vector3 = frames[0].pose[i]
		var area := Rect2(p.x,p.z,0,0)
		var local: bool = receipt.roster[i].id=="you"
		for f: Trail.Frame in frames:
			var point := f.pose[i]
			area = area.expand(Vector2(point.x,point.z))
			# Stage also frames the other root in the local sighting.
			if local and i<f.attention.size() and not f.attention[i].is_empty():
				tracked[f.attention[i]] = true
		swept.append(area.grow(HALF_GAP))
	var peers: Array[Rect2] = []
	for i in count:
		# Camera anchor and event participants stay on the original
		# interpolation for the entire receipt.
		var id: String = receipt.roster[i].id
		if id=="you" or tracked.has(id) or beat.roles[i]: continue
		peers.clear()
		var box := swept[i]
		for j in count:
			if j!=i and box.intersects(swept[j]): peers.append(swept[j])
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
	# Slide over the settled receipt before any early exit. A blocked or
	# skipped knot breaks reuse independently for the path and yaw tangents.
	var b: Trail.Frame = frames[0]
	var c: Trail.Frame = frames[1]
	var q := b.pose[i]
	var r := c.pose[i]
	var bs := b.states[i]
	var cs := c.states[i]
	var open := _clear(q,r,peers)
	var path_tick := -1
	var yaw_tick := -1
	var last_leg := Vector2.ZERO
	var last_length := 0.0
	var last_yaw := 0.0
	var base := i*_knots
	for t in range(1,_knots-1):
		var a := b
		b = c
		c = frames[t+1]
		var p := q
		q = r
		r = c.pose[i]
		var prior := bs
		bs = cs
		cs = c.states[i]
		var previous := open
		open = _clear(q,r,peers)
		var mask := prior|bs|cs
		var edges := (prior^bs)|(bs^cs)
		if mask&Trail.DOWN or edges>>Trail.GENERATION: continue
		var now := base+t
		var left := _slopes[now-1]
		var right := _slopes[now]
		if previous and open:
			var u := last_leg if path_tick==t else Vector2(q.x-p.x,q.z-p.z)
			var v := Vector2(r.x-q.x,r.z-q.z)
			var x := last_length if path_tick==t else u.length()
			var y := v.length()
			path_tick = t+1
			last_leg = v
			last_length = y
			var carry := clampf(0.5+0.5*u.dot(v)/maxf(0.000001,x*y),0.0,1.0)
			left.y = _slope(x,y,carry,_speed_limit(x))
			right.x = _slope(y,x,carry,_speed_limit(y))
		# Never anticipate a new focus, sound or visual lock. A constant
		# heading remains constant, including at the -PI/PI seam.
		if (not (mask&Trail.FOCUS or edges&Trail.ALERT)
				and i<a.attention.size() and i<b.attention.size() and i<c.attention.size()
				and a.attention[i]==b.attention[i] and b.attention[i]==c.attention[i]):
			var incoming := last_yaw if yaw_tick==t else angle_difference(p.y,q.y)
			var outgoing := angle_difference(q.y,r.y)
			yaw_tick = t+1
			last_yaw = outgoing
			var turn := 1.0 if incoming*outgoing>0.0 else 0.0
			left.w = _slope(absf(incoming),absf(outgoing),turn,4.0*MAX_ARC)
			right.z = _slope(absf(outgoing),absf(incoming),turn,4.0*MAX_ARC)
		_slopes[now-1] = left
		_slopes[now] = right

func correction(i: int,tick: int,t: float) -> Vector2:
	var m := _slopes[i*_knots+tick]
	var weight := t*(1.0-t)
	return Vector2(weight*lerpf(m.x,-m.y,t),weight*lerpf(m.z,-m.w,t))
