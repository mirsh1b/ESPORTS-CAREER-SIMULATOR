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
	var top:=Vector3(0,.733,.348)
	d.box(top,Vector3(1.72,.044,.696),"volt_carbon",Color.WHITE,.006)
	d.collider("BattleDesk",top,Vector3(1.72,.044,.696))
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
	var mat:=Vector3(-.065,.757,.441)
	d.box(mat,Vector3(1.012,.0036,.476),"rubber",Color("9593a1"),.0016)
	d.panel(mat+U*.00192,R*1.012,F*.476,"volt_mat")
	d.shade(Vector3(.303,.7591,.531),.113,.155,.54,true)
	d.shade(Vector3(-.506,.75912,.509),.11,.11,.62,true)
	d.shade(Vector3(0,.7556,.128),.25,.182,.55)
	d.box(Vector3(0,1.24,.013),Vector3(1.84,2.48,.025),"case_powder",PEARL,.005)
	d.panel(Vector3(0,1.24,.027),R*1.84,-U*2.48,"volt_wall")
	_lighting(d)
	_gallery(d)
	var mount:=Node3D.new()
	mount.name="VoltHonors"
	mount.transform=d._place
	d.root.add_child(mount)
	for i in 192:d.rng.randf()

static func _lighting(d) -> void:
	var glow:=Node3D.new()
	glow.name="EdgeLights"
	d.root.add_child(glow)
	d.moving_parts.EdgeLights=glow
	for i in 48:
		var tint:=BLUE.lerp(Color("ee8dff"),i/47.)
		for y:float in [.084,.761]:
			d.box(Vector3((i-23.5)*.035,y,.036),Vector3(.035,.005,.006),"edge_rgb",tint)
	for s:float in [-1.,1.]:
		var lamp:=OmniLight3D.new()
		lamp.position=d._place*Vector3(.56*s,.836,.188)
		lamp.light_color=BLUE if s<0. else Color("de85ff")
		lamp.light_energy=.33
		lamp.light_specular=.19
		lamp.omni_range=.83
		glow.add_child(lamp)
	var under:=OmniLight3D.new()
	under.position=d._place*Vector3(0,.34,.26)
	under.light_color=IRIS
	under.light_energy=.36
	under.omni_range=1.12
	d.root.add_child(under)
	d.moving_parts.Underlight=under
	# Keep the prints and shelf readable above the monitor's pool of light.
	var wash:=OmniLight3D.new()
	wash.position=d._place*Vector3(.0,2.035,.61)-under.position
	wash.light_color=Color("fce5ff")
	wash.light_energy=.55
	wash.light_specular=.14
	wash.omni_range=1.38
	wash.omni_attenuation=.72
	under.add_child(wash)

static func _gallery(d) -> void:
	for i in 3:
		var p:=Vector3(-.66+i*.336,2.095,.043)
		d.box(p,Vector3(.289,.432,.026),"case_powder",PEARL,.004)
		d.panel(p+F*.0132,R*.271,-U*.411,"eclipse_prints",Color.WHITE,Rect2((i+.005)/3.,.004,.33,.992))
	d.box(Vector3(-.316,1.533,.134),Vector3(1.076,.03,.214),"case_powder",PEARL,.004)
	d.box(Vector3(-.316,1.517,.123),Vector3(.975,.003,.014),LED,Color("ffe2c9"))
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
	d.box(Vector3(.575,2.12,.128),Vector3(.58,.029,.202),"case_powder",PEARL,.005)
	d.box(Vector3(.575,2.104,.146),Vector3(.506,.004,.013),LED,Color("ffe6d2"))
	_vine(d,Vector3(.358,2.135,.145),.625)
	_vine(d,Vector3(-.809,1.548,.147),.47)
	d._moving_begin("Headsets")
	d.box(Vector3(.593,1.759,.045),Vector3(.47,.517,.028),"case_powder",PEARL,.005)
	for i in 15:
		for j in 16:
			d.box(Vector3(.383+i*.03,1.533+j*.03,.0595),Vector3(.005,.005,.001),"rubber",EDGE)
	for x:float in [.49,.693]:
		var p:=Vector3(x,1.74,.153)
		d.cylinder(p+U*.113-F*.098,p+U*.113+F*.036,.009,"metal",EDGE,12)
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
	d._moving_end()

static func _vine(d,p:Vector3,length:float) -> void:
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
	var knob:=Vector3(-.508,.76,.509)
	d.cylinder(knob,knob+U*.007,.036,"metal",BLACK,40)
	d.ring(knob+U*.007,U,.030,.002,LED,IRIS,40,7)
	d.cylinder(knob+U*.006,knob+U*.034,.026,"volt_metal",Color("848789"),40)
	d.ring(knob+U*.034,U,.025,.001,"metal",Color("acaeb0"),40,6)
	for i in 44:
		var p:=knob+.026*(R*cos(TAU*i/44.)+F*sin(TAU*i/44.))
		d.cylinder(p+U*.009,p+U*.032,.00075,"metal",BLACK,5)
	d.box(knob+Vector3(0,.034,-.018),Vector3(.002,.001,.012),"enamel",IRIS)
