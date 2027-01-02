extends SubViewport

const Flow = preload("res://scripts/dm_view/timeline.gd")
const Lighting = preload("res://scripts/arena_lighting.gd")
const Space = preload("res://scripts/dm_view/space.gd")
const Layout = preload("res://scripts/dm_view/layout.gd")
const World = preload("res://scripts/dm_view/maps/world.gd")
const DustScene = preload("res://scenes/dm/de_dust2.tscn")
const MirageScene = preload("res://scenes/dm/de_mirage.tscn")
const InfernoScene = preload("res://scenes/dm/de_inferno.tscn")
const Sound = preload("res://scripts/dm_view/sound.gd")
const Runner = preload("res://scripts/dm_view/runner.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const Orbit = preload("res://scripts/dm_view/orbit.gd")

const SPAWN_CUT := 0.16
const WALL_PRESSURE_FULL := 0.31

class ArmProbe:
	var layout: Layout
	var generation := -1
	var anchor := Vector3.ZERO
	var arm := Vector2.ZERO
	var low := false
	var floor_cut := 1.0
	var lens_room := Vector2.ZERO

var _wide_probe := ArmProbe.new()
var _centre_probe := ArmProbe.new()
var _travel_probe := ArmProbe.new()
var crowd: Space
var audio := Sound.new()
var camera := Camera3D.new()
var listener := AudioListener3D.new()
var _world: World
var _orbit := Orbit.new()
var _subject := 0
var _headroom := Orbit.HEADROOM
var _settle := false
var _yaw := 0.0
var _life := -1
var _swing := 0.0
var _boom := 1.0
var _shoulder := 1.0
var _full := true
var _dynamic := true
var _pixel_budget := 1760.0
var _slow := 0.0
var _frame_seconds := 0.0
var _frames := 0
var _quality_sampling := false
var quality_fit_pending := false
var _layout := Vector2.ZERO
var _density := 1.0
var spawn_cut := 0.0

func _init(geometry: Layout = null) -> void:
	crowd = Space.new(geometry)
	match crowd.plan.map_id:
		Layout.Maps.MIRAGE: _world = MirageScene.instantiate() as World
		Layout.Maps.INFERNO: _world = InfernoScene.instantiate() as World
		_: _world = DustScene.instantiate() as World
	_world.plan = crowd.plan
	world_3d = World3D.new()
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	audio_listener_enable_3d = true

func _ready() -> void:
	add_child(_world)
	_world.add_child(camera)
	camera.current = true
	_world.add_child(listener)
	listener.make_current()
	camera.near = 0.102
	camera.far = 85.0
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = 54.0
	_orbit.use_static_clearance(_world.clearance)
	crowd.setup(_world)
	_world.add_child(audio)
	audio.setup(listener)
	quality(0)

func quality(index: int, drawable: bool = true) -> void:
	_dynamic = index == 0
	var card := RenderingServer.get_video_adapter_name().to_lower()
	var software := card.contains("llvmpipe") or card.contains("swiftshader") or card.contains("software") or card.contains("softpipe")
	_full = index == 1 or (_dynamic and not software)
	_pixel_budget = (2048.0 if index == 1 else 1760.0) if _full else 960.0
	_slow = 0
	_frame_seconds = 0
	_frames = 0
	_quality_sampling = false
	quality_fit_pending = true
	if drawable:
		_resize()
	else:
		# UPDATE_ONCE draws even if the texture is entirely clipped. Leave
		# the parked target alone until fit receives its actual visible size.
		render_target_update_mode = SubViewport.UPDATE_DISABLED

func fit(logical: Vector2, factor: float) -> bool:
	var reframing: bool = not logical.is_equal_approx(_layout)
	if not reframing and is_equal_approx(factor,_density):
		if not quality_fit_pending or logical.x<2.0 or logical.y<2.0: return false
	_layout = logical
	_density = factor
	# On a paused resize the camera alone may need to extend again after
	# the change of aspect. Its existing real-time settle handles this.
	if reframing and _subject!=0: _settle = true
	_resize()
	return true

func _resize() -> void:
	if _layout.x < 2.0 or _layout.y < 2.0: return
	_reset_arm_probes()
	quality_fit_pending = false
	var scale_factor := minf(_density,minf(_pixel_budget/_layout.x,1110.0/_layout.y))
	var wanted := Vector2i(maxi(2,roundi(_layout.x*scale_factor)),maxi(2,roundi(_layout.y*scale_factor)))
	if size != wanted: size = wanted
	# Keep the entire near plane inside the padded lens corridor on ultrawide.
	camera.near = clampf(0.205 * float(size.y) / maxi(1, size.x), 0.02, 0.102)
	msaa_3d = Viewport.MSAA_2X if _full else Viewport.MSAA_DISABLED
	# Also runs after auto quality drops its pixel budget.
	Lighting.contact_shadows(world_3d.environment, _full)
	render_target_update_mode = SubViewport.UPDATE_ONCE

func _adapt(delta: float) -> void:
	if not _dynamic or _pixel_budget <= 768.0: return
	_frame_seconds += delta
	_frames += 1
	if _frame_seconds < 1.2: return
	_slow = _slow+1 if _frame_seconds/_frames > 0.041 else maxf(0.0,_slow-1.0)
	_frame_seconds = 0.0
	_frames = 0
	if _slow >= 2.0:
		_pixel_budget = maxf(768.0,_pixel_budget*0.78)
		_full = false
		_slow = 0
		_resize()

func orbit_active() -> bool:
	return _orbit.held

func cancel_orbit() -> void:
	_orbit.cancel()
	_reset_arm_probes()

func _watching(player: Runner) -> bool:
	return is_instance_valid(player) and player.visible and player.get_instance_id() == _subject and player.life == _life

func release_orbit() -> void:
	_orbit.release(_orbit.frame_yaw)

func orbit_input(event: InputEvent, bounds: Rect2, blocked: bool,surface_size: Vector2=Vector2.ZERO) -> bool:
	if not _watching(crowd.players.get("you")):
		cancel_orbit()
		return false
	return _orbit.receive(event, bounds, blocked, _orbit.frame_yaw,surface_size)

func orbit_paused(dt: float) -> bool:
	# The paused path never samples a new pose, advances the presentation
	# timeline, changes the listener or ticks the host clock.
	if not _orbit.pending() and not _settle: return false
	var player: Runner = crowd.players.get("you")
	if not _watching(player):
		_detach()
		return false
	_compose(player, clampf(dt, 0.0, 0.2))
	render_target_update_mode = SubViewport.UPDATE_ONCE
	return true

func park_quality_sample() -> void:
	if not _quality_sampling: return
	_quality_sampling = false
	_frame_seconds = 0.0
	_frames = 0

func park_view() -> void:
	park_quality_sample()
	# Presentation only. Set the arm from the actual body on return to 3D,
	# even when the player was never killed while the picture was hidden.
	if _subject!=0: _detach()
	else: _reset_arm_probes()

func _detach() -> void:
	_reset_arm_probes()
	_subject = 0
	_life = -1
	_settle = false
	spawn_cut = 0.0
	_orbit.plant(_yaw)

func follow(flow: Flow, contacts: Array, elapsed: float, raw_delta: float, fast: bool,measure_quality: bool=true) -> void:
	if not measure_quality or raw_delta<=0.0:
		park_quality_sample()
	elif not _quality_sampling:
		# The first delta can span a focus, pause or viewport transition.
		# Keep complete earlier measurements, not that interrupted interval.
		_quality_sampling = true
	else:
		_adapt(raw_delta)
	audio.frame(raw_delta,fast,true)
	crowd.present(flow,contacts,elapsed,_full,audio)
	var player: Runner = crowd.players.get("you")
	if player and player.visible:
		_track(player, elapsed, flow)
		# Drag and spring-back are in real seconds, not the selected DM speed.
		var manual := _orbit.pending() or _orbit.held or _settle
		_compose(player, clampf(raw_delta, 0.0, 0.2) if manual else elapsed)
		listener.position = player.position+Vector3.UP*1.52
		listener.rotation.y = _yaw-PI*0.5
	elif _subject != 0:
		_detach()
	# Mix the requests from this frame at the actual ear pose, including
	# a just completed respawn. The camera orbit is not a second listener.
	audio.finish_frame()
	render_target_update_mode = SubViewport.UPDATE_ONCE

func _track(player: Runner, dt: float, flow: Flow) -> void:
	# The anchor is always our body, even while down. The lens never jumps
	# to the killer, an idle observer or an unrelated participant.
	if player.life != _life or player.get_instance_id() != _subject:
		# A re-opened viewport isn't a respawn. Cut straight to the new
		# body rather than easing through the map from the last position.
		var returned := _subject == player.get_instance_id() and _life > 0 and player.life > _life
		_reset_arm_probes()
		_orbit.plant(player.rotation.y)
		_subject = player.get_instance_id()
		_headroom = Orbit.HEADROOM
		_settle = false
		_yaw = player.rotation.y
		spawn_cut = SPAWN_CUT if returned and not player.falling else 0.0
		_life = player.life
		_swing = 0.0
		_boom = 1.0
		_shoulder = 1.0
	else:
		spawn_cut = maxf(0.0,spawn_cut-dt)
		if not player.falling:
			# Preserve the listener's original orientation. The shot composition,
			# contact framing and manual look-around never write back into it.
			var diff := angle_difference(_yaw,player.rotation.y)
			var ceiling := 7.16 if player.engagement>0.0 or player.listening else 4.12
			var rate := clampf(diff*9.67,-ceiling,ceiling)
			_swing = move_toward(_swing,rate,dt*36.5)
			_yaw += clampf(_swing*dt,-absf(diff),absf(diff))
			if dt > 0.0: _frame_body(player, flow, dt)
		else:
			_swing = 0.0

# Only the present sample of our own open sighting is admissible. A sound,
# a pending event, the previous receipt or someone else's attention is not.
func _open_bearing(player: Runner, flow: Flow) -> float:
	if flow.phase >= 1.0 or flow.gap or not flow.pose.has(player.uid): return INF
	var uid: String = flow.attention.get(player.uid, "")
	if uid.is_empty() or uid == player.uid or not flow.pose.has(uid): return INF
	var other: Runner = crowd.players.get(uid)
	if not is_instance_valid(other) or not other.visible or other.falling: return INF
	var current: Vector4 = flow.pose[player.uid]
	var peer: Vector4 = flow.pose[uid]
	if ((int(current.w) | int(peer.w)) & Trail.DOWN) != 0: return INF
	if (int(current.w) >> Trail.GENERATION) != player.life or (int(peer.w) >> Trail.GENERATION) != other.life: return INF
	var origin := Layout.ground(player.position)
	var point := Layout.ground(other.position)
	var delta := point - origin
	if delta.length_squared() < 0.16: return INF
	var direction := delta.normalized()
	if Vector2.from_angle(current.y).dot(direction) < 0.25 or Layout.ground(player.transform.basis.x).dot(direction) < 0.18: return INF
	var centre := other.position + Vector3.UP * 1.24
	if camera.is_position_behind(centre) or not crowd.plan.open_view(player.position,other.position): return INF
	var eye := camera.position
	var eye_ground := Layout.ground(eye)
	if crowd.plan.atlas:
		if not crowd.plan.accent_clear(eye,centre): return INF
	elif eye_ground != origin and not crowd.plan.clear(eye_ground, point): return INF
	if not _orbit.open_frame(eye, player.position + Vector3.UP * 1.46, centre): return INF
	return -direction.angle()

func _frame_body(player: Runner, flow: Flow, dt: float) -> void:
	var opening := INF
	var wall := 0.0
	if not _orbit.held and not _orbit.pending():
		opening = _open_bearing(player, flow)
		if not is_finite(opening) and player.velocity.length_squared() > 0.16:
			# At a blind elbow soften the pan into nearby plaster using only
			# our current heading and the level. Never sample around a corner.
			var from_body := Layout.ground(player.position)
			var ahead := Layout.ground(player.transform.basis.x) * 7.4
			# The running minimum cannot rise. Below this bound the
			# final wall pressure stays exactly one, whatever comes next.
			var fraction := crowd.plan._clip_fraction(from_body, from_body + ahead, false, WALL_PRESSURE_FULL)
			wall = 1.0 - smoothstep(WALL_PRESSURE_FULL, 0.93, fraction)
	_orbit.steer(player.rotation.y, opening, wall, dt)

func _reset_arm_probes() -> void:
	_wide_probe.generation = -1
	_centre_probe.generation = -1
	_travel_probe.generation = -1

func _probe_arm(probe: ArmProbe, anchor: Vector3, arm: Vector2, low: bool) -> void:
	var layout := crowd.plan
	# These are geometry results only. The viewport, turn, fade, shoulder
	# and actual camera still compose on every original frame.
	if (probe.anchor == anchor and probe.arm == arm and probe.low == low
		and probe.layout == layout and probe.generation == _orbit.lens_generation):
		return
	var ground := Layout.ground(anchor)
	if layout.atlas:
		var start := anchor + Vector3.UP * (0.86 if low else 1.46)
		probe.floor_cut = layout.atlas.trace(start,start+Layout.lift(arm))
	else:
		probe.floor_cut = layout.fraction(ground, ground + arm, low)
	probe.lens_room = _orbit.limits(anchor, Layout.lift(arm))
	probe.anchor = anchor
	probe.arm = arm
	probe.low = low
	probe.layout = layout
	# Capture after limits(): refreshing the vicinity may advance its revision.
	probe.generation = _orbit.lens_generation if anchor.is_finite() and arm.is_finite() else -1

func _compose(player: Runner, dt: float) -> void:
	var settling := _orbit.pending() or _orbit.held or _settle
	_orbit.advance(_orbit.frame_yaw, dt)
	var mix_in := _orbit.blend
	var axis := Vector3(cos(_orbit.heading), 0.0, -sin(_orbit.heading))
	var side := Vector3(-axis.z, 0.0, axis.x)
	var narrow := clampf(1.82 - float(size.x) / maxi(1, size.y), 0.0, 0.84)
	var anchor := player.position
	var falling := smoothstep(0.0, 0.94, player.drop)
	# A small establishing lift settles within the existing respawn cue;
	# no new clock, input lock, hold, HUD effect or path interpolation.
	var arrival := smoothstep(0.0, SPAWN_CUT, spawn_cut) * (1.0 - mix_in) * (1.0 - falling)
	var bounce := 0.025 * sin(TAU * 2.0 * player.gait) * player.gait_vector.length() * (1.0 - falling)
	# At rest this is the original over-shoulder framing. While dragging,
	# centre the orbit on this body, not the point it happens to face.
	var radius := 3.17 + 0.59 * narrow + 0.31 * falling
	var angle := clampf(0.354 + 0.281 * falling + _orbit.pitch, -0.017, 0.79)
	var pivot := 0.984 - 0.559 * falling
	var target := anchor + axis * lerpf(3.348 - 2.424 * falling, 0.09, mix_in)
	target.y += lerpf(0.824 - 0.62 * falling, pivot, mix_in)
	var height := lerpf(2.086 + bounce + 0.642 * falling, pivot + radius * sin(angle), mix_in)
	height += 0.185 * arrival
	var back := lerpf(2.722 + 0.627 * falling + 0.593 * narrow, radius * cos(angle), mix_in)
	var central := Layout.ground(-axis * back)
	var wide := central + Layout.ground(side) * (1.307 - 0.438 * narrow) * (1.0 - mix_in)

	var low := height < 1.53
	_probe_arm(_wide_probe, anchor, wide, low)
	var forward := _wide_probe.floor_cut
	# Compare actual padded arm room as well as the shared floor plan.
	# A portal post or shop return can obstruct just the wide shoulder.
	var wide_room := _wide_probe.lens_room
	var shoulder_room := minf(forward, wide_room.x)
	var adjusted := 1.0
	var centre_fraction := 0.0
	var centre_room := Vector2.ZERO
	var centre_checked := shoulder_room < 0.98 and mix_in < 0.999
	if centre_checked:
		_probe_arm(_centre_probe, anchor, central, low)
		centre_fraction = _centre_probe.floor_cut
		centre_room = _centre_probe.lens_room
		adjusted = 1.0 - smoothstep(0.03, 0.44, minf(centre_fraction, centre_room.x) - shoulder_room)
	_shoulder = move_toward(_shoulder, adjusted, dt * 4.65)
	var travel := central.lerp(wide, _shoulder) if _shoulder < 0.999 else wide
	var fraction := forward
	var room := wide_room
	if _shoulder < 0.999:
		# Only reuse the exact arm just checked at this anchor and height.
		# Do not replace an intermediate blend with its nearest endpoint.
		if centre_checked and travel == central:
			fraction = centre_fraction
			room = centre_room
		elif centre_checked or travel != wide:
			_probe_arm(_travel_probe, anchor, travel, low)
			fraction = _travel_probe.floor_cut
			room = _travel_probe.lens_room
	var limit := maxf(0.0, fraction - 0.085) if fraction < 1.0 else 1.0
	limit = minf(limit, room.x)
	# Obstructions shorten the arm immediately. Extension and rising out
	# from under an awning are eased, even with gameplay paused.
	_boom = minf(limit, move_toward(_boom, limit, dt * 2.20))
	_headroom = minf(room.y, move_toward(_headroom, room.y, dt * 3.5))
	_settle = settling and (_boom < limit or _headroom < room.y or _shoulder != adjusted)
	var eye := anchor + Layout.lift(travel * _boom)
	var tuck := 1.0 - smoothstep(0.08, 0.56, _boom)
	height += (1.0 - _boom) * 0.524
	eye.y = anchor.y + minf(_headroom, lerpf(height, maxf(2.75, height), tuck))
	# With the arm fully retracted the old distant look point cropped
	# our own body out of frame. Tilt down locally, never through the wall.
	target -= axis * (2.43 - 2.07 * falling) * tuck * (1.0 - mix_in)
	if crowd.plan.atlas:
		var start := anchor+Vector3.UP*pivot
		var cut := crowd.plan.atlas.trace(start,eye)
		if cut<1.0: eye=start.lerp(eye,maxf(0.0,cut-0.09))
	camera.position = eye
	var base_fov := 54.0 + 4.0 * falling + 7.0 * narrow + (1.0 - _boom) * 13.0
	camera.fov = base_fov + maxf(3.8 * arrival, _orbit.widen_deg * (1.0 - mix_in) * (1.0 - falling))
	camera.look_at(target, Vector3.UP)
