## Original finishes for the compact 15th-floor apartment. Dark anodized
## structure, oiled boards and matte stone; polished metal only at touchpoints.
extends RefCounted

const Optics:=preload("res://apartment_preview/tiers/art/finish.gd")
static var _cache:Dictionary={}

static func install(c):
	c.swatch("hi_frame","373638",.27,.41)
	c.swatch("hi_slate","363638",.68,.04)
	c.swatch("hi_grey","bab1a3",.76)
	c.swatch("hi_warm_wall","e1d7c6",.81)
	c.swatch("hi_ceiling","eeebe3",.88)
	c.swatch("hi_jamb","665b4e",.50,.02)
	c.swatch("hi_shade","242529",.84)
	c.swatch("hi_felt","757470",.92)
	c.swatch("hi_leather","746255",.52)
	c.swatch("hi_canvas","cabfa8",.86)
	c.swatch("hi_piping","a38e74",.81)
	c.swatch("hi_bronze","a58657",.32,.56)
	c.swatch("hi_nickel","aeb4b6",.29,.70)
	c.swatch("hi_knurl","767775",.37,.64)
	c.swatch("hi_rubber","353a3b",.73)
	c.swatch("hi_hard_white","e7e1d6",.26,.04)
	c.swatch("hi_appliance","313437",.34,.26)
	c.swatch("hi_basin_dark","55595a",.35,.49)
	c.swatch("hi_tint","a4c4d222",.14,.02,0.,true)
	c.swatch("hi_shower_glass","a6bcc52e",.14,.03,0.,true)
	c.swatch("hi_ceramic_edge","b5a68e",.37)
	c.swatch("hi_faucet_glow","fff3cd",.30,.0,.27)
	# Dielectric, not white self-illuminated blades. Light fixtures own
	# actual energy separately; this only describes their frosted lenses.
	c.swatch("hi_diffuser","e8d6a8",.34,.0,.12)
	c.swatch("hi_knitted","b0a081",.93)
	c.swatch("hi_cloth","999c98",.88)
	for params:Array in [
		["hi_oak","a38865","c2a983",.57,22,true],
		["hi_walnut","564336","897057",.51,84,true],
		["hi_stone","9c9285","cbc1ae",.69,731,false],
		["hi_quartz","aba493","dbd4c3",.54,725,false],
		["hi_concrete","aaa093","c4baad",.85,164,false]
	]:
		c.materials[params[0]]=_mat(params[0],Color(params[1]),Color(params[2]),params[3],params[4],params[5])
	c.materials.hi_tint=Optics.glass(&"high")
	c.materials.hi_stone=Optics.layer(&"warm_stone",Color("d9d3ca"))
	c.materials.hi_quartz=Optics.layer(&"honed_stone",Color("efece5"))
	c.materials.hi_concrete=Optics.layer(&"plaster",Color("bab4aa"))

static func _mat(key:String,deep:Color,light:Color,rough:float,seed:int,long_grain:bool)->StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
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
