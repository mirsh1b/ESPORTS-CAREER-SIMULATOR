extends "res://apartment_preview/room/kit.gd"
## All fixed decorations share a batch per finish. Coordinates are local to
## the room, independent of the desk/chair transforms used for hand contacts.
var tier:StringName
var mono:=false

func populate() -> void:
	var desk:int=preload("res://apartment_preview/room/setup_art.gd").read(root).get("desk",0)
	if desk==1 and tier!=&"middle":return
	mono=desk in [1,2]
	match tier:
		&"starter": _postcards()
		&"middle": _arch()
		&"high": _studio()

func _wash(at:Vector3, tint:Color, energy:float, reach:float) -> void:
	var light:=OmniLight3D.new()
	light.position=_place*at
	light.light_color=tint
	light.light_energy=energy
	light.light_specular=.18
	light.omni_range=reach
	light.omni_attenuation=.72
	root.add_child(light)

func _postcards() -> void:
	push(Vector3(.026,0,1.98),Basis(UP,PI*.5))
	var cord:=PackedVector3Array()
	for i in (31 if mono else 61):
		var t:=i/60.
		var at:=Vector3(-1.61+3.16*t,2.302-.28*absf(sin(t*TAU)),.031)
		cord.append(at)
		if i%3: continue
		cylinder(at,at-UP*.033,.008,"rubber",Color("514838"))
		ellipsoid(at-UP*.044,Vector3(.013,.019,.013),"bulb",WHITE,12,8)
		if i in [6,12,18,24,39]:
			push(at-UP*.121-FRONT*.011,Basis(FRONT,.1*sin(i)))
			box(Vector3.ZERO,Vector3(.133,.178,.002),"paper",Color("ede0c5"))
			panel(UP*.009+FRONT*.002,RIGHT*.117,-UP*.131,"landscape",WHITE,Rect2(.01+i*.017,0,.32,.82))
			box(UP*.082+FRONT*.006,Vector3(.013,.042,.011),"walnut",Color("fae3c2"),.002)
			pop()
	tube(cord,.002,"rubber",Color("453831"),6)
	for x in ([-.82] if mono else [-.82,.78]): _wash(Vector3(x,2.012,.156),Color("ffb564"),.32,1.06)
	pop()
	# A battered analog wall clock to the right of the window.
	push(Vector3(3.296,1.81,.035))
	cylinder(Vector3.ZERO,FRONT*.037,.204,"walnut",Color("c69d69"),48)
	cylinder(FRONT*.038,FRONT*.041,.184,"paper",Color("efe3c1"),48)
	ring(FRONT*.044,FRONT,.19,.008,"metal",Color("b38a4c"),48)
	for i in 60:
		var v:=Basis(FRONT,i*TAU/60.)*UP
		var major:=i%5==0
		cylinder(v*.168+FRONT*.044,v*(.142 if major else .16)+FRONT*.044,.004 if major else .0016,"iron",Color("473530"),6)
	for hand:Vector3 in [Vector3(-.084,.055,.048),Vector3(.046,.124,.054)]:
		cylinder(FRONT*hand.z,hand,.005,"iron",Color("3c3030"))
	cylinder(FRONT*.054,FRONT*.061,.012,"enamel",Color("982e21"))
	pop()

func _arch() -> void:
	if not mono:_arch_wall()
	# Spun copper pendant over the open shelving.
	push(Vector3(2.612,0,1.41))
	cylinder(UP*2.59,UP*1.951,.005,"rubber",Color("222c32"))
	lathe(UP*1.91,[Vector2(.201,0),Vector2(.204,.009),Vector2(.155,.052),Vector2(.084,.083),
		Vector2(.043,.112),Vector2(.032,.15),Vector2(.005,.15)],"metal",Color("ce8352"),40)
	ellipsoid(UP*1.914,Vector3(.143,.046,.143),"bulb")
	_wash(UP*1.85,Color("ffd19b"),.55,1.28)
	pop()

func _studio() -> void:
	if not mono:_studio_wall()
	push(Vector3(.056,0,1.11),Basis(UP,PI*.5))
	# Triptych of shallow metallic sound-wave reliefs on the slatted wall.
	for i in 3:
		push(Vector3((i-1)*.541,1.75,0))
		box(Vector3.ZERO,Vector3(.481,.86,.021),"metal",Color("b29970"),.008)
		box(FRONT*.012,Vector3(.461,.836,.012),"rubber",Color("202534"),.004)
		for j in 21:
			var t:=i*21+j
			var h:=.06+.55*pow(absf(sin(t*.169)*cos(t*.42)),.67)
			box(Vector3(-.20+j*.02,0,.024),Vector3(.011,h,.012),"metal",Color("edc282"),.003)
		pop()
	_wash(Vector3(0,2.224,.25),Color("ffc17b"),.61,1.39)
	pop()

func _arch_wall() -> void:
	# Two-tone acoustic felt and a brass-edged relief over the oak desk.
	push(Vector3(.887,0,.137))
	box(UP*1.632,Vector3(1.472,1.86,.009),"paper",Color("315859"),.004)
	for i in 17:
		box(Vector3(-.682+.085*i,1.577,.012),Vector3(.046,1.72,.016),"walnut",Color("a98664"),.003)
	push(Vector3(.108,1.83,.036))
	cylinder(Vector3.ZERO,FRONT*.036,.447,"rubber",Color("183739"),80)
	ring(FRONT*.039,FRONT,.445,.008,"metal",Color("ecc583"),80)
	cylinder(Vector3(.115,.111,.037),Vector3(.115,.111,.044),.156,"lamp_lining",Color("ffbb71"),56)
	for band in 4:
		var ridge:=PackedVector3Array()
		for j in 57:
			var x:=(j/56.-.5)*(.786-.052*band)
			var y:=-.04-.059*band+.054*sin(13.*x+band*.79)+.035*cos(7.*x-1.6*band)
			ridge.append(Vector3(x,y,.056+.005*band))
		tube(ridge,.012,"enamel",Color("fed595").lerp(Color("65b7ae"),band/3.),9)
	pop()
	_wash(Vector3(.19,1.971,.412),Color("ffe0ac"),.49,1.22)
	pop()

func _studio_wall() -> void:
	push(Vector3(.051,0,3.12),Basis(UP,PI*.5))
	box(UP*1.618,Vector3(1.637,1.757,.014),"rubber",Color("172331"),.006)
	# Staggered padded panels and a recessed double-chevron light.
	for j in 4:
		for i in 6:
			var inset:=.014+.007*sin(i*2.53+j*.78)
			box(Vector3(-.665+i*.266,1.016+j*.419,inset),Vector3(.258,.411,.026),"speaker_cone",
				Color("213042").lerp(Color("48556a"),.5+.45*cos(i+j*3.1)),.012)
	for i in 2:
		var center:=Vector3(-.29+.276*i,1.904,.065)
		var bar:=PackedVector3Array([center+UP*.216,center+RIGHT*.22,center-UP*.216])
		tube(bar,.027,"metal",Color("718798"),12)
		for j in bar.size(): bar[j]+=FRONT*.021
		tube(bar,.013,"ice_strip" if i==0 else "bulb",WHITE,12)
	for y in [1.357,2.456]:
		box(Vector3(0,y,.048),Vector3(1.596,.034,.035),"metal",Color("394151"),.004)
		box(Vector3(0,y-.012,.067),Vector3(1.574,.009,.006),"ice_strip")
	_wash(Vector3(-.34,1.85,.268),Color("50ddff"),.82,1.38)
	_wash(Vector3(.28,1.87,.238),Color("ffac60"),.65,1.17)
	pop()
