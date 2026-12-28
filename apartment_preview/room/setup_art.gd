extends RefCounted
## Physical equipment shares the existing contact frame. Changing the trim
## or removing the number pad must never shift the W/A/S/D switches.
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
const ACCENTS:=[Color.WHITE,Color("d82c32"),Color("48505b"),Color("9e80fc"),Volt.LIME]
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
		size.x=size.y*16./9.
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
	if lv in [1,4]:
		d._moving_begin("Wallpaper")
		d.panel(p,R*width,-U*height,"starter_courtyard" if lv==1 else "volt_panther")
		d._moving_end()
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
	if lv in [2,3,4]:_edge_lights(d,lv)
	if lv==2:
		Mono.desk(d)
		return
	if lv==3:
		Tournament.desk(d)
		return
	if lv==4:
		Volt.desk(d)
		return
	var accent:=BLACK
	var top:=Vector3(0,.736,.3475)
	var width:=1.42
	d.box(top,Vector3(width,.038,.695),"walnut",Color("664f45"),.008)
	_starter_desk(d,width)
	d.collider("BattleDesk",top,Vector3(width,.038,.695))
	d.box(top+Vector3(0,.001,.347),Vector3(width-.017,.006,.003),trim(lv),accent,.001)
	for s:float in [-1.,1.]:
		var x:=s*.675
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

static func _starter_desk(d,width:float) -> void:
	# A shallow upholstered screen clamped to the rear edge, behind the lamp and VESA arm.
	var center:=Vector3(0,1.139,.008)
	d.box(center,Vector3(width,.89,.018),"case_powder",Color("25272e"),.006)
	for s:float in [-1.,1.]:
		d.box(center+R*s*(width*.5-.006),Vector3(.013,.889,.026),"walnut",Color("7d5a41"),.004)
		d.box(Vector3(s*.54,.712,.023),Vector3(.054,.072,.036),"metal",TITANIUM,.004)
	for i in 3:
		var w:=(width-.028)/3.
		var p:=center+R*(i-1)*w+F*.014
		d.box(p,Vector3(w-.003,.803,.012),"starter_felt",Color("5d616b"),.005)
		d.panel(p+F*.0062,R*(w-.013),-U*.793,"starter_felt",Color("595963"),Rect2(0,0,3.8,6.6))
	d.box(center+U*.407+F*.013,Vector3(width-.024,.009,.014),"metal",Color("44434a"),.003)
	d.box(Vector3(0,.719,.69),Vector3(width-.022,.003,.008),"metal",Color("836649"),.001)
	d.shade(Vector3(0,.0013,.345),width+.21,.91,.34)

static func keyboard(d,lv:int,rows:Array) -> void:
	if lv in [2,4]:
		Mono.keyboard(d,rows,lv==4)
		return
	var width:=.449
	var shift:=(width-.449)*.5
	var accent:Color=ACCENTS[lv]
	if lv==1:
		d.shade(Vector3(-.035,.75565,.528),.497,.195,.64)
		d.shade(Vector3(-.035,.7557,.528),.466,.168,.52)
	d.push(Vector3(-.035,.7685,.528),Basis(R,.049))
	d.box(Vector3(shift,0,0),Vector3(width,.018,.157),"plastic",BLACK,.004)
	var plate:=BLACK if lv==1 else accent
	d.box(Vector3(shift,.009,0),Vector3(width-.006,.002,.149),trim(lv),plate)
	d.box(Vector3(shift,0,.0788),Vector3(width-.012,.003,.001),trim(lv),plate)
	if lv==1:
		d.box(Vector3(0,.004,.079),Vector3(.44,.0014,.001),"case_powder",Color("58606d"))
		for i in 3:
			d.box(Vector3(.169+i*.012,.0108,-.063),Vector3(.006,.001,.002),"keyboard_led" if i==0 else "rubber",Color("566474"))
	if lv==3:
		d.box(Vector3(0,-.006,.113),Vector3(.456,.023,.076),"rubber",Color("292532"),.010)
		d.box(Vector3(0,.009,.078),Vector3(.443,.002,.001),"tournament_light",Tournament.RED)
		d.box(Vector3(.171,.012,-.066),Vector3(.053,.005,.009),"metal",TITANIUM,.002)
	var switches:={"W":Vector2(-8.35,-.24),"A":Vector2(-9.10,.76),"S":Vector2(-8.10,.76),"D":Vector2(-7.10,.76)}
	for row:Array in rows:
		var x:=float(row[0])*.0187
		var z:=float(row[1])*.0192
		var w:=.0187*float(row[2])-.0017
		var depth:=.0192*float(row[3])-.0017
		var y:float=.0147+d.rng.randf_range(-.00024,.00024)
		if x+w*.5>shift+width*.5:continue
		var key:String=switches.find_key(Vector2(row[0],row[1])) if Vector2(row[0],row[1]) in switches.values() else ""
		if not key.is_empty():d._moving_begin(key)
		var paint:=accent if not key.is_empty() or (w>.09 and lv!=1) else (TITANIUM if row[8] else BLACK)
		d.box(Vector3(x,y,z),Vector3(w,.0105,depth),"plastic",paint,.0016)
		var region:=Rect2(row[4]/2048.,row[5]/640.,row[6]/2048.,row[7]/640.)
		var caps:="keytops_dark" if lv==1 and key.is_empty() else "keytops"
		var tint:=accent if lv==1 and not key.is_empty() else Color.WHITE
		d.panel(Vector3(x,y+.00533,z),R*(w-.0028),F*(depth-.0028),caps,tint,region)
		if lv==3:
			var light:=Color("ff5487").lerp(Color("ac91ff"),clampf(.5+x*2.,0.,1.))
			d.box(Vector3(x,y-.0047,z+depth*.5),Vector3(w*.86,.001,.001),"tournament_light",light)
		if not key.is_empty():d._moving_end()
	d.pop()

static func mouse(d,lv:int) -> void:
	var col:Color=ACCENTS[lv]
	for s:float in ([] if d.gear.has("desk") else [-1.,1.]):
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
		d.tube(path,.0013,trim(lv),col,7)
		if lv>=3:
			d.box(Vector3(s*.030,.015,.006),Vector3(.003,.004,.014),"plastic",TITANIUM,.001)
	if lv==2:Mono.mouse(d)
	if lv==4:
		for i in 5:
			for j in 3:
				var p:Vector3=d._mouse_point((i-2)*.21,.016+j*.009)
				d.cylinder(p,p+U*.0006,.0023,"rubber",BLACK,6)
	d.pop()
	d._moving_end()
	d.moving_parts.MouseTrim.reparent(d.moving_parts.Mouse,false)

static func _edge_lights(d,lv:int) -> void:
	var colours:Array={
		2:[Color("4ae8ff"),Color("8ab6ff"),Color("c483ff")],
		3:[Color("ff367a"),Color("e961ff"),Color("525bff")],
		4:[Color("52ffc5"),Volt.LIME,Color("d9ff14")]
	}[lv]
	var depth:=.708 if lv==2 else .699
	var w:=.837 if lv==2 else .85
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
			d.box(Vector3(s*.771,.717,.351),Vector3(.006,.006,.681),"edge_rgb",tint)
		var x:=s*(.578 if lv==2 else .821)
		if lv!=3:
			d.box(Vector3(x,1.493,.051),Vector3(.009,1.385,.01),"edge_rgb",tint,.002)
		var lamp:=OmniLight3D.new()
		lamp.position=d._place*Vector3(.558*s,.598,.506)
		lamp.light_color=tint
		lamp.light_energy=.49 if lv!=3 else .25
		lamp.light_specular=.18
		lamp.omni_range=1.02
		glow.add_child(lamp)
