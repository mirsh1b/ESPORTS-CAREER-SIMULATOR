extends RefCounted
## Optional Blender-authored chair art. Existing animation/collision hierarchy,
## interaction anchors and original procedural shader resources remain untouched.
## GLB convention: metres; neutral chair centered on its base; Godot +Z back,
## +Y up. Named groups identify moving parts. Each group is merged per material
## once, cached, then instanced on the original animated node at neutral rest.
## A missing/incomplete/invalid GLB leaves the original art fully visible.

const PATH := "res://apartment_preview/modules/chairs/chair_%d.glb"
const COMMON: Array[String] = ["RunningGear", "Axle_00", "Axle_01", "Axle_02", "Axle_03", "Axle_04", "Swivel", "FoamCushion", "Armrests"]
const EXTRA: Array[String] = ["NeckPillow", "LumbarPillow"]
const MAX_TRIANGLES := 2000000 # hard guard, not a recommended shipping budget
static var _cache: Dictionary = {}

class MeshBucket:
	var material: Material
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var indices := PackedInt32Array()

	func append(a: Array, t: Transform3D) -> bool:
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var count := points.size()
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var tangent: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var u2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if count == 0 or n.size() != count:
			return false # Imported chairs are expected to contain authored normals.
		if tangent.size() not in [0,count*4] or col.size() not in [0,count] or u.size() not in [0,count] or u2.size() not in [0,count]:
			return false
		if (idx.size() if not idx.is_empty() else count)%3 != 0:
			return false
		var det := t.basis.determinant()
		if not t.is_finite() or absf(det)<.00000001:
			return false
		var flipped := det<0.
		var normal_basis := t.basis.inverse().transposed()
		var offset := vertices.size()
		for i in count:
			var pos := t*points[i]
			var norm := (normal_basis*n[i]).normalized()
			if not pos.is_finite() or not norm.is_finite() or norm.length_squared()<.8:
				return false
			vertices.append(pos)
			normals.append(norm)
			if not tangent.is_empty():
				var tan := t.basis*Vector3(tangent[i*4],tangent[i*4+1],tangent[i*4+2])
				tan=(tan-norm*norm.dot(tan)).normalized()
				if not tan.is_finite() or tan.length_squared()<.8:
					# Some glTF primitives have intentionally degenerate UVs.
					var ref:=Vector3.UP if absf(norm.y)<.9 else Vector3.RIGHT
					tan=norm.cross(ref).normalized()
				tangents.append(tan.x)
				tangents.append(tan.y)
				tangents.append(tan.z)
				tangents.append(tangent[i*4+3]*(-1. if flipped else 1.))
		colors.append_array(col)
		uv.append_array(u)
		uv2.append_array(u2)
		if idx.is_empty():
			idx.resize(count)
			for i in count:idx[i]=i
		for i in range(0,idx.size(),3):
			var a0:=idx[i]
			var b0:=idx[i+1]
			var c0:=idx[i+2]
			if mini(a0,mini(b0,c0))<0 or maxi(a0,maxi(b0,c0))>=count:
				return false
			indices.append(offset+a0)
			indices.append(offset+(c0 if flipped else b0))
			indices.append(offset+(b0 if flipped else c0))
		return true

	func emit(mesh: ArrayMesh) -> void:
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_INDEX]=indices
		if not tangents.is_empty():arrays[Mesh.ARRAY_TANGENT]=tangents
		if not colors.is_empty():arrays[Mesh.ARRAY_COLOR]=colors
		if not uv.is_empty():arrays[Mesh.ARRAY_TEX_UV]=uv
		if not uv2.is_empty():arrays[Mesh.ARRAY_TEX_UV2]=uv2
		var index:=mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mesh.get_surface_count()>index:mesh.surface_set_material(index,material)

static func _normal_name(id: String) -> String:
	return id.to_lower().replace("_", "").replace("-", "").replace(" ", "").replace(".", "")

static func _tag(id: String) -> String:
	var key := _normal_name(id)
	for name: String in COMMON+EXTRA:
		var compact := _normal_name(name)
		if key == compact or key.ends_with(compact):
			return name
	# Allows the original exporter convention RunningGear_Solid. Other tags
	# intentionally require exact semantic IDs instead of guessing mesh roles.
	if key.begins_with("runninggearsolid") or key.begins_with("runninggeardetail"):
		return "RunningGear"
	return ""

static func _collect(node: Node, t: Transform3D, group: String, records: Dictionary, state: Dictionary, tier: int) -> void:
	var at := t
	if node is Node3D:at=t*(node as Node3D).transform
	if tier==4 and _normal_name(String(node.name)).ends_with("eclipsechairname") and node is Node3D:
		state["marker"] = at
	var match_tag := _tag(String(node.name))
	if match_tag != "":
		group=match_tag
		if tier != 4 and group in EXTRA:group="Swivel"
	if node is MeshInstance3D and node.mesh != null:
		if group == "":
			state["unknown"]+=1
		else:
			if not records.has(group):records[group]=[]
			records[group].append({"node":node,"transform":at})
	for child in node.get_children():_collect(child,at,group,records,state,tier)

static func _bounds_ok(aabb: AABB) -> bool:
	if not aabb.position.is_finite() or not aabb.size.is_finite():return false
	# Reject accidental studio floor/camera scale geometry or off-origin exports.
	return aabb.size.x>=.45 and aabb.size.x<=.95 and aabb.size.z>=.42 and aabb.size.z<=.95 and aabb.position.y>=-.055 and aabb.position.y<=.08 and aabb.end.y>=1.02 and aabb.end.y<=1.46 and absf(aabb.get_center().x)<.10 and absf(aabb.get_center().z)<.18

static func _merge(records: Dictionary, tier: int) -> Dictionary:
	var result: Dictionary={}
	var total_triangles := 0
	var total_draws := 0
	var full_bounds := AABB()
	var have_bounds := false
	var required: Array[String] = COMMON.duplicate()
	if tier==4:required.append_array(EXTRA)
	for category in required:
		if not records.has(category) or records[category].is_empty():return {}
		var buckets: Dictionary={}
		for record: Dictionary in records[category]:
			var node: MeshInstance3D=record["node"]
			var t: Transform3D=record["transform"]
			var source: Mesh=node.mesh
			if not t.is_finite() or absf(t.basis.determinant())<.00000001:return {}
			for surface in source.get_surface_count():
				var arr:Array=source.surface_get_arrays(surface)
				if arr.size()!=Mesh.ARRAY_MAX or not arr[Mesh.ARRAY_VERTEX] is PackedVector3Array:return {}
				if source is ArrayMesh and source.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES:return {}
				# Never merge skinned/morphed/custom-attribute geometry silently.
				if source.get_blend_shape_count()>0:return {}
				for attr in [Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_CUSTOM3]:
					if arr[attr]!=null and not arr[attr].is_empty():return {}
				var material := node.get_active_material(surface)
				var key := str(material.get_instance_id() if material!=null else 0)
				# Preserve vertex-array formats, including differing valid UV layouts.
				for attr in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
					key+=":1" if arr[attr]!=null and not arr[attr].is_empty() else ":0"
				if not buckets.has(key):
					var bucket:=MeshBucket.new()
					bucket.material=material
					buckets[key]=bucket
				var bucket:MeshBucket=buckets[key]
				if not bucket.append(arr,t):return {}
				var tri_count:int=(arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX]!=null and not arr[Mesh.ARRAY_INDEX].is_empty() else arr[Mesh.ARRAY_VERTEX].size())/3
				total_triangles+=tri_count
				if total_triangles>MAX_TRIANGLES:return {}
		var merged := ArrayMesh.new()
		merged.resource_name="ECSChair%d_%s"%[tier,category]
		for bucket: MeshBucket in buckets.values():bucket.emit(merged)
		if merged.get_surface_count()!=buckets.size() or merged.get_surface_count()==0:return {}
		var bounds:=merged.get_aabb()
		full_bounds=full_bounds.merge(bounds) if have_bounds else bounds
		have_bounds=true
		total_draws+=merged.get_surface_count()
		result[category]=merged
	if not have_bounds or not _bounds_ok(full_bounds):return {}
	result["_triangles"]=total_triangles
	result["_draws"]=total_draws
	result["_bounds"]=full_bounds
	return result

static func _load(tier: int) -> Dictionary:
	if _cache.has(tier):return _cache[tier]
	var path:=PATH%tier
	var bundle: Dictionary={}
	if ResourceLoader.exists(path,"PackedScene"):
		var scene:=ResourceLoader.load(path,"PackedScene") as PackedScene
		if scene!=null:
			var source:=scene.instantiate()
			if source!=null:
				var records:Dictionary={}
				var state:Dictionary={"unknown":0}
				_collect(source,Transform3D.IDENTITY,"",records,state,tier)
				# Unclassified render meshes may be studio floors or missing semantic groups.
				if state["unknown"]==0:
					bundle=_merge(records,tier)
					if not bundle.is_empty() and state.has("marker"):
						var mark:Transform3D=state["marker"]
						if mark.is_finite() and absf(mark.origin.x)<.09 and mark.origin.y>=1.08 and mark.origin.y<=1.27 and mark.origin.z>=.08 and mark.origin.z<=.37:
							bundle["_signature"] = mark
				source.free()
		if bundle.is_empty():push_warning("Chair remodel T%d invalid; using original art"%tier)
	_cache[tier]=bundle
	return bundle

static func _relative(target: Node3D, base: Node3D) -> Transform3D:
	var t:=Transform3D.IDENTITY
	var n: Node=target
	while n!=base:
		if not n is Node3D:return Transform3D.IDENTITY
		t=(n as Node3D).transform*t
		n=n.get_parent()
	return t

static func attach(base: Node3D, tier: int) -> bool:
	if tier<1 or tier>4:return false
	var bundle:=_load(tier)
	if bundle.is_empty():return false
	var targets:Dictionary={"RunningGear":base,"Swivel":base.get_node_or_null("Swivel"),"FoamCushion":base.get_node_or_null("Swivel/FoamCushion"),"Armrests":base.get_node_or_null("Swivel/Armrests")}
	for i in 5:targets["Axle_%02d"%i]=base.get_node_or_null("Axle_%02d"%i)
	if tier==4:
		for key in EXTRA:targets[key]=base.get_node_or_null("Swivel/"+key)
	# All groups must have actual original moving parents before any visual change.
	for key: String in targets:
		if not targets[key] is Node3D or not bundle.get(key) is ArrayMesh:return false
	# Keep legacy contact-shadow details and exact original procedural surfaces
	# for compatibility with the game's shader/geometry tests. Hidden solids draw
	# no geometry. Existing collider, marker and node transforms are never changed.
	var legacy:=base.find_children("*","MeshInstance3D",true,false)
	for old:Node in legacy:
		if not String(old.name).ends_with("_Detail"):(old as MeshInstance3D).hide()
	for key:String in targets:
		var parent:Node3D=targets[key]
		var part:=MeshInstance3D.new()
		part.name="Remodeled_"+key
		part.mesh=bundle[key]
		part.transform=_relative(parent,base).affine_inverse()
		parent.add_child(part)
	if tier==4 and bundle.has("_signature"):
		var marker:=base.get_node_or_null("Swivel/EclipseChairName") as Marker3D
		if marker!=null:
			var mark:Transform3D=bundle["_signature"]
			# Preserve the original Marker3D and label script. Trust a supplied
			# rotation only if it is upright and faces the seated player's front.
			var rel:=_relative(marker.get_parent(),base).affine_inverse()*mark
			marker.position=rel.origin
			if rel.basis.z.normalized().dot(Vector3.FORWARD)>.8 and rel.basis.y.normalized().dot(Vector3.UP)>.7:
				marker.basis=rel.basis.orthonormalized()
	base.set_meta("chair_remodeled",true)
	base.set_meta("chair_remodeled_triangles",bundle["_triangles"])
	base.set_meta("chair_remodeled_surface_draws",bundle["_draws"])
	return true
