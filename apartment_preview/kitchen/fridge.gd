## Old single-door cabinet, with the evaporator *inside*. Coordinates in
## this file are relative to the fridge, +Z out, +X towards the hinge.
extends RefCounted
const ColdCase=preload("res://apartment_preview/kitchen/cold_case.gd")
const Paper=preload("res://apartment_preview/kitchen/paper.gd")

const Weather=preload("res://apartment_preview/kitchen/patina.gd")
const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const Drinks=preload("res://apartment_preview/kitchen/drinks.gd")
const HANDLE:=Vector3(-.175,1.184,.394)
const BAR:=Vector3(.296,0,.269)
const ARC:=1.46

var c:Craft
var base:Node3D
var door:Node3D
var panel:Node3D
var gasket:Node3D
var _set_once:=false
var chamber:Node3D
var trays:Node3D
var light:OmniLight3D
var bounce:OmniLight3D
var lamp:StandardMaterial3D
var plunger:Node3D
var stock:Dictionary={}
var rear:Dictionary={}
var opening:=0.

func build(parent:Node3D,craft:Craft):
	c=craft
	base=c.part(parent,"Polar",Vector3(6.48,0,1.96),-PI*.5)
	c.collider(base,Vector3(0,.824,.03325),Vector3(.607,1.648,.6415),"SolidFridge")
	door=c.part(base,"Hinge",BAR)
	panel=c.part(door,"Door",-BAR)
	gasket=c.part(panel,"MagneticSeal",Vector3(0.,0.,.266))
	chamber=c.part(base,"ColdStore")
	trays=c.part(panel,"Trays")
	_materials()
	_case()
	_door()
	_store()
	_lamp()
	_finish_carcase()
	set_open(0.)

func _materials():
	c.swatch("milk_glaze","e9e2c8",.29,.06)
	c.swatch("butter","dcd0ac",.38,.04)
	c.swatch("frost","d6dfd8",.37)
	c.swatch("cold_seal","9ea89f",.59)
	c.swatch("seal_light","bcbba5",.65)
	c.swatch("thermostat","a3b9c9",.31,.08)
	c.swatch("pickle","52633b",.48)
	c.swatch("preserves","8f3022",.47)
	c.swatch("brine","af9048",.51)
	c.swatch("sour_cherry","56251e",.36)
	c.swatch("gherkin","7a803e",.55)
	c.swatch("mustard_seed","755a2f",.57)
	c.swatch("sage_lid","71918a",.43,.11)
	c.swatch("apple","afb448",.43)
	c.swatch("apple_red","b25331",.48)
	c.swatch("vegetable","7a945b",.66)
	c.swatch("vegetable2","9fb570",.58)
	c.swatch("milk_blue","4a849b",.59)
	c.swatch("ink","3b454d",.75)
	c.swatch("rust","9a6141",.76)
	c.swatch("screw","83847f",.28,.50)
	c.swatch("note","eee0b1",.81)
	c.swatch("egg","debb88",.65)
	c.swatch("broth","bda64a",.51)
	c.swatch("jar_glass","a6bf9e54",.21,.10)
	c.swatch("crisper","a4c1b07a",.37,.0,0.,true)
	c.swatch("crisper_rim","aabebb",.4)
	c.swatch("dark_blue","385571",.44)
	lamp=c.swatch("bulb","f7e6bd",.24,.0,1.8)
	var postcard:="""<svg width="384" height="270" xmlns="http://www.w3.org/2000/svg">
	<rect width="384" height="270" fill="#efe4bf"/>
	<path d="M12 12H372V205H12Z" fill="#478791"/>
	<path d="M12 118 130 44 185 92 214 66 302 143H12Z" fill="#7fa7a7"/>
	<path d="M12 137 154 94 204 126 316 73 372 101V147H12Z" fill="#344c62"/>
	<circle cx="276" cy="61" r="32" fill="#f3be5b"/>
	<path d="M12 149H372V205H12Z" fill="#5a9fad"/>
	<path d="M261 155H294 M251 165H300 M257 175H310" stroke="#efcf83" stroke-width="5"/>
	<path d="M94 37V170L156 165ZM85 78V166L53 166ZM48 176H165L151 192H61Z" fill="#f5e8c1"/>
	<path d="M238 195H350L377 219H225Z" fill="#bc583b"/>
	<path d="M190 197 184 58 206 138 201 36 221 146 226 62 226 202Z" fill="#2c514a"/>
	<path d="M22 225H85 M22 236H157 M31 247H129 M241 237H355" stroke="#92623e" stroke-width="5"/>
	</svg>"""
	c.svg("seaside",postcard,.53)
	Drinks.inks(c)

func _case():
	for x in [-.238,.238]:
		for z in [-.215,.201]:
			c.cyl(base,Vector3(x,.024,z),.029,.048,"rubber",12)
	# Kick grille, vent fins, removable lower service panel.
	c.box(base,Vector3(0,.097,-.018),Vector3(.586,.127,.505),"seal_light",.018)
	c.box(base,Vector3(0,.09,.239),Vector3(.544,.064,.019),"cold_seal",.009)
	for i in 22:
		c.box(base,Vector3(-.246+i*.0234,.094,.249),Vector3(.014,.032,.003),"ink")
	for x in [-1,1]:
		c.box(base,Vector3(x*.28,.875,-.015),Vector3(.046,1.497,.541),"worn_enamel",.013)
		c.box(base,Vector3(x*.26,.867,-.009),Vector3(.018,1.381,.514),"frost",.005)
		c.box(base,Vector3(x*.275,.866,.255),Vector3(.021,1.422,.009),"cold_seal",.003)
	c.box(base,Vector3(0,.167,-.015),Vector3(.551,.091,.54),"milk_glaze",.015)
	c.box(base,Vector3(0,.868,-.253),Vector3(.548,1.404,.06),"frost")
	c.box(base,Vector3(0,1.587,-.016),Vector3(.606,.096,.546),"worn_enamel",.025,Basis.IDENTITY,2)
	c.box(base,Vector3(0,1.628,-.025),Vector3(.584,.017,.504),"butter",.007)
	c.box(base,Vector3(0,.220,-.037),Vector3(.506,.026,.478),"frost",.008)
	# Compressor bump and shelf runners, shadowed rear panel ribbing.
	c.box(chamber,Vector3(0,.322,-.155),Vector3(.507,.205,.135),"cold_seal",.014)
	for i in 11:
		c.box(chamber,Vector3(-.218+.0435*i,.92,-.223),Vector3(.017,.79,.007),"crisper_rim",.003)
	for s in [-1,1]:
		for y in [.49,.615,.754,.888,1.018,1.137]:
			c.box(chamber,Vector3(.245*s,y,-.021),Vector3(.02,.015,.349),"cold_seal",.006)
	# Inner freezer door sits slightly back from the cabinet lip.
	c.box(chamber,Vector3(0,1.444,-.02),Vector3(.501,.197,.414),"cold_seal",.011)
	c.box(chamber,Vector3(0,1.447,.188),Vector3(.483,.169,.031),"frost",.012)
	c.box(chamber,Vector3(0,1.401,.205),Vector3(.408,.013,.012),"thermostat",.005)
	c.box(chamber,Vector3(.135,1.398,.214),Vector3(.102,.024,.021),"seal_light",.009)
	for j in 3:
		var rot:=Basis(Vector3.BACK,PI*j/3.)
		var p:=Vector3(-.18,1.46,.205)
		c.box(chamber,p,Vector3(.059,.004,.002),"milk_blue",0.,rot)
		for s in [-1,1]:
			for t in [-1,1]:
				c.box(chamber,p+rot*Vector3(s*.017,t*.004,.0002),Vector3(.013,.003,.002),"milk_blue",0.,rot*Basis(Vector3.BACK,s*t*.75))
	c.lettering(chamber,Vector3(-.084,1.46,.206),"−12°",.034,"57718b")
	# Chromed wire shelves. Beverages sit directly on top.
	for h in [.514,.779,1.044]:
		for x in [-.237,.237]:
			c.box(chamber,Vector3(x,h-.011,-.023),Vector3(.021,.017,.372),"frost",.005)
		for i in 16:
			c.rod(chamber,Vector3(-.228+i*.0304,h-.003,.156),Vector3(-.228+i*.0304,h-.003,-.204),.00285,"wire",7)
		for z in [-.194,-.023,.155]:
			c.rod(chamber,Vector3(-.237,h-.009,z),Vector3(.237,h-.009,z),.0042,"wire",8)
		c.box(chamber,Vector3(0,h-.006,.161),Vector3(.481,.016,.013),"crisper_rim",.003)
	# Produce drawer. Translucent front with a scooped enamel edge.
	c.box(chamber,Vector3(0,.239,.045),Vector3(.47,.018,.235),"crisper_rim",.005)
	c.box(chamber,Vector3(0,.356,.166),Vector3(.47,.214,.008),"crisper",.003)
	c.box(chamber,Vector3(0,.464,.173),Vector3(.474,.019,.027),"crisper_rim",.007)
	c.box(chamber,Vector3(0,.448,.191),Vector3(.188,.024,.012),"frost",.005)
	# Wear where the lower plinth meets the damp floor.
	for i in 18:
		var a:=.003+.0032*sin(1.7*i)
		c.box(base,Vector3(-.197+i*.017,.131+a*.3,.257),Vector3(.01,a+.002,.001),"rust",0.,Basis(Vector3.BACK,.2*sin(float(i))))
	for y in [.116,1.638]:
		c.box(base,Vector3(.267,y,.242),Vector3(.085,.012,.098),"screw",.004)
		c.cyl(base,Vector3(BAR.x,y,BAR.z),.012,.03,"wire",14)
		c.cyl(base,Vector3(BAR.x,y+.016,BAR.z),.014,.004,"screw",14)

func _door():
	# Origin is exactly the hinge pin; panel and handle are its children.
	c.box(panel,Vector3(0,.873,.301),Vector3(.603,1.50,.071),"worn_enamel",.032,Basis.IDENTITY,3)
	c.box(panel,Vector3(0,.872,.268),Vector3(.563,1.43,.019),"seal_light",.009)
	c.box(panel,Vector3(0,.858,.246),Vector3(.495,1.332,.042),"frost",.017)
	for s in [-1,1]:
		c.box(gasket,Vector3(.276*s,.869,-.011),Vector3(.017,1.416,.016),"cold_seal",.005)
		c.box(gasket,Vector3(.273*s,.869,-.017),Vector3(.007,1.40,.006),"seal_light",.002)
		c.box(gasket,Vector3(0,.869+.705*s,-.011),Vector3(.562,.016,.016),"cold_seal",.004)
		c.box(panel,Vector3(s*.241,.80,.211),Vector3(.015,1.144,.046),"frost",.006)
		# Two feet and a steel handle with an amber bakelite insert.
		var a:=HANDLE+Vector3(0,.115*s,0)
		c.box(panel,a-Vector3(0,0,.048),Vector3(.055,.067,.027),"screw",.01)
		c.rod(panel,a-Vector3(0,0,.047),a,.015,"wire",16)
		c.cyl(panel,a-Vector3(0,0,.012),.019,.025,"screw",14,Basis(Vector3.RIGHT,PI*.5))
	ColdCase.molded_pull(c,panel,HANDLE)
	c.box(panel,Vector3(0,1.493,.337),Vector3(.413,.004,.003),"wire")
	c.box(panel,Vector3(.117,1.49,.34),Vector3(.146,.049,.008),"screw",.004)
	Paper.flat(c,panel,Vector3(.117,1.49,.3444),Vector2(.137,.042),"badge")
	# Fridge magnets, a family grocery note and a scratched base corner.
	var rot:=Basis(Vector3.BACK,-.071)
	c.box(panel,Vector3(.086,1.171,.338),Vector3(.128,.152,.002),"note",0.,rot)
	Paper.flat(c,panel,Vector3(.086,1.171,.3394),Vector2(.128,.152),"note",rot)
	c.card(panel,Vector3(.11,1.308,.339),Vector2(.171,.119),"seaside",Basis(Vector3.BACK,.096))
	c.cyl(panel,Vector3(.15,1.339,.345),.016,.009,"apple_red",16,Basis(Vector3.RIGHT,PI*.5))
	c.cyl(panel,Vector3(.064,1.232,.345),.014,.01,"milk_blue",16,Basis(Vector3.RIGHT,PI*.5))
	c.box(panel,Vector3(-.065,1.36,.342),Vector3(.064,.037,.011),"sage_lid",.004,Basis(Vector3.BACK,.14))
	for i in 6:
		c.box(panel,Vector3(.19+i*.01,.19+.013*sin(1.4*i),.337),Vector3(.007,.0016,.0006),"rust",0.,Basis(Vector3.BACK,.45))
	# Three trays moulded into the inside of the door. Their depth stays
	# behind the shelf edge with the gasket closed.
	for h in [.289,.700,1.065]:
		c.box(trays,Vector3(0,h,.195),Vector3(.47,.016,.074),"crisper_rim",.005)
		c.box(trays,Vector3(0,h+.029,.162),Vector3(.47,.052,.009),"crisper",.004)
		c.rod(trays,Vector3(-.235,h+.065,.16),Vector3(.235,h+.065,.16),.006,"wire",9)
		for s in [-1,1]:
			c.box(trays,Vector3(.226*s,h+.033,.191),Vector3(.017,.072,.077),"frost",.008)
	ColdCase.liner(c,trays)
	_egg_rack()
	for i in 3:
		_jar(trays,Vector3(-.116+i*.093,.708,.194),.028,.09+i*.017,["pickle","preserves","brine"][i])
	for i in 4:
		var p:=Vector3(-.124+i*.077,.297,.194)
		var h:=.151+i*.021
		var m:String=["pickle","broth","dark_blue","preserves"][i]
		c.lathe(trays,p,[Vector2(.024,0),Vector2(.028,.014),Vector2(.028,h-.055),Vector2(.014,h-.033),Vector2(.013,h)],m,12)
		Paper.wrap(c,trays,p+Vector3(0,h*.36,0),["garlic","oil","lemon","pepper"][i],.0286,.038,2.77,PI-.24*i,12)
		c.cyl(trays,p+Vector3(0,h,0),.015,.019,"sage_lid" if i%2 else "dark_blue",12)

func _jar(n:Node3D,p:Vector3,r:float,h:float,contents:String):
	# Two walls read separately: uneven contents set into thick green
	# pressed glass, then the short clear neck below the rolled lid.
	var turn:float=PI-.11 if n==trays else -.07
	var full:float=.775 if contents=="pickle" else .737
	var facing:=Basis(Vector3.UP,turn)
	c.turned(n,p,[Vector2(.0,.004),Vector2(r*.802,.004),Vector2(r*.91,.008),
		Vector2(r*.91,h*full),Vector2(r*.874,h*(full+.012)),Vector2(.0,h*full)],contents,18)
	if contents=="pickle":
		for i in 5:
			var rot:=facing*Basis(Vector3.UP,-1.47+.668*i)
			var cucumber:=rot*Basis(Vector3.BACK,-.287+.17*sin(float(i)*2.12+r*123.))
			var at:=p+rot*Vector3(0,h*(.409+.045*cos(3.2*i)),r*.798)
			c.egg(n,at,Vector3(r*.205,h*.324,r*.149),"gherkin",8,5,cucumber)
	elif contents=="preserves":
		for i in 9:
			var rot:=facing*Basis(Vector3.UP,-1.51+.357*i)
			var at:=p+rot*Vector3(0,h*(.207+.49*(i%2)+.052*cos(h*163.+i)),r*.782)
			c.egg(n,at,Vector3(r*.178,r*.212,r*.158),"sour_cherry",7,5,rot)
	else:
		for i in 20:
			var rot:=facing*Basis(Vector3.UP,-1.41+fposmod(2.23844*i,2.77))
			var at:=p+rot*Vector3(0,h*(.133+fposmod(.376*i,.59)),r*.895)
			c.egg(n,at,Vector3(.00127,.00104,.0012),"mustard_seed",5,3,rot)
	c.turned(n,p,[Vector2(.0,.0013),Vector2(r*.76,.0013),Vector2(r*.815,0),
		Vector2(r*.916,0),Vector2(r*.988,.003),Vector2(r,.007),Vector2(r,h*.771),
		Vector2(r*.971,h*.817),Vector2(r*.882,h*.85),Vector2(r*.829,h*.867),
		Vector2(r*.829,h*.934)],"jar_glass",24)
	c.turned(n,p,[Vector2(.83*r,h*.861),Vector2(.872*r,h*.873),Vector2(.876*r,h*.884),
		Vector2(.858*r,h*.889)],"jar_glass",20)
	var tint:="sage_lid" if contents=="preserves" else "butter"
	c.turned(n,p,[Vector2(.806*r,h*.89),Vector2(.89*r,h*.887),Vector2(.922*r,h*.896),
		Vector2(.92*r,h*.91),Vector2(.902*r,h*.921),Vector2(.898*r,h*.971),
		Vector2(.868*r,h*.994),Vector2(.79*r,h),Vector2(.71*r,h*.987),Vector2(.0,h*.984)],
		tint,22,{1:"screw",2:"screw"})
	Paper.wrap(c,n,p+Vector3(0,h*.51,0),contents,r*1.019,h*.273,2.28,turn,16)
	c.lathe(n,p,[Vector2(r*1.015,h*.325),Vector2(r*1.015,h*.35)],"sage_lid",24)

func _store():
	# The hero items sit near the front, between real articulated rails.
	# Backup drinks have their own transforms: they do not teleport to the
	# front while the player is still looking at the open cabinet.
	var lanes:={"garage":-.146,"flash":-.009,"ultra":.124}
	for tag:String in lanes:
		var x:float=lanes[tag]
		var item:=c.part(chamber,tag.capitalize(),Vector3(x,1.044,.111),-.064 if tag=="garage" else -.15)
		var data:=Drinks.garage(c,item) if tag=="garage" else Drinks.flash(c,item,true,tag=="ultra")
		data["root"]=item
		data["home"]=item.transform
		data["cap_home"]=data.cap.transform
		stock[tag]=data
		var spare:=c.part(chamber,tag.capitalize()+"Back",Vector3(x,1.044,-.040),-.049 if tag=="garage" else -.12)
		if tag=="garage":
			Drinks.garage(c,spare,false)
		else:
			Drinks.flash(c,spare,false,tag=="ultra")
		rear[tag]=spare
	var pantry:=c.part(chamber,"Pantry")
	_jar(pantry,Vector3(.177,.514,-.135),.044,.143,"pickle")
	_jar(pantry,Vector3(-.187,.514,-.133),.041,.121,"preserves")
	# Stack of plates, leftover soup in a small enamel pot, milk, jam.
	ColdCase.plates(c,pantry)
	ColdCase.half_lemon(c,pantry)
	_apple(pantry,Vector3(.121,.84452,-.047),.048,.038,"apple_red",-.168)
	_apple(pantry,Vector3(.093,.85333,.03725),.042,.035,"apple",.13)
	var milk:=Vector3(-.113,.779,.022)
	c.box(pantry,milk+Vector3(0,.076,0),Vector3(.077,.151,.078),"milk_glaze",.002)
	c.box(pantry,milk+Vector3(0,.076,0),Vector3(.0778,.067,.0788),"milk_blue")
	c.box(pantry,milk+Vector3(0,.017,0),Vector3(.0777,.015,.0787),"milk_blue")
	for s in [-1,1]:
		c.box(pantry,milk+Vector3(s*.019,.17,0),Vector3(.054,.003,.077),"milk_glaze",0.,Basis(Vector3.BACK,-s*.75))
	c.box(pantry,milk+Vector3(0,.193,0),Vector3(.003,.017,.077),"milk_blue")
	# Folded end flaps on a waxed-paper carton, different front and sides.
	for side in [-1,1]:
		var edge:=Basis(Vector3.UP,PI if side==-1 else 0.)
		var rise:=milk+edge.z*.0385
		c.quad(pantry,rise-edge.x*.038+Vector3.UP*.15,rise+edge.x*.038+Vector3.UP*.15,
			rise+edge.x*.001+Vector3.UP*.187,rise-edge.x*.001+Vector3.UP*.187,"milk_glaze")
		Paper.flat(c,pantry,milk+Vector3(side*.0394,.076,0),Vector2(.076,.15),"side",Basis(Vector3.UP,side*PI*.5))
	Paper.flat(c,pantry,milk+Vector3(0,.076,.0399),Vector2(.077,.150),"dairy")
	_jar(pantry,Vector3(-.19,.779,-.106),.04,.148,"preserves")
	_jar(pantry,Vector3(-.077,.779,-.123),.046,.102,"pickle")
	var pan:=Vector3(-.035,.514,-.01)
	c.lathe(pantry,pan,[Vector2(0,0),Vector2(.094,0),Vector2(.112,.009),Vector2(.113,.106),Vector2(.119,.112),Vector2(.119,.118),Vector2(0,.118)],"enamel_mint",28)
	c.cyl(pantry,pan+Vector3(0,.113,0),.121,.008,"dark_blue",24)
	c.lathe(pantry,pan,[Vector2(.118,.118),Vector2(.11,.127),Vector2(.062,.14),Vector2(.016,.143),Vector2(0,.143)],"milk_glaze",28)
	c.cyl(pantry,pan+Vector3(0,.153,0),.023,.021,"rubber",14)
	for s in [-1,1]:
		c.pipe(pantry,[pan+Vector3(.109*s,.076,-.034),pan+Vector3(.153*s,.081,-.034),pan+Vector3(.153*s,.081,.034),pan+Vector3(.109*s,.076,.034)],.008,"dark_blue",8)
	_jar(pantry,Vector3(.17,.514,.037),.048,.136,"brine")
	c.egg(chamber,Vector3(-.108,.343,.039),Vector3(.102,.092,.098),"vegetable",18,12)
	for i in 5:
		var a:=TAU*i/5.
		c.egg(chamber,Vector3(-.108+.067*cos(a),.326,.039+.06*sin(a)),Vector3(.046,.082,.045),"vegetable2",10,7,Basis(Vector3.RIGHT,.36))
	for i in 6:
		var p:=Vector3(.035+i%3*.065,.282+floori(i/3.)*.063,.076-.015*cos(2.*i))
		c.egg(chamber,p,Vector3(.035,.035,.038),"apple" if i%2==0 else "apple_red",11,7)

func _lamp():
	var p:=Vector3(-.229,1.269,.055)
	ColdCase.shade(c,chamber,p)
	light=OmniLight3D.new()
	light.name="DoorContact"
	light.position=Vector3(-.127,1.26,.185)
	light.light_color=Color("ffe1ad")
	light.omni_range=.94
	light.omni_attenuation=1.7
	light.light_size=.031
	light.shadow_enabled=RenderingServer.get_current_rendering_method()=="forward_plus"
	light.shadow_bias=.014
	light.shadow_normal_bias=.50
	light.light_specular=.8
	chamber.add_child(light)
	# Diffuse light returned from the freezer base and white inner walls.
	# Its short range never paints a highlight on the appliance or hand.
	bounce=OmniLight3D.new()
	bounce.name="LinerBounce"
	bounce.position=Vector3(.048,1.076,-.049)
	bounce.light_color=Color("fcebd3")
	bounce.omni_range=.53
	bounce.omni_attenuation=.45
	bounce.light_specular=0.
	bounce.shadow_enabled=false
	chamber.add_child(bounce)

func set_open(progress:float):
	var next:=clampf(progress,0.,1.)
	if _set_once and opening==next:
		return
	_set_once=true
	opening=next
	door.rotation.y=ARC*opening
	# The soft lip opens with the magnet, then compresses against the
	# jamb as the hinged metal body reaches the stop. Chamber stays fixed.
	gasket.scale.z=lerpf(.754,1.,smoothstep(0.,.016,opening))
	# The solid one-piece door occludes everything behind it when shut.
	chamber.visible=opening>.00001
	trays.visible=chamber.visible
	# The inner metal plane is at .2655 on the closed door. Solve its
	# intersection along the button axis until the spring is fully out.
	var angle:=minf(.035,ARC*opening)
	var depth:=BAR.z+(.2655-BAR.z+(BAR.x-plunger.position.x)*sin(angle))/cos(angle)
	var raised:=clampf(depth-.2655,0.,.0095)
	plunger.position.z=.2655+raised
	var lit:=smoothstep(.012,.085,opening) if raised>.0075 else 0.
	light.visible=lit>.001
	light.light_energy=.706*lit
	bounce.visible=light.visible
	bounce.light_energy=.067*lit
	lamp.emission_energy_multiplier=.98*lit

func handle_global() -> Vector3:
	return panel.to_global(HANDLE)

func _finish_carcase():
	const REVERSE:=Basis(Vector3(-1.,0.,0.),Vector3(0.,1.,0.),Vector3(0.,0.,-1.))
	# Bakelite rubs through around the upper bracket first. The contact marks
	# follow the door, not a projected decal on the closed appliance.
	Weather.soft(c,panel,Vector3(HANDLE.x+.014,HANDLE.y-.012,.3371),.161,.386)
	Weather.soft(c,panel,Vector3(.123,1.486,.3371),.206,.073)
	Weather.soft(c,panel,Vector3(.092,1.166,.3372),.192,.21)
	Weather.soft(c,panel,Vector3(.11,1.302,.3373),.207,.167)
	for sign_y in [-1,1]:
		var y:float=HANDLE.y+.115*sign_y
		var stain:=Vector3(HANDLE.x,y,.3374)
		Weather.soft(c,panel,stain,.109,.116)
		c.box(panel,Vector3(HANDLE.x,y,.372),Vector3(.034,.007,.002),"wire",.001)
		for sign_x in [-1,1]:
			var p:=Vector3(HANDLE.x+.016*sign_x,y+.021*sign_y,.3594)
			c.rod(panel,p-Vector3(0,0,.002),p,.0042,"patina",9)
			c.box(panel,p+Vector3(0,0,.0007),Vector3(.006,.001,.001),"ink",0.,Basis(Vector3.BACK,.18*sign_x))
		c.lathe(panel,HANDLE,[Vector2(.0182,.082*sign_y-.0015),Vector2(.0182,.082*sign_y+.0015)],"brass",18)
	Weather.wear(c,panel,Vector3(-.22,1.246,.3378),.142,.022,Basis(Vector3.BACK,PI*.49))
	Weather.wear(c,panel,Vector3(.14,.196,.3372),.201,.056,Basis(Vector3.BACK,PI-.022))
	Weather.wear(c,panel,Vector3(-.166,.187,.3372),.095,.049,Basis(Vector3.BACK,PI))
	# Moulded channels on the inside. Keep decals off moving drink rails.
	Weather.edge(c,trays,Vector3(0,1.462,.224),.454,.097,REVERSE)
	Weather.edge(c,trays,Vector3(0,.27,.224),.435,.086,REVERSE*Basis(Vector3.BACK,PI))
	for y in [.289,.700,1.065]:
		Weather.edge(c,trays,Vector3(0,y-.018,.224),.445,.065,REVERSE)
		Weather.edge(c,trays,Vector3(0,y+.031,.224),.447,.086,REVERSE*Basis(Vector3.BACK,PI))
	for s in [-1,1]:
		Weather.edge(c,trays,Vector3(s*.220,.903,.2239),1.122,.053,REVERSE*Basis(Vector3.BACK,s*PI*.5))
	for y in [.514,.779,1.044]:
		Weather.edge(c,chamber,Vector3(0,y-.024,-.219),.455,.066)
		Weather.edge(c,chamber,Vector3(0,y+.023,-.219),.455,.077,Basis(Vector3.BACK,PI))
	Weather.edge(c,chamber,Vector3(0,1.287,-.216),.46,.149)
	Weather.soft(c,chamber,Vector3(.135,1.392,.204),.21,.059)
	Weather.edge(c,chamber,Vector3(0,1.378,.2041),.441,.045,Basis(Vector3.BACK,PI))
	# Mica defrost lever and small sealed inspection screws.
	for x in [-.229,.229]:
		c.rod(chamber,Vector3(x,1.517,.202),Vector3(x,1.517,.2042),.0042,"wire",10)
		c.box(chamber,Vector3(x,1.517,.2047),Vector3(.0057,.0013,.0009),"ink")
	plunger=ColdCase.door_contact(c,chamber)
	ColdCase.dial(c,chamber)
	ColdCase.rime(c,chamber)
	_finish_liner()

func _finish_liner():
	# A cold plate catches frost at the seal, never uniformly across the
	# door or the indicator. Film and springs remain part of the freezer.
	var noise:=FastNoiseLite.new()
	noise.seed=21372
	noise.frequency=.061
	noise.fractal_octaves=4
	var snow:=Image.create(384,48,false,Image.FORMAT_RGBA8)
	for x in 384:
		var u:=x/383.
		var border:=smoothstep(.0,.018,minf(u,1.-u))
		var ledge:=.181+.61*pow(absf(u-.43),1.8)+.176*noise.get_noise_2d(x,3.)
		for y in 48:
			var v:=y/47.
			var grain:=noise.get_noise_2d(3.*x,1.8*y)
			var coverage:=1.-smoothstep(ledge-.095,ledge+.14,v+.21*grain)
			var crystals:=.61+.28*noise.get_noise_2d(14*x,12*y)
			snow.set_pixel(x,y,Color(.866,.913,.954,border*coverage*crystals))
	snow.generate_mipmaps()
	var icing:=c.texture("hoarfrost",ImageTexture.create_from_image(snow),.842)
	icing.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	icing.texture_repeat=false
	c.card(chamber,Vector3(.003,1.499,.20381),Vector2(.438,.045),"hoarfrost")
	c.card(chamber,Vector3(-.129,1.379,.20379),Vector2(.139,.021),"hoarfrost",Basis(Vector3.BACK,PI))
	c.box(chamber,Vector3(0,1.522,.20391),Vector3(.44,.0017,.001),"crisper_rim",.0004)
	for side in [-1,1]:
		var pin:=Vector3(.218*side,1.353,.197)
		c.box(chamber,pin,Vector3(.021,.017,.024),"thermostat",.002)
		c.rod(chamber,pin+Vector3(-.017,0,.009),pin+Vector3(.017,0,.009),.0042,"wire",10)
	for i in 7:
		c.box(chamber,Vector3(.108+i*.009,1.399,.2247),Vector3(.0019,.014,.0016),"butter",.00052)
	Weather.wear(c,chamber,Vector3(.130,1.393,.22481),.067,.006)
	# Strain reliefs and the joint between shelf liner and welded rails.
	for h:float in [.514,.779,1.044]:
		for side in [-1,1]:
			var cap:=Vector3(.232*side,h-.009,.162)
			c.box(chamber,cap,Vector3(.021,.021,.015),"butter",.002)
			c.rod(chamber,cap+Vector3(0,0,.006),cap+Vector3(0,0,.008),.0032,"screw",9)
			c.box(chamber,cap+Vector3(0,0,.0083),Vector3(.0041,.00085,.0006),"ink",0.,Basis(Vector3.BACK,.36*side))
			c.box(chamber,Vector3(.238*side,h-.018,.091),Vector3(.014,.007,.043),"thermostat",.001)
			c.box(chamber,Vector3(.238*side,h-.018,-.133),Vector3(.014,.007,.041),"thermostat",.001)
		c.box(chamber,Vector3(0,h-.006,.16772),Vector3(.447,.00125,.00077),"wire",.00035)
		for j in 3:
			var spot:=Vector3(.194*sin(h*97.+j*52.),h-.007,.16817)
			Weather.wear(c,chamber,spot,.042+.008*j,.007)
	# Softly aged rubber channel. The steel guards angle outward to
	# shield the fragile liner where a jar could strike a clipped corner.
	for side in [-1,1]:
		c.box(trays,Vector3(side*.265,.87,.246),Vector3(.002,1.38,.002),"cold_seal",.00075)
		for y in [.289,.700,1.065]:
			var seat:=Vector3(side*.226,y+.058,.177)
			c.rod(trays,seat-Vector3(0,0,.024),seat+Vector3(0,0,.031),.005,"wire",9)
			c.box(trays,seat,Vector3(.018,.017,.032),"crisper_rim",.0035)
			c.box(trays,seat+Vector3(0,.009,.002),Vector3(.009,.001,.017),"butter")
	# Moulded grips. No lettering or flat texture is painted onto the glass.
	for x in 11:
		c.box(chamber,Vector3(-.064+x*.0128,.448,.197),Vector3(.003,.017,.0018),"crisper_rim",.0007)

func _egg_rack():
	# Real shallow bowls keep the eggs from balancing on their tips.
	for i in 5:
		var p:=Vector3(-.167+i*.063,1.073,.193)
		c.turned(trays,p,[Vector2(.023,0),Vector2(.026,.002),Vector2(.025,.009),Vector2(.023,.011),
			Vector2(.019,.011),Vector2(.017,.007),Vector2(.013,.003)],"crisper_rim",16)
		var rot:=Basis(Vector3.BACK,.072*sin(3.82*i+.21))*Basis(Vector3.RIGHT,.046*cos(3.1*i))
		var shell:="egg" if i%2 else "milk_glaze"
		var shape:=[Vector2(0,-.031),Vector2(.011,-.027),Vector2(.018,-.019),Vector2(.021,-.011),
			Vector2(.022,-.003),Vector2(.020,.008),Vector2(.015,.020),Vector2(.010,.027),
			Vector2(.004,.030),Vector2(0,.031)]
		c.turned(trays,p+Vector3.UP*.032,shape,shell,15,{},rot)

func _apple(pantry:Node3D,p:Vector3,w:float,h:float,skin:String,tilt:float):
	# A shallow dimple, a dry bent stem, one folded leaf and a softer
	# flattened shoulder distinguish the two apples from billiard balls.
	var shape:=[]
	var b:=Basis(Vector3.BACK,tilt)
	for point:Vector2 in [Vector2(0,-.81),Vector2(.24,-.905),Vector2(.39,-.955),Vector2(.55,-.894),
			Vector2(.74,-.727),Vector2(.914,-.413),Vector2(.996,.001),Vector2(.989,.277),
			Vector2(.907,.589),Vector2(.742,.845),Vector2(.529,.978),Vector2(.352,.947),
			Vector2(.192,.836),Vector2(.108,.734),Vector2(0,.719)]:
		shape.append(Vector2(point.x*w,point.y*h))
	c.turned(pantry,p,shape,skin,20,{},b)
	var stem:=p+b.y*(h*.711)
	c.tube(pantry,[stem-b.y*.001,stem+b*Vector3(.001,.009,.0004),stem+b*Vector3(.003,.014,.001),
		stem+b*Vector3(.0042,.019,-.0002)],.0018,"join",7,[.00184,.0016,.00122,.00085])
	var leaf:=stem+b*Vector3(.002,.013,.0007)
	var tip:=leaf+b*Vector3(.021,.001,.006)
	var rib:=leaf+b*Vector3(.009,.004,.002)
	for side in [-1,1]:
		var point:=rib+b*Vector3(-.002*side,.0007,.005*side)
		if side==1:
			c.triangle(pantry,leaf,point,rib,"branch")
			c.triangle(pantry,rib,point,tip,"branch")
		else:
			c.triangle(pantry,leaf,rib,point,"branch")
			c.triangle(pantry,rib,tip,point,"branch")
	c.rod(pantry,leaf,rib,.00045,"sage_lid",5,.00025)
	c.rod(pantry,rib,tip,.00025,"sage_lid",5,.00007)
