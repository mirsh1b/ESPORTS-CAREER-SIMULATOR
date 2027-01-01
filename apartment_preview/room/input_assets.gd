extends RefCounted
## GLB visuals only: the original desk keeps all interaction nodes, key/hinge axes,
## pose markers, cursor, cable deformation, lights and collision/price semantics.
const PATH := "res://apartment_preview/assets/realism/inputs/"
const CIRCUITS := ["keyboard_led", "tournament_light", "setup_rgb"]

static func read(kind: String, tier: int, labels: Array, base_profile := "starter") -> Dictionary:
	if tier < 0 or tier > 4:
		return {}
	var suffix := str(tier)
	if tier == 0 and base_profile in ["middle", "high"]:
		suffix = "base_" + base_profile
	var path := PATH + "%s_%s.glb" % [kind, suffix]
	if not ResourceLoader.exists(path, "PackedScene"):
		return {}
	var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
	if packed == null:
		return {}
	var imported := packed.instantiate() as Node3D
	if imported == null:
		return {}
	var result := {}
	for label: String in labels:
		var group := imported.find_child(label, true, false) as Node3D
		if group == null:
			imported.free()
			return {}
		var items := []
		for child: Node in group.find_children("*", "MeshInstance3D", true, false):
			var part := child as MeshInstance3D
			if part == null or part.mesh == null or part.mesh.get_surface_count() == 0:
				continue
			var transform := Transform3D.IDENTITY
			var walk: Node = part
			while walk != null:
				if walk is Node3D:
					transform = (walk as Node3D).transform * transform
				if walk == imported:
					break
				walk = walk.get_parent()
			items.append({"mesh":part.mesh, "transform":transform})
		if items.is_empty():
			imported.free()
			return {}
		result[label] = items
	imported.free()
	return result

static func install(d, data: Dictionary, targets: Dictionary) -> bool:
	# Atomic per device: do not suppress a procedural mesh until every group has
	# imported successfully and every original animated target exists.
	if data.is_empty():
		return false
	for label: String in data:
		if not targets.has(label) or targets[label] == null:
			return false
		var target := targets[label] as Node3D
		if target.get_node_or_null(label + "_Solid") == null:
			return false
	for label: String in data:
		var target := targets[label] as Node3D
		var j := 0
		for item: Dictionary in data[label]:
			var instance := MeshInstance3D.new()
			instance.name = "%s_Photoreal_%02d" % [label, j]
			instance.mesh = item.mesh
			instance.transform = item.transform
			for i in instance.mesh.get_surface_count():
				var mat := instance.mesh.surface_get_material(i)
				if mat == null:
					continue
				for circuit: String in CIRCUITS:
					if mat.resource_name.begins_with("ECS_LED_" + circuit + "_"):
						instance.set_surface_override_material(i, d.mats.finish_material(circuit))
						break
			target.add_child(instance)
			j += 1
		# Retain the AO contact cards and exact original animation/test geometry.
		# Only the solid legacy meshes become hidden, as reversible fallback.
		(target.get_node(label + "_Solid") as GeometryInstance3D).hide()
	return true
