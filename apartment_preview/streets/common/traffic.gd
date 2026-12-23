extends Node3D
## Outdoor visual-only traffic. A verified Blender route, shared meshes, no NPCs/colliders.
## Starter and middle recycle offscreen. High has a continuous signal cycle.

const CAR_SCENE: PackedScene = preload("res://apartment_preview/streets/common/car.glb")
const CAR_CLIP := preload("res://apartment_preview/streets/common/car_clip.gd")
const HIGH_EXTRA_PATH := "res://apartment_preview/streets/high/traffic_extra.glb"
const HIGH_SIGNAL_PATH := "res://apartment_preview/streets/high/traffic_signals.gd"
const TICK_RATE: float = 24.0
const STARTER_CAR := Vector3(-8.859, -2.75, -13.85)
const MIDDLE_CAR := Vector3(12.760, -23.745, -30.174)
const HIGH_CAR := Vector3(5.545, -42.825, -56.38)
const SIGNAL_NAMES := ["40 ", "41 ", "42 ", "43 ", "44 "]
# Source P2 Principled emission colours; glTF drops colours for lenses dark on frame 1.
const SIGNAL_COLOURS := ["ff6550", "ffc16a", "7af2ad", "ff7862", "80ffc2"]
const PAINT_NAME := "Bodywork | understated metallic teal-grey"
const BRAKE_NAME := "Animated full-current brake array"

const Avenue:=preload("res://apartment_preview/streets/high/avenue.gd")
var _avenue:Avenue
var _seconds:=0.
var _return_crossing:=false
var _walk_basis:Array[Basis]=[]
var _tier: String = "starter"
var _car: Node3D
var _body: Node3D
var _steer: Array[Node3D] = []
var _roll: Array[Node3D] = []
var _wheel_angles := PackedFloat32Array([0.0,0.0,0.0,0.0])
var _car_brake: StandardMaterial3D
var _brake_last: float = -10.0
var _car_origin := STARTER_CAR
var _road_basis := Basis.IDENTITY
var _road_yaw: float = 0.0
var _phase: float = 0.0
var _phase_end: float = float(CAR_CLIP.FRAME_COUNT - 1)
var _ticks: int = 0
var _recycles: int = 0
var _explicitly_active: bool = true
var _ready_done: bool = false
var _gate: VisibleOnScreenNotifier3D
var _has_screen_signal: bool = false
var _require_first_view: bool = false
var _gate_inside: bool = true
var _has_seen_take: bool = false
var _high_extra: Node3D
var _high_player: AnimationPlayer
var _high_signal_values: Array = []
var _high_root_nodes: Array[Node3D] = []
var _high_root_positions: Array = []
var _high_signal_mats: Array[StandardMaterial3D] = []
var _high_last: Array[float] = []
var _native_animation: StringName
var _last_high_frame: float = -1.0
var _last_signal_frame: int = -1

func configure(id: String) -> void:
	if _ready_done:
		push_error("StreetTraffic.configure must be called before parenting")
		return
	_tier = id.to_lower()
	match _tier:
		"middle":
			_car_origin = MIDDLE_CAR
			_road_yaw = PI
		"high":
			_car_origin = HIGH_CAR
		_:
			_tier = "starter"
			_car_origin = STARTER_CAR
	_road_basis = Basis(Vector3.UP, _road_yaw)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	set_process(false)
	# A graphical viewport can start with the player facing away from all windows.
	# The notifier cannot send screen_exited until its first screen_entered.
	# Headless F5 has no visibility events; its deterministic lifecycle still runs.
	_require_first_view = String(DisplayServer.get_name()).to_lower() != "headless"
	_car = CAR_SCENE.instantiate() as Node3D
	if _car == null:
		push_error("StreetTraffic failed to load exact car scene")
		return
	_car.name = "Hatchback"
	add_child(_car)
	_body = _car.find_child("BodyRig", true, false) as Node3D
	for i in range(4):
		var yaw := _car.find_child("Steer_%d" % i, true, false) as Node3D
		if yaw == null:
			push_error("StreetTraffic missing native wheel pivot %s" % i)
			return
		var spin := yaw.get_node_or_null("Roll_%d" % i) as Node3D
		if spin == null:
			push_error("StreetTraffic missing native wheel roll %s" % i)
			return
		_steer.append(yaw)
		_roll.append(spin)
	if _body == null:
		push_error("StreetTraffic missing exact chassis")
		return
	_install_car_materials()
	if _tier == "high":
		_install_high()
		_avenue=Avenue.new()
		_avenue.name="Avenue"
		add_child(_avenue)
		for walker in _high_root_nodes.slice(1):
			_walk_basis.append(walker.basis if walker else Basis.IDENTITY)
	_install_gate()
	visibility_changed.connect(_refresh)
	_ready_done = true
	_apply_pose()
	_refresh()

func _copy_material(mesh: MeshInstance3D, surface: int) -> StandardMaterial3D:
	var input := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
	if input == null:
		return null
	var outgoing := input.duplicate(false) as StandardMaterial3D
	mesh.set_surface_override_material(surface, outgoing)
	return outgoing

func _install_car_materials() -> void:
	var mesh := _body.find_child("BodySurface", true, false) as MeshInstance3D
	if mesh == null or mesh.mesh == null:
		return
	for i in range(mesh.mesh.get_surface_count()):
		var source := mesh.mesh.surface_get_material(i) as StandardMaterial3D
		if source == null:
			continue
		if source.resource_name.begins_with(BRAKE_NAME):
			_car_brake = _copy_material(mesh, i)
			_car_brake.emission_enabled = true
			_car_brake.emission = Color(0.99, 0.035, 0.009)
		elif source.resource_name.begins_with(PAINT_NAME) and _tier != "middle":
			var paint := _copy_material(mesh, i)
			paint.albedo_color = Color(0.423, 0.298, 0.274) if _tier == "starter" else Color(0.506, 0.522, 0.532)

func _install_high() -> void:
	# Optional in earlier private candidate revisions; no stub meshes or work when absent.
	if not ResourceLoader.exists(HIGH_EXTRA_PATH, "PackedScene"):
		return
	var high := load(HIGH_EXTRA_PATH) as PackedScene
	if high == null:
		return
	_high_extra = high.instantiate() as Node3D
	if _high_extra == null:
		return
	_high_extra.name = "HighActors"
	add_child(_high_extra)
	_high_player = _high_extra.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _high_player != null:
		_high_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for pick in _high_player.get_animation_list():
			if pick != &"RESET":
				_native_animation = pick
				break
		if not _native_animation.is_empty():
			_high_player.play(_native_animation)
			_high_player.advance(0.0)
			var clip := _high_player.get_animation(_native_animation)
			clip.loop_mode = Animation.LOOP_NONE
			_phase_end = 417.0 if clip.length > 17.30 else maxf(_phase_end, roundf(clip.length * TICK_RATE))
	if ResourceLoader.exists(HIGH_SIGNAL_PATH, "Script"):
		var data := load(HIGH_SIGNAL_PATH) as Script
		if data != null:
			var authored := data.get_script_constant_map()
			_high_signal_values = authored.get("EMISSION", [])
			_high_root_positions = authored.get("ROOT_POSITIONS", [])
			for role in ["Bus", "WalkA", "WalkB"]:
				_high_root_nodes.append(_high_extra.find_child(role, true, false) as Node3D)
			_install_high_signals()

func _install_high_signals() -> void:
	_high_signal_mats.resize(SIGNAL_NAMES.size())
	_high_last.resize(SIGNAL_NAMES.size())
	_high_last.fill(-10.0)
	var lenses := _high_extra.find_child("SignalLenses", true, false) as MeshInstance3D
	if lenses == null or lenses.mesh == null:
		return
	for i in range(lenses.mesh.get_surface_count()):
		var source := lenses.mesh.surface_get_material(i) as StandardMaterial3D
		if source == null:
			continue
		for index in range(SIGNAL_NAMES.size()):
			if source.resource_name.begins_with(SIGNAL_NAMES[index]):
				var m := _copy_material(lenses, i)
				if m != null:
					m.emission_enabled = true
					m.emission = Color.html(SIGNAL_COLOURS[index])
					_high_signal_mats[index] = m
				break

func _install_gate() -> void:
	# Enclose every moving pose. Conservative volume: never recycles where a frame can see either end.
	_gate = VisibleOnScreenNotifier3D.new()
	_gate.name = "WholeTrafficRouteVisibility"
	if _tier == "high" and _high_extra != null:
		_gate.aabb = AABB(Vector3(-107.0, -43.2, -74.0), Vector3(214.0, 6.0, 49.0))
	else:
		var left := _car_origin.min(_car_origin + _road_basis * Vector3(22.30, 0.0, 0.0))
		_gate.aabb = AABB(left - Vector3(2.40, 0.20, 1.24), Vector3(27.1, 2.0, 2.65))
	add_child(_gate)
	_gate.screen_entered.connect(_on_screen_entered)
	_gate.screen_exited.connect(_on_screen_exited)

func _on_screen_entered() -> void:
	_has_screen_signal = true
	_gate_inside = true
	_has_seen_take = true
	_refresh()

func _on_screen_exited() -> void:
	_has_screen_signal = true
	_gate_inside = false
	# The whole route is hidden here. Never seek/reset as a consequence of Work suspension.
	if not _avenue and _ready_done and _has_seen_take and _phase >= _phase_end and can_process() and is_visible_in_tree() and _explicitly_active:
		_phase = 0.0
		_recycles += 1
		_has_seen_take = false
		_apply_pose()
	_refresh()

func _refresh() -> void:
	var screen_permitted := _gate_inside if _has_screen_signal else not _require_first_view
	set_process(_ready_done and _explicitly_active and is_visible_in_tree() and screen_permitted and (_avenue!=null or _phase < _phase_end))

func set_traffic_active(enabled: bool) -> void:
	_explicitly_active = enabled
	_refresh()

func set_traffic_tick(tick: int) -> void:
	# The editor/capture QA contract is zero-based: native F126 -> set_traffic_tick(125).
	_phase = clampf(float(tick), 0.0, _phase_end)
	if _ready_done:
		if _avenue:
			_car.visible=true
			_last_high_frame=-1.
			_seconds=_phase/TICK_RATE
			_return_crossing=false
			_avenue.update_positions(_seconds)
		_apply_pose()
	_refresh()

func debug_tick_count() -> int:
	return _ticks

func get_state() -> Dictionary:
	return {
		"tier": _tier, "tick": int(floor(_phase)), "phase": _phase, "end_tick": int(_phase_end),
		"process_ticks": _ticks, "recycles": _recycles,
		"position": _car.position if _car != null else _car_origin, "wheel_angles": _wheel_angles.duplicate(),
		"car_brake": maxf(_brake_last, 0.0), "has_high_actors": _high_extra != null,
		"high_signal_levels": _high_last.duplicate(), "screen_state_known": _has_screen_signal,
		"awaiting_first_screen": _require_first_view and not _has_screen_signal,
		"enabled": _explicitly_active, "is_processing": is_processing(),
		"effective_processing": is_processing() and can_process(),
	}

func _process(delta: float) -> void:
	# During Work inheritance alone disables scheduling; the explicit hook may be used too.
	if not _explicitly_active or not is_visible_in_tree():
		_refresh()
		return
	_ticks += 1
	if _avenue:
		_seconds+=delta
		var cycle_time:=fposmod(_seconds,Avenue.CYCLE)
		_return_crossing=floori(_seconds/Avenue.CYCLE)%2==1
		_phase=minf(cycle_time*TICK_RATE,_phase_end)
		_avenue.update_positions(cycle_time)
		_apply_pose()
		_continue_high(cycle_time)
		return
	_phase = minf(_phase + delta * TICK_RATE, _phase_end)
	_apply_pose()
	if _phase >= _phase_end:
		_refresh()

func set_evening(evening:bool) -> void:
	if _avenue:_avenue.set_evening(evening)

func _continue_high(t:float) -> void:
	# Continue both eastbound vehicles after the last authored key, then
	# bring the bus back under the opposite portal at its initial velocity.
	_car.visible=_seconds<19.
	if _car.visible and _seconds>8.:
		var dt:=_seconds-8.
		var travel:=1.5*dt*dt if dt<4. else 12.*(dt-2.)
		_car.position.x+=travel
		for wheel in _roll:wheel.rotation.z-=travel/.322
		_car.visible=_car.position.x<98.
	if _high_root_nodes.is_empty() or not _high_root_nodes[0]:return
	var bus:=_high_root_nodes[0]
	var elapsed:=t-_phase_end/TICK_RATE
	if elapsed>0.:
		var x:=-17.5514+elapsed*(5.16+.86*elapsed) if elapsed<4. else 16.8486+(elapsed-4.)*12.04
		if x>99.:x=-35.255+(t-Avenue.CYCLE)*10.92
		bus.position.x=x
	bus.visible=bus.position.x>=-100.

func _apply_pose() -> void:
	var c := minf(_phase, float(CAR_CLIP.FRAME_COUNT - 1))
	var k0 := int(floor(c))
	var k1 := mini(k0 + 1, CAR_CLIP.FRAME_COUNT - 1)
	var t := c - float(k0)
	var a := k0 * CAR_CLIP.STRIDE
	var b := k1 * CAR_CLIP.STRIDE
	var m := CAR_CLIP.VALUES
	var p0 := Vector3(m[a], m[a+1], m[a+2])
	var p1 := Vector3(m[b], m[b+1], m[b+2])
	_car.position = _car_origin + _road_basis * p0.lerp(p1,t)
	_car.rotation.y = _road_yaw + lerpf(m[a+3], m[b+3], t)
	_body.position = Vector3(m[a+4],m[a+5],m[a+6]).lerp(Vector3(m[b+4],m[b+5],m[b+6]),t)
	var q0 := Quaternion(m[a+7],m[a+8],m[a+9],m[a+10]).normalized()
	var q1 := Quaternion(m[b+7],m[b+8],m[b+9],m[b+10]).normalized()
	_body.quaternion = q0.slerp(q1,t)
	for i in range(4):
		_steer[i].rotation.y = lerpf(m[a+11+i],m[b+11+i],t)
		var turn := lerpf(m[a+15+i],m[b+15+i],t)
		_wheel_angles[i] = turn
		_roll[i].rotation.z = turn
	var brake := clampf(lerpf(m[a+19],m[b+19],t),0.0,1.0)
	if not is_equal_approx(brake, _brake_last):
		_brake_last = brake
		if _car_brake != null:
			_car_brake.emission_energy_multiplier = 0.085 + 1.52 * brake
	if _high_player != null and not _native_animation.is_empty() and not is_equal_approx(_last_high_frame,_phase):
		_last_high_frame = _phase
		_high_player.seek(_phase / TICK_RATE, true, true)
		_apply_exact_high_roots()
	_apply_high_signal()

func _apply_exact_high_roots() -> void:
	if _high_root_nodes.size() != 3 or _high_root_positions.size() != 418*9:
		return
	# The importer can simplify a 2cm footfall even at the original 24fps.
	# Keep exact actor roots and leave the original imported limb/rolling tracks intact.
	var frame := clampf(_phase,0.0,417.0)
	var k := floori(frame)
	var n := mini(k+1,417)
	var t := frame-float(k)
	for i in range(3):
		var control := _high_root_nodes[i]
		if control == null:
			continue
		var a := k*9+i*3
		var b := n*9+i*3
		var start := Vector3(_high_root_positions[a],_high_root_positions[a+1],_high_root_positions[a+2])
		var end := Vector3(_high_root_positions[b],_high_root_positions[b+1],_high_root_positions[b+2])
		control.position=start.lerp(end,t)
		if i>0 and _walk_basis.size()==2:
			# Alternate the direction of each crossing, starting exactly where
			# the same pedestrian reached the pavement on the previous cycle.
			control.basis=_walk_basis[i-1]
			if _return_crossing:
				control.position.z=_high_root_positions[i*3+2]+_high_root_positions[417*9+i*3+2]-control.position.z
				control.basis=Basis(Vector3.UP,PI)*control.basis

func _apply_high_signal() -> void:
	if _high_signal_values.is_empty():
		return
	var i := mini(floori(_phase), floori(float(_high_signal_values.size()) / float(SIGNAL_NAMES.size())) - 1)
	if i < 0 or i == _last_signal_frame:
		return
	_last_signal_frame = i
	for k in range(SIGNAL_NAMES.size()):
		var v: float = _high_signal_values[i * SIGNAL_NAMES.size() + k]
		if not is_equal_approx(_high_last[k],v):
			_high_last[k] = v
			if _high_signal_mats[k] != null:
				_high_signal_mats[k].emission_energy_multiplier = v
