extends RefCounted
## High apartment only: two static, independently Blender-authored appliance
## shells replace the legacy procedural geometry; no physics/gameplay state.
const Photo:=preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")
const PATH:="res://apartment_preview/assets/premium_kitchen/"
const MATERIALS:Dictionary={
	"Coffee enamel graphite":["shared/metal",.075,.38,Vector3(3.0,5.0,4.0)],
	"Brushed stainless steel":["shared/metal",.10,.46,Vector3(4.0,4.0,8.0)],
	"Champagne warm metal":["shared/metal",.09,.46,Vector3(4.0,4.0,8.0)],
	"Oiled walnut grip":["high/walnut",.26,.62,Vector3(9.0,8.0,10.0)],
	"Kettle vitreous graphite":["shared/metal",.055,.33,Vector3(4.0,4.0,4.0)]
}
static func mount(parent:Node3D,placement:Transform3D,kind:String)->bool:
	if kind not in ["espresso","kettle"]:return false
	var asset:=PATH+kind+".glb"
	if not ResourceLoader.exists(asset,"PackedScene"):return false
	var packed:=ResourceLoader.load(asset,"PackedScene") as PackedScene
	if packed==null:return false
	var prop:=packed.instantiate() as Node3D
	if prop==null:return false
	var meshes:=prop.find_children("*","MeshInstance3D",true,false)
	if meshes.size()!=1 or not (meshes[0] as MeshInstance3D).mesh:
		prop.free()
		return false
	var node_name:="PremiumEspresso" if kind=="espresso" else "PremiumKettle"
	if meshes[0].name!=node_name:
		prop.free()
		return false
	for mesh:MeshInstance3D in meshes:
		for i:int in mesh.mesh.get_surface_count():
			var base:=mesh.get_active_material(i) as StandardMaterial3D
			if not base:continue
			var key:=base.resource_name
			if not MATERIALS.has(key):continue
			var m:=base.duplicate() as StandardMaterial3D
			var params:Array=MATERIALS[key]
			if Photo.bind(m,params[0],params[1],params[2]):
				Photo.projected(m,params[3],false)
				mesh.set_surface_override_material(i,m)
	prop.name="BlenderPremiumEspresso" if kind=="espresso" else "BlenderPremiumKettle"
	prop.transform=placement
	parent.add_child(prop)
	return true
