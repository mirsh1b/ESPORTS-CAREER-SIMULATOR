extends RefCounted
## Combined bathroom, 1.52 x 2.26 m. Deliberately sized around a short
## cast-iron tub and a compact 47 cm wall basin. No duplicate floor plane
## under the entrance: the hall and the bath share a physics slab.

const Batch := preload("res://apartment_preview/shell/batch.gd")
const Patina := preload("res://apartment_preview/shell/bath_patina.gd")
const U := Vector3.UP
const R := Vector3.RIGHT
const D := Vector3.BACK

var g: Batch

func build(batch: Batch) -> void:
	g = batch
	g.begin("Washroom")
	_tub()
	_shower()
	_wc()
	_laundry()
	_basin()
	_services()
	Patina.new().build(g)
	g.flush()

func _tub() -> void:
	var c := Vector3(6.036,0,5.13)
	# One continuous profile from the painted outside, over the rounded
	# lip to the recessed inside. The bottom is shallowly dished to the drain.
	g.rim(c,[
		Vector4(1.11,.40,.104,.18),Vector4(1.24,.49,.131,.17),
		Vector4(1.30,.532,.184,.153),Vector4(1.419,.624,.472,.086),
		Vector4(1.443,.644,.519,.074),Vector4(1.469,.666,.532,.048),
		Vector4(1.481,.686,.540,.032),Vector4(1.490,.690,.566,.027),
		Vector4(1.482,.685,.575,.030),Vector4(1.464,.676,.580,.033),
		Vector4(1.373,.583,.580,.113),Vector4(1.338,.562,.577,.122),
		Vector4(1.312,.541,.564,.129),Vector4(1.299,.530,.549,.132),
		Vector4(1.182,.480,.278,.165),Vector4(1.151,.460,.235,.166),
		Vector4(1.108,.436,.213,.161),Vector4(1.041,.409,.198,.155),
		Vector4(.965,.340,.193,.133),Vector4(.912,.277,.192,.105),
		Vector4(.30,.105,.191,.03),Vector4(.002,.001,.191,.0001)
	],"porcelain",8)
	g.collision(c+U*.292,Vector3(1.5,.584,.714),Basis.IDENTITY,"Tub")
	# Sealed perimeter at the adjoining walls and two original support feet.
	g.box(c+D*.359+U*.559,Vector3(1.483,.039,.028),"enamel")
	for sx: float in [-1.,1.]:
		g.box(c+R*sx*.751+U*.558,Vector3(.020,.039,.736),"enamel")
		g.box(c+R*sx*.448+U*.087,Vector3(.09,.166,.406),"steel_old")
	g.tube(c+R*.381+U*.192,c+R*.381+U*.196,.038,"chrome",20)
	g.tube(c+R*.381+U*.196,c+R*.381+U*.197,.027,"steel_old",20)
	for i in 7:
		var bore := c+Vector3(.381+cos(TAU*i/7.)*.016,.1971,sin(TAU*i/7.)*.016)
		g.tube(bore,bore+U*.001,.0035,"ebony",6)
	g.tube(c+R*.602+U*.434,c+R*.650+U*.434,.037,"chrome",18)
	g.tube(c+R*.600+U*.434,c+R*.605+U*.434,.025,"steel_old",18)
	g.line([c+R*.601+U*.425,c+R*.580+U*.37,c+R*.542+U*.309,
		c+R*.487+U*.235,c+R*.442+U*.200],.0019,"brass_worn",6)
	g.tube(c+R*.445+U*.193,c+R*.445+U*.211,.019,"rubber",16,.015)

	# Ceramic bath skirt, recessed plinth, access louvre and missing screw.
	g.box(c+Vector3(0,.298,-.285),Vector3(1.466,.458,.046),"tiles_wall")
	g.box(c+Vector3(0,.066,-.259),Vector3(1.465,.122,.047),"jade")
	g.box(c+Vector3(0,.506,-.309),Vector3(1.466,.014,.017),"ceramic")
	g.feather(c+Vector3(-.72,.52,-.310),c+Vector3(.72,.52,-.310),-U*.116,.45)
	g.feather(c+Vector3(-.72,.001,-.280),c+Vector3(.72,.001,-.280),-D*.143,.49)
	var vent := c+Vector3(.463,.304,-.313)
	g.rounded_box(vent,Vector3(.313,.232,.023),.008,"ivory")
	g.box(vent-D*.012,Vector3(.277,.197,.007),"iron")
	for i in 10:
		g.box(vent+Vector3(0,.090-i*.020,-.020),Vector3(.276,.015,.013),
			"enamel",Basis(R,.44))
	for offset in [Vector3(-.146,.102,0),Vector3(-.146,-.102,0),Vector3(.146,-.102,0)]:
		g.tube(vent+offset-D*.011,vent+offset-D*.014,.0038,"steel_old",8)
	g.tube(vent+Vector3(.146,.102,-.011),vent+Vector3(.146,.102,-.014),.0032,"cocoa",8)
	# The rear caulk has darkened, most visibly in the two corners.
	g.feather(c+Vector3(-.74,.581,.367),c+Vector3(.74,.581,.367),-D*.053,.29)
	g.feather(c+Vector3(-.74,.581,.368),c+Vector3(.74,.581,.368),U*.099,.26)

func _tap(p: Vector3, color: String, diameter := 1.) -> void:
	# Finned white bakelite knobs with colored indicator inserts.
	g.tube(p,p+U*.028*diameter,.015*diameter,"chrome")
	g.tube(p+U*.025*diameter,p+U*.054*diameter,.026*diameter,"ivory",14,.028*diameter)
	for i in 7:
		var r := Vector3(cos(TAU*i/7.),0,sin(TAU*i/7.))*.026*diameter
		g.tube(p+r+U*.028*diameter,p+r+U*.051*diameter,.004*diameter,"enamel",6)
	g.tube(p+U*.053*diameter,p+U*.058*diameter,.019*diameter,"steel")
	g.tube(p+U*.058*diameter,p+U*.059*diameter,.014*diameter,color)
	g.tube(p+U*.059*diameter,p+U*.060*diameter,.006*diameter,"ivory",8)

func _shower() -> void:
	var c := Vector3(6.417,.947,5.401)
	if _blender_starter_shower(c):
		for sign_side:float in [-1.,1.]:g.spot(c+R*.087*sign_side+D*.097,R*.069,U*.069,.40)
		return
	for sign_side: float in [-1.,1.]:
		var f := c+R*.087*sign_side
		g.tube(f+D*.098,f+D*.068,.043,"chrome",20,.021)
		g.tube(f+D*.073,f,.016,"steel")
		g.tube(f+D*.028,f+D*.049,.022,"chrome",6)
		g.tube(f-U*.013,f+U*.025,.020,"chrome")
		_tap(f+U*.018,"cobalt" if sign_side < 0 else "carmine")
		g.spot(f+D*.097,R*.069,U*.069,.40)
	g.tube(c-R*.098,c+R*.098,.022,"chrome",16)
	g.tube(c+D*.015,c-D*.034,.028,"steel",16)
	g.tube(c-D*.031,c-D*.046,.016,"chrome",14)
	g.oval(c-D*.057,Vector3(.034,.030,.034),"steel")
	g.line([c-U*.012,c-U*.045,c-U*.062-R*.018-D*.007,
		c+Vector3(-.141,-.065,-.078),c+Vector3(-.215,-.064,-.105),
		c+Vector3(-.229,-.075,-.109),c+Vector3(-.233,-.098,-.111)],.012,"chrome",12)
	var spout := c+Vector3(-.233,-.098,-.111)
	g.tube(spout+U*.013,spout-U*.007,.016,"steel")
	g.tube(spout-U*.007,spout-U*.008,.012,"iron")
	g.tube(c-U*.022,c-U*.048,.017,"chrome",6)
	g.tube(c+U*.019,c+U*.049,.014,"chrome",7)

	var hose := Curve3D.new()
	hose.bake_interval = .019
	hose.add_point(c+U*.04,Vector3.ZERO,Vector3(0,.108,0))
	hose.add_point(c+Vector3(-.157,.006,-.091),Vector3(.043,.124,.006),Vector3(-.033,-.126,-.007))
	hose.add_point(c+Vector3(-.221,-.205,-.128),Vector3(.062,0,.005),Vector3(-.095,0,-.01))
	hose.add_point(c+Vector3(-.342,.228,-.092),Vector3(.019,-.260,-.009),Vector3(-.014,.199,.002))
	hose.add_point(c+Vector3(-.305,.649,-.002),Vector3(.001,-.086,.034),Vector3(.002,.095,-.026))
	hose.add_point(c+Vector3(-.311,.789,-.039),Vector3(.003,-.098,.013),Vector3.ZERO)
	g.line(hose.get_baked_points(),.009,"steel",9)
	# Crimp rings at both ends, larger rubber gasket up top.
	for h in [0.,.012,.024,.036]:
		g.tube(c+U*(.036+h),c+U*(.043+h),.011,"chrome",9)
	var holder := c+Vector3(-.310,.817,-.044)
	g.tube(holder+D*.136,holder+D*.089,.036,"chrome",18,.021)
	g.tube(holder+D*.098,holder,.015,"chrome")
	g.tube(holder-U*.038,holder+U*.034,.021,"ivory")
	g.tube(holder-U*.049,holder+U*.021,.014,"steel",12,.016)
	var neck := holder+Vector3(0,.15,-.027)
	g.tube(holder+U*.012,neck,.014,"chrome",16,.021)
	var axis := Vector3(0,-.57,-.82).normalized()
	var y2 := Vector3(0,.82,-.57).normalized()
	var flower := neck+axis*.059
	g.tube(neck,flower,.020,"chrome",28,.058)
	g.tube(flower,flower+axis*.014,.058,"chrome",28)
	g.tube(flower+axis*.014,flower+axis*.016,.052,"steel_old",28)
	for i in 18:
		var bore := flower+axis*.0161+(R*cos(TAU*i/18.)+y2*sin(TAU*i/18.))*.040
		g.tube(bore,bore+axis*.002,.0028,"rubber",5)
	for i in 9:
		var bore := flower+axis*.0161+(R*cos(TAU*i/9.)+y2*sin(TAU*i/9.))*.022
		g.tube(bore,bore+axis*.002,.0028,"rubber",5)
	g.tube(flower+axis*.016,flower+axis*.019,.005,"chrome",9)

func _blender_starter_shower(at:Vector3) -> bool:
	const path := "res://apartment_preview/assets/photoreal/fixtures/starter_bath_shower.glb"
	if not ResourceLoader.exists(path,"PackedScene"):return false
	var packed:=ResourceLoader.load(path,"PackedScene") as PackedScene
	if packed==null:return false
	var visual:=packed.instantiate() as Node3D
	if visual==null:return false
	for required in ["StarterShowerMixerBody","StarterShowerBathSpout","StarterShowerFlexibleHose","StarterShowerHolderRosette","StarterShowerHandsetGrip","StarterShowerSprayFace","StarterShowerNozzleArray"]:
		if visual.find_child(required,true,false)==null:
			visual.free();return false
	visual.name="StarterBathShowerVisual"
	visual.position=at
	for item:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		var material:=item.get_active_material(0)
		if material==null:continue
		for key in ["chrome","steel","ivory","rubber","cobalt","carmine"]:
			if String(material.resource_name).begins_with("StarterShower_"+key):
				item.material_override=g.materials["steel_old" if key=="steel" else key]
				break
	g._zone.add_child(visual)
	return true

func _wc() -> void:
	var c := Vector3(6.373,0,4.173)
	g.collision(c+Vector3(.063,.21,0),Vector3(.681,.424,.378),Basis.IDENTITY,"WC")
	g.collision(c+Vector3(.31,.606,0),Vector3(.181,.412,.397),Basis.IDENTITY,"Cistern")
	g.spot(c+U*.001,R*.390,D*.268,.64)
	var tank := c+R*.317
	if not _blender_starter_wc(c):
		g.rim(c,[
			Vector4(.366,.258,.003,.109), Vector4(.374,.251,.023,.118),
			Vector4(.340,.230,.052,.109), Vector4(.267,.178,.121,.083),
			Vector4(.251,.171,.172,.078), Vector4(.279,.210,.228,.102),
			Vector4(.360,.280,.259,.139), Vector4(.460,.334,.298,.164),
			Vector4(.488,.357,.340,.17), Vector4(.500,.367,.370,.179),
			Vector4(.504,.370,.380,.177), Vector4(.495,.362,.392,.177),
			Vector4(.462,.332,.394,.156), Vector4(.371,.247,.392,.123),
			Vector4(.356,.235,.386,.117), Vector4(.307,.198,.327,.099),
			Vector4(.246,.149,.252,.070), Vector4(.147,.094,.238,.041),
			Vector4(.002,.002,.237,.0003)
		],"porcelain",7)
		g.box(c+Vector3(.214,.298,0),Vector3(.29,.144,.146),"porcelain")
		for sz: float in [-1.,1.]:
			var mount := c+Vector3(.157,.4,.090*sz)
			g.box(mount,Vector3(.038,.023,.027),"steel")
			g.tube(mount-D*.022+U*.016,mount+D*.022+U*.016,.010,"chrome")
			g.tube(c+Vector3(.04,.023,.11*sz),c+Vector3(.04,.035,.11*sz),.008,"brass_worn",6)
		g.rim(c-R*.016,[
			Vector4(.469,.351,.398,.171),Vector4(.476,.354,.403,.173),
			Vector4(.475,.354,.416,.173),Vector4(.454,.34,.422,.165),
			Vector4(.322,.224,.421,.111),Vector4(.317,.223,.410,.11),
			Vector4(.329,.226,.399,.113),Vector4(.467,.350,.398,.170)
		],"ivory",7)
		g.rim(c-R*.016,[
			Vector4(.464,.341,.425,.169),Vector4(.48,.359,.427,.178),
			Vector4(.483,.362,.433,.179),Vector4(.469,.350,.441,.172),
			Vector4(.43,.312,.447,.151),Vector4(.188,.164,.452,.081),
			Vector4(.002,.002,.453,.0005)
		],"enamel",8)
		# Wall-mounted cistern and mechanical pull knob.
		g.rim(tank,[
			Vector4(.113,.292,.386,.037), Vector4(.141,.344,.404,.048),
			Vector4(.158,.363,.443,.041), Vector4(.177,.387,.756,.035),
			Vector4(.176,.386,.776,.038)
		],"porcelain",5)
		g.rounded_box(tank+U*.791,Vector3(.193,.396*.09,.406),.015,"enamel")
		g.tube(tank+U*.810,tank+U*.813,.026,"steel",16)
		g.tube(tank+U*.810,tank+U*.842,.007,"chrome")
		g.oval(tank+U*.842,Vector3(.029,.020,.029),"ivory")
	g.tube(c+Vector3(.063,.160,0),c+Vector3(.268,.160,0),.049,"enamel",16)
	g.tube(c+Vector3(.267,.161,0),c+Vector3(.390,.161,0),.057,"steel_old",16)
	g.tube(c+Vector3(.384,.161,0),c+Vector3(.43,.161,0),.067,"steel_old",16)
	g.line([tank+Vector3(0,.460,-.16),tank+Vector3(0,.421,-.237),
		tank+Vector3(.028,.293,-.247),tank+Vector3(.029,.288,-.406)],.010,"paint")
	g.tube(tank+Vector3(.029,.257,-.403),tank+Vector3(.029,.34,-.403),.014,"brass_worn")
	g.tube(tank+Vector3(.029,.339,-.403),tank+Vector3(.029,.347,-.403),.020,"cobalt")

	# Feed elbow into the wall, sealed behind the cistern instead of a
	# stopcock stranded in mid-air at the end of the supply hose.
	var valve:=tank+Vector3(.029,.278,-.403)
	g.tube(valve,valve+R*.081,.010,"radiator",12)
	g.tube(valve+R*.020,valve+R*.041,.016,"brass_worn",6)
	g.tube(valve+R*.060,valve+R*.075,.019,"steel_old",8)
	g.tube(valve+R*.074,valve+R*.083,.028,"steel",18,.035)
	g.tube(valve+R*.078,valve+R*.083,.036,"rust",16)
	g.tube(valve+U*.068,valve+U*.071,.0036,"chrome",8)
	g.spot(valve+R*.079,U*.071,D*.071,.43)

func _blender_starter_wc(at:Vector3) -> bool:
	const path := "res://apartment_preview/assets/photoreal/fixtures/starter_wc.glb"
	if not ResourceLoader.exists(path,"PackedScene"):return false
	var scene:=ResourceLoader.load(path,"PackedScene") as PackedScene
	if scene==null:return false
	var visual:=scene.instantiate() as Node3D
	if visual==null:return false
	for required in ["StarterWCCeramic","StarterWCSeat","StarterWCLid","StarterWCLidHinge","StarterWCWater","StarterWCTrap","StarterCisternShell","StarterCisternLid"]:
		if visual.find_child(required,true,false)==null:
			visual.free();return false
	visual.name="StarterWCVisual"
	visual.position=at
	for mesh:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		var name_key:=String(mesh.name)
		var palette_key:=""
		if name_key.begins_with("StarterWCCeramic") or name_key.begins_with("StarterWCRearShelf") or name_key.begins_with("StarterCisternShell"):palette_key="porcelain"
		elif name_key.begins_with("StarterCisternLid"):palette_key="enamel"
		elif name_key.begins_with("StarterWCSeat") or name_key.begins_with("StarterWCLid") or name_key.begins_with("StarterWCHingeMount") or name_key.begins_with("StarterFloorAnchorCap") or name_key.begins_with("StarterFlushKnobCap"):palette_key="ivory"
		elif name_key.begins_with("StarterWCHingePin") or name_key.begins_with("StarterFlushKnobBase") or name_key.begins_with("StarterFlushKnobShaft"):palette_key="chrome"
		if not palette_key.is_empty():mesh.material_override=g.materials[palette_key]
	g._zone.add_child(visual)
	return true

func _laundry() -> void:
	# Small enamel utility shelf in the space already occupied by the cistern.
	# Everything on the shelf is static dressing, out of the walking path.
	var c:=Vector3(6.702,1.304,4.104)
	g.rounded_box(c-U*.009,Vector3(.183,.018,.713),.005,"ivory")
	g.collision(c+U*.073,Vector3(.186,.189,.713),Basis.IDENTITY,"Laundry")
	g.feather(c+R*.093-D*.357,c+R*.093+D*.357,-U*.086,.34)
	for signum:float in [-1.,1.]:
		var loc:=c+D*.285*signum
		g.box(loc+R*.081-U*.079,Vector3(.006,.148,.029),"steel_old")
		g.box(loc-R*.002-U*.020,Vector3(.172,.005,.028),"steel_old")
		g.bar(loc+R*.074-U*.136,loc-R*.064-U*.022,.021,.005,"enamel")
		g.tube(loc+R*.071-U*.146,loc+R*.076-U*.146,.005,"chrome",7)
		g.line([loc+R*.005+D*.063*signum,loc+R*.005+D*.063*signum+U*.028,
			loc-R*.076+D*.063*signum+U*.028,loc-R*.076+D*.063*signum],.003,"chrome",8)
	g.tube(c+Vector3(-.076,.028,-.348),c+Vector3(-.076,.028,.348),.003,"chrome",8)
	# Slightly different linen rolls: open cardboard cores, unglued end.
	for k in 2:
		var p:=c+Vector3(.008-.015*k,0,-.262+.125*k)
		var radius:=.0524-.005*k
		g.rim(p,[Vector4(.038,.038,.0004,.0189),
			Vector4(radius*2.,radius*2.,.001,radius-.0002),
			Vector4(radius*2.,radius*2.,.100,radius-.0002),
			Vector4(radius*1.93,radius*1.93,.103,radius*.963),
			Vector4(.039,.039,.103,.019)],"milk",6)
		g.tube(p+U*.001,p+U*.091,.019,"cocoa",14)
		g.rim(p,[Vector4(.038,.038,.101,.0185),Vector4(.038,.038,.009,.0185)],"wheat",5)
		g.spot(p+U*.0003,R*.077,D*.070,.49)
		if k:
			g.box(p-R*(radius+.0008)+U*.045-D*.013,Vector3(.002,.088,.048),"enamel",Basis(U,.10))
	var packet:=c+Vector3(-.013,.105,.023)
	var rot:=Basis(U,.063)
	g.rounded_box(packet,Vector3(.064,.207,.142),.004,"milk",rot)
	g.box(packet+rot*Vector3(.011,.104,0),Vector3(.038,.003,.138),"ivory",rot)
	g.box(packet+rot*Vector3(-.016,.107,0),Vector3(.031,.002,.138),"milk",rot*Basis(D,-.122))
	g.spot(packet-U*.1045,R*.059,D*.097,.42)
	var face:=packet-rot.x*.0326
	var mat:=StandardMaterial3D.new()
	mat.resource_name="finish/laundry"
	var path:="res://apartment_preview/shell/laundry.svg"
	if ResourceLoader.exists(path):
		mat.albedo_texture=load(path) as Texture2D
	else:
		var paper:=Image.load_from_file(path)
		if paper and not paper.is_empty():
			paper.generate_mipmaps()
			mat.albedo_texture=ImageTexture.create_from_image(paper)
	mat.roughness=.73
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	g.materials["laundry"]=mat
	var label:=g.surface("laundry")
	var x:=rot.z*.069
	var y:=U*.102
	label.quad(face-x+y,face+x+y,face+x-y,face-x-y,-rot.x)
	label.uv=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	# Plastic household liquid with ribs on a carmine childproof cap.
	var bottle:=c+Vector3(.002,.0,.201)
	g.rim(bottle,[
		Vector4(.071,.077,.001,.031),Vector4(.084,.093,.017,.041),
		Vector4(.082,.091,.156,.037),Vector4(.088,.098,.189,.039),
		Vector4(.081,.091,.216,.037),Vector4(.057,.062,.243,.027),
		Vector4(.031,.031,.257,.015),Vector4(.030,.030,.267,.014)
	],"mint",6)
	g.tube(bottle+U*.265,bottle+U*.271,.020,"ivory",15)
	g.tube(bottle+U*.270,bottle+U*.303,.0195,"carmine",19,.018)
	for j in 17:
		var r:=(D*sin(TAU*j/17.)+R*cos(TAU*j/17.))*.019
		g.tube(bottle+U*.274+r,bottle+U*.300+r*.96,.0011,"carmine",5)
	g.oval(bottle+Vector3(-.040,.102,0),Vector3(.010,.102,.056),"enamel")
	g.oval(bottle+Vector3(-.044,.105,0),Vector3(.004,.033,.031),"cobalt")
	g.tube(bottle+Vector3(-.047,.138,-.008),bottle+Vector3(-.047,.138,.008),.003,"carmine",10)
	g.spot(bottle+U*.0006,R*.069,D*.072,.44)
	# A little blue plastic cup holding two old wooden clothespins.
	var cup:=c+Vector3(-.009,.0,.293)
	g.rim(cup,[Vector4(.048,.048,.001,.023),Vector4(.069,.069,.083,.034),
		Vector4(.063,.063,.083,.031),Vector4(.046,.046,.006,.022)],"cobalt",6)
	g.tube(cup+U*.006,cup+U*.009,.020,"navy",10)
	for k in 2:
		var axis:=Basis(R,(-.13 if k==0 else .19))*Basis(D,-.124)
		var pin:=cup+Vector3(.002,.088,-.010+k*.026)
		for dir:float in [-1.,1.]:
			g.box(pin+axis.x*.0034*dir,Vector3(.006,.071,.011),"wheat",axis)
		g.tube(pin-axis.z*.006,pin+axis.z*.006,.0044,"steel",8)

func _basin() -> void:
	var c := Vector3(5.788,0,3.456)
	g.collision(c+Vector3(0,.765,-.035),Vector3(.485,.187,.360),Basis.IDENTITY,"Basin")
	g.rim(c,[
		Vector4(.099,.086,.63,.039),Vector4(.15,.128,.666,.052),
		Vector4(.276,.20,.689,.077),Vector4(.416,.265,.753,.089),
		Vector4(.461,.288,.804,.071),Vector4(.475,.299,.838,.065),
		Vector4(.468,.289,.846,.069),Vector4(.414,.243,.846,.097),
		Vector4(.399,.222,.837,.102),Vector4(.354,.202,.779,.098),
		Vector4(.251,.156,.736,.074),Vector4(.158,.118,.709,.057),
		Vector4(.086,.082,.703,.039),Vector4(.002,.002,.703,.0003)
	],"porcelain",7)
	g.rounded_box(c+Vector3(0,.813,-.162),Vector3(.473,.062,.105),.013,"porcelain")
	g.tube(c+U*.703,c+U*.710,.026,"chrome",16)
	g.tube(c+U*.710,c+U*.711,.016,"steel_old",16)
	g.tube(c+U*.632,c+U*.461,.019,"steel",12)
	g.tube(c+U*.516,c+U*.427,.039,"enamel",12)
	g.tube(c+U*.458,c+Vector3(0,.458,-.22),.021,"enamel")
	g.tube(c+Vector3(0,.458,-.216),c+Vector3(0,.458,-.20),.034,"steel")
	var f := c+Vector3(0,.856,-.148)
	g.rounded_box(f,Vector3(.185,.030,.041),.010,"steel")
	g.tube(f,f+U*.082,.017,"chrome")
	g.line([f+U*.077,f+U*.111,f+U*.124+D*.011,f+U*.13+D*.044,
		f+U*.13+D*.087,f+U*.124+D*.114,f+U*.109+D*.129,f+U*.086+D*.133],.012,"chrome",12)
	g.tube(f+U*.096+D*.133,f+U*.074+D*.133,.015,"chrome")
	for sx: float in [-1.,1.]:
		var p := c+Vector3(.076*sx,.846,-.148)
		_tap(p+U*.02,"cobalt" if sx > 0 else "carmine",.83)
		g.line([p,p-U*.189,p-U*.242+D*.012,p-U*.307-D*.013,p-U*.330-D*.070],.008,"steel",8)
		g.tube(p-U*.290,p-U*.275,.012,"brass_worn",6)
		g.box(c+Vector3(sx*.145,.734,-.132),Vector3(.024,.031,.173),"paint")
		g.bar(c+Vector3(sx*.145,.60,-.20),c+Vector3(sx*.145,.734,-.07),.016,.016,"paint")
	g.spot(c+Vector3(0,.0007,-.022),R*.345,D*.23,.37)
	g.feather(c+Vector3(-.235,.849,-.214),c+Vector3(.235,.849,-.214),U*.066,.20)

func _services() -> void:
	# The soil stack and stopcocks run in the north-east utility corner.
	for pair in [[6.698,.0495],[6.586,.016],[6.516,.014]]:
		var v := Vector3(pair[0],0,3.326)
		var r: float = pair[1]
		g.tube(v,v+U*2.50,r,"radiator",14)
		for y: float in [.012,.264,1.825,2.426]:
			g.tube(v+U*y,v+U*(y+.047),r*1.162,"jamb_dark",14)
		if r < .03:
			var valve := v+U*(.62 + (6.59-v.x)*2.12)
			g.tube(valve-U*.03,valve+U*.03,.027,"brass_worn",7)
			g.tube(valve,valve+D*.050,.009,"steel")
			g.tube(valve+D*.043,valve+D*.062,.031,"carmine" if r < .015 else "cobalt",9)
			g.tube(valve+D*.061,valve+D*.064,.006,"chrome",6)
	g.collision(Vector3(6.616,1.25,3.338),Vector3(.235,2.5,.123),Basis.IDENTITY,"Pipes")
	g.feather(Vector3(6.682,0,3.242),Vector3(6.682,2.5,3.242),-R*.190,.18)
	var vent := Vector3(6.779,2.203,4.031)
	g.rounded_box(vent,Vector3(.039,.215,.252),.014,"ivory")
	g.box(vent-R*.019,Vector3(.012,.172,.216),"ebony")
	for i in 9:
		g.box(vent+Vector3(-.031,.076-.019*i,0),Vector3(.018,.014,.214),"paint",Basis(D,.39))
	g.feather(vent+D*.124-U*.109+R*.019,vent-D*.124-U*.109+R*.019,-U*.051,.30)
	for sz: float in [-1.,1.]:
		g.tube(vent+D*sz*.116-R*.019,vent+D*sz*.116-R*.021,.004,"steel_old",8)

	# Bent wall-mounted heated towel rail with six unions.
	var heater := Curve3D.new()
	heater.bake_interval = .011
	for i in 5:
		var h := .732+.184*i
		var sz := 1. if i%2 == 0 else -1.
		var p := Vector3(5.375,h,4.612)
		heater.add_point(p-D*.082*sz,-U*.061 if i else Vector3.ZERO,D*.062*sz)
		heater.add_point(p+D*.082*sz,-D*.062*sz,U*.061 if i < 4 else Vector3.ZERO)
	g.line(heater.get_baked_points(),.014,"chrome",9)
	for a in [Vector3(5.375,.732,4.53),Vector3(5.375,1.468,4.694)]:
		g.tube(a,a-R*.093,.014,"chrome")
		g.tube(a-R*.093,a-R*.070,.028,"steel",14,.016)
		g.tube(a-R*.031,a-R*.018,.017,"brass_worn",6)
