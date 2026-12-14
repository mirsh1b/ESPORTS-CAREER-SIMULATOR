extends RefCounted

# A receipt gives us one outcome, not a per-shot history. Dress the existing
# shoulder motion only. Never extend it, hold a reference between frames or
# use the winner, zone or headshot to decide which side shows a glint.
const Runner = preload("res://scripts/dm_view/runner.gd")
const Flow = preload("res://scripts/dm_view/timeline.gd")
const Stage = preload("res://scripts/dm_view/stage.gd")
const Layout = preload("res://scripts/dm_view/layout.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const MIN_WARM := 0.013

static func _current(actor: Runner, flow: Flow, joined: int, life: int) -> bool:
	if not actor.visible or actor.falling or actor.life!=life or actor.since!=joined: return false
	if not flow.pose.has(actor.uid) or not flow.people.has(actor.uid) or flow.people[actor.uid].joined!=joined: return false
	var flags := int(flow.pose[actor.uid].w)
	return (flags&Trail.DOWN)==0 and (flags>>Trail.GENERATION)==life

static func _window(actor: Runner, peer: Runner, flow: Flow, pending: Array) -> float:
	for pair: Dictionary in pending:
		var first: bool = pair.a==actor.uid
		if not ((first and pair.b==peer.uid) or (pair.b==actor.uid and pair.a==peer.uid)): continue
		if not _current(actor if first else peer,flow,pair.a_join,pair.life_a): continue
		if not _current(peer if first else actor,flow,pair.b_join,pair.life_b): continue
		return float(pair.until)
	return 0.0

# XYZ is the free end of a short decorative dash; W is source light only.
static func sample(actor: Runner, stage: Stage, flow: Flow, pending: Array) -> Vector4:
	if actor.readiness<=0.72: return Vector4.ZERO
	# A footfall, an alert or an incoming surprise is not a sighting.
	var target: String = flow.attention.get(actor.uid,"")
	if target.is_empty() or target==actor.uid: return Vector4.ZERO
	var peer: Runner = stage.crowd.players.get(target)
	if not is_instance_valid(peer): return Vector4.ZERO
	var until := _window(actor,peer,flow,pending)
	var glow := 0.76*smoothstep(MIN_WARM,0.17,actor.warm)*smoothstep(0.036,0.069,until)
	if glow<0.09 or actor.costume.weapon_id!=flow.people[actor.uid].weapon: return Vector4.ZERO
	var lens := stage.camera
	var source := actor.to_global(actor.tip)
	var centre := peer.to_global(peer.target)
	var line := centre-source
	if line.length_squared()<1.44 or not lens.is_position_in_frustum(source) or lens.is_position_behind(centre): return Vector4.ZERO
	if actor.global_basis.x.dot(actor.global_position.direction_to(peer.global_position))<0.94: return Vector4.ZERO
	# Stop well short of the other silhouette, even in a close pass. The
	# animated socket, not a stale route point, owns the origin and axis.
	var side := 1.0 if (actor.code+actor.life)%2 else -1.0
	var axis := (line.normalized()+line.cross(Vector3.UP).normalized()*side*0.115).normalized()
	if actor.marker.global_basis.x.dot(axis)<0.96: return Vector4.ZERO
	var end := source+axis*minf(1.75,0.46*line.length())
	if not lens.is_position_in_frustum(end): return Vector4.ZERO
	var plan := stage.crowd.plan
	var eye := lens.global_position
	if not plan.clear(Layout.ground(actor.global_position),Layout.ground(source)): return Vector4.ZERO
	if not plan.accent_clear(eye,source) or not plan.accent_clear(eye,centre) or not plan.accent_clear(eye,end): return Vector4.ZERO
	if not plan.accent_clear(source,centre) or not plan.accent_clear(source,end): return Vector4.ZERO
	var a := Layout.ground(source)
	var b := Layout.ground(end)
	for id in stage.crowd.players:
		var other: Runner = stage.crowd.players[id]
		if other==actor or not other.visible: continue
		var point := Layout.ground(other.global_position)
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,a,b))<0.25: return Vector4.ZERO
	return Vector4(end.x,end.y,end.z,glow)
