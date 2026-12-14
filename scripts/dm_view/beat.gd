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
	var length := float(frames.size()-1)
	roles.resize(s.roster.size())
	var latest := 0.0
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
		var span := 0.0
		if m.response:
			var deviation := absf(angle_difference(m.yaw,m.facing))
			var dex := clampf(float(s.roster[m.a].get("dexterity",0.5)),0.0,1.0)
			var seconds := lerpf(Trail.REPLY_DELAY,0.079,dex)+deviation/lerpf(Trail.REPLY_RATE,12.4,dex)
			span = minf(float(reserve),seconds*Trail.HZ)
		elif at.attention[m.a]==target:
			for j in range(m.tick-1,maxi(-1,m.tick-8),-1):
				var old: Trail.Frame = frames[j]
				if old.attention[m.a]!=target: break
				if old.states[m.a]>>Trail.GENERATION!=m.life_a or old.states[m.b]>>Trail.GENERATION!=m.life_b: break
				if (old.states[m.a]|old.states[m.b])&Trail.DOWN: break
				first = j
		m.first = first
		# Ending a session can seal a partial packet before the promised
		# turn can be seen. Show the authoritative fall without a false shot.
		m.cut = m.tick+span>length
		m.reveal = minf(length,maxf(latest,m.tick+span))
		latest = m.reveal
		if i<s.path.return_at.size(): m.down_span = (s.path.return_at[i]-m.reveal)/Trail.HZ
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
