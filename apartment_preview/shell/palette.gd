extends RefCounted
const Photo := preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")

const SurfaceLibrary := preload("res://apartment_preview/art/materials.gd")

static func make() -> Dictionary:
	var palette := {}
	for name: String in SurfaceLibrary.SURFACES:
		palette[name] = SurfaceLibrary.get_mat(name)

	# Lacquers, woods and metalwork. Metallic parts on crimped fittings retain
	# some diffuse light from oxidation instead of reading as chrome mirrors.
	for row in [
		["brass","b99a62",.39,.59], ["brass_worn","785737",.55,.47],
		["copper","965a3b",.48,.61], ["rust","73412e",.82,.14],
		["steel","9b9d96",.34,.66], ["steel_old","646962",.55,.43],
		["chrome","c8d1d1",.20,.69], ["iron","373a38",.62,.39],
		["ebony","252421",.56,.04], ["rubber","403b33",.83,0.],
		["enamel","eae6d9",.31,.04], ["ivory","e0d4b8",.45,.02],
		["porcelain","e4e6dc",.20,.04], ["ceramic","c7d7ce",.29,.02],
		["sage_stripe","63755f",.52,.04], ["jade","57786e",.31,.07],
		["khaki","6c6850",.86,0.], ["cocoa","53382b",.74,0.],
		["door_vinyl","653b2e",.49,.02], ["seam","382924",.66,.01],
		["carmine","9d392a",.42,0.], ["cobalt","3f5e89",.39,.01],
		["sunflower","d59a39",.37,.02], ["navy","28374b",.59,.01],
		["milk","e9e3ca",.75,0.], ["pale_blue","a6b8bf",.60,.01],
		["mint","69ad9b",.47,.02], ["wheat","d3b87c",.75,0.],
		["frosted","adbbb0",.37,.06], ["wax","b6976b",.68,0.]
	]:
		var mat := StandardMaterial3D.new()
		mat.resource_name = "finish/"+row[0]
		mat.albedo_color = Color.html(row[1])
		mat.roughness = row[2]
		mat.metallic = row[3]
		if row[0] in ["porcelain","ceramic","enamel"]:
			if Photo.bind(mat,"shared/ceramic_face",.13):
				Photo.projected(mat,Vector3.ONE/.25,false)
		elif row[0] in ["steel","steel_old","chrome","brass","brass_worn"]:
			if Photo.bind(mat,"shared/metal",.10):
				Photo.projected(mat,Vector3.ONE/.35,false)
		palette[row[0]] = mat

	var glazing := StandardMaterial3D.new()
	glazing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glazing.albedo_color = Color(1.,1.,1.,.50)
	glazing.vertex_color_use_as_albedo = true
	glazing.vertex_color_is_srgb = true
	glazing.resource_name = "finish/winter_glass"
	glazing.roughness = .13
	glazing.metallic = .18
	glazing.cull_mode = BaseMaterial3D.CULL_DISABLED
	palette["glass"] = glazing
	for row in [
		["walnut","oak","806044"], ["jamb_dark","door_paint","b3a78d"],
		["radiator","paint","dfd8c6"], ["radiator_joint","paint","b5ad99"],
		["towel","cotton","e9b38e"], ["bathmat","cotton","638786"],
		["wool","cotton","7d6347"], ["bordeaux","cotton","85423b"],
		["heather","cotton","9ba0a2"], ["heavy_cloth","cotton","384548"],
		["canvas","cotton","c8ba91"], ["strong_blue","cotton","487686"]
	]:
		var duplicate := palette[row[1]].duplicate() as StandardMaterial3D
		duplicate.albedo_color = Color.html(row[2])
		duplicate.resource_name = "finish/"+row[0]
		if row[0]=="walnut":
			if Photo.bind(duplicate,"base/walnut",.49):
				Photo.projected(duplicate,Vector3(1./.48,1./.85,1./.48),true)
		elif row[0] in ["towel","bathmat"]:
			if Photo.bind(duplicate,"shared/terry",.74,1.):
				Photo.projected(duplicate,Vector3(1./.367,1./.363,1./.367),false)
		palette[row[0]] = duplicate
	return palette
