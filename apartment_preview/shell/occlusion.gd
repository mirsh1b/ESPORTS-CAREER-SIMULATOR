extends RefCounted
## Physical walls act as conservative occluders. Each mask is derived from
## the actual solid geometry, inset on all six sides. There are no distance
## cut-offs, dynamic hide/show switches, room teleports or zero-size holes.

const INSET := .008

static func build(masonry: Node3D) -> void:
	var group := Node3D.new()
	group.name = "InsideOpaqueWalls"
	masonry.add_child(group)
	var index := 0
	for shape: CollisionShape3D in masonry.get_node("Solid").get_children():
		var key := String(shape.name)
		if not (key.begins_with("Wall") or key.begins_with("Lintel")):
			continue
		var solid := shape.shape as BoxShape3D
		if solid == null:
			continue
		var size := solid.size - Vector3.ONE*(2.*INSET)
		if minf(size.x,minf(size.y,size.z)) <= .01:
			continue
		var box := BoxOccluder3D.new()
		box.size = size
		var holder := OccluderInstance3D.new()
		holder.occluder = box
		holder.name = "Core%d" % index
		holder.transform = shape.transform
		group.add_child(holder)
		index += 1
