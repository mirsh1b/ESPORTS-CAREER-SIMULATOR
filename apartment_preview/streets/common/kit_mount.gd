extends Node3D
## Exterior kit attached to the exterior coordinate root, not to the building.
## Generated from the live Blender instances, not the catalogue presets.
## Resource has baked pigments/roughness/normals/emissive only; no scene light.
const BANK_PATH := "res://apartment_preview/streets/common/kit.scn"
const STARTER: Array = [
	[&"bench_old", Vector3(6.70000002, -2.70700002, -18.42000003), 0.000000000],
	[&"bin", Vector3(7.81000015, -2.73099995, -18.37000079), 0.000000000],
	[&"pole", Vector3(11.80999967, -2.71000004, -18.65299983), 0.090999991],
]
const MIDDLE: Array = [
	[&"shelter", Vector3(-4.93999981, -23.62999916, -27.14399924), 3.141592654],
	[&"bin", Vector3(-2.71900009, -23.63999939, -27.10400023), 6.108652266],
	[&"lamp", Vector3(-7.38200020, -23.62999916, -27.12400069), 3.263765747],
	[&"bench_old", Vector3(10.37999989, -23.62000084, -36.20400061), 0.000000151],
	[&"bin", Vector3(11.61999966, -23.63999939, -36.13400092), 0.000000151],
]
const HIGH: Array = [
	[&"shelter", Vector3(12.84500019, -42.68999863, -69.67999847), 0.000000000],
	[&"bench_new", Vector3(-24.80500038, -42.68999863, -69.98000153), 0.000000000],
	[&"bin", Vector3(-23.64500053, -42.68999863, -69.99000366), 0.000000000],
	[&"bench_new", Vector3(20.54500000, -42.68999863, -72.08000000), 0.122200027],
	[&"bin", Vector3(21.83500092, -42.68999863, -72.09000214), 0.122200027],
]

var _tier: StringName = &"starter"

func configure(tier_id: StringName) -> void:
	_tier = tier_id

func _ready() -> void:
	var rows: Array
	match _tier:
		&"starter": rows = STARTER
		&"middle": rows = MIDDLE
		&"high": rows = HIGH
		_:
			push_error("Street kit will not mount an unknown tier: %s"%_tier)
			return
	var asset := load(BANK_PATH) as PackedScene
	if asset == null:
		push_error("Street kit meshes missing: %s"%BANK_PATH)
		return
	var bank := asset.instantiate()
	for i in rows.size():
		var entry: Array = rows[i]
		var key: StringName = entry[0]
		var src := bank.get_node_or_null(NodePath("kit_"+String(key))) as Node3D
		if src == null:
			push_error("Street kit prototype not present: %s"%key)
			continue
		var place := src.duplicate(0) as Node3D
		place.name = "StreetProp_%02d_%s" % [i,key]
		place.set_meta(&"kit_key",key)
		place.transform = Transform3D(Basis(Vector3.UP,float(entry[2])),entry[1])
		add_child(place)
	# Meshes/materials are references shared by the active tier's nodes; no
	# process, animation, physics body, or sleeping outdoor viewport.
	bank.free()
