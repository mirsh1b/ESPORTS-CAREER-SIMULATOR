## The dial is deliberately mechanical. Numbers are printed on the fixed
## collar; flutes, witness mark and tarnished brass hub sit on the knob.
extends RefCounted

const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const Print=preload("res://apartment_preview/kitchen/print.gd")

static func dial(c:Craft,n:Node3D):
	var p:=Vector3(.129,1.462,.20374)
	var facing:=Basis(Vector3.RIGHT,PI*.5)
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="360" height="360">'
	svg+='<circle cx="180" cy="180" r="177" fill="#dadbc9" stroke="#71878c" stroke-width="3"/>'
	svg+='<circle cx="180" cy="180" r="114" fill="#6c7d7a"/>'
	for i in 25:
		var angle:=deg_to_rad(-134.+268.*i/24.)
		var radial:=Vector2(sin(angle),-cos(angle))
		var a:=Vector2(180,180)+radial*117.
		var b:=a+radial*(16. if i%4==0 else 8.)
		svg+='<path d="M%.2f %.2f L%.2f %.2f" stroke="#344653" stroke-width="%.1f"/>'%[a.x,a.y,b.x,b.y,6. if i%4==0 else 3.]
		if i%4==0:
			var number:=Vector2(180,180)+radial*153.
			svg+=Print.ink(str(i/4),number.x-9.,number.y-13.,18.,26.,"293f52",1.56)
	svg+=Print.ink("ХОЛОД",140.,311.,80.,18.,"465d63",1.27)
	c.svg("temperature",svg+"</svg>",.55,.03,true)
	c.card(n,p+Vector3.BACK*.00091,Vector2(.074,.074),"temperature")
	c.turned(n,p,[Vector2(.0357,0),Vector2(.0369,.00025),Vector2(.0363,.00078),Vector2(.022,.00078)],"wire",52,{},facing)
	c.turned(n,p,[Vector2(.0208,.0006),Vector2(.0217,.0022),Vector2(.0217,.0039),
		Vector2(.0184,.0042),Vector2(.0184,.0124),Vector2(.0176,.0145),
		Vector2(.0157,.0156),Vector2(.0064,.0156),Vector2(.0057,.0143),Vector2(0,.0143)],
		"butter",36,{0:"screw",1:"screw",2:"ink",8:"brass"},facing)
	for i in 28:
		var turn:=Basis(Vector3.BACK,-TAU*i/28.)
		c.box(n,p+turn*Vector3(0,.0184,.00855),Vector3(.00129,.00152,.0084),"milk_glaze",0.,turn)
	var mark:=Basis(Vector3.BACK,-.334)
	c.box(n,p+mark*Vector3(0,.01215,.01571),Vector3(.00215,.00745,.0005),"preserves",0.,mark)
	c.box(n,p+Vector3.BACK*.0146,Vector3(.0078,.00112,.00049),"ink",0.,Basis(Vector3.BACK,.571))

## Each dish is hollow and nested. Bands are part of the turned glaze
## profile, not translucent discs across the fruit.
static func plates(c:Craft,n:Node3D):
	# Height to the next foot at 54.5 and 55.8 mm from this dish's
	# centre. Two slightly eccentric blue rims settle into the green one.
	const LAYERS:=[.77888,.78785,.79701]
	for i in 3:
		var p:=Vector3(.114+.0016*sin(i*2.),LAYERS[i],-.025+.001*cos(i))
		var stripe:="milk_blue" if i!=1 else "sage_lid"
		c.turned(n,p,[Vector2(0,.0036),Vector2(.047,.0036),Vector2(.048,0),Vector2(.053,0),
			Vector2(.054,.0038),Vector2(.066,.005),Vector2(.082,.015),Vector2(.092,.0206),
			Vector2(.096,.0217),Vector2(.098,.0235),Vector2(.098,.0257),Vector2(.096,.0266),
			Vector2(.093,.0258),Vector2(.09,.0249),Vector2(.088,.0241),Vector2(.086,.0233),
			Vector2(.078,.0189),Vector2(.063,.0102),Vector2(.052,.0086),Vector2(0,.0086)],
			"milk_glaze",34,{8:stripe,9:stripe,10:stripe,13:stripe})

## A saved half lemon on an odd saucer. Use a single radial pulp texture
## rather than hundreds of individual translucent sacs in the lower shelf.
static func half_lemon(c:Craft,n:Node3D):
	var p:=Vector3(-.183,.779,.102)
	c.turned(n,p,[Vector2(0,0),Vector2(.025,0),Vector2(.031,.002),Vector2(.044,.008),
		Vector2(.045,.0095),Vector2(.043,.011),Vector2(.03,.005),Vector2(0,.004)],
		"milk_glaze",24,{3:"sage_lid",4:"sage_lid"})
	var first:=p+Vector3(-.003,.0042,.001)
	var tilt:=Basis(Vector3.RIGHT,.29)*Basis(Vector3.BACK,-.047)
	# The peel has a broad foot where its weight flattens against the plate.
	var fruit:=first+Vector3(.001,.0362,.003)
	c.swatch("peel","e4b54a",.55)
	c.turned(n,fruit,[Vector2(.0,-.0365),Vector2(.005,-.0364),Vector2(.010,-.032),
		Vector2(.016,-.0295),Vector2(.024,-.023),Vector2(.028,-.017),Vector2(.0302,-.009),
		Vector2(.0309,-.002),Vector2(.0306,.0001),Vector2(.029,.00043),Vector2(0,.00048)],"peel",32,{9:"butter"},tilt)
	var rng:=RandomNumberGenerator.new()
	rng.seed=21038
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256">'
	svg+='<circle cx="128" cy="128" r="127" fill="#efe3b2"/>'
	var separator:=PackedFloat32Array()
	for i in 9:
		separator.append(TAU*i/9.+rng.randf_range(-.09,.09))
	separator.append(separator[0]+TAU)
	for i in 9:
		var low:=separator[i]+.014
		var high:=separator[i+1]-.014
		var left:=Vector2.from_angle(low)
		var right:=Vector2.from_angle(high)
		var outer:=rng.randf_range(105.,114.)
		var d:=left*outer
		var e:=right*outer
		svg+='<path d="M%.2f %.2f L%.2f %.2f A112 112 0 0 1 %.2f %.2f L%.2f %.2fZ" fill="#%s" stroke="#f1dd9e" stroke-width="2.4" stroke-linejoin="round"/>'%[
			128.+left.x*13.,128.+left.y*13.,128.+d.x,128.+d.y,128.+e.x,128.+e.y,
			128.+right.x*13.,128.+right.y*13.,"eed073" if i%2==0 else "e5c25b"]
		for k in 13:
			var a:=Vector2.from_angle(rng.randf_range(low,high))
			var b:=a*rng.randf_range(26.,91.)
			svg+='<path d="M%.2f %.2f l%.2f %.2f" stroke="#fff4cc" stroke-width="2.1" stroke-opacity=".54"/>'%[
				128.+b.x,128.+b.y,a.x*17.,a.y*17.]
	svg+='<ellipse cx="93" cy="144" rx="8" ry="3" transform="rotate(-35 93 144)" fill="#fde7b3"/>'
	c.svg("cut_lemon_d",svg+"</svg>",.265,0.,true)
	c.card(n,fruit+tilt.y*.00078,Vector2(.059,.059),"cut_lemon_d",tilt*Basis(Vector3.RIGHT,-PI*.5))

static func rime(c:Craft,n:Node3D):
	# A broken edge beneath the freezer on the side opposite the bottle.
	# Short, opalescent tips do not project into the drinking trajectory.
	var rng:=RandomNumberGenerator.new()
	rng.seed=33042
	for i in 26:
		var x:float=.105+.0041*i+rng.randf_range(-.001,.001)
		var l:float=rng.randf_range(.0015,.0044)*(.74+.26*sin(i*.62))
		c.egg(n,Vector3(x,1.3451,.1656),Vector3(.0047,l,.0047),"frost",7,4)
		if i%6==3:
			c.egg(n,Vector3(x,1.3451-l,.1657),Vector3(.0019,.0026,.0019),"glass_bead",7,5)

## Insulated plunger under the lintel. Its white cap follows the inner
## door skin as the rubber seal unloads. The button then stops at 9.5 mm.
static func door_contact(c:Craft,n:Node3D) -> Node3D:
	var p:=Vector3(-.145,1.596,.2577)
	var front:=Basis(Vector3.RIGHT,PI*.5)
	c.box(n,p,Vector3(.043,.020,.0021),"sage_lid",.0009)
	c.box(n,p+Vector3.BACK*.00125,Vector3(.025,.013,.0023),"seal_light",.001)
	c.turned(n,p,[Vector2(.0073,.0012),Vector2(.0073,.0026),Vector2(.0069,.0034),
		Vector2(.0048,.0034),Vector2(.0045,.0029),Vector2(.0045,0)],"screw",22,{3:"ink",4:"ink"},front)
	for side in [-1,1]:
		var bolt:=p+Vector3(.016*side,0,.00146)
		c.cyl(n,bolt,.0024,.0008,"screw",10,front)
		c.box(n,bolt+Vector3.BACK*.00046,Vector3(.0029,.00064,.00034),"ink",0.,Basis(Vector3.BACK,.81*side))
	var pin:=c.part(n,"LampPlunger",Vector3(p.x,p.y,.2655))
	c.turned(pin,Vector3.ZERO,[Vector2(.00415,-.0155),Vector2(.00415,-.0027),
		Vector2(.00405,-.0017),Vector2(.00334,-.00056),Vector2(.00259,0),Vector2(0,0)],
		"milk_glaze",18,{},front)
	return pin

## Polished brown phenolic resin, not grain from the cabinets. The
## circumference is sampled on a circle so neither roughness nor colour
## jumps at the seam. The worn center has a slightly tighter highlight.
static var _resin:StandardMaterial3D

static func molded_pull(c:Craft,n:Node3D,p:Vector3):
	const KEY:="cast_amber"
	if _resin==null:
		var noise:=FastNoiseLite.new()
		noise.seed=1983
		noise.frequency=.037
		noise.fractal_octaves=3
		var rng:=RandomNumberGenerator.new()
		rng.seed=451
		var albedo:=Image.create(128,224,false,Image.FORMAT_RGB8)
		var sheen:=Image.create(128,224,false,Image.FORMAT_L8)
		var resin_dark:=Color("512c23")
		var resin_light:=Color("99573a")
		for x in 128:
			var a:=TAU*x/128.
			var u:=41.*cos(a)
			var v:=41.*sin(a)
			for y in 224:
				var flow:=noise.get_noise_3d(u,v,.47*y)
				var grain:=noise.get_noise_3d(u*3.1,v*3.1,1.32*y)
				var fibre:=sin(2.*a+11.*flow+grain+.014*y)
				var grit:=rng.randf_range(-.035,.035)
				var rub:=1.-smoothstep(.05,.46,absf(y/224.-.52))
				var line:=.085*exp(-pow((fibre+.4)*4.,2.))
				var mix:=.43+.4*flow+.21*grain+grit+line+.088*rub
				var tint:=resin_dark.lerp(resin_light,clampf(mix,0.,1.))
				if rng.randf()<.004:
					tint=tint.lightened(.13)
				albedo.set_pixel(x,y,tint)
				var gloss:=.56-.226*rub+grit+.099*grain
				sheen.set_pixel(x,y,Color(gloss,gloss,gloss))
		albedo.generate_mipmaps()
		sheen.generate_mipmaps()
		_resin=c.texture(KEY,ImageTexture.create_from_image(albedo),1.,.026)
		_resin.resource_name="kitchen/phenolic"
		_resin.metallic_specular=.45
		_resin.roughness_texture=ImageTexture.create_from_image(sheen)
		_resin.clearcoat_enabled=true
		_resin.clearcoat=.14
		_resin.clearcoat_roughness=.29
	else:
		c.materials[KEY]=_resin
	# Rolled end-caps are sleeved over the mounting brackets.
	c.turned(n,p,[Vector2(0,-.1316),Vector2(.011,-.1316),Vector2(.0147,-.1303),
		Vector2(.0162,-.1274),Vector2(.017,-.124),Vector2(.017,-.099),
		Vector2(.0175,-.097),Vector2(.0175,-.095),Vector2(.0169,-.094),
		Vector2(.0169,.094),Vector2(.0175,.095),Vector2(.0175,.097),Vector2(.017,.099),
		Vector2(.017,.124),Vector2(.0162,.1274),Vector2(.0147,.1303),Vector2(.011,.1316),
		Vector2(0,.1316)],"wire",26,{5:"screw",6:"screw",10:"screw",11:"screw"})
	# Keep the calibrated shaft diameter through the complete contact patch.
	c.turned(n,p,[Vector2(.0168,-.0955),Vector2(.0176,-.0951),Vector2(.018,-.0943),
		Vector2(.018,.0943),Vector2(.0176,.0951),Vector2(.0168,.0955)],KEY,20)
	for side in [-1,1]:
		var bolt:=p+Vector3(0,side*.114,.01701)
		c.cyl(n,bolt,.00427,.00085,"screw",14,Basis(Vector3.RIGHT,PI*.5))
		c.box(n,bolt+Vector3.BACK*.00052,Vector3(.0057,.00098,.00045),"ink",0.,Basis(Vector3.BACK,side*.4))

## A small screened insert from the factory. The print has picked up a
## coffee-coloured edge and shallow abrasions; it is fixed to the inside
## liner, with the symbol strip embossed separately above the egg rack.
static func liner(c:Craft,n:Node3D):
	var back:=Basis(Vector3.UP,PI)
	var p:=Vector3(-.052,1.267,.22485)
	var uv:='<svg xmlns="http://www.w3.org/2000/svg" width="640" height="256">'
	uv+='<rect width="640" height="256" fill="#c6bea1"/>'
	uv+='<rect x="4" y="5" width="632" height="246" rx="8" fill="#e1dcc5" stroke="#978e6f" stroke-width="2"/>'
	uv+='<rect x="15" y="16" width="610" height="224" rx="4" fill="none" stroke="#637872" stroke-width="3"/>'
	uv+='<path d="M15 70H625M166 70V240M344 70V240M496 70V240M15 193H625" stroke="#6b827e" stroke-width="2" fill="none"/>'
	uv+=Print.ink("ПОЛЮС",47,31,135,24,"485d67",1.65,-9.)
	uv+=Print.ink("ХОЛОДИЛЬНИК",392,35,194,16,"526d71",1.5)
	uv+='<g stroke="#426768" stroke-width="6" fill="none" stroke-linecap="round" stroke-linejoin="round">'
	# Freezer, milk and butter, eggs, produce: a pictorial key, not
	# instructions or arbitrary shelf-life numbers on a game prop.
	for i in 3:
		uv+='<path transform="rotate(%d 90 132)" d="M90 90V174M72 99 90 114 108 99M72 165 90 150 108 165"/>'%(60*i)
	uv+='<path d="M212 91H240V119L249 134V169H203V134L212 119ZM210 102H242M205 139H247"/>'
	uv+='<path d="M267 138 294 113 316 130V164H267ZM267 138 316 130M299 146H304M283 152H286"/>'
	uv+='<path d="M398 102C376 100 348 169 397 169C443 169 414 105 398 102ZM444 114C437 86 484 108 476 154C473 173 453 175 437 164"/>'
	uv+='<path d="M559 119C519 94 509 157 556 168Q560 169 564 165C601 183 626 95 560 119ZM562 117Q572 92 586 98Q569 113 562 111M548 92Q557 94 562 116"/>'
	uv+='</g>'
	for data:Array in [["КАМЕРА",45,89],["МОЛОКО",198,107],["ЯЙЦА",387,65],["ФРУКТЫ",519,86]]:
		uv+=Print.ink(data[0],data[1],209,data[2],16,"546968",1.38)
	# A tilted quality-control mark, partly rubbed off near the seam.
	uv+='<g transform="translate(246 14) rotate(-8)" opacity=".55">'
	uv+='<ellipse cx="42" cy="27" rx="50" ry="25" fill="none" stroke="#805872" stroke-width="4"/>'
	uv+=Print.ink("ОТК 7",10,18,64,15,"805872",1.45)
	uv+='</g>'
	var seedgen:=RandomNumberGenerator.new()
	seedgen.seed=771052
	for i in 57:
		var y:=seedgen.randf_range(3.,250.)
		var x:=seedgen.randf_range(6.,612.)
		uv+='<path d="M%.1f %.1f l%.1f %.1f" fill="none" stroke="#fcf1d8" opacity=".36" stroke-width="%.1f"/>'%[
			x,y,seedgen.randf_range(3.,33.),seedgen.randf_range(-4.,3.),seedgen.randf_range(.8,2.1)]
	uv+='<path d="M607 251 636 218 639 256 594 255Z" fill="#a49b7b"/><path d="M604 251 637 216 597 229Z" fill="#ede6cd"/>'
	c.svg("locker_map",uv+"</svg>",.67)
	var faded:=back*Basis(Vector3.BACK,-.008)
	c.box(n,p,Vector3(.228,.091,.00085),"seal_light",0.,faded)
	c.card(n,p+back.z*.00061,Vector2(.227,.0904),"locker_map",faded)
	# Rounded ribs are part of the vacuum-formed liner.
	for y in [1.166,1.353]:
		c.box(n,Vector3(0,y,.2239),Vector3(.421,.0058,.0051),"frost",.0023,Basis.IDENTITY,1)
	for side in [-1,1]:
		var pin:=Vector3(.213*side,1.262,.224)
		c.cyl(n,pin,.0051,.0032,"seal_light",12,Basis(Vector3.RIGHT,PI*.5))
		c.box(n,pin+Vector3.FORWARD*.00177,Vector3(.0051,.00067,.0006),"screw",0.,Basis(Vector3.BACK,side*.472))

## Fluted milk-glass shade retained by two bent spring clips. The lamp
## remains inside the existing housing envelope, away from the back bottle.
static func shade(c:Craft,n:Node3D,p:Vector3):
	c.box(n,p,Vector3(.038,.104,.129),"seal_light",.009)
	c.box(n,p+Vector3.RIGHT*.018,Vector3(.006,.086,.102),"cold_seal",.002)
	var rear:=p+Vector3.RIGHT*.02055
	var profile:=PackedVector3Array()
	for i in 29:
		var a:=PI*(float(i)/28.-.5)
		var groove:float=.00112 if i%2 else .0
		profile.append(rear+Vector3((.01612-groove)*cos(a),.038*sin(a),0))
	var length:=Vector3.BACK*.045
	for i in 28:
		var a:=profile[i]
		var b:=profile[i+1]
		c.quad(n,a-length,b-length,b+length,a+length,"bulb")
		c.triangle(n,rear+length,a+length,b+length,"seal_light")
		c.triangle(n,rear-length,b-length,a-length,"seal_light")
	for side in [-1,1]:
		var clamp_at:Vector3=rear+Vector3.BACK*(.04285*side)
		var path:=[]
		for i in 13:
			var a:=PI*(float(i)/12.-.5)
			path.append(clamp_at+Vector3(.01717*cos(a),.0388*sin(a),0))
		c.tube(n,path,.00109,"screw",6)
		var screw:Vector3=rear+Vector3.BACK*side*.055
		c.cyl(n,screw,.0048,.0043,"wire",10,Basis(Vector3.BACK,PI*.5))
		c.box(n,screw+Vector3.RIGHT*.00226,Vector3(.00028,.0067,.0011),"ink",0.,Basis(Vector3.RIGHT,side*.522))
