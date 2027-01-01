extends "res://apartment_preview/room/surfaces.gd"
## Keep the normal weave and atlas geometry, change the actual dye lot.
func get_surface(id:String)->StandardMaterial3D:
	if _pool.has(id):
		return _pool[id]
	var m:=super.get_surface(id)
	match id:
		"plaid":
			m.albedo_texture=_image("cotton")
			m.vertex_color_use_as_albedo=true
			m.albedo_color=Color("f7e9d8")
			m.roughness=.81
		"linen":
			m.albedo_texture=_image("cotton")
			m.albedo_color=Color("fff6e8")
			m.roughness=.87
		"walnut":
			m.albedo_color=Color("9d8066")
			Photo.bind(m,"high/walnut",.60,1.)
		"drape":
			m.albedo_texture=_image("cotton")
			m.albedo_color=Color("49434a")
			if Photo.bind(m,"high/velvet",.67,1.):
				m.uv1_scale=Vector3(2.85,2.85,1.)
				m.rim_enabled=true
				m.rim=.24
				m.rim_tint=.56
				m.metallic_specular=.16
		"cotton":
			m.albedo_color=Color("d4c8b3")
	return m
