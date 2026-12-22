extends RefCounted

## A small, room-local indexed mesh builder. All furniture parts in each static
## family share one mesh with a surface per finish; the moving chair stays separate.
## Coordinates are in metres. Face winding is clockwise when viewed from the front.
const Surfaces := preload("res://apartment_preview/room/surfaces.gd")
const FULL := Rect2(0, 0, 1, 1)
const RIGHT := Vector3.RIGHT
const UP := Vector3.UP
const FRONT := Vector3.BACK
const WHITE := Color.WHITE
const NORMALS := [FRONT, -FRONT, RIGHT, -RIGHT, UP, -UP]
const ROW_AXIS := [RIGHT, -RIGHT, -FRONT, FRONT, RIGHT, RIGHT]
const DOWN_AXIS := [-UP, -UP, -UP, -UP, FRONT, -FRONT]

# Offline hemisphere samples, stored as a small Godot resource. No light
# direction or lamp state is baked. Geometry edits fall back to the original
# tint if a section changed topology instead of indexing mismatched weights.
const CONTACTS := preload("res://apartment_preview/room/contacts.res")

class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var coords := PackedVector2Array()
	var indices := PackedInt32Array()

	func add(p: Vector3, n: Vector3, t: Vector3, uv: Vector2, c: Color) -> void:
		points.append(p)
		normals.append(n)
		tangents.append(t.x)
		tangents.append(t.y)
		tangents.append(t.z)
		tangents.append(-1.0)
		colors.append(c)
		coords.append(uv)

	func face(a: int, b: int, c: int, d: int) -> void:
		indices.append(a)
		indices.append(b)
		indices.append(c)
		indices.append(a)
		indices.append(c)
		indices.append(d)

	func tri(a: int, b: int, c: int) -> void:
		indices.append(a)
		indices.append(b)
		indices.append(c)

	func arrays() -> Array:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_TANGENT] = tangents
		data[Mesh.ARRAY_TEX_UV] = coords
		data[Mesh.ARRAY_COLOR] = colors
		data[Mesh.ARRAY_INDEX] = indices
		return data

var root: Node3D
var mats: Surfaces
var _batches := {}
var _place := Transform3D.IDENTITY
var _stack: Array[Transform3D] = []
var _body: StaticBody3D
var rng := RandomNumberGenerator.new()

func assemble(parent: Node3D, palette: Surfaces, family: String, seed_value: int) -> Node3D:
	root = Node3D.new()
	root.name = family
	parent.add_child(root)
	mats = palette
	rng.seed = seed_value
	populate()
	_flush(family)
	assert(_stack.is_empty(), "Unbalanced furniture transform: " + family)
	return root

func populate() -> void:
	pass

func _batch(id: String) -> Batch:
	if not _batches.has(id):
		_batches[id] = Batch.new()
	return _batches[id]

func _ambient(family: String, id: String, data: Batch) -> void:
	var all_surfaces: Dictionary = CONTACTS.get_meta("visibility",{})
	var key := family+"/"+id
	if not all_surfaces.has(key):
		return
	var record: Array = all_surfaces[key]
	var weights: PackedByteArray = record[1]
	if data.colors.size() != weights.size() or hash(data.indices) != record[0]:
		return
	var strength := .291
	if id in ["metal","enamel","black_glass"]: strength = .186
	if id in ["board","zinc","pc_cable","factory"]: strength = .134
	if id in ["linen","drape","plaid","kerman"]: strength = .225
	if id in ["chair_twill","speaker_cone"]: strength = .184
	if id == "workshop_ink": strength = .112
	if id in ["keytops","books","print","hardware"]: strength = .205
	for i in weights.size():
		if weights[i] < 2: continue
		var occlusion := weights[i]*(strength/255.0)
		var c := data.colors[i]
		c.r *= 1.0-occlusion*.95
		c.g *= 1.0-occlusion
		c.b *= 1.0-occlusion*1.04
		data.colors[i] = c

func _flush(family: String) -> void:
	if _batches.is_empty(): return
	var surface_mesh := ArrayMesh.new()
	var soft_mesh := ArrayMesh.new()
	for id: String in _batches:
		var data: Batch = _batches[id]
		if data.indices.is_empty():
			continue
		var m := soft_mesh if id in ["ao", "ao_round", "gauze"] else surface_mesh
		var i := m.get_surface_count()
		_ambient(family,id,data)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data.arrays())
		m.surface_set_name(i, id)
		m.surface_set_material(i, mats.glow() if id=="setup_rgb" else mats.get_surface(id))
	for m: ArrayMesh in [surface_mesh, soft_mesh]:
		if m.get_surface_count() == 0:
			continue
		var item := MeshInstance3D.new()
		item.name = family + ("_Detail" if m == soft_mesh else "_Solid")
		item.mesh = m
		if m == soft_mesh:
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(item)
	_batches.clear()

func push(center: Vector3, orientation: Basis = Basis.IDENTITY) -> void:
	_stack.append(_place)
	_place = _place * Transform3D(orientation, center)

func pop() -> void:
	_place = _stack.pop_back()

func marker(label: String, p: Vector3) -> Marker3D:
	var mark := Marker3D.new()
	mark.name = label
	mark.position = _place * p
	root.add_child(mark)
	return mark

func collider(label: String, center: Vector3, size: Vector3) -> void:
	if _body == null:
		_body = StaticBody3D.new()
		_body.name = "SolidParts"
		root.add_child(_body)
	var shape := BoxShape3D.new()
	shape.size = size
	var part := CollisionShape3D.new()
	part.name = label
	part.shape = shape
	part.transform = _place * Transform3D(Basis.IDENTITY, center)
	_body.add_child(part)

func shade(center: Vector3, width: float, depth: float, weight: float, roundish := false) -> void:
	panel(center, RIGHT * width, FRONT * depth, "ao_round" if roundish else "ao",
		Color(1,1,1,weight))

## A card with two full vectors: reading left-to-right and top-to-bottom.
## For upward-facing prints use +X and +Z; for front-facing use +X and -Y.
# Static contact shading needs samples in the middle of broad surfaces as
# well as their corners. Keep the extra grid on visible, rigid material only.
func _split(half:float, border:float, pitch:float) -> PackedFloat32Array:
	var d := half-border
	if pitch>=d*2.: return PackedFloat32Array([-half,-d,d,half])
	var vals := PackedFloat32Array([-half])
	var steps := maxi(1,ceili(2*d/pitch))
	for i in range(steps+1):
		vals.append(lerpf(-d,d,float(i)/steps))
	vals.append(half)
	return vals

func _sheet(c:Vector3, x:Vector3, y:Vector3, id:String, tint:Color, uv:Rect2, pitch:float) -> void:
	var nx := ceili(x.length()/pitch)
	var ny := ceili(y.length()/pitch)
	var points := PackedVector3Array()
	for v in range(ny+1):
		for u in range(nx+1):
			points.append(c+x*(float(u)/nx-.5)+y*(float(v)/ny-.5))
	drape(points,nx+1,id,tint,uv)

func panel(center: Vector3, u: Vector3, v: Vector3, id: String, tint := WHITE, uv := FULL) -> void:
	if id == "hardware" and minf(u.length(),v.length())>.046:
		_sheet(center,u,v,id,tint,uv,.018)
		return
	if id == "worktop":
		_sheet(center,u,v,id,tint,uv,.022)
		return
	if id in ["walnut","landscape"] and minf(u.length(),v.length()) > .135:
		_sheet(center,u,v,id,tint,uv,.079)
		return
	var b := _batch(id)
	var i := b.points.size()
	var p := _place * center
	var x := _place.basis * u
	var y := _place.basis * v
	var n := y.cross(x).normalized()
	var t := x.normalized()
	b.add(p-x*.5-y*.5, n, t, uv.position, tint)
	b.add(p+x*.5-y*.5, n, t, uv.position+Vector2(uv.size.x,0), tint)
	b.add(p+x*.5+y*.5, n, t, uv.end, tint)
	b.add(p-x*.5+y*.5, n, t, uv.position+Vector2(0,uv.size.y), tint)
	b.face(i, i+1, i+2, i+3)

func box(c: Vector3, s: Vector3, id: String, tint := WHITE, bevel := 0.0, density := 1.0) -> void:
	var b := _batch(id)
	var h := s*.5
	var k := minf(bevel, minf(h.x, minf(h.y,h.z))*.96)
	var dims := h - Vector3.ONE*k
	var center := _place * c
	var axes := _place.basis
	# Face normal, longitudinal axis and image-down axis.
	for face in 6:
		var n: Vector3 = NORMALS[face]
		var u: Vector3 = ROW_AXIS[face]
		var v: Vector3 = DOWN_AXIS[face]
		if (id == "walnut" or id == "cotton") and absf(v.dot(s)) > absf(u.dot(s)):
			var old := u
			u = v
			v = -old
		var w := absf(u.dot(h))
		var d := absf(v.dot(h))
		var front := n*absf(n.dot(h))
		var uv := FULL
		if id == "walnut" or id == "cotton":
			# Grain runs with the longest edge, continuous in physical scale.
			uv = Rect2(Vector2(c.x*.43+c.z*.71, c.y*.56+c.x*.22), Vector2(w,d)*2.0*density)
		elif id == "zinc":
			# Match the pressed openings and folded edges; a short fastener
			# should never squeeze a whole plate of grain into its head.
			uv.position = Vector2(u.dot(c)-w,v.dot(c)-d)/.192
			uv.size = Vector2(w,d)*(2./.192)
		elif id == "plastic" or id == "linen":
			uv.size = Vector2(w,d)*4.0*density
		if k <= 0.00005:
			panel(c+front, u*2*w, v*2*d, id, tint, uv)
			continue
		var base := b.points.size()
		var pitch := .073 if id in ["walnut","cotton","linen"] and minf(w,d)>.039 else 10.0
		var ix := _split(w,k,pitch)
		var iy := _split(d,k,pitch)
		var nx := ix.size()
		for row in iy.size():
			for col in nx:
				var fx: float = ix[col]
				var fy: float = iy[row]
				var raw := front+u*fx+v*fy
				var inner := raw.clamp(-dims,dims)
				var nr := (raw-inner).normalized()
				var tangent := (u-nr*u.dot(nr)).normalized()
				var st := uv.position+Vector2(fx/w*.5+.5, fy/d*.5+.5)*uv.size
				b.add(center+axes*(inner+nr*k), axes*nr, axes*tangent, st, tint)
				if row > 0 and col > 0:
					var v0 := base+row*nx+col
					b.face(v0-nx-1,v0-nx,v0,v0-1)

## Smooth irregular rectangular grid, accounting for the changing local frame.
## If a row is repeated across a seam, close its normal with wrap_columns.
func drape(points: PackedVector3Array, columns: int, id: String, tint := WHITE, uv := FULL,
		wrap_columns := false, colors := PackedColorArray(), openings:Array[Rect2i]=[]) -> void:
	var b := _batch(id)
	var base := b.points.size()
	@warning_ignore("integer_division")
	var rows := points.size()/columns
	var painted := not colors.is_empty()
	for j in rows:
		var v := float(j)/(rows-1)
		for i in columns:
			var idx := j*columns+i
			var prev := idx-1 if i>0 else idx+columns-2 if wrap_columns else idx
			var after := idx+1 if i+1<columns else idx-columns+2 if wrap_columns else idx
			var a := points[after]-points[prev]
			var b_dir := points[idx+columns if j<rows-1 else idx]-points[idx-columns if j>0 else idx]
			var n := b_dir.cross(a).normalized()
			if n.length_squared() < .5:
				n = UP
			var tangent := a.normalized()
			if tangent.length_squared() < .5:
				tangent = RIGHT
			var p := _place*points[idx]
			var st := uv.position+uv.size*Vector2(float(i)/(columns-1),v)
			var color := colors[idx] if painted else tint
			b.add(p,_place.basis*n,_place.basis*tangent,st,color)
			if i>0 and j>0:
				if not openings.is_empty():
					var cut:=false
					for aperture in openings:
						if aperture.has_point(Vector2i(i-1,j-1)):
							cut=true
							break
					if cut:continue
				var k := base+idx
				b.face(k-columns-1,k-columns,k,k-1)

func _ring_basis(dir: Vector3) -> Basis:
	var a := UP if absf(dir.y)<.81 else RIGHT
	var u := dir.cross(a).normalized()
	return Basis(u,dir,u.cross(dir))

func _cap(b: Batch, center: Vector3, axes: Basis, r: float, upwards: bool, seg: int, tint: Color) -> void:
	var n := axes.y if upwards else -axes.y
	var base := b.points.size()
	b.add(center,n,axes.x,Vector2(.5,.5),tint)
	for i in seg:
		var ang := TAU*i/seg
		var p := Vector2(cos(ang),sin(ang))
		b.add(center+(axes.x*p.x+axes.z*p.y)*r,n,axes.x,Vector2(.5,.5)+p*.5,tint)
		var a := base+1+i
		var d := base+1+((i+1)%seg)
		if upwards:
			b.tri(base,a,d)
		else:
			b.tri(base,d,a)

func cylinder(from: Vector3, to: Vector3, r: float, id: String, tint := WHITE,
		seg := 16, end_radius := -1.0, caps := true) -> void:
	var center := _place*from
	var tip := _place*to
	var length := center.distance_to(tip)
	if length <= .00001:
		return
	var dir := (tip-center)/length
	var axes := _ring_basis(dir)
	var radius := r if end_radius < 0 else end_radius
	var b := _batch(id)
	var base := b.points.size()
	for i in range(seg+1):
		var u := float(i)/seg
		var axis := axes.x*cos(TAU*u)+axes.z*sin(TAU*u)
		var n := (axis-dir*((radius-r)/length)).normalized()
		var t := axis.cross(dir)
		b.add(center+axis*r, n,t,Vector2(u,0),tint)
		b.add(tip+axis*radius, n,t,Vector2(u,1),tint)
		if i>0:
			var q := base+i*2
			b.face(q-2,q,q+1,q-1)
	if caps:
		if radius > .00001:
			_cap(b,tip,axes,radius,true,seg,tint)
		if r > .00001:
			_cap(b,center,axes,r,false,seg,tint)

func ellipsoid(center: Vector3, radii: Vector3, id: String, tint := WHITE,
		seg := 18, layers := 10, basis := Basis.IDENTITY) -> void:
	var b := _batch(id)
	var base := b.points.size()
	var orientation := _place.basis * basis
	var c := _place * center
	for j in range(layers+1):
		var v := float(j)/layers
		var a := PI*(v-.5)
		for i in range(seg+1):
			var u := float(i)/seg
			var axis := Vector3(cos(u*TAU),0,sin(u*TAU))
			var p := axis*cos(a)+UP*sin(a)
			var n := (p/radii).normalized()
			# The tangent follows the scaled ellipse, not its generating circle.
			var tangent := (axis.cross(UP)*radii).normalized()
			b.add(c+orientation*(p*radii), orientation*n, orientation*tangent, Vector2(u,v), tint)
			if i>0 and j>0:
				var q := base+j*(seg+1)+i
				if j==1:
					b.tri(q-seg-1,q,q-1)
				elif j==layers:
					b.tri(q-seg-2,q-seg-1,q-1)
				else:
					b.face(q-seg-2,q-seg-1,q,q-1)

## Lathe around Y. Each point gives (radius, height), ordered bottom -> top.
func lathe(center: Vector3, profile: PackedVector2Array, id: String, tint := WHITE,
		seg := 28, basis := Basis.IDENTITY) -> void:
	var b := _batch(id)
	var base := b.points.size()
	var c := _place * center
	var axes := _place.basis * basis
	for j in profile.size():
		var v := float(j)/(profile.size()-1)
		var delta := (profile[mini(j+1,profile.size()-1)] - profile[maxi(j-1,0)]).normalized()
		for i in range(seg+1):
			var u := float(i)/seg
			var a := Vector3(cos(TAU*u),0,sin(TAU*u))
			var n := a*delta.y-UP*delta.x
			var p := a*profile[j].x+UP*profile[j].y
			b.add(c+axes*p,axes*n,axes*a.cross(UP), Vector2(u,v),tint)
			if i>0 and j>0:
				var q := base+j*(seg+1)+i
				if is_zero_approx(profile[j-1].x):
					b.tri(q-seg-1,q,q-1)
				elif is_zero_approx(profile[j].x):
					b.tri(q-seg-2,q-seg-1,q-1)
				else:
					b.face(q-seg-2,q-seg-1,q,q-1)

func smooth_path(anchors: PackedVector3Array, steps: int) -> PackedVector3Array:
	if steps <= 1 or anchors.size() == 2:
		return anchors
	var result := PackedVector3Array()
	for i in range(anchors.size()-1):
		for k in range(steps):
			result.append(anchors[i].cubic_interpolate(anchors[i+1],anchors[maxi(i-1,0)],
				anchors[mini(i+2,anchors.size()-1)],float(k)/steps))
	result.append(anchors[anchors.size()-1])
	return result

## Parallel-transported cross-sections keep a wire or seam from twisting over itself.
func tube(anchors: PackedVector3Array, r: float, id: String, tint := WHITE, sides := 7,
		smooth := 1, thickness := 1.0) -> void:
	var path := smooth_path(anchors,smooth)
	if path.size()<2:
		return
	var b := _batch(id)
	var base := b.points.size()
	var axis := _ring_basis(path[0].direction_to(path[1])).x
	for j in path.size():
		var v := float(j)/(path.size()-1)
		var dir := path[maxi(0,j-1)].direction_to(path[mini(path.size()-1,j+1)])
		axis = (axis - dir*axis.dot(dir)).normalized()
		if axis.length_squared()<.5:
			axis = _ring_basis(dir).x
		var transverse := axis.cross(dir)
		for i in range(sides+1):
			var u := float(i)/sides
			var lateral := axis*cos(TAU*u)
			var radial := transverse*sin(TAU*u)
			var q := lateral+radial*thickness
			var n := (lateral+radial/thickness).normalized()
			b.add(_place*(path[j]+q*r), _place.basis*n,_place.basis*n.cross(dir),Vector2(u,v),tint)
			if i>0 and j>0:
				var k := base+j*(sides+1)+i
				b.face(k-sides-2,k-sides-1,k,k-1)

func ring(center: Vector3, up: Vector3, radius: float, wire: float, id: String, tint := WHITE,
		seg := 28, sides := 6) -> void:
	var axes := _ring_basis(up.normalized())
	var path := PackedVector3Array()
	for i in range(seg+1):
		var a := TAU*i/seg
		path.append(center+(axes.x*cos(a)+axes.z*sin(a))*radius)
	tube(path,wire,id,tint,sides)
