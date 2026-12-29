extends "res://apartment_preview/room/surfaces.gd"
## Acoustically damped powder coat, satin-machined edges, lightly tinted
## tempered glass. No decorative RGB or generative UI texture.
var _premium := {}
var side_glass:ShaderMaterial

func finish_material(id:String) -> Material:
	if id!="starter_smoke":return super.finish_material(id)
	if side_glass==null:
		side_glass=ShaderMaterial.new()
		side_glass.shader=preload("res://apartment_preview/tiers/high/pc/starter_glass.gdshader")
		side_glass.render_priority=3
	return side_glass

func get_surface(id:String) -> StandardMaterial3D:
	if id not in ["pc_powder", "pc_alloy", "starter_steel", "pc_glass", "starter_glass", "pc_frit", "desk_oak", "desk_edge", "pc_braid","pc_white","pc_legend","mouse_graphite"]:
		return super.get_surface(id)
	if _premium.has(id):
		return _premium[id]
	var m := StandardMaterial3D.new()
	m.resource_name=id
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.roughness=.59
	match id:
		"pc_powder":
			m.normal_enabled=super.get_surface("case_powder").normal_enabled
			m.normal_texture=super.get_surface("case_powder").normal_texture
			m.normal_scale=.36
			m.metallic=.23
			m.roughness=.53
		"pc_alloy":
			m.metallic=.72
			m.roughness=.325
			m.anisotropy_enabled=true
			m.anisotropy=.61
		"pc_frit":
			m.metallic=.04
			m.roughness=.36
		"starter_steel":
			m.metallic=.34
			m.roughness=.42
			m.metallic_specular=.32
			m.normal_enabled=true
			m.normal_texture=super.get_surface("case_powder").normal_texture
			m.normal_scale=.165
		"starter_glass":
			# The smoked side panel has less glare than the panoramic case.
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color=Color(.19,.22,.28,.19)
			m.metallic_specular=.19
			m.roughness=.23
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.render_priority=3
		"pc_glass":
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color=Color(.74,.83,.88,.205)
			m.metallic=.19
			m.roughness=.145
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.refraction_enabled=true
			m.refraction_scale=.022
			m.render_priority=3
		"desk_oak":
			m=super.get_surface("walnut").duplicate()
			m.resource_name=id
			m.roughness=.48
		"pc_white":
			m.emission_enabled=true
			m.emission=Color("f6eadb")
			m.emission_energy_multiplier=.40
		"mouse_graphite":
			m=super.get_surface("plastic").duplicate()
			m.resource_name=id
			m.albedo_color=Color("525757")
			m.roughness=.69
			m.metallic_specular=.32
		"pc_legend":
			const MAP := "res://apartment_preview/tiers/high/pc/legends.webp"
			# Source-mode rendering and editor import both work without
			# loading a packed Raw resource by its original absolute path.
			var image:=Image.new()
			if FileAccess.file_exists(MAP) and image.load_webp_from_buffer(FileAccess.get_file_as_bytes(MAP))==OK:
				image.generate_mipmaps()
				m.albedo_texture=ImageTexture.create_from_image(image)
			elif ResourceLoader.exists(MAP):
				m.albedo_texture=load(MAP) as Texture2D
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold=.20
			m.texture_repeat=false
		"pc_braid":
			m.roughness=.88
	_premium[id]=m
	return m
