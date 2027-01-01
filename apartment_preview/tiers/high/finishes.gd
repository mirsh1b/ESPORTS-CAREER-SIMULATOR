## Original finishes for the compact 15th-floor apartment. Dark anodized
## structure, oiled boards and matte stone; polished metal only at touchpoints.
extends RefCounted
const Photo := preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")

const Optics:=preload("res://apartment_preview/tiers/art/finish.gd")
static var _cache:Dictionary={}

static func install(c):
	_textured(c,"hi_frame","373638",.27,.41,"shared/metal",.075,Vector3(1./.35,1./.35,1./.35))
	# Matte architectural cabinet coating, actual fine photographic grain.
	var slate:StandardMaterial3D=c.swatch("hi_slate","414246",.62,.01)
	if Photo.bind(slate,"high/matte_laminate",.51,1.):
		Photo.projected(slate,Vector3.ONE/.60,false)
		slate.metallic_specular=.36
	c.swatch("hi_grey","bab1a3",.76)
	c.materials["hi_warm_wall"]=Optics.layer(&"plaster",Color("f4ebda"))
	c.materials["hi_ceiling"]=Optics.layer(&"plaster",Color("fffdf8")).duplicate()
	c.swatch("hi_jamb","665b4e",.50,.02)
	c.swatch("hi_shade","242529",.84)
	_textured(c,"hi_felt","757470",.92,0.,"high/felt",.62,Vector3.ONE/.273)
	_textured(c,"hi_leather","746255",.82,0.,"high/leather",.50,Vector3.ONE/.30)
	_textured(c,"hi_canvas","cabfa8",.98,0.,"shared/terry",.72,Vector3(1./.367,1./.363,1./.367))
	_textured(c,"hi_towel","cabfa8",.98,0.,"shared/terry",.65,Vector3(1./.367,1./.363,1./.367))
	c.swatch("hi_piping","a38e74",.81)
	# The original metallic touchpoint tint stays; directional fine grain
	# changes roughness rather than adding artificial edge dirt.
	_textured(c,"hi_bronze","a58657",.86,.60,"shared/brushed_satin",.20,Vector3(1./.48,1./.13,1./.20))
	_textured(c,"hi_nickel","aeb4b6",.76,.74,"shared/brushed_satin",.22,Vector3(1./.48,1./.13,1./.20))
	c.swatch("hi_knurl","767775",.37,.64)
	c.swatch("hi_rubber","353a3b",.73)
	_textured(c,"hi_hard_white","e7e1d6",.32,.04,"shared/ceramic_face",.13,Vector3.ONE/.25)
	var appliance:StandardMaterial3D=c.swatch("hi_appliance","313437",.34,.06)
	if Photo.bind(appliance,"high/appliance_enamel",.28,1.):
		Photo.projected(appliance,Vector3.ONE/.48,false)
		appliance.metallic_specular=.47
		appliance.clearcoat_enabled=true
		appliance.clearcoat=.20
		appliance.clearcoat_roughness=.17
	# Dedicated opaque black oven glazing, not cabinetry paint. Its subtle
	# real scan coating is almost smooth; actual room reflections supply gloss.
	var oven_glass:StandardMaterial3D=c.swatch("hi_oven_glass","2b3034",.14,0.)
	if Photo.bind(oven_glass,"high/appliance_enamel",.075,.45):
		Photo.projected(oven_glass,Vector3.ONE/.48,false)
		oven_glass.metallic_specular=.58
		oven_glass.clearcoat_enabled=true
		oven_glass.clearcoat=.58
		oven_glass.clearcoat_roughness=.10
	_textured(c,"hi_basin_dark","55595a",.35,.49,"shared/metal",.09,Vector3(3.,4.,4.))
	c.swatch("hi_tint","a4c4d222",.14,.02,0.,true)
	c.swatch("hi_shower_glass","a6bcc52e",.14,.03,0.,true)
	c.swatch("hi_ceramic_edge","b5a68e",.37)
	c.swatch("hi_faucet_glow","fff3cd",.30,.0,.27)
	# Dielectric, not white self-illuminated blades. Light fixtures own
	# actual energy separately; this only describes their frosted lenses.
	c.swatch("hi_diffuser","e8d6a8",.34,.0,.12)
	_textured(c,"hi_knitted","b0a081",.98,0.,"high/knit",.67,Vector3.ONE/.27)
	_textured(c,"hi_cloth","999c98",.98,0.,"high/linen",.64,Vector3.ONE/.27)
	for params:Array in [
		["hi_oak","a38865","c2a983",.57,22,true],
		["hi_walnut","564336","897057",.51,84,true]
	]:
		c.materials[params[0]]=_mat(params[0],Color(params[1]),Color(params[2]),params[3],params[4],params[5])
	c.materials.hi_tint=Optics.glass(&"high")
	c.materials.hi_stone=Optics.layer(&"warm_stone",Color("d9d3ca"))
	c.materials.hi_quartz=Optics.layer(&"honed_stone",Color("efece5"))
	c.materials.hi_concrete=Optics.layer(&"plaster",Color("bab4aa"))

static func _textured(c,key:String,hex:String,roughness:float,metal:float,source:String,relief:float,scale:Vector3) -> void:
	var m:StandardMaterial3D=c.swatch(key,hex,roughness,metal)
	if Photo.bind(m,source,relief):
		# True physical image density, not one stretched decal per tiny handle.
		Photo.projected(m,scale,false)

static func _mat(key:String,deep:Color,light:Color,rough:float,seed:int,long_grain:bool)->StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var pbr:=StandardMaterial3D.new()
	pbr.resource_name=key
	pbr.roughness=1.
	pbr.metallic_specular=.38
	var oak:=key=="hi_oak"
	if Photo.bind(pbr,"high/floor_oak" if oak else "high/walnut",.70 if oak else .62,1.):
		Photo.projected(pbr,Vector3(1./.85,1./1.65,1./1.65) if oak else Vector3(1./.72,1./1.10,1./1.10),false)
		_cache[key]=pbr
		return pbr
	# Compatibility fallback for a partial source-only preview.
	var noise:=FastNoiseLite.new()
	noise.seed=seed
	noise.frequency=.037
	noise.fractal_octaves=3
	var side:=192
	var surface:=Image.create(side,side,false,Image.FORMAT_RGB8)
	var scat:=Image.create(side,side,false,Image.FORMAT_L8)
	for y in side:
		for x in side:
			var u:=float(x)/float(side)
			var v:=float(y)/float(side)
			var n:=noise.get_noise_2d(float(x)*(2.75 if long_grain else 1.65),float(y)*(.29 if long_grain else 1.14))
			var fleck:=noise.get_noise_2d(x*4.141,y*4.287)
			var line:=.095*sin(TAU*(u*(44. if long_grain else 7.)+.77*n+.23*cos(10.*v)))
			var p:=clampf(.62+.36*n+.107*fleck+line,0.,1.)
			surface.set_pixel(x,y,deep.lerp(light,p))
			var r:=clampf(rough+.12*n+.064*fleck-.036*line,.18,.98)
			scat.set_pixel(x,y,Color(r,r,r))
	surface.generate_mipmaps()
	scat.generate_mipmaps()
	var m:=StandardMaterial3D.new()
	m.resource_name=key
	m.albedo_texture=ImageTexture.create_from_image(surface)
	m.roughness=1.
	m.roughness_texture=ImageTexture.create_from_image(scat)
	m.metallic_specular=.38
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key]=m
	return m
