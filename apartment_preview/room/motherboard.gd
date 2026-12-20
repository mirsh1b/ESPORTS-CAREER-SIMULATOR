extends "res://apartment_preview/room/tower_parts.gd"

## Original two-DIMM micro-ATX arrangement. Coordinates are also used by the
## silkscreen, so labels follow the components rather than floating trim.
const BACKPLANE := -78.
const FAN_X := -67.
const FAN_Y := 210.
const OLD_FOAM := Color("55564e")
const RESIN := Color("617071")
const SOLDER := Color("babbb0")
const TEXTOLITE := Color("427962")
const GILT := Color("ceb06f")

var rotor: Node3D
var phase := .0

func populate() -> void:
	_laminate()
	_ports()
	_ram()
	_power()
	_slots()
	_video()
	_cooler()
	_flush("Silicon")
	_blades()
	_flush("CPUImpeller")
	root = rotor.get_parent() as Node3D

func _laminate() -> void:
	block(-46,159,BACKPLANE-1.09,244,244,2.1,BOARD,"pc_cable",.24)
	panel(mm(-46,159,BACKPLANE),RIGHT*.244,-UP*.244,"board")
	for corner in [Vector2(-161,43),Vector2(-161,273),Vector2(-8,43),Vector2(-13,272),Vector2(69,43),Vector2(69,273)]:
		cylinder(mm(corner.x,corner.y,-90.08),mm(corner.x,corner.y,-80),.0032,"metal",GOLD,6)
		bolt(corner.x,corner.y,BACKPLANE,2.9)
	# Square chipset package with contacts and a dull stamped part code.
	for c in [Vector3(-28,88,14),Vector3(-123,221,13),Vector3(-123,145,10)]:
		block(c.x,c.y,BACKPLANE+1.32,c.z,c.z,2.48,INK,"pc_cable",.21)
		for edge in [-1,1]:
			for i in 9:
				var pos:float = (float(i)-4.)*c.z*.093
				block(c.x+c.z*edge*.518,c.y+pos,BACKPLANE+.53,1.56,.54,.88,SOLDER,"metal")
				block(c.x+pos,c.y+c.z*edge*.518,BACKPLANE+.53,.54,1.56,.88,SOLDER,"metal")
		for i in 3:
			panel(mm(c.x-.3,c.y+1.97-i*1.25,BACKPLANE+2.68),RIGHT*(.0038+i*.00042),-UP*.00044,"pc_cable",Color("80827a"))
	# Southbridge with comb fins, and two tiny sprung mounting tabs.
	block(34,87,-74,26,26,4.4,Color("586066"),"iron",.443)
	for i in 12:
		block(22.6+i*2.08,87,-67,.89,25.9,10.8,Color("a7a5a1"),"metal")
	for s in [-1,1]:
		bolt(34+s*16,87,-74,1.9)
		block(34+s*14,87,-74,5.,3.8,1.64,STEEL,"metal")
	# Tinned cell under a sprung retaining strap.
	var p := mm(-28,57,BACKPLANE)
	cylinder(p,p+FRONT*.004,.01165,"pc_cable",INK,28)
	cylinder(p+FRONT*.0038,p+FRONT*.0054,.01018,"iron",Color("d4d0be"),32,.00974)
	ring(p+FRONT*.00535,FRONT,.0084,.00031,"iron",STEEL,28,5)
	panel(p+FRONT*.00555,RIGHT*.004,-UP*.0006,"pc_cable",SLOT)
	panel(p+FRONT*.00558,RIGHT*.0006,-UP*.004,"pc_cable",SLOT)
	block(-20.4,57,-72.2,5.2,3.8,.85,SOLDER,"metal",.12)
	# Socketed BIOS ROM with a tiny paper revision mark.
	block(-7,60,-74.7,9.,17.,5.9,INK,"pc_cable",.44)
	for s in [-1,1]:
		for i in 7:
			block(-7+4.49*s,53+i*2.25,-76,1.42,.51,3.26,SOLDER,"metal")
	block(-7,60,-71.61,6.4,10.1,.19,CREAM,"paper")

func _ports() -> void:
	# Rear I/O towers with characteristic blue, rose and green audio collars.
	for c in [Vector3(265,22,17),Vector3(241,21,24),Vector3(212,21,31.6),Vector3(190,18,28),Vector3(169,22,20)]:
		block(-163.06,c.x,BACKPLANE+c.z*.5,33.18,c.y,c.z,Color("b8b8b2"),"zinc",.63)
		for dx in [-169,-154]:
			block(dx,c.x,BACKPLANE+c.z+.16,2.4,c.y*.55,.36,Color("858780"),"iron")
	# Four raised ports in the south-east corner.
	for j in 2:
		for i in 2:
			var x:=53.+i*9.
			var y:=117.+j*15.
			var colour:=Color("d69346") if i==1 else Color("99403e")
			block(x,y,-74.4,7.3,13.63,7.5,colour,"pc_cable",.31)
			block(x,y,-70.53,4.1,10.8,.49,INK,"pc_cable")
			block(x+1.02,y,-70.21,.36,9.7,.45,colour,"pc_cable")
	for i in 3:
		var x := 6.+i*15.0
		block(x,44,-75.5,12.,5.,4.9,Color("5586a5") if i==0 else CREAM,"pc_cable")
		for k in 5:
			for side in [-1,1]:
				block(x-4.+k*2.1,44+side*.96,-70.3,.46,.46,6.,GOLD,"metal")
	block(61,56,-73,12.4,16.,8.7,Color("353841"),"pc_cable")

func _ram() -> void:
	for bank in 2:
		var x := 14.*bank
		var shade:=Color("d8d1b3") if bank else Color("4c76a4")
		block(x,211,-73.,6.2,136,9.7,shade,"pc_cable",.61)
		block(x,211,-68.,2.15,128,.78,BLACK,"pc_cable")
		block(x,211,-54.4,1.49,132,27.7,Color("367051"),"pc_cable")
		for k in 8:
			for s in [-1,1]:
				var y:=155.1+k*15.81
				block(x+s*1.4,y,-55.,1.24,12.77,14.61,Color("373941"),"pc_cable")
				for z in [-65.73,-44.71]:
					block(x+s*.88,y,z,.67,3.53,.81,SOLDER,"metal")
		for s in [-1,1]:
			block(x,211+67*s,-66,6.8,5.5,17,CREAM,"plastic",.59)
			block(x,211+67.5*s,-57.7,8.,6.52,4.55,WARM,"plastic",.69)
		sticker(Vector3(x+2.13,218.,-54.),59.,11.25,DDR,UP,FRONT)
	# Stamped steel jumper strip behind the front panel harness.
	block(38.,210.,-75.,4.3,113.,5.9,Color("546363"),"pc_cable")
	for k in 22: block(38.,158.+k*5.,-71.9,3.25,.78,.26,STEEL,"metal")

func _capacitor(x:float,y:float,r:float,h:float,blue:bool) -> void:
	var p:=mm(x,y,BACKPLANE)
	var q:=p+FRONT*h*.001
	var coat:=Color("245677") if blue else Color("453329")
	cylinder(p,q,r*.001,"pc_cable",coat,12)
	cylinder(q-FRONT*.0004,q+FRONT*.0005,r*.0009,"iron",Color("d6d1bc"),12)
	var d:=RIGHT.rotated(FRONT,rng.randf_range(-.59,.66))
	var b:=FRONT.cross(d)
	for j in 3:
		var a:=d.rotated(FRONT,TAU*j/3.)
		var t:=FRONT.cross(a)
		panel(q+FRONT*.0006+a*(r*.000345),a*(r*.00072),-t*.00042,"iron",Color("686766"))
	panel(p+FRONT*(h*.00050)+d*(r*.00103),FRONT*h*.00082,b*(r*.00054),"paper",Color("bebca8"))

func _power() -> void:
	for i in 6:
		_capacitor(-116,177.+i*12.7,5.1,17.1,i%3==0)
		_capacitor(-134,180.+i*14.,4.25,13.2,i%2==1)
		block(-125,180.+i*13.8,-73,6.7,8.,8.6,Color("747875"),"iron",.34)
	for i in 4:
		_capacitor(-91.+i*14.,260.,4.8,15.2,true)
		var center:=mm(-93.+i*14.,274.,-70.)
		ring(center,FRONT,.0047,.0024,"metal",Color("7d7677"),12,4)
		for j in 7:
			var a:=TAU*j/7
			var axis:=Vector3(cos(a),sin(a),0)
			ring(center+axis*.0047,FRONT.cross(axis),.00247,.000425,"metal",COPPER,7,4)
	for c in [Vector2(-33,260),Vector2(-22,260),Vector2(-18,145),Vector2(-10,135),Vector2(-11,106),Vector2(-9,92),Vector2(4,86),Vector2(3,76),Vector2(29,179),Vector2(56,158)]:
		_capacitor(c.x,c.y,3.74,11.63,c.x<0.)
	# Edge connector: two rows of 12 small pockets and a locking tongue.
	block(63,213,-70,11.8,53.,15.4,Color("d3c7a6"),"plastic",.68)
	block(63,213,-59,10.5,51.2,8.5,CREAM,"plastic",.42)
	for i in 12:
		for j in [-1,1]:
			block(63+j*2.27,190.+i*4.18,-54.45,3.3,3.41,.63,Color("4c473a"),"pc_cable")
	block(69.71,213,-61,2.7,14.8,12.5,COLOR_LATCH,"plastic",.21)

const COLOR_LATCH := Color("dcd2ae")
func _slots() -> void:
	for i in 4:
		var p := [Vector2(-103,143),Vector2(-102,105),Vector2(-102,78),Vector2(-102,52)][i] as Vector2
		var x:=p.x
		var y:=p.y
		var paint:=BLUE if i==0 else CREAM
		var w:=101. if i==0 else 102.2
		block(x,y,-70.6,w,7.2,14.66,paint,"plastic",.42)
		block(x,y,-63.13,w-3.,2.7,.64,BLACK,"pc_cable")
		block(x-31.,y,-62.68,1.94,3.12,.97,paint,"pc_cable")
		block(x+44.,y,-62.68,1.53,3.12,.97,paint,"pc_cable")
		for j in 36:
			block(x-47.+j*2.6,y-1.03,-62.57,.35,.74,.33,GILT,"metal")
		if i==0: block(x+52.,y,-64.,7.42,8.2,5.3,BLUE,"plastic",.91)

func _video() -> void:
	# A modest low-power graphics board with passive cooling and a stamped
	# bracket. The motherboard remains readable above and below the card.
	block(-81,143,-19.,194.,1.74,86.,Color("3a6159"),"pc_cable",.2)
	panel(mm(-81,143.94,-19),RIGHT*.193,FRONT*.085,"board",Color("8da5ac"),Rect2(.023,.037,.81,.391))
	block(-101.5,143,-63.6,94.,1.53,6.27,GOLD,"metal")
	block(-83,143,24.3,181.,2.07,1.1,COPPER,"iron")
	block(-179.,137,-13,1.47,20,105,STEEL,"zinc",.25)
	block(-178.1,143.5,-13,1.37,5.1,105,STEEL,"zinc",.25)
	block(-171.42,135.,5.,14.41,12.42,29.,BLUE,"plastic",.49)
	for z in [-11.,21.]:
		cylinder(mm(-179.,132.,z),mm(-170.,132.,z),.00259,"metal",STEEL,6)
	for j in 4:
		block(-167+j*19,145,-31,10.,2.05,9.,INK,"pc_cable",.18)
	for i in 18:
		block(-164+i*9.19,144.5,15.,3.42,.64,1.65,SOLDER,"metal")
	for x in [-117,-59]:
		for z in [-35,9]:bolt(x,144.11,z,2.27,UP)
	sticker(Vector3(-66,144.1,.5),85.,10.1,VIDEO,RIGHT,FRONT)
	block(-82,139,-16,116.,4.,69.,OLD_FOAM,"iron")
	for i in 28:
		block(-139+i*4.2,132.,-14,.96,13.8,62.,Color("b2a895"),"metal")
	block(-82,127,17.,118.,9.,1.58,Color("353942"),"iron")
	for i in 3:
		block(-130.+i*41,128.,17.94,22.,1.31,.43,Color("80857f"),"metal")

func _cooler() -> void:
	var c:=mm(FAN_X,FAN_Y,0.)
	block(FAN_X,FAN_Y,-74.,62.,62.,6.34,Color("878883"),"zinc",.76)
	block(FAN_X,FAN_Y,-69.,43.,43.,5.2,COPPER,"metal",1.3)
	var back:=c-FRONT*.067
	var front:=c-FRONT*.036
	cylinder(back,front,.021,"iron",Color("898c89"),31)
	for i in 52:
		var a:=TAU*i/52.
		var v:=Vector3(cos(a),sin(a),0.)
		var w:=FRONT.cross(v)
		var r:=.0404 if i%2 else .0383
		# Each fin has a visible crown and two distinct planes. The gap
		# between fins darkens toward the core of the metal heat spreader.
		var p:=back+v*.019
		var q:=back+v*r+w*.003
		var center:=(p+q)*.5
		panel(center+FRONT*.031,q-p,-w*.00110,"metal",Color("cfccc4"))
		panel(center+FRONT*.0155+w*.00053,FRONT*.031,q-p,"iron",Color("838784"))
		panel(center+FRONT*.0155-w*.00053,FRONT*.031,p-q,"iron",Color("898c8b"))
	for j in 4:
		var axis:=RIGHT.rotated(FRONT,PI*.25+j*PI*.5)
		var mount:=c+axis*.05374
		cylinder(mount-FRONT*.077,mount-FRONT*.025,.00447,"pc_cable",INK,10)
		cylinder(mount-FRONT*.026,mount-FRONT*.018,.00547,"plastic",OLD_FOAM,12)
		panel(mount-FRONT*.0178,axis*.007,-FRONT.cross(axis)*.0013,"pc_cable",BLACK)
		wire([Vector3(FAN_X,FAN_Y,-34.)+axis*37.,Vector3(FAN_X,FAN_Y,-34.)+axis*54.],3.,INK,1)
	# Charcoal fan shroud: a hollow wall rather than a solid centre.
	var profile:=PackedVector2Array([Vector2(.0444,-.038),Vector2(.0468,-.0368),Vector2(.0468,-.013),Vector2(.0461,-.0119),Vector2(.0425,-.0119),Vector2(.0417,-.0133),Vector2(.0417,-.038)])
	lathe(c,profile,"plastic",Color("393e42"),44,Basis(RIGHT,PI*.5))
	for j in 4:
		var axis:=RIGHT.rotated(FRONT,.41+j*PI*.5)
		wire([Vector3(FAN_X,FAN_Y,-34.)+axis*12.,Vector3(FAN_X,FAN_Y,-34.)+axis*45.],1.6,BLACK,1)
	# The power lead follows the shroud to the top pin header.
	for j in 3:
		var col:Color=[Color("414a34"),Color("978a32"),Color("554441")][j]
		wire([Vector3(-44,249,-32.+j),Vector3(-47,266,-24.+j),Vector3(-68,278,-38.+j),Vector3(-92,269,-53.+j),Vector3(-91+j*2.2,270,-64)],.78,col,4)
	block(-89,270,-70,10,6,12,CREAM,"plastic",.65)

func _blades() -> void:
	rotor=Node3D.new()
	rotor.name="CPUFan"
	rotor.position=mm(FAN_X,FAN_Y,-.0)
	root.add_child(rotor)
	root=rotor
	# Seven twisted moulded blades, with a lightly dusty leading edge.
	for j in 7:
		var surface:=PackedVector3Array()
		var tint:=PackedColorArray()
		var edge:=PackedVector3Array()
		for q in 7:
			var v:=q/6.
			for i in 10:
				var u:=i/9.
				var a:=TAU*j/7.+.634*u+v*(.69-.193*u)
				var r:=.014+u*(.0271-.0024*pow(v,3))
				var p:=Vector3(cos(a)*r,sin(a)*r,-.025+(.5-v)*(.008+.005*u)+.0032*sin(PI*u)*sin(PI*v))
				surface.append(p)
				if q==0: edge.append(p)
				tint.append(Color("484e55").lerp(Color("ac9c7f"),.08+.22*pow(1.-v,5.0)+rng.randf()*.04))
		drape(surface,10,"pc_fan",WHITE,FULL,false,tint)
		tube(edge,.00043,"pc_fan",Color("847b66"),5)
	cylinder(mm(0,0,-34),mm(0,0,-13),.01622,"plastic",Color("3b4146"),36,.0158)
	ring(mm(0,0,-12.91),FRONT,.01509,.00062,"iron",RESIN,32,5)
	# Circular UV on the spindle sticker.
	var centre := mm(0,0,-12.77)
	var b:=_batch("factory")
	var start:=b.points.size()
	var page:=Vector2(2048,1536)
	var origin:=(SPINDLE.position+SPINDLE.size*.5)/page
	b.add(centre,FRONT,RIGHT,origin,WHITE)
	for i in 36:
		var a:=TAU*i/36.
		var unit:=Vector3(cos(a),sin(a),0.)
		b.add(centre+unit*.01467,FRONT,RIGHT,origin+Vector2(unit.x,-unit.y)*SPINDLE.size*.486/page,WHITE)
		b.tri(start,start+1+(i+1)%36,start+1+i)

func advance_fan(dt:float) -> void:
	# Avoid lockstep with 30/60 Hz and keep the original blade silhouette.
	phase=fposmod(phase+dt*47.7,TAU)
	rotor.rotation.z=phase
