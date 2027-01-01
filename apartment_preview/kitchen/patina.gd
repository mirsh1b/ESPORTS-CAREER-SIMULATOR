## Local finishes. Texture dimensions are physical rather than scaled to
## individual faces. The shared room palette is never modified in place.
extends RefCounted
const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const Photo := preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")

static var _satin:Dictionary
static var _polish:Dictionary
static var _porcelain:Dictionary

static func _micro(seed_value:int,frequency:float,low:int,bump:float) -> Dictionary:
	# Two independent maps: tiny surface pits and broad greasy patches.
	# Each is shared by the affected surfaces and generated only on startup.
	const SIDE:=192
	var noise:=FastNoiseLite.new()
	noise.seed=seed_value
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type=FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves=4
	noise.fractal_gain=.47
	noise.frequency=frequency
	var src:=noise.get_seamless_image(SIDE,SIDE,false,false,.11)
	src.convert(Image.FORMAT_L8)
	var normal:=src.duplicate() as Image
	normal.bump_map_to_normal_map(bump)
	normal.generate_mipmaps(true)
	var values:=src.get_data()
	var spec:=PackedByteArray()
	spec.resize(values.size())
	for i in values.size():
		var v:=int(values[i])
		values[i]=low+roundi((255-low)*v/255.)
		spec[i]=clampi(153+roundi(124.*v/255.),0,255)
	var color:=Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_L8,values)
	var rough:=Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_L8,spec)
	color.generate_mipmaps()
	rough.generate_mipmaps()
	return {"normal":ImageTexture.create_from_image(normal),"color":ImageTexture.create_from_image(color),"rough":ImageTexture.create_from_image(rough)}

static func _texture(m:StandardMaterial3D,pack:Dictionary,scale:Vector3,strength:float,diffuse:bool=true):
	m.uv1_triplanar=true
	m.uv1_world_triplanar=false
	m.uv1_triplanar_sharpness=10.
	m.uv1_scale=scale
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness_texture=pack.rough
	m.normal_enabled=true
	m.normal_texture=pack.normal
	m.normal_scale=strength
	if diffuse:
		m.albedo_texture=pack.color

static func prepare(c:Craft):
	if _satin.is_empty():
		_satin=_micro(931,.085,215,1.12)
		_polish=_micro(605,.218,228,.76)
		_porcelain=_micro(248,.051,227,.84)
	for key:String in ["birch","oak","pine","cherry","paint","enamel_mint"]:
		var original:StandardMaterial3D=c.materials[key]
		var finish:=original.duplicate() as StandardMaterial3D
		finish.resource_name="kitchen/"+key
		finish.metallic_specular=.28 if key!="enamel_mint" else .34
		if not finish.roughness_texture:
			finish.roughness_texture=_satin.rough
		finish.roughness=.83 if key!="enamel_mint" else .716
		finish.normal_scale*=1.33
		if key=="cherry":
			# Local veneer, not a single grain projected across separate pieces.
			finish.uv1_world_triplanar=false
		if key=="birch":
			finish.albedo_color=Color("dfc8a9")
		if key=="enamel_mint":
			finish.albedo_color=Color("b1c2b5")
			if Photo.bind(finish,"base/worn_enamel",.38,1.):
				Photo.projected(finish,Vector3.ONE/.90,false)
		c.materials[key]=finish
	# Yellowed enamel on an old domestic appliance is not mirror-polished.
	var shell:=c.materials["paint"].duplicate() as StandardMaterial3D
	shell.resource_name="kitchen/enamel"
	shell.albedo_color=Color("f7ecd5")
	shell.uv1_world_triplanar=false
	shell.uv1_scale=Vector3(1.11,1.07,1.11)
	if not shell.roughness_texture:
		shell.roughness_texture=_porcelain.rough
	shell.roughness=.552
	shell.metallic=.078
	shell.metallic_specular=.45
	shell.normal_scale=.237
	# Original yellowing/scar decals remain separate and untouched; the
	# enamel now uses a real worn paint-on-metal finish, not plaster pores.
	if Photo.bind(shell,"base/worn_enamel",.37,.82):
		Photo.projected(shell,Vector3.ONE/.90,false)
	c.materials["worn_enamel"]=shell
	var edging:=c.materials["oak"].duplicate() as StandardMaterial3D
	edging.resource_name="kitchen/endgrain"
	edging.uv1_scale=Vector3(3.2,1.52,2.14)
	edging.albedo_color=Color("997654")
	edging.roughness=.862
	c.materials["worn_edge"]=edging
	_wash(c)

static func finish(c:Craft):
	for i in 5:
		var tile:StandardMaterial3D=c.materials["glazed_%d"%i]
		tile.roughness=.51+.041*i
		tile.metallic=.008
		tile.metallic_specular=.35
		tile.uv1_offset=Vector3(.326*i,.184*i,.128*i)
		if not Photo.bind(tile,"shared/ceramic_face",.12+.016*i):
			_texture(tile,_porcelain,Vector3.ONE*(3.52+.21*i),.53+.052*i)
		else:
			Photo.projected(tile,Vector3.ONE*(3.52+.21*i),false)
	for key in ["frost","milk_glaze","butter","glaze","chalk","bone","berry","wine","dark_blue","fadedblue","apple","apple_red","vegetable","vegetable2","thermostat","seal_light","crisper_rim"]:
		var ceramic:StandardMaterial3D=c.materials[key]
		var eggshell:bool=key in ["milk_glaze","glaze","bone","berry","dark_blue","fadedblue"]
		ceramic.metallic_specular=.37 if eggshell else .27
		ceramic.roughness=maxf(ceramic.roughness,.395 if eggshell else .612)
		if eggshell and Photo.bind(ceramic,"shared/ceramic_face",.12):
			Photo.projected(ceramic,Vector3.ONE*4.5,false)
		else:
			_texture(ceramic,_porcelain,Vector3.ONE*4.50,.24 if eggshell else .54)
	for key in ["nickel","brass","chrome","brushed","steel","basin","shadow_steel","wire","patina","screw","tin","tin_dark","cap_gold","iron"]:
		var brushed:StandardMaterial3D=c.materials[key]
		var cast:bool=key in ["iron","patina","screw"]
		brushed.metallic_specular=.59 if not cast else .35
		brushed.metallic=clampf(brushed.metallic+.107,.16,.84)
		brushed.roughness=clampf(brushed.roughness+.087,.243,.719)
		if key in ["basin","brushed","steel","chrome"]:
			# Grain from drawing the steel is fine and directional; oilier
			# patches affect the reflected light, not the metal itself.
			var photographed:=Photo.bind(brushed,"shared/brushed_satin",.20)
			if photographed:
				Photo.projected(brushed,Vector3(1./.48,1./.13,1./.20),false)
			else:
				_texture(brushed,_polish,Vector3(1.47,12.7,17.4),.065)
				brushed.roughness_texture=_satin.rough
			brushed.roughness=clampf(brushed.roughness-.083,.232,.614)
			if photographed:
				# The new actual roughness map mean is .40 rather than .63;
				# compensate scalar to preserve intended material-level sheen.
				brushed.roughness=clampf(brushed.roughness*1.575,.32,.94)
			brushed.metallic=minf(.872,brushed.metallic+.144)
		else:
			var grain:=Vector3(2.1,13.,12.7) if not cast else Vector3.ONE*4.23
			_texture(brushed,_satin,grain,.21 if cast else .079)
	for key in ["toast","pulp","cream_cheese","towel","sagechair","foam","sponge","pot_saucer","terracotta","soil","roots","thread_cord"]:
		var fiber:StandardMaterial3D=c.materials[key]
		fiber.roughness=maxf(fiber.roughness,.745)
		fiber.metallic_specular=.16
		if key=="towel" and Photo.bind(fiber,"shared/terry",.68,1.):
			Photo.projected(fiber,Vector3(1./.367,1./.363,1./.367),false)
		elif key in ["sagechair","thread_cord"] and Photo.bind(fiber,"base/cloth",.55):
			Photo.projected(fiber,Vector3.ONE/.27,false)
		else:
			_texture(fiber,_satin,Vector3.ONE*6.13,.91)
	for key in ["lemon_glass","jar_glass","edge_glass","tumbler","glass_bead","water"]:
		var clear:StandardMaterial3D=c.materials[key]
		clear.metallic=0.
		clear.metallic_specular=.64
		clear.roughness=.139 if key=="tumbler" else .106
		clear.clearcoat_enabled=true
		clear.clearcoat=.84
		clear.clearcoat_roughness=.076
		# A very faint grazing glint survives even when the background
		# is as pale as the fridge liner behind the bottle.
		clear.rim_enabled=true
		clear.rim=.098 if key=="lemon_glass" else .043
		clear.rim_tint=.16
	for key in ["bone","berry","glaze","worn_enamel"]:
		var enamel:StandardMaterial3D=c.materials[key]
		enamel.clearcoat_enabled=true
		enamel.clearcoat=.22
		enamel.clearcoat_roughness=.285
	for key in ["flash_wrap","ultra_wrap","ultra_top"]:
		var foil:StandardMaterial3D=c.materials[key]
		if not foil.roughness_texture:
			foil.roughness_texture=_satin.rough
		foil.roughness=.608 if key=="ultra_wrap" else foil.roughness+.064
		foil.metallic_specular=.41
	var oilcloth:StandardMaterial3D=c.materials["checker"]
	oilcloth.roughness=.773
	oilcloth.roughness_texture=_porcelain.rough
	oilcloth.metallic_specular=.24

static func _wash(c:Craft):
	# A stain follows the edges of a support or seal, not a generic vignette
	# overlay. Mapping onto geometry keeps spills in the room as it animates.
	var edge:=Image.create(128,64,false,Image.FORMAT_RGBA8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=341
	for x in 128:
		var u:float=float(x)/127.
		for y in 64:
			var v:float=float(y)/63.
			var a:=smoothstep(.0,.09,minf(u,1.-u))
			a*=pow(1.-v,2.78)*rng.randf_range(.85,1.)
			edge.set_pixel(x,y,Color(.109,.077,.051,a*.525))
	edge.generate_mipmaps()
	var edge_mat:=c.texture("under_rim",ImageTexture.create_from_image(edge))
	edge_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	edge_mat.render_priority=-1
	edge_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	edge_mat.texture_repeat=false
	var abrasion:="""<svg width="512" height="164" xmlns="http://www.w3.org/2000/svg">
	<path d="M37 24Q197 69 450 40 M173 21 274 25M49 57 306 34" fill="none" stroke="#766349" stroke-width="8" opacity=".14"/>
	<path d="M0 19 131 15 137 6 214 8 219 22 367 18 366 25 392 27 399 21 501 22" fill="none" stroke="#806244" opacity=".7" stroke-width="7"/>"""
	for i in 97:
		var x:=rng.randf_range(4.,506.)
		var y:=rng.randf_range(0.,1.)
		var w:=rng.randf_range(.8,17.)*(1.1-y)
		var ink:="#694e36" if i%4!=0 else "#fdedcb"
		abrasion+='<path d="M%f %fl%f %f" stroke="%s" opacity="%f" stroke-width="%f"/>'%[
			x,14.+y*y*142.,w,w*rng.randf_range(-.37,.37),ink,rng.randf_range(.23,.89),rng.randf_range(1.,5.)]
	var decal:=c.svg("scar",abrasion+"</svg>",.92)
	decal.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	decal.texture_repeat=false

static func soft(c:Craft,n:Node3D,p:Vector3,w:float,h:float,rot:Basis=Basis.IDENTITY):
	c.card(n,p,Vector2(w,h),"foot_shadow",rot)

static func edge(c:Craft,n:Node3D,p:Vector3,w:float,h:float,rot:Basis=Basis.IDENTITY):
	c.card(n,p,Vector2(w,h),"under_rim",rot)

static func wear(c:Craft,n:Node3D,p:Vector3,w:float,h:float,rot:Basis=Basis.IDENTITY):
	c.card(n,p,Vector2(w,h),"scar",rot)
