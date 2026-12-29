extends "res://apartment_preview/room/kit.gd"
## All fixed decorations share a batch per finish. Coordinates are local to
## the room, independent of the desk/chair transforms used for hand contacts.
var tier:StringName
var custom_wall:=false

func populate() -> void:
	var desk:int=preload("res://apartment_preview/room/setup_art.gd").read(root).get("desk",0)
	custom_wall=desk in [1,2,4] or (desk==3 and tier!=&"middle")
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
	push(Vector3(.008,1.467,3.407),Basis(UP,PI*.5))
	_pinboard()
	pop()
	_sneakers()
	var foot:=Vector3(1.596,.517,5.235)
	cylinder(foot,foot+UP*.017,.072,"metal",Color("514236"),32)
	var pivot:=foot+Vector3(.042,.267,-.048)
	tube([foot+UP*.012,foot+UP*.213,pivot],.009,"metal",Color("96663e"),12)
	push(pivot,Basis(FRONT,.53))
	lathe(Vector3.ZERO,[Vector2(.092,-.088),Vector2(.093,-.078),Vector2(.05,.024),Vector2(.032,.041),Vector2(.002,.041)],"metal",Color("56402d"),32)
	cylinder(-UP*.089,-UP*.087,.087,"bulb",WHITE,32)
	pop()
	_wash(Vector3(1.44,.698,5.10),Color("ffaf48"),.32,.93)
	_wash(Vector3(.58,.93,5.04),Color("ffad54"),.61,1.55)
	_wash(Vector3(.31,1.81,3.46),Color("ffb968"),.31,1.36)
	push(Vector3(.026,0,2.282),Basis(UP,PI*.5))
	var cord:=PackedVector3Array()
	for i in (31 if custom_wall else 61):
		var t:=i/60.
		var at:=Vector3(-1.61+3.16*t,2.321-.244*absf(sin(t*TAU)),.031)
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
	for x in ([-.82] if custom_wall else [-.82,.78]): _wash(Vector3(x,2.012,.156),Color("ff993d"),.49,1.06)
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
	if not custom_wall:_arch_wall()
	_wash(Vector3(.473,1.49,3.727),Color("ffca83"),.65,1.56)
	_wash(Vector3(.87,2.065,1.981),Color("ffe2aa"),.61,1.75)
	box(Vector3(.282,1.589,3.82),Vector3(.027,.009,.594),"lamp_lining",Color("ffcb8a"))
	# Spun copper pendant over the open shelving.
	push(Vector3(2.612,0,1.41))
	cylinder(UP*2.59,UP*1.951,.005,"rubber",Color("222c32"))
	lathe(UP*1.91,[Vector2(.201,0),Vector2(.204,.009),Vector2(.155,.052),Vector2(.084,.083),
		Vector2(.043,.112),Vector2(.032,.15),Vector2(.005,.15)],"metal",Color("ce8352"),40)
	ellipsoid(UP*1.914,Vector3(.143,.046,.143),"bulb")
	_wash(UP*1.85,Color("ffd19b"),.55,1.28)
	pop()

func _studio() -> void:
	if not custom_wall:_studio_wall()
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
	# Keep the entire relief on the solid pier, including its illuminated edge.
	push(Vector3(.821,0,.108))
	box(UP*1.591,Vector3(1.472,1.716,.029),"metal",Color("d1aa76"),.012)
	box(UP*1.591+FRONT*.02,Vector3(1.451,1.692,.036),"mono_weave",Color("839576"),.017)
	push(Vector3(.038,1.873,.042))
	cylinder(Vector3(.084,.084,.004),Vector3(.084,.084,.022),.211,"lamp_lining",Color("ffad54"),76)
	for band in 3:
		var ridge:=PackedVector3Array()
		for j in 59:
			var u:=j/58.
			var x:=(u-.5)*(.966-.085*band)
			var y:=-.104-.073*band+.071*sin(TAU*u+band*.62)
			ridge.append(Vector3(x,y,.032+.006*band))
		tube(ridge,.017,"lamp_lining",Color("ffda9d"),12)
	pop()
	for x:float in [-.57,.57]:
		_wash(Vector3(x,2.28,.144),Color("ffbd69"),.59,1.25)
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

func _pinboard() -> void:
	box(Vector3.ZERO,Vector3(1.122,.778,.043),"walnut",Color("c19669"),.008)
	box(FRONT*.021,Vector3(1.06,.718,.006),"linen",Color("ad7444"),.002)
	for side in [-1,1]:
		box(Vector3(.54*side,0,.026),Vector3(.021,.746,.018),"walnut",Color("f7c18a"),.003)
		box(Vector3(0,.37*side,.026),Vector3(1.1,.022,.018),"walnut",Color("eba565"),.003)
	# Tilted souvenir prints, pushpins, two play diagrams and a cloth LAN pass.
	for i in 2:
		push(Vector3(-.351,.176-i*.254,.033),Basis(FRONT,.128-.246*i))
		box(Vector3.ZERO,Vector3(.226,.216,.003),"paper",Color("ffeedb"))
		panel(Vector3(0,.012,.002),RIGHT*.204,-UP*.161,"starter_courtyard" if i==0 else "landscape")
		ellipsoid(UP*.098+FRONT*.007,Vector3(.012,.012,.009),"enamel",Color("9d2216"))
		pop()
	for i in 2:
		push(Vector3(-.023+.129*i,.071-.201*i,.037+.009*i),Basis(FRONT,.082-.26*i))
		box(Vector3.ZERO,Vector3(.37,.424,.003),"paper",Color("ffe0b6"))
		var ink:=Color("594641")
		var points:=PackedVector3Array()
		for q:Vector2 in [Vector2(-12,14),Vector2(-12,3),Vector2(-8,3),Vector2(-8,-7),Vector2(-12,-7),Vector2(-12,-15),Vector2(7,-15),Vector2(7,-9),Vector2(14,-9),Vector2(14,9),Vector2(7,9),Vector2(7,14),Vector2(-12,14)]:
			points.append(Vector3(q.x*.01,q.y*.01,.002))
		tube(points,.0022,"paper",ink,5)
		for j in 9:
			var a:=Vector3(.077*sin(j*3.7+i),-.102+.024*j,.003)
			box(a,Vector3(.045,.004,.001),"paper",ink)
			if j%2==0:ring(a+UP*.016,FRONT,.009,.002,"paper",Color("bf4732"),12,4)
		ellipsoid(UP*.189+FRONT*.008,Vector3(.012,.012,.009),"enamel",Color("9d2216"))
		pop()
	for i in 3:
		push(Vector3([-.35,.247,.245][i],[-.26,.224,.097][i],.047),Basis(FRONT,-.12+i*.17))
		box(Vector3.ZERO,Vector3(.155,.095,.002),"paper",Color("e5b34a") if i else Color("ea9076"))
		for j in 4:
			box(Vector3(-.006,.025-.017*j,.0014),Vector3(.108-j*.011,.003,.001),"paper",Color("5a4537"))
		pop()
	for s in [-1,1]:
		tube([Vector3(.424,.309,.044),Vector3(.424+s*.044,.237,.046),Vector3(.43,-.102,.058)],.009,"cotton",Color("b12a21"),8)
	box(Vector3(.43,-.183,.052),Vector3(.107,.161,.006),"rubber",Color("272836"),.003)
	for j in 3:
		box(Vector3(.43,-.209+j*.014,.056),Vector3(.081-.012*j,.006,.001),"paper",Color("eb994a"))
	# Canvas sneakers beneath the board, tucked against the wall near the bag.

func _sneakers() -> void:
	push(Vector3(.209,0,2.218),Basis(UP,1.27))
	for side in [-1,1]:
		push(RIGHT*.062*side,Basis(UP,side*.09))
		box(UP*.019,Vector3(.105,.034,.263),"rubber",Color("e8dcc5"),.016)
		ellipsoid(Vector3(0,.048,0),Vector3(.054,.045,.129),"cotton",Color("252837"))
		ellipsoid(Vector3(0,.072,-.061),Vector3(.052,.053,.068),"cotton",Color("303140"))
		ellipsoid(Vector3(0,.114,-.065),Vector3(.038,.013,.046),"rubber",Color("13121b"))
		for j in 5:
			var p:=Vector3(0,.105-j*.006,-.007+j*.019)
			cylinder(p-RIGHT*.029,p+RIGHT*.029,.0027,"cotton",Color("ebe3d5"),7)
		pop()
	pop()
