extends Node3D
## Outdoor visual-only traffic. A verified Blender route, shared meshes, no NPCs/colliders.
## Local cars loop at the street ends. High has a continuous signal cycle.

const Trim := preload("res://apartment_preview/streets/common/vehicle_trim.gd")
const CAR_SCENE: PackedScene = preload("res://apartment_preview/streets/common/car.glb")
const CAR_CLIP := preload("res://apartment_preview/streets/common/car_clip.gd")
const HIGH_EXTRA_PATH := "res://apartment_preview/streets/high/traffic_extra.glb"
const HIGH_SIGNAL_PATH := "res://apartment_preview/streets/high/traffic_signals.gd"
const TICK_RATE: float = 24.0
const STARTER_CAR := Vector3(-8.859, -2.75, -13.23)
const MIDDLE_CAR := Vector3(12.760, -23.745, -33.10)
const HIGH_CAR := Vector3(5.545, -42.825, -56.96)
const SIGNAL_NAMES := ["40 ", "41 ", "42 ", "43 ", "44 "]
# Source P2 Principled emission colours; glTF drops colours for lenses dark on frame 1.
const SIGNAL_COLOURS := ["ff6550", "ffc16a", "7af2ad", "ff7862", "80ffc2"]
const PAINT_NAME := "Bodywork | understated metallic teal-grey"
const BRAKE_NAME := "Animated full-current brake array"

const Avenue:=preload("res://apartment_preview/streets/high/avenue.gd")
var _avenue:Avenue
var _seconds:=0.
var _return_crossing:=false
const Pedestrian := preload("res://apartment_preview/streets/common/pedestrian.gd")
var _walkers: Array[Pedestrian.Walk] = []
var _residents: Array[Pedestrian.Walk] = []
var _routes: Array[Vector3] = [] # initial x, signed metres per second, half-length
var _tier: String = "starter"
var _car: Node3D
var _local_car: Node3D
var _third_car: MeshInstance3D
var _oncoming: Node3D
var _body: Node3D
var _steer: Array[Node3D] = []
var _roll: Array[Node3D] = []
var _wheel_angles := PackedFloat32Array([0.0,0.0,0.0,0.0])
var _running_lights: ShaderMaterial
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
var _high_extra: Node3D
var _high_player: AnimationPlayer
var _high_signal_values: Array = []
var _high_root_nodes: Array[Node3D] = []
var _high_root_positions: Array = []
var _high_signal_mats: Array[StandardMaterial3D] = []
var _high_last: Array[float] = []
var _native_animation: StringName
var _pool := preload("res://apartment_preview/streets/common/motor_pool.gd").new()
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
	if _tier == "starter":
		_install_hatchback()
		if not _body: return
		_park(-9.24,"66737c",&"estate")
		_park(3.21,"34565b",&"saloon")
		_park(14.86,"c5b394",&"estate")
		_local_car = _pool.vehicle(&"saloon","ceb580")
	else:
		var model := &"crossover" if _tier=="middle" else &"wedge"
		_car = _pool.vehicle(model,"276068" if _tier=="middle" else "ffbd05")
		add_child(_car)
		_running_lights = _pool.optics.back()
		for i in _car.mesh.get_surface_count():
			var mat: Material = _car.mesh.surface_get_material(i)
			if mat.resource_name == "red": _car_brake = mat as StandardMaterial3D
		if _tier=="middle":
			_local_car = _pool.vehicle(&"fastback","bed1da")
	if _local_car:
		_third_car = _pool.vehicle(&"panel_van","e2d9bf") if _tier=="starter" else _pool.vehicle(&"ski_wagon","314d79")
		add_child(_third_car)
		_third_car.rotation.y = _road_yaw
		add_child(_local_car,true)
		_local_car.rotation.y = _road_yaw
	if _tier=="middle":
		_oncoming = _pool.vehicle(&"fastback","a03937")
		add_child(_oncoming,true)
	if _tier == "high":
		_install_high()
		_avenue=Avenue.new()
		_avenue.name="Avenue"
		add_child(_avenue)
		_install_walkers()
	_install_residents()
	_install_gate()
	visibility_changed.connect(_refresh)
	_ready_done = true
	_apply_pose()
	_refresh()

func _install_hatchback() -> void:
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
	_running_lights = _pool.fit_lights(_car,2.17,.624,.719,.765)
	_pool.contact(_car,Vector2(5.66,2.93),.042)

func _copy_material(mesh: MeshInstance3D, surface: int) -> StandardMaterial3D:
	var input := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
	if input == null:
		return null
	var outgoing := input.duplicate(false) as StandardMaterial3D
	mesh.set_surface_override_material(surface, outgoing)
	return outgoing

func _install_car_materials() -> void:
	var paint := _pool.finish("8b322b")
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
		elif source.resource_name.begins_with(PAINT_NAME):
			mesh.set_surface_override_material(i,paint)
		elif "glass" in source.resource_name.to_lower():
			mesh.set_surface_override_material(i,_pool.finish("122333",true))

	var lights := StandardMaterial3D.new()
	lights.albedo_color = Color("cceaff")
	lights.emission_enabled = true
	lights.emission = lights.albedo_color
	lights.emission_energy_multiplier = .42
	_pool.lamps.append(lights)
	Trim.new().hatchback(_body,paint,lights,_car_brake)

func _park(x: float, paint: String, model: StringName) -> void:
	var car := _pool.vehicle(model,paint,true)
	car.position = Vector3(x,_car_origin.y,-15.86)
	car.rotation.y = PI
	car.name = "Parked_"+String(model)
	add_child(car,true)

func _install_walkers() -> void:
	if _high_root_nodes.size()!=3: return
	for i in 2:
		var actor := _high_root_nodes[i+1]
		if actor: actor.hide()
		var walker := Pedestrian.create("287082" if i==0 else "ac4932","ae844d" if i==0 else "e6c6a9",2 if i==0 else 3)
		add_child(walker,true)
		walker.scale = Vector3.ONE*(1.025 if i==0 else .958)
		walker.set_process(false)
		_walkers.append(walker)

func _resident(at: Vector3, coat: String, scarf: String, style: int, height: float, speed: float, yaw := 0.) -> void:
	var actor := Pedestrian.create(coat,scarf,style)
	add_child(actor,true)
	actor.position = at
	actor.rotation.y = PI if speed<0. else yaw
	actor.scale = Vector3.ONE*height
	_residents.append(actor)
	_routes.append(Vector3(at.x,speed,49. if _tier=="high" else 29.))

func _install_residents() -> void:
	match _tier:
		"starter":
			# One-way along the narrow pavement, away from poles and benches.
			_resident(Vector3(-2.59,-2.682,-18.49),"b8522e","d6b078",0,1.,1.23)
			_resident(Vector3(3.43,-2.682,-18.49),"334f67","ba6540",2,1.033,1.23)
			_resident(Vector3(-16.52,-2.682,-18.49),"693a4c","cfad83",1,.934,1.23)
			_resident(Vector3(18.9,-2.682,-18.49),"476254","e4bb83",4,.983,1.23)
		"middle":
			_resident(Vector3(3.8,-23.637,-27.826),"264857","db8456",4,1.018,0.,1.85)
			_resident(Vector3(.68,-23.637,-36.36),"935644","debfa7",6,.965,0.,-2.03)
			_resident(Vector3(-3.11,-23.637,-38.57),"33516b","dfb882",5,1.,0.,-.81)
			_resident(Vector3(-.25,-23.637,-26.025),"336c70","e4d7b5",2,1.04,-1.34)
			_resident(Vector3(12.1,-23.637,-26.05),"993f48","edc48b",3,.94,-1.34)
			_resident(Vector3(-13.1,-23.637,-26.05),"675044","ce956a",1,.985,-1.34)
		"high":
			_resident(Vector3(9.5,-42.687,-69.43),"723952","d1a878",1,.94,0.,-1.16)
			_resident(Vector3(15.6,-42.687,-69.43),"38584e","ddae72",4,1.036,0.,-1.99)
			# Two clear strips in the pedestrian plaza between seat and lamp rows.
			_resident(Vector3(2.2,-42.76,-38.55),"b07336","424451",3,.98,1.22)
			_resident(Vector3(-21.41,-42.76,-38.55),"325264","bd7441",2,1.02,1.22)
			_resident(Vector3(14.43,-42.76,-37.49),"8b3931","e2d6c6",5,1.,-1.31)
			_resident(Vector3(-4.42,-42.76,-37.49),"3f474f","a65b43",4,1.04,-1.31)

func _pose_residents() -> void:
	for i in _residents.size():
		var route := _routes[i]
		var person := _residents[i]
		var travel := route.y*_seconds
		person.position.x = wrapf(route.x+travel,-route.z,route.z)
		if _tier=="starter":
			var x := person.position.x
			# Pass behind the parked wheels and in front of the shelter uprights.
			person.position.z = -18.49-.094*exp(-.27*(x+7.61)*(x+7.61))+.095*smoothstep(8.7,9.42,x)
		person.pose_on_route(absf(travel),float(route.y!=0.),_seconds)

func _dress_actors() -> void:
	for mesh: MeshInstance3D in _high_extra.find_children("*","MeshInstance3D",true,false):
		if mesh.name == &"StreetWaitingFigures":
			mesh.hide()
			continue
		for i in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if not source: continue
			var key := source.resource_name
			var color := ""
			if key.begins_with("25 "): color = "12575f"
			elif key.begins_with("24 "): color = "d1d8ce"
			elif key.begins_with("27"):
				mesh.set_surface_override_material(i,_pool.finish("132635",true))
			if color:
				var bodywork := _copy_material(mesh,i)
				bodywork.albedo_color = Color(color)
				bodywork.clearcoat_enabled = false
				bodywork.roughness = .39
	var bus := _high_extra.find_child("Bus",true,false) as Node3D
	if bus:
		Trim.new().bus(bus,_pool.finish("142d40",true))
		_pool.fit_lights(bus,5.84,.92,1.27,1.23)
		_pool.contact(bus,Vector2(13.45,3.8),.044)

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
	_dress_actors()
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
		_gate.aabb = AABB(Vector3(-41.,_car_origin.y-.2,_car_origin.z-6.),Vector3(82.,2.6,14.))
	add_child(_gate)
	_gate.screen_entered.connect(_on_screen_entered)
	_gate.screen_exited.connect(_on_screen_exited)

func _on_screen_entered() -> void:
	_has_screen_signal = true
	_gate_inside = true
	_refresh()

func _on_screen_exited() -> void:
	_has_screen_signal = true
	_gate_inside = false
	_refresh()

func _refresh() -> void:
	var screen_permitted := _gate_inside if _has_screen_signal else not _require_first_view
	set_process(_ready_done and _explicitly_active and is_visible_in_tree() and screen_permitted)

func set_traffic_active(enabled: bool) -> void:
	_explicitly_active = enabled
	_refresh()

func set_traffic_tick(tick: int) -> void:
	# The editor/capture QA contract is zero-based: native F126 -> set_traffic_tick(125).
	_phase = clampf(float(tick), 0.0, _phase_end)
	if _ready_done:
		_seconds = _phase/TICK_RATE
		if _avenue:
			_car.visible=true
			_last_high_frame=-1.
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
	_seconds += delta
	_recycles = floori(_seconds/LOCAL_CYCLE)
	_phase = minf(fposmod(_seconds,LOCAL_CYCLE)*TICK_RATE,_phase_end)
	_apply_pose()

# Complete the authored stop-and-go clip with a smooth departure and
# arrival at the opposite edge. The other cars use staggered starts.
const LOCAL_CYCLE := 20.
const EDGE := 36.
const CLIP_METRES := 22.30

func _local_distance(t: float) -> float:
	if t<8.:
		var frame := minf(t*TICK_RATE,_phase_end)
		var k := floori(frame)
		var j := mini(k+1,CAR_CLIP.FRAME_COUNT-1)
		return lerpf(CAR_CLIP.VALUES[k*CAR_CLIP.STRIDE],CAR_CLIP.VALUES[j*CAR_CLIP.STRIDE],frame-k)
	var start_x := _car_origin.x*_road_basis.x.x
	if t<14.:
		return CLIP_METRES+(EDGE-start_x-CLIP_METRES)*pow((t-8.)/6.,2.)
	return -(EDGE+start_x)*pow((LOCAL_CYCLE-t)/6.,2.)

func _local_flow() -> void:
	var t := fposmod(_seconds,LOCAL_CYCLE)
	if t>=8.:
		var travel := _local_distance(t)
		_car.position = _car_origin+_road_basis.x*travel
		for i in _roll.size():
			_wheel_angles[i] = -travel/.322
			_roll[i].rotation.z = _wheel_angles[i]
	_third_car.position = _car_origin+_road_basis.x*_local_distance(fposmod(t+LOCAL_CYCLE*.25,LOCAL_CYCLE))
	var next := fposmod(t+LOCAL_CYCLE*.5,LOCAL_CYCLE)
	_local_car.position = _car_origin+_road_basis.x*_local_distance(next)
	if _oncoming:
		_oncoming.position = Vector3(wrapf(-16.5+_seconds*7.2,-EDGE,EDGE),MIDDLE_CAR.y,-29.86)

func set_sun(direction: Vector3, daylight: float) -> void:
	var cast := Vector2(direction.x,direction.z).normalized()*1.34
	for actor: Pedestrian.Walk in _walkers+_residents:
		actor.shadow.set_shader_parameter("sunlight",cast)
		actor.shadow.set_shader_parameter("daylight",daylight)

func set_evening(evening:bool) -> void:
	_pool.set_evening(evening)
	for actor: Pedestrian.Walk in _walkers+_residents:
		var material := actor.body.material_override as ShaderMaterial
		material.set_shader_parameter("dusk",float(evening))
	if _avenue:_avenue.set_evening(evening)

func _continue_high(t:float) -> void:
	# Continue both eastbound vehicles after the last authored key, then
	# bring the bus back under the opposite portal at its initial velocity.
	_car.visible=_seconds<19.
	if _car.visible and _seconds>8.:
		var dt:=_seconds-8.
		var travel:=1.5*dt*dt if dt<4. else 12.*(dt-2.)
		_car.position.x+=travel
		_update_roll()
		_car.visible=_car.position.x<98.
	if _high_root_nodes.is_empty() or not _high_root_nodes[0]:return
	var bus:=_high_root_nodes[0]
	var elapsed:=t-_phase_end/TICK_RATE
	if elapsed>0.:
		var x:=-17.5514+elapsed*(5.16+.86*elapsed) if elapsed<4. else 16.8486+(elapsed-4.)*12.04
		if x>99.:x=-35.255+(t-Avenue.CYCLE)*10.92
		bus.position.x=x
	bus.visible=bus.position.x>=-100.

func _update_roll() -> void:
	var dim: Vector4 = _pool.Coachwork.DIM[_car.mesh.resource_name]
	_wheel_angles.fill(-_car.position.x*_road_basis.x.x/dim.w)

func _apply_pose() -> void:
	_pose_residents()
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
	if _body:
		_body.position = Vector3(m[a+4],m[a+5],m[a+6]).lerp(Vector3(m[b+4],m[b+5],m[b+6]),t)
		var q0 := Quaternion(m[a+7],m[a+8],m[a+9],m[a+10]).normalized()
		var q1 := Quaternion(m[b+7],m[b+8],m[b+9],m[b+10]).normalized()
		_body.quaternion = q0.slerp(q1,t)
		for i in range(4):
			_steer[i].rotation.y = lerpf(m[a+11+i],m[b+11+i],t)
			var turn := lerpf(m[a+15+i],m[b+15+i],t)
			_wheel_angles[i] = turn
			_roll[i].rotation.z = turn
	if _local_car: _local_flow()
	if not _body: _update_roll()
	var brake := clampf(lerpf(m[a+19],m[b+19],t),0.0,1.0)
	if not is_equal_approx(brake, _brake_last):
		_brake_last = brake
		_running_lights.set_shader_parameter("brake",brake)
		if _car_brake != null:
			_car_brake.emission_energy_multiplier = (.085 if _body else 1.65) + 1.52 * brake
	if _high_player != null and not _native_animation.is_empty() and not is_equal_approx(_last_high_frame,_phase):
		_last_high_frame = _phase
		_high_player.seek(_phase / TICK_RATE, true, true)
	# Keep breathing and turning at the kerb after the last imported key.
	if _high_player: _apply_exact_high_roots()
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
		if i>0 and _walkers.size()==2:
			var first: float = _high_root_positions[i*3+2]
			var last: float = _high_root_positions[417*9+i*3+2]
			var distance := absf(control.position.z-first)
			if _return_crossing:
				control.position.z = first+last-control.position.z
			var walker := _walkers[i-1]
			walker.position = control.position
			var elapsed := fposmod(_seconds,Avenue.CYCLE)
			var turn := smoothstep(21.+i,22.64+i,elapsed)
			var facing := (PI*.5 if i==1 else -PI*.5) + (PI if _return_crossing else 0.)
			walker.rotation.y = facing+PI*turn
			var remaining := absf(last-first)-distance
			walker.pose_on_route(distance,smoothstep(0.,.39,minf(distance,remaining)),_seconds)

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
