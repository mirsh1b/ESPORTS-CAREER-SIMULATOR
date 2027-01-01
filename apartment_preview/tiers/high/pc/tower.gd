extends "res://apartment_preview/room/kit.gd"

const TowerVisuals := preload("res://apartment_preview/modules/tower_realism/tower_visuals.gd")
## Original horizontal-flow workstation: front +X, tempered-glass side +Z.
## Canonical apartment metres. Physical switch and moving side stay modular.
const HINGE := Vector3(.326,.802,.608)
const PANEL_GRIP := Vector3(.365,.271,.020)
const BRACE := Vector3(.741,.948,.602)
const BUTTON := Vector3(.760,1.121,.505)
const CENTRE := Vector3(.535,1.015,.477)
const COAL := Color("333a3e")
const RAIL := Color("586166")
const BLACK := Color("1e2326")
const STEEL := Color("606b71")
const GASKET := Color("22282a")
const WHITE_INK := Color("e6e5dd")
const IDLE_INK := Color("9b9e9a")
const PCB := Color("252f31")
const FRAMES := "pc_powder"
const EDGE := "pc_alloy"
const RUBBER := "rubber"

const Gear=preload("res://apartment_preview/room/setup_art.gd")
const Fixtures=preload("res://apartment_preview/modules/fixtures.gd")
const Impeller=preload("res://apartment_preview/modules/impeller.glb")
var _blade_data:Array=[]
var equipment:Dictionary
var _realistic:=false
var panel_hinge:Node3D
var power_switch:Node3D
var case_light:OmniLight3D
var rotors:Array[Node3D]=[]
var handle:Marker3D
var helper:Marker3D
var panel_collider:AnimatableBody3D

func populate() -> void:
	equipment=Gear.read(root)
	var level:int=equipment.get("case",0)
	_realistic=TowerVisuals.attach_modern(root,equipment)
	var realistic:=_realistic
	if level>0:
		var legacy_intake:=Fixtures.intake(level)
		root.add_child(legacy_intake)
		legacy_intake.visible=not realistic
	_chassis()
	if realistic:
		TowerVisuals.keep_circuits(_batches)
		_flush("CaseContact")
	_headset_hook()
	if realistic:_flush("HeadsetHook")
	if equipment.get("case")==4:_volt_front()
	elif equipment.get("case")==3:_tournament_front()
	elif equipment.get("case")==2:_mono_front()
	elif equipment.get("case")==1:_starter_front()
	else:_front()
	if realistic:
		TowerVisuals.keep_circuits(_batches)
		_flush("FrontCircuits")
	_build_core()
	if realistic:
		TowerVisuals.keep_circuits(_batches)
		_flush("CoreCircuits")
	_upgrades()
	if realistic:
		TowerVisuals.keep_circuits(_batches)
		_flush("UpgradeCircuits")
		# Three AIO roof fans are actual native rotors and follow power state.
		if equipment.get("cooling")==4:
			for x:float in [.421,.549,.677]:
				_fan(Vector3(x,1.208,.48),-UP,.051,false)
		else:
			for x:float in [.433,.569]:
				_fan(Vector3(x,1.235,.477),UP,.059,false)
		_batches.clear()
	_moving_panel()
	marker("TowerCentre",CENTRE)
	marker("PowerContact",BUTTON)

func _headset_hook() -> void:
	var seat:=preload("res://apartment_preview/room/headset_mount.gd").SADDLE
	var trim:=Gear.Volt.PEARL if equipment.get("case")==4 else COAL
	# Clamp to the fixed front rail, clear of the glass hinge and power switch.
	box(Vector3(.757,1.032,.595),Vector3(.022,.061,.018),EDGE,trim,.004)
	for y in [1.01,1.054]:_screw(Vector3(.768,y,.595),RIGHT,.003)
	box(Vector3(.766,1.033,.55),Vector3(.012,.015,.094),EDGE,trim,.003)
	box(seat+Vector3(-.018,-.013,0),Vector3(.094,.012,.052),EDGE,trim,.004)
	box(seat-UP*.004,Vector3(.053,.008,.056),RUBBER,BLACK,.003)
	box(seat+Vector3(.029,-.002,0),Vector3(.011,.034,.052),EDGE,trim,.004)
	box(seat+Vector3(.035,-.002,0),Vector3(.002,.017,.031),RUBBER,BLACK,.001)
	marker("HeadbandContact",seat)

func _chassis() -> void:
	# Rolled channels and actual interior gaps. Never simulate depth with
	# a painted opaque cube behind the glass.
	var frame:=Gear.Volt.PEARL if equipment.get("case")==4 else COAL
	var trim:="eclipse_alloy" if equipment.get("case")==4 else EDGE
	for x in [.353,.698]:
		for z in [.377,.566]:
			if not equipment.get("case",0):
				box(Vector3(x,.770,z),Vector3(.056,.026,.048),trim,frame,.008)
				box(Vector3(x,.758,z),Vector3(.052,.006,.043),RUBBER,BLACK,.0025)
			shade(Vector3(x,.7557,z),.084,.078,.36,true)
	box(Vector3(.532,.789,.480),Vector3(.424,.019,.254),FRAMES,frame,.005)
	# Leave the vertical GPU clear of the divider and the PSU cover.
	if equipment.get("gpu")==4:
		box(Vector3(.530,.944,.457),Vector3(.390,.015,.178),FRAMES,frame,.0024)
	else:
		box(Vector3(.530,.944,.477),Vector3(.390,.015,.218),FRAMES,frame,.0024)
	# PSU shroud leaves the fan aperture and cable exit holes genuinely dark.
	box(Vector3(.533,.864,.501),Vector3(.400,.100,.158),FRAMES,BLACK,.003)
	var cover_height:=.106 if equipment.get("gpu")==4 else .122
	box(Vector3(.534,.807+cover_height*.5,.600),Vector3(.406,cover_height,.017),trim,frame,.005)
	box(Vector3(.529,1.020,.358),Vector3(.419,.461,.012),FRAMES,frame,.003)
	box(Vector3(.529,1.020,.368),Vector3(.410,.415,.012),FRAMES,BLACK,.003)
	box(Vector3(.529,1.241,.480),Vector3(.425,.019,.254),FRAMES,frame,.005)
	box(Vector3(.328,1.016,.479),Vector3(.017,.432,.239),FRAMES,frame if equipment.get("case")==4 else RAIL,.003)
	for y in [.817,1.205]:
		box(Vector3(.529,y,.602),Vector3(.419,.030,.020),trim,frame,.003)
	if not equipment.get("case",0):
		for x in [.328,.732]:
			box(Vector3(x,1.016,.602),Vector3(.022,.423,.020),FRAMES,frame,.0032)
	if equipment.get("case")==1:
		# A removable dust filter covering the two top exhausts.
		box(Vector3(.532,1.2514,.478),Vector3(.269,.002,.171),RUBBER,BLACK,.0009)
		for z in [.396,.56]:
			box(Vector3(.532,1.254,z),Vector3(.264,.003,.006),EDGE,BLACK,.001)
	elif equipment.get("case",0)>=2:
		_roof(frame)
	else:
		for x in [.398,.432,.466,.500,.534,.568,.602,.636]:
			box(Vector3(x,1.252,.481),Vector3(.016,.006,.177),EDGE,BLACK,.002)
			for j in 8:
				box(Vector3(x,1.255,.414+j*.0191),Vector3(.009,.0014,.010),FRAMES,STEEL,.0013)
	for y in [.831,1.193]:
		for z in [.376,.592]:
			_screw(Vector3(.335,y,z),Vector3.LEFT,.0031)
	# Bottom fixed blocker; the moving panel has its own slim collision slab,
	# while the rest of the shell stays a single readable physics obstruction.
	collider("TowerEnvelope",Vector3(.530,1.023,.471),Vector3(.413,.455,.238))

# Twin exhaust wells under a removable slatted filter. All stationary
# details join the existing aluminium, rubber and powder-coat batches.
func _roof(frame:Color) -> void:
	var center:=Vector3(.504,1.251,.479)
	box(center,Vector3(.304,.003,.164),RUBBER,BLACK,.001)
	for s:float in [-1.,1.]:
		box(center+Vector3(0,.003,s*.082),Vector3(.306,.006,.005),EDGE,frame,.0015)
		for x:float in [-.146,.146]:
			_screw(center+Vector3(x,.002,s*.073),UP,.0031)
	# Front I/O sockets with insulating tongues and a headphone jack.
	var io:=Vector3(.698,1.251,.478)
	box(io,Vector3(.031,.004,.157),RUBBER,BLACK,.0015)
	for s:float in [-1.,1.]:
		var port:=io+FRONT*(s*.018+.029)
		box(port+UP*.003,Vector3(.009,.002,.019),EDGE,STEEL,.0006)
		box(port+UP*.004,Vector3(.007,.001,.017),RUBBER,BLACK)
		box(port+Vector3(-.002,.0045,0),Vector3(.002,.001,.014),FRAMES,Color("537eac"))
		ring(io+Vector3(0,.0025,s*.011-.042),UP,.005,.001,EDGE,STEEL,16,5)

func _screw(p:Vector3,n:Vector3,r:float) -> void:
	cylinder(p-n*.00044,p+n*.0010,r,EDGE,STEEL,10)
	var axis := n.cross(Vector3.UP).normalized() if absf(n.y)<.8 else Vector3.RIGHT
	var b := n.cross(axis).normalized()
	panel(p+n*.0011,axis*r*1.12,-b*r*.244,RUBBER,BLACK)
	panel(p+n*.00114,axis*r*.244,-b*r*1.05,RUBBER,BLACK)

func _switch() -> void:
	var back := root
	var before := _batches
	power_switch=Node3D.new()
	power_switch.name="PowerSwitch"
	root.add_child(power_switch)
	root=power_switch
	_batches={}
	cylinder(BUTTON-RIGHT*.005,BUTTON-RIGHT*.001,.013,FRAMES,BLACK,24)
	ring(BUTTON-RIGHT*.001,RIGHT,.0098,.00069,EDGE,STEEL,32,7)
	cylinder(BUTTON-RIGHT*.001,BUTTON,.0089,FRAMES,Color("555e62"),24)
	var line:=PackedVector3Array()
	for i in 21:
		var a:=lerpf(.72,TAU-.72,float(i)/20.)
		line.append(BUTTON+Vector3(.00018,cos(a)*.00385,sin(a)*.00385))
	tube(line,.00025,"case_led",WHITE_INK,5)
	cylinder(BUTTON+Vector3(.00020,.00115,0),BUTTON+Vector3(.00020,.00516,0),.00027,"case_led",WHITE_INK,6)
	_flush("Switch")
	root=back
	_batches=before

func _mono_front() -> void:
	var face:=Vector3(.7585,1.015,.48)
	box(face-RIGHT*.0145,Vector3(.029,.442,.251),FRAMES,Color("22252b"),.005)
	for z in [.366,.593]:
		for y in [.81,1.218]:_screw(Vector3(.759,y,z),RIGHT,.004)
	# Flush intake ribs on either side leave the switch face accessible.
	for side:float in [-1.,1.]:
		var rail:=face+FRONT*(side*.087)
		box(rail+Vector3(.003,.0,-side*.027),Vector3(.004,.39,.0028),"edge_rgb",Color("3bdfff") if side>0. else Color("b76aff"))
		box(rail,Vector3(.002,.387,.052),RUBBER,Color("0d0e12"))
	for i in [-1,0,1]:
		panel(face+Vector3(.0006,-.155,.008*i),-FRONT*.004,-UP*.014+FRONT*.005,EDGE,Color("969ca5"))
	box(face+Vector3(0,.086,.025),Vector3(.002,.0016,.021),"tournament_light",Color("748a9e"))
	# Flush etched trim on the PSU cover and a muted ice-blue edge light.
	var cover:=Vector3(.532,.863,.609)
	box(cover,Vector3(.366,.081,.003),FRAMES,Color("202329"),.0014)
	for i in 12:
		var cut:=cover+RIGHT*(.043+.010*i)
		panel(cut+FRONT*.002,RIGHT*.005,-UP*.051-RIGHT*.018,RUBBER,Color("0c0e13"))
	for i in 3:
		var cut:=cover+RIGHT*(-.139+.011*i)
		panel(cut+FRONT*.002,RIGHT*.005,-UP*.022-RIGHT*.008,EDGE,Color("d8e1e9"))
	box(Vector3(.528,1.193,.575),Vector3(.341,.004,.005),"tournament_light",Color("4a98b8"))
	_case_fill(Color("93deff"),.113)
	_switch()

# Inset mounts around the airflow path. The pin heads and trim stay on
# the fixed chassis when the impeller spins.
func _intake_frame(p:Vector3,trim:Color) -> void:
	for side:float in [-1.,1.]:
		for end:float in [-1.,1.]:
			var boss:=p+Vector3(0,.054*side,.054*end)
			box(boss-RIGHT*.006,Vector3(.021,.015,.015),EDGE,trim,.0035)
			_screw(boss+RIGHT*.0045,RIGHT,.003)
		box(p+Vector3(-.007,0,.059*side),Vector3(.016,.11,.005),EDGE,trim,.0017)

func _volt_front() -> void:
	# The power switch stays on the glass, coaxial with the top rotor.
	for i in 3:
		var p:=Vector3(.738,BUTTON.y-i*.125,BUTTON.z)
		cylinder(p-RIGHT*.016,p-RIGHT*.011,.061,FRAMES,BLACK,48)
		_intake_frame(p,Gear.Volt.PEARL)
		_fan(p,RIGHT,.056,false,Color("a7a5bc"))
		ring(p+RIGHT*.006,RIGHT,.055,.0034,"setup_rgb",Gear.Volt.BLUE.lerp(Gear.Volt.IRIS,i*.5),60,8)
		ring(p+RIGHT*.006,RIGHT,.061,.0011,"eclipse_alloy",Gear.Volt.PEARL,60,6)
		cylinder(p+RIGHT*.006,p+RIGHT*.009,.015,EDGE,BLACK,32)
		ring(p+RIGHT*.009,RIGHT,.013,.0009,"metal",RAIL,32,6)
		if i>0:
			cylinder(p+RIGHT*.009,p+RIGHT*.010,.011,"eclipse_alloy",Gear.Volt.PEARL,28)
			ring(p+RIGHT*.010,RIGHT,.008,.001,"setup_rgb",Gear.Volt.IRIS,24,5)
	box(Vector3(.740,1.016,.402),Vector3(.009,.384,.042),RUBBER,BLACK,.002)
	for i in 3:
		var mark:=Vector3(.754,1.194,.47+i*.016)
		tube([mark,mark+Vector3(0,.014,-.011)],.0018,"setup_rgb",WHITE,7)
	for s:float in [-1.,1.]:
		box(Vector3(.746,1.016+s*.218,.48),Vector3(.027,.016,.25),"eclipse_alloy",Gear.Volt.PEARL,.003)
		box(Vector3(.538,1.016+s*.200,.614),Vector3(.383,.003,.002),"setup_rgb",WHITE)
	panel(Vector3(.755,1.016,.48),-FRONT*.23,-UP*.428,"volt_glass")
	for s:float in [-1.,1.]:
		box(Vector3(.758,1.017+s*.207,.48),Vector3(.002,.003,.218),"setup_rgb",WHITE)
		box(Vector3(.533,1.017+s*.210,.620),Vector3(.391,.004,.002),"metal",STEEL)
		for z:float in [.372,.589]:
			_screw(Vector3(.759,1.017+s*.198,z),RIGHT,.003)
	for j in 17:
		box(Vector3(.531+j*.010,.861,.609),Vector3(.004,.064,.003),FRAMES,Gear.Volt.PEARL,.001)
	for i in 3:
		var p:=Vector3(.407+i*.014,.884,.61)
		tube([p,p+Vector3(.016,.017,0)],.0018,"setup_rgb",WHITE,8)
	_switch()
	_case_fill(Color("c6afff"),.21)

func _case_fill(tint:Color,energy:float) -> void:
	var fill:=OmniLight3D.new()
	fill.position=Vector3(.61,1.103,.524)
	fill.light_color=tint
	fill.light_energy=energy
	fill.light_size=.072
	fill.omni_range=.342
	fill.light_specular=.16
	root.add_child(fill)
	fill.visible=false
	case_light=fill

func _tournament_front() -> void:
	box(Vector3(.735,1.015,.48),Vector3(.013,.441,.251),FRAMES,Color("16181e"),.004)
	for y:float in [.859,.990,BUTTON.y]:
		var p:=Vector3(.752,y,BUTTON.z)
		var tint:=Color("f40941").lerp(Color("1d3dff"),(y-.859)/.262)
		_intake_frame(p,COAL)
		cylinder(p-RIGHT*.011,p-RIGHT*.010,.06,RUBBER,Color("090a10"),48)
		_fan(p,RIGHT,.058,true,tint)
		ring(p+RIGHT*.005,RIGHT,.059,.0028,"edge_rgb",tint,54,8)
		ring(p+RIGHT*.005,RIGHT,.054,.001,"tournament_light",tint,48,5)
		ring(p+RIGHT*.005,RIGHT,.016,.0018,"tournament_light",tint,32,7)
		cylinder(p+RIGHT*.004,p+RIGHT*.006,.013,EDGE,BLACK,24)
	# Side intake and chevrons in the negative space beside the fans.
	for i in 3:
		var mark:=Vector3(.752,1.198,.404+i*.011)
		tube([mark,mark+Vector3(0,.014,-.008)],.0017,"tournament_light",Color("9b70ff"),6)
	for y:float in [.803,1.231]:
		box(Vector3(.752,y,.48),Vector3(.02,.016,.247),FRAMES,BLACK,.002)
	# Seat both edges inside the upright channels, centred at .361 and .599.
	panel(Vector3(.761,1.018,.480),-FRONT*.226,-UP*.42,"volt_glass")
	# Two light guides under the shroud lip meet above the matte intake.
	for side:float in [-1.,1.]:
		var strip:=Vector3(.532+side*.086,.907,.609)
		box(strip,Vector3(.168,.004,.004),"edge_rgb",Color("ef0641") if side<0. else Color("1946fa"))
	for i in 17:
		var slot:=Vector3(.539+.009*i,.864,.609)
		panel(slot,RIGHT*.005,-UP*.049-RIGHT*.014,RUBBER,Color("14151c"))
	_case_fill(Color("996aff"),.185)
	_switch()

# A pressed steel skin with turned edges. Sampling the rolled profile gives a
# continuous highlight around the corners without overlapping white boxes.
func _skin_band(center:Vector3,height:float,half:float,top:Color,bottom:Color) -> void:
	var points:=PackedVector3Array()
	var colors:=PackedColorArray()
	var section:PackedVector2Array=[
		Vector2(-.017,-half-.003),Vector2(-.003,-half-.003),Vector2(.001,-half-.002),
		Vector2(.003,-half),Vector2(.004,-half+.005),Vector2(.004,-half*.8),
		Vector2(.004,0),Vector2(.004,half*.8),Vector2(.004,half-.005),
		Vector2(.003,half),Vector2(.001,half+.002),Vector2(-.003,half+.003),Vector2(-.017,half+.003)]
	for j in 17:
		var t:=float(j)/16.
		var edge:=pow(absf(t*2.-1.),9.)
		var tint:=bottom.lerp(top,t).darkened(.085*edge)
		for q in section:
			points.append(center+Vector3(q.x-.0015*edge,height*(t-.5),q.y))
			colors.append(tint.darkened(.29*smoothstep(.002,.021,-q.x)))
	drape(points,section.size(),"starter_steel",top,Rect2(0,0,1.1,height*4.),false,colors)

func _starter_front() -> void:
	# Two folded shells leave the physical switch, latch and glass rail clear.
	var white:=Color("b8ad95")
	var fascia:=Vector3(.74,1.017,.479)
	box(fascia,Vector3(.025,.456,.249),FRAMES,BLACK,.005)
	# Rolled return between the top cover and the hinged glass.
	box(Vector3(.531,1.226,.592),Vector3(.409,.019,.027),FRAMES,Color("202329"),.003)
	box(Vector3(.528,1.233,.607),Vector3(.391,.002,.003),EDGE,RAIL,.001)
	for i in 12:
		box(Vector3(.352+.009*i,1.226,.606),Vector3(.006,.007,.002),RUBBER,Color("101214"),.00065)
	# Return folds around a recessed intake, separate top drive bay and I/O rail.
	_skin_band(Vector3(.754,.957,.479),.281,.104,white,Color("807866"))
	_skin_band(Vector3(.754,1.19,.479),.088,.106,Color("c6bea4"),white)
	box(Vector3(.754,1.121,.478),Vector3(.005,.039,.218),FRAMES,BLACK,.002)
	for side:float in [-1.,1.]:
		var z:=.479+side*.116
		box(Vector3(.751,1.013,z),Vector3(.006,.396,.019),RUBBER,Color("101218"))
		for i in 37:
			box(Vector3(.754,.828+i*.0073,z),Vector3(.004,.0016,.015),EDGE,COAL,.0006)
	# Drive tray and low intake sit behind the same lip as the case seams.
	box(Vector3(.7583,1.174,.479),Vector3(.001,.002,.205),RUBBER,BLACK)
	box(Vector3(.7584,1.187,.571),Vector3(.001,.004,.014),EDGE,RAIL,.0004)
	# Flush optical drive with raised eject key, pinhole and amber lens.
	var tray:=Vector3(.7586,1.202,.479)
	box(tray,Vector3(.002,.034,.185),FRAMES,Color("a79f8a"),.0008)
	box(tray+RIGHT*.0012,Vector3(.001,.030,.181),"starter_steel",Color("c9c0a7"),.0004)
	var eject:=tray+Vector3(.001,-.034,-.077)
	box(eject,Vector3(.002,.009,.023),RUBBER,COAL,.0008)
	box(eject+RIGHT*.001,Vector3(.002,.006,.020),FRAMES,white,.0007)
	var pinhole:=tray+Vector3(0,-.034,-.052)
	cylinder(pinhole,pinhole+RIGHT*.001,.0014,RUBBER,BLACK,10)
	box(tray+Vector3(0,-.034,.070),Vector3(.002,.003,.011),FRAMES,Color("8b5a2c"),.0007)
	for i in 4:
		box(Vector3(.754,.798+.0044*i,.479),Vector3(.005,.002,.216),EDGE,COAL,.0007)
	for z in [.414,.445]:
		box(Vector3(.756,1.121,z),Vector3(.002,.009,.021),EDGE,STEEL,.001)
		box(Vector3(.758,1.121,z),Vector3(.002,.006,.018),RUBBER,BLACK)
	for z in [.355,.603]:
		box(Vector3(.743,1.015,z),Vector3(.016,.44,.006),FRAMES,white,.002)
		for i in 26:
			box(Vector3(.732,.831+i*.014,z),Vector3(.012,.006,.007),RUBBER,BLACK)
	_switch()
	# Inventory marks above the stamped intake.
	for i in 3:
		var scuff:=Vector3(.7585,.973+i*.008,.393)
		panel(scuff,-FRONT*(.044-.011*i)+UP*.009,-UP*.001,FRAMES,Color("756d5a"))
	push(Vector3(.75848,.947,.541),Basis(RIGHT,-.083))
	box(Vector3.ZERO,Vector3(.001,.036,.047),FRAMES,Color("ded2ac"),.00045)
	for i in 13:
		box(Vector3(.0006,-.004,.016-i*.0026),Vector3(.0003,.012,.0006+.0004*(i%3)),RUBBER,COAL)
	box(Vector3(.0006,.009,0),Vector3(.0003,.004,.033),EDGE,RAIL)
	pop()
	mats.get_surface("case_led").emission=Color("df2920")
	cylinder(Vector3(.757,.919,.418),Vector3(.76,.919,.418),.003,"case_led",Color("cb2921"),12)
	panel(Vector3(.526,.859,.6093),RIGHT*.34,-UP*.058,"starter_vent")
	for y in [.827,.891]:
		box(Vector3(.525,y,.61),Vector3(.349,.004,.003),EDGE,BLACK,.001)
	for x in [.345,.706]:
		_screw(Vector3(x,.859,.61),FRONT,.0034)
	ring(Vector3(.356,1.145,.454),RIGHT,.053,.003,EDGE,COAL,48,7)
	# Dark cable combs under the card and a return flange around the intake.
	for j in 3:
		var cable:=PackedVector3Array()
		for q in 13:
			var u:=float(q)/12.
			cable.append(Vector3(.518+.161*u,.952-.033*sin(u*PI)+j*.004,.553+.032*sin(PI*u)))
		tube(cable,.0018,"pc_braid",BLACK.lightened(j*.035),7)
	for z in [.38,.578]:
		box(Vector3(.712,1.251,z),Vector3(.05,.002,.009),EDGE,RAIL,.0007)
	for i in 4:
		var p:=Vector3(.707,1.251,.413+i*.018)
		cylinder(p,p+UP*.001,.006,RUBBER,BLACK,16)
		ring(p+UP*.001,UP,.006,.0007,EDGE,STEEL,16,6)
	# Backplate, recessed connectors and the fin stack beneath the GPU.
	box(Vector3(.482,.973,.558),Vector3(.259,.017,.007),FRAMES,BLACK,.0018)
	for i in 35:
		box(Vector3(.388+.0058*i,.973,.562),Vector3(.002,.011,.002),EDGE,RAIL,.0004)
	for x in [.379,.603]:
		_screw(Vector3(x,.973,.562),FRONT,.0028)
	for x in [.397,.499,.601]:
		box(Vector3(x,1.018,.478),Vector3(.071,.002,.061),FRAMES,BLACK,.001)
		for j in 6:
			box(Vector3(x-.024+j*.009,1.019,.48),Vector3(.003,.001,.04),EDGE,RAIL)
	# Visible CPU fan guard and the braided power harness behind the glass.
	ring(Vector3(.464,1.109,.523),FRONT,.049,.0015,EDGE,STEEL,48,6)
	ring(Vector3(.464,1.109,.524),FRONT,.046,.0011,EDGE,STEEL,48,6)
	for i in 6:
		var x:=.598+i*.005
		tube([Vector3(x,1.022,.514),Vector3(x,1.035,.535),Vector3(x+.012,1.028,.556),
			Vector3(x+.02,.977,.557),Vector3(x+.027,.951,.516)],.00225,"pc_cable",Color("821722") if i%3==0 else BLACK,7,5)
	for h in [.989,1.005]:
		box(Vector3(.628,h,.556),Vector3(.037,.004,.007),EDGE,COAL,.001)
	# Inset USB sockets, two jack barrels, folded seams and side-panel fasteners.
	for z in [.414,.445]:
		box(Vector3(.759,1.12,z),Vector3(.001,.002,.013),FRAMES,Color("346a9a"))
	for z in [.545,.568]:
		var pin:=Vector3(.756,1.121,z)
		cylinder(pin,pin+RIGHT*.003,.006,EDGE,RAIL,18)
		cylinder(pin+RIGHT*.003,pin+RIGHT*.0032,.004,RUBBER,BLACK,18)
		ring(pin+RIGHT*.003,RIGHT,.005,.00055,EDGE,STEEL,18,5)
	for y in [.814,1.216]:
		box(Vector3(.744,y,.479),Vector3(.008,.003,.249),EDGE,RAIL,.001)
	for side:float in [-1.,1.]:
		var x:=.533+side*.181
		for h in [.806,1.227]:_screw(Vector3(x,h,.617),FRONT,.0045)

func _front() -> void:
	var main := Vector3(.740,1.022,.480)
	box(main,Vector3(.026,.429,.250),FRAMES,COAL,.008)
	# Full-height wrapped precision mesh; split the frame off to catch a
	# narrow real specular highlight on its thin chamfer.
	box(Vector3(.752,1.006,.479),Vector3(.004,.366,.214),FRAMES,BLACK,.003)
	for i in 27:
		var y := .830+i*.0134
		var gives_space:=absf(y-BUTTON.y)<.022
		if gives_space:
			box(Vector3(.758,y,.431),Vector3(.003,.0048,.103),FRAMES,Color("3a4245"),.0016)
			box(Vector3(.758,y,.563),Vector3(.003,.0048,.050),FRAMES,Color("3a4245"),.0016)
		else:
			box(Vector3(.758,y,.479),Vector3(.003,.0048,.208),FRAMES,Color("3a4245"),.0016)
		for q in 7:
			var z := .390+q*.0294
			if not gives_space or absf(z-BUTTON.z)>.023:
				box(Vector3(.759,y+.0037,z),Vector3(.002,.003,.0086),EDGE,COAL,.0008)
	box(Vector3(.760,1.182,.480),Vector3(.007,.061,.218),EDGE,COAL,.003)
	box(Vector3(.759,1.114,.438),Vector3(.008,.028,.095),FRAMES,COAL,.002)
	for index in 2:
		var z := .412+float(index)*.030
		box(Vector3(.763,1.119,z),Vector3(.003,.011,.022),EDGE,RAIL,.0014)
		box(Vector3(.765,1.119,z),Vector3(.001,.007,.018),RUBBER,BLACK,.0016)
		box(Vector3(.766,1.119,z+.001),Vector3(.0011,.0026,.013),FRAMES,Color("667c84"),.00065)
	var usb := Vector3(.762,1.117,.470)
	box(usb,Vector3(.007,.007,.013),EDGE,STEEL,.0025)
	box(usb+RIGHT*.0038,Vector3(.001,.0041,.0093),RUBBER,BLACK,.0013)
	_switch()
	box(Vector3(.762,.850,.555),Vector3(.002,.011,.029),EDGE,RAIL,.0018)
	panel(Vector3(.7633,.850,.555),-FRONT*.024,-UP*.007,EDGE,Color("b8ad99"))
	box(Vector3(.765,.814,.520),Vector3(.003,.002,.006),"hdd",Color("748a88"),.0005)
	# Visible release on the front rail; the hand then takes the side grip.
	# Its shape remains entirely outside the PCB enclosure's occlusion box.
	box(Vector3(.750,1.009,.617),Vector3(.014,.053,.024),"pc_frit",Gear.Volt.PEARL if equipment.get("case")==4 else BLACK,.003)
	box(Vector3(.758,1.009,.619),Vector3(.006,.026,.016),EDGE,RAIL,.0025)
	panel(Vector3(.7611,1.008,.619),-FRONT*.009,-UP*.002,"pc_frit",Color("a7a29a"))

func _build_core() -> void:
	# Full board, socket, chokes and layered cooling. Visible through glass
	# with the switched-off machine; no emissive fill hiding topology.
	box(Vector3(.514,1.081,.398),Vector3(.343,.251,.0088),"board",PCB,.0015)
	for x in [.364,.675]:
		for y in [.974,1.193]:
			_screw(Vector3(x,y,.404),FRONT,.0034)
	for i in 24:
		var x := .361+(i%6)*.0129
		var y := .998+floorf(float(i)/6.)*.011
		box(Vector3(x,y,.403),Vector3(.007,.006,.0025),FRAMES,Color("363e40"),.0006)
		panel(Vector3(x+.0009,y+.001,.4045),RIGHT*.0026,-UP*.00056,EDGE,STEEL)
	for i in 26:
		var j := float(i)
		var x := .362+fmod(j*.02031,.307)
		var y := 1.156-fmod(j*.0238,.170)
		var s := .006 if i%3==0 else .0033
		box(Vector3(x,y,.4046),Vector3(s,s*.57,.0028),EDGE,COAL,.00035)
		panel(Vector3(x,y,.4062),RIGHT*s*.65,-UP*s*.25,EDGE,Color("938c76"))
	for side in [0,1]:
		var x := .559+float(side)*.019
		box(Vector3(x,1.099,.410),Vector3(.0118,.141,.010),FRAMES,BLACK,.0014)
		box(Vector3(x,1.101,.433),Vector3(.0084,.135,.039),FRAMES,COAL,.0024)
		box(Vector3(x,1.163,.435),Vector3(.009,.004,.031),EDGE,Color("868d8a"),.00065)
		for i in 7:
			box(Vector3(x,1.051+i*.0173,.454),Vector3(.0079,.004,.003),EDGE,RAIL,.0005)
	# Brushed air tower with separate looping heatpipes, fin spacing and
	# real seven-blade fan. Horizontally organised GPU below.
	box(Vector3(.462,1.108,.412),Vector3(.087,.091,.012),EDGE,RAIL,.004)
	if equipment.get("cooling")==4:
		cylinder(Vector3(.464,1.109,.416),Vector3(.464,1.109,.515),.053,FRAMES,BLACK,48)
		for z:float in [.427,.501,.505,.509]:
			ring(Vector3(.464,1.109,z),FRONT,.052,.002,EDGE,RAIL,48,7)
	else:
		for i in 17:
			box(Vector3(.465,1.108,.421+i*.00445),Vector3(.098,.096,.00155),EDGE,Color("8b9292").darkened((i%3)*.035),.0014)
		for i in 4:
			var x := .433+i*.0195
			tube([Vector3(x,1.060,.416),Vector3(x,1.056,.433),Vector3(x,1.055,.474),Vector3(x,1.069,.503),
				Vector3(x,1.148,.503),Vector3(x,1.156,.492),Vector3(x,1.160,.425)],.0024,EDGE,Color("a18965"),10,5)
		_fan(Vector3(.464,1.109,.510),FRONT,.048,false)
	box(Vector3(.493,1.001,.479),Vector3(.302,.034,.157),FRAMES,COAL,.007)
	box(Vector3(.488,.969,.480),Vector3(.305,.031,.143),FRAMES,BLACK,.0045)
	for i in 18:
		box(Vector3(.363+i*.0141,.989,.556),Vector3(.0087,.021,.0055),EDGE,STEEL,.0011)
	var gpu_sign := Label3D.new()
	gpu_sign.name="ColdplateEtch"
	gpu_sign.text=["A  тАв  17    |    STUDIO","G8   тАв   8 ╨У╨С","G12   тАв   12 ╨У╨С","G16   тАв   16 ╨У╨С","G24   тАв   24 ╨У╨С"][equipment.get("gpu",0)]
	gpu_sign.font_size=42
	gpu_sign.pixel_size=.00021
	gpu_sign.position=Vector3(.524,1.004,.558)
	gpu_sign.modulate=Color("a1aaa8")
	gpu_sign.outline_size=0
	gpu_sign.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gpu_sign)
	if not (_realistic and equipment.get("gpu",0)==4):
		for x in [.421,.557]:
			_fan(Vector3(x,.951,.478),-UP,.048,false)
	_fan(Vector3(.686,1.085,.468),-RIGHT,.065,false)
	_fan(Vector3(.686,.948,.464),-RIGHT,.063,false)
	var lit:bool=equipment.get("case")==3
	_fan(Vector3(.345,1.145,.454),RIGHT,.054,lit,Color("b604da") if lit else Color("525b60"))
	if lit:ring(Vector3(.352,1.145,.454),RIGHT,.054,.0027,"tournament_light",Color("ff48fa"),44,8)
	for i in 9:
		var p := float(i)*.00325
		tube([Vector3(.605+p,1.150,.420),Vector3(.624+p,1.151,.447),Vector3(.654+p,1.142,.464),
			Vector3(.671+p,1.118,.455),Vector3(.658+p,1.059,.417)],.00168,"pc_braid",BLACK.lightened((i%3)*.04),7,4)
	for y in [1.113,1.142]:
		box(Vector3(.660,y,.448),Vector3(.032,.006,.008),FRAMES,RAIL,.00084)
	for i in 7:
		var p := float(i)*.0043
		tube([Vector3(.530+p,.998,.505),Vector3(.551+p,1.008,.525),Vector3(.585+p,1.019,.530),
			Vector3(.625+p,1.021,.485),Vector3(.669+p,1.013,.435)],.00131,"pc_braid",COAL,6,5)
	for x in [.359,.377,.412,.608,.629]:
		box(Vector3(x,.940,.523),Vector3(.011,.006,.070),EDGE,BLACK,.001)

func _fan(p:Vector3, axis:Vector3, span:float, warm:bool, blades:Color=Color("525b60")) -> void:
	ring(p,axis,span,.0048,FRAMES,COAL,32,8)
	var e := axis.cross(UP).normalized() if absf(axis.y)<.7 else RIGHT
	var b := axis.cross(e).normalized()
	for i in 4:
		var j:=TAU*(float(i)/4.)+.7854
		var plate:=p+span*.903*(e*cos(j)+b*sin(j))
		_screw(plate,axis,.0031)
	var parent := root
	var before := _batches
	var fan := Node3D.new()
	fan.name="Rotor%02d"%rotors.size()
	fan.transform=Transform3D(Basis(e,b,axis),p-axis*.002)
	root.add_child(fan)
	rotors.append(fan)
	root=fan
	_batches={}
	cylinder(Vector3(0,0,-.007),Vector3(0,0,.005),span*.274,FRAMES,BLACK,24,span*.248)
	# Share the machined profile across rotors. Batch the blades with the
	# original hub so both rotate, and RGB still follows the power circuit.
	if _blade_data.is_empty():
		var model:=Impeller.instantiate()
		var wheel:=model.get_child(0) as MeshInstance3D
		_blade_data=wheel.mesh.surface_get_arrays(0)
		model.free()
	var batch:=_batch("tournament_light" if warm else FRAMES)
	var offset:=batch.points.size()
	var vertices:PackedVector3Array=_blade_data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=_blade_data[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		var v:=vertices[i]
		var radial:=Vector2(v.x,v.y).length()
		var gain:=.075+.36*radial*radial if warm else .54+.43*radial
		var n:=normals[i]
		var tangent:=n.cross(UP if absf(n.y)<.9 else RIGHT).normalized()
		batch.add(v*span,n,tangent,Vector2(v.x,v.y),blades.darkened(1.-gain))
	for index in _blade_data[Mesh.ARRAY_INDEX]:batch.indices.append(offset+index)
	ring(Vector3(0,0,.005),Vector3.BACK,span*.229,.00115,EDGE,RAIL,24,6)
	_flush(fan.name)
	root=parent
	_batches=before

func _moving_panel() -> void:
	var parent := root
	var before := _batches
	panel_hinge=Node3D.new()
	panel_hinge.name="SideGlass"
	panel_hinge.position=HINGE
	root.add_child(panel_hinge)
	root=panel_hinge
	_batches={}
	var glass := Vector3(.198,.214,.0054)
	var finish:="starter_glass" if equipment.get("case")==2 else "pc_glass"
	if equipment.get("case")==3:finish="volt_glass"
	if equipment.get("case")==4:
		finish="volt_glass"
		# Flush alloy insert on the outside of the moving glass, below the GPU.
		var badge:=Vector3(.104,.055,.0065)
		box(badge,Vector3(.155,.032,.002),"eclipse_alloy",Color("a7a5b1"),.0009)
		box(badge+FRONT*.0011,Vector3(.150,.028,.001),"eclipse_alloy",Color("33343c"),.00045)
		for s:float in [-1.,1.]:
			box(badge+Vector3(s*.066,0,.0017),Vector3(.008,.001,.0006),"metal",Gear.Volt.PEARL)
		marker("EclipseCaseName",badge+FRONT*.002)
	if equipment.get("case")==1:
		if equipment.get("monitor")==1:
			var pane:=mats.finish_material("starter_smoke") as ShaderMaterial
			pane.set_shader_parameter("screen_center",Gear.STARTER_CENTER-HINGE)
			pane.set_shader_parameter("screen_size",Gear.SIZES[1])
			pane.set_shader_parameter("browser",mats.get_surface("display").albedo_texture)
		panel(glass,RIGHT*.380,-UP*.403,"starter_smoke")
		# Thin bright bevel only along the exposed top and latch edges.
		box(glass+Vector3(.183,0,.001),Vector3(.0011,.384,.0014),EDGE,RAIL,.0005)
		box(glass+Vector3(0,.19,.001),Vector3(.367,.0011,.0014),EDGE,RAIL,.0005)
		for x in [.018,.376]:
			for y in [.032,.394]:
				var pin:=Vector3(x,y,.007)
				cylinder(pin,pin+FRONT*.002,.007,RUBBER,BLACK,24)
				cylinder(pin+FRONT*.002,pin+FRONT*.005,.005,EDGE,RAIL,16)
				_screw(pin+FRONT*.005,FRONT,.003)
	else:
		panel(glass,-RIGHT*.380,-UP*.403,finish)
	for y in [.012,.416]:
		box(Vector3(.198,y,.006),Vector3(.397,.019,.011),"pc_frit",Gear.Volt.PEARL if equipment.get("case")==4 else BLACK,.003)
	for x in [.391,.007]:
		box(Vector3(x,.214,.006),Vector3(.014,.396,.011),"pc_frit",Gear.Volt.PEARL if equipment.get("case")==4 else BLACK,.0027)
	for y in [.065,.367]:
		cylinder(Vector3(.006,y,0),Vector3(.006,y+.031,0),.008,EDGE,STEEL,18)
		box(Vector3(.014,y+.016,.005),Vector3(.030,.020,.013),EDGE,RAIL,.002)
	for i in 2:
		var p := PANEL_GRIP+Vector3(0,-.031+i*.061,-.009)
		box(p,Vector3(.019,.011,.023),EDGE,COAL,.0025)
	tube([PANEL_GRIP+Vector3(0,-.038,-.012),PANEL_GRIP+Vector3(0,-.029,0),
		PANEL_GRIP+Vector3(0,.026,0),PANEL_GRIP+Vector3(0,.038,-.012)],.0046,EDGE,RAIL,12,4)
	handle=marker("LatchContact",PANEL_GRIP)
	helper=marker("BraceContact",BRACE)
	panel_collider=AnimatableBody3D.new()
	panel_collider.name="GlassCollision"
	panel_collider.sync_to_physics=false
	root.add_child(panel_collider)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=Vector3(.396,.420,.016)
	collision.position=Vector3(.201,.212,.006)
	collision.shape=shape
	panel_collider.add_child(collision)
	_flush("TemperedGlass")
	for child in root.get_children():
		if child is MeshInstance3D:
			# Thin transparent pane is not allowed to paint a black solid
			# rectangle into directional shadows.
			child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root=parent
	_batches=before

func animate_fans(speed:float,delta:float) -> void:
	for i in rotors.size():
		# A full T4 build also carries three GPU fans. Keep those turning
		# in the same direction as the intake even with mixed equipment.
		var rpm := (42.-float(i%6)*4.)*speed
		rotors[i].rotate_object_local(Vector3.BACK,delta*rpm)

# Upgrades follow the powered chassis, never the moving side window.
func _upgrades() -> void:
	for key:String in equipment:
		var lv:=int(equipment[key])
		var accent:Color=Gear.ACCENTS[lv]
		var finish:=Gear.trim(lv)
		var count:=lv-1 if lv>=3 else lv
		match key:
			"case":
				if lv==1:
					var fill:=OmniLight3D.new()
					fill.name="CaseGlow"
					fill.position=Vector3(.414,1.087,.552)
					fill.light_color=Color("ff1610")
					fill.light_energy=.065
					fill.omni_range=.246
					fill.light_specular=.04
					fill.light_size=.04
					root.add_child(fill)
			"cpu":
				cylinder(Vector3(.464,1.109,.518),Vector3(.464,1.109,.526),.018,EDGE,BLACK,20)
				for i in count:
					box(Vector3(.458+i*.006,1.095 if _realistic and equipment.get("cooling",0)==4 else 1.109,.481 if _realistic and equipment.get("cooling",0)==4 else .527),Vector3(.003,.008 if _realistic and equipment.get("cooling",0)==4 else .016,.002),finish,accent)
			"cooling":
				var origin:=Vector3(.464,1.109,.461 if _realistic and lv==4 else .518)
				ring(origin,FRONT,.048,.004,finish,accent,36,7)
				if lv==1:ring(origin+FRONT*.0038,FRONT,.048,.0011,"tournament_light",Color("9d1416"),44,6)
				if lv>1:ring(origin,FRONT,.055,.002,finish,accent,36,7)
				if lv==4:
					cylinder(origin,origin+FRONT*.015,.044,EDGE,BLACK,36)
					ring(origin+FRONT*.016,FRONT,.032,.002,finish,accent,44,7)
					cylinder(origin+FRONT*.015,origin+FRONT*.017,.028,"volt_metal",Color("626468"),48)
					box(Vector3(.525,1.222,.477),Vector3(.356,.023,.145),FRAMES,Gear.Volt.PEARL,.004)
					for i in 2:
						var a:=origin+Vector3(.011+i*.019,-.034,.009)
						cylinder(a,a-UP*.016,.010,EDGE,RAIL,18)
						tube([a,a+Vector3(.006,-.025,.032),Vector3(.534,1.033+i*.015,.568),
							Vector3(.623,1.049+i*.016,.557),Vector3(.68,1.126+i*.014,.527),
							Vector3(.677-i*.023,1.217,.481)],.0072,"pc_braid",Gear.Volt.PEARL,12,8)
					for x:float in [.421,.549,.677]:
						ring(Vector3(x,1.208,.48),UP,.055,.0022,finish,accent,44,6)
						cylinder(Vector3(x,1.207,.48),Vector3(x,1.211,.48),.052,EDGE,BLACK,40)
			"gpu":
				if lv==4:
					box(Vector3(.506,.967,.565),Vector3(.308,.103,.016),FRAMES,Gear.Volt.PEARL,.006)
					for s:float in [-1.,1.]:
						box(Vector3(.506,.966+s*.049,.584),Vector3(.298,.006,.015),"eclipse_alloy",Gear.Volt.PEARL,.002)
						for x:float in [.457,.555]:
							push(Vector3(x,.966+s*.038,.589),Basis(FRONT,.5*s))
							box(Vector3.ZERO,Vector3(.022,.016,.004),EDGE,STEEL,.001)
							box(UP*.003+FRONT*.002,Vector3(.014,.002,.001),finish,accent)
							pop()
					for x:float in [.407,.506,.605]:
						cylinder(Vector3(x,.966,.573),Vector3(x,.966,.575),.045,FRAMES,BLACK,44)
						_fan(Vector3(x,.966,.585),FRONT,.045,false,Color("9694a4"))
						ring(Vector3(x,.966,.591),FRONT,.044,.0018,finish,Gear.Volt.BLUE,36,6)
					box(Vector3(.506,1.017,.576),Vector3(.298,.003,.003),finish,accent)
					continue
				if lv in [2,3]:
					# Sleeved leads alternate within the comb. Keep the
					# curve inside the hinged glass even on a mixed build.
					for i in 6:
						var x:=.579+i*.006
						var braid:=Color("d8dde3") if lv==2 else Color("854ccb")
						tube([Vector3(x,1.013,.55),Vector3(x,.997,.58),Vector3(x,.946,.58),Vector3(x,.915,.48)],.0025,"pc_braid",braid if i in [1,4] else BLACK,7,4)
					for y in [.955,.988]:
						box(Vector3(.594,y,.581),Vector3(.038,.004,.011),EDGE,COAL,.001)
					if lv==3:
						box(Vector3(.476,1.019,.561),Vector3(.192,.003,.002),"edge_rgb",Color("6621de"))
				box(Vector3(.50,1.019,.557),Vector3(.292,.005,.006),finish,accent,.001)
				for i in count:
					box(Vector3(.376+i*.018,1.001,.562),Vector3(.009,.021,.005),finish,accent)
			"ram":
				for i in (4 if lv==4 and (not _realistic or equipment.get("board",0)>=3) else 2):
					var p:=Vector3(.559+i*.019,1.103,.46)
					box(p,Vector3(.011,.131,.014),FRAMES,COAL,.002)
					if lv==4:
						box(p+FRONT*.012,Vector3(.013,.127,.016),FRAMES,Gear.Volt.PEARL,.002)
						box(p+FRONT*.021,Vector3(.007,.112,.006),finish,accent,.002)
						for s:float in [-1.,1.]:
							box(p+FRONT*.021+UP*.049*s,Vector3(.012,.006,.007),EDGE,COAL,.001)
					else:box(p+FRONT*.007,Vector3(.006,.128,.004),finish,accent,.001)
			"board":
				for i in count:
					box(Vector3(.367+i*.012,1.127,.423),Vector3(.008,.142,.03),finish,accent,.001)
			"ssd":
				var p:=Vector3(.56,1.046,.486)
				box(p,Vector3(.097,.024,.016),FRAMES,RAIL,.002)
				for i in count*3:
					box(p+Vector3(i*.01-.04,0,.009),Vector3(.004,.019,.003),finish,accent)
			"power":
				if lv==4 and equipment.get("case")==4:continue
				for i in count:
					box(Vector3(.403,.857+.016*i,.609),Vector3(.096,.006,.002),finish,accent)
