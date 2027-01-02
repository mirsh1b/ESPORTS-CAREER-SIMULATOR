extends Node3D

## The actual arena backdrop. When opened on its own this scene shows only
## the architecture from a fixed camera: no career, roster, clock or actors.
const Layout = preload("res://scripts/dm_view/layout.gd")
const Lighting = preload("res://scripts/arena_lighting.gd")
const Court = preload("res://scripts/dm_view/courtyard.gd")
const Dressing = preload("res://scripts/dm_view/dressing.gd")
const Riad = preload("res://scripts/dm_view/maps/riad.gd")
const Village = preload("res://scripts/dm_view/maps/village.gd")
@export var map_id := Layout.Maps.DUST
@export var eye := Vector3(-2.95, 1.96, 0.55)
@export var focus := Vector3(-0.44, 2.66, -6.35)
var plan: Layout
var clearance: Array[AABB] = []

# One short-lived, resource-only snapshot, e.g. for returning from the
# roster or opening the map just photographed in the lobby. Nothing here
# references an actor, viewport, session, camera, World3D or live node.
const RETAIN_SECONDS := 45.0
static var _last_map := ""
static var _scenery: PackedScene
static var _shells: Array[AABB] = []
static var _ticket := 0
static var _lease_scene := 0
static var _lease_ticket := 0
static var _expiry_ref: WeakRef
static var _expiry_tree := 0
static var _expiry_ticket := 0

func _ready() -> void:
	var still := plan == null
	if still: plan = Layout.new(map_id)
	var sun := DirectionalLight3D.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_enabled = true
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	Dressing.tone(env, sun)
	sun.rotation_degrees = Vector3(-48,-32,0)
	# Keep one sun in the procedural sky. The cool, shadowless fill
	# remains on the scenery and actors but cannot add a second disk.
	var air := sky.sky_material as ProceduralSkyMaterial
	air.sun_angle_max = 17.0
	air.sun_curve = 0.118
	match plan.map_id:
		Layout.Maps.DUST:
			air.sky_horizon_color = Color("#eedfbd")
			air.sky_top_color = Color("#34769c")
			air.sky_curve = 0.24
			env.fog_light_color = Color("#ebd8b7")
			env.fog_density = 0.0022
			sun.rotation_degrees = Vector3(-57,-29,0)
		Layout.Maps.MIRAGE:
			air.sky_top_color = Color("#236da5")
			air.sky_horizon_color = Color("#d6e0d9")
			air.sky_curve = 0.251
			air.sun_angle_max = 12.5
			sun.rotation_degrees = Vector3(-54,32,0)
			sun.light_color = Color("#ffe4bb")
			env.ambient_light_color = Color("#bcdefb")
			env.fog_density = 0.0023
		Layout.Maps.INFERNO:
			air.sun_angle_max = 21.0
			air.sun_curve = 0.137
			sun.rotation_degrees = Vector3(-43,-58,0)
			sun.light_color = Color("#ffdaab")
			env.ambient_light_color = Color("#d2e3fd")
			env.fog_light_color = Color("#dfd5ba")
			air.sky_horizon_color = Color("#e6d9bd")
			air.sky_top_color = Color("#416b93")
	# The original sun and fill were balanced in gamma space. Recover
	# daylight contrast in linear light without lifting the fog or sky.
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		sun.light_energy = 2.14
		env.ambient_light_energy = 0.28
		env.ambient_light_color = env.ambient_light_color.lerp(Color("#93bcf9"), 0.57)
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.065
		env.adjustment_saturation = 1.09
		sun.shadow_blur = 1.45
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 0.94
		env.tonemap_white = 6.0
		env.fog_sky_affect = 0.075
		var clouds := ShaderMaterial.new()
		clouds.shader = preload("res://scripts/daylight.gdshader")
		clouds.set_shader_parameter("solar_axis",sun.basis.z)
		clouds.set_shader_parameter("zenith",air.sky_top_color)
		clouds.set_shader_parameter("horizon",air.sky_horizon_color)
		sky.sky_material = clouds
		sky.process_mode = Sky.PROCESS_MODE_QUALITY
		sky.radiance_size = Sky.RADIANCE_SIZE_256
	get_world_3d().environment = env
	sun.light_specular = 0.40
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 36.0
	sun.shadow_bias = 0.043
	sun.shadow_normal_bias = 0.36
	add_child(sun)
	var back := DirectionalLight3D.new()
	back.rotation_degrees = Vector3(-34,163,0)
	# Cool edge on the unlit shoulder and roofed passages. Reuse the
	# existing shadowless fill; no outline pass or character override.
	back.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	back.light_color = Color("#baddfc")
	back.light_energy = 0.24 if env.tonemap_mode == Environment.TONE_MAPPER_ACES else 0.405
	back.light_specular = 0.31
	add_child(back)
	if plan.atlas:
		sun.light_energy = 4.5 if map_id == Layout.Maps.MIRAGE else 3.1
		env.ambient_light_energy = 0.56
		sun.directional_shadow_max_distance = 72.0 if still else 45.0
	_architecture()
	if still:
		Lighting.contact_shadows(env, true)
		var camera := Camera3D.new()
		camera.fov = 58.0
		add_child(camera)
		camera.position = eye
		camera.look_at(focus)
		camera.current = true

func _architecture() -> void:
	if plan.atlas:
		# Keep the GLB with the displayed world only. Simulation and lobby
		# metadata need the small survey, never both high-res scenes.
		var packed := load(plan.atlas.mesh_path) as PackedScene
		var environment := packed.instantiate() as Node3D
		environment.name = "Architecture"
		add_child(environment)
		return
	if _scenery and _last_map == plan.map_id:
		var saved := _scenery.instantiate() as Node3D
		if saved:
			add_child(saved)
			clearance = _shells.duplicate()
			_keep_briefly()
			return
	# Drop a previous district before allocating the next mesh arrays.
	_forget(_ticket)
	var buildings := Node3D.new()
	buildings.name = "Architecture"
	add_child(buildings)
	var court: Court
	match plan.map_id:
		Layout.Maps.MIRAGE: court = Riad.new()
		Layout.Maps.INFERNO: court = Village.new()
		_: court = Dressing.new()
	buildings.add_child(court)
	court.construct(plan)
	clearance = court.lens_bounds
	# Pack only our static buildings. If packing is unavailable the live
	# scene above is already complete and the next visit just rebuilds it.
	var node_count := _own_parts(buildings,buildings)
	var template := PackedScene.new()
	if template.pack(buildings) == OK and template.get_state().get_node_count() == node_count:
		_scenery = template
		_last_map = plan.map_id
		_shells = clearance.duplicate()
		_keep_briefly()

static func _own_parts(root: Node, branch: Node) -> int:
	var count := 1
	for child in branch.get_children():
		child.owner = root
		count += _own_parts(root,child)
	return count

func _live_stage() -> bool:
	if OS.has_feature("editor") or not plan or plan.get_script()!=Layout: return false
	if map_id!=plan.map_id or map_id not in Layout.Maps.IDS: return false
	var path := "res://scenes/dm/"+map_id
	if scene_file_path!=path+".tscn" and scene_file_path!=path+".scn": return false
	var host := get_parent()
	if not host is SubViewport: return false
	var code: Script = host.get_script()
	return code!=null and code.resource_path in ["res://scripts/dm_view/stage.gd","res://scripts/dm_view/stage.gdc"]

func _keep_briefly() -> void:
	_ticket += 1
	# These are the same static mesh resources already used by the live
	# viewport. Start its return window at teardown, not 45s into a match.
	# Menu photographs and non-stock scenes keep their short entry timer.
	var scene := get_tree().current_scene
	if _live_stage() and is_instance_valid(scene) and not scene.is_queued_for_deletion() and scene.is_ancestor_of(self):
		var scope := scene.get_instance_id()
		if _lease_scene!=scope:
			_lease_scene = scope
			scene.tree_exiting.connect(_end_scene.bind(scope),CONNECT_ONE_SHOT)
		_lease_ticket = _ticket
		tree_exiting.connect(_expire_later.bind(_ticket),CONNECT_ONE_SHOT)
	else:
		_expire_later(_ticket)

static func _end_scene(scope: int) -> void:
	if _lease_scene!=scope: return
	_lease_scene = 0
	_forget(_lease_ticket)

func _expire_later(ticket: int) -> void:
	if ticket!=_ticket or not _scenery: return
	var tree := get_tree()
	if tree==null:
		_forget(ticket)
		return
	if ticket==_lease_ticket:
		var scene := tree.current_scene
		if not is_instance_valid(scene) or scene.is_queued_for_deletion() or scene.get_instance_id()!=_lease_scene:
			_forget(ticket)
			return
	# Rapid revisits rearm one weakly referenced timer, never a queue of
	# pending callbacks. A new stage advances _ticket before this can fire.
	var expiry: SceneTreeTimer = _expiry_ref.get_ref() if _expiry_ref else null
	_expiry_ticket = ticket
	if expiry and _expiry_tree==tree.get_instance_id() and expiry.time_left>0.0:
		expiry.time_left = RETAIN_SECONDS
		return
	expiry = tree.create_timer(RETAIN_SECONDS,true,false,true)
	_expiry_ref = weakref(expiry)
	_expiry_tree = tree.get_instance_id()
	expiry.timeout.connect(_expire.bind(expiry.get_instance_id()),CONNECT_ONE_SHOT)

static func _expire(identity: int) -> void:
	var expiry: SceneTreeTimer = _expiry_ref.get_ref() if _expiry_ref else null
	if not expiry or expiry.get_instance_id()!=identity: return
	_expiry_ref = null
	_forget(_expiry_ticket)

static func _forget(ticket: int) -> void:
	if ticket != _ticket: return
	_last_map = ""
	_scenery = null
	_shells.clear()
