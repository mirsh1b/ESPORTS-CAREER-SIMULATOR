extends RefCounted

const R:=Vector3.RIGHT
const U:=Vector3.UP
const F:=Vector3.BACK
const BLACK:=Color("17181b")
const EDGE:=Color("37383b")
const LIME:=Color("ceff07")
const LED:="setup_rgb"

static func desk(d) -> void:
	# Leave the top plane and both hand targets fixed for every combination of purchases.
	d.box(Vector3(0,.733,.348),Vector3(1.72,.044,.696),"volt_carbon",Color.WHITE,.009)
	d.collider("BattleDesk",Vector3(0,.733,.348),Vector3(1.72,.044,.696))
	d.box(Vector3(0,.729,.696),Vector3(1.62,.007,.002),LED,LIME,.0008)
	for s:float in [-1.,1.]:
		var x:=s*.716
		d.box(Vector3(x,.022,.354),Vector3(.099,.044,.641),"case_powder",BLACK,.011)
		d.box(Vector3(x,.364,.326),Vector3(.094,.70,.141),"metal",EDGE,.006)
		d.box(Vector3(x,.242,.326),Vector3(.101,.450,.148),"case_powder",BLACK,.007)
		d.box(Vector3(x,.69,.34),Vector3(.104,.045,.58),"metal",BLACK,.007)
		d.box(Vector3(x,.551,.397),Vector3(.008,.188,.002),LED,LIME)
		d.collider("GamingLeg",Vector3(x,.368,.326),Vector3(.101,.708,.148))
		d.box(Vector3(s*.86,.73,.339),Vector3(.002,.005,.614),LED,LIME)
		d.box(Vector3(s*.833,.733,.668),Vector3(.056,.046,.062),"metal",EDGE,.008)
	if not d.top_case:
		d.box(Vector3(.566,.05,.334),Vector3(.25,.029,.525),"case_powder",BLACK,.004)
		d.collider("PCCradle",Vector3(.566,.05,.334),Vector3(.25,.029,.525))
	d.box(Vector3(0,.657,.09),Vector3(1.34,.107,.116),"metal",BLACK,.005)
	var mat:=Vector3(-.065,.757,.441)
	d.box(mat,Vector3(1.012,.0036,.476),"rubber",Color("232326"),.0016)
	for s:float in [-1.,1.]:
		d.box(mat+F*.236*s+U*.00185,Vector3(1.009,.0003,.0013),"enamel",Color("86952c"))
		d.box(mat+R*.504*s+U*.00185,Vector3(.0013,.0003,.473),"enamel",Color("86952c"))
	for j in 3:
		var start:=mat+Vector3(.026+j*.026,.00192,.230)
		var end:=start+Vector3(.22-.035*j,0,-.139+.014*j)
		d.drape([end,end+R*.0004,start,start+R*.018],2,"rubber",Color("48494a"))
	# Full-height cladding with inset diagonal channels and fluted walnut returns.
	d.box(Vector3(0,1.11,.013),Vector3(1.84,2.22,.025),"case_powder",BLACK,.005)
	d.panel(Vector3(0,1.11,.027),R*1.84,-U*2.22,"volt_wall")
	for side:float in [-1.,1.]:
		for i in 4:
			d.box(Vector3(side*(.839+i*.024),1.11,.039),Vector3(.019,2.22,.022),"walnut",Color("a5744a"),.002)
	var mount:=Node3D.new()
	mount.name="VoltHonors"
	mount.transform=d._place
	d.root.add_child(mount)
	var light:=OmniLight3D.new()
	light.position=d._place*Vector3(0,.57,.45)
	light.light_color=LIME
	light.light_energy=.24
	light.omni_range=1.28
	d.root.add_child(light)
	d.moving_parts["Underlight"]=light
	for i in 192:d.rng.randf()

static func accessories(d) -> void:
	var knob:=Vector3(-.508,.76,.509)
	d.cylinder(knob,knob+U*.007,.036,"metal",BLACK,40)
	d.ring(knob+U*.007,U,.030,.002,LED,LIME,40,7)
	d.cylinder(knob+U*.006,knob+U*.034,.026,"metal",EDGE,40)
	for i in 44:
		var p:=knob+.026*(R*cos(TAU*i/44.)+F*sin(TAU*i/44.))
		d.cylinder(p+U*.009,p+U*.032,.00075,"metal",BLACK,5)
	d.box(knob+Vector3(0,.034,-.018),Vector3(.002,.001,.012),"enamel",LIME)
	# Reuse the articulated headset geometry, hung outside the play area.
	d.box(Vector3(-.6,.715,.676),Vector3(.042,.036,.055),"metal",EDGE,.004)
	d.tube([Vector3(-.6,.715,.68),Vector3(-.6,.692,.708),Vector3(-.6,.692,.769),Vector3(-.6,.71,.769)],.007,"metal",EDGE,10)
	d.push(Vector3(-.6,.586,.703),Basis(U,-1.03)*Basis(R,PI*.5))
	d._headset_body(false)
	for s:float in [-1.,1.]:
		d.ring(Vector3(.096*s,.043,.041),R,.026,.0017,"enamel",LIME,36,6)
	d.pop()
