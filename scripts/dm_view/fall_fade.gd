extends RefCounted

# The project uses Compatibility, where GeometryInstance3D.transparency is
# ignored. Override only this actor's visible pieces for the short exit.
# Reuse at most three materials per actor, never edit a pooled mesh.
var alpha := 1.0
var _cloth: StandardMaterial3D
var _trim: StandardMaterial3D
var _shade: StandardMaterial3D
var _previous := {}

func reset() -> void:
	alpha = 1.0
	for part: MeshInstance3D in _previous:
		if is_instance_valid(part): part.material_override = _previous[part]
	_previous.clear()
	if _trim: _trim.albedo_texture = null

func sample(rig: Node3D, contacts: Array[MeshInstance3D], trim: MeshInstance3D,
		age: float, span: float) -> void:
	var tail := minf(0.16,span*0.22)
	if tail<=0.0 or age<=span-tail: return
	var strength := smoothstep(0.0,tail,span-age)
	if strength==alpha: return
	alpha = strength
	if _previous.is_empty():
		if not _cloth:
			_cloth = StandardMaterial3D.new()
			_cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			_cloth.vertex_color_use_as_albedo = true
			_cloth.vertex_color_is_srgb = true
			_cloth.roughness = 0.78
			_cloth.metallic_specular = 0.18
		_bind(rig,contacts,trim)
	_cloth.albedo_color = Color(1.0,1.0,1.0,alpha)
	if _trim: _trim.albedo_color = Color(_trim.albedo_color,alpha)
	if _shade: _shade.albedo_color = Color(1.0,1.0,1.0,alpha)

# Once per landing, not per pose. A new kit may have different visible
# children. The two sole patches keep their own per-foot shading in Stride.
func _bind(parent: Node3D, contacts: Array[MeshInstance3D], trim: MeshInstance3D) -> void:
	for node in parent.get_children():
		var part := node as Node3D
		if not part or not part.visible: continue
		if part.get_child_count()>0: _bind(part,contacts,trim)
		var piece := part as MeshInstance3D
		if not piece or not piece.mesh or contacts.has(piece): continue
		var temporary := _cloth
		if piece==trim:
			var source := piece.get_active_material(0) as StandardMaterial3D
			if not source: continue
			if not _trim:
				_trim = source.duplicate() as StandardMaterial3D
				_trim.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			_trim.albedo_color = source.albedo_color
			_trim.albedo_texture = source.albedo_texture
			_trim.metallic = source.metallic
			_trim.roughness = source.roughness
			temporary = _trim
		elif piece.mesh is PlaneMesh:
			var soft := piece.get_active_material(0) as StandardMaterial3D
			if not soft: continue
			if not _shade: _shade = soft.duplicate() as StandardMaterial3D
			temporary = _shade
		elif not piece.mesh is ArrayMesh:
			continue
		_previous[piece] = piece.material_override
		piece.material_override = temporary
