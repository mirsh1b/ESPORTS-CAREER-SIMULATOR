extends RefCounted
const Photo := preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")
## Physical tiling in metres. Wall pattern and grout line up over window reveals,
## head pieces and door cut-outs even when the walls are many independent meshes.
## Shared resources: duplicate the material first when changing a single object.

# Map, tint, width, height, roughness, normal strength, F0 control, backup colour.
const SURFACES := {
	"wallpaper":     ["paper", "ffffff", 1.06, 1.20, .99, .50, .070, "d8c6a4"],
	"plaster":       ["lime", "ede1c5", .83, .83, .99, .61, .100, "dcd0b6"],
	"ceiling":       ["lime", "fcf7e9", .74, .74, .99, .431, .091, "e6e1d3"],
	"kitchen_lower": ["paint", "a6baaa", .96, .96, .81, .38, .21, "96aa97"],
	"paint":         ["paint", "e6e3d6", .75, .75, .83, .438, .209, "d4d0c4"],
	"door_paint":    ["paint", "f7ecd5", .65, .79, .81, .455, .229, "e6dac1"],
	"enamel_mint":   ["paint", "abc9ba", .46, .67, .622, .238, .377, "9dbcae"],
	"parquet":       ["batten", "fff3dc", 3.40, 3.40, .56, .74, .44, "a57147"],
	"linoleum":      ["lino", "f9f8f6", 1.44, 1.44, .61, .41, .32, "ab8c68"],
	"tile":          ["ceramic", "fffaf0", 1.20, 1.20, .46, .34, .45, "ded7c3"],
	"tiles_wall":    ["ceramic", "b3d4c8", 1.20, 1.20, .43, .38, .44, "a1c1b4"],
	"tiles_floor":   ["ceramic", "c7a472", .80, .80, .58, .46, .37, "b78d58"],
	"birch":         ["birch", "f4d8ae", .64, .83, .53, .41, .34, "daba88"],
	"oak":           ["veneer", "d29861", .48, .85, .61, .65, .37, "b37a48"],
	"cherry":        ["cherry", "b9724c", .39, .87, .47, .44, .38, "9d5535"],
	"pine":          ["pine", "e6bd84", .22, .72, .83, .54, .26, "caa269"],
	"cotton":        ["cloth", "d3cec2", .28, .29, .99, .67, .126, "bfb9ae"],
	"rug":           ["kilim", "ffffff", .96, .96, .99, .68, .093, "833d2e"],
	"curtain":       ["cloth", "f8edd0", .33, .35, .99, .63, .112, "ece0c7"]
}

static var _library: Dictionary = {}
static var _images: Dictionary = {}

static func get_mat(key: String) -> StandardMaterial3D:
	if _library.has(key):
		return _library[key]
	if not SURFACES.has(key):
		push_warning("Неизвестный материал '%s', использована краска" % key)
		return get_mat("paint")
	var row: Array = SURFACES[key]
	var out := StandardMaterial3D.new()
	out.resource_name = "apartment/" + key
	out.uv1_triplanar = true
	out.uv1_world_triplanar = true
	out.uv1_triplanar_sharpness = 16.0
	out.uv1_scale = Vector3(1.0 / float(row[2]), 1.0 / float(row[3]), 1.0 / float(row[2]))
	out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	out.texture_repeat = true
	out.roughness = row[4]
	out.metallic_specular = row[6]
	var base := _texture(row[0])
	if base:
		out.albedo_texture = base
		out.albedo_color = Color.html(row[1])
		var grain := _texture(row[0]+"_r")
		if grain:
			out.roughness_texture = grain
			out.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		var bump := _texture(row[0] + "_n")
		if bump:
			out.normal_enabled = true
			out.normal_texture = bump
			out.normal_scale = row[5]
	else:
		out.albedo_color = Color.html(row[7])
	if key in ["cotton","curtain","rug"]:
		out.rim_enabled = true
		out.rim = .19
		out.rim_tint = .85
	_library[key] = out
	return out

static func _texture(stem: String) -> Texture2D:
	if _images.has(stem):
		return _images[stem]
	# Photo materials are calibrated in metres. The original source remains a
	# clean-checkout fallback, and preserves every existing material ID.
	var actual:=Photo.tex("base/"+stem)
	if actual:
		_images[stem]=actual
		return actual
	var fallback:=stem
	for wood in ["birch","cherry","pine"]:
		if stem.begins_with(wood):
			fallback="veneer"+stem.substr(wood.length())
			break
	var path := "res://apartment_preview/art/maps/%s.png" % fallback
	var tex: Texture2D
	# Imported files (editor and export) or a clean project opened without import.
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var source := Image.load_from_file(path)
		if source and not source.is_empty():
			source.generate_mipmaps(stem.ends_with("_n"))
			tex = ImageTexture.create_from_image(source)
	if tex:
		_images[stem] = tex
	return tex
