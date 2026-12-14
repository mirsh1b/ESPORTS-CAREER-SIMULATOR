extends Node3D

## The actual arena backdrop. When opened on its own this scene shows only
## the architecture from a fixed camera: no career, roster, clock or actors.
const Layout = preload("res://scripts/dm_view/layout.gd")
const Court = preload("res://scripts/dm_view/courtyard.gd")
const Dressing = preload("res://scripts/dm_view/dressing.gd")
const Riad = preload("res://scripts/dm_view/maps/riad.gd")
const Village = preload("res://scripts/dm_view/maps/village.gd")
@export var map_id := Layout.Maps.DUST
@export var eye := Vector3(-38.3, 2.45, 6.7)
@export var focus := Vector3(-26.0, 1.84, -2.6)
var plan: Layout
var clearance: Array[AABB] = []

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
	var court: Court
	match plan.map_id:
		Layout.Maps.MIRAGE:
			court = Riad.new()
			sun.rotation_degrees = Vector3(-54,32,0)
			sun.light_color = Color("#ffe4bb")
			env.ambient_light_color = Color("#bcdefb")
			env.fog_density = 0.0023
		Layout.Maps.INFERNO:
			court = Village.new()
			sun.rotation_degrees = Vector3(-43,-58,0)
			sun.light_color = Color("#ffdaab")
			env.ambient_light_color = Color("#d2e3fd")
			env.fog_light_color = Color("#dfd5ba")
			var air := sky.sky_material as ProceduralSkyMaterial
			air.sky_horizon_color = Color("#e6d9bd")
			air.sky_top_color = Color("#416b93")
		_:
			court = Court.new()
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
	back.light_color = Color("#baddfc")
	back.light_energy = 0.405
	back.light_specular = 0.31
	add_child(back)
	add_child(court)
	court.construct(plan)
	clearance = court.lens_bounds
	if plan.map_id == Layout.Maps.DUST:
		var dressing := Dressing.new()
		add_child(dressing)
		dressing.decorate(plan)
	if still:
		var camera := Camera3D.new()
		camera.fov = 58.0
		add_child(camera)
		camera.position = eye
		camera.look_at(focus)
		camera.current = true
