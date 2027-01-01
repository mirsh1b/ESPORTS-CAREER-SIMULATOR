extends RefCounted
## Apartment-only PBR textures, authored from CC0 photoscans in Blender.
## A shared resource cache prevents duplicate GPU allocations across physical
## surface instances. Geometry, collision, station poses and UI stay untouched.
const PATH := "res://apartment_preview/assets/photoreal_pbr/"
static var _textures: Dictionary = {}

static func tex(key:String) -> Texture2D:
	if _textures.has(key):
		# A weak cache deduplicates resources while attached to actual materials,
		# without pinning every visited apartment in VRAM forever.
		var prior:=_textures[key].get_ref() as Texture2D
		if prior:return prior
		_textures.erase(key)
	var suffix:=".png" if key.ends_with("_n") or key.ends_with("_r") else ".webp"
	var path := PATH+key+suffix
	var result:Texture2D
	# Production builds use native compressed GPU imports with mipmaps.
	# A clean source-only preview can still load the exact same pixel data.
	if ResourceLoader.exists(path):result=load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var pixels:=Image.load_from_file(path)
		if pixels and not pixels.is_empty():
			pixels.generate_mipmaps(key.ends_with("_n"))
			result=ImageTexture.create_from_image(pixels)
			result.resource_name="Apartment photo/"+key
	if result:_textures[key]=weakref(result)
	return result

static func bind(mat:StandardMaterial3D,key:String,strength:float,rough_scale:float=-1.) -> bool:
	# All three channels are required before changing a material, so a partially
	# transferred source package can never end up with a mismatched normal map.
	var col:=tex(key)
	var nor:=tex(key+"_n")
	var rou:=tex(key+"_r")
	if not col or not nor or not rou:return false
	mat.albedo_texture=col
	mat.normal_enabled=true
	mat.normal_texture=nor
	mat.normal_scale=strength
	mat.roughness_texture=rou
	mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	if rough_scale>=0.:mat.roughness=rough_scale
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat=true
	return true

static func projected(mat:StandardMaterial3D,scale:Vector3,world:bool=false) -> void:
	mat.uv1_scale=scale
	mat.uv1_triplanar=true
	mat.uv1_world_triplanar=world
	mat.uv1_triplanar_sharpness=14.
