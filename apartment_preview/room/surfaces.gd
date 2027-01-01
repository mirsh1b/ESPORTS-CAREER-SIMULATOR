extends RefCounted
const Photo := preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")

## Native Godot materials for the bedroom. No external shader/global resource changes.
## Both LCDs start on the in-game browser, including standalone room previews.

const PATH := "res://apartment_preview/room/surface/"
# Decode the largest paint/print sheets while the geometry is built.
# This is only for a fresh source checkout. PCK files retain Godot's own
# imported-resource path. Jobs own their Image; textures and materials are
# still created, cached and used only on the main thread.
const EARLY := ["print","poster","books"]

class Sheet:
	var path: String
	var pixels: Image
	var task := -1

	func _init(source: String) -> void:
		path = source

	func decode() -> void:
		var img := Image.new()
		if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			img.generate_mipmaps(path.ends_with("_detail.webp") or path.ends_with("/weave.webp"))
			pixels = img

	func finish() -> Image:
		if task>=0:
			WorkerThreadPool.wait_for_task_completion(task)
			task=-1
		return pixels

var _pool: Dictionary = {}
var _textures: Dictionary = {}
var _early: Dictionary = {}

const LIGHT_SHADERS:={
	"volt_carbon":preload("res://apartment_preview/room/volt_carbon.gdshader"),
	"starter_vent":preload("res://apartment_preview/room/starter_vent.gdshader"),
	"starter_keys":preload("res://apartment_preview/room/starter_keys.gdshader"),
	"edge_rgb":preload("res://apartment_preview/room/edge_rgb.gdshader"),
	"volt_wall":preload("res://apartment_preview/room/volt_wall.gdshader"),
	"setup_rgb":preload("res://apartment_preview/room/setup_light.gdshader"),
	"tournament_light":preload("res://apartment_preview/room/tournament_light.gdshader"),
	"tournament_wall":preload("res://apartment_preview/room/tournament_wall.gdshader")
}
var circuits:Dictionary={}
const Upholstery:=preload("res://apartment_preview/room/eclipse_upholstery.gdshader")
const FINISH_SHADERS:={
	"ridge_print":preload("res://apartment_preview/room/ridge_print.gdshader"),
	"mono_frost":preload("res://apartment_preview/room/mono_frost.gdshader"),
	"eclipse_alloy":preload("res://apartment_preview/room/eclipse_alloy.gdshader"),
	"eclipse_nappa":Upholstery,
	"eclipse_suede":Upholstery,
	"volt_glass":preload("res://apartment_preview/room/volt_glass.gdshader"),
	"volt_metal":preload("res://apartment_preview/room/volt_metal.gdshader"),
	"volt_fabric":preload("res://apartment_preview/room/volt_fabric.gdshader"),
	"volt_mat":preload("res://apartment_preview/room/volt_mat.gdshader")
}
var finishes:Dictionary={}
var _hide:ShaderMaterial

func finish_material(id:String) -> Material:
	if id=="starter_hide":
		if _hide==null:
			_hide=ShaderMaterial.new()
			_hide.shader=preload("res://apartment_preview/room/starter_hide.gdshader")
			_hide.set_shader_parameter("hide",_image("starter_grain"))
		return _hide
	if FINISH_SHADERS.has(id):
		if not finishes.has(id):
			var material:=ShaderMaterial.new()
			material.shader=FINISH_SHADERS[id]
			if material.shader==Upholstery:
				material.set_shader_parameter("hide",_image("starter_grain"))
				material.set_shader_parameter("suede",id=="eclipse_suede")
			finishes[id]=material
		return finishes[id]
	if not LIGHT_SHADERS.has(id):return get_surface(id)
	if not circuits.has(id):
		var mat:=ShaderMaterial.new()
		mat.shader=LIGHT_SHADERS[id]
		if id=="starter_keys":mat.set_shader_parameter("legends",_image("keytops_dark"))
		circuits[id]=mat
	return circuits[id]

func power_lights(on:bool) -> void:
	for mat:ShaderMaterial in circuits.values():
		mat.set_shader_parameter("circuit",float(on))

func prepare() -> void:
	if not OS.has_feature("editor") or OS.get_processor_count()<2: return
	for id: String in EARLY:
		if _textures.has(id) or _early.has(id): continue
		var path := PATH + id + ".webp"
		if not FileAccess.file_exists(path): continue
		var sheet := Sheet.new(path)
		sheet.task = WorkerThreadPool.add_task(sheet.decode,false,"Bedroom "+id)
		if sheet.task>=0: _early[id]=sheet

func finish() -> void:
	# A variant can omit a piece of decor. Still retire any unclaimed task,
	# without keeping its decoded image alive for the life of the apartment.
	for sheet: Sheet in _early.values():
		sheet.finish()
	_early.clear()

func _image(id: String) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	# The fitted bed, curtain and carpet retain their exact original print/UV.
	# Only the authored PBR surface uses new images; PC/keys/shaders unchanged.
	if id in ["cotton","linen","plaid","drape","kerman"] or id.ends_with("_photo_n") or id.ends_with("_photo_r"):
		var key:=id.replace("_photo_n","_n").replace("_photo_r","_r")
		var actual:=Photo.tex("room/"+key)
		if actual:
			_textures[id]=actual
			return actual
	var path := PATH + id + ".webp"
	if id in ["starter_maple","oak_plank_n","oak_plank_r"]:
		path="res://apartment_preview/tiers/middle/finish/"+("oak_plank" if id=="starter_maple" else id)+".webp"
	if id=="keytops_dark":path="res://apartment_preview/tiers/middle/finish/keytops_dark.webp"
	var texture: Texture2D
	# A fresh unpack has no .ctex cache yet. Reading its source bytes also gives
	# deterministic mipmaps before the editor first detects these as 3D assets.
	# Exported builds use the engine's imported resource in the PCK.
	var packed := id.ends_with("_detail") or id.ends_with("_satin") or id in [
		"weave","cotton","drape","plaid","linen","kerman","chair_twill","abs","case_powder",
		"board","hardware","walnut","zinc","worktop","factory","starter_maple","oak_plank_n","oak_plank_r"]
	if packed and ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	if texture == null and OS.has_feature("editor") and FileAccess.file_exists(path):
		var sheet := _early.get(id) as Sheet
		if sheet==null:
			sheet = Sheet.new(path)
			sheet.decode()
		else:
			_early.erase(id)
		var pixels := sheet.finish()
		if pixels!=null:
			texture = ImageTexture.create_from_image(pixels)
			texture.resource_name = "Bedroom_" + id
	if texture == null and ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	if texture == null:
		push_error("Bedroom surface missing: " + id)
		return null
	_textures[id] = texture
	return texture

func get_surface(id: String) -> StandardMaterial3D:
	if _pool.has(id):
		return _pool[id]
	var m := StandardMaterial3D.new()
	m.resource_name = "Bedroom · " + id
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.63
	m.metallic_specular = 0.35
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var n := ""
	var satin := ""
	match id:
		"ice_strip":
			m.emission_enabled=true
			m.emission=Color("4fcffa")
			m.emission_energy_multiplier=2.3
		"rubber":
			m.roughness = 0.85
			m.metallic_specular = 0.21
		"plastic":
			m.albedo_texture = _image("abs")
			m.metallic_specular = .277
			n = "abs_detail"
			satin = "abs_satin"
			m.normal_scale = .361
		"hardware":
			m.albedo_texture = _image(id)
			m.metallic_specular = .291
			n = "hardware_detail"
			satin = "hardware_satin"
			m.normal_scale = .412
			m.texture_repeat = false
		"board", "factory":
			m.albedo_texture = _image(id)
			n = id + "_detail"
			m.texture_repeat = id == "board"
			m.roughness = .465 if id=="board" else .655
			m.metallic = .16 if id=="board" else .0
			m.metallic_specular = .365
			m.normal_scale = .68 if id=="board" else .42
		"zinc":
			# Dull conversion coating over roll-formed sheet. Scratches and
			# exposed flakes follow the same 192 mm tile in all three maps.
			m.albedo_texture = _image("zinc")
			n = "zinc_detail"
			satin = "zinc_satin"
			m.metallic = .49
			m.metallic_specular = .486
			m.normal_scale = .654
		"case_powder":
			# Polymer paint over stamped sheet. The cut edges use zinc.
			m.albedo_texture = _image("case_powder")
			m.metallic = .042
			m.metallic_specular = .325
			n = "case_powder_detail"
			satin = "case_powder_satin"
			m.normal_scale = .65
		"mono_wall","mono_satin":
			m.roughness=.53 if id=="mono_satin" else .89
			m.metallic_specular=.19
			n="abs_detail"
			m.normal_scale=.13
		"mono_weave":
			m.albedo_texture=_image("chair_twill")
			m.roughness=.94
			m.metallic_specular=.10
			n="chair_twill_detail"
			m.normal_scale=.52
		"mono_led":
			m.emission_enabled=true
			m.emission=Color("f6f7ff")
			m.emission_energy_multiplier=2.1
		"mono_hide","mono_suede":
			var suede:=id=="mono_suede"
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.roughness=.86 if suede else .51
			m.metallic_specular=.19 if suede else .38
			m.rim_enabled=true
			m.rim=.24 if suede else .11
			m.rim_tint=.69
			if suede:m.albedo_texture=_image("chair_twill")
			n="chair_twill_detail" if suede else "abs_detail"
			m.normal_scale=.62 if suede else .58
		"starter_leather":
			# Fine pebbled grain with a broad, soft reflection on the rolled edges.
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.roughness=.466
			m.metallic_specular=.31
			m.rim_enabled=true
			m.rim=.20
			m.rim_tint=.37
			n="abs_detail"
			m.normal_scale=.88
		"starter_maple":
			m.albedo_texture=_image(id)
			m.roughness=.57
			m.metallic_specular=.26
			n="oak_plank_n"
			satin="oak_plank_r"
			m.normal_scale=.65
		"starter_plaster":
			m.roughness=.91
			m.metallic_specular=.19
			n="case_powder_detail"
			m.normal_scale=.14
		"starter_satin":
			m.roughness=.436
			m.metallic=.16
			m.metallic_specular=.36
			n="case_powder_detail"
			m.normal_scale=.11
		"starter_lacquer":
			m.roughness=.365
			m.metallic_specular=.37
			m.clearcoat_enabled=true
			m.clearcoat=.21
			m.clearcoat_roughness=.41
			n="abs_detail"
			m.normal_scale=.055
		"starter_felt":
			m.albedo_texture=_image("chair_twill")
			m.roughness=.91
			m.metallic_specular=.14
			m.normal_scale=.40
			n="chair_twill_detail"
		"starter_thread":
			m.roughness=.6
			m.metallic_specular=.38
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.rim_enabled=true
			m.rim=.34
			m.rim_tint=.84
			n="weave"
			m.normal_scale=.42
		"seat_nappa":
			m.roughness=.56
			m.metallic_specular=.32
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			n="chair_twill_detail"
			m.normal_scale=.18
		"chair_twill":
			m.albedo_texture = _image("chair_twill")
			m.metallic_specular = .140
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			n = "chair_twill_detail"
			satin = "chair_twill_satin"
			m.normal_scale = .50
		"pc_cable":
			# Worn, still flexible PVC; harder highlight than the front ABS,
			# softer than exposed metal clips and the plated steel frame.
			m.roughness = .522
			m.metallic_specular = .369
		"pc_fan":
			m.albedo_texture = _image("abs")
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = .72
			m.metallic_specular = .22
			n = "abs_detail"
			m.normal_scale = .14
		"speaker_cone":
			# Paper diaphragm / grey fabric guard on the analogue speakers.
			# Subtle, diffuse response, separate from the hard ABS surround.
			m.roughness = .936
			m.metallic_specular = .119
			n = "weave"
			m.normal_scale = .235
		"opal":
			m.roughness = .387
			m.metallic_specular = .322
			m.emission_enabled = true
			m.emission = Color("ffd099")
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			m.emission_texture = _image("opal_light")
			m.texture_repeat = false
			m.emission_energy_multiplier = .0
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"ceramic":
			m.roughness = .36
			m.metallic_specular = .387
			n = "abs_detail"
			m.normal_scale = .104
		"tea":
			m.roughness = .15
			m.metallic_specular = .301
		"enamel":
			m.roughness = 0.25
			m.metallic_specular = 0.46
		"black_glass":
			m.roughness = 0.13
			m.metallic_specular = 0.50
			m.metallic = 0.34
		"metal":
			m.roughness = 0.31
			m.metallic_specular = 0.61
			m.metallic = 0.72
		"iron":
			m.roughness = 0.53
			m.metallic = 0.44
		"paper":
			m.roughness = 0.98
			m.metallic_specular = 0.14
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"leaf":
			m.roughness = 0.46
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"worktop", "walnut":
			m.albedo_texture = _image(id)
			m.metallic_specular = .298 if id == "walnut" else .287
			n = id + "_detail"
			satin = id + "_satin"
			m.normal_scale = .71 if id == "worktop" else .65
		"cotton", "linen", "plaid", "drape", "kerman":
			m.albedo_texture = _image(id)
			m.roughness = .959
			m.metallic_specular = .135
			if Photo.tex("room/"+id+"_n") and Photo.tex("room/"+id+"_r"):
				n=id+"_photo_n"
				satin=id+"_photo_r"
			else:n="weave"
			m.normal_scale = .68 if id == "kerman" else .64
			m.rim_enabled = true
			m.rim = .21
			m.rim_tint = .85
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"gauze":
			m.albedo_texture = _image(id)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.93
		"ao", "ao_round":
			m.albedo_texture = _image(id)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.render_priority = -6
			m.texture_repeat = false
		"cursor":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"keytops","keytops_dark":
			m.albedo_texture = _image(id)
			m.metallic_specular = .267
			m.texture_repeat = false
			n = "key_detail"
			satin = "key_satin"
			m.normal_scale = .552
		"print", "books", "poster", "landscape", "workshop", "eclipse_prints":
			m.albedo_texture = _image(id)
			if id=="eclipse_prints":m.albedo_color=Color(1.48,1.48,1.48)
			m.roughness = 0.72
			m.metallic_specular = 0.22
			m.texture_repeat = false
		"workshop_ink":
			m.albedo_texture = _image(id)
			m.texture_repeat = false
			m.roughness = .723
			m.metallic_specular = .158
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = .34
		"starter_courtyard","browser_side":
			m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_texture=_image(id)
			m.texture_repeat=false
		"lava_glass":
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color=Color(1.,.44,.08,.28)
			m.roughness=.12
			m.metallic_specular=.8
		"lcd_black":
			m.albedo_texture = _image(id)
			m.texture_repeat = false
			n = "lcd_grain_detail"
			satin = "lcd_satin"
			m.normal_scale = .21
			m.metallic_specular = .248
		"meter_ink":
			m.emission_enabled = true
			m.emission = Color("7ca6c2")
			m.emission_energy_multiplier = 0.
			m.roughness = .44
		"display","post","start":
			# The actual lit LCD contributes its own light, not a fully white emissive card.
			m.albedo_texture = _image("browser_home" if id=="display" else id)
			m.albedo_color = Color(.22, .22, .22)
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			m.emission = Color.WHITE
			m.emission_energy_multiplier = .0
			m.texture_repeat = false
			# Same physical anti-glare polarizer when transmitting the
			# backlight, keeping the desktop artwork pixel-for-pixel intact.
			n = "lcd_grain_detail"
			satin = "lcd_satin"
			m.normal_scale = .106
			m.metallic_specular = .214
		"case_led","keyboard_led","lcd_led","drive_led":
			# Independent from the router and the power strip.
			m.emission_enabled = true
			m.emission = Color("9ccb7f") if id=="keyboard_led" else Color("73b889")
			m.emission_energy_multiplier = .0
			m.roughness = .32
		"green", "amber", "hdd", "bulb", "lamp_lining":
			m.emission_enabled = true
			match id:
				"green":
					m.emission = Color("7fd48c")
					m.emission_energy_multiplier = 1.28
				"amber":
					m.emission = Color("ffa949")
					m.emission_energy_multiplier = 1.4
				"hdd":
					m.emission = Color("ff8245")
					m.emission_energy_multiplier = 0.25
				"bulb":
					m.emission = Color("ffddaa")
					m.emission_energy_multiplier = 2.4
				"lamp_lining":
					m.emission = Color("ffc876")
					m.emission_energy_multiplier = 0.42
		_:
			push_warning("Unknown bedroom surface: " + id)
	if not satin.is_empty():
		# Independent micron-scale gloss. The shader multiplies the sampled
		# linear channel by roughness rather than adding a second layer.
		m.roughness = 1.
		m.roughness_texture = _image(satin)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	if not n.is_empty():
		m.normal_enabled = true
		m.normal_texture = _image(n)
	_pool[id] = m
	return m
