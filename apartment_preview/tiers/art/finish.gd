extends RefCounted
const Photo := preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")
## Distinct, wavelength-neutral physical finishes. Stone and wood do not
## inherit the same specular response or the same micro-relief as paint.
static var _maps := {}
static var _finishes := {}
const DIRS := ["res://apartment_preview/tiers/art/material_maps/","res://tiers/art/material_maps/"]

static func _tex(stem:String) -> Texture2D:
	if _maps.has(stem):return _maps[stem]
	var actual:=Photo.tex(("shared/" if stem.begins_with("metal") else "high/")+stem)
	if actual:
		_maps[stem]=actual
		return actual
	for base:String in DIRS:
		var fallback:=stem
		if stem.begins_with("quartz") or stem.begins_with("basalt"):
			fallback="stone"+stem.substr(stem.find("_")) if stem.contains("_") else "stone"
		var file:=base+fallback+".png"
		if ResourceLoader.exists(file):
			var t:=load(file) as Texture2D
			if t:
				_maps[stem]=t
				return t
		if FileAccess.file_exists(file):
			var pixels:=Image.load_from_file(file)
			if not pixels or pixels.is_empty():continue
			pixels.generate_mipmaps(stem.ends_with("_n"))
			var result:=ImageTexture.create_from_image(pixels)
			_maps[stem]=result
			return result
	return null

static func glass(tier:StringName) -> StandardMaterial3D:
	var id:=str(tier)+"-glass"
	if _finishes.has(id):return _finishes[id]
	var clean:=tier==&"high"
	var m:=StandardMaterial3D.new()
	m.resource_name="clear low iron / high" if clean else "quiet insulated glass / middle"
	m.albedo_color=Color(.74,.831,.922,.064) if clean else Color(.734,.813,.878,.085)
	m.roughness=.15 if clean else .23
	m.metallic_specular=.48 if clean else .421
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	# Physical highlights and reflection probes, not a reflected picture.
	m.clearcoat_enabled=true
	m.clearcoat=.32 if clean else .21
	m.clearcoat_roughness=.105 if clean else .19
	_finishes[id]=m
	return m

static func layer(key:StringName, override_tint:Color=Color.WHITE) -> StandardMaterial3D:
	var k:=str(key)+str(override_tint)
	if _finishes.has(k):return _finishes[k]
	var m:=StandardMaterial3D.new()
	var row:Array={
	 &"ash":["ash","eee5d9",Vector3(1.72,.91,1.72),.84,.186,.52,-1.],
	 &"dusk_oak":["ash","c8a07f",Vector3(1.34,.83,1.34),.75,.228,.62,-1.],
	 &"honed_stone":["quartz","f2eee8",Vector3(2.22,2.22,2.22),.94,.26,.48,-1.],
	 &"warm_stone":["stone","e7dfd4",Vector3(1.67,1.67,1.67),.92,.23,.64,-1.],
	 &"plaster":["mineral","ece8df",Vector3(1.17,1.17,1.17),.973,.168,.50,-1.],
	 &"basalt":["basalt","ffffff",Vector3(1.82,1.82,1.82),.96,.28,.46,-1.],
	 &"mist_blue":["mineral","a6b0ad",Vector3(1.17,1.17,1.17),.969,.173,.48,-1.],
	 &"porcelain":["quartz","e8e7df",Vector3(2.22,2.22,2.22),.72,.295,.43,-1.],
	 &"bronze":["metal","8f7053",Vector3(3.2,3.8,3.2),.753,.43,.47,.77],
	 &"brushed_steel":["metal","a7aeb4",Vector3(3.5,3.9,3.5),.767,.51,.51,.856]
	}.get(key,["mineral","e0dacf",Vector3(1.6,1.6,1.6),.96,.21,.51,-1.])
	m.resource_name="Tier finish/"+str(key)
	m.albedo_color=Color.html(row[1])*override_tint
	m.roughness=row[3]
	m.metallic_specular=row[4]
	m.uv1_world_triplanar=true
	m.uv1_triplanar=true
	m.uv1_triplanar_sharpness=14.
	m.uv1_scale=row[2]
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_texture=_tex(row[0])
	if row[6]>.0:m.metallic=row[6]
	var p:=_tex(row[0]+"_n")
	if p:
		m.normal_enabled=true
		m.normal_texture=p
		m.normal_scale=row[5]
	var r:=_tex(row[0]+"_r")
	if r:
		m.roughness_texture=r
		m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	_finishes[k]=m
	return m
