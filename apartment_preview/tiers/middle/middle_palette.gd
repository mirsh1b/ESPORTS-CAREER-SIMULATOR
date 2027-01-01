extends RefCounted
const Photo := preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")
## Room-specific material instances; shader parameters and geometry IDs
## never change due to another apartment. Fresh finish, not a luxury kit.
const PATH := "res://apartment_preview/tiers/middle/finish/"
var _materials: Dictionary = {}
var _textures: Dictionary = {}

func _tex(id: String) -> Texture2D:
	if _textures.has(id):return _textures[id]
	var actual:=Photo.tex("middle/"+id)
	if actual:
		_textures[id]=actual
		return actual
	var src := PATH+id+".webp"
	if ResourceLoader.exists(src):
		var tx := load(src) as Texture2D
		_textures[id]=tx
		return tx
	if FileAccess.file_exists(src):
		var image := Image.load_from_file(src)
		if image and not image.is_empty():
			image.generate_mipmaps(id.ends_with("_n"))
			var tx := ImageTexture.create_from_image(image)
			_textures[id]=tx
			return tx
	_textures[id]=null
	return null

func _skin(m: StandardMaterial3D,id: String,rough:float,energy:float=.36) -> void:
	m.albedo_texture=_tex(id)
	var relief := _tex(id+"_n")
	if relief:
		m.normal_enabled=true
		m.normal_texture=relief
		m.normal_scale=energy
	var gloss := _tex(id+"_r")
	m.roughness=rough
	if gloss:
		m.roughness_texture=gloss
		m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness=1.

func _contact(id:String) -> Texture2D:
	if _textures.has(id):return _textures[id]
	var image := Image.create_empty(72,72,false,Image.FORMAT_RGBA8)
	for y in 72:
		var v := 2.*(float(y)+.5)/72.-1.
		for x in 72:
			var u := 2.*(float(x)+.5)/72.-1.
			var radius := sqrt(u*u+v*v) if id=="ao_round" else pow(pow(absf(u),4.)+pow(absf(v),4.),.25)
			var a := pow(maxf(1.-radius,0.),1.92)*.88
			image.set_pixel(x,y,Color(.093,.082,.069,a))
	image.generate_mipmaps()
	var tx := ImageTexture.create_from_image(image)
	tx.resource_name="Middle contact "+id
	_textures[id]=tx
	return tx

func get_surface(id: String) -> StandardMaterial3D:
	if _materials.has(id):return _materials[id]
	var m := StandardMaterial3D.new()
	m.resource_name="Middle / "+id
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.74
	m.metallic_specular=.284
	match id:
		"paint":
			_skin(m,"paint",.895,.39)
			m.metallic_specular=.20
			if Photo.tex("middle/paint")==m.albedo_texture:
				Photo.projected(m,Vector3(1.0,1.0,1.0),true)
		"floor_oak":
			_skin(m,"oak_plank",.663,.76)
			m.metallic_specular=.39
			m.roughness=.92
		"oak":
			_skin(m,"oak_joinery",.653,.46)
			m.metallic_specular=.293
		"porcelain":
			_skin(m,"porcelain",.695,.45)
		"stone":
			_skin(m,"counter",.522,.25)
		"laminate":
			_skin(m,"laminate",.674,.265)
		"cloth","linen","curtain":
			_skin(m,id,.873,.545)
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.metallic_specular=.138
			m.rim_enabled=true
			m.rim=.21
			m.rim_tint=.86
		"denim_runner":
			if Photo.bind(m,"middle/denim",.73,1.):
				m.uv1_scale=Vector3(1.81,2.24,1.)
			else:
				_skin(m,"cloth",.873,.545)
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.metallic_specular=.14
			m.rim_enabled=true
			m.rim=.24
			m.rim_tint=.86
		"terry_towel":
			if Photo.bind(m,"shared/terry",.74,1.):
				m.uv1_scale=Vector3(1.09,1.05,1.)
			else:
				_skin(m,"cloth",.873,.545)
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.metallic_specular=.12
			m.rim_enabled=true
			m.rim=.26
			m.rim_tint=.82
		"quilt":
			_skin(m,"quilt",.891,.669)
			m.metallic_specular=.153
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
		"leaf":
			m.roughness=.744
			m.metallic_specular=.225
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
		"abs","rubber":
			_skin(m,"abs",.665 if id=="abs" else .851,.243)
			m.metallic_specular=.284 if id=="abs" else .175
		"chrome":
			m.metallic=.87
			m.roughness=.322
			m.metallic_specular=.61
		"steel":
			_skin(m,"steel",.49,.38)
			m.metallic=.63
			m.metallic_specular=.495
		"ceramic":
			m.roughness=.35
			m.metallic_specular=.407
			if Photo.bind(m,"shared/ceramic_face",.12):
				Photo.projected(m,Vector3.ONE/.25,false)
		"paper":
			m.roughness=.933
			m.metallic_specular=.174
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
		"ao","ao_round":
			m.albedo_texture=_contact(id)
			m.texture_repeat=false
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			m.render_priority=-6
		"glazing":
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color=Color(.84,.923,.966,.095)
			m.roughness=.112
			m.metallic_specular=.52
		"mirror_plain":
			m.metallic=.85
			m.roughness=.14
			m.metallic_specular=.74
			m.albedo_color=Color(.73,.82,.862,.92)
		"bulb":
			m.emission_enabled=true
			m.emission=Color("ffdeb6")
			m.emission_energy_multiplier=1.55
			m.roughness=.35
		"cool_glow":
			m.emission_enabled=true
			m.emission=Color("9fbfff")
			m.emission_energy_multiplier=.0
		"warm_glow":
			m.emission_enabled=true
			m.emission=Color("ffc79d")
			m.emission_energy_multiplier=.0
		"screen":
			m.emission_enabled=true
			m.albedo_texture=_tex("display")
			m.emission_texture=m.albedo_texture
			m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
			m.emission=Color.WHITE
			m.emission_energy_multiplier=.0
			m.albedo_color=Color(.055,.058,.061)
			m.roughness=.41
		"void":
			m.roughness=.97
			m.metallic_specular=.10
		_:
			pass
	_materials[id]=m
	return m
