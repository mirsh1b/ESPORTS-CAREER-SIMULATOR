extends MultiMeshInstance3D
## One ten-metre tree shared by the whole street. Each bough has a dark
## underside, forked tips and a broken cap of snow on its upper surface.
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
	for layer in 16:
		var t := layer/16.
		var count := roundi(13.-6.*t)
		for j in count:
			var a := TAU*j/count+layer*2.39+_rng.randf_range(-.14,.14)
			var radial := Vector3.RIGHT.rotated(UP,a)
			var reach := (2.07-1.89*t)*_rng.randf_range(.76,1.23)
			var start := UP*(1.64+8.68*t+_rng.randf_range(-.18,.18))
			var end := start+radial*reach-UP*(reach*.38-.09)
			if layer > 0 and layer < 15 and (layer+j)%2==0:
				tips.append(end)
			_spray(start,end,radial,reach*.25)
			for side: int in [-1,1]:
				for k in range(0,3,2 if distant else 1):
					var v := radial.rotated(UP,side*(.83-k*.14))
					var stem := start.lerp(end,.13+k*.24)
					var tip := stem+v*reach*_rng.randf_range(.32,.54)-UP*reach*_rng.randf_range(.15,.43)
					_spray(stem,tip,v,reach*.135)
	var leaves := StandardMaterial3D.new()
	leaves.vertex_color_use_as_albedo = true
	leaves.vertex_color_is_srgb = true
	leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaves.roughness = .93
	_tool.set_material(leaves)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _tool.commit()
	_tool.clear()
	multimesh.instance_count = sites.size()
	for i in sites.size():
		var p := sites[i]
		var turn := Basis(UP,2.4*i).scaled(Vector3.ONE*p.y*.1)
		multimesh.set_instance_transform(i,Transform3D(turn,Vector3(p.x,ground,p.z)))

func _spray(stem: Vector3, end: Vector3, axis: Vector3, width: float) -> void:
	var side := axis.cross(UP)*width
	var center := stem.lerp(end,.64)
	var ridge := center+UP*width*.49
	var green := Color("102b32").lerp(Color("386158"),_rng.randf())
	var snow := Color("597790").lerp(Color("e5f1ff"),_rng.randf())
	for signum: int in [-1,1]:
		var edge := center+side*signum
		_triangle(stem,edge,end-UP*width*.77,green)
		_triangle(edge,ridge,end,green.lightened(.05))
		_triangle(stem,ridge,edge,green)
		if _rng.randf()>.22:
			var cap := ridge+UP*.031
			var lip := ridge.lerp(edge,.71)+UP*.019
			_triangle(stem+UP*.03,cap,lip,snow)
			_triangle(cap,lip,end+UP*.025,snow)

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
