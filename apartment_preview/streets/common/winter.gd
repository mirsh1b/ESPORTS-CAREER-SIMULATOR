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
var _background: ShaderMaterial
var _pane := ShaderMaterial.new()
var _id: StringName

func build(id: StringName, road_y: float, geometry: Node3D, world: WorldEnvironment) -> void:
	_id = id
	_env = world.environment
	_sky.shader = preload("res://apartment_preview/streets/common/winter_sky.gdshader")
	_sky.set_shader_parameter("cirrus",preload("res://apartment_preview/streets/textures/clouds.png"))
	_sky.set_shader_parameter("azimuth", {&"starter":-.215,&"middle":.12,&"high":.158}[id])
	_env.sky.sky_material = _sky
	_env.fog_depth_begin = {&"starter":12.,&"middle":23.,&"high":44.}[id]
	_env.fog_depth_end = {&"starter":103.,&"middle":231.,&"high":615.}[id]
	_env.fog_depth_curve = 1.36
	_env.fog_sky_affect = .025
	_skyline.name = "Skyline"
	add_child(_skyline)
	# Keep the pavement fixed when adapting the neighbouring storey height.
	# The shared mesh resources themselves are never modified.
	if id == &"middle":
		# These material groups contain only the old frozen pedestrian trio
		# and pram. The traffic clock now owns their articulated replacements.
		for mannequin in geometry.find_children("M_pedestrian_*","MeshInstance3D",true,false):
			mannequin.hide()
		geometry.scale.y = Skyline.STOREY_RATIO
		geometry.position.y = road_y*(1.-Skyline.STOREY_RATIO)
	_skyline.build(id,road_y)
	_promenade.name = "Promenade"
	add_child(_promenade)
	_promenade.build(id,road_y)
	if id == &"high":
		_background = _skyline._facade.duplicate() as ShaderMaterial
		_background.set_shader_parameter("projected",true)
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
			if source and _background and source.resource_name.begins_with("P2 lifted wall geometry"):
				item.set_surface_override_material(i,_background)
				continue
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

func set_phase(mode: StringName, fade: float) -> void:
	_sky.set_shader_parameter("night",float(fade == 1.))
	_sky.set_shader_parameter("twilight",1. if mode == &"sunset" else (-1. if mode == &"dawn" else 0.))
	_sky.set_shader_parameter("midnight",mode == &"night")
	_skyline.set_phase(fade,mode == &"night",mode == &"dawn")
	_promenade.set_evening(mode != &"day",fade)
	var haze: String = {&"day":"9fb8d0",&"dawn":"b992ad",&"sunset":"be7469",
		&"evening":"394773",&"night":"182951"}[mode]
	_env.fog_light_color = Color(haze)
	_snow.albedo_color = Color.WHITE.lerp(Color("9db5d4"),fade)
	if _background:
		_background.set_shader_parameter("night",fade)
		_background.set_shader_parameter("late",mode==&"night")
	if _pane.shader:
		_pane.set_shader_parameter("night",fade)
		_pane.set_shader_parameter("late",mode == &"night")
	for lamp in _lamps:
		lamp.emission_energy_multiplier = lerpf(.18,1.48,fade)
