extends RefCounted

## Native editable Blender meshes share the existing interaction transforms.
## Do not remove any original moving part or anchor; a missing import falls back.
const FOLDER: String = "res://apartment_preview/assets/accessory_remodel/"

static func _scene(id: String) -> Node3D:
	var path := FOLDER + id + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	return packed.instantiate() as Node3D if packed != null else null

static func _mesh(scene: Node3D, label: String) -> Mesh:
	var node := scene.find_child(label, true, false) as MeshInstance3D
	return node.mesh if node != null else null

static func base_chair(undercarriage: Node3D, script_path: String) -> void:
	var style := "middle" if script_path.contains("/middle/") else ("high" if script_path.contains("/high/") else "low")
	var scene := _scene("base_chair_"+style)
	if scene == null:
		return
	var targets: Dictionary = {"RunningGear": undercarriage, "Swivel": undercarriage.get_node_or_null("Swivel"), "FoamCushion": undercarriage.get_node_or_null("Swivel/FoamCushion")}
	for i: int in 5:
		var axle := "Axle_%02d" % i
		targets[axle] = undercarriage.get_node_or_null(axle)
	var meshes: Dictionary = {}
	for label: String in targets:
		var mesh := _mesh(scene,label)
		if targets[label] == null or mesh == null:
			scene.free()
			return
		meshes[label] = mesh
	for label: String in targets:
		var parent: Node3D = targets[label]
		for child: Node in parent.get_children():
			if child is MeshInstance3D and not child.name.ends_with("_Detail"):
				child.hide()
		var replacement := MeshInstance3D.new()
		replacement.name = "Blender_"+label
		replacement.mesh = meshes[label]
		parent.add_child(replacement)
	scene.free()

static func headset(target: MeshInstance3D) -> void:
	var scene := _scene("live_headset")
	if scene == null:
		return
	var model := _mesh(scene,"Headset")
	if model != null:
		target.mesh = model
	scene.free()

static func specification(id: String, origin: Vector3, basis := Basis.IDENTITY) -> Array:
	return [id, Transform3D(basis,origin)]

## Separate only the accessory's static batch; retain all procedural light,
## animated switch, shadow decal and event targets. Unchanged when no asset.
static func replace(d, specs: Array, native: Callable, keep: Array = []) -> void:
	var nodes: Array[Node3D] = []
	for spec: Array in specs:
		var model := _scene(spec[0])
		if model == null:
			for existing: Node3D in nodes:
				existing.free()
			native.call()
			return
		nodes.append(model)
	var previous: Dictionary = d._batches
	var origin: Transform3D = d._place
	d._batches = {}
	native.call()
	var contacts: Dictionary = d._batches
	for id: String in contacts.keys():
		if id not in ["ao","ao_round","gauze"] and id not in keep:
			contacts.erase(id)
	# Append unchanged material batches with corrected vertex indices; no change
	# to the original furniture batch boundaries or shared dynamic material.
	for id: String in contacts:
		var src = contacts[id]
		if not previous.has(id):
			previous[id] = src
			continue
		var dst = previous[id]
		var offset: int = dst.points.size()
		dst.points.append_array(src.points)
		dst.normals.append_array(src.normals)
		dst.tangents.append_array(src.tangents)
		dst.colors.append_array(src.colors)
		dst.coords.append_array(src.coords)
		for index: int in src.indices:
			dst.indices.append(index+offset)
	d._batches = previous
	for i: int in nodes.size():
		var model: Node3D = nodes[i]
		model.name = "Blender_"+str(specs[i][0])
		d.root.add_child(model,true)
		model.transform = origin * specs[i][1]
