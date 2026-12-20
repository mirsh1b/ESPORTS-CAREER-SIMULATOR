extends "res://apartment_preview/room/surfaces.gd"
## Keep the normal weave and atlas geometry, change the actual dye lot.
func get_surface(id:String)->StandardMaterial3D:
	if _pool.has(id):
		return _pool[id]
	var m:=super.get_surface(id)
	match id:
		"plaid":
			m.albedo_texture=null
			m.vertex_color_use_as_albedo=false
			m.albedo_color=Color("858c8b")
			m.roughness=.81
		"linen":
			m.albedo_color=Color("e5dfd1")
			m.roughness=.87
		"walnut":
			m.albedo_color=Color("9d8066")
		"drape":
			m.albedo_color=Color("aaa39b")
		"cotton":
			m.albedo_color=Color("d4c8b3")
	return m
