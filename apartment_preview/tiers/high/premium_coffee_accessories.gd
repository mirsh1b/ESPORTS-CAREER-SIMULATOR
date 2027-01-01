extends RefCounted
## High apartment only, original static coffee-service props authored in Blender.
const Photo:=preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")
const PATH:="res://apartment_preview/assets/premium_coffee_accessories/"
const MAPS:Dictionary={
	"Coffee canister matte teal":["shared/metal",.05,.60,Vector3.ONE/.30],
	"Coffee canister matte taupe":["shared/metal",.05,.60,Vector3.ONE/.30],
	"Coffee porcelain satin midnight":["shared/ceramic_face",.065,.47,Vector3.ONE/.24],
	"Coffee porcelain warm ivory":["shared/ceramic_face",.065,.47,Vector3.ONE/.24],
	"Coffee accessory brushed stainless":["shared/metal",.085,.47,Vector3.ONE/.30],
	"Coffee accessory champagne ring":["shared/metal",.065,.47,Vector3.ONE/.30],
	"Vacuum bottle matte graphite":["shared/metal",.05,.53,Vector3.ONE/.30]
}
static func mount(parent:Node3D,placement:Transform3D,kind:String)->bool:
	if kind not in ["coffee_bar_accessories","white_mug"]:return false
	var asset:=PATH+kind+".glb"
	if not ResourceLoader.exists(asset,"PackedScene"):return false
	var packed:=ResourceLoader.load(asset,"PackedScene") as PackedScene
	if packed==null:return false
	var prop:=packed.instantiate() as Node3D
	if prop==null:return false
	var items:=prop.find_children("*","MeshInstance3D",true,false)
	if items.size()!=1 or not (items[0] as MeshInstance3D).mesh:
		prop.free()
		return false
	var name_expected:="PremiumCoffeeBarAccessories" if kind=="coffee_bar_accessories" else "PremiumIvoryMug"
	if items[0].name!=name_expected:
		prop.free()
		return false
	for mesh:MeshInstance3D in items:
		for i:int in mesh.mesh.get_surface_count():
			var base:=mesh.get_active_material(i) as StandardMaterial3D
			if not base:continue
			var key:=base.resource_name
			if not MAPS.has(key):continue
			var m:=base.duplicate() as StandardMaterial3D
			var params:Array=MAPS[key]
			if Photo.bind(m,params[0],params[1],params[2]):
				Photo.projected(m,params[3],false)
				mesh.set_surface_override_material(i,m)
	prop.name="BlenderCoffeeBarAccessories" if kind=="coffee_bar_accessories" else "BlenderIvoryMug"
	prop.transform=placement
	parent.add_child(prop)
	return true
