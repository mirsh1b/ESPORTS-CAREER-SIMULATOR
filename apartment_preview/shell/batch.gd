extends RefCounted
## Compact static builder. Objects share one indexed surface per finish and room.
## All positions are in metres in the apartment's world frame. This avoids
## hundreds of independent draw calls on the radiators, door trim and pipework.

class FaceBatch:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	# Godot fronts are clockwise. Normal determines winding for planar pieces.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3,
			  col_ab := Color.WHITE, col_cd := Color.WHITE) -> void:
		var offset := vertices.size()
		vertices.append_array([a,b,c,d])
		normals.append_array([n,n,n,n])
		colors.append_array([col_ab,col_ab,col_cd,col_cd])
		var w := a.distance_to(b)
		var h := a.distance_to(d)
		uv.append_array([Vector2.ZERO,Vector2(w,0),Vector2(w,h),Vector2(0,h)])
		if (b-a).cross(c-a).dot(n) < 0:
			indices.append_array([offset,offset+1,offset+2,offset,offset+2,offset+3])
		else:
			indices.append_array([offset,offset+2,offset+1,offset,offset+3,offset+2])

	func transform_copy(source: Array, xf: Transform3D) -> void:
		var offset := vertices.size()
		var base_verts: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
		var base_norms: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
		var base_uvs: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
		var base_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
		vertices.append_array(xf * base_verts)
		var norm_frame := xf.basis.inverse().transposed()
		for value in base_norms:
			normals.append((norm_frame * value).normalized())
			colors.append(Color.WHITE)
		uv.append_array(base_uvs)
		for index in base_indices:
			indices.append(offset + index)

	# Curved, contiguous grid. Adjacent rows correspond 1:1. Wrap is
	# around each row, never between the first and last row.
	func skin(rows: Array, wrap: bool, flip: bool) -> void:
		if rows.size() < 2:
			return
		var offset := vertices.size()
		var width: int = rows[0].size()
		var end := rows.size()-1
		var height := 0.0
		for i in rows.size():
			var row: PackedVector3Array = rows[i]
			var after: PackedVector3Array = rows[mini(i+1,end)]
			var before: PackedVector3Array = rows[maxi(i-1,0)]
			if i:
				height += before[0].distance_to(row[0])
			var step := 0.0
			for j in width:
				var prior := (j+width-1)%width if wrap else maxi(j-1,0)
				var next := (j+1)%width if wrap else mini(j+1,width-1)
				var n := (after[j]-before[j]).cross(row[next]-row[prior])
				if n.length_squared() < 1e-14:
					n = (after[j]-before[j]).cross(after[next]-after[prior]+before[next]-before[prior])
				n = n.normalized()
				if flip:
					n = -n
				if j:
					step += row[j-1].distance_to(row[j])
				vertices.append(row[j])
				normals.append(n)
				colors.append(Color.WHITE)
				uv.append(Vector2(step, height))
				if i < end and (wrap or j < width-1):
					var a := offset + i*width + j
					var b := offset + i*width + next
					if not flip:
						indices.append_array([a,b,a+width,b,b+width,a+width])
					else:
						indices.append_array([a,a+width,b,b,a+width,b+width])

	func bake() -> Array:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = vertices
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_COLOR] = colors
		data[Mesh.ARRAY_TEX_UV] = uv
		data[Mesh.ARRAY_INDEX] = indices
		return data

var _source_meshes: Dictionary = {}
var _surfaces: Dictionary = {}
var _zone: Node3D
var _target: Node3D
var _body: StaticBody3D
var materials: Dictionary
var _nonshadow: Dictionary = {}

func _init(target: Node3D, palette: Dictionary) -> void:
	_target = target
	materials = palette
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.vertex_color_use_as_albedo = true
	shade.vertex_color_is_srgb = true
	shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials["occlusion"] = shade
	_nonshadow["occlusion"] = true
	_nonshadow["glass"] = true

func begin(zone_name: String) -> void:
	_zone = Node3D.new()
	_zone.name = zone_name
	_target.add_child(_zone)
	_body = StaticBody3D.new()
	_body.name = "Solid"
	_zone.add_child(_body)

func flush() -> void:
	for key in _surfaces:
		var surface: FaceBatch = _surfaces[key]
		if surface.indices.is_empty():
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface.bake())
		mesh.surface_set_material(0,materials[key])
		var instance := MeshInstance3D.new()
		instance.name = key
		instance.mesh = mesh
		if _nonshadow.has(key):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_zone.add_child(instance)
	if _body.get_child_count() == 0:
		_body.queue_free()
	_surfaces.clear()

func surface(key: String) -> FaceBatch:
	if not _surfaces.has(key):
		_surfaces[key] = FaceBatch.new()
	return _surfaces[key]

func collision(c: Vector3, dims: Vector3, basis := Basis.IDENTITY, label := "Body") -> void:
	var shape := BoxShape3D.new()
	shape.size = dims
	var col := CollisionShape3D.new()
	col.shape = shape
	col.name = label
	col.transform = Transform3D(basis,c)
	_body.add_child(col,true)

func box(c: Vector3, dims: Vector3, key: String, rot := Basis.IDENTITY, solid := false) -> void:
	if solid:
		collision(c,dims,rot,key)
	var half := dims*.5
	var a := rot.x*half.x
	var b := rot.y*half.y
	var d := rot.z*half.z
	var surf := surface(key)
	surf.quad(c-a-b-d,c-a+b-d,c-a+b+d,c-a-b+d,-rot.x)
	surf.quad(c+a-b-d,c+a+b-d,c+a+b+d,c+a-b+d,rot.x)
	surf.quad(c-a-b-d,c-a-b+d,c+a-b+d,c+a-b-d,-rot.y)
	surf.quad(c-a+b-d,c-a+b+d,c+a+b+d,c+a+b-d,rot.y)
	surf.quad(c-a-b-d,c-a+b-d,c+a+b-d,c+a-b-d,-rot.z)
	surf.quad(c-a-b+d,c-a+b+d,c+a+b+d,c+a-b+d,rot.z)

func bounds(a: Vector3, b: Vector3, key: String, solid := false) -> void:
	box((a+b)*.5,(b-a).abs(),key,Basis.IDENTITY,solid)

func _frame(spine: Vector3) -> Basis:
	var up := spine.normalized()
	var ref := Vector3.RIGHT if absf(up.x) < .90 else Vector3.FORWARD
	var cross := ref.cross(up).normalized()
	return Basis(up.cross(cross),up,cross)

func bar(a: Vector3, b: Vector3, width: float, depth: float, key: String, angle := 0.0) -> void:
	box((a+b)*.5,Vector3(width,a.distance_to(b),depth),key,_frame(b-a)*Basis(Vector3.UP,angle))

func tube(a: Vector3, b: Vector3, radius: float, key: String, sides := 12, top := -1.0) -> void:
	var length := a.distance_to(b)
	if length < 1e-5:
		return
	var ratio := 1.0 if top < 0 else top/radius
	var code := Vector2(sides,ratio)
	if not _source_meshes.has(code):
		var raw := CylinderMesh.new()
		raw.height = 1.0
		raw.bottom_radius = 1.0
		raw.top_radius = ratio
		raw.radial_segments = sides
		raw.rings = 0
		_source_meshes[code] = raw.get_mesh_arrays()
	var basis := _frame(b-a)*Basis.from_scale(Vector3(radius,length,radius))
	surface(key).transform_copy(_source_meshes[code],Transform3D(basis,(a+b)*.5))

func oval(c: Vector3, size: Vector3, key: String, sides := 12, rot := Basis.IDENTITY) -> void:
	var code := -sides
	if not _source_meshes.has(code):
		var raw := SphereMesh.new()
		raw.height = 1.0
		raw.radius = .5
		raw.radial_segments = sides
		raw.rings = maxi(4,sides/2)
		_source_meshes[code] = raw.get_mesh_arrays()
	var basis := rot*Basis.from_scale(size)
	surface(key).transform_copy(_source_meshes[code],Transform3D(basis,c))

# Smoothly extruded path, using parallel transport for the section basis.
func line(points: PackedVector3Array, radius: float, key: String, sides := 8) -> void:
	if points.size() < 2:
		return
	var rings: Array = []
	var u := _frame(points[1]-points[0]).x
	for i in points.size():
		var tangent := (points[mini(i+1,points.size()-1)] - points[maxi(i-1,0)]).normalized()
		var v := u.cross(tangent).normalized()
		u = tangent.cross(v)
		var ring := PackedVector3Array()
		for j in sides:
			var angle := TAU*float(j)/float(sides)
			ring.append(points[i] + radius*(cos(angle)*u+sin(angle)*v))
		rings.append(ring)
	surface(key).skin(rings,true,false)

func ring(center: Vector3, across: Vector3, depth: Vector3, steps := 24) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in steps+1:
		pts.append(center+cos(TAU*i/steps)*across+sin(TAU*i/steps)*depth)
	return pts

# Rounded-rectangle loop sections. Each Vector4 = full width, full depth, Y, corner radius.
# Ascending profiles form the outside; descending ones turn a rolled rim into a hollow basin.
func rim(c: Vector3, profiles: Array, key: String, cuts := 5, rot := Basis.IDENTITY, flip := false) -> void:
	var sections: Array = []
	for v: Vector4 in profiles:
		var w := v.x*.5
		var d := v.y*.5
		var r := minf(v.w,minf(w,d))*.9999
		var row := PackedVector3Array()
		for k in 4:
			var mid := (float(k)+.5)*PI*.5
			var x := signf(cos(mid))*(w-r)
			var z := signf(sin(mid))*(d-r)
			for i in cuts+1:
				var a := (float(k)+float(i)/cuts)*PI*.5
				row.append(c + rot*Vector3(x+r*cos(a),v.z,z+r*sin(a)))
		sections.append(row)
	surface(key).skin(sections,true,flip)

func rounded_box(c: Vector3, dims: Vector3, radius: float, key: String, rot := Basis.IDENTITY, cuts := 4) -> void:
	var r := minf(radius,.49*minf(minf(dims.x,dims.y),dims.z))
	var w := dims.x
	var d := dims.z
	var h := dims.y*.5
	rim(c,[
		Vector4(w-2*r,d-2*r,-h,.0002),
		Vector4(w-.5858*r,d-.5858*r,-h+.2929*r,r*.7071),
		Vector4(w,d,-h+r,r),
		Vector4(w,d,h-r,r),
		Vector4(w-.5858*r,d-.5858*r,h-.2929*r,r*.7071),
		Vector4(w-2*r,d-2*r,h,.0002)],key,cuts,rot)
	var a := rot.x*(w*.5-r)
	var b := rot.z*(d*.5-r)
	var up := c+rot.y*h
	var low := c-rot.y*h
	surface(key).quad(up-a-b,up+a-b,up+a+b,up-a+b,rot.y)
	surface(key).quad(low-a-b,low+a-b,low+a+b,low-a+b,-rot.y)

# Narrow contact shade; no realtime shadows or sampled external textures needed.
func feather(a: Vector3, b: Vector3, extent: Vector3, alpha: float) -> void:
	var batch := surface("occlusion")
	var normal := extent.cross(b-a).normalized()
	for i in 3:
		var m := float(i)/3.
		var n := float(i+1)/3.
		batch.quad(a+extent*m,b+extent*m,b+extent*n,a+extent*n,normal,
			Color(.07,.058,.045,alpha*pow(1-m,2.4)),Color(.07,.058,.045,alpha*pow(1-n,2.4)))

func spot(center: Vector3, u: Vector3, v: Vector3, alpha := .32, sides := 20) -> void:
	var batch := surface("occlusion")
	var normal := u.cross(v).normalized()
	for i in sides:
		var ang := TAU*i/sides
		var next := TAU*(i+1)/sides
		var first := u*cos(ang)+v*sin(ang)
		var second := u*cos(next)+v*sin(next)
		batch.quad(center,center,center+first,center+second,normal,
			Color(.07,.058,.045,alpha), Color(.07,.058,.045,0.))
