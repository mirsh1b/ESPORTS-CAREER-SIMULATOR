extends RefCounted

const Walk := preload("res://apartment_preview/art/yard_walk.gd")
const Painter := preload("res://apartment_preview/art/courtyard.gd")
const Pool := preload("res://apartment_preview/streets/common/motor_pool.gd")

static func create(coat: String, scarf: String, has_bag := true) -> Walk:
	var fabric := StandardMaterial3D.new()
	fabric.vertex_color_use_as_albedo = true
	fabric.vertex_color_is_srgb = true
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.roughness = .91
	fabric.rim_enabled = true
	fabric.rim = .18
	fabric.rim_tint = .68
	var walker := Walk.new()
	walker.street_actor = true
	walker.has_bag = has_bag
	walker.coat = Color(coat)
	walker.scarf = Color(scarf)
	walker.make(Painter.new(),fabric)
	walker.position = Vector3.ZERO
	walker.pose_on_route(0.,0.)
	Pool.new().contact(walker,Vector2(1.19,.67),.038)
	return walker
