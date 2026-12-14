extends RefCounted

## Local look-around only. The arena owns input/focus; this helper does not
## capture the system cursor, move actors or feed a heading back into play.
const ENTER := 0.19
const RETURN_TIME := 0.40
const HEADROOM := 3.035
var frame_yaw := 0.0
var widen_deg := 0.0
var _turn := 0.0
var held := false
var heading := 0.0
var pitch := 0.0
var blend := 0.0
var clearance: Array[AABB] = []
var _vicinity := AABB()
var _nearby: Array[AABB] = []
var _overhangs: Array[AABB] = []
var _drag_size := Vector2.ONE
var _wanted_yaw := 0.0
var _wanted_pitch := 0.0
var _start_blend := 0.0
var _return_gap := 0.0
var _elapsed := RETURN_TIME
var _dirty := false

# New body/life: no inherited drag, return arc or momentum. During a
# normal cut the caller places the new arm before drawing this same frame.
func plant(body: float) -> void:
	cancel()
	_dirty = false
	heading = body
	frame_yaw = body
	widen_deg = 0.0
	_turn = 0.0

# Eyeline of a currently open contact, not a way to discover one. The
# gameplay sight check is authoritative. In addition, reject a framing
# correction if a rendered arch, trim or crate crosses the picture.
func open_frame(eye: Vector3, observer: Vector3, centre: Vector3) -> bool:
	var sweep := AABB(eye, Vector3.ZERO).expand(observer).expand(centre).grow(0.001)
	var bounds: Array[AABB] = _nearby if _vicinity.encloses(sweep) else clearance
	for shell in bounds:
		if not sweep.intersects(shell): continue
		# Undo most of the 0.225 m near-plane padding, not the artwork.
		var extent := shell.grow(-0.20)
		if extent.intersects_segment(eye, centre) != null or extent.intersects_segment(observer, centre) != null:
			return false
	return true

# Damped composition about the player's heading. Never keep a contact ID,
# position, target yaw or last-seen timer. With no open sighting all motion
# is relative to our own pose; on a reversal brake before following the turn.
func steer(body: float, opening: float, wall: float, dt: float) -> void:
	var seen := is_finite(opening)
	var gap := angle_difference(frame_yaw, body)
	var pressure := wall * smoothstep(0.055, 0.40, absf(gap))
	var desired := body
	var extra := 3.9 * pressure
	if seen:
		var offset := angle_difference(body, opening)
		# Small movements inside the central area do not shake the lens.
		var weight := smoothstep(0.045, 0.18, absf(offset))
		desired += clampf(offset * 0.84 * weight, -0.46, 0.46)
		extra = 3.2 * smoothstep(0.35, 0.92, absf(angle_difference(frame_yaw, opening)))
	elif _turn * gap > 0.0:
		# A short wall directly ahead should not fling the view all the way
		# into the plaster as the body rounds a blind bend.
		desired -= clampf(gap * 0.70, -0.32, 0.32) * pressure
	var diff := angle_difference(frame_yaw, desired)
	if _turn * diff <= 0.0: _turn = 0.0
	var cap := 7.65 if seen else 4.95
	var response := 1.0 - exp(-(16.8 if seen else 10.1) * dt)
	var rate := clampf(diff * response / maxf(dt, 0.0001), -cap, cap)
	_turn = move_toward(_turn, rate, dt * (73.0 if seen else 45.0))
	frame_yaw = wrapf(frame_yaw + clampf(_turn * dt, -absf(diff), absf(diff)), -PI, PI)
	widen_deg = lerpf(widen_deg, extra, 1.0 - exp(-10.0 * dt))

func cancel() -> void:
	_dirty = _dirty or held or blend > 0.0
	held = false
	blend = 0.0
	pitch = 0.0
	_elapsed = RETURN_TIME

func release(follow_yaw: float) -> void:
	if not held: return
	# Return from the last displayed angle, not an unpresented input sample.
	# Follow may keep turning during the ease, including across +/-PI.
	if blend == 0.0:
		cancel()
		return
	held = false
	_return_gap = angle_difference(follow_yaw, heading)
	_wanted_pitch = pitch
	_start_blend = blend
	_elapsed = 0.0
	_dirty = true

func receive(event: InputEvent, bounds: Rect2, blocked: bool, follow_yaw: float,surface_size: Vector2=Vector2.ZERO) -> bool:
	var mouse := event as InputEventMouse
	if not mouse: return false
	if blocked or not bounds.has_area():
		cancel()
		return false
	# An already started local drag owns motion and release within this
	# window. Only the initial press must be over the clipped picture.
	if not held and not bounds.has_point(mouse.position): return false
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_RIGHT:
		if button.canceled:
			var owned := held
			cancel()
			return owned
		if not button.pressed:
			if not held: return false
			release(follow_yaw)
			return true
		if not held:
			held = true
			if blend == 0.0: heading = follow_yaw
			_wanted_yaw = heading
			_wanted_pitch = pitch
			_start_blend = blend
			var area := surface_size if surface_size.x>0.0 and surface_size.y>0.0 else bounds.size
			_drag_size = Vector2(maxf(1.0,area.x),maxf(1.0,area.y))
			_elapsed = 0.0
			_dirty = true
		return true
	var motion := event as InputEventMouseMotion
	if not held or not motion: return false
	if (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT) == 0:
		release(follow_yaw)
		return false
	# Match the logical picture, not the scrolled sliver or internal 3D
	# pixel size. Relative motion also stays in the GUI's coordinate space.
	var stride := motion.relative / _drag_size
	_wanted_yaw -= stride.x * TAU * 1.15
	_wanted_pitch = clampf(_wanted_pitch + stride.y * 1.15, -0.371, 0.317)
	_dirty = true
	return true

func pending() -> bool:
	if held: return _dirty or _elapsed < ENTER
	return _dirty or _elapsed < RETURN_TIME

func advance(follow_yaw: float, dt: float) -> void:
	_dirty = false
	if held:
		_elapsed = minf(ENTER, _elapsed + dt)
		blend = lerpf(_start_blend, 1.0, smoothstep(0.0, ENTER, _elapsed))
		var response := 1.0 - exp(-38.0 * dt)
		heading = lerpf(heading, _wanted_yaw, response)
		pitch = lerpf(pitch, _wanted_pitch, response)
		_dirty = absf(heading - _wanted_yaw) + absf(pitch - _wanted_pitch) > 0.0005
	elif _elapsed < RETURN_TIME:
		_elapsed = minf(RETURN_TIME, _elapsed + dt)
		var residual := 1.0 - smoothstep(0.0, RETURN_TIME, _elapsed)
		heading = follow_yaw + _return_gap * residual
		pitch = _wanted_pitch * residual
		blend = _start_blend * residual
	else:
		heading = follow_yaw

# Padded projections of the existing scene, strictly for the camera arm.
# A low lintel lowers the lens; a post retracts it. No physics objects,
# per-corner viewport rays or edits to the shared layout/visibility graph.
func limits(anchor: Vector3, arm: Vector3) -> Vector2:
	var result := Vector2(1.0, HEADROOM)
	var sweep := AABB(anchor, Vector3.ZERO).expand(anchor + arm).grow(0.002)
	sweep.size.y = HEADROOM + 0.003
	var length_sq := maxf(arm.length_squared(), 0.001)
	if not _vicinity.encloses(sweep):
		_vicinity = AABB(anchor - Vector3(7, 0.5, 7), Vector3(14, 4, 14))
		_nearby.clear()
		for obstacle in clearance:
			if _vicinity.intersects(obstacle): _nearby.append(obstacle)
	_overhangs.clear()
	for shell in _nearby:
		if not sweep.intersects(shell): continue
		# First retract at walls. The array order of authored boxes must
		# not let a farther roof constrain an arm that stops before it.
		if shell.position.y - anchor.y > 1.80:
			_overhangs.append(shell)
			continue
		var start := Vector3(anchor.x, shell.get_center().y, anchor.z)
		var hit: Variant = shell.intersects_segment(start, start + arm * result.x)
		if hit == null: continue
		# A shoulder may begin inside the padding of a shallow decoration.
		# Let the arm travel out of it but not across its interior.
		if shell.has_point(start):
			var offset := start - shell.get_center()
			var gap := shell.size * 0.5 - offset.abs()
			var index := 0 if gap.x < gap.z else 2
			if arm[index] * offset[index] >= 0.0: continue
			result.x = 0.0
			continue
		var at: Vector3 = hit
		result.x = minf(result.x, maxf(0.0, (at - start).dot(arm) / length_sq - 0.005))
	for shell in _overhangs:
		var start := Vector3(anchor.x, shell.get_center().y, anchor.z)
		if shell.has_point(start) or shell.intersects_segment(start, start + arm * result.x) != null:
			result.y = minf(result.y, shell.position.y - anchor.y)
	return result
