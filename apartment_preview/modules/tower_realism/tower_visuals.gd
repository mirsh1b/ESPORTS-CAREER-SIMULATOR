extends RefCounted
## Blender MCP authored visuals, anchored to the room's canonical metres.
## Native gameplay nodes, switch/shader circuits and movable parts stay owned by
## the procedural rigs. No equipment balance or component selection changes.
const PATH := "res://apartment_preview/modules/tower_realism/"
const CIRCUITS := ["case_led", "hdd", "drive_led", "setup_rgb", "edge_rgb", "tournament_light", "starter_vent", "volt_glass", "ao", "ao_round", "gauze"]

static func _load_bundle(name:String) -> Node3D:
	var path := PATH + "tower_" + name + ".glb"
	if not ResourceLoader.exists(path): return null
	var packed := load(path) as PackedScene
	if packed == null: return null
	return packed.instantiate() as Node3D

static func _clear_owner(node:Node) -> void:
	for child in node.get_children(): _clear_owner(child)
	node.owner=null

static func _take(bundle:Node3D, name:String, parent:Node3D, offset:=Vector3.ZERO) -> bool:
	var part := bundle.find_child(name,true,false) as Node3D
	if part == null: return false
	_clear_owner(part)
	part.get_parent().remove_child(part)
	parent.add_child(part)
	part.position += offset
	return true

static func attach_modern(parent:Node3D, eq:Dictionary) -> bool:
	var bundle := _load_bundle("modern")
	if bundle == null: return false
	var selected:Array[String] = ["Case%d" % clampi(int(eq.get("case",0)),0,4), "CommonCore"]
	for key:String in ["board","cpu","ram","gpu","ssd","power","cooling"]:
		var prefix := key.to_upper() if key in ["cpu","ram","gpu","ssd"] else key.capitalize()
		var tier := clampi(int(eq.get(key,0)),0,4)
		selected.append("RAM4Dual" if key=="ram" and tier==4 and int(eq.get("board",0))<3 else prefix + str(tier))
	if int(eq.get("cooling",0))<4: selected.append("RoofFans")
	# Check the complete bundle before replacing any procedural surface.
	for name:String in selected:
		if bundle.find_child(name,true,false) == null:
			bundle.free()
			return false
	var art := Node3D.new()
	art.name = "BlenderTowerVisuals"
	parent.add_child(art)
	for name:String in selected: _take(bundle,name,art)
	bundle.free()
	return true

static func attach_legacy(parent:Node3D, name:String, offset:=Vector3.ZERO) -> bool:
	var bundle := _load_bundle("legacy")
	if bundle == null: return false
	var ok := _take(bundle,name,parent,offset)
	bundle.free()
	return ok

static func keep_circuits(batches:Dictionary) -> void:
	for key in batches.keys():
		if not key in CIRCUITS: batches.erase(key)
