extends Node3D
## Shared exterior dressing in Street coordinates. Keep imported resources
## immutable: neighbours use per-instance overrides, even on a tier revisit.
const Skyline := preload("res://apartment_preview/streets/common/skyline.gd")
const Flakes := preload("res://apartment_preview/art/yard_snow.gd")
var _sky := ShaderMaterial.new()
var _skyline := Skyline.new()
var _promenade := preload("res://apartment_preview/streets/common/promenade.gd").new()
var _env: Environment
var _lamps: Array[StandardMaterial3D] = []
var _snow := StandardMaterial3D.new()
var _pane := ShaderMaterial.new()
var _id: StringName

func build(id: StringName, road_y: float, geometry: Node3D, world: WorldEnvironment) -> void:
	_id = id
	_env = world.environment
	_sky.shader = preload("res://apartment_preview/streets/common/winter_sky.gdshader")
	_sky.set_shader_parameter("azimuth", {&"starter":-.215,&"middle":.167,&"high":.158}[id])
	_env.sky.sky_material = _sky
	_env.fog_depth_begin = {&"starter":12.,&"middle":23.,&"high":44.}[id]
	_env.fog_depth_end = {&"starter":103.,&"middle":231.,&"high":615.}[id]
	_env.fog_depth_curve = 1.36
	_env.fog_sky_affect = .025
	_skyline.name = "Skyline"
	add_child(_skyline)
	_skyline.build(id,road_y)
	_promenade.name = "Promenade"
	add_child(_promenade)
	_promenade.build(id,road_y)
	_prepare_lamps(geometry)
	_snow.vertex_color_use_as_albedo = true
	_snow.vertex_color_is_srgb = true
	_snow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_snow.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 2:
		var fall := Flakes.new()
		fall.make(i,_snow)
		add_child(fall)

func _prepare_lamps(geometry: Node3D) -> void:
	var local := {}
	if _id == &"starter":
		_pane.shader = preload("res://apartment_preview/streets/common/panes.gdshader")
	for item: MeshInstance3D in geometry.find_children("*","MeshInstance3D",true,false):
		for i in item.mesh.get_surface_count():
			var source := item.mesh.surface_get_material(i) as StandardMaterial3D
			if not source or not source.emission_enabled:
				continue
			if _id == &"starter" and source.resource_name.ends_with("panes"):
				item.set_surface_override_material(i,_pane)
				continue
			if not local.has(source):
				var lamp := source.duplicate() as StandardMaterial3D
				if _id != &"high":
					lamp.emission *= Color(1.,.92,.78)
				local[source] = lamp
				_lamps.append(lamp)
			item.set_surface_override_material(i,local[source])

func set_evening(evening: bool) -> void:
	_sky.set_shader_parameter("night",float(evening))
	_skyline.set_evening(evening)
	_promenade.set_evening(evening)
	_env.fog_light_color = Color("394773" if evening else "a4b8ce")
	_snow.albedo_color = Color("9db5d4" if evening else "ffffff")
	if _pane.shader:
		_pane.set_shader_parameter("night",float(evening))
	for lamp in _lamps:
		lamp.emission_energy_multiplier = 1.48 if evening else .24
