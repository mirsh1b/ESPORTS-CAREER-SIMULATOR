extends RefCounted
## Physical finish shared by the first-person actor and the two kitchen hands.
## Hand topology supplies the larger creases, tendon shading and blood colour.
## Its UVs remain in bind space (24 mm repeat), not camera/world coordinates.
## Nail UVs are *not* tiled: from the root (v=0) to the free edge (v=1).
## Original, precomputed colour, tangent-normal and linear roughness maps.
## Building a second hand does not rebuild any images or allocate a shader.

const DIR := "res://apartment_preview/player/skin_maps/"
static var _skin: StandardMaterial3D
static var _nail: StandardMaterial3D

static func hand() -> StandardMaterial3D:
	if _skin == null:
		_skin = _material("palm",true)
		# Bare skin: strongly diffuse, a broad imperfect highlight on the
		# knuckle. No wet clearcoat, painted rim or light emitted in shadow.
		_skin.metallic_specular = .322
		_skin.normal_scale = .84
		if RenderingServer.get_current_rendering_method() == "forward_plus":
			# Short optical path only. The physical silhouette and the deep
			# crease between fingers should remain sharp at desk distance.
			_skin.subsurf_scatter_enabled = true
			_skin.subsurf_scatter_skin_mode = true
			_skin.subsurf_scatter_strength = .064
			_skin.subsurf_scatter_transmittance_enabled = true
			_skin.subsurf_scatter_transmittance_color = Color.html("b45f45")
			_skin.subsurf_scatter_transmittance_depth = .007
			_skin.subsurf_scatter_transmittance_boost = .0
	return _skin

static func nail() -> StandardMaterial3D:
	if _nail == null:
		_nail = _material("keratin",false)
		# Longitudinal striae and a satin, not varnished, specular lobe.
		# The pale lunula and slightly irregular free edge are below it.
		_nail.metallic_specular = .405
		_nail.normal_scale = .59
		_nail.clearcoat_enabled = true
		_nail.clearcoat = .087
		_nail.clearcoat_roughness = .363
	return _nail

static func _material(stem:String,tile:bool) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.resource_name = "apartment/hand/" + stem
	result.vertex_color_use_as_albedo = true
	result.vertex_color_is_srgb = true
	result.texture_repeat = tile
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	result.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	result.albedo_texture = _texture(stem+"_base")
	result.normal_texture = _texture(stem+"_n")
	result.normal_enabled = result.normal_texture != null
	result.roughness_texture = _texture(stem+"_r")
	if result.roughness_texture:
		result.roughness = 1.
	else:
		result.roughness = .65 if tile else .44
	if not result.albedo_texture and not tile:
		result.albedo_color = Color.html("d9a497")
	return result

static func _texture(stem:String) -> Texture2D:
	var path := DIR + stem + ".png"
	var tex:Texture2D
	var image:Image
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
		if tex:
			image = tex.get_image()
			if image == null or image.is_empty() or image.has_mipmaps():
				return tex
	elif FileAccess.file_exists(path):
		# Stand-alone project started without a prior editor import.
		image = Image.load_from_file(path)
	if image != null and not image.is_empty():
		if not image.is_compressed() or image.decompress() == OK:
			if image.generate_mipmaps(stem.ends_with("_n")) == OK:
				return ImageTexture.create_from_image(image)
	return tex
