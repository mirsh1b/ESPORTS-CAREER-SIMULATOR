extends "res://apartment_preview/room/desk.gd"

const DISPLAY := Vector2(.490,.276)
const LCD := Vector3(.272,1.055,1.075)
const LAMP := Vector3(.254,.789,1.684)
const PANEL_COAT := Color("39454a")
const WARM_OAK := Color("c3a884")
const COOL_GREY := Color("596263")
const TRIM := Color("777b75")
const CORD := Color("313838")

func populate() -> void:
	top_case=true
	super.populate()

func _carcass() -> void:
	# Quiet fit-out: oiled pale oak, actual endgrain, a rolled alloy cable
	# tray, open knee bay. The bracing hand keeps its measured pressure plane.
	box(Vector3(0,.736,.3475),Vector3(1.50,.038,.695),"desk_oak",WARM_OAK,.0042)
	panel(Vector3(0,.75517,.3475),RIGHT*1.491,FRONT*.689,"desk_oak",Color("d4b895"))
	box(Vector3(0,.740,.6952),Vector3(1.475,.0065,.0029),"desk_edge",Color("9e7c56"),.00065)
	box(Vector3(0,.720,.6918),Vector3(1.472,.0028,.0075),"pc_alloy",COOL_GREY,.00072)
	for s in [-1,1]:
		var x := float(s)*.670
		for z in [.104,.588]:
			box(Vector3(x,.360,z),Vector3(.040,.704,.041),"pc_powder",PANEL_COAT,.0034)
			box(Vector3(x,.012,z),Vector3(.047,.017,.052),"rubber",CORD,.0033)
			shade(Vector3(x,.0018,z),.106,.108,.41,true)
		box(Vector3(x,.704,.342),Vector3(.039,.036,.540),"pc_powder",PANEL_COAT,.0039)
		box(Vector3(x,.155,.342),Vector3(.034,.028,.480),"pc_alloy",COOL_GREY,.0024)
		collider("FrameLeg",Vector3(x,.359,.104),Vector3(.048,.717,.053))
		collider("FrameLegNear",Vector3(x,.359,.588),Vector3(.048,.717,.053))
		for y in [.152,.694]:
			cylinder(Vector3(x,y,.611),Vector3(x,y,.612),.0052,"pc_alloy",TRIM,15)
	box(Vector3(0,.650,.082),Vector3(1.288,.097,.097),"pc_powder",PANEL_COAT,.0041)
	box(Vector3(0,.608,.137),Vector3(1.270,.017,.049),"pc_alloy",COOL_GREY,.0029)
	for i in 12:
		box(Vector3(-.571+i*.101,.653,.132),Vector3(.049,.019,.006),"rubber",CORD,.004)
	shade(Vector3(0,.00115,.353),1.66,.86,.27)
	collider("SolidOak",Vector3(0,.731,.3475),Vector3(1.50,.048,.695))
	collider("CableTray",Vector3(0,.657,.086),Vector3(1.288,.108,.108))
	# Keep exact calibrated per-key micron differences, independent of joinery.
	for i in 192:
		rng.randf()

func _lcd() -> void:
	var y := LCD.y
	var z := LCD.x-.04
	var real_monitor:=preload("res://apartment_preview/room/monitor_assets.gd").add(self,"base_high",Vector3(0,y,z))
	if not real_monitor:
		box(Vector3(0,.763,.156),Vector3(.251,.014,.194),"pc_alloy",PANEL_COAT,.0083)
		box(Vector3(0,.7565,.156),Vector3(.227,.004,.166),"rubber",CORD,.0056)
		box(Vector3(0,.892,.126),Vector3(.043,.250,.034),"pc_powder",PANEL_COAT,.0045)
		box(Vector3(0,.894,.145),Vector3(.036,.220,.008),"pc_alloy",COOL_GREY,.0024)
		ring(Vector3(0,.824,.107),FRONT,.013,.0026,"pc_alloy",PANEL_COAT,18,6)
		box(Vector3(0,1.017,.157),Vector3(.107,.108,.049),"pc_powder",PANEL_COAT,.0051)
		box(Vector3(0,y,z-.0135),Vector3(.510,.296,.0265),"pc_powder",Color("2d3539"),.0043)
		box(Vector3(0,y-.025,z-.032),Vector3(.488,.221,.024),"pc_powder",PANEL_COAT,.0057)
		for i in 22:
			box(Vector3((i-10.5)*.0196,y+.128,z-.027),Vector3(.0112,.0027,.0048),"rubber",CORD,.0010)
		for x in [-.250,.250]:
			box(Vector3(x,y,z),Vector3(.0078,.292,.007),"pc_alloy",PANEL_COAT,.0016)
		for edge in [-1.,1.]:
			box(Vector3(0,y+edge*.143,z+.0008),Vector3(.496,.0096,.0086),"pc_alloy",PANEL_COAT,.0017)
	panel(Vector3(0,y,z-.00033),RIGHT*DISPLAY.x,-UP*DISPLAY.y,"lcd_black",Color("293235"))
	for layer in [["Firmware","post"],["Starting","start"],["Desktop","display"]]:
		_moving_begin(layer[0])
		# Firmware reference artwork is 5:4. Fit it to the centre rather than
		# distort its type; the real HOME handoff uses the 16:9 panel anchors.
		var half := DISPLAY.x if layer[0]=="Desktop" else DISPLAY.y*1.25
		panel(Vector3(0,y,z),RIGHT*half,-UP*DISPLAY.y,layer[1])
		_moving_end()
	_moving_begin("Meter")
	for i in 5:
		panel(Vector3((i-2)*.0036,y-.0309,z+.00022),RIGHT*.00298,-UP*.00271,"meter_ink",Color("85a9af").lerp(WHITE,float(i)/4.))
	_moving_end()
	box(Vector3(.209,y-.140,z+.0034),Vector3(.008,.0029,.0017),"lcd_led",Color("aab6ab"),.00055)
	if not real_monitor:
		for i in 4:
			box(Vector3(.180+i*.017,y-.149,z-.006),Vector3(.009,.0028,.010),"pc_alloy",TRIM,.00045)
		box(Vector3(-.026,y-.111,z-.040),Vector3(.117,.025,.010),"pc_frit",CORD,.0012)
	for x in [-.062,-.023,.024]:
		if not real_monitor:box(Vector3(x,y-.111,z-.043),Vector3(.014,.007,.006),"pc_alloy",TRIM,.0010)
		shade(Vector3(x,.7557,.153),.100,.158,.15,true)
	collider("WideMonitor",Vector3(0,y,z-.020),Vector3(.506,.294,.046))

func _cursor() -> void:
	_moving_begin("Cursor")
	for j in 17:
		for i in range(0,mini(j+1, 13) if j<13 else 4):
			var ink := Color("f4f4eb") if (i>0 and i<j and i<12) else Color("27353c")
			panel(Vector3((i+.5)*.0004,LCD.y-(j+.5)*.0004,LCD.x-.0396),RIGHT*.0004,-UP*.0004,"cursor",ink)
	_moving_end()
	set_pointer_uv(Vector2(.65,.44))

func set_pointer_uv(uv:Vector2) -> void:
	if gear.has("monitor"):
		super.set_pointer_uv(uv)
		return
	if moving_parts.has("Cursor"):
		var st := uv.clamp(Vector2(.04,.04),Vector2(.94,.94))
		moving_parts.Cursor.position=Vector3(0,(.5-st.y)*DISPLAY.y,(.5-st.x)*DISPLAY.x)

func _input_base_profile() -> String:
	return "high"

func _keyboard() -> void:
	push(Vector3(-.035,.7685,.528),Basis(RIGHT,.049))
	box(Vector3(0,-.003,0),Vector3(.447,.012,.156),"rubber",CORD,.003)
	box(Vector3(0,.002,0),Vector3(.449,.014,.157),"pc_alloy",PANEL_COAT,.003)
	box(Vector3(-.001,.009,0),Vector3(.430,.0013,.126),"rubber",Color("222626"))
	var caps := { "W":Vector2(-8.35,-.24), "A":Vector2(-9.10,.76),
		"S":Vector2(-8.10,.76), "D":Vector2(-7.10,.76) }
	for row:Array in Keymap.KEYS:
		var movable := false
		for label:String in caps:
			if Vector2(row[0],row[1]).is_equal_approx(caps[label]):
				_moving_begin(label)
				movable = true
				break
		var x := float(row[0])*.0187
		var z := float(row[1])*.0192
		var w := .0187*float(row[2])-.0017
		var d := .0192*float(row[3])-.0017
		var tint := Color("565d5d") if row[8] else Color("3c4749")
		var y := .0147+rng.randf_range(-.00024,.00024)
		box(Vector3(x,y,z),Vector3(w,.0105,d),"pc_powder",tint,.0017)
		var region := Rect2(row[4]/2048.0,row[5]/640.0,row[6]/2048.0,row[7]/640.0)
		panel(Vector3(x,y+.00533,z),RIGHT*(w-.0028),FRONT*(d-.0028),"pc_legend",WHITE,region)
		if movable: _moving_end()
	box(Vector3(.174,.0098,-.052),Vector3(.078,.003,.024),"pc_alloy",PANEL_COAT,.001)
	for i in 3:
		box(Vector3(.150+i*.022,.01185,-.057),Vector3(.004,.0007,.0025),
			"rubber" if i else "keyboard_led",Color("b1b8ab") if i==0 else CORD)
	for x in [-.114,-.058]:
		box(Vector3(x,.02023,.018),Vector3(.0042,.00052,.001),"pc_powder",TRIM)
	pop()

func _mouse() -> void:
	# Geometry, seam and moving click are byte-for-byte calibrated E.
	super._mouse()
	if gear.has("mouse"):return
	for n in [moving_parts.Mouse,moving_parts.LeftClick]:
		for child in n.get_children():
			if child is MeshInstance3D:
				for i in child.mesh.get_surface_count():
					if child.mesh.surface_get_name(i) in ["plastic","rubber"]:
						child.set_surface_override_material(i,mats.get_surface("mouse_graphite"))

func _speakers() -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	var specs: Array = []
	for side: int in [-1,1]:
		var suffix := "_L" if side < 0 else "_R"
		specs.append(remodel.specification("speaker_high"+suffix,Vector3(side*0.325,TABLE,0.17),Basis(UP,-0.15*side)))
	remodel.replace(self,specs,Callable(self,"_native_speakers"),["case_led","print"])

func _native_speakers() -> void:
	for s in [-1,1]:
		push(Vector3(float(s)*.325,TABLE,.170),Basis(UP,-.15*float(s)))
		box(Vector3(0,.113,0),Vector3(.100,.214,.109),"pc_powder",Color("474d4d"),.014)
		box(Vector3(0,.109,.054),Vector3(.084,.188,.008),"pc_alloy",PANEL_COAT,.004)
		for p in [Vector2(.084,.032),Vector2(.166,.015)]:
			ring(Vector3(0,p.x,.059),FRONT,p.y,.0034,"rubber",CORD,28,8)
			ellipsoid(Vector3(0,p.x,.058),Vector3(p.y*.93,p.y*.93,.009),"pc_powder",Color("323a3f"),30,9)
			ellipsoid(Vector3(0,p.x,.068),Vector3(p.y*.32,p.y*.32,.0025),"pc_alloy",COOL_GREY,21,6)
		box(Vector3(.018,.025,.058),Vector3(.009,.004,.003),"pc_white",Color("ddd3c4"),.0011)
		shade(Vector3(0,.00062,0),.130,.150,.40,true)
		pop()

func _lamp() -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(self,[remodel.specification("lamp_high",Vector3(-.609,TABLE,0.239))],Callable(self,"_native_lamp"),["bulb","lamp_lining"])

func _native_lamp() -> void:
	var base := Vector3(-.609,TABLE,.239)
	box(base+UP*.010,Vector3(.124,.019,.084),"pc_alloy",Color("6b6962"),.0072)
	var pivot := base+Vector3(-.019,.025,-.019)
	var elbow := Vector3(-.592,1.082,.139)
	var fixture := Vector3(-.556,1.264,.330)
	tube([pivot,elbow,fixture],.0086,"pc_powder",PANEL_COAT,10)
	for p in [elbow,fixture]:
		cylinder(p-RIGHT*.011,p+RIGHT*.011,.016,"pc_alloy",COOL_GREY,20)
	box(fixture+Vector3(.077,-.005,.014),Vector3(.239,.017,.045),"pc_alloy",PANEL_COAT,.005)
	panel(fixture+Vector3(.077,-.014,.014),RIGHT* .211,-FRONT*.033,"bulb",Color("eadbcc"))
	_moving_begin("Rocker")
	var point := Vector3(-.609,.780,.214)
	cylinder(point,point+UP*.009,.011,"pc_alloy",TRIM,18,.003)
	_moving_end()
	desk_light=SpotLight3D.new()
	desk_light.name="ReadingBar"
	desk_light.light_color=Color("f9dabb")
	desk_light.light_energy=1.4
	desk_light.spot_range=1.94
	desk_light.spot_angle=64.
	desk_light.shadow_enabled=true
	var origin := _place * (fixture+Vector3(.067,-.019,.014))
	var face := _place * Vector3(-.280,.760,.442)
	desk_light.transform=Transform3D(Basis.looking_at(face-origin,Vector3.UP),origin)
	root.add_child(desk_light)
	desk_bounce=OmniLight3D.new()
	desk_bounce.name="ReadingBarBounce"
	desk_bounce.position=_place*Vector3(-.49,.882,.377)
	desk_bounce.omni_range=.95
	desk_bounce.light_energy=.17
	desk_bounce.light_color=Color("eac39b")
	root.add_child(desk_bounce)
	set_lamp(true)

func _notes() -> void:
	# A graphite field notebook, mechanical pencil and a cup. Keep the
	# left-hand weight bearing patch completely clear.
	push(Vector3(-.574,.758,.408),Basis(UP,.102))
	box(Vector3(0,.008,0),Vector3(.118,.014,.155),"desk_edge",Color("9d956f"),.0014)
	box(Vector3(0,.0165,0),Vector3(.124,.004,.160),"pc_powder",Color("5c6461"),.0014)
	box(Vector3(.055,.0166,0),Vector3(.008,.0043,.160),"rubber",CORD,.00053)
	box(Vector3(.002,.0187,-.033),Vector3(.031,.0003,.012),"pc_alloy",TRIM,.00020)
	cylinder(Vector3(-.071,.009,-.071),Vector3(-.071,.009,.071),.0035,"pc_alloy",COOL_GREY,10)
	cylinder(Vector3(-.071,.009,-.079),Vector3(-.071,.009,-.071),.0014,"pc_alloy",COOL_GREY,10,.0035)
	shade(Vector3(0,.0005,0),.173,.187,.36)
	pop()
	push(Vector3(-.545,.758,.560))
	lathe(Vector3.ZERO,[Vector2(.021,0),Vector2(.033,.005),Vector2(.036,.012),Vector2(.037,.092),
		Vector2(.034,.094),Vector2(.032,.016),Vector2(.023,.011),Vector2(0,.011)],"ceramic",Color("aaa393"),32)
	ring(UP*.091,UP,.036,.0019,"pc_alloy",TRIM,28,6)
	lathe(Vector3.ZERO,[Vector2(.03275,.058),Vector2(.033,.0588),Vector2(.0327,.060),Vector2(0,.060)],"tea",Color("61513e"),32)
	shade(Vector3(0,.0005,0),.101,.102,.41,true)
	pop()

func _wires() -> void:
	if gear.get("desk")==4:
		super._wires()
		return
	var landing := Vector3(.291,.756,.088)
	cylinder(landing,landing+UP*.0025,.020,"pc_alloy",COOL_GREY,22)
	ring(landing+UP*.002,UP,.019,.0014,"rubber",CORD,24,7)
	if gear.get("mouse") not in [2,4]:
		_moving_begin("MouseCord")
		tube([Vector3(.309,.771,.475),Vector3(.311,.765,.455),Vector3(.319,.761,.430)],
			.00175,"pc_braid",CORD,7,5)
		_moving_end()
		tube([Vector3(.319,.761,.430),Vector3(.345,.757,.375),Vector3(.379,.757,.288),Vector3(.343,.758,.160),landing],
			.00175,"pc_braid",CORD,7,6)
	if gear.get("keyboard") not in [2,4]:
		tube([Vector3(.112,.773,.452),Vector3(.097,.758,.411),Vector3(.139,.757,.366),Vector3(.220,.757,.297),
			Vector3(.222,.759,.204),Vector3(.239,.760,.142),landing],.0021,"pc_braid",CORD,7,5)
	for i in 3:
		var x := -.050+i*.038
		var inset:=.038 if gear.get("monitor")==3 else 0.
		tube([Vector3(x,.944,.186-inset),Vector3(x,.934,.174-inset),Vector3(x,.895,.151-inset*.5),Vector3(x,.832,.117),
			Vector3(x+.067,.785,.089),Vector3(x+.134,.759,.071),landing],.0027,"pc_braid",CORD,8,6)
	for i in 3:
		var x := .553+i*.015
		tube([Vector3(x,.850,.284),Vector3(x,.839,.268),Vector3(x,.784,.246),Vector3(x,.758,.212),
			Vector3(x-.057,.758,.143),Vector3(x-.130,.758,.079),landing],.0032,"pc_braid",CORD,8,5)
	box(Vector3(.311,.604,.097),Vector3(.166,.017,.033),"pc_powder",PANEL_COAT,.004)
	for i in 4:
		box(Vector3(.253+i*.038,.613,.107),Vector3(.025,.003,.012),"pc_alloy",COOL_GREY,.002)
