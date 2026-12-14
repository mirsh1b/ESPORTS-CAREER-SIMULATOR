extends Node3D

## The actual arena backdrop. When opened on its own this scene shows only
## the architecture from a fixed camera: no career, roster, clock or actors.
const Layout = preload("res://scripts/dm_view/layout.gd")
const Court = preload("res://scripts/dm_view/courtyard.gd")
const Dressing = preload("res://scripts/dm_view/dressing.gd")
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
	var dressing := Dressing.new()
	dressing.tone(env, sun)
	get_world_3d().environment = env
	sun.rotation_degrees = Vector3(-48,-32,0)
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
	var court := Court.new()
	add_child(court)
	court.construct(plan)
	clearance = court.lens_bounds
	add_child(dressing)
	dressing.decorate(plan)
	if still:
		var camera := Camera3D.new()
		camera.fov = 58.0
		add_child(camera)
		camera.position = eye
		camera.look_at(focus)
		camera.current = true
