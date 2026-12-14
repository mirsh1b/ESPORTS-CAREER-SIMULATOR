extends RefCounted

# A bounded presentation-only observer of the actual shoulder cue. It reads
# the current receipt and rendered rig; it never schedules a server shot or
# emits an impact. Two paint frames must straddle the original pulse.
const Runner = preload("res://scripts/dm_view/runner.gd")
const Flow = preload("res://scripts/dm_view/timeline.gd")
const Stage = preload("res://scripts/dm_view/stage.gd")
const Layout = preload("res://scripts/dm_view/layout.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const LIFETIME := 0.118
const MAX_VISIBLE := 3
const WARM_EDGE := 0.086

class Watch:
	var serial := -1
	var frame := -2
	var warm := 0.0
	var until := 1.0
	var last_pulse := 1.0
	var pulses := 0

class Streak:
	var age := -1.0
	var origin := Vector3.ZERO
	var tip := Vector3.ZERO
	var uid := ""
	var peer_uid := ""
	var peer_joined := -1
	var peer_life := -1
	var joined := -1
	var life := -1
	var weight := 0.0

var streaks: Array[Streak] = []
var _watches := {}
var _frame := 0
var _flow_id := 0
var _cut := -1
var _roster := -1
var _air_frame := -1
var _air_uids: Array[String] = []
var _air_world := PackedVector2Array()
var _air_screen: Array[Rect2] = []

func _init() -> void:
	for i in MAX_VISIBLE: streaks.append(Streak.new())

func clear() -> void:
	if not _watches.is_empty(): _watches.clear()
	for streak in streaks: streak.age = -1.0

static func _current(actor: Runner, flow: Flow, joined: int, life: int) -> bool:
	if not is_instance_valid(actor) or not actor.visible or actor.falling or actor.life!=life or actor.since!=joined: return false
	if not flow.pose.has(actor.uid) or not flow.people.has(actor.uid) or flow.people[actor.uid].joined!=joined: return false
	var flags := int(flow.pose[actor.uid].w)
	return (flags&Trail.DOWN)==0 and (flags>>Trail.GENERATION)==life

func step(stage: Stage,flow: Flow,dt: float,display: Vector2,enabled: bool) -> void:
	# A skipped step, a catch-up, a new Flow and a hidden/pause boundary
	# discard the old tail. Never age several missed cues into a queue.
	if not enabled or display.x<24.0 or display.y<24.0 or dt<=0.0 or dt>0.15 or flow.gap or stage.spawn_cut>0.0:
		clear()
		return
	_frame += 1
	var flow_id := flow.get_instance_id()
	if flow_id!=_flow_id or flow.discontinuity!=_cut:
		_flow_id = flow_id
		_cut = flow.discontinuity
		_roster = -1
		clear()
	if flow.revision!=_roster:
		_roster = flow.revision
		_watches.clear()
	for streak in streaks:
		if streak.age<0.0: continue
		var owner: Runner = stage.crowd.players.get(streak.uid)
		var other: Runner = stage.crowd.players.get(streak.peer_uid)
		streak.age += dt
		if (streak.age>=LIFETIME or not _current(owner,flow,streak.joined,streak.life)
				or not _current(other,flow,streak.peer_joined,streak.peer_life) or owner.fired>0.0
				or not _free_air(stage,owner,streak.origin,streak.tip,display)):
			streak.age = -1.0
	var made := 0
	var probes := 0
	for id in stage.crowd.visible_preparations:
		var pair: Dictionary = stage.crowd.visible_preparations[id]
		var actor: Runner = stage.crowd.players.get(id)
		var first: bool = id==pair.a
		var peer_id: String = pair.b if first else pair.a
		var peer: Runner = stage.crowd.players.get(peer_id)
		# A reaction before first acknowledged sight or a tiny confirmed
		# one-shot window is not a second, visually suspected hit.
		if bool(pair.response) or bool(pair.cut_pose) or float(pair.window)<0.244: continue
		if flow.attention.get(id,"")!=peer_id: continue
		if not _current(actor,flow,int(pair.a_join if first else pair.b_join),int(pair.life_a if first else pair.life_b)): continue
		if not _current(peer,flow,int(pair.b_join if first else pair.a_join),int(pair.life_b if first else pair.life_a)): continue
		var weapon: String = flow.people[id].weapon
		if actor.costume.weapon_id!=weapon or weapon=="AWP": continue
		var watched := _watches.get(id) as Watch
		if not watched or watched.serial!=int(pair.id):
			watched = Watch.new()
			watched.serial = int(pair.id)
			_watches[id] = watched
		var until := float(pair.until)
		var prior := watched.until
		var crossed := watched.frame==_frame-1 and watched.warm<WARM_EDGE and actor.warm>=WARM_EDGE
		watched.frame = _frame
		watched.warm = actor.warm
		watched.until = until
		if not crossed or prior<=until or prior-until>0.15 or until<0.081: continue
		if actor.readiness<0.72 or actor.fired>0.0 or actor.burst_glow>0.0 or made>=2 or probes>=3: continue
		var limit := 2 if float(pair.window)>=0.46 and actor.manner in ["SPRAY","MOVEMENT"] else 1
		if watched.pulses>=limit or watched.last_pulse-until<0.102: continue
		watched.pulses += 1
		watched.last_pulse = until
		probes += 1
		# A blocked pulse is consumed too; never play it after the pose.
		if _show(actor,peer,stage,display,int(pair.id),watched.pulses,weapon): made += 1

func _show(actor: Runner,peer: Runner,stage: Stage,display: Vector2,serial: int,part: int,weapon: String) -> bool:
	var slot: Streak
	for stripe in streaks:
		if stripe.age<0.0:
			slot = stripe
			break
	if not slot: return false
	var source := actor.to_global(actor.tip)
	var centre := peer.to_global(peer.target)
	var lens := stage.camera
	var eye := lens.global_position
	var plan := stage.crowd.plan
	var line := centre-source
	var distance := line.length()
	if distance<2.8 or distance>24.0 or not lens.is_position_in_frustum(source) or lens.is_position_behind(centre): return false
	# The torso tracks yaw on the map, including an already visible rival
	# above/below stairs. Pitch is validated separately on the actual prop.
	var bearing := Layout.ground(actor.global_basis.x).normalized()
	var rival := Layout.ground(actor.global_position).direction_to(Layout.ground(peer.global_position))
	if bearing.dot(rival)<0.94: return false
	if not plan.clear(Layout.ground(actor.global_position),Layout.ground(source)): return false
	if not plan.accent_clear(eye,source) or not plan.accent_clear(eye,centre) or not plan.accent_clear(source,centre): return false
	var across := line.cross(Vector3.UP).normalized()
	var seed := posmod(serial+actor.code+actor.life+part*11,12)
	var sign_x := -1.0 if seed%2 else 1.0
	var lead := clampf(distance*0.12,0.54,1.75)
	var lane := clampf(distance*0.14,0.88,1.55)
	for attempt in 2:
		var end := centre+line.normalized()*lead+across*sign_x*lane+Vector3.UP*(0.14+0.07*float(seed%4))
		sign_x = -sign_x
		if actor.marker.global_basis.x.dot(source.direction_to(end))<0.951: continue
		if not lens.is_position_in_frustum(end) or not plan.accent_clear(source,end) or not plan.accent_clear(eye,end): continue
		if not _free_air(stage,actor,source,end,display): continue
		slot.age = 0.0
		slot.origin = source
		slot.tip = end
		slot.uid = actor.uid
		slot.peer_uid = peer.uid
		slot.peer_joined = peer.since
		slot.peer_life = peer.life
		slot.joined = actor.since
		slot.life = actor.life
		slot.weight = lerpf(0.57,0.82,smoothstep(0.086,0.26,actor.warm))
		stage.audio.miss(weapon,source,actor.uid=="you" or peer.uid=="you")
		return true
	return false

func _refresh_air(stage: Stage,scale: Vector2) -> void:
	if _air_frame==_frame: return
	_air_frame = _frame
	_air_uids.clear()
	_air_world.clear()
	_air_screen.clear()
	var lens := stage.camera
	# Lazily project the current rendered roster once for all admitted tails
	# and new pulses. There is no crowd pass on a frame without a candidate.
	for other: Runner in stage.crowd.render_order:
		if not other.visible: continue
		var base := other.global_position
		var top := other.to_global(other.helmet.position)
		var bounds := Rect2()
		if not lens.is_position_behind(base) and not lens.is_position_behind(top):
			var upper := lens.unproject_position(top)*scale
			var foot := lens.unproject_position(base)*scale
			var mid := lens.unproject_position(other.to_global(other.body.position))*scale
			var padding := clampf(upper.distance_to(foot)*0.18,3.0,42.0)
			bounds = Rect2(upper,Vector2.ZERO).expand(foot).expand(mid).grow(padding)
		_air_uids.append(other.uid)
		_air_world.append(Layout.ground(base))
		_air_screen.append(bounds)

func _free_air(stage: Stage,shooter: Runner,origin: Vector3,end: Vector3,display: Vector2) -> bool:
	var lens := stage.camera
	if lens.is_position_behind(origin) or lens.is_position_behind(end): return false
	var scale := display/Vector2(stage.size).max(Vector2.ONE)
	var from_px := lens.unproject_position(origin)*scale
	var to_px := lens.unproject_position(end)*scale
	var beam := Rect2(from_px,to_px-from_px).abs().grow(0.5)
	var viewport := Rect2(Vector2.ZERO,display)
	if from_px.distance_squared_to(to_px)<225.0 or not viewport.grow(-5.0).has_point(from_px) or not viewport.has_point(to_px): return false
	var a := Layout.ground(origin)
	var b := Layout.ground(end)
	_refresh_air(stage,scale)
	for i in _air_uids.size():
		if _air_uids[i]==shooter.uid: continue
		# If motion or orbit brings another silhouette into the frame, drop
		# this decorative tail instead of suggesting a second hit.
		var point: Vector2 = _air_world[i]
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,a,b))<0.48: return false
		var bounds: Rect2 = _air_screen[i]
		if not bounds.has_area() or not beam.intersects(bounds): continue
		if bounds.has_point(from_px) or bounds.has_point(to_px): return false
		var corner := bounds.position
		var right := Vector2(bounds.end.x,corner.y)
		var bottom := bounds.end
		var left := Vector2(corner.x,bottom.y)
		if (Geometry2D.segment_intersects_segment(from_px,to_px,corner,right)!=null
				or Geometry2D.segment_intersects_segment(from_px,to_px,right,bottom)!=null
				or Geometry2D.segment_intersects_segment(from_px,to_px,bottom,left)!=null
				or Geometry2D.segment_intersects_segment(from_px,to_px,left,corner)!=null):
			return false
	return true
