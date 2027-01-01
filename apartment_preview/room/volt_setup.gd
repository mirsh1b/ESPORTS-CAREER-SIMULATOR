extends RefCounted

const R:=Vector3.RIGHT
const U:=Vector3.UP
const F:=Vector3.BACK
const BLACK:=Color("17181b")
const EDGE:=Color("37383b")
const IRIS:=Color("c397ff")
const BLUE:=Color("72bcff")
const PEARL:=Color("eff0f8")
const LED:="setup_rgb"

static func desk(d) -> void:
	d._desk_art_begin("04")
	var top:=Vector3(0,.733,.348)
	d.box(top,Vector3(1.72,.044,.696),"volt_carbon",Color.WHITE,.006)
	d.collider("BattleDesk",top,Vector3(1.72,.044,.696))
	d._desk_art_pause()
	var badge:=Vector3(.0,.733,.696)
	d.box(badge,Vector3(.213,.030,.003),"eclipse_alloy",Color("a7a5b1"),.0014)
	d.box(badge+F*.0016,Vector3(.207,.026,.0015),"eclipse_alloy",Color("33343c"),.00065)
	for s:float in [-1.,1.]:
		d.box(badge+Vector3(s*.091,0,.0025),Vector3(.011,.001,.001),"metal",PEARL)
	var signature:Marker3D=d.marker("EclipseDeskName",badge+F*.0028)
	signature.basis=d._place.basis
	d._desk_art_resume()
	for s:float in [-1.,1.]:
		var x:=s*.716
		for z:float in [.115,.608]:
			d.box(Vector3(x,.36,z),Vector3(.048,.708,.048),"case_powder",BLACK,.003)
			d.box(Vector3(x,.007,z),Vector3(.049,.014,.049),"rubber",EDGE,.003)
			d.collider("GamingLeg",Vector3(x,.36,z),Vector3(.048,.72,.048))
		d.box(Vector3(x,.69,.36),Vector3(.05,.042,.59),"metal",BLACK,.004)
	if not d.top_case:
		d.box(Vector3(.566,.05,.334),Vector3(.25,.029,.525),"case_powder",BLACK,.004)
		d.collider("PCCradle",Vector3(.566,.05,.334),Vector3(.25,.029,.525))
	d.box(Vector3(0,.657,.09),Vector3(1.34,.107,.116),"metal",BLACK,.005)
	d._desk_art_pause()
	_mat(d)
	d.shade(Vector3(.303,.7591,.531),.113,.155,.54,true)
	d.shade(Vector3(0,.7556,.128),.25,.182,.55)
	d._desk_art_resume()
	d.box(Vector3(0,1.24,.013),Vector3(1.84,2.48,.025),"case_powder",PEARL,.005)
	d._desk_art_finish()
	d.panel(Vector3(0,1.24,.027),R*1.84,-U*2.48,"volt_wall")
	_inlay(d)
	_lighting(d)
	_gallery(d)
	var mount:=Node3D.new()
	mount.name="VoltHonors"
	mount.transform=d._place
	d.root.add_child(mount)
	for i in 192:d.rng.randf()

# Recessed edge in two pieces, leaving the player's nameplate unobstructed.
# Each half of the backlit eclipse shares the corresponding RGB channel.
static func _inlay(d) -> void:
	for s:float in [-1.,1.]:
		var tint:=BLUE if s<0. else IRIS
		var lip:=Vector3(s*.474,.733,.696)
		d.box(lip,Vector3(.687,.008,.0018),"eclipse_alloy",EDGE,.0008)
		d.box(lip+F*.001,Vector3(.681,.003,.001),LED,tint)
		for i in 3:
			d.box(lip+Vector3(s*(.352+i*.008),0,.0007),Vector3(.003,.008,.002),"eclipse_alloy",EDGE,.0006)
		var arc:=PackedVector3Array()
		for i in 49:
			var a:=PI*i/48.
			arc.append(Vector3(s*.343*sin(a),1.134+.343*cos(a),.038))
		d.tube(arc,.009,"eclipse_alloy",Color("827b91"),10)
		for j in arc.size():arc[j]+=F*.006
		d.tube(arc,.005,LED,tint,8)
		for j in arc.size():arc[j]+=F*.004
		d.tube(arc,.0016,"edge_rgb",PEARL,6)
		# Fluted end pieces are behind the monitor arms and below the gallery.
		for i in 14:
			var x:=s*(.576+i*.024)
			d.box(Vector3(x,1.135,.035),Vector3(.018,.73,.015),"eclipse_alloy",Color("bab9ca"),.003)

static func _lighting(d) -> void:
	var glow:=Node3D.new()
	glow.name="EdgeLights"
	d.root.add_child(glow)
	d.moving_parts.EdgeLights=glow
	d.mats.finish_material("edge_rgb").set_shader_parameter("diffuser",true)
	# Back rail, underside diffuser and recessed plinth. Emitters face the wall.
	d.box(Vector3(0,.756,.038),Vector3(1.645,.004,.012),"case_powder",PEARL,.001)
	d.box(Vector3(0,.71,.206),Vector3(1.645,.006,.017),"metal",EDGE,.001)
	for i in 40:
		var tint:=BLUE.lerp(Color("da9df9"),i/39.)
		var x:=(i-19.5)*.041
		d.box(Vector3(x,.758,.038),Vector3(.041,.003,.006),"edge_rgb",tint)
		d.box(Vector3(x,.706,.206),Vector3(.041,.004,.013),LED,tint)
		d.box(Vector3(x,.082,.038),Vector3(.041,.003,.005),LED,tint)
	d.box(Vector3(0,.071,.0355),Vector3(1.65,.020,.019),"case_powder",PEARL,.002)
	for side:float in [-1.,1.]:
		var lamp:=OmniLight3D.new()
		lamp.position=d._place*Vector3(.48*side,.803,.096)
		lamp.light_color=BLUE if side<0. else Color("ce89f8")
		lamp.light_energy=.069
		lamp.light_size=.072
		lamp.light_specular=.08
		lamp.omni_range=.55
		lamp.omni_attenuation=.9
		glow.add_child(lamp)
	var under:=SpotLight3D.new()
	var source:Vector3=d._place*Vector3(0,.693,.205)
	var target:Vector3=d._place*Vector3(0,0,.07)
	under.transform=Transform3D(Basis.looking_at(target-source,Vector3.BACK),source)
	under.light_color=IRIS
	under.light_energy=.34
	under.light_specular=.06
	under.spot_angle=68.
	under.spot_range=1.12
	under.spot_attenuation=.72
	d.root.add_child(under)
	d.moving_parts.Underlight=under
	# Warm indirect spill from the upper shelf shares the lamp switch.
	var wash:=OmniLight3D.new()
	wash.position=d._place*Vector3(-.26,1.801,.338)
	wash.light_color=Color("fff1e9")
	wash.light_energy=.38
	wash.light_specular=.08
	wash.light_size=.19
	wash.omni_range=1.14
	wash.omni_attenuation=.55
	d.root.add_child(wash)
	d.moving_parts.ShelfLight=wash

static func _gallery(d) -> void:
	for i in 3:
		var p:=Vector3(-.66+i*.336,2.095,.0395)
		d.box(p,Vector3(.289,.432,.026),"case_powder",PEARL,.004)
		d.panel(p+F*.0132,R*.271,-U*.411,"eclipse_prints",Color.WHITE,Rect2((i+.005)/3.,.004,.33,.992))
	d.box(Vector3(-.316,1.533,.134),Vector3(1.076,.03,.214),"case_powder",PEARL,.004)
	d.box(Vector3(-.316,1.549,.105),Vector3(.96,.002,.013),"bulb",Color("ffe1c1"))
	d.box(Vector3(-.316,1.517,.123),Vector3(.975,.003,.014),"bulb",Color("ffe2c9"))
	d._moving_begin("Blades")
	for x:float in [-.516,-.125]:
		d.box(Vector3(x,1.553,.139),Vector3(.093,.01,.095),"metal",BLACK,.004)
		d.box(Vector3(x,1.624,.105),Vector3(.016,.145,.02),"metal",BLACK,.003)
		for y:float in [1.587,1.692]:
			d.tube([Vector3(x,y,.105),Vector3(x,y,.174),Vector3(x,y+.025,.182)],.007,"metal",BLACK,8,3)
	for i in 2:
		var p:=Vector3(-.32,1.61+i*.105,.15)
		var dir:=R if i==0 else -R
		var guard:=p+dir*.193
		d.tube([p-dir*.424+U*.017,p-dir*.233,p,guard],.016,"case_powder",BLACK if i==0 else PEARL,16,6)
		d.cylinder(guard,guard+dir*.007,.04,"metal",Color("ba9974"),24)
		d.cylinder(guard+dir*.007,guard+dir*.226,.014,"rubber",PEARL,18)
		for j in 17:
			d.ring(guard+dir*(.016+.012*j),dir,.014,.0016,"enamel",Color("afa9b1"),12,4)
	d._moving_end()
	d.box(Vector3(.575,2.12,.1275),Vector3(.58,.029,.202),"case_powder",PEARL,.005)
	d.box(Vector3(.575,2.104,.146),Vector3(.506,.004,.013),"bulb",Color("ffe6d2"))
	_vine(d,Vector3(.358,2.1345,.145),.625)
	_vine(d,Vector3(-.809,1.548,.147),.47)
	d._moving_begin("Headsets")
	d.box(Vector3(.593,1.759,.041),Vector3(.47,.517,.028),"case_powder",PEARL,.005)
	for i in 15:
		for j in 16:
			d.box(Vector3(.383+i*.03,1.533+j*.03,.0555),Vector3(.005,.005,.001),"rubber",EDGE)
	for x:float in [.48,.706]:
		var p:=Vector3(x,1.74,.153)
		var pin:=p+U*.109
		d.cylinder(pin-F*.105,pin+F*.026,.009,"metal",EDGE,16)
		d.cylinder(pin+F*.022,pin+F*.032,.017,"metal",Color("adb0bc"),20)
		d.cylinder(pin+F*.032,pin+F*.033,.008,"rubber",EDGE,16)
		_gallery_headset(d,p)
	d._moving_end()

static func _vine(d,p:Vector3,length:float) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("vine_long" if length>.6 else "vine_short",p)],Callable(_native_vine).bind(d,p,length))

static func _native_vine(d,p:Vector3,length:float) -> void:
	d.cylinder(p,p+U*.089,.047,"case_powder",PEARL,18)
	for i in 3:
		var stem:=PackedVector3Array([p+U*.09,p+U*.115+F*.076])
		for j in 16:
			var pos:=p+Vector3(.022*(i-1)+.016*sin(j*.8+i),.085-j*length*(1.-i*.17)/15.,.11+.008*cos(j+i))
			stem.append(pos)
			var angle:=j*2.4+i
			var axis:=Basis(U,angle)*Basis(F,-.66)
			d.ellipsoid(pos+axis.x*.02,Vector3(.032,.006,.014),"enamel",Color("30543b").lightened(.047*cos(angle)),8,5,axis)
		d.tube(stem,.0026,"rubber",Color("293f2d"),5,2)

static func accessories(d) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("remote_volt",Vector3(-.406,.759,.523),Basis(U,-.19))],Callable(_native_accessories).bind(d),[LED])

static func _native_accessories(d) -> void:
	# Handheld remote, sitting on the mat to the left of the keyboard.
	var base:=Vector3(-.406,.759,.523)
	d.shade(base+U*.0004,.099,.156,.66,true)
	d.push(base,Basis(U,-.19))
	d.box(U*.005,Vector3(.069,.010,.125),"rubber",BLACK,.005)
	d.box(U*.011,Vector3(.068,.008,.124),"eclipse_alloy",Color("a3a6bc"),.0038)
	d.box(U*.015,Vector3(.065,.005,.121),"case_powder",Color("212331"),.0024)
	var key:=U*.0175+F*.013
	d.ring(key,U,.023,.0012,"eclipse_alloy",Color("c4cada"),40,6)
	d.cylinder(key,key+U*.001,.022,"rubber",BLACK,40)
	d._moving_begin("RGBButton")
	d.cylinder(key,key+U*.0065,.020,"case_powder",Color("48495b"),40)
	var symbol:=key+U*.0068
	var arc:=PackedVector3Array()
	for i in 29:
		var a:=lerpf(.52,TAU-.52,i/28.)
		arc.append(symbol+(R*sin(a)-F*cos(a))*.009)
	d.tube(arc,.001,"enamel",PEARL,6)
	d.tube([symbol-F*.011,symbol-F*.001],.001,"enamel",PEARL,6)
	d._moving_end()
	for i in 15:
		var tint:=BLUE.lerp(Color("f099ed"),i/14.)
		d.box(Vector3((i-7)*.003,.0179,-.033),Vector3(.003,.001,.005),LED,tint)
	for i in 3:
		d.box(Vector3(0,.0176,.043+i*.003),Vector3(.027,.0009,.001),"rubber",EDGE)
	var remote:=preload("res://apartment_preview/room/rgb_remote.gd").new()
	remote.name="RGBRemote"
	remote.position=d._place*symbol
	remote.button=d.moving_parts.RGBButton
	d.root.add_child(remote)
	d.moving_parts.RGBRemote=remote
	d.pop()

static func _mat(d) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("mat_volt",Vector3(-.065,.757,.441))],Callable(_native_mat).bind(d),["volt_mat"])

static func _native_mat(d) -> void:
	var mat:=Vector3(-.065,.757,.441)
	d.box(mat,Vector3(1.012,.0036,.476),"rubber",Color("9593a1"),.0016)
	d.panel(mat+U*.00192,R*1.012,F*.476,"volt_mat")


static func _gallery_headset(d,p:Vector3) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("headset_gallery",p)],Callable(_native_gallery_headset).bind(d,p))

static func _native_gallery_headset(d,p:Vector3) -> void:
	var arc:=PackedVector3Array()
	for j in 25:
		var a:=PI*j/24.
		arc.append(p+R*cos(a)*.078+U*sin(a)*.13)
	d.tube(arc,.012,"rubber",BLACK,10)
	for side:float in [-1.,1.]:
		var cup:=p+R*side*.072
		d.ellipsoid(cup,Vector3(.025,.056,.046),"seat_nappa",BLACK,18,12)
		d.cylinder(cup+R*side*.018,cup+R*side*.031,.037,"metal",EDGE,24)
		d.ring(cup+R*side*.032,R,.029,.0016,"metal",Color("9292a4"),20,5)
