extends RefCounted

# A replay clock for an immutable, verified receipt. This does not move
# the approach, select opponents, or change any combat tick or result.
const Trail = preload("res://scripts/dm_view/trail.gd")
const Ledger = preload("res://scripts/dm_view/ledger.gd")

class Mark:
	var tick := 0
	var a := 0
	var b := 0
	var life_a := 0
	var life_b := 0
	var yaw := 0.0
	var facing := 0.0
	var first := 0.0
	var reveal := 0.0
	var down_span := 0.855
	var response := false
	var cut := false

var marks: Array[Mark] = []
var roles: Array[Mark] = []

func _init(s: Ledger.Receipt) -> void:
	var frames := s.path.frames
	roles.resize(s.roster.size())
	for i in s.codes.size():
		var m := Mark.new()
		m.a = s.codes[i]>>6
		m.b = (s.codes[i]>>1)&31
		m.tick = s.path.at[i]
		var at: Trail.Frame = frames[m.tick]
		var origin := at.pose[m.a]
		var delta := at.pose[m.b]-origin
		m.yaw = origin.y
		m.facing = atan2(delta.z,delta.x)
		m.life_a = at.states[m.a]>>Trail.GENERATION
		m.life_b = at.states[m.b]>>Trail.GENERATION
		var target: String = s.roster[m.b].id
		var first := m.tick
		# No preparing for a future opponent before this exact sighting.
		# If the other person won a surprise contact, their reaction
		# begins at the contact itself, not at an accelerated approach.
		var reserve := int(s.path.reply[i]) if i<s.path.reply.size() else 0
		m.response = reserve>0 and (s.path.pairs[i]>>5)!=m.a
		if not m.response and at.attention[m.a]==target:
			for j in range(m.tick-1,maxi(-1,m.tick-8),-1):
				var old: Trail.Frame = frames[j]
				if old.attention[m.a]!=target: break
				if old.states[m.a]>>Trail.GENERATION!=m.life_a or old.states[m.b]>>Trail.GENERATION!=m.life_b: break
				if (old.states[m.a]|old.states[m.b])&Trail.DOWN: break
				first = j
		m.first = first
		# The view replays the authoritative fire tick, rather than picking
		# a separate time at which the casualty is supposed to take effect.
		m.reveal = float(s.path.fired_at[i])
		m.cut = s.path.fired_at[i]<s.path.due_at[i]
		m.down_span = (s.path.return_at[i]-m.reveal)/Trail.HZ
		marks.append(m)
		roles[m.a] = m
		roles[m.b] = m

func turning(mark: Mark,time: float) -> float:
	# Leave a small interval with the real aim already lined up, not a
	# single shot frame that finishes the entire turn.
	return smoothstep(0.0,0.84,clampf((time-mark.first)/maxf(0.001,mark.reveal-mark.first),0.0,1.0))

func bridge(start: float,stop: float) -> float:
	# Large presentation deltas may cross a complete reaction. Keep
	# intermediate turns when affordable, carrying the visual budget.
	var goal := stop
	for m: Mark in marks:
		if m.cut or start>=m.reveal or stop<=m.first: continue
		var span := m.reveal-m.first
		if span<1.6: continue
		var checkpoint := m.first+0.72*span
		if start<checkpoint-0.09*span and goal>checkpoint+0.11*span: goal = checkpoint
		if m.response:
			checkpoint = m.first+0.37*span
			if start<checkpoint-0.09*span and goal>checkpoint+0.11*span: goal = checkpoint
	return goal
