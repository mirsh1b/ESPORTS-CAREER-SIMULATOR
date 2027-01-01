extends "res://apartment_preview/room/desk.gd"
## The Middle room keeps the canonical hand coordinate system but changes
## the furniture and computer. Whole fixture frame is rigid, never scaled.
const SCREEN_W := .5280
const SCREEN_H := .2970
const SCREEN_C := Vector3(.252,1.002,1.075)
const INPUT_STATE := 8438709501826008176
const OAK := Color("bd9b73")
const DARK := Color("454a49")
const CHAR := Color("333735")
const PUTTY := Color("bcc3b3")
const EDGE := Color("67675c")
const PORCELAIN := Color("c8c9bc")
const INK := Color("4a4b43")
const LCD_FRAME := Color("343738")

func populate() -> void:
	gear=Upgrades.read(root)
	push(DESK_POSE,Basis(UP,PI*.5))
	if gear.has("desk"):Upgrades.desk(self,gear.desk)
	else:
		_desk_art_begin("00_middle")
		_carcass()
		_desk_art_finish()
	_fit_tower()
	_fit_display()
	# Pin canonical keycap die before independent furniture changes.
	# Contacts are inherited physically, not faked by re-targeting feet.
	rng.state=INPUT_STATE
	_fit_inputs()
	_fit_accessories()
	_wires()
	marker("LCD_center",Vector3(0,1.002,.212))
	marker("Key_cluster",Vector3(-.144,.789,.53))
	marker("Mouse_rest",Vector3(.302,.789,.525))
	pop()

func monitor_anchor() -> Dictionary:
	if gear.has("monitor"):return Upgrades.anchor(root,gear.monitor)
	return {
		"center":root.to_global(SCREEN_C),"size":Vector2(SCREEN_W,SCREEN_H),
		"right":-root.global_basis.z,"up":root.global_basis.y,"normal":root.global_basis.x
	}

func _carcass() -> void:
	# European 1420 x 694 mm work top: paler bevel, laminate core and
	# powder-coated steel sides. The brace patch remains wall-clear.
	var top:=Vector3(0,.7341,.3475)
	box(top,Vector3(1.424,.0418,.695),"middle_wood",OAK,.0086,1.09)
	panel(Vector3(0,.75517,.3475),RIGHT*1.407,FRONT*.678,"middle_wood",Color("d4b68f"),
		Rect2(0,0,2.1,1.08))
	box(Vector3(0,.74,.6938),Vector3(1.416,.0148,.0048),"middle_wood",Color("d2b798"),.0017)
	for s in [-1,1]:
		var f:=float(s)
		var xx:=.647*f
		for z in [.117,.606]:
			box(Vector3(xx,.367,z),Vector3(.041,.701,.041),"middle_shaft",DARK,.0031,1.04)
			box(Vector3(xx,.013,z),Vector3(.054,.025,.052),"rubber",CHAR,.0043)
			shade(Vector3(xx,.00130,z),.094,.088,.43,true)
		box(Vector3(xx,.677,.364),Vector3(.039,.039,.517),"middle_shaft",DARK,.0041)
		box(Vector3(xx,.144,.364),Vector3(.029,.031,.507),"middle_shaft",DARK,.0037)
	box(Vector3(0,.687,.112),Vector3(1.265,.051,.035),"middle_shaft",DARK,.0044)
	box(Vector3(0,.578,.093),Vector3(1.160,.172,.037),"middle_wood",OAK,.0074)
	# Slim disconnected cabinet below the left cheek. A shallow drawer
	# replaces the starter desk's heavy four-joint pedestal.
	var b:=Vector3(-.526,.425,.331)
	box(b,Vector3(.213,.373,.459),"laminate",Color("798d86"),.0072)
	for y in [.365,.530]:
		var tip:=Vector3(b.x,y,.568)
		box(tip,Vector3(.203,.155,.018),"middle_wood",OAK,.0041)
		box(tip+Vector3(0,.033,.014),Vector3(.107,.011,.017),"middle_shaft",Color("747269"),.0038)
	for s in [-1,1]:
		var yy:=Vector3(-.527,.205,.384+.117*float(s))
		box(yy,Vector3(.189,.078,.092),"middle_shaft",DARK,.0040)
	# Short shelf below the modern PC is located for canonical case extraction.
	box(Vector3(.550,.050,.347),Vector3(.289,.027,.577),"middle_wood",OAK,.0031)
	box(Vector3(.550,.025,.365),Vector3(.251,.031,.452),"middle_shaft",DARK,.0041)
	shade(Vector3(0,.00115,.363),1.57,.82,.262)
	collider("WritingSurface",Vector3(0,.731,.3475),Vector3(1.424,.048,.695))
	collider("ShallowCabinet",Vector3(-.526,.418,.331),Vector3(.223,.436,.466))
	collider("RearDeskBrace",Vector3(0,.583,.103),Vector3(1.264,.219,.040))
	collider("SystemShelf",Vector3(.552,.05,.345),Vector3(.292,.028,.578))
	for s in [-1,1]:
		for z in [.117,.606]:
			collider("MetalDeskLeg",Vector3(.647*float(s),.368,z),Vector3(.043,.724,.045))

func _tower() -> void:
	var desk_root:=root
	var desktop_batches:=_batches
	root=Node3D.new()
	root.name="Tower"
	desk_root.add_child(root)
	moving_parts["Tower"]=root
	_batches={}
	push(Vector3(.566,.0645,.546))
	# Matt charcoal mATX with a perforated front and no RGB stripes.
	var case_color:=Color("363a38")
	for x in [-.073,.073]:
		for z in [-.328,-.058]:
			cylinder(Vector3(x,0,z),Vector3(x,.019,z),.015,"rubber",Color("484a46"),15)
	for x in [-.083,.083]:
		box(Vector3(x,.213,.002),Vector3(.029,.387,.030),"middle_abs",case_color,.0064)
	for y in [.041,.377]:
		box(Vector3(0,y,.001),Vector3(.153,.051,.029),"middle_abs",case_color,.0066)
	var slot:=Color("474d49")
	box(Vector3(0,.205,-.016),Vector3(.150,.311,.008),"middle_ink",Color("4b4d46"),.003)
	for n in 38:
		var y:=.072+.00751*float(n)
		var grey:=slot.lerp(Color("747a73"),.153+.10*cos(n*.77))
		box(Vector3(0,y,.013),Vector3(.148,.00167,.004),"middle_shaft",grey,.00064)
	for n in 27:
		var x:=-.072+.00545*float(n)
		box(Vector3(x,.212,.012),Vector3(.00149,.284,.004),"middle_shaft",slot,.00059)
	# Visible intake hub silhouette behind the grille.
	for y in [.120,.279]:
		var p := Vector3(0,y,-.008)
		ring(p,FRONT,.059,.0046,"middle_abs",DARK,35,7)
		cylinder(p-FRONT*.003,p+FRONT*.003,.017,"middle_abs",CHAR,24,.0144)
		for j in 7:
			var a:=TAU*float(j)/7.
			push(p,Basis(FRONT,a))
			box(Vector3(.038,-.012,-.002),Vector3(.042,.013,.004),"middle_abs",Color("565c52"),.0017)
			pop()
	# Old tactile power target in a genuinely different front design.
	var power:=Vector3(0,.197,.016)
	cylinder(power,power+FRONT*.0037,.023,"rubber",CHAR,32)
	ring(power+FRONT*.004,FRONT,.0207,.00147,"metal",Color("7d8378"),32,7)
	_moving_begin("PowerSwitch")
	cylinder(power,power+FRONT*.0084,.0178,"middle_abs",Color("737971"),36,.0171)
	cylinder(power+FRONT*.0084,power+FRONT*.00861,.0169,"middle_abs",Color("84897e"),36)
	_moving_end()
	# Lower I/O row: ports and separate pin lights, not floating sprites.
	for x in [-.047,-.019]:
		box(Vector3(x,.040,.016),Vector3(.0206,.0117,.008),"middle_shaft",Color("71776f"),.0011)
		box(Vector3(x,.040,.0202),Vector3(.0164,.0072,.0014),"middle_ink",CHAR,.00081)
		box(Vector3(x,.0382,.0212),Vector3(.0132,.0018,.0014),"middle_abs",Color("516c83"),.00065)
	for j in 2:
		var x:=.015+.018*float(j)
		cylinder(Vector3(x,.040,.016),Vector3(x,.040,.020),.0053,"middle_shaft",GREY_HEAD(),13)
		cylinder(Vector3(x,.040,.0201),Vector3(x,.040,.02031),.0032,"middle_ink",CHAR,12)
	box(Vector3(-.076,.204,.016),Vector3(.0044,.018,.0027),"case_led",Color("5c7770"),.0012)
	box(Vector3(.076,.204,.016),Vector3(.0044,.014,.0027),"hdd",Color("705d46"),.0012)
	pop()
	if TowerVisuals.attach_legacy(root,"MiddleBezel",Vector3(.400,.0645,.509)):
		TowerVisuals.keep_circuits(_batches)
	_flush("MiddleBezel")
	root=desk_root
	_batches=desktop_batches

func GREY_HEAD() -> Color:
	return Color("8c9483")

func _lcd() -> void:
	# 23.8-inch 16:9 panel, broad VA viewing angle, real stand and back.
	var m:=Color("282b29")
	var fas:=Color("3b403d")
	var s:=SCREEN_W
	var h:=SCREEN_H
	var real_monitor:=preload("res://apartment_preview/room/monitor_assets.gd").add(self,"base_middle",Vector3(0,1.002,.212))
	if not real_monitor:
		box(Vector3(0,.765,.166),Vector3(.214,.018,.175),"middle_abs",fas,.0088)
		box(Vector3(0,.852,.155),Vector3(.032,.169,.054),"middle_shaft",Color("6b7169"),.0066)
		box(Vector3(0,.933,.147),Vector3(.118,.065,.028),"middle_shaft",DARK,.0056)
		box(Vector3(0,1.002,.162),Vector3(.522,.282,.048),"middle_abs",m,.0078)
		box(Vector3(0,1.002,.192),Vector3(s+.022,h+.030,.0347),"middle_abs",LCD_FRAME,.0040)
		for x in [-.251,.251]:
			box(Vector3(x,1.001,.162),Vector3(.0081,.276,.028),"rubber",m,.0028)
		for i in 35:
			var x:=-.246+.0145*float(i)
			box(Vector3(x,1.1549,.170),Vector3(.0085,.0029,.020),"middle_ink",CHAR,.0009)
	panel(Vector3(0,1.002,.21179),RIGHT*s,-UP*h,"lcd_black")
	for data in [["Firmware","post"],["Starting","start"],["Desktop","display"]]:
		_moving_begin(data[0])
		panel(Vector3(0,1.002,.212),RIGHT*s,-UP*h,data[1])
		_moving_end()
	_moving_begin("Meter")
	var y_meter:=1.002-h*.137
	for i in 5:
		panel(Vector3((i-2)*.0053,y_meter,.21227),RIGHT*.0046,-UP*.0028,"meter_ink",Color("c5d6d3"))
	_moving_end()
	if not real_monitor:
		for i in 4:
			var x:=.183+.0172*float(i)
			box(Vector3(x,.8419,.210),Vector3(.0112,.0044,.0068),"middle_abs",fas,.0012)
	var led_z:=.2146 if real_monitor else .212
	cylinder(Vector3(.254,.846,led_z-.002),Vector3(.254,.846,led_z),.00195,"lcd_led",Color("8da5a2"),13)
	panel(Vector3(-.218,.8441,.2150 if real_monitor else .2108),RIGHT*.039,-UP*.0045,"middle_shaft",Color("7c8175"))
	# Ports actually terminate the cable behind the stand.
	for i in 2:
		var x:=-.074+.128*float(i)
		if not real_monitor:
			box(Vector3(x,.953,.136),Vector3(.029,.011,.020),"middle_shaft",Color("656b64"),.0021)
			box(Vector3(x,.948,.127),Vector3(.021,.012,.014),"rubber",CHAR,.0024)
		tube([Vector3(x,.946,.124),Vector3(x-.011,.873,.098),Vector3(x+.079,.788,.056),
			Vector3(x+.302,.759,.044),Vector3(.414,.759,.055)],.0021,"rubber",DARK,8,5)
	shade(Vector3(0,.75562,.169),.254,.202,.322)
	collider("Monitor",Vector3(0,.991,.185),Vector3(.551,.337,.064))

func _cursor() -> void:
	_moving_begin("Cursor")
	var pixel:=.000306
	for j in 22:
		var lo:=0 if j<17 else 7+(j-17)/2
		var hi:=j+1 if j<16 else (11 if j==16 else lo+4)
		for i in range(lo,hi):
			var rim:=i==lo or i==hi-1 or j==21 or (j==15 and i>10)
			panel(Vector3((i+.5)*pixel,1.002-(j+.5)*pixel,.21237),RIGHT*pixel,-UP*pixel,"cursor",
				Color("172631") if rim else Color("f6f7ee"))
	_moving_end()
	set_pointer_uv(Vector2(.65,.44))

func set_pointer_uv(uv:Vector2) -> void:
	if gear.has("monitor"):
		super.set_pointer_uv(uv)
		return
	if not moving_parts.has("Cursor"):return
	var p:=uv.clamp(Vector2(.03,.04),Vector2(.94,.94))
	moving_parts.Cursor.position=Vector3(0,(.5-p.y)*SCREEN_H,(.5-p.x)*SCREEN_W)

func _speakers() -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	var specs: Array = []
	for side: int in [-1,1]:
		var suffix := "_L" if side < 0 else "_R"
		specs.append(remodel.specification("speaker_middle"+suffix,Vector3(side*0.319,TABLE,0.142),Basis(UP,-0.13*side)))
	remodel.replace(self,specs,Callable(self,"_native_speakers"),["case_led","print"])

func _native_speakers() -> void:
	# Small textile speakers tucked immediately beside the monitor.
	for s in [-1,1]:
		var p:=Vector3(.319*float(s),TABLE,.142)
		push(p,Basis(UP,-.13*float(s)))
		box(Vector3(0,.051,0),Vector3(.075,.102,.069),"middle_abs",CHAR,.008)
		box(Vector3(0,.051,.033),Vector3(.068,.090,.012),"middle_cloth",Color("666c60"),.0058)
		for y in [.051,.069]:
			ring(Vector3(0,y,.039),FRONT,.016 if y<.06 else .009,.00054,"middle_abs",Color("606961"),22,5)
		if s>0:
			cylinder(Vector3(0,.022,.035),Vector3(0,.022,.040),.007,"middle_abs",Color("73786d"),12)
			cylinder(Vector3(-.014,.021,.039),Vector3(-.014,.021,.041),.00143,"case_led",Color("546d60"),10)
		shade(Vector3(0,.00048,0),.108,.104,.41)
		pop()

func _lamp() -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(self,[remodel.specification("lamp_middle",Vector3(-.609,TABLE,0.166))],Callable(self,"_native_lamp"),["bulb","lamp_lining"])

func _native_lamp() -> void:
	# Small brass lamp with the existing physical rocker location.
	var o:=Vector3(-.609,TABLE,.166)
	var brass:=Color("9e896b")
	lathe(o,[Vector2(.068,.001),Vector2(.069,.007),Vector2(.066,.015),Vector2(.063,.021),
		Vector2(.043,.029),Vector2(.001,.030)],"middle_shaft",brass,28)
	box(o+Vector3(0,.023,.048),Vector3(.019,.011,.026),"rubber",DARK,.003)
	_moving_begin("Rocker")
	box(o+Vector3(0,.031,.048),Vector3(.013,.006,.017),"middle_abs",PUTTY,.001)
	_moving_end()
	var head:=o+Vector3(.133,.388,.096)
	tube([o+UP*.016,o+UP*.264,o+Vector3(.045,.382,.031),head],.009,"middle_shaft",brass,12,6)
	var axis:=Vector3(.33,-.873,.350).normalized()
	var p:=head+axis*.083
	var pose:=_ring_basis(-axis)
	lathe(p,[Vector2(.078,0.),Vector2(.078,.006),Vector2(.067,.029),Vector2(.051,.068),
		Vector2(.030,.087),Vector2(.024,.109),Vector2(.001,.111)],"enamel",
		Color("8c9d8c"),28,pose)
	lathe(p,[Vector2(.001,.074),Vector2(.023,.071),Vector2(.045,.049),Vector2(.067,.019),Vector2(.075,.001)],
		"lamp_lining",Color("d9d4bb"),28,pose)
	ellipsoid(p-axis*.030,Vector3(.022,.035,.022),"bulb",Color("fff0d4"),19,11,pose)
	desk_light=SpotLight3D.new()
	desk_light.name="DeskLamp"
	root.add_child(desk_light)
	desk_light.position=_place*(p+axis*.021)
	desk_light.look_at(root.to_global(_place*Vector3(-.366,TABLE,.435)),Vector3.UP)
	desk_light.light_color=Color("ffdaa7")
	desk_light.light_energy=1.09
	desk_light.spot_angle=53.0
	desk_light.spot_range=1.365
	desk_light.spot_attenuation=1.15
	desk_light.shadow_enabled=true
	desk_light.shadow_bias=.027
	desk_light.shadow_normal_bias=.302
	desk_light.light_size=.029
	desk_bounce=OmniLight3D.new()
	desk_bounce.name="VeneerBounce"
	root.add_child(desk_bounce)
	desk_bounce.position=Vector3(.39,.97,1.52)
	desk_bounce.light_color=Color("ffd1a1")
	desk_bounce.light_energy=.105
	desk_bounce.light_specular=.0
	desk_bounce.omni_range=1.03
	desk_bounce.omni_attenuation=.43

func _notes() -> void:
	# One small grey-green journal, a pen and a ceramic cup on the
	# back half only. The physical no-prop hand brace rectangle is kept.
	push(Vector3(-.432,TABLE,.322),Basis(UP,-.102))
	box(Vector3(0,.008,0),Vector3(.127,.017,.155),"paper",Color("d8d2bb"),.0017)
	box(Vector3(0,.01945,0),Vector3(.131,.004,.161),"middle_cloth",Color("617a76"),.0019)
	panel(Vector3(-.015,.0216,.022),RIGHT*.058,FRONT*.028,"paper",Color("b1baaa"))
	cylinder(Vector3(.056,.026,-.058),Vector3(.056,.026,.067),.0038,"middle_abs",Color("63736d"),10)
	shade(Vector3(0,.00056,0),.172,.198,.38)
	pop()
	var c:=Vector3(-.547,TABLE,.488)
	lathe(c,[Vector2(.001,.0),Vector2(.025,.0),Vector2(.037,.013),Vector2(.040,.059),
		Vector2(.038,.081),Vector2(.036,.087),Vector2(.032,.085),Vector2(.031,.075),
		Vector2(.029,.023),Vector2(0,.019)],"ceramic",PORCELAIN,34)
	tube([c+Vector3(-.036,.067,0),c+Vector3(-.060,.064,0),c+Vector3(-.061,.043,0),
		c+Vector3(-.054,.031,0),c+Vector3(-.036,.026,0)],.0059,"ceramic",PORCELAIN,10,5)
	cylinder(c+UP*.061,c+UP*.0616,.032,"tea",Color("664b37"),26)
	shade(c+UP*.00052,.122,.109,.40,true)

func _wires() -> void:
	# Keep the inherited exact mouse lead coordinates and its affine
	# hinge; only the routes farther away from the contact are new.
	var g:=Vector3(.414,.757,.058)
	ring(g,UP,.020,.00264,"rubber",CHAR,26,8)
	cylinder(g-UP*.003,g+UP*.0014,.0203,"middle_ink",CHAR,24)
	if gear.get("mouse") not in [2,4]:
		_moving_begin("MouseCord")
		tube([Vector3(.309,.771,.475),Vector3(.311,.765,.455),Vector3(.319,.761,.430)],
			.00175,"rubber",DARK,7,4)
		_moving_end()
		tube([Vector3(.319,.761,.430),Vector3(.355,.760,.376),Vector3(.388,.761,.276),
			Vector3(.374,.761,.167),Vector3(.409,.762,.108),g],.00175,"rubber",DARK,8,5)
	if gear.get("keyboard") not in [2,4]:
		tube([Vector3(.112,.773,.452),Vector3(.113,.761,.368),Vector3(.213,.759,.232),
			Vector3(.371,.761,.121),g],.00211,"rubber",CHAR,8,6)
	tube([g-UP*.036,Vector3(.402,.623,.037),Vector3(.38,.518,.026),
		Vector3(.506,.327,.024),Vector3(.561,.121,.043)],.00328,"rubber",DARK,8,7)
	_middle_floor_strip()

func _input_base_profile() -> String:
	return "middle"

func _keyboard() -> void:
	push(Vector3(-.035,.7685,.528),Basis(RIGHT,.049))
	box(Vector3(0,-.003,0),Vector3(.447,.012,.156),"rubber",Color("404541"),.003)
	box(Vector3(0,.002,0),Vector3(.449,.014,.157),"plastic",Color("454b47"),.003)
	panel(UP*.00915,RIGHT*.442,FRONT*.150,"hardware",WHITE,_casing(710,5,1330,452))
	box(Vector3(-.001,.009,0),Vector3(.430,.0013,.126),"rubber",Color("474238"))
	var letters := { "W":Vector2(-8.35,-.24), "A":Vector2(-9.10,.76),
		"S":Vector2(-8.10,.76), "D":Vector2(-7.10,.76) }
	for row: Array in Keymap.KEYS:
		var movable := false
		for label: String in letters:
			if Vector2(row[0],row[1]).is_equal_approx(letters[label]):
				_moving_begin(label)
				movable = true
				break
		var x := float(row[0])*.0187
		var z := float(row[1])*.0192
		var w := .0187*float(row[2])-.0017
		var d := .0192*float(row[3])-.0017
		var tint := Color("565f56") if row[8] else Color("4b514a")
		var y := .0147+rng.randf_range(-.00024,.00024)
		box(Vector3(x,y,z),Vector3(w,.0105,d),"plastic",tint,.0017)
		var region := Rect2(row[4]/2048.0,row[5]/640.0,row[6]/2048.0,row[7]/640.0)
		panel(Vector3(x,y+.00533,z),RIGHT*(w-.0028),FRONT*(d-.0028),"keytops",WHITE,region)
		if movable: _moving_end()
	box(Vector3(.174,.0098,-.052),Vector3(.078,.003,.024),"plastic",Color("646c62"),.001)
	panel(Vector3(.173,.0114,-.048),RIGHT*.065,FRONT*.008,"print",WHITE,_decal(405,888,349,59))
	for i in 3:
		box(Vector3(.150+i*.022,.01185,-.057),Vector3(.004,.0007,.0025),
			"rubber" if i else "keyboard_led",Color("635e4c") if i else Color("37553b"))
	panel(Vector3(-.191,.00939,-.0701),RIGHT*.039,FRONT*.0096,"print",WHITE,_decal(24,903,288,92))
	# Thumb bumps for touch typing on the two home keys.
	for x in [-.114,-.058]:
		box(Vector3(x,.02023,.018),Vector3(.0042,.00052,.001),"plastic",Color("4d594f"))
	pop()


func _mouse() -> void:
	if gear.get("desk") not in [1,2,3,4]:
		_base_mousepad()
	_moving_begin("Mouse")
	push(Vector3(.302,.75898,.525),Basis(UP,-.13))
	var dark := Color("454a46")
	var shell := Color("7b8379")
	if gear.has("mouse"):
		shell=[Color.WHITE,Color("22232a"),Color("22242a"),Color("262637"),Color("e7ebff")][gear.mouse]
	var mould := PackedVector3Array()
	for j in 29:
		var z := lerpf(-.0525,.053,.5-.5*cos(PI*j/28.))
		for k in 13:
			var angle := PI*(.5+k/12.)
			var p := _mouse_point(angle,z)
			mould.append(Vector3(p.x*.988,.00805+cos(angle)*.00794,z))
	drape(mould,13,"rubber",dark)
	var body := PackedVector3Array()
	var under := PackedVector3Array()
	for j in 19:
		var v := float(j)/18.
		for i in 21:
			var u := (float(i)/20-.5)*PI
			body.append(_mouse_point(u,lerpf(HINGE_Z+.00035,.053,1.-pow(1.-v,1.64))))
			under.append(_mouse_point(u,lerpf(-.052,HINGE_Z+.001,v),.00455*(1-v)+.0007))
	drape(body,21,"plastic",shell)
	drape(under,21,"rubber",dark)
	_mouse_skin(false,shell.darkened(.018))
	cylinder(Vector3(-.0038,.026,-.026),Vector3(.0038,.026,-.026),.0081,"rubber",CHARCOAL,24)
	for i in 10:
		var a := PI*i/10
		cylinder(Vector3(-.0038,.026+sin(a)*.008,-.026+cos(a)*.008),
			Vector3(.0038,.026+sin(a)*.008,-.026+cos(a)*.008),.00036,"rubber",Color("766e5f"),5)
	if gear.get("mouse") not in [2,4]:cylinder(Vector3(0,.011,-.049),Vector3(0,.011,-.056),.0032,"rubber",dark,10,.0022)
	shade(Vector3(0,.00048,0),.087,.129,.45,true)
	_moving_end()
	_moving_begin("LeftClick")
	_button_axis = _place.basis.x
	_button_pivot = _place*Vector3(0,.0325,HINGE_Z)
	_mouse_skin(true,shell)
	_moving_end()
	# The pivot above is in the common rest frame. This makes the hinge a
	# child of the sliding shell so that a click and a drag can overlap.
	moving_parts["LeftClick"].reparent(moving_parts["Mouse"],false)
	pop()

func _middle_floor_strip() -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(self,[remodel.specification("floor_strip_middle",Vector3.ZERO)],Callable(self,"_native_middle_floor_strip"))

func _native_middle_floor_strip() -> void:
	box(Vector3(.257,.024,.180),Vector3(.238,.038,.057),"middle_abs",Color("a8a695"),.0043)
	for i in 4:
		var x:=.177+.0503*float(i)
		cylinder(Vector3(x,.043,.180),Vector3(x,.047,.180),.019,"rubber",Color("696b60"),15)
	shade(Vector3(.257,.00137,.18),.306,.118,.31)
