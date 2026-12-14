extends RefCounted

## Shared, write-once resources for the three architectural backdrops.
## Only plaster/paving varies with the district. No mutable per-session data.
const Maps = preload("res://scripts/dm_view/maps/catalog.gd")
const Geo = preload("res://scripts/aim_arena/geometry.gd")
const Masonry = preload("res://scripts/dm_view/masonry.gdshader")

static var _palette := {}
static var _bulb: BoxMesh

static func block(slug: String) -> Array:
	return [surface(0,slug),surface(1),surface(2),surface(3)]

static func surface(index: int, slug := Maps.DUST) -> ShaderMaterial:
	var key := slug if index == 0 else str(index)
	if _palette.has(key): return _palette[key]
	var finish := ShaderMaterial.new()
	finish.shader = Masonry
	finish.set_shader_parameter("grain",Geo.grain())
	finish.set_shader_parameter("surface",index)
	if index == 0:
		# Soft mineral bloom, in the shader's vertex-paint space.
		match slug:
			Maps.MIRAGE:
				finish.set_shader_parameter("mineral_tint",Vector3(0.905,0.909,0.853))
				finish.set_shader_parameter("paver_scale",Vector2(1.05,1.47))
			Maps.INFERNO:
				finish.set_shader_parameter("mineral_tint",Vector3(0.933,0.861,0.779))
				finish.set_shader_parameter("paver_scale",Vector2(1.95,3.24))
	_palette[key] = finish
	return finish

static func bulb() -> BoxMesh:
	if _bulb: return _bulb
	var emitter := StandardMaterial3D.new()
	emitter.albedo_color = Color("#ffe4b2")
	emitter.emission_enabled = true
	emitter.emission = Color("#ffbf64")
	emitter.emission_energy_multiplier = 0.76
	_bulb = BoxMesh.new()
	_bulb.size = Vector3(0.256,0.175,0.275)
	_bulb.material = emitter
	return _bulb
