extends RefCounted

# A replay clock for one immutable, already verified receipt. This is not
# input to movement, matchmaking, scores, contact priority or power. A pair
# is disjoint for the whole receipt, so each actor has at most one mark.
const Trail = preload("res://scripts/dm_view/trail.gd")
const Ledger = preload("res://scripts/dm_view/ledger.gd")

class Mark:
	var tick := 0
	var a := 0
	var b := 0
	var life_a := 0
	var life_b := 0
	var facing := 0.0
	var first := 0.0
	var arrive := 0.0
	var reveal := 0.0
	var down_span := 0.855
	var reserve := 0.0
	var reverse := false

var marks: Array[Mark] = []
var roles: Array[Mark] = []
var _by_id := {}
var _timing: Array[Mark] = []
var _retimed_marks: Array[Mark] = []

func _init(s: Ledger.Receipt) -> void:
	var frames := s.path.frames
	var length := float(frames.size()-1)
	roles.resize(s.roster.size())
	_timing.resize(s.roster.size())
	for id in s.roster.size(): _by_id[s.roster[id].id] = id
	var latest := 0.0
	for i in s.codes.size():
		var m := Mark.new()
		m.a = s.codes[i]>>6
		m.b = (s.codes[i]>>1)&31
		m.tick = s.path.at[i]
		var at: Trail.Frame = frames[m.tick]
		var origin := at.pose[m.a]
		var delta := at.pose[m.b]-origin
		m.facing = atan2(delta.z,delta.x)
		m.life_a = at.states[m.a]>>Trail.GENERATION
		m.life_b = at.states[m.b]>>Trail.GENERATION
		# A turn may begin at a real, uninterrupted prior sighting of
		# this exact person. A surprise reverse winner gets no foreknowledge:
		# finish the sampled approach, then turn at the contact point.
		var first := m.tick
		for j in range(m.tick-1,maxi(-1,m.tick-8),-1):
			var old: Trail.Frame = frames[j]
			if old.attention.size()<=m.a or old.attention[m.a]!=s.roster[m.b].id: break
			if old.states[m.a]>>Trail.GENERATION!=m.life_a or old.states[m.b]>>Trail.GENERATION!=m.life_b: break
			if (old.states[m.a]|old.states[m.b])&Trail.DOWN: break
			first = j
		var deviation := absf(angle_difference(origin.y,m.facing))
		m.reverse = deviation>1.22
		var dex := clampf(float(s.roster[m.a].get("dexterity",0.5)),0.0,1.0)
		var seconds := lerpf(0.167,0.102,dex)+deviation/lerpf(7.6,11.8,dex)
		m.first = first
		# Never spend most of a short down interval on preparation.
		# This shifts pixels only; the original return tick stays fixed.
		m.reserve = minf(3.9,maxf(0.0,first+seconds*Trail.HZ-m.tick))
		m.reveal = m.tick+m.reserve
		# Preserve receipt order, including simultaneous contacts.
		latest = maxf(latest,m.reveal)
		m.reveal = latest
		marks.append(m)
		roles[m.a] = m
		roles[m.b] = m
	# Fit preparation in this slice. Only members of a late pair ease in
	# slightly faster; unrelated actors keep moving. Never publish a score
	# before its recorded tick, or postpone it past the end of the slice.
	var fit := length/maxf(1.0,maxf(length,latest))
	for i in range(marks.size()-1,-1,-1):
		var m := marks[i]
		var reveal := maxf(m.tick,minf(length,m.reveal*fit))
		if i+1<marks.size() and m.tick==marks[i+1].tick:
			reveal = marks[i+1].reveal
		m.arrive = minf(m.tick,reveal-m.reserve*fit)
		m.arrive = maxf(m.tick*fit,m.arrive)
		m.first *= m.arrive/float(m.tick)
		m.reveal = reveal
		if i<s.path.return_at.size():
			m.down_span = (s.path.return_at[i]-reveal)/Trail.HZ
		if m.arrive<m.tick-0.0001:
			m.arrive = m.tick*fit
			m.first = minf(m.first,m.arrive)
			_timing[m.a] = m
			_timing[m.b] = m
			_retimed_marks.append(m)
	if fit<0.99999: _preserve_separation(frames)

# An accelerated final approach may otherwise overtake an unrelated person
# sharing the same doorway. Only neighbouring paths which could *actually*
# overlap need to share a clock. Geometry and step sounds keep the same phase.
func _preserve_separation(frames: Array) -> void:
	var bounds: Array[Rect2] = []
	for i in _timing.size():
		var at: Vector3 = frames[0].pose[i]
		var area := Rect2(at.x,at.z,0,0)
		for f: Trail.Frame in frames:
			area = area.expand(Vector2(f.pose[i].x,f.pose[i].z))
		bounds.append(area.grow(0.44))
	# Later marks have the same maximum catch-up rate, for a longer
	# interval. Process them first. An ID enters a mark's frontier once.
	for j in range(marks.size()-1,-1,-1):
		var m := marks[j]
		if _timing[m.a]!=m: continue
		var queue: Array[int] = [m.a,m.b]
		var head := 0
		while head<queue.size():
			var a := queue[head]
			head += 1
			for b in _timing.size():
				var n := _timing[b]
				if m==n or (n and n.tick>=m.tick): continue
				if not bounds[a].intersects(bounds[b]) or not _crosses(frames,m,n,a,b): continue
				if roles[b]:
					for k in [roles[b].a,roles[b].b]:
						_timing[k] = m
						queue.append(k)
				else:
					_timing[b] = m
					queue.append(b)

func _crosses(frames: Array,m: Mark,n: Mark,a: int,b: int) -> bool:
	var start := Vector2.ZERO
	var life_a := -1
	var life_b := -1
	for half in range(m.tick*2+1):
		var time := half*0.5
		var t1 := _sample(m,time)
		var t2 := _sample(n,time)
		var i := floori(t1)
		var j := floori(t2)
		var first: Trail.Frame = frames[i]
		var second: Trail.Frame = frames[j]
		var now_a := first.states[a]>>Trail.GENERATION
		var now_b := second.states[b]>>Trail.GENERATION
		var p := first.pose[a]
		var q := second.pose[b]
		if i+1<frames.size() and frames[i+1].states[a]>>Trail.GENERATION==now_a:
			p = p.lerp(frames[i+1].pose[a],t1-i)
		if j+1<frames.size() and frames[j+1].states[b]>>Trail.GENERATION==now_b:
			q = q.lerp(frames[j+1].pose[b],t2-j)
		var end := Vector2(p.x-q.x,p.z-q.z)
		if life_a==now_a and life_b==now_b:
			var nearest := start if start.is_equal_approx(end) else Geometry2D.get_closest_point_to_segment(Vector2.ZERO,start,end)
			if nearest.length_squared()<0.658: return true
		start = end
		life_a = now_a
		life_b = now_b
	return false

# When an accelerated render frame would skip an entire large reaction,
# retain two readable phases, not an instantaneous backwards silhouette.
# Carry the unused presentation budget; this never edits an event time.
func bridge(start: float,stop: float) -> float:
	var goal := stop
	for m: Mark in marks:
		if not m.reverse or start>=m.reveal or stop<=m.first: continue
		var span := m.reveal-m.first
		for fraction: float in [0.351,0.621]:
			var frame := m.first+fraction*span
			if start<frame-0.087*span and goal>frame+0.105*span: goal = frame
	return goal

func sample(index: int,time: float) -> float:
	return _sample(_timing[index],time)

func _sample(mark: Mark,time: float) -> float:
	if not mark: return time
	if time>=mark.arrive: return maxf(mark.tick,time)
	return time*mark.tick/maxf(mark.arrive,0.001)

# Every entry in _timing is null (the unmodified clock) or one of these
# marks, including neighbours assigned by _preserve_separation. No sample
# can reach a later integer tick. The exact per-actor check stays in heard().
func audible_through(end: float) -> int:
	var latest := end
	for m: Mark in _retimed_marks:
		latest = maxf(latest, _sample(m,end))
	return floori(latest)

func heard(id: String,tick: int,begin: float,end: float) -> bool:
	var index := int(_by_id.get(id,-1))
	return index>=0 and sample(index,begin)<tick and sample(index,end)>=tick
