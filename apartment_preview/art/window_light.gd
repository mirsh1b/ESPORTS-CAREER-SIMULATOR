extends RefCounted

const Atmosphere = preload("res://scripts/daylight.gdshader")

const POWER := {&"day":1.0, &"dawn":0.60, &"sunset":0.51, &"evening":0.26, &"night":0.165}
const TINT := {&"day":"ffffff", &"dawn":"ffd9e2", &"sunset":"ffb681", &"evening":"b7d4ff", &"night":"abc9ff"}

static func install(env: Environment, panoramic: bool) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = Atmosphere
	mat.set_shader_parameter("city",panoramic)
	mat.set_shader_parameter("zenith",Color("5288bf"))
	mat.set_shader_parameter("horizon",Color("fce3cc") if panoramic else Color("dde9f6"))
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 5.0
	env.fog_sky_affect = 0.0

static func phase(env: Environment, sun: DirectionalLight3D, tier: StringName, mode: StringName) -> void:
	var evening := mode in [&"evening",&"night"]
	var panoramic := tier == &"high"
	var mat := env.sky.sky_material as ShaderMaterial
	# Winter owns its sky and fog. Use the procedural fallback only when
	# the imported street is unavailable.
	if mat.shader == Atmosphere:
		mat.set_shader_parameter("evening",evening)
		mat.set_shader_parameter("solar_axis",sun.basis.z)
		env.fog_light_color = Color("182944" if evening else "a4b9cf")
	env.background_energy_multiplier = 1.0 if evening else (1.04 if panoramic else 1.18)
	env.ambient_light_color = Color("9bb8e8" if evening else "c3d6ec")
	env.ambient_light_energy = 0.157 if evening else 0.218
	env.tonemap_exposure = 1.26 if evening else 1.07
	sun.light_cull_mask = 1
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.light_color = Color("ffe1b3") * Color(TINT[mode])
	sun.light_energy = (2.45 if panoramic else 3.25) * float(POWER[mode])
	sun.light_specular = 0.66
	sun.light_angular_distance = 1.05
	# Evening light comes from the diffuse window lobes and local fixtures.
	# Parking the key also releases the interior directional shadow pass.
	sun.visible = not evening

static func aperture(source: Dictionary, mode: StringName) -> void:
	source.sky.light_color = Color("c0daff") * Color(TINT[mode])
	source.wash.light_color = Color("cbdff6") * Color(TINT[mode])
	source.sky.light_specular = 0.12
