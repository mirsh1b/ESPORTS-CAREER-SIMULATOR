extends Node3D

## The actual arena backdrop. When opened on its own this scene shows only
## the architecture from a fixed camera: no career, roster, clock or actors.
const Layout = preload("res://scripts/dm_view/layout.gd")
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
	get_world_3d().environment = env
	sun.light_specular = 0.40
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 36.0
	sun.shadow_bias = 0.043
	sun.shadow_normal_bias = 0.457
	add_child(sun)
	var back := DirectionalLight3D.new()
	back.rotation_degrees = Vector3(-34,163,0)
	# Cool edge on the unlit shoulder and roofed passages. Reuse the
	# existing shadowless fill; no outline pass or character override.
	back.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	back.light_color = Color("#baddfc")
	back.light_energy = 0.405
	back.light_specular = 0.31
	add_child(back)
	_architecture()
	if still:
		var camera := Camera3D.new()
		camera.fov = 58.0
		add_child(camera)
		camera.position = eye
		camera.look_at(focus)
		camera.current = true

func _architecture() -> void:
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

func _keep_briefly() -> void:
	_ticket += 1
	var expiry := get_tree().create_timer(RETAIN_SECONDS,true,false,true)
	expiry.timeout.connect(_forget.bind(_ticket),CONNECT_ONE_SHOT)

static func _forget(ticket: int) -> void:
	if ticket != _ticket: return
	_last_map = ""
	_scenery = null
	_shells.clear()
