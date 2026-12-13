extends RefCounted
## A small, batched, vertex-painted modeller for the AIM diorama.
## UVs for textiles follow each contour. Flat panels use world-scale UVs.
## All meshes are assembled once, off the animation path.

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _uv := PackedVector2Array()
static var _grain: ImageTexture
static var _finishes := {}


func _point(p: Vector3, n: Vector3, color: Color, uv: Vector2) -> void:
	_vertices.append(p)
	_normals.append(n)
	_colors.append(color)
	_uv.append(uv)


func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var start := _vertices.size()
	var normal := (b - a).cross(d - a).normalized()
	var tex_x := Vector3.RIGHT if absf(normal.x) < 0.75 else Vector3.BACK
	var tex_y := normal.cross(tex_x)
	for point: Vector3 in [a, b, c, d]:
		_point(point, normal, color, Vector2(point.dot(tex_x), point.dot(tex_y)))
	_indices.append_array(PackedInt32Array([start, start + 2, start + 1, start, start + 3, start + 2]))


func _panel(origin: Vector3, u: Vector3, v: Vector3, color: Color) -> void:
	face(origin - u - v, origin + u - v, origin + u + v, origin - u + v, color)


func box(center: Vector3, size: Vector3, color: Color, axes := Basis.IDENTITY) -> void:
	var x := axes.x * size.x * 0.5
	var y := axes.y * size.y * 0.5
	var z := axes.z * size.z * 0.5
	_panel(center + z, x, y, color)
	_panel(center - z, -x, y, color)
	_panel(center + x, y, z, color)
	_panel(center - x, -y, z, color)
	_panel(center + y, z, x, color)
	_panel(center - y, -z, x, color)


func bar(a: Vector3, b: Vector3, width: float, thickness: float, tone: Color) -> void:
	var dir := (b - a).normalized()
	var other := Vector3.BACK if absf(dir.z) < 0.9 else Vector3.UP
	var cross := other.cross(dir).normalized()
	box((a + b) * 0.5, Vector3(a.distance_to(b), width, thickness), tone, Basis(dir, cross, dir.cross(cross)))


# Cross-section: [height, x radius, z radius, optional x/z center,
# optional ambient-occlusion multiplier]. Cloth makes the creases
# asymmetric, without using simulation RNG or mutating match state.
func loft(sections: Array, color: Color, sides := 12, shape := 1.0, cloth := 0.0) -> void:
	var first := _vertices.size()
	var cursor := first
	var step := sides + 1
	var ring := PackedVector3Array()
	for i in sides:
		var angle := TAU * i / sides
		var sx := cos(angle)
		var sz := sin(angle)
		ring.append(Vector3(signf(sx) * pow(absf(sx), shape), 0, signf(sz) * pow(absf(sz), shape)))
	for j in sections.size():
		var s: Array = sections[j]
		var offset := Vector3(s[3] if s.size() > 3 else 0.0, s[0], s[4] if s.size() > 4 else 0.0)
		var scale := Vector3(s[1], 0, s[2])
		var shade := float(s[5]) if s.size() > 5 else 1.0
		var h := float(sections[sections.size() - 1][0]) - float(sections[0][0])
		for i in step:
			var p := ring[i % sides] * scale
			var occlusion := shade
			if cloth > 0.0:
				var az := TAU * i / sides
				var crease := sin(az * 3.0 + j * 2.8) * 0.6 + cos(az * 6.0 + j * 0.19) * 0.4
				p *= 1.0 + crease * cloth * 0.080
				p.y += sin(2.0 * az + j * 1.1 + sin(az) * 0.7) * minf(h * 0.022, 0.016) * cloth
				occlusion *= 1.0 + crease * 0.130 * cloth
			var tint := Color(color.r * occlusion, color.g * occlusion, color.b * occlusion)
			_point(p + offset, Vector3.UP, tint, Vector2(float(i) / sides, p.y + offset.y))
			if i < sides and j > 0:
				_indices.append_array(PackedInt32Array([cursor-step, cursor+1, cursor, cursor-step, cursor-step+1, cursor+1]))
			cursor += 1
	for j in sections.size():
		var base := first + j * step
		for i in sides:
			var lower := base + i - (step if j > 0 else 0)
			var upper := base + i + (step if j < sections.size() - 1 else 0)
			var tangent := _vertices[base + i + 1] - _vertices[base + (i + sides - 1) % sides]
			_normals[base + i] = (_vertices[upper] - _vertices[lower]).cross(tangent).normalized()
		_normals[base + sides] = _normals[base]
	for cap in 2:
		var start := _vertices.size()
		var base := first if cap == 0 else cursor - step
		for i in sides:
			var p := _vertices[base + (i if cap == 1 else sides - i - 1)]
			_point(p, Vector3.UP if cap == 1 else Vector3.DOWN, color, Vector2(p.x, p.z))
		for i in range(1, sides - 1):
			_indices.append_array(PackedInt32Array([start, start + i, start + i + 1]))


# Each entry describes an upright cross-section along a shoe's longitudinal
# axis: x, vertical radius, half-width and height above the outsole.
func cross_sections(sections: Array, color: Color, sides: int, shape: float) -> void:
	var rings := []
	for s: Array in sections:
		rings.append([s[0], s[1], s[2], -s[3]])
	var start := _vertices.size()
	loft(rings, color, sides, shape)
	var turn := Basis(Vector3.BACK, -PI * 0.5)
	for i in range(start, _vertices.size()):
		_vertices[i] = turn * _vertices[i]
		_normals[i] = turn * _normals[i]


# A decorative relief with explicit UVs in the plane of the design. Both
# sides share the swatch. No internal detail, collisions or gameplay state.
func relief(outline: PackedVector2Array, depth: float, shade: Color, bounds: Rect2, z := 0.0) -> void:
	var triangles := Geometry2D.triangulate_polygon(outline)
	for sign_z in [-1, 1]:
		var start := _vertices.size()
		var dir := Vector3(0, 0, sign_z)
		for point in outline:
			var uv := (point - bounds.position) / bounds.size
			_point(Vector3(point.x, point.y, z + sign_z * depth), dir, shade, Vector2(uv.x, 1.0 - uv.y))
		for i in range(0, triangles.size(), 3):
			_indices.append_array(PackedInt32Array([start + triangles[i], start + triangles[i + (2 if sign_z == 1 else 1)], start + triangles[i + (1 if sign_z == 1 else 2)]]))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		face(Vector3(a.x, a.y, z + depth), Vector3(a.x, a.y, z - depth), Vector3(b.x, b.y, z - depth), Vector3(b.x, b.y, z + depth), shade)


static func grain() -> ImageTexture:
	if not _grain:
		var source := FastNoiseLite.new()
		source.seed = 751
		source.frequency = 0.075
		source.fractal_octaves = 5
		source.fractal_gain = 0.62
		var tile := source.get_seamless_image(192, 192)
		tile.generate_mipmaps()
		_grain = ImageTexture.create_from_image(tile)
	return _grain


static func finish(kind: String) -> Material:
	if _finishes.has(kind):
		return _finishes[kind]
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.78
	paint.metallic_specular = 0.18
	if kind == "flat":
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	elif kind == "chrome":
		paint.metallic = 0.48
		paint.roughness = 0.32
		paint.metallic_specular = 0.49
	elif kind in ["cloth", "stone", "wood", "metal"]:
		var layered := ShaderMaterial.new()
		layered.shader = preload("res://scripts/aim_arena/patina.gdshader")
		layered.set_shader_parameter("grain", grain())
		layered.set_shader_parameter("finish", ["cloth", "stone", "wood", "metal"].find(kind))
		_finishes[kind] = layered
		return layered
	_finishes[kind] = paint
	return paint


func attach(parent: Node3D, kind := "cloth") -> MeshInstance3D:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, finish(kind))
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece
