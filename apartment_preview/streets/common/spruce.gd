extends MultiMeshInstance3D
## A single instanced, ten-metre spruce. Folded sprays droop under snow.
## Keep the branch tips in local space for the existing strings of lights.
const UP := Vector3.UP
var _tool := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
var tips := PackedVector3Array()

func plant(sites: Array[Vector3], ground: float, distant: bool) -> void:
	_rng.seed = 336061
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := Vector3.RIGHT.rotated(UP,i*TAU/8.)
		var b := a.rotated(UP,TAU/8.)
		_triangle(a*.19,b*.19,UP*9.7,Color("493330"))
	var trunk := StandardMaterial3D.new()
	trunk.vertex_color_use_as_albedo = true
	trunk.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tool.set_material(trunk)
	var tree := _tool.commit()
	_tool.clear()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in 19:
		var t := layer/19.
		var count := roundi(14.-7.*t)
		for j in count:
			var a := TAU*j/count+layer*2.39+_rng.randf_range(-.14,.14)
			var radial := Vector3.RIGHT.rotated(UP,a)
			var reach := (2.07-1.89*t)*_rng.randf_range(.76,1.23)
			var start := UP*(1.64+8.68*t+_rng.randf_range(-.18,.18))
			var end := start+radial*reach-UP*(reach*.38-.09)
			if layer > 0 and layer < 15 and (layer+j)%2==0:
				tips.append(end)
			_spray(start,end,radial,reach*.36)
			if not distant:
				var fork := radial.rotated(UP,.68)
				_spray(start.lerp(end,.31),end+fork*reach*.17-UP*reach*.22,fork,reach*.23)
	var leaves := StandardMaterial3D.new()
	leaves.albedo_texture = preload("res://apartment_preview/streets/textures/spruce.png")
	leaves.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaves.alpha_scissor_threshold = .36
	leaves.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	leaves.vertex_color_use_as_albedo = true
	leaves.vertex_color_is_srgb = true
	leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaves.roughness = .93
	_tool.set_material(leaves)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _tool.commit(tree)
	_tool.clear()
	multimesh.instance_count = sites.size()
	for i in sites.size():
		var p := sites[i]
		var turn := Basis(UP,2.4*i).scaled(Vector3.ONE*p.y*.1)
		multimesh.set_instance_transform(i,Transform3D(turn,Vector3(p.x,ground,p.z)))

func _spray(stem: Vector3, end: Vector3, axis: Vector3, width: float) -> void:
	var side := axis.cross(UP)*width
	var tint := Color.WHITE*_rng.randf_range(.66,1.)
	tint.a = 1.
	# Two folded halves keep the center line above tips on both sides.
	for hand: int in [-1,1]:
		var edge := side*hand-UP*width*_rng.randf_range(.6,1.34)
		var normal := (end-stem).cross(edge).normalized()
		_tool.set_normal(normal if normal.y>0. else -normal)
		_tool.set_color(tint)
		var u := .5+.5*hand
		for point: Vector2 in [Vector2(.5,0.),Vector2(u,0.),Vector2(u,1.),Vector2(u,1.),Vector2(.5,1.),Vector2(.5,0.)]:
			_tool.set_uv(point)
			_tool.add_vertex(stem.lerp(end,point.y)+(edge if point.x==u else Vector3.ZERO))

func _triangle(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	_tool.set_color(tint)
	_tool.set_normal(normal if normal.y>0. else -normal)
	_tool.add_vertex(a)
	if normal.y>0.:
		_tool.add_vertex(c)
		_tool.add_vertex(b)
	else:
		_tool.add_vertex(b)
		_tool.add_vertex(c)
