extends RefCounted

signal impact_frame(elapsed: float, detailed: bool, rewind: bool)
signal confirmed_impact(serial: int, source: Vector3, point: Vector3, feet: Vector3)

# A read-only pose player. Geometry, timing, detection and outcomes are not
# decided by this script: it interpolates the same paths used by the server.
const Layout = preload("res://scripts/dm_view/layout.gd")
const Network = preload("res://scripts/dm_view/network.gd")
const Runner = preload("res://scripts/dm_view/runner.gd")
const Gaze = preload("res://scripts/dm_view/gaze.gd")
const Flow = preload("res://scripts/dm_view/timeline.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
# Only the fixed procedural uniform pieces from Runner._cached may survive
# one immediate return to this map. No character, stage or inventory keys.
const StockGeo = preload("res://scripts/aim_arena/geometry.gd")
const StockBody = preload("res://scripts/aim_arena/athlete.gd")
const STOCK_REVISION := 1
const STOCK_VARIANTS := [0,8,2,8,8,8,8,2,8,2]
const STOCK_MS := 45000
static var _closed_uniforms := {}
static var _closed_signature: Array = []
static var _stock_deadline := 0
static var _stock_ticket := 0
var players := {}
# Presentation only: a row is added after its actual visible ready pose.
var visible_preparations := {}
var _frame_rows: Array = []
const NO_ACTIONS := {}
# One ordered view per roster revision, shared by presentation and both HUD passes.
var render_order: Array = []
var _gazes := {}
var _patterns := {}
var _world: Node3D
var _rev := -1
var plan: Layout
var _tick := 0
var _cut := 0

func _init(geometry: Layout = null) -> void:
	plan = geometry if geometry != null else Network.layout()

func setup(world: Node3D) -> void:
	_world = world
	if OS.has_feature("editor") or not _patterns.is_empty() or not world.is_inside_tree(): return
	var signature := _stock_signature()
	if signature.is_empty(): return
	if Time.get_ticks_msec() < _stock_deadline and _closed_signature == signature:
		_patterns = _closed_uniforms
	_drop_uniforms(_stock_ticket)
	world.tree_exiting.connect(_retain_uniforms.bind(signature), CONNECT_ONE_SHOT)

func _stock_signature() -> Array:
	if plan == null or plan.map_id not in Layout.Maps.IDS: return []
	var scene := "res://scenes/dm/%s" % plan.map_id
	if _world.scene_file_path not in [scene + ".tscn", scene + ".scn"]: return []
	var parent := _world.get_parent()
	if not parent is SubViewport: return []
	var stage_code: Script = parent.get_script()
	if stage_code == null or stage_code.resource_path not in ["res://scripts/dm_view/stage.gd", "res://scripts/dm_view/stage.gdc"]: return []
	var rig_code: Script = Runner
	var shape_code: Script = StockGeo
	var body_code: Script = StockBody
	return [STOCK_REVISION, plan.map_id, stage_code.get_instance_id(), rig_code.get_instance_id(),
		body_code.get_instance_id(), shape_code.get_instance_id(), Runner.DYE, Runner.STRIPE]

static func _stock_part(key: int, parts: Variant) -> bool:
	if key < 10 or key > 91 or not parts is Array: return false
	var group := floori(key / 10.0)
	if key % 10 >= STOCK_VARIANTS[group] or parts.size() != (2 if group == 2 else 1): return false
	for i in range(parts.size()):
		if not parts[i] is ArrayMesh: return false
		var mesh: ArrayMesh = parts[i]
		if mesh == null or mesh.get_surface_count() != 1 or not mesh.resource_path.is_empty(): return false
		if mesh.surface_get_material(0) != StockGeo.finish("cloth" if i == 0 else "chrome"): return false
	return true

func _retain_uniforms(signature: Array) -> void:
	if not is_instance_valid(_world) or not _world.is_inside_tree() or signature != _stock_signature(): return
	var tree := _world.get_tree()
	if tree == null or not is_instance_valid(tree.current_scene) or tree.current_scene.is_queued_for_deletion(): return
	var bank := {}
	for key in _patterns:
		if key is int and _stock_part(key,_patterns[key]):
			bank[key] = _patterns[key].duplicate(false)
	if bank.is_empty(): return
	_closed_uniforms = bank
	_closed_signature = signature
	_stock_deadline = Time.get_ticks_msec() + STOCK_MS
	_stock_ticket += 1
	var expiry := tree.create_timer(STOCK_MS * 0.001, true, false, true)
	expiry.timeout.connect(_drop_uniforms.bind(_stock_ticket), CONNECT_ONE_SHOT)

static func _drop_uniforms(ticket: int) -> void:
	if ticket != _stock_ticket: return
	# On a matching setup the new Space owns this dictionary. Never clear it.
	_closed_uniforms = {}
	_closed_signature = []
	_stock_deadline = 0

func reconcile(flow: Flow) -> void:
	if _rev == flow.revision: return
	_rev = flow.revision
	for id in players.keys():
		var person: Runner = players[id]
		if not flow.people.has(id) or person.since != flow.people[id].joined:
			_world.remove_child(person)
			person.queue_free()
			players.erase(id)
			_gazes.erase(id)
	# Only the initial, uncached stock roster benefits. This scratch book
	# never enters the mesh pool, an actor's live state or the return lease.
	var contours: StockGeo.StockContours
	if (players.is_empty() and _patterns.is_empty() and flow.people.size()>=6
			and not OS.has_feature("editor") and is_instance_valid(_world) and _world.is_inside_tree()
			and not _stock_signature().is_empty()):
		contours = StockGeo.StockContours.new()
	for id in flow.people:
		var row: Dictionary = flow.people[id]
		if not players.has(id):
			var person := Runner.new()
			person.create(row,_patterns,contours)
			_world.add_child(person)
			players[id] = person
		else:
			players[id].refresh(row)
	render_order = players.values()

func _visible_sample(flow: Flow, id: String) -> Vector4:
	var sample: Vector4 = flow.pose[id]
	var flags := int(sample.w)
	if (flags & Trail.DOWN)!=0: return sample
	# A claimed pair can keep its last attention until the receipt ends.
	# Stop renewing that pose only after the *displayed* fall. Empty
	# attention with ALERT is a directional cue, not a missing person.
	var seen: String = flow.attention.get(id,"")
	if not seen.is_empty() and (not flow.pose.has(seen) or (int(flow.pose[seen].w) & Trail.DOWN)!=0):
		sample.w = float(flags & ~(Trail.ALERT | Trail.FOCUS))
	return sample

# Changing either root property propagates to every mesh in the rig, even
# when the same value is written. Only an ordinary, already spawned rig
# with no transform hooks may omit that duplicate notification.
func _steady_root(person: Runner, sample: Vector4, dt: float) -> bool:
	return (person.life>0 and person.spawn_age>0.0 and dt>0.0 and dt<=0.255
		and sample.is_finite() and (int(sample.w) & Trail.DOWN)==0
		and person.get_parent()==_world and person.is_inside_tree() and not person.top_level
		and not person.is_transform_notification_enabled() and not person.is_local_transform_notification_enabled()
		and person.scale==Vector3.ONE and not Engine.is_editor_hint())

func _follow(person: Runner, sample: Vector4, dt: float, sounds, responding: bool, height := -99.0) -> void:
	var state := int(sample.w)
	var life := state>>Trail.GENERATION
	var point := Vector3(sample.x,height,sample.z) if height > -9.0 else plan.surface(Vector2(sample.x,sample.z))
	if life != person.life:
		var came_back := person.life>0
		person.spawn(point,Vector3(cos(sample.y),0,sin(sample.y)),life)
		if came_back and person.uid=="you": sounds.cue("return",point,true)
	if person.falling: return
	# The recorded reply supplies a continuous bearing. Do not have a
	# second controller override it or snap the torso on the shot frame.
	var rate := lerpf(4.22,7.44,person.dexterity)
	if responding: rate = lerpf(15.7,21.2,person.dexterity)
	elif (state&Trail.ALERT)!=0: rate = lerpf(5.68,8.4,person.dexterity)
	var repeat_yaw := false
	if person.fired<=0.01:
		var facing := person.rotation
		var yaw := rotate_toward(facing.y,-sample.y,minf(0.66,rate*dt))
		# Never substitute an approximate angle or canonicalize signed zero.
		repeat_yaw = (yaw==facing.y and yaw!=0.0 and facing.x==0.0 and facing.z==0.0
			and is_finite(yaw) and _steady_root(person,sample,dt))
		if not repeat_yaw: person.rotation.y = yaw
	person.guiding = false
	person.listening = (state&Trail.ALERT)!=0
	if state&Trail.FOCUS: person.engagement = 0.213
	var origin := person.position
	var movement := point-origin
	var distance := movement.length()
	if dt > 0.0:
		person.velocity = (movement/dt).limit_length(4.6)
		var direction := Vector2.ZERO
		# The stock unchanged yaw has a finite inverse. An exact zero
		# direction would normalize to +0 on both axes either way.
		if not repeat_yaw or movement!=Vector3.ZERO:
			var local := person.transform.basis.inverse()*movement
			direction = Vector2(local.x,local.z).normalized()
		var weight := smoothstep(0.0,1.27,distance/dt)
		person.gait_vector = person.gait_vector.move_toward(direction*weight,dt*lerpf(8.7,14.3,person.footwork))
		person.gait = fposmod(person.gait+distance/1.652,1.0)
	# Two decks can have identical X/Z. Compare the full sampled position.
	if (point!=origin or point.x==0.0 or point.z==0.0 or not point.is_finite()
			or not (repeat_yaw or _steady_root(person,sample,dt))):
		person.position = point

func present(flow: Flow, contacts: Array, dt: float, quality: bool, sounds) -> void:
	visible_preparations.clear()
	reconcile(flow)
	var peers := render_order
	var rewind := _cut!=flow.discontinuity
	_cut = flow.discontinuity
	if rewind: _gazes.clear()
	impact_frame.emit(dt,quality,rewind)
	_tick += 1
	for person: Runner in peers:
		if rewind:
			# Returning from TAB/background must not play an old flash or
			# foot transition from the actor's new position.
			person.cancel_accent()
			person.life = 0
		person.warm = 0.0
		person.readiness = 0.0
		person.contact_target = Vector2.ZERO
		person.direct_pose(person.last_target,person.fired)
		person.visible = flow.pose.has(person.uid)
		if not person.visible:
			_gazes.erase(person.uid)
			continue
		_follow(person,_visible_sample(flow,person.uid),dt,sounds,flow.responding.has(person.uid),float(flow.levels.get(person.uid,-99.0)))
	for row in flow.footsteps:
		var foot := plan.surface(row[1])
		if flow.levels.has(row[0]): foot.y = flow.levels[row[0]]
		sounds.step(foot+Vector3.UP*0.52,row[0]=="you",row[2])
	for person: Runner in peers:
		_observe_sighting(person,flow,dt)
	flow._fill_preparations(_frame_rows,true)
	# No writes are possible for an empty source. Avoid constructing two
	# scratch dictionaries on an uneventful frame.
	var replies: Dictionary = NO_ACTIONS if _frame_rows.is_empty() else {}
	for pair in _frame_rows:
		var a: Runner = players.get(pair.a)
		var b: Runner = players.get(pair.b)
		if not a or not b or not a.visible or not b.visible or a.falling or b.falling or _down(flow,a) or _down(flow,b): continue
		if a.since!=pair.a_join or b.since!=pair.b_join or a.life!=pair.life_a or b.life!=pair.life_b: continue
		if not pair.response and flow.attention.get(a.uid,"")!=b.uid: continue
		if not plan.open_view(a.position,b.position): continue
		# The response starts at the real contact, without giving either
		# participant foreknowledge or overriding the recorded bearing.
		a.guiding = bool(pair.response)
		if _ready_pose(a,b,pair,dt) and pair.response: replies[a.uid] = pair
		if flow.attention.get(b.uid,"")==a.uid: _ready_pose(b,a,pair,dt)
	_frame_rows.clear()
	var posed: Dictionary = NO_ACTIONS if contacts.is_empty() else {}
	for pair in contacts:
		var a: Runner = players.get(pair.a)
		var b: Runner = players.get(pair.b)
		if not a or not b or not a.visible or not b.visible or a.since!=pair.a_join or b.since!=pair.b_join:
			flow.folded += 1
			continue
		if a.falling or b.falling or a.life!=pair.life_a or b.life!=pair.life_b or not _down(flow,b) or _down(flow,a):
			flow.folded += 1
			continue
		# On a skipped presentation frame the server result still stands.
		# No source, impact, marker or sound is emitted from a backwards or
		# occluded body. Catch up to the exact down state below instead.
		var line := Layout.ground(a.position).direction_to(Layout.ground(b.position))
		var unseen_reply := bool(pair.response) and a.reply_prepared!=int(pair.id)
		if bool(pair.cut_pose) or unseen_reply or _body_alignment(a,line)<0.94 or not plan.open_view(a.position,b.position):
			_settle_without_shot(b,pair)
			flow.folded += 1
			continue
		a.clear_burst()
		a.action_age = 0.0
		a.engagement = 0.217
		# Freeze the current visible animation anchor *before* the fall.
		# This is not a measured hitbox or any additional damage result.
		var reaction: Dictionary = pair
		a.last_target = b.transform*b.helmet.position if pair.head else b.transform*b.target
		if pair.zone=="LEGS":
			var lower := b.position+Vector3.UP*0.452
			if a.position.distance_squared_to(b.position)<2.41 or not plan.accent_clear(a.position+Vector3.UP*1.3,lower):
				# Non-HS variants are presentation only. Avoid showing a cue
				# below cover or folding through a point-blank silhouette.
				reaction = pair.duplicate(false)
				reaction.zone = "BODY"
			else:
				a.last_target = lower
		a.direct_pose(a.last_target,1.0)
		a.fired = 1.0
		a.animate(dt)
		posed[a.uid] = true
		var art := a.transform*a.marker.transform
		var end := a.transform*a.tip
		if (art.basis.x.dot(art.origin.direction_to(a.last_target))<0.96
				or line.dot(Layout.ground(end).direction_to(Layout.ground(b.position)))<0.0
				or not plan.accent_clear(a.position+Vector3.UP*1.48,end)
				or not plan.accent_clear(end,a.last_target)):
			a.cancel_accent()
			_settle_without_shot(b,pair)
			flow.folded += 1
			continue
		a.action_serial = pair.id
		a.confirm_burst(reaction)
		b.action_serial = pair.id
		b.action_age = 0.0
		b.impact(reaction,a.position,float(pair.get("down_span",0.855)),plan)
		confirmed_impact.emit(int(pair.id),end,a.last_target,b.position)
		var own: bool = "you" in [a.uid,b.uid]
		sounds.contact(pair.weapon,end,own,bool(pair.get("burst",false)))
		sounds.cue("fall",b.position,own)
		if pair.head and a.uid == "you": sounds.cue("mark",a.position,true)
	var local: Runner = players.get("you")
	# Contact and root updates are complete. The remaining poses can
	# rotate a falling rig, but cannot move its origin.
	var anchor := local.position if local else Vector3.ZERO
	for person: Runner in peers:
		if not person.visible or posed.has(person.uid): continue
		if _down(flow,person) and not person.falling:
			# Catch-up or re-opening a table can land mid-respawn. Never
			# replay audio / flash, or invent an identity for a missing frag.
			person.falling = true
			person.down_time = 0.78
			person.down_span = 0.855
			person.drop = 1.0
			person.fired = 0
			person.velocity = Vector3.ZERO
		# Root motion, footfalls and labels stay current for all 20 IDs.
		# Reduce only the cost of distant, non-engaged mesh poses.
		var stride := 1
		if local and not person.falling and person.action_age>0.38 and person.engagement<=0.0 and not person.listening and person.spawn_age>0.28:
			var distance := anchor.distance_squared_to(person.position)
			if distance>676.0: stride = 2 if quality else 4
			elif not quality and distance>158.0: stride = 2
		if stride>1 and (_tick+person.code)%stride:
			visible_preparations.erase(person.uid)
			person.elapsed += dt
			person.spawn_age += dt
		else:
			person.animate(dt)
			if replies.has(person.uid):
				var reply: Dictionary = replies[person.uid]
				var other: Runner = players.get(reply.b)
				if other and not other.falling: _witness_reply(person,other,int(reply.id))
			if person.uid!="you" and not person.falling:
				var gaze: Gaze = _gazes.get(person.uid)
				if not gaze:
					gaze = Gaze.new()
					_gazes[person.uid] = gaze
				gaze.pose(person,flow.pose[person.uid].y,plan)

func _settle_without_shot(person: Runner, event: Dictionary) -> void:
	# A confirmed fall still has weight if too many frames were missed
	# to portray its source. No origin, hit marker, trail or sound.
	person.impact(event,person.position,float(event.get("down_span",0.855)),plan)
	person.cancel_accent()
	person.landing_turn = 0.0

func _body_alignment(person: Runner, direction: Vector2) -> float:
	var bearing := person.transform.basis.x
	return Vector2(bearing.x,bearing.z).normalized().dot(direction)

func _observe_sighting(person: Runner, flow: Flow, dt: float) -> void:
	if not person.visible or person.falling or person.fired>0.0 or person.burst or flow.responding.has(person.uid) or _down(flow,person): return
	var id: String = flow.attention.get(person.uid,"")
	var other: Runner = players.get(id)
	if other and other!=person and other.visible and not other.falling and not _down(flow,other):
		var origin := Layout.ground(person.position)
		var end := Layout.ground(other.position)
		var alignment := _body_alignment(person,origin.direction_to(end))
		if alignment>0.70 and plan.open_view(person.position,other.position):
			person.observe_visible(other.get_instance_id(),other.life,other.position+Vector3.UP*1.23,smoothstep(0.70,0.97,alignment),dt)
			return
	person.observe_visible(0,-1,Vector3.ZERO,0.0,dt)

func _ready_pose(person: Runner, other: Runner, event: Dictionary, dt: float) -> bool:
	var vector := other.position-person.position
	var alignment := _body_alignment(person,Vector2(vector.x,vector.z).normalized())
	if alignment<0.70: return false
	# The root follows the server track. Only use a local weight transfer
	# where both feet have room, including a narrow entrance or close pass.
	var room := smoothstep(0.90,1.67,vector.length())
	var side := person.transform.basis.z*0.19
	if not plan.walkable(Layout.ground(person.position+side),0.49) or not plan.walkable(Layout.ground(person.position-side),0.49):
		room = 0.0
	var point := other.position+Vector3.UP*1.23
	var facing := smoothstep(0.77,0.97,alignment)
	if person.guiding: person.observe_visible(other.get_instance_id(),other.life,point,facing,dt)
	var already_raised := person.readiness
	person.prepare(event,room)
	visible_preparations[person.uid] = event
	person.readiness = maxf(person.readiness,already_raised)
	if alignment<0.94: person.warm = 0.0
	person.direct_pose(point,facing*person.readiness)
	return true

func _witness_reply(person: Runner, other: Runner, serial: int) -> void:
	# A reply may be heard/seen as a shot only after the actual displayed
	# rig lined up in a previous frame. Do not synthesize a pose on reveal.
	if person.reply_prepared==serial: return
	var shoulder := other.position+Vector3.UP*1.23
	var prop := person.transform*person.marker.transform
	var tip := person.transform*person.tip
	if prop.basis.x.dot(prop.origin.direction_to(shoulder))>=0.90 and plan.accent_clear(tip,shoulder):
		person.reply_prepared = serial

func _down(flow: Flow, person: Runner) -> bool:
	return (int(flow.pose[person.uid].w)&Trail.DOWN)!=0

func reset() -> void:
	_frame_rows.clear()
	visible_preparations.clear()
	_rev = -1
	for person: Runner in players.values():
		_world.remove_child(person)
		person.queue_free()
	players.clear()
	render_order = []
	_gazes.clear()
