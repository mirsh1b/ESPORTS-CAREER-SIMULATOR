extends RefCounted
## Physical equipment shares the existing contact frame. Changing the trim
## or removing the number pad must never shift the W/A/S/D switches.
const U:=Vector3.UP
const R:=Vector3.RIGHT
const F:=Vector3.BACK
const BLACK:=Color("151929")
const TITANIUM:=Color("414a5b")
const ICE:=Color("d4e5f4")
const ACCENTS:=[Color.WHITE,Color("65b9c9"),Color("9e80fc"),Color("7dffea")]
const SIZES:=[Vector2.ZERO,Vector2(.527,.2964),Vector2(.542,.305),Vector2(.598,.3364)]
const CENTER:=Vector3(.302,1.072,1.075)

static func read(n:Node) -> Dictionary:
	while n:
		if n.has_meta("pc_setup"):return n.get_meta("pc_setup")
		n=n.get_parent()
	return {}

static func trim(level:int) -> String:
	return "setup_rgb" if level==3 else "enamel"

static func anchor(node:Node3D,lv:int) -> Dictionary:
	return {"center":node.to_global(CENTER),"size":SIZES[lv],"normal":node.global_basis.x,
		"right":-node.global_basis.z,"up":node.global_basis.y}

static func screen(d,lv:int) -> void:
	var size:Vector2=SIZES[lv]
	var p:=Vector3(0,CENTER.y,CENTER.x-.04)
	var width:=size.x
	var height:=size.y
	var accent:Color=ACCENTS[lv]
	var edge:=.011-.002*lv
	d.box(Vector3(0,.762,.159),Vector3(.203,.013,.147),"metal",TITANIUM,.005)
	d.cylinder(Vector3(0,.767,.137),Vector3(0,1.141,.137),.018,"metal",BLACK,24)
	d.cylinder(Vector3(0,1.139,.137),Vector3(0,1.147,.137),.019,trim(lv),accent,24)
	d.box(p-F*.065,Vector3(.093,.093,.122),"metal",TITANIUM,.008)
	d.box(p-F*.016,Vector3(width+2.*edge,height+2.*edge,.031),"plastic",BLACK,.006)
	d.panel(p-F*.0002,R*width,-U*height,"lcd_black",BLACK)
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
	for sign_x:float in [-1.,1.]:
		d.box(p+Vector3(sign_x*width*.277,-height*.5-edge*.52,0),Vector3(width*.424,.002,.002),trim(lv),accent)
		if lv==3:
			d.box(p+Vector3(sign_x*(width*.5+.002),0,-.013),Vector3(.004,height*.96,.029),"metal",BLACK,.001)
			d.box(p+Vector3(sign_x*.12,0,-.034),Vector3(.15,.012,.007),"setup_rgb",ICE)
	d.collider("GamingMonitor",p-F*.016,Vector3(width+2.*edge,height+2.*edge,.032))

static func desk(d,lv:int) -> void:
	var accent:Color=ACCENTS[lv]
	var top:=Vector3(0,.736,.3475)
	var width:=1.42 if lv==1 else 1.50
	d.box(top,Vector3(width,.038,.695),"walnut" if lv==1 else "case_powder",Color("b78b66") if lv==1 else BLACK,.008)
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
		if lv>=2:
			d.box(Vector3(x,.234,.36),Vector3(.009,.294,.004),trim(lv),accent,.001)
			d.box(Vector3(s*(width*.5-.004),.736,.345),Vector3(.008,.006,.669),trim(lv),accent)
	# Support the slide-out chassis on the two older fittings.
	if not d.moving_parts.has("Tower") and not d.top_case:
		d.box(Vector3(.566,.05,.334),Vector3(.25,.029,.525),"case_powder",BLACK,.004)
		d.collider("PCCradle",Vector3(.566,.05,.334),Vector3(.25,.029,.525))
	d.box(Vector3(0,.671,.087),Vector3(1.235,.086,.091),"metal",BLACK,.005)
	if lv==3:
		d.box(Vector3(0,.704,.602),Vector3(1.336,.009,.012),"setup_rgb",ICE)
		d.box(Vector3(0,.756,.478),Vector3(.88,.0014,.396),"rubber",Color("202338"))
		for i in 8:
			d.box(Vector3(-.585+i*.013,.757,.65),Vector3(.006,.001,.042),"setup_rgb",ICE)
		var glow:=OmniLight3D.new()
		glow.position=d._place*Vector3(0,.572,.42)
		glow.light_color=Color("735fff")
		glow.omni_range=1.44
		glow.light_energy=.45
		glow.light_specular=.18
		d.root.add_child(glow)
		d.moving_parts["Underlight"]=glow
	for i in 192:d.rng.randf()

static func keyboard(d,lv:int,rows:Array) -> void:
	var width:float=[0.,.449,.371,.305][lv]
	var shift:=(width-.449)*.5
	var accent:Color=ACCENTS[lv]
	d.push(Vector3(-.035,.7685,.528),Basis(R,.049))
	d.box(Vector3(shift,0,0),Vector3(width,.018,.157),"plastic",BLACK,.004)
	d.box(Vector3(shift,.009,0),Vector3(width-.006,.002,.149),trim(lv),accent)
	d.box(Vector3(shift,0,.0788),Vector3(width-.012,.003,.001),trim(lv),accent)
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
		var paint:=accent if not key.is_empty() or w>.09 else (TITANIUM if row[8] or lv<2 else BLACK)
		d.box(Vector3(x,y,z),Vector3(w,.0105,depth),"plastic",paint,.0016)
		var region:=Rect2(row[4]/2048.,row[5]/640.,row[6]/2048.,row[7]/640.)
		d.panel(Vector3(x,y+.00533,z),R*(w-.0028),F*(depth-.0028),"keytops",Color.WHITE,region)
		if not key.is_empty():d._moving_end()
	d.pop()

static func mouse(d,lv:int) -> void:
	var col:Color=ACCENTS[lv]
	for s:float in [-1.,1.]:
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
		if lv>=2:
			d.box(Vector3(s*.030,.015,.006),Vector3(.003,.004,.014),"plastic",TITANIUM,.001)
	if lv==3:
		for i in 5:
			for j in 3:
				var p:Vector3=d._mouse_point((i-2)*.21,.016+j*.009)
				d.cylinder(p,p+U*.0006,.0023,"rubber",BLACK,6)
	d.pop()
	d._moving_end()
	d.moving_parts.MouseTrim.reparent(d.moving_parts.Mouse,false)

static func chair(d,lv:int) -> void:
	var color:Color=ACCENTS[lv]
	var y:=.935+.095*lv
	var back:=Vector3(0,(y+.47)*.5,.249)
	d.box(back,Vector3(.394,y-.47,.076),"chair_twill",BLACK,.032)
	d.box(back-F*.038,Vector3(.301,y-.53,.041),"chair_twill",TITANIUM,.018)
	d.box(Vector3(0,.638,.184),Vector3(.282,.125,.075),"chair_twill",BLACK,.029)
	d.box(Vector3(0,.643,.144),Vector3(.169,.009,.006),"enamel",color,.002)
	for s:float in [-1.,1.]:
		d.cylinder(Vector3(s*.115,.369,.126),Vector3(s*.115,.549,.258),.017,"metal",TITANIUM)
		var x:=s*.185
		d.box(Vector3(x,.728,.196),Vector3(.066,.425,.115),"chair_twill",BLACK,.028)
		d.box(Vector3(x,.719,.136),Vector3(.011,.377,.008),trim(lv),color,.003)
		if lv>=2:
			d.box(Vector3(s*.235,.525,0),Vector3(.03,.24,.055),"metal",TITANIUM,.009)
			d.box(Vector3(s*.235,.647,0),Vector3(.07,.033,.216),"rubber",BLACK,.013)
			d.box(Vector3(x,y-.165,.222),Vector3(.095,.219,.124),"chair_twill",BLACK,.038)
			d.tube(PackedVector3Array([Vector3(x,.537,.29),Vector3(x,y-.19,.291),Vector3(s*.133,y-.039,.291)]),.006,trim(lv),color,8)
		if lv==3:
			d.box(Vector3(s*.072,y-.17,.29),Vector3(.081,.042,.013),"rubber",BLACK,.006)
			d.box(Vector3(s*.072,y-.17,.298),Vector3(.065,.022,.003),"setup_rgb",ICE,.001)
	if lv>=2:
		d.box(Vector3(0,y-.07,.181),Vector3(.254,.111,.083),"chair_twill",BLACK,.03)
		for s:float in [-1.,1.]:
			d.tube(PackedVector3Array([Vector3(s*.035,y-.049,.138),Vector3(0,y-.085,.136),Vector3(-s*.035,y-.049,.138)]),.004,trim(lv),color)
	d.collider("Headrest",back,Vector3(.394,y-.47,.075))
