## Old fitted unit facing the door. x increases toward the refrigerator,
## z from wall to room. All fixtures are local to the same static batch.
extends RefCounted
const Photo := preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")
const Paper=preload("res://apartment_preview/kitchen/paper.gd")
const Weather=preload("res://apartment_preview/kitchen/patina.gd")
const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const W=preload("res://apartment_preview/kitchen/wares.gd")
var c:Craft
var n:Node3D
const FRONT:=.57
const TOP:=.861
const ENAMEL:=.835
const ROT_X:=Basis(Vector3(1.,0.,0.),Vector3(0.,0.,1.),Vector3(0.,-1.,0.))

func build(parent:Node3D,craft:Craft):
	c=craft
	n=c.part(parent,"Scullery",Vector3(6.79,0,0),-PI*.5)
	c.collider(n,Vector3(.852,.419,.298),Vector3(1.502,.838,.576),"BaseCabinets")
	c.collider(n,Vector3(.875,1.821,.173),Vector3(1.40,.63,.292),"UpperCabinets")
	c.swatch("soap","529485",.34,.08)
	c.swatch("chrome","cdd6d3",.16,.65)
	c.swatch("basin","969996",.40,.55)
	c.swatch("shadow_steel","667274",.41,.4)
	c.swatch("drain","424644",.60,.14)
	var brushed:=c.swatch("brushed","adaea5",.70,.47)
	if Photo.bind(brushed,"shared/metal",.12):Photo.projected(brushed,Vector3.ONE/.35,false)
	_tiles()
	_cabinet()
	_sink()
	_appliances()
	_upper()
	_rack()
	_surface_wear()
	_cooker_detail()

func _tiles():
	# Horizontal row follows the old wall seam. No texture alignment
	# dependency; little variations in tone and glaze from tile to tile.
	var ivory:=["dedeca","d7d9c4","e2e0cd","d9d6c3","d1d1b6"]
	for i in ivory.size():
		var glaze:=c.swatch("glazed_%d"%i,ivory[i],.34+.040*i,.04)
		Photo.bind(glaze,"shared/ceramic_face",.19)
	c.box(n,Vector3(.841,1.287,.005),Vector3(1.594,1.044,.009),"grout")
	var random:=RandomNumberGenerator.new()
	random.seed=703
	for ix in 11:
		for iy in 7:
			var p:=Vector3(.125+ix*.143, .855+iy*.144,.014)
			var m:String="glazed_%d"%random.randi_range(0,4)
			var motif:=iy in [1,3] and ix in [1,4,7,10]
			c.box(n,p,Vector3(.140,.141,.009),m,.0014)
			if motif:
				_floret(p+Vector3(0,0,.005))
	c.box(n,Vector3(.839,1.807,.009),Vector3(1.611,.013,.024),"butter",.003)
	c.box(n,Vector3(.847,.858,.026),Vector3(1.571,.012,.029),"steel",.003)
	# Slim old utility run and porcelain outlet, not a modern flush panel.
	c.rod(n,Vector3(1.563,1.79,.039),Vector3(1.563,2.50,.039),.017,"chalk",14)
	for y in [1.874,2.28]:
		c.cyl(n,Vector3(1.563,y,.039),.022,.032,"patina",12)
	_socket()

func _floret(p:Vector3):
	# A faded, printed stem, two leaves and a terracotta flower.
	c.box(n,p+Vector3(0,-.015,0),Vector3(.003,.071,.0007),"moss",0.,Basis(Vector3.BACK,.24))
	for s in [-1,1]:
		var rot:=Basis(Vector3.BACK,.85*s)
		c.egg(n,p+Vector3(.014*s,-.022,.0004),Vector3(.009,.021,.00065),"moss",8,5,rot)
	for j in 4:
		var rot:=Basis(Vector3.BACK,j*PI*.5)
		c.box(n,p+rot*Vector3(0,.026,.001),Vector3(.018,.018,.001),"rose",0.,rot*Basis(Vector3.BACK,.785))
	W.flower(c,n,p+Vector3(0,0,.002),.014,"rose")

func _cabinet():
	# Dark carcass behind detached doors is visible at seams and toe kick.
	c.box(n,Vector3(.567,.055,.254),Vector3(.862,.110,.414),"join",.004)
	# Stop the carcass below the recessed bowl. Side rails retain the
	# dark reveal behind the neighbouring doors without covering the drain.
	c.box(n,Vector3(.567,.399,.283),Vector3(.923,.600,.514),"inside",.004)
	c.box(n,Vector3(.153,.757,.283),Vector3(.095,.116,.514),"inside",.003)
	c.box(n,Vector3(.868,.757,.283),Vector3(.321,.116,.514),"inside",.003)
	c.box(n,Vector3(.454,.757,.533),Vector3(.515,.116,.014),"inside",.002)
	c.box(n,Vector3(.567,.104,.307),Vector3(.927,.043,.461),"oak",.004)
	for x in [.118,.747,1.02]:
		c.box(n,Vector3(x,.466,.303),Vector3(.022,.705,.535),"birch",.003)
	for i in 2:
		var x:=.279+.309*i
		_moulding(Vector3(x,.466,.552),Vector2(.302,.674),"enamel_mint")
		_handle(Vector3(x+.093*(1-2*i),.704,.57),.114,true)
	for j in 3:
		var y:=.237+j*.23
		_moulding(Vector3(.886,y,.551),Vector2(.265,.221),"birch")
		_handle(Vector3(.886,y+.033,.57),.113,false)
	_hand_towel()
	# Plywood core and laminate are cut around a real recessed sink.
	_laminate(.101,.221,.044,.608)
	_laminate(.689,1.039,.044,.608)
	_laminate(.221,.689,.044,.147)
	_laminate(.221,.689,.51,.608)
	c.box(n,Vector3(.57,.846,.607),Vector3(.94,.025,.006),"butter",.002)
	c.box(n,Vector3(.57,.829,.605),Vector3(.94,.008,.005),"cherry")
	c.box(n,Vector3(.57,.877,.052),Vector3(.94,.045,.02),"butter",.004)
	for i in 14:
		c.box(n,Vector3(.775+i*.008,.837+sin(.72*i)*.005,.6105),Vector3(.004,.0013,.0009),"wither",0.,Basis(Vector3.BACK,.21*sin(float(i))))

func _moulding(p:Vector3,size:Vector2,m:String):
	c.box(n,p,Vector3(size.x,size.y,.029),m,.005)
	for s in [-1,1]:
		c.box(n,p+Vector3(s*(size.x*.5-.014),0,.0148),Vector3(.004,size.y-.028,.002),m,.00085)
		c.box(n,p+Vector3(0,s*(size.y*.5-.014),.0148),Vector3(size.x-.028,.004,.002),m,.00085)
	c.box(n,p+Vector3(0,-size.y*.5+.002,.011),Vector3(size.x-.012,.0017,.004),"patina")

func _handle(p:Vector3,w:float,vertical:bool):
	var sep:Vector3=(Vector3.UP if vertical else Vector3.RIGHT)*(w*.5)
	var contact:=p
	contact.z=.364 if p.y>1. else (.567 if vertical else .566)
	Weather.soft(c,n,contact-Vector3.UP*.009,.077 if vertical else .163,.198 if vertical else .078)
	for s in [-1,1]:
		var end:Vector3=p+sep*s
		Weather.soft(c,n,contact+sep*s,.047,.046)
		c.rod(n,end,end+Vector3(0,0,.024),.007,"patina",9)
		c.rod(n,end-Vector3(0,0,.005),end+Vector3(0,0,.006),.011,"brass",10)
	c.rod(n,p-sep+Vector3(0,0,.024),p+sep+Vector3(0,0,.024),.0064,"brass",10)
	c.rod(n,p-sep*.61+Vector3(0,0,.024),p+sep*.61+Vector3(0,0,.024),.0076,"cherry",10)

func _laminate(x1:float,x2:float,z1:float,z2:float):
	var width:=x2-x1
	var depth:=z2-z1
	c.box(n,Vector3((x1+x2)*.5,TOP-.022,(z1+z2)*.5),Vector3(width,.044,depth),_counter_material(),.001)

func _counter_material() -> String:
	return "birch"

func _sink():
	var p:=Vector3(.455,TOP,.328)
	_bowl(p)
	c.box(n,Vector3(.833,TOP+.002,.328),Vector3(.26,.008,.40),"brushed",.003)
	for j in 8:
		c.box(n,Vector3(.834,TOP+.009,.168+.045*j),Vector3(.215,.008,.015),"steel",.003)
	var tap:=Vector3(.455,TOP+.003,.102)
	_sink_tap(tap)
	_drainer_finish(tap)
	var soap:=_soap_origin()
	W.shade(c,n,soap,.13,.115)
	c.turned(n,soap,[Vector2(0,.002),Vector2(.036,.002),Vector2(.038,.011),Vector2(.031,.094),Vector2(.016,.117),Vector2(.014,.139),Vector2(0,.139)],"soap",24)
	c.cyl(n,soap+Vector3(0,.136,0),.017,.02,"chalk",14)
	c.cyl(n,soap+Vector3(0,.152,0),.009,.013,"berry",12)
	c.box(n,soap+Vector3(.014,.159,0),Vector3(.048,.007,.016),"berry",.003)
	c.cyl(n,soap+Vector3(.034,.154,0),.004,.008,"wine",10)
	Paper.wrap(c,n,soap+Vector3(0,.048,0),"soap",.0367,.023,2.42,.155,16)
	c.lathe(n,soap,[Vector2(.0367,.033),Vector2(.0367,.035)],"chalk",20)
	c.lathe(n,soap,[Vector2(.0347,.065),Vector2(.0347,.067)],"bone",20)
	c.box(n,Vector3(.239,TOP+.016,.55),Vector3(.098,.031,.064),"foam",.009,Basis(Vector3.UP,-.13))
	c.box(n,Vector3(.239,TOP+.034,.55),Vector3(.098,.007,.064),"sponge",.003,Basis(Vector3.UP,-.13))
	# Plate rack: bails, chipped cups with their backs to the dishes.
	for z in [.186,.312]:
		c.rod(n,Vector3(.715,.89,z),Vector3(.944,.89,z),.004,"wire",7)
	for i in 5:
		var x:=.736+.047*i
		c.pipe(n,[Vector3(x,.89,.184),Vector3(x+.014,.946,.184),Vector3(x+.014,.946,.315),Vector3(x,.89,.315)],.003,"nickel",7)
	for i in 3:
		var x:=.754+.047*i
		var b:=Basis(Vector3.BACK,1.37)
		c.turned(n,Vector3(x,.987,.247),[Vector2(0,-.005),Vector2(.045,-.005),Vector2(.046,-.009),
			Vector2(.049,-.009),Vector2(.05,-.005),Vector2(.067,-.0048),Vector2(.086,-.001),
			Vector2(.094,.0028),Vector2(.097,.004),Vector2(.097,.006),Vector2(.094,.007),
			Vector2(.09,.006),Vector2(.084,.0041),Vector2(.074,.001),Vector2(.057,.0004),Vector2(0,0)],
			"glaze",30,{8:"dark_blue",10:"fadedblue"},b)
	W.cup(c,n,Vector3(.847,.874,.435),"fadedblue","bone",-.2)

func _soap_origin() -> Vector3:
	return Vector3(.182,TOP,.104)

func _sink_tap(tap:Vector3) -> void:
	# Two crock valves, roughed-up plated spout and aerator. Starter only.
	c.cyl(n,tap+Vector3(0,.013,0),.032,.026,"steel",18)
	c.cyl(n,tap+Vector3(0,.047,0),.018,.067,"chrome",18)
	c.rod(n,tap-Vector3(.086,-.043,0),tap+Vector3(.086,.043,0),.013,"steel",14)
	for s in [-1,1]:
		var handle:=tap+Vector3(.088*s,.063,0)
		c.cyl(n,handle,.018,.047,"chrome",12)
		c.cyl(n,handle+Vector3(0,.022,0),.024,.018,"butter",10)
		c.cyl(n,handle+Vector3(0,.032,0),.011,.004,"berry" if s<0 else "milk_blue",12)
		for j in 2:
			c.box(n,handle+Vector3(0,.021,0),Vector3(.063,.013,.013),"butter",.004,Basis(Vector3.UP,PI*.5*j+.22))
	var spout:=[tap+Vector3(0,.062,0),tap+Vector3(0,.158,0)]
	for i in range(1,13):
		var g:=i*PI/12.
		spout.append(tap+Vector3(.028*sin(.5*g),.158+.09*sin(g),.099*(1.-cos(g))))
	spout.append(tap+Vector3(.028,.14,.198))
	c.tube(n,spout,.0105,"chrome",16)
	c.cyl(n,tap+Vector3(.028,.131,.198),.0135,.022,"basin",14)
	c.cyl(n,tap+Vector3(.028,.12,.198),.009,.002,"black",12)
	c.loop(n,tap+Vector3(.028,.125,.198),Vector2(.0134,.0134),Vector2(.00093,.00077),"nickel",16,6)
	c.loop(n,tap+Vector3(0,.005,0),Vector2(.032,.032),Vector2(.0019,.0021),"patina",20,6)

func _bowl(p:Vector3):
	if _blender_lower_basin(p):return
	# Pressed steel, rolled over the edge of the opening. The final
	# contours fall towards a slightly off-centre, removable strainer.
	# Half width, height, half depth, corner radius.
	var shape:=[
		Vector4(.250,-.003,.201,.032),Vector4(.250,.003,.201,.032),
		Vector4(.247,.006,.198,.032),Vector4(.232,.006,.183,.034),
		Vector4(.225,.004,.176,.037),Vector4(.219,-.003,.170,.043),
		Vector4(.216,-.015,.167,.046),Vector4(.210,-.109,.158,.057),
		Vector4(.206,-.122,.154,.056),Vector4(.197,-.132,.145,.054),
		Vector4(.185,-.137,.133,.05),Vector4(.175,-.138,.123,.048),
		Vector4(.0407,-.144,.0407,.0405)]
	var previous:=PackedVector3Array()
	var outlet:=Vector3(.017,0,-.024)
	for i in shape.size():
		var extent:Vector4=shape[i]
		var layer:=PackedVector3Array()
		var center:=p+(outlet if i==shape.size()-1 else Vector3.ZERO)
		for corner in 4:
			var sx:=1. if corner<2 else -1.
			var sz:=1. if corner in [0,3] else -1.
			var offset:=Vector3(sx*(extent.x-extent.w),extent.y,sz*(extent.z-extent.w))
			for j in 8:
				var a:float=(corner+j/7.)*PI*.5
				layer.append(center+offset+Vector3(sin(a),0,cos(a))*extent.w)
		if i>0:
			var finish:="brushed" if i<5 else ("basin" if i<11 else "steel")
			for j in layer.size():
				var k:=(j+1)%layer.size()
				c.quad(n,previous[j],previous[k],layer[k],layer[j],finish)
		previous=layer
	var drain:=p+outlet
	c.turned(n,drain,[Vector2(.042,-.1447),Vector2(.041,-.143),Vector2(.035,-.1425),
		Vector2(.034,-.144),Vector2(.029,-.148),Vector2(0,-.148)],"nickel",32,{3:"shadow_steel",4:"brushed"})
	for i in 12:
		var yaw:=Basis(Vector3.UP,i*TAU/12.)
		c.egg(n,drain+yaw*Vector3(0,-.1479,.021),Vector3(.0038,.00038,.0064),"drain",8,4,yaw)
	c.cyl(n,drain+Vector3(0,-.146,0),.006,.004,"nickel",12)
	c.box(n,drain+Vector3(0,-.1439,0),Vector3(.008,.0006,.0012),"drain",0.,Basis(Vector3.UP,.47))
	# A handful of drops on the lower curve where water actually collects.
	for i in 14:
		var x:=cos(6.4*i-.46)*.132
		var z:=sin(2.16*i+.24)*.084-.017
		var u:=clampf(maxf(absf(x-outlet.x)/.17,absf(z-outlet.z)/.12),0.,1.)
		var rad:=.0018+.0012*absf(sin(i*3.63))
		c.egg(n,p+Vector3(x,lerpf(-.145,-.138,u),z),Vector3(rad,rad*.58,rad*1.41),"water",7,4)

func _blender_lower_basin(at:Vector3) -> bool:
	const path := "res://apartment_preview/assets/photoreal/fixtures/lower_stainless_kitchen_basin.glb"
	if not ResourceLoader.exists(path,"PackedScene"):return false
	var packed:=ResourceLoader.load(path,"PackedScene") as PackedScene
	if packed==null:return false
	var visual:=packed.instantiate() as Node3D
	if visual==null:return false
	for required in ["LowKitchenBasinStainless","LowKitchenDrainFlange","LowKitchenDrainStrainer","LowKitchenDrainRecess"]:
		if visual.find_child(required,true,false)==null:
			visual.free();return false
	visual.name="BlenderLowerStainlessSink"
	visual.position=at
	var finish:=c.materials["basin"].duplicate() as StandardMaterial3D
	finish.resource_name="Low basin / brushed stainless steel"
	finish.albedo_color=Color("b8b8b4")
	finish.roughness=.38
	finish.metallic=.74
	finish.metallic_specular=.48
	# Actual existing CC0 metal scan only for subtle physical surface response.
	# Keep neutral stainless colour rather than baking a painted blue substrate.
	var metal_normal:=Photo.tex("shared/metal_n")
	var metal_rough:=Photo.tex("shared/metal_r")
	if metal_normal and metal_rough:
		finish.normal_texture=metal_normal
		finish.normal_enabled=true
		finish.normal_scale=.07
		finish.roughness_texture=metal_rough
		finish.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
		finish.roughness=.66
		Photo.projected(finish,Vector3.ONE/.35,false)
	for item:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		var material:=item.get_active_material(0)
		if material==null:continue
		var key:=String(material.resource_name)
		if key.begins_with("LowBasin_steel"):item.material_override=finish
		elif key.begins_with("LowBasin_nickel"):item.material_override=c.materials["nickel"]
		elif key.begins_with("LowBasin_drain"):item.material_override=c.materials["drain"]
	n.add_child(visual)
	return true

func _appliances():
	# Old free-standing cooker with a little amber clock and black glass.
	c.box(n,Vector3(1.328,.064,.292),Vector3(.492,.121,.46),"join",.007)
	c.box(n,Vector3(1.328,.455,.306),Vector3(.539,.732,.55),"worn_enamel",.013)
	c.box(n,Vector3(1.328,.187,.589),Vector3(.526,.145,.024),"butter",.009)
	c.box(n,Vector3(1.328,.195,.602),Vector3(.505,.111,.008),"glaze",.003)
	c.box(n,Vector3(1.328,.213,.608),Vector3(.149,.013,.015),"steel",.004)
	c.box(n,Vector3(1.328,.48,.584),Vector3(.526,.428,.03),"black",.009)
	c.box(n,Vector3(1.328,.48,.601),Vector3(.444,.308,.011),"iron",.004)
	for i in 2:
		c.box(n,Vector3(1.328,.398+i*.079,.609),Vector3(.386,.006,.003),"steel")
	c.box(n,Vector3(1.328,.473,.612),Vector3(.432,.293,.005),"blackglass",.002)
	c.box(n,Vector3(1.328,.473,.615),Vector3(.427,.004,.002),"steel")
	for s in [-1,1]:
		c.box(n,Vector3(1.328+s*.2,.659,.621),Vector3(.029,.033,.059),"black",.006)
	c.box(n,Vector3(1.328,.658,.648),Vector3(.427,.031,.023),"steel",.008)
	c.box(n,Vector3(1.328,.751,.589),Vector3(.526,.095,.028),"glaze",.006)
	c.box(n,Vector3(1.115,.75,.606),Vector3(.079,.045,.014),"ink",.003)
	Paper.flat(c,n,Vector3(1.115,.75,.6134),Vector2(.074,.039),"dial")
	for i in 5:
		var x:=1.198+.087*i
		c.cyl(n,Vector3(x,.751,.608),.027,.013,"steel",16,ROT_X)
		c.cyl(n,Vector3(x,.751,.623),.022,.027,"chalk",16,ROT_X)
		c.box(n,Vector3(x,.752,.635),Vector3(.014,.041,.013),"butter",.005)
		c.box(n,Vector3(x,.767,.644),Vector3(.003,.011,.002),"black")
	c.box(n,Vector3(1.328,.823,.317),Vector3(.552,.024,.551),"glaze",.009)
	c.box(n,Vector3(1.328,.903,.049),Vector3(.531,.135,.021),"bone",.007)
	c.box(n,Vector3(1.328,.969,.051),Vector3(.528,.01,.024),"steel",.004)
	for z in [.178,.437]:
		for x in [1.201,1.455]:
			var p:=Vector3(x,ENAMEL,z)
			c.cyl(n,p+Vector3(0,.006,0),.079,.012,"steel",20)
			c.cyl(n,p+Vector3(0,.018,0),.053,.019,"iron",18)
			c.cyl(n,p+Vector3(0,.029,0),.055,.007,"black",20)
			for i in 4:
				var turn:=Basis(Vector3.UP,i*PI*.5+.45)
				c.box(n,p+turn*Vector3(.087,.029,0),Vector3(.082,.022,.011),"iron",.003,turn)
	for x in [1.078,1.328,1.574]:
		c.box(n,Vector3(x,.85,.315),Vector3(.012,.026,.49),"iron",.003)
	for z in [.075,.310,.555]:
		c.box(n,Vector3(1.328,.85,z),Vector3(.51,.025,.012),"iron",.003)
	_kettle(Vector3(1.207,ENAMEL+.039,.418))

func _kettle(p:Vector3):
	if _blender_vintage_kettle(p):
		W.shade(c,n,p,.306,.273)
		return
	_kettle_trim(p)
	_tea_stove(p)
	# Chipped glazed kettle. Offset handle so it silhouettes against tile.
	W.shade(c,n,p,.306,.273)
	c.turned(n,p,[
		Vector2(0,0),Vector2(.075,0),Vector2(.082,.001),Vector2(.094,.004),
		Vector2(.100,.011),Vector2(.106,.022),Vector2(.108,.032),Vector2(.1088,.052),
		Vector2(.109,.056),Vector2(.1094,.063),Vector2(.110,.077),Vector2(.1096,.082),
		Vector2(.1058,.101),Vector2(.104,.105),Vector2(.095,.123),Vector2(.091,.13),
		Vector2(.082,.137),Vector2(.0738,.141),Vector2(.068,.144),Vector2(.067,.153),
		Vector2(.061,.155),Vector2(.058,.148),Vector2(0,.146)],"bone",42,
		{1:"brushed",2:"brushed",3:"brushed",7:"wine",9:"berry",10:"berry",12:"steel",17:"steel"})
	c.turned(n,p,[Vector2(.074,.141),Vector2(.075,.143),Vector2(.074,.146),Vector2(.071,.153),Vector2(.058,.163),Vector2(.031,.170),Vector2(0,.172)],"berry",36,{0:"steel",1:"steel"})
	c.cyl(n,p+Vector3(0,.178,0),.017,.022,"black",14)
	c.egg(n,p+Vector3(0,.189,0),Vector3(.022,.009,.022),"black",12,5)
	var turn:=Basis(Vector3.UP,.34)
	for s in [-1,1]:
		var a:=p+turn*Vector3(.102*s,.098,0)
		c.rod(n,a,a+turn*Vector3(.014*s,0,0),.014,"steel",14)
		c.rod(n,a+turn*Vector3(.014*s,0,0),a+turn*Vector3(.021*s,0,0),.007,"nickel",12)
		c.box(n,a+turn*Vector3(.021*s,0,0),Vector3(.001,.009,.0016),"iron",0.,turn*Basis(Vector3.RIGHT,.63))
	var handle:=[]
	for i in range(29):
		var t:=PI*i/28.
		handle.append(p+turn*Vector3(.113*cos(t),.098+.169*sin(t),0))
	c.tube(n,handle,.0077,"iron",12)
	c.tube(n,handle.slice(9,20),.014,"black",14,[.012,.0135,.014,.014,.014,.014,.014,.014,.014,.0135,.012])
	for i in [9,19]:
		var axle:Vector3=(handle[i+1]-handle[i-1]).normalized()
		c.rod(n,handle[i]-axle*.0028,handle[i]+axle*.0028,.0128,"patina",16)
	# The lower end is actually brazed into the body, not a shallow
	# cylinder touching its outermost point. Roll the lip back inside.
	var path:=[p+Vector3(.052,.053,.041),p+Vector3(.077,.061,.061),
		p+Vector3(.092,.074,.071),p+Vector3(.103,.090,.079),
		p+Vector3(.113,.113,.085),p+Vector3(.121,.140,.088),
		p+Vector3(.126,.159,.089),p+Vector3(.131,.176,.090)]
	c.tube(n,path,.031,"bone",24,[.031,.034,.034,.030,.025,.020,.017,.0155],false)
	var tip:Vector3=path[-1]
	var up:Vector3=(tip-path[-2]).normalized()
	var side:=up.cross(Vector3.BACK).normalized()
	var axis:=Basis(side,up,side.cross(up))
	c.turned(n,tip,[Vector2(.0155,0),Vector2(.017,.002),Vector2(.0178,.005),
		Vector2(.017,.008),Vector2(.014,.0086),Vector2(.013,.007),Vector2(.0127,.005),
		Vector2(.013,-.009),Vector2(0,-.010)],"berry",24,{5:"wine",6:"iron",7:"black"},axis)

func _upper():
	# A narrow old cabinet and open dishes. Not a fitted modern kitchen.
	var y0:=1.495
	c.box(n,Vector3(.604,1.828,.051),Vector3(.845,.676,.025),"inside")
	for y in [y0,1.819,2.149]:
		c.box(n,Vector3(.605,y,.193),Vector3(.853,.021,.286),"birch",.003)
	for x in [.192,.615,1.018]:
		c.box(n,Vector3(x,1.83,.193),Vector3(.023,.658,.29),"oak",.003)
	_moulding(Vector3(.402,1.822,.349),Vector2(.412,.649),"enamel_mint")
	_handle(Vector3(.551,1.642,.369),.125,true)
	c.box(n,Vector3(.611,2.165,.196),Vector3(.872,.029,.317),"cherry",.005)
	c.box(n,Vector3(.602,1.49,.332),Vector3(.853,.026,.019),"oak",.003)
	for j in 4:
		W.plate(c,n,Vector3(.755,1.509+.018*j,.202),.098,"fadedblue")
	W.cup(c,n,Vector3(.913,1.506,.197),"berry","bone",-.11)
	W.cup(c,n,Vector3(.928,1.506,.288),"glaze","berry",.23)
	for i in 3:
		W.drinking_glass(c,n,Vector3(.690+i*.099,1.83,.126))
	W.tea_tin(c,n,Vector3(.691,1.83,.251),"wine","ЧАЙ",.05)
	W.tea_tin(c,n,Vector3(.813,1.83,.241),"fadedblue","КОФЕ",.05)
	W.tea_tin(c,n,Vector3(.945,1.83,.253),"moss","САХАР",.05)
	for i in 2:
		var p:=Vector3(.46+.031*i,2.229+.103*i,.184)
		var rot:=Basis(Vector3.UP,.09*(-1+2*i))
		c.box(n,p,Vector3(.421,.098,.244),"oat" if i==0 else "towel",.003,rot)
		c.box(n,p+Vector3(0,.038,0),Vector3(.427,.027,.250),"wine" if i==0 else "birch",.003,rot)
		c.box(n,p+rot*Vector3(0,0,.123),Vector3(.113,.041,.003),"newspaper",0.,rot)
	c.lathe(n,Vector3(.88,2.18,.208),[Vector2(.08,0),Vector2(.107,.019),Vector2(.11,.114),Vector2(.101,.114),Vector2(.095,.03),Vector2(0,.01)],"steel",20)
	# Small exhaust grille above the cooker, exposed and discoloured.
	c.box(n,Vector3(1.319,2.186,.027),Vector3(.312,.254,.042),"butter",.012)
	c.box(n,Vector3(1.319,2.186,.051),Vector3(.264,.21,.012),"iron",.004)
	for i in 9:
		c.box(n,Vector3(1.318,2.10+.022*i,.069),Vector3(.267,.014,.026),"milk_glaze",.003,Basis(Vector3.RIGHT,.404))
	c.box(n,Vector3(1.32,1.764,.125),Vector3(.513,.244,.202),"worn_enamel",.012)
	c.box(n,Vector3(1.32,1.609,.201),Vector3(.563,.10,.342),"butter",.015)
	c.box(n,Vector3(1.32,1.596,.376),Vector3(.552,.058,.014),"milk_glaze",.004)
	c.box(n,Vector3(1.32,1.555,.212),Vector3(.475,.018,.217),"steel",.003)
	for i in 11:
		c.box(n,Vector3(1.122+i*.04,1.541,.212),Vector3(.023,.013,.183),"iron",.003)
	for i in 3:
		c.box(n,Vector3(1.446+i*.029,1.592,.386),Vector3(.017,.027,.01),"iron" if i!=0 else "berry",.003)

func _rack():
	var a:=Vector3(.245,1.384,.104)
	var b:=Vector3(.976,1.384,.104)
	c.rod(n,a,b,.006,"nickel",10)
	for p in [a,b]:
		c.rod(n,p,p-Vector3(0,0,.083),.007,"steel",10)
		c.rod(n,p-Vector3(0,0,.071),p-Vector3(0,0,.081),.017,"nickel",10)
	for i in 3:
		var x:=.595+.081*i
		var p:=Vector3(x,1.347,.108)
		c.pipe(n,[p+Vector3(0,.018,-.015),p+Vector3(0,.043,-.01),p+Vector3(0,.046,.012),p+Vector3(0,.006,.014),p],.0025,"steel",7)
		var ink:="oak" if i==0 else "steel"
		c.rod(n,p,p-Vector3(.012,.156,.007),.007,ink,8)
		if i<2:
			c.egg(n,p-Vector3(.012,.179,.008),Vector3(.028,.041,.012),ink,12,7)
		else:
			c.box(n,p-Vector3(.012,.177,.008),Vector3(.044,.075,.011),ink,.004)
			for j in 3:
				c.box(n,p+Vector3(-.024+j*.012,-.181,-.001),Vector3(.004,.043,.002),"shadow_steel")
	# Folded dish towel hangs freely; hem and woven stripe follow its folds.
	for i in 13:
		var x:=.266+.017*i
		var offa:=.012*sin(1.38*i)
		var offb:=.012*sin(1.38*(i+1))
		var lowa:=1.065+.009*sin(.7*i)
		var lowb:=1.065+.009*sin(.7*(i+1))
		var l:=Vector3(x,lowa,.132+offa)
		var r:=Vector3(x+.017,lowb,.132+offb)
		c.quad(n,l,r,Vector3(x+.017,1.396,.123+offb*.53),Vector3(x,1.396,.123+offa*.53),"cotton")
		for height in [.032,.052]:
			var dy:=Vector3(0,height,.005)
			var wy:=Vector3(0,.009,0)
			c.quad(n,l+dy,r+dy,r+dy+wy,l+dy+wy,"cloth_red")

# Narrow occlusion at real joins and isolated knocks where crockery hits a
# corner. Old cupboards have wear on the opening edge, not evenly all over.
func _surface_wear():
	for x in [.279,.588]:
		Weather.edge(c,n,Vector3(x,.762,.56699),.291,.078)
		Weather.edge(c,n,Vector3(x,.15,.567),.272,.04,Basis(Vector3.BACK,PI))
		Weather.wear(c,n,Vector3(x+.026,.146,.5671),.16,.037,Basis(Vector3.BACK,PI))
	for i in 3:
		var y:=.237+.23*i
		Weather.edge(c,n,Vector3(.886,y+.077,.5664),.256,.055)
		var rot:=Basis(Vector3.BACK,-.022*i)
		Weather.wear(c,n,Vector3(.834+.048*i,y+.092,.5666),.124-.017*i,.033,rot)
		# Lacquer on the front breaks at the seam, exposing the ply.
		c.box(n,Vector3(.888,y-.105,.5657),Vector3(.235,.002,.001),"worn_edge")
	for i in 3:
		var pos:=Vector3(.65+.16*i,.839,.6113)
		Weather.wear(c,n,pos,.121,.023)
	c.box(n,Vector3(.203,.832,.6106),Vector3(.179,.0038,.0011),"worn_edge")
	# Ceramic beneath the hood picks up a warmer film of grease around the vent.
	Weather.edge(c,n,Vector3(.606,1.421,.0192),.966,.177)
	Weather.edge(c,n,Vector3(1.321,1.499,.0193),.605,.20)
	Weather.edge(c,n,Vector3(.59,.929,.0192),.996,.141,Basis(Vector3.BACK,PI))
	Weather.edge(c,n,Vector3(1.30,1.01,.0191),.581,.121,Basis(Vector3.BACK,PI))
	for x in [.245,.976]:
		Weather.soft(c,n,Vector3(x,1.384,.0196),.079,.076)
	Weather.soft(c,n,Vector3(.949,1.162,.0197),.192,.18)
	Weather.soft(c,n,Vector3(.455,.86156,.101),.174,.112,Basis(Vector3.RIGHT,-PI*.5))
	Weather.soft(c,n,Vector3(.242,.86154,.55),.171,.116,Basis(Vector3.RIGHT,-PI*.5))
	for i in 3:
		var p:=Vector3(.771+.041*i,.8615,.546)
		Weather.wear(c,n,p,.094,.035,Basis(Vector3.RIGHT,-PI*.5)*Basis(Vector3.BACK,.432*i-.5))
	# Short chip at one corner with two glaze hairlines, away from the motifs.
	var a:=Vector3(1.20,1.068,.019)
	var b:=a+Vector3(.021,.034,0)
	var d:=b+Vector3(.013,.009,0)
	c.pipe(n,[a,b,d,d+Vector3(.005,.017,0)],.00058,"grout",5)
	c.pipe(n,[b,b+Vector3(.023,.002,0),b+Vector3(.028,-.006,0)],.00043,"grout",5)
	c.box(n,a+Vector3(.002,.003,.0001),Vector3(.009,.009,.0008),"grout",0.,Basis(Vector3.BACK,.49))
	Weather.edge(c,n,Vector3(.828,1.785,.0645),.41,.054)
	Weather.edge(c,n,Vector3(.822,2.104,.0643),.42,.09)
	Weather.edge(c,n,Vector3(.403,2.097,.3642),.391,.099)
	Weather.wear(c,n,Vector3(.546,1.517,.3641),.092,.029,Basis(Vector3.BACK,PI))
	for row in [1.493,1.821]:
		c.box(n,Vector3(.817,row,.3361),Vector3(.41,.0024,.001),"worn_edge")
		Weather.wear(c,n,Vector3(.897,row+.0035,.3367),.142,.012)

func _cooker_detail():
	var flat:=Basis(Vector3.RIGHT,-PI*.5)
	for x in [1.201,1.455]:
		for z in [.178,.437]:
			W.shade(c,n,Vector3(x,ENAMEL+.00017,z),.232,.244)
			for j in 17:
				var ring:=Basis(Vector3.UP,j*TAU/17.)
				var p:=Vector3(x,ENAMEL+.023,z)+ring.z*.053
				c.box(n,p,Vector3(.008,.0038,.002),"shadow_steel",0.,ring)
	# Separator slits and faded numbers around each mechanical control.
	for i in 5:
		var x:=1.198+.087*i
		var p:=Vector3(x,.751,.6034)
		Weather.soft(c,n,p,.083,.086)
		for j in 9:
			var rot:=Basis(Vector3.BACK,j*PI*.191)
			var mark:=p+rot*Vector3(0,.034,.0003)
			c.box(n,mark,Vector3(.0027 if j%2==0 else .0014,.006 if j%2==0 else .003,.0007),"wine" if j==0 else "patina",0.,rot)
		for s in [-1,1]:
			c.rod(n,p+Vector3(.026*s,.019,0),p+Vector3(.026*s,.019,.00083),.0014,"ink",7)
	for i in 22:
		c.box(n,Vector3(1.114+i*.0205,.686,.6002),Vector3(.011,.005,.0015),"iron")
	# A double-pane, smoked-glass oven window with two wire rails behind it.
	c.box(n,Vector3(1.328,.577,.6152),Vector3(.393,.0018,.0015),"shadow_steel")
	c.box(n,Vector3(1.328,.358,.6152),Vector3(.388,.0018,.0015),"shadow_steel")
	Weather.edge(c,n,Vector3(1.326,.238,.6066),.486,.045)
	Weather.soft(c,n,Vector3(1.328,.207,.6069),.256,.05)
	Weather.wear(c,n,Vector3(1.23,.156,.607),.171,.033,Basis(Vector3.BACK,PI))
	Weather.wear(c,n,Vector3(1.329,.836,.548),.152,.026,flat)
	_hood_detail()

func _hood_detail() -> void:
	# Steel hood: return slots, fixing screws, piano keys and a small pilot.
	for i in 16:
		var x:=1.131+.025*i
		c.box(n,Vector3(x,1.824,.2269),Vector3(.014,.036,.0018),"shadow_steel",.00081)
		c.box(n,Vector3(x,1.829,.228),Vector3(.012,.026,.0011),"iron")
	c.box(n,Vector3(1.319,1.792,.227),Vector3(.411,.002,.0012),"steel")
	c.box(n,Vector3(1.32,1.702,.227),Vector3(.482,.003,.002),"crisper_rim")
	for x in [1.091,1.549]:
		c.rod(n,Vector3(x,1.692,.225),Vector3(x,1.692,.228),.004,"brushed",9)
		c.box(n,Vector3(x,1.692,.229),Vector3(.005,.0012,.001),"ink")
	for i in 3:
		Weather.soft(c,n,Vector3(1.446+i*.029,1.591,.3836),.034,.046)
	Weather.wear(c,n,Vector3(1.237,1.585,.3837),.24,.027,Basis(Vector3.BACK,PI))
	Weather.edge(c,n,Vector3(1.319,1.704,.2269),.48,.114,Basis(Vector3.BACK,PI))

func _blender_vintage_kettle(at:Vector3) -> bool:
	const path := "res://apartment_preview/assets/photoreal/fixtures/vintage_enamel_kettle.glb"
	if not ResourceLoader.exists(path,"PackedScene"):return false
	var resource:=ResourceLoader.load(path,"PackedScene") as PackedScene
	if resource==null:return false
	var visual:=resource.instantiate() as Node3D
	if visual==null:return false
	for required in ["KettleBody","KettleLid","KettleSpout","KettleSpoutRolledLip","KettleMetalBail","KettleHeatResistantGrip"]:
		if visual.find_child(required,true,false)==null:
			visual.free();return false
	visual.name="VintageEnamelKettleVisual"
	visual.position=at
	# Keep each apartment's original enamel colour scheme, with a real
	# independent coated finish on the Blender mesh (no shared palette mutation).
	var enamel_materials:Dictionary={}
	for key in ["bone","berry","wine"]:
		var finish:=c.materials[key].duplicate() as StandardMaterial3D
		finish.resource_name="Kettle enamel/"+key
		finish.albedo_color=_kettle_enamel_colour(key,finish.albedo_color)
		finish.roughness=.30 if key!="bone" else .33
		finish.clearcoat_enabled=true
		finish.clearcoat=.32
		finish.clearcoat_roughness=.22
		enamel_materials[key]=finish
	for item:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		for slot in item.mesh.get_surface_count():
			var original:=item.get_active_material(slot)
			if original==null:continue
			for key in ["bone","berry","wine","black","iron","steel","brushed","patina"]:
				if String(original.resource_name).begins_with("Kettle_"+key):
					item.set_surface_override_material(slot,enamel_materials.get(key,c.materials[key]))
					break
	n.add_child(visual)
	return true

func _kettle_enamel_colour(_key:String,source:Color) -> Color:
	return source

func _kettle_trim(p:Vector3):
	# A rubbed metal crimp, chipped paint around the lid and an old screw.
	for angle in [-.99,-.35,.76]:
		var rot:=Basis(Vector3.UP,angle)
		c.lathe(n,p,[Vector2(.1062,.101),Vector2(.1062,.103)],"patina",4,rot,.16)
	Weather.soft(c,n,p+Vector3(0,.173,0),.058,.061,Basis(Vector3.RIGHT,-PI*.5))
	c.cyl(n,p+Vector3(0,.199,0),.005,.002,"steel",10)
	c.box(n,p+Vector3(0,.2,0),Vector3(.007,.0008,.0012),"iron",0.,Basis(Vector3.UP,.42))

# A small cotton cloth looped over the end of the sink cupboard pull.
# The creases fan out from the loop under gravity. Stripes share the
# surface and its exact normals instead of hovering as separate cards.
func _drape(u:float,v:float)->Vector3:
	var t:=u-.5
	var fullness:=1.-exp(-5.*v)
	var width:=.029+.158*fullness
	var crease:=sin(15.7*u+.74*v+.55)*.76+sin(25.*u-1.11*v)*.24
	var x:=.495+t*width+.019*v+.005*v*sin(PI*v)
	var y:=.608-.355*v-.024*absf(t)*v-.015*t*v+.007*crease*smoothstep(.71,1.,v)
	var z:=.593+.015*fullness+(.003+.016*fullness)*crease+.008*t+.004*sin(PI*v)
	return Vector3(x,y,z)

func _hand_towel():
	var linen:=c.materials["cotton"].duplicate() as StandardMaterial3D
	linen.resource_name="kitchen/linen"
	linen.albedo_color=Color("dfd5ba")
	linen.uv1_scale=Vector3.ONE*6.12
	linen.roughness=.938
	linen.metallic_specular=.19
	linen.cull_mode=BaseMaterial3D.CULL_DISABLED
	c.materials["daycloth"]=linen
	var stripe:=linen.duplicate() as StandardMaterial3D
	stripe.resource_name="kitchen/faded_red_yarn"
	stripe.albedo_color=Color("934a3b")
	c.materials["weft"]=stripe
	var rows:=[.0,.021,.063,.117,.18,.27,.39,.49,.59,.70,.755,.766,.782,.819,.854,.865,.909,.976,1.]
	var stitches:=[]
	for i in range(1,rows.size()):
		var key:="weft" if i in [11,13,15] else "daycloth"
		var batch:=c._batch(n,key)
		for j in 35:
			var u:=float(j)/34.
			var first:=batch.points.size()
			for v:float in [rows[i-1],rows[i]]:
				var du:=_drape(u+.002,v)-_drape(u-.002,v)
				var dv:=_drape(u,v+.002)-_drape(u,v-.002)
				var normal:=dv.cross(du).normalized()
				var point:=_drape(u,v)
				batch.add(point,normal,Vector2(u,v))
			if j:
				batch.quad(first-2,first-1,first+1,first)
	for edge:float in [0.,1.]:
		stitches.clear()
		for v:float in rows:
			stitches.append(_drape(edge,v))
		c.tube(n,stitches,.00116,"daycloth",5,[],false)
	stitches.clear()
	for j in 35:
		stitches.append(_drape(float(j)/34.,1.))
	c.tube(n,stitches,.00122,"daycloth",6,[],false)
	# Top fold and reinforced sewn tab around the bottom mounting peg.
	stitches.clear()
	for j in 7:
		stitches.append(_drape(j/6.,0.))
	c.tube(n,stitches,.00174,"daycloth",5,[],false)
	stitches=[_drape(.19,.012),Vector3(.485,.635,.582),Vector3(.487,.651,.58),
		Vector3(.493,.656,.58),Vector3(.5,.655,.58),Vector3(.504,.65,.58),
		Vector3(.505,.639,.58),_drape(.81,.012)]
	c.tube(n,stitches,.00285,"daycloth",8,[],false)
	Weather.soft(c,n,Vector3(.503,.43,.568),.251,.426)
	for j in 17:
		var a:=_drape((j+.2)/17.,.98)
		var b:=_drape((j+.65)/17.,.98)
		c.rod(n,a,b,.00045,"towel",4)

func _socket():
	# An ordinary porcelain receptacle, visually distinct from the real
	# light rocker by the kitchen door.
	var p:=Vector3(.95,1.169,.039)
	var face:=Basis(Vector3.RIGHT,PI*.5)
	c.box(n,p,Vector3(.136,.082,.038),"butter",.012,Basis.IDENTITY,2)
	c.box(n,p+Vector3.BACK*.015,Vector3(.130,.076,.013),"chalk",.005)
	for side in [-1,1]:
		var pin:=p+Vector3(.031*side,0,.022)
		c.turned(n,pin,[Vector2(.029,-.0017),Vector2(.028,.001),Vector2(.025,.003),Vector2(.0235,.0029),
			Vector2(.0217,.0002),Vector2(.021,0),Vector2(0,0)],"butter",24,{3:"seal_light",4:"patina",5:"milk_glaze"},face)
		for direction in [-1,1]:
			var hole:=pin+Vector3(.00955*direction,0,.00048)
			c.cyl(n,hole,.0032,.00065,"iron",12,face)
			c.loop(n,hole,Vector2(.00347,.00347),Vector2(.00079,.00045),"seal_light",12,5,face)
	c.cyl(n,p+Vector3(0,0,.022),.0037,.0013,"screw",10,face)
	c.box(n,p+Vector3(0,0,.0228),Vector3(.0056,.001,.00061),"drain",0.,Basis(Vector3.BACK,.39))

func _drainer_finish(tap:Vector3):
	# A standing rack needs its four feet and rubber isolation pads,
	# otherwise the bail rods float over the stainless drainer.
	for x in [.715,.944]:
		for z in [.186,.312]:
			var foot:=Vector3(x,.866,z)
			c.cyl(n,foot+Vector3.UP*.012,.0033,.024,"wire",7)
			c.cyl(n,foot+Vector3.UP*.0027,.0064,.0054,"rubber",8)
			c.egg(n,foot+Vector3.UP*.024,Vector3(.0041,.0044,.0041),"nickel",7,4)
	_tap_finish(tap)
	for j in 15:
		var x:=.727+.195*(sin(.63*j)+1.)*.5
		var z:=.190+.045*(j%7)+.008*sin(j*2.7)
		var r:=.00138+.00081*cos(1.33*j)
		c.egg(n,Vector3(x,.8663,z),Vector3(r,r*.53,r*1.41),"water",6,4)

func _tap_finish(tap:Vector3) -> void:
	for side in [-1,1]:
		var h:=tap+Vector3(.088*side,.063,0)
		c.loop(n,h+Vector3.UP*.013,Vector2(.019,.019),Vector2(.00138,.00102),"nickel",16,6)
		c.loop(n,h+Vector3.UP*.03,Vector2(.017,.017),Vector2(.00129,.00152),"chalk",18,6)
		c.cyl(n,h+Vector3.UP*.0344,.0042,.0012,"nickel",10)
		c.box(n,h+Vector3.UP*.0353,Vector3(.006,.0007,.0013),"shadow_steel",0.,Basis(Vector3.UP,.27*side))
		for y in [-.010,-.005]:
			c.loop(n,h+Vector3.UP*y,Vector2(.0176,.0176),Vector2(.0012,.0011),"steel",14,5)
	# Mottled limescale at the base and one drop near the underside.
	for j in 17:
		var a:=float(j)*.41+.207*sin(float(j))
		var b:=Basis(Vector3.UP,a)
		var w:=.0026+.0013*cos(.6*j)
		c.egg(n,tap+b*Vector3(0,.0027,.032),Vector3(w,.0007,.0038),"chalk",6,4,b)
	c.egg(n,tap+Vector3(.026,.117,.201),Vector3(.002,.003,.0022),"water",8,5)
	for j in 4:
		c.loop(n,tap+Vector3(.028,.129+.0029*j,.198),Vector2(.01344,.01344),Vector2(.00041,.00048),"nickel",16,5)

func _tea_stove(p:Vector3):
	# Darkened rolled edge and small chips where red glaze meets the
	# enamel. They wrap along the kettle rather than floating in a plane.
	c.loop(n,p+Vector3.UP*.147,Vector2(.074,.074),Vector2(.0016,.00132),"steel",34,6)
	c.loop(n,p+Vector3.UP*.0113,Vector2(.0998,.0998),Vector2(.0011,.00106),"patina",34,5)
	for i in 12:
		var angle:float=-1.24+.19*i+.17*sin(4.85*i)
		var turn:=Basis(Vector3.UP,angle)
		var r:=.0015+.001*sin(i*1.42)
		var h:=.062 if i%2 else .0814
		var edge:=.1095 if i%2 else .1097
		c.egg(n,p+turn*Vector3(0,h,edge),Vector3(r,r*.41,.00032),
			"worn_enamel" if i%3 else "patina",6,4,turn*Basis(Vector3.BACK,.4*cos(float(i))))
	for i in 8:
		var tick:=Basis(Vector3.UP,.318*i-1.31)
		c.egg(n,p+tick*Vector3(0,.148,.0739),Vector3(.0023,.0011,.00085),
			"brushed" if i%2 else "bone",6,4,tick)
	# The repeated notch and cross-head are moulded into the Bakelite.
	for i in 7:
		var angle:=PI*(.343+.052*i)
		var ctr:=p+Basis(Vector3.UP,.34)*Vector3(.113*cos(angle),.098+.169*sin(angle),0)
		var axis:=Basis(Vector3.UP,.34)*Vector3(-.113*sin(angle),.169*cos(angle),0).normalized()
		var tang:=axis.cross(Vector3.BACK).normalized()
		var rot:=Basis(tang,axis,tang.cross(axis))
		c.loop(n,ctr,Vector2(.0139,.0139),Vector2(.00074,.00069),"black",14,5,rot)
