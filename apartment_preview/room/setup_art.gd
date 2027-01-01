extends RefCounted
## Physical equipment shares the existing contact frame. Changing the trim
## or removing the number pad must never shift the W/A/S/D switches.
const Starter:=preload("res://apartment_preview/room/starter_setup.gd")
const Volt:=preload("res://apartment_preview/room/volt_setup.gd")
const Tournament:=preload("res://apartment_preview/room/tournament_setup.gd")
const Mono:=preload("res://apartment_preview/room/mono_setup.gd")
const Curved:=preload("res://apartment_preview/room/curved_display.gd")
const Mount:=preload("res://apartment_preview/room/display_mount.gd")
const U:=Vector3.UP
const R:=Vector3.RIGHT
const F:=Vector3.BACK
const BLACK:=Color("151929")
const TITANIUM:=Color("414a5b")
const ICE:=Color("d4e5f4")
const ACCENTS:=[Color.WHITE,Color("d82c32"),Color("48505b"),Color("9e80fc"),Volt.IRIS]
const SIZES:=[Vector2.ZERO,Vector2(.527,.2964),Curved.MONO_SIZE,Curved.WIDE_SIZE,Vector2(.697,.3920625)]
const STARTER_CENTER:=Vector3(.04+Mount.STARTER_DEPTH,1.006,1.075)
const PRO_CENTER:=Vector3(.302,1.094,1.075)

static func read(n:Node) -> Dictionary:
	while n:
		if n.has_meta("pc_setup"):return n.get_meta("pc_setup")
		n=n.get_parent()
	return {}

static func trim(level:int) -> String:
	return "setup_rgb" if level==4 else "enamel"

static func anchor(node:Node3D,lv:int) -> Dictionary:
	var center:=STARTER_CENTER if lv==1 else PRO_CENTER
	var size:Vector2=SIZES[lv]
	if lv in [2,3]:
		var p:=Curved.MONO_P if lv==2 else Curved.WIDE_P
		center=Vector3(p.z+.04,p.y,1.075-p.x)
	return {"center":node.to_global(center),"size":size,"normal":node.global_basis.x,
		"right":-node.global_basis.z,"up":node.global_basis.y}

static func screen(d,lv:int) -> void:
	if lv in [2,3]:
		d.curved=Curved.new(lv)
		d.curved.screen(d)
		return
	var size:Vector2=SIZES[lv]
	var center:=STARTER_CENTER if lv==1 else PRO_CENTER
	var p:=Vector3(0,center.y,center.x-.04)
	var width:=size.x
	var height:=size.y
	Mount.primary(d,p,size,lv)
	for layer in [["Firmware","post"],["Starting","start"],["Desktop","display"]]:
		d._moving_begin(layer[0])
		d.panel(p,R*(width if layer[0]=="Desktop" else height*1.25),-U*height,layer[1])
		d._moving_end()
	d._moving_begin("Meter")
	for i in 5:d.panel(p+Vector3((i-2)*.004,-.03,.0002),R*.003,-U*.002,"meter_ink",ICE)
	d._moving_end()
	d._moving_begin("Cursor")
	for i in 13:
		var w:=mini(i+1,10) if i<10 else 3
		d.panel(p+Vector3(.00028*w,-i*.00055,.00045),R*.00055*w,-U*.00058,"cursor",ICE)
	d._moving_end()
	d.set_pointer_uv(Vector2(.65,.44))

static func desk(d,lv:int) -> void:
	if lv in [2,3]:_edge_lights(d,lv)
	if lv==2:
		Mono.desk(d)
		return
	if lv==3:
		Tournament.desk(d)
		return
	if lv==4:
		Volt.desk(d)
		return
	if lv==1:d._desk_art_begin("01")
	var accent:=BLACK
	var top:=Vector3(0,.736,.3475)
	var width:=1.65 if lv==1 else 1.50
	if lv==1:Starter.top(d,top,width)
	else:d.box(top,Vector3(width,.038,.695),"case_powder",BLACK,.008)
	d.collider("BattleDesk",top,Vector3(width,.038,.695))
	if lv!=1:d.box(top+Vector3(0,.001,.347),Vector3(width-.017,.006,.003),trim(lv),accent,.001)
	for s:float in [-1.,1.]:
		var x:=s*.675
		if lv==1:
			Starter.foot(d,x)
			continue
		d.box(Vector3(x,.022,.353),Vector3(.062,.04,.624),"metal",BLACK,.01)
		d.box(Vector3(x,.38,.31),Vector3(.067,.69,.095),"metal",TITANIUM,.008)
		d.box(Vector3(x,.227,.31),Vector3(.074,.41,.098),"case_powder",BLACK,.006)
		d.box(Vector3(x,.407,.31),Vector3(.077,.011,.1),trim(lv),accent,.003)
		d.box(Vector3(x,.7,.338),Vector3(.063,.041,.568),"metal",TITANIUM,.003)
		d.collider("GamingLeg",Vector3(x,.37,.31),Vector3(.077,.70,.103))
	# Support the slide-out chassis on the two older fittings.
	if not d.moving_parts.has("Tower") and not d.top_case:
		d.box(Vector3(.566,.05,.334),Vector3(.25,.029,.525),"case_powder",BLACK,.004)
		d.collider("PCCradle",Vector3(.566,.05,.334),Vector3(.25,.029,.525))
	d.box(Vector3(0,.671,.087),Vector3(1.235,.086,.091),"metal",BLACK,.005)
	for i in 192:d.rng.randf()
	if lv==1:d._desk_art_finish()

static func keyboard(d,lv:int,rows:Array) -> void:
	if lv in [2,4]:
		Mono.keyboard(d,rows,lv==4)
		return
	if lv!=1 or d.gear.get("desk")!=1:
		d.shade(Vector3(-.035,.75565,.528),.497,.195,.64)
		d.shade(Vector3(-.035,.7557,.528),.466,.168,.52)
	d.push(Vector3(-.035,.7685,.528),Basis(R,.049))
	d.box(Vector3.ZERO,Vector3(.449,.018,.157),"plastic",BLACK,.004)
	d.box(U*.009,Vector3(.443,.002,.149),"rubber" if lv==1 else "metal",Color("111218") if lv==1 else Color("4a405e"))
	d.box(F*.0788,Vector3(.437,.003,.001),"rubber",BLACK)
	if lv==1:
		for s:float in [-1.,1.]:
			d.box(Vector3(s*.223,0,.001),Vector3(.004,.017,.15),"starter_satin",Color("434552"),.0016)
			for z in [-.068,.068]:
				var bolt:=Vector3(s*.218,.0101,z)
				d.cylinder(bolt,bolt+U*.00075,.0022,"metal",TITANIUM,10)
				d.box(bolt+U*.00083,Vector3(.002,.0002,.00052),"rubber",BLACK)
		d.box(Vector3(.112,.004,-.082),Vector3(.012,.009,.014),"rubber",BLACK,.003)
		d.box(Vector3(0,.004,.079),Vector3(.44,.0014,.001),"case_powder",Color("58606d"))
		# The finish has rubbed through beneath the left hand.
		for i in 12:
			var q:=Vector3(-.171+.006*i,.0091,.0755)
			d.panel(q,R*(.002+.0013*cos(i*2.7)),F*.001-R*.00045,"metal",Color("a39c96"))
		for i in 3:
			d.box(Vector3(.169+i*.012,.0108,-.063),Vector3(.006,.001,.002),"keyboard_led" if i==0 else "rubber",Color("566474"))
	if lv==3:
		# Cancel the plate tilt at the wrist pad. Its foot sits on the mat.
		d.push(Vector3(0,-.005,.112),Basis(R,-.049))
		d.box(U*.002,Vector3(.45,.005,.07),"rubber",BLACK,.002)
		d.box(U*.009,Vector3(.451,.014,.069),"mono_weave",Color("3b3647"),.0065)
		for i in 3:
			d.panel(Vector3(.18+i*.008,.0161,0),R*.005,F*.021-R*.009,"rubber",Color("9d91b4"))
		for side:float in [-1.,1.]:
			d.cylinder(Vector3(-.214,.0158,.026*side),Vector3(.214,.0158,.026*side),.00055,"rubber",TITANIUM,6)
		d.pop()
		for i in 24:
			d.box(Vector3((i-11.5)*.0184,.008,.077),Vector3(.0184,.002,.002),"tournament_light",Tournament.RED.lerp(Tournament.BLUE,i/23.))
		# Knurled roller over the numpad flanked by three media keys.
		d.box(Vector3(.178,.011,-.053),Vector3(.068,.004,.015),"rubber",BLACK,.0018)
		d.cylinder(Vector3(.18,.013,-.053),Vector3(.209,.013,-.053),.005,"metal",TITANIUM,16)
		for i in 10:
			d.ring(Vector3(.182+i*.0028,.013,-.053),R,.005,.00055,"metal",Color("8a8aa8"),12,4)
		for i in 3:
			d.box(Vector3(.151+i*.011,.014,-.053),Vector3(.009,.004,.009),"plastic",TITANIUM,.0015)
	for row:Array in rows:
		d.Keymap.keycap(d,row,lv,.0147+d.rng.randf_range(-.00024,.00024))
	d.pop()

static func mouse(d,lv:int) -> void:
	var col:Color=Color("2e3036") if lv==1 else ACCENTS[lv]
	for s:float in ([] if d.gear.get("desk") in [1,2,3,4] else [-1.,1.]):
		d.box(Vector3(.308,.759,.529+s*.101),Vector3(.226,.002,.002),trim(lv),col)
		d.box(Vector3(.308+s*.113,.759,.529),Vector3(.002,.002,.202),trim(lv),col)
	d._moving_begin("MouseTrim")
	d.push(Vector3(.302,.759,.525),Basis(U,-.13))
	for s:float in [-1.,1.]:
		var path:=PackedVector3Array()
		for i in 17:
			var z:=-.044+.088*i/16.
			var p:Vector3=d._mouse_point(s*PI*.5,z)
			path.append(p+Vector3(.0005*s,0.,0.))
		var tint:=Tournament.RED if s<0. else Tournament.BLUE
		d.tube(path,.00115,"tournament_light" if lv==3 else trim(lv),tint if lv==3 else col,7)
		if lv>1:
			d.ring(Vector3(s*.0036,.026,-.026),R,.00775,.00059,"setup_rgb" if lv==4 else "tournament_light",Color("74d4ed") if lv==2 else tint,24,6)
	if lv>=3:
		for z:float in [-.012,.003]:
			d.push(d._mouse_point(-1.16,z),Basis(F,-.41))
			d.box(Vector3.ZERO,Vector3(.004,.006,.013),"metal",TITANIUM,.0015)
			d.box(-R*.002,Vector3(.001,.002,.008),trim(lv),col,.00045)
			d.pop()
	if lv==1:Starter.mouse(d)
	if lv==2:Mono.mouse(d)
	if lv==3:
		# Match the three slashes on the wrist rest to the curved palm grip.
		for i in 3:
			var stroke:=PackedVector3Array()
			for j in 7:
				stroke.append(d._mouse_point((i-1)*.18+.08-.027*j,.016+.002*j)+U*.00035)
			d.tube(stroke,.0014,"tournament_light",Tournament.RED.lerp(Tournament.BLUE,i*.5),7)
	if lv==4:
		# Staggered vents. The normal must follow the shell even at the heel.
		for j in 5:
			for i in (6 if j%2 else 5):
				var arc:=(i-(2.5 if j%2 else 2.))*.24
				var z:=.011+j*.0068
				var p:Vector3=d._mouse_point(arc,z)
				var across:Vector3=d._mouse_point(arc+.01,z)-p
				var along:Vector3=d._mouse_point(arc,z+.0005)-p
				var n:=along.cross(across).normalized()
				d.cylinder(p-n*.0007,p+n*.00036,.00285,"metal",Color("9493ab"),6,.00252)
				d.cylinder(p+n*.00035,p+n*.0005,.0021,"rubber",BLACK,6)
	d.pop()
	d._moving_end()
	d.moving_parts.MouseTrim.reparent(d.moving_parts.Mouse,false)

static func _edge_lights(d,lv:int) -> void:
	var colours:Array={
		2:[Color("4ae8ff"),Color("8ab6ff"),Color("c483ff")],
		3:[Color("ff367a"),Color("e961ff"),Color("525bff")]
	}[lv]
	var depth:=.707 if lv==2 else .697
	var w:=.845 if lv==2 else .87
	var height:=.733 if lv!=2 else .745
	var glow:=Node3D.new()
	glow.name="EdgeLights"
	d.root.add_child(glow)
	d.moving_parts.EdgeLights=glow
	# Continuous colour across the front lip, side returns and two bias lights.
	for i in 48:
		var t:=(i+.5)/24.
		var tint:Color=colours[int(t)].lerp(colours[int(t)+1],fmod(t,1.))
		d.box(Vector3(w*(t-1.),height,depth),Vector3(w/24.,.009,.003),"edge_rgb",tint)
	for i in 2:
		var s:=2.*i-1.
		var tint:Color=colours[i*2]
		d.box(Vector3(s*w,height,.354),Vector3(.005,.007,.688),"edge_rgb",tint)
		if lv==3:
			d.box(Vector3(s*.771,.721,.351),Vector3(.006,.006,.681),"edge_rgb",tint)
		var x:=s*(.578 if lv==2 else .821)
		if lv!=3:
			d.box(Vector3(x,1.493,.017),Vector3(.009,1.385,.01),"edge_rgb",tint,.002)
		var lamp:=OmniLight3D.new()
		lamp.position=d._place*Vector3(.558*s,.598,.506)
		lamp.light_color=tint
		lamp.light_energy=.49 if lv!=3 else .25
		lamp.light_specular=.18
		lamp.omni_range=1.02
		glow.add_child(lamp)
