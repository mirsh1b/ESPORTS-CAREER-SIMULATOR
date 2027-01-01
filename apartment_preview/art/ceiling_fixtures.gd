extends RefCounted
## Blender-authored decorative housing only. Runtime light sources, exact
## anchors, circuit fade and switch materials are intentionally unchanged.
const ROOT := "res://apartment_preview/assets/photoreal/lighting/"

static func mount(parent:Node3D, fixture:String, anchor:Vector3, shade:StandardMaterial3D, bulb:StandardMaterial3D=null) -> bool:
	var path:=ROOT+fixture+"-fixture.glb"
	if not ResourceLoader.exists(path,"PackedScene"):return false
	var packed:=ResourceLoader.load(path,"PackedScene") as PackedScene
	if packed==null:return false
	var model:=packed.instantiate() as Node3D
	if model==null:return false
	var parts:=0
	var shade_parts:=0
	var bulb_parts:=0
	for node:Node in model.find_children("*","MeshInstance3D",true,false):
		var mesh:=node as MeshInstance3D
		if mesh.mesh==null:continue
		parts+=1
		# Original fixture glass/housings were non-casters to prevent the
		# opaque game proxy from blocking its independent optical source.
		# Keep that same rule; actual room geometry still casts all shadows.
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if fixture=="high_track" or str(mesh.name).contains("SOCKET_CASTER") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i:int in mesh.mesh.get_surface_count():
			var material:=mesh.get_active_material(i)
			var marker:=str(mesh.name)+" "+(material.resource_name if material else "")
			if marker.contains("DYNAMIC_SHADE"):
				mesh.set_surface_override_material(i,shade)
				shade_parts+=1
			elif marker.contains("DYNAMIC_BULB") and bulb!=null:
				mesh.set_surface_override_material(i,bulb)
				bulb_parts+=1
	if parts==0 or shade_parts==0 or (bulb!=null and bulb_parts==0):
		model.free()
		return false
	model.name="AuthoredFixture_"+fixture
	model.position=anchor
	model.set_meta("blender_fixture",fixture)
	model.set_meta("emissive_roles",Vector2i(shade_parts,bulb_parts))
	parent.add_child(model)
	return true
