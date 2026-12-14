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
static var _rings := {}
static var _folds := {}

# Opt-in scratch space for one set of static facade batches. Their first
# run of panels always starts at vertex zero, in the same quad order.
class FacePrefix:
	var vertices := 0
	var indices := PackedInt32Array()

# Scratch for ONE synchronous cold build of the stock DM roster. The six
# dyed pieces share contour topology within each uniform family, never
# paint, materials, instances or a resource obtained back from the GPU.
class StockContours:
	var cuts := {}
	var vertices := 0

class StockCut:
	var sections: Array
	var sides: int
	var shape: float
	var cloth: float
	var first_index: int
	var gain: PackedFloat64Array
	var vertices: PackedVector3Array
	var normals: PackedVector3Array
	var uv: PackedVector2Array
	var indices: PackedInt32Array

var _stock: StockContours
var _stock_piece := 0

# Only an opted-in quad prefix ever keeps spare vertices. Layout code
# cannot see them: before mixed topology or attach, restore exact sizes.
const PREFILL_STEP := 128
var _prefix: FacePrefix
var _panel_vertices := 0

func _init(prefix: FacePrefix=null) -> void:
	_prefix = prefix


func _point(p: Vector3, n: Vector3, color: Color, uv: Vector2) -> void:
	_vertices.append(p)
	_normals.append(n)
	_colors.append(color)
	_uv.append(uv)


# Consecutive triangles in the original winding order. The caller
# reserves the exact destination range, avoiding two arrays per quad.
func _quad(at: int, a: int, b: int, c: int, d: int) -> void:
	_indices[at] = a
	_indices[at+1] = c
	_indices[at+2] = b
	_indices[at+3] = a
	_indices[at+4] = d
	_indices[at+5] = c


# No prefix may survive a change of topology. Give this mesh a separate
# slice before writing any subsequent strips, caps, reliefs or panels.
func _seal_faces() -> void:
	if _prefix==null: return
	var vertices := _panel_vertices
	if vertices!=_vertices.size(): _size_attributes(vertices)
	var needed := (vertices >> 2)*6
	if _prefix.vertices<vertices:
		_indices = _prefix.indices
		var at := _indices.size()
		_indices.resize(needed)
		for start in range(_prefix.vertices,vertices,4):
			_quad(at,start,start+1,start+2,start+3)
			at += 6
		_prefix.vertices = vertices
		_prefix.indices = _indices
	_indices = _prefix.indices.slice(0,needed)
	_prefix = null


# The object is private to the builder. Reserve one contiguous block for a
# box or panel run, even when it follows unrelated lofts or cap triangles.
# The vertex and index cursors are independent in these mixed surfaces.
func _reserve_faces(start: int, at: int, count: int) -> void:
	var size := start + count*4
	if _prefix!=null:
		_panel_vertices = size
		if size<=_vertices.size(): return
		# Two boxes or a handful of panels need no spare page. Long static
		# facade runs grow by one page, not four resizes per primitive.
		if size>48: size += posmod(-size,PREFILL_STEP)
	_vertices.resize(size)
	_normals.resize(size)
	_colors.resize(size)
	_uv.resize(size)
	if _prefix==null: _indices.resize(at + count*6)


func _write_face(start: int, at: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var normal := (b - a).cross(d - a).normalized()
	var tex_x := Vector3.RIGHT if absf(normal.x) < 0.75 else Vector3.BACK
	var tex_y := normal.cross(tex_x)
	_vertices[start] = a
	_vertices[start+1] = b
	_vertices[start+2] = c
	_vertices[start+3] = d
	_normals[start] = normal
	_normals[start+1] = normal
	_normals[start+2] = normal
	_normals[start+3] = normal
	_colors[start] = color
	_colors[start+1] = color
	_colors[start+2] = color
	_colors[start+3] = color
	_uv[start] = Vector2(a.dot(tex_x), a.dot(tex_y))
	_uv[start+1] = Vector2(b.dot(tex_x), b.dot(tex_y))
	_uv[start+2] = Vector2(c.dot(tex_x), c.dot(tex_y))
	_uv[start+3] = Vector2(d.dot(tex_x), d.dot(tex_y))
	if _prefix==null: _quad(at,start,start+1,start+2,start+3)


func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var start := _panel_vertices if _prefix!=null else _vertices.size()
	var at := _indices.size()
	_reserve_faces(start,at,1)
	_write_face(start,at,a,b,c,d,color)


func _panel(origin: Vector3, u: Vector3, v: Vector3, color: Color) -> void:
	face(origin - u - v, origin + u - v, origin + u + v, origin - u + v, color)


func _box_panel(start: int, at: int, origin: Vector3, u: Vector3, v: Vector3, color: Color) -> void:
	_write_face(start,at,origin - u - v, origin + u - v, origin + u + v, origin - u + v, color)


func box(center: Vector3, size: Vector3, color: Color, axes := Basis.IDENTITY) -> void:
	var x := axes.x * size.x * 0.5
	var y := axes.y * size.y * 0.5
	var z := axes.z * size.z * 0.5
	var start := _panel_vertices if _prefix!=null else _vertices.size()
	var at := _indices.size()
	_reserve_faces(start,at,6)
	_box_panel(start,   at,   center + z, x, y, color)
	_box_panel(start+4, at+6, center - z, -x, y, color)
	_box_panel(start+8, at+12,center + x, y, z, color)
	_box_panel(start+12,at+18,center - x, -y, z, color)
	_box_panel(start+16,at+24,center + y, z, x, color)
	_box_panel(start+20,at+30,center - y, -z, x, color)


func bar(a: Vector3, b: Vector3, width: float, thickness: float, tone: Color) -> void:
	var dir := (b - a).normalized()
	var other := Vector3.BACK if absf(dir.z) < 0.9 else Vector3.UP
	var cross := other.cross(dir).normalized()
	box((a + b) * 0.5, Vector3(a.distance_to(b), width, thickness), tone, Basis(dir, cross, dir.cross(cross)))


# Cache only the angular basis. A point's scale, offset, shade, cloth
# amplitude, colour and UV remain destination-specific. Keep the shape
# as a float key (no conversion to a single-precision Vector2).
static func _ring(sides: int, shape: float, reuse: bool) -> PackedVector3Array:
	if reuse and _rings.has(sides) and _rings[sides].has(shape):
		return _rings[sides][shape]
	var ring := PackedVector3Array()
	for i in sides:
		var angle := TAU * i / sides
		var sx := cos(angle)
		var sz := sin(angle)
		ring.append(Vector3(signf(sx) * pow(absf(sx), shape), 0, signf(sz) * pow(absf(sz), shape)))
	if reuse:
		if not _rings.has(sides): _rings[sides] = {}
		if _rings[sides].size()<32: _rings[sides][shape] = ring
	return ring


# Columns include the seam at TAU, not a second copy of angle zero.
# Each row depends only on its section index and the tessellation.
# Store raw terms at script precision, before any cloth/height multipliers.
static func _fold_terms(sides: int, rows: int, reuse: bool) -> PackedFloat64Array:
	var terms := PackedFloat64Array()
	if reuse and _folds.has(sides): terms = _folds[sides]
	var width := 2*(sides+1)
	if terms.size()>=width*rows: return terms
	var first := floori(float(terms.size())/width)
	terms.resize(width*rows)
	for j in range(first,rows):
		for i in sides+1:
			var az := TAU * i / sides
			var index := j*width+i*2
			terms[index] = sin(az * 3.0 + j * 2.8) * 0.6 + cos(az * 6.0 + j * 0.19) * 0.4
			terms[index+1] = sin(2.0 * az + j * 1.1 + sin(az) * 0.7)
	if reuse: _folds[sides] = terms
	return terms


func _size_attributes(size: int) -> void:
	_vertices.resize(size)
	_normals.resize(size)
	_colors.resize(size)
	_uv.resize(size)


func _new_cut(sections: Array, sides: int, shape: float, cloth: float) -> StockCut:
	# Stock contours have no per-section AO field; their initial shade
	# is exactly 1.0. Reject other recipes, including irregular inputs.
	if sides<12 or sides>18 or sides%2!=0 or sections.size()>16: return null
	if not (shape>=0.58 and shape<=1.0 and cloth>=0.0 and cloth<=1.3): return null
	var count := (sides+1)*sections.size()
	if _stock.cuts.size()>=52 or _stock.vertices+count+2*sides>5400: return null
	for row: Array in sections:
		if row.size()>4: return null
		for value in row:
			if not (value is float or value is int) or not is_finite(float(value)): return null
	var cut := StockCut.new()
	cut.sections = sections.duplicate(true)
	cut.sides = sides
	cut.shape = shape
	cut.cloth = cloth
	cut.first_index = _indices.size()
	return cut


func _repeat_cut(cut: StockCut, color: Color) -> void:
	var cursor := _vertices.size()
	_vertices.append_array(cut.vertices)
	_normals.append_array(cut.normals)
	_uv.append_array(cut.uv)
	_indices.append_array(cut.indices)
	_colors.resize(_vertices.size())
	for occlusion: float in cut.gain:
		_colors[cursor] = Color(color.r * occlusion, color.g * occlusion, color.b * occlusion)
		cursor += 1
	# Neither cap is shaded; both preserve the input alpha.
	while cursor<_colors.size():
		_colors[cursor] = color
		cursor += 1


# Cross-section: [height, x radius, z radius, optional x/z center,
# optional ambient-occlusion multiplier]. Cloth makes the creases
# asymmetric, without using simulation RNG or mutating match state.
func loft(sections: Array, color: Color, sides := 12, shape := 1.0, cloth := 0.0) -> void:
	if _prefix!=null: _seal_faces()
	var first := _vertices.size()
	var cursor := first
	var step := sides + 1
	var reuse := sides>0 and sides<=32 and OS.get_thread_caller_id()==OS.get_main_thread_id()
	var ring := _ring(sides,shape,reuse)
	var terms := PackedFloat64Array()
	var height_scale := 0.0
	if cloth>0.0 and not sections.is_empty():
		terms = _fold_terms(sides,sections.size(),reuse and sections.size()<=32)
		var h := float(sections[sections.size() - 1][0]) - float(sections[0][0])
		height_scale = minf(h * 0.022, 0.016)
	# One seam vertex per ring, none on either cap. Keep the old append
	# path for partial, unusually large or degenerate section input.
	var contiguous := sides>=3 and sides<=64 and sections.size()>=2 and sections.size()<=128
	if contiguous:
		for section in sections:
			if not section is Array or section.size()<3:
				contiguous = false
				break
	var capture: StockCut
	var gains := PackedFloat64Array()
	if _stock!=null and contiguous and reuse:
		var saved: StockCut = _stock.cuts.get(Vector2i(_stock_piece,first))
		if saved==null:
			capture = _new_cut(sections,sides,shape,cloth)
			if capture!=null:
				gains.resize(step*sections.size())
				if cloth==0.0: gains.fill(1.0)
		elif (saved.first_index==_indices.size() and saved.sides==sides and saved.shape==shape
				and saved.cloth==cloth and saved.sections==sections):
			_repeat_cut(saved,color)
			return
	if contiguous: _size_attributes(first + sections.size()*step + 2*sides)
	# One strip per adjacent section pair plus two capped triangle fans.
	var write := _indices.size()
	_indices.resize(write + 6*(maxi(0,sections.size()-1)*sides + maxi(0,sides-2)))
	for j in sections.size():
		var s: Array = sections[j]
		var offset := Vector3(s[3] if s.size() > 3 else 0.0, s[0], s[4] if s.size() > 4 else 0.0)
		var scale := Vector3(s[1], 0, s[2])
		var shade := float(s[5]) if s.size() > 5 else 1.0
		for i in step:
			var p := ring[i % sides] * scale
			var occlusion := shade
			if cloth > 0.0:
				var index := (j*step+i)*2
				var crease := terms[index]
				p *= 1.0 + crease * cloth * 0.080
				p.y += terms[index+1] * height_scale * cloth
				occlusion *= 1.0 + crease * 0.130 * cloth
				if capture!=null: gains[cursor-first] = occlusion
			var tint := Color(color.r * occlusion, color.g * occlusion, color.b * occlusion)
			var uv := Vector2(float(i) / sides, p.y + offset.y)
			if contiguous:
				_vertices[cursor] = p + offset
				_colors[cursor] = tint
				_uv[cursor] = uv
				# Every side normal, seam included, is written below.
			else:
				_point(p + offset, Vector3.UP, tint, uv)
			if i < sides and j > 0:
				_quad(write,cursor-step,cursor,cursor+1,cursor-step+1)
				write += 6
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
		var start := cursor + cap*sides if contiguous else _vertices.size()
		var base := first if cap == 0 else cursor - step
		var normal := Vector3.UP if cap == 1 else Vector3.DOWN
		for i in sides:
			var p := _vertices[base + (i if cap == 1 else sides - i - 1)]
			if contiguous:
				_vertices[start+i] = p
				_normals[start+i] = normal
				_colors[start+i] = color
				_uv[start+i] = Vector2(p.x,p.z)
			else:
				_point(p, normal, color, Vector2(p.x, p.z))
		for i in range(1, sides - 1):
			_indices[write] = start
			_indices[write+1] = start+i
			_indices[write+2] = start+i+1
			write += 3
	if capture!=null:
		capture.gain = gains
		capture.vertices = _vertices.slice(first)
		capture.normals = _normals.slice(first)
		capture.uv = _uv.slice(first)
		capture.indices = _indices.slice(capture.first_index)
		_stock.cuts[Vector2i(_stock_piece,first)] = capture
		_stock.vertices += capture.vertices.size()


# Each entry describes an upright cross-section along a shoe's longitudinal
# axis: x, vertical radius, half-width and height above the outsole.
func cross_sections(sections: Array, color: Color, sides: int, shape: float) -> void:
	var rings := []
	for s: Array in sections:
		rings.append([s[0], s[1], s[2], -s[3]])
	var start := _panel_vertices if _prefix!=null else _vertices.size()
	loft(rings, color, sides, shape)
	var turn := Basis(Vector3.BACK, -PI * 0.5)
	for i in range(start, _vertices.size()):
		_vertices[i] = turn * _vertices[i]
		_normals[i] = turn * _normals[i]


# A decorative relief with explicit UVs in the plane of the design. Both
# sides share the swatch. No internal detail, collisions or gameplay state.
func relief(outline: PackedVector2Array, depth: float, shade: Color, bounds: Rect2, z := 0.0) -> void:
	if _prefix!=null: _seal_faces()
	var triangles := Geometry2D.triangulate_polygon(outline)
	var cursor := _vertices.size()
	var contiguous := outline.size()>=3 and outline.size()<=4096 and not triangles.is_empty()
	if contiguous: _size_attributes(cursor + 2*outline.size())
	for sign_z in [-1, 1]:
		var start := cursor if contiguous else _vertices.size()
		var dir := Vector3(0, 0, sign_z)
		for point in outline:
			var uv := (point - bounds.position) / bounds.size
			var vertex := Vector3(point.x, point.y, z + sign_z * depth)
			if contiguous:
				_vertices[cursor] = vertex
				_normals[cursor] = dir
				_colors[cursor] = shade
				_uv[cursor] = Vector2(uv.x, 1.0 - uv.y)
				cursor += 1
			else:
				_point(vertex, dir, shade, Vector2(uv.x, 1.0 - uv.y))
		var write := _indices.size()
		_indices.resize(write + triangles.size())
		var second := 2 if sign_z == 1 else 1
		var third := 1 if sign_z == 1 else 2
		for i in range(0, triangles.size(), 3):
			_indices[write+i] = start + triangles[i]
			_indices[write+i+1] = start + triangles[i+second]
			_indices[write+i+2] = start + triangles[i+third]
	var rim := _vertices.size()
	var at := _indices.size()
	_reserve_faces(rim,at,outline.size())
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		_write_face(rim+i*4,at+i*6,Vector3(a.x, a.y, z + depth), Vector3(a.x, a.y, z - depth),
			Vector3(b.x, b.y, z - depth), Vector3(b.x, b.y, z + depth), shade)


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
	if _prefix!=null: _seal_faces()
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
