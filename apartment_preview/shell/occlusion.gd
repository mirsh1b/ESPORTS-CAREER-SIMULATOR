extends RefCounted
## Physical walls act as conservative occluders. Each mask is derived from
## the actual solid geometry, inset on all six sides. There are no distance
## cut-offs, dynamic hide/show switches, room teleports or zero-size holes.

const INSET := .008

static func build(masonry: Node3D) -> void:
	var group := Node3D.new()
	group.name = "InsideOpaqueWalls"
	masonry.add_child(group)
	for shape: CollisionShape3D in masonry.get_node("Solid").get_children():
		var key := String(shape.name)
		var solid := shape.shape as BoxShape3D
		if not solid:continue
		if key.begins_with("Wall") or key.begins_with("Lintel"):
			add_wall(group,shape.transform,solid.size)
		elif key=="Floor":
			# The starter's contiguous visual slab is slightly narrower
			# than the locomotion collider. Fit strictly inside the mesh.
			add_wall(group,shape.transform,solid.size-Vector3(.10,.020,.10))
		elif key=="ceiling":
			add_wall(group,shape.transform,solid.size-Vector3(.04,.020,.04))

static func add_wall(parent: Node3D, placement: Transform3D, extent: Vector3) -> void:
	var size := extent - Vector3.ONE*(2.*INSET)
	if minf(size.x,minf(size.y,size.z)) <= .01:
		return
	var box := BoxOccluder3D.new()
	box.size = size
	var holder := OccluderInstance3D.new()
	holder.occluder = box
	holder.transform = placement
	parent.add_child(holder)
