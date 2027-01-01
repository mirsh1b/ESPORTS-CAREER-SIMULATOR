extends RefCounted
## Original Blender wall fixture visuals, not new switches or electrical
## logic. The canonical rocker pivot, interaction target and locator material
## stay owned by the existing circuitry. No collisions or new Light3D.
const ROOT := "res://apartment_preview/assets/photoreal/lighting/"

static func _model(id:String)->Node3D:
	var path:=ROOT+id+"-fixture.glb"
	if not ResourceLoader.exists(path,"PackedScene"):return null
	var packed:=ResourceLoader.load(path,"PackedScene") as PackedScene
	return packed.instantiate() as Node3D if packed else null

static func _bind(model:Node3D, material:StandardMaterial3D, caster:bool)->Vector2i:
	var parts:=0
	var roles:=0
	for child:Node in model.find_children("*","MeshInstance3D",true,false):
		var mesh:=child as MeshInstance3D
		if mesh.mesh==null:continue
		parts+=1
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if caster else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i:int in mesh.mesh.get_surface_count():
			var old:=mesh.get_active_material(i)
			var marker:=str(mesh.name)+" "+(old.resource_name if old else "")
			if marker.contains("DYNAMIC_SHADE") and material!=null:
				mesh.set_surface_override_material(i,material)
				roles+=1
	return Vector2i(parts,roles)

static func mount_switch(plate:Node3D,tier:String,locator:StandardMaterial3D)->Node3D:
	var frame:=_model(tier+"_switch_base")
	var press:=_model(tier+"_switch_rocker")
	if frame==null or press==null:
		if frame:frame.free()
		if press:press.free()
		return null
	var fixed:=_bind(frame,null,false)
	var moving:=_bind(press,locator,false)
	if fixed.x<1 or moving.x<1 or moving.y<1:
		frame.free();press.free();return null
	frame.name="AuthoredSwitchFrame"
	frame.set_meta("wall_fixture",tier+"_switch_base")
	plate.add_child(frame)
	# Exact original 24 mm pivot and positive-Z local switch face.
	var key:=Node3D.new()
	key.name="Rocker"
	key.position=Vector3(0,0,.024)
	key.set_meta("wall_fixture",tier+"_switch_rocker")
	press.name="AuthoredRockerVisual"
	key.add_child(press)
	plate.add_child(key)
	return key

static func mount_sconce(parent:Node3D,id:String,anchor:Vector3,material:StandardMaterial3D,orientation:=Basis.IDENTITY)->bool:
	var model:=_model(id)
	if model==null:return false
	# Original integrated solid sconce cast shadows. Preserve that rule,
	# and the original source remains below/near the same visible shade.
	var report:=_bind(model,material,true)
	if report.x==0 or report.y==0:
		model.free();return false
	model.name="AuthoredWallFixture_"+id
	model.position=anchor
	model.basis=orientation
	model.set_meta("wall_fixture",id)
	model.set_meta("emissive_roles",report.y)
	parent.add_child(model)
	return true
