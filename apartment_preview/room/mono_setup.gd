extends RefCounted
## T2. Dimensions in desk space. Keep the keyboard switches, mouse and
## physical light switch under the existing first-person hand targets.
const R:=Vector3.RIGHT
const U:=Vector3.UP
const F:=Vector3.BACK
const BLACK:=Color("292a30")
const EDGE:=Color("474850")
const DARK:=Color("0e0f14")
const SNOW:=Color("eff0f3")

static func desk(d) -> void:
	d._desk_art_begin("02")
	var top:=Vector3(0,.742,.353)
	var size:=Vector3(1.69,.026,.706)
	d.box(top,size,"mono_satin",Color("dedfe4"),.005)
	d.collider("MonoDesk",top,size)
	d.box(top-U*.015,Vector3(1.674,.006,.693),"metal",BLACK,.002)
	d.box(top+Vector3(0,-.013,.346),Vector3(1.67,.002,.006),"metal",Color("90939d"),.0008)
	for side:float in [-1.,1.]:
		var x:=side*.775
		for z in [.044,.653]:
			var p:=Vector3(x,.362,z)
			d.box(p,Vector3(.04,.724,.04),"case_powder",BLACK,.002)
			d.box(p-U*.354,Vector3(.043,.016,.043),"rubber",DARK,.002)
			d.collider("MonoLeg",p,Vector3(.04,.724,.04))
			d.shade(Vector3(x,.002,z),.14,.14,.56,true)
		d.box(Vector3(x,.702,.35),Vector3(.04,.046,.64),"metal",BLACK,.002)
	d.box(Vector3(0,.69,.059),Vector3(1.536,.075,.05),"metal",BLACK,.003)
	if not d.top_case:
		d.box(Vector3(.566,.05,.334),Vector3(.25,.029,.525),"case_powder",BLACK,.004)
		d.collider("PCCradle",Vector3(.566,.05,.334),Vector3(.25,.029,.525))
	else:
		d.shade(Vector3(.597,.75552,.47),.342,.464,.66)
	d.shade(Vector3(0,.002,.354),1.81,.94,.46)
	# Neutral backing for the panels, mounted to the desk, independent of the flat.
	d.box(Vector3(0,1.497,.006),Vector3(1.686,1.544,.014),"mono_wall",Color("b1b2b8"),.005)
	# Fluted acoustic strips border the plain grey light panel.
	for side:float in [-1.,1.]:
		d.box(Vector3(.731*side,1.51,.015),Vector3(.22,1.51,.004),"rubber",Color("44464d"))
		for i in 10:
			var p:=Vector3((.632+.022*i)*side,1.51,.024)
			d.box(p,Vector3(.016,1.51,.016),"mono_satin",Color("878991"),.002)
	d.box(Vector3(0,.723,.013),Vector3(1.655,.02,.026),"metal",EDGE,.004)
	d._desk_art_finish()
	_mat(d)
	for i in 192:d.rng.randf()

static func cable_box(d) -> void:
	# Keep the existing wall plug and strip inlet. Hide the plugs behind a
	# vented cover and route their leads together up to the rear crossbar.
	var p:=Vector3(.248,.05,.172)
	_cable_box_housing(d,p)
	# Keep the loom in front of the T3 skirting and acoustic tile peaks.
	var depth:=.105 if d.gear.get("desk")==3 else .049
	d.tube([p+R*.132,Vector3(.405,.058,depth+.035),Vector3(.418,.116,depth),
		Vector3(.418,.621,depth),Vector3(.40,.707,.068)],.009,"pc_cable",BLACK,10,5)
	for y in [.123,.584]:
		d.cylinder(Vector3(.418,y,depth),Vector3(.418,y+.015,depth),.011,"rubber",EDGE,16)

static func _mat(d) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("mat_mono",Vector3(-.005,.7569,.494))],Callable(_native_mat).bind(d),["starter_thread"])
	_mark(d,Vector3(-.005,.7569,.494)+Vector3(.408,.00235,.171),.014,BLACK)

static func _native_mat(d) -> void:
	var p:=Vector3(-.005,.7569,.494)
	d.shade(p-U*.0014,.934,.428,.52)
	d.box(p,Vector3(.900,.0037,.400),"rubber",Color("c6c6ca"),.0018)
	d.panel(p+U*.00192,R*.897,F*.397,"mono_weave",Color("fafaff"),Rect2(0,0,2.25,1.0))
	# Continuous roll around all four radiused corners.
	var seam:=PackedVector3Array()
	for i in 4:
		var angle:=i*PI*.5
		var c:=p+Vector3(signf(cos(angle+.7))*.438,.0019,signf(sin(angle+.7))*.188)
		for j in 9:
			var a:=angle+PI*j/16.
			seam.append(c+.009*Vector3(cos(a),0,sin(a)))
	seam.append(seam[0])
	d.tube(seam,.00114,"starter_thread",Color("9899a4"),8)


static func _mark(d,p:Vector3,r:float,tint:Color) -> void:
	d.ring(p,U,r*.63,r*.15,"rubber",tint,32,8)
	var stem:=p-R*r*1.14
	d.box(stem,Vector3(r*.29,.00038,r*1.46),"rubber",tint,.00012)
	d.cylinder(stem-F*r*1.13,stem-F*r*1.13+U*.00032,r*.19,"rubber",tint,14)

static func _tile(d,p:Vector3,up:bool) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	# A 180-degree turn about local Z creates the inverted triangle.
	var basis := Basis.IDENTITY if up else Basis(F,PI)
	remodel.replace(d,[remodel.specification("rgb_triangle_mono",p,basis)],Callable(_native_tile).bind(d,p,up),["mono_frost"])

static func _native_tile(d,p:Vector3,up:bool) -> void:
	# Two nested clockwise faces leave a narrow metal lip around each diffuser.
	var a:=Vector3(-.10,0,0)
	var b:=Vector3(.10,0,0)
	var tip:=U*.173205*(1. if up else -1.)
	var vertices:=[a,tip,b] if up else [b,tip,a]
	var mid:=tip/3.
	for lit:bool in [false,true]:
		var batch=d._batch("mono_frost" if lit else "mono_satin")
		var index:int=batch.points.size()
		for v:Vector3 in vertices:
			var q:=p+v.lerp(mid,.048 if lit else .005)+F*(.002 if lit else 0.)
			var uv:=Vector2((v.x+.1)*5.,absf(v.y)/.173205)
			batch.add(d._place*q,d._place.basis*F,d._place.basis*R,uv,SNOW)
		batch.tri(index,index+1,index+2)
	for i in 3:
		# Opaque corner caps at the panel junctions.
		var v:Vector3=vertices[i]
		var w:Vector3=vertices[(i+1)%3]
		d.panel(p+(v+w)*.5-F*.006,w-v,F*.012,"mono_satin",Color("bcbcc2"))
		var cap=d._batch("mono_satin")
		var k:int=cap.points.size()
		for q:Vector3 in [v,v.lerp(w,.082),v.lerp(vertices[(i+2)%3],.082)]:
			cap.add(d._place*(p+q+F*.0025),d._place.basis*F,d._place.basis*R,Vector2.ZERO,Color("a7aab2"))
		cap.tri(k,k+1,k+2)

static func _panels(d) -> void:
	var base:=Vector3(-.045,1.49,.03)
	for i in range(-2,3):_tile(d,base+R*i*.20,true)
	for s:float in [-1.,1.]:
		var peak:=base+R*s*.10+U*.173205
		_tile(d,peak,false)
		_tile(d,peak+R*s*.20,false)
		_tile(d,base+R*s*.20,false)
		_tile(d,base+R*s*.40,false)
		_tile(d,peak+R*s*.20,true)
	d.tube([base+R*.2-U*.17-F*.012,Vector3(.155,.759,.018)],.0016,"rubber",Color("a6a6ae"))
	var puck:=Vector3(-.565,.76,.216)
	_puck_housing(d,puck)
	d._moving_begin("Rocker")
	d.cylinder(puck+U*.016,puck+U*.020,.034,"rubber",Color("323338"),36)
	d.ring(puck+U*.0201,U,.030,.00068,"mono_led",SNOW,42,6)
	# A broken circle and stem stay on the moving cap when pressed.
	var arc:=PackedVector3Array()
	for i in 25:
		var a:=lerpf(.58,TAU-.58,i/24.)
		arc.append(puck+Vector3(.007*sin(a),.0202,-.007*cos(a)))
	d.tube(arc,.00072,"mono_led",SNOW,6)
	d.tube([puck+Vector3(0,.0202,-.009),puck+Vector3(0,.0202,0)],.00075,"mono_led",SNOW,6)
	d._moving_end()
	d.shade(puck-U*.0044,.102,.10,.65,true)
	var spot:=SpotLight3D.new()
	d.root.add_child(spot)
	d.desk_light=spot
	var pos:Vector3=d._place*Vector3(-.04,1.775,.195)
	spot.transform=Transform3D(Basis.looking_at(d._place*Vector3(0,.76,.46)-pos,U),pos)
	spot.spot_angle=62.
	spot.spot_range=2.1
	spot.light_color=Color("f7f8ff")
	spot.light_energy=.57
	spot.light_specular=.28
	spot.light_size=.155
	spot.shadow_enabled=true
	spot.shadow_blur=1.9
	var bounce:=OmniLight3D.new()
	d.desk_bounce=bounce
	d.root.add_child(bounce)
	bounce.position=d._place*Vector3(-.045,1.68,.255)
	bounce.light_color=Color("f4f6ff")
	bounce.light_energy=.29
	bounce.omni_range=1.24
	bounce.light_specular=.08
	var fill:=OmniLight3D.new()
	fill.position=d._place*Vector3(-.23,1.26,.94)-bounce.position
	fill.omni_range=1.54
	fill.light_specular=.015
	fill.light_energy=.31
	fill.light_size=.085
	fill.light_color=Color("f7f8ff")
	bounce.add_child(fill)
	# Cool bounce from the white surface keeps the dark bolsters legible at night.
	var reflected:=OmniLight3D.new()
	reflected.position=d._place*Vector3(.14,1.02,1.57)-bounce.position
	reflected.light_color=Color("e1e9ff")
	reflected.light_energy=.24
	reflected.light_size=.32
	reflected.omni_range=1.65
	reflected.light_specular=.075
	reflected.light_size=.07
	bounce.add_child(reflected)
	d.set_lamp(true)

static func _speaker(d,x:float,turn:float) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	var suffix := "_L" if x<0. else "_R"
	remodel.replace(d,[remodel.specification("speaker_mono"+suffix,Vector3(x,.755,.148),Basis(U,turn))],Callable(_native_speaker).bind(d,x,turn),["edge_rgb","tournament_light"])

static func _native_speaker(d,x:float,turn:float) -> void:
	d.push(Vector3(x,.755,.148),Basis(U,turn))
	d.shade(U*.0006,.229,.285,.74)
	d.box(U*.018,Vector3(.183,.036,.218),"rubber",BLACK,.004)
	d.box(U*.207,Vector3(.175,.342,.21),"case_powder",Color("313239"),.007)
	d.box(Vector3(0,.208,.105),Vector3(.168,.337,.009),"mono_satin",BLACK,.004)
	var cone:=Vector3(0,.137,.111)
	# Keep the entire diaphragm in front of the mounting plate.
	var axes:Basis=d._ring_basis(F)
	d.cylinder(cone,cone+F*.001,.077,"metal",EDGE,48)
	var tint:=Color("2de4ff") if x<0. else Color("ad63ff")
	d.ring(cone+F*.003,F,.075,.0018,"edge_rgb",tint,48,7)
	d.lathe(cone,[Vector2(.069,.001),Vector2(.068,.010),Vector2(.064,.014),
		Vector2(.061,.013),Vector2(.058,.010)],"rubber",Color("292930"),48,axes)
	d.lathe(cone,[Vector2(.058,.010),Vector2(.051,.007),Vector2(.036,.003),
		Vector2(.019,.0018)],"speaker_cone",Color("38383f"),48,axes)
	d.ring(cone+F*.010,F,.057,.0008,"metal",EDGE,48,6)
	d.ellipsoid(cone+F*.002,Vector3(.023,.023,.009),"rubber",BLACK,32,14)
	var tweeter:=cone+U*.152
	d.box(tweeter,Vector3(.098,.115,.011),"plastic",Color("47474e"),.004)
	d.ring(tweeter+F*.006,F,.031,.001,"edge_rgb",tint,36)
	d.ring(tweeter+F*.006,F,.024,.004,"rubber",BLACK,36)
	d.ellipsoid(tweeter+F*.005,Vector3(.016,.016,.01),"metal",BLACK,24,12)
	for side:float in [-1.,1.]:
		d.box(tweeter+R*.065*side,Vector3(.014,.093,.009),"rubber",DARK,.002)
		for h:float in [-1.,1.]:
			var screw:=tweeter+R*.038*side+U*.046*h
			d.cylinder(screw+F*.0055,screw+F*.0065,.0029,"metal",DARK,12)
			d.panel(screw+F*.0066,R*.003,-U*.00065,"metal",EDGE)
	for i in 8:
		var a:=i*TAU/8.
		var q:=cone+Vector3(cos(a)*.072,sin(a)*.072,.001)
		d.cylinder(q,q+F*.001,.0026,"metal",DARK,10)
	d.cylinder(Vector3(.069,.018,.109),Vector3(.069,.018,.110),.0015,"tournament_light",Color("85a4ba"),12)
	for i in 3:
		d.panel(Vector3((i-1)*.005,.018,.1092),R*.0028,-U*.008-R*.003,"metal",SNOW)
	d.pop()

static func accessories(d) -> void:
	_panels(d)
	if d.gear.has("secondary") or d.gear.get("monitor") in [3,4]:
		# Keep the portrait arm and the wider T3 bezel clear.
		var side_stand:bool=d.gear.get("secondary")==1
		for x:float in [-.193 if side_stand else -.345,.282]:
			var z:=.341 if x<0. and side_stand else .217
			var y:=.788 if z>.3 else .7845
			_compact_speaker(d,Vector3(x,y,z))
		return
	_speaker(d,-.715,.10)
	_succulent(d)
	_speaker(d,.362,-.16)
	_headset_dock(d)

static func _succulent(d) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("succulent_mono",Vector3(-.462,.755,.145))],Callable(_native_succulent).bind(d))

static func _native_succulent(d) -> void:
	var p:=Vector3(-.462,.755,.145)
	d.shade(p+U*.00065,.159,.148,.49,true)
	d.cylinder(p,p+U*.104,.049,"mono_satin",SNOW,36,.069)
	d.ring(p+U*.104,U,.066,.003,"mono_satin",SNOW,36,6)
	d.cylinder(p+U*.103,p+U*.105,.062,"rubber",Color("29212a"),32)
	for j in 25:
		var turn:=Basis(U,j*2.39996)
		var dir:=turn.x
		var tilt:=.28+.048*j
		var tip:=p+U*.106+(dir*cos(tilt)+U*sin(tilt))*(.099+.018*sin(j*4.))
		var tint:=Color("205950").lerp(Color("98c997"),j/32.)
		var stem:=p+U*.102
		var mid:=stem.lerp(tip,.42)
		d.cylinder(stem,mid,.005,"enamel",tint,7,.018)
		d.cylinder(mid,tip,.018,"enamel",tint,7,.0008)

# Reuse the printed key atlas. Preserve switch centres for the left hand and
# pack the nav column and arrow cluster into the 16-unit 65% footprint.
static func _layout(rows:Array) -> Array:
	var keys:=[]
	for row:Array in rows:
		var x:float=row[0]
		var y:float=row[1]
		if y< -2. or x>3.65:continue
		var copy:=row.duplicate()
		if x==-10.85 and y==-1.24:
			# The top-left switch replaces the tilde with Esc on both compacts.
			copy=rows[0].duplicate()
			copy[1]=y
		if y==1.76 and x>2.:
			copy[0]=1.775
			copy[2]=1.75
		if y==2.76 and x> -1.:
			if x>2.:continue
			copy[0]=-.85+roundf((x+.725)/1.25)
			copy[2]=1.
		keys.append(copy)
	# Source atlas key followed by destination on the compact plate.
	for extra in [[4.5,-1.24,4.15,-1.24],[5.5,-1.24,4.15,-.24],[6.5,-1.24,4.15,.76],[6.5,-.24,4.15,1.76],
			[5.5,1.76,3.15,1.76],[4.5,2.76,2.15,2.76],[5.5,2.76,3.15,2.76],[6.5,2.76,4.15,2.76]]:
		for row:Array in rows:
			if row[0]!=extra[0] or row[1]!=extra[1]:continue
			var copy:=row.duplicate()
			copy[0]=extra[2]
			copy[1]=extra[3]
			keys.append(copy)
			break
	assert(keys.size()==68)
	return keys

static func keyboard(d,rows:Array,volt:=false) -> void:
	var c:=Vector3(-.0626,0,.0146)
	d.shade(Vector3(-.0976,.7591,.5426),.374,.169,.71)
	d.shade(Vector3(-.0976,.7592,.545),.342,.133,.66)
	d.push(Vector3(-.035,.7685,.528),Basis(R,.049))
	d.box(c,Vector3(.316,.016,.112),"eclipse_alloy" if volt else "case_powder",Color("eff2fa") if volt else BLACK,.004)
	d.box(c+U*.008,Vector3(.307,.002,.104),"rubber",DARK,.001)
	# One powered diffuser behind all 68 keycaps, including the moving WASD keys.
	d.panel(c+U*.0091,R*.299,F*.096,"setup_rgb" if volt else "tournament_light",Color("cca3ff") if volt else Color("53768b"))
	d.box(c+F*.056,Vector3(.303,.004,.001),"metal",EDGE)
	if volt:
		for i in 16:
			var tint:=Color("65d9ff").lerp(Color("e57dff"),i/15.)
			d.box(c+Vector3((i-7.5)*.015,0,.0566),Vector3(.014,.002,.0008),"setup_rgb",tint)
	else:
		for side:float in [-1.,1.]:
			d.box(c+Vector3(side*.131,0,.0567),Vector3(.033,.002,.0007),"metal",Color("8caab5"))
		d.push(c+F*.05667,Basis(R,PI*.5))
		_mark(d,Vector3.ZERO,.002,Color("98bcc7"))
		d.pop()
	for side:float in [-1.,1.]:
		d.box(c+R*side*.1579,Vector3(.001,.002,.095),"metal",Color("9596ae"),.0004)
	for row:Array in _layout(rows):
		d.Keymap.keycap(d,row,4 if volt else 2,.0147)
	if not volt:d.box(c+Vector3(.132,.008,.053),Vector3(.01,.001,.001),"tournament_light",Color("8acfee"))
	d.pop()

static func mouse(d) -> void:
	# Close the gap between the shell and the rubber base at the heel.
	d.ellipsoid(Vector3(0,.007,.048),Vector3(.007,.0069,.0051),"rubber",BLACK,16,8)
	for z:float in [-.013,.003]:
		d.push(d._mouse_point(-1.08,z),Basis(F,-.48))
		d.box(Vector3.ZERO,Vector3(.004,.005,.014),"mono_satin",EDGE,.0013)
		d.pop()
	for side:float in [-1.,1.]:
		for i in 7:
			var a:Vector3=d._mouse_point(side*1.17,.009+i*.0033)
			var b:Vector3=d._mouse_point(side*1.49,.013+i*.0033)
			d.cylinder(a,b,.00068,"rubber",Color("484b54"),6)
	var p:Vector3=d._mouse_point(0.,.019)
	var slope:Vector3=d._mouse_point(0.,.021)-p
	d.push(p+U*.00045,Basis(R,-atan2(slope.y,slope.z)))
	_mark(d,Vector3.ZERO,.004,Color("87878c"))
	d.pop()

static func _compact_speaker(d,p:Vector3) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("speaker_horizontal",p)],Callable(_native_compact_speaker).bind(d,p))

static func _native_compact_speaker(d,p:Vector3) -> void:
	d.box(p,Vector3(.18,.059,.071),"rubber",BLACK,.008)
	for s:float in [-1.,1.]:
		var c:=p+Vector3(.053*s,0,.035)
		d.cylinder(c,c+F*.004,.023,"speaker_cone",EDGE,24)
		d.ring(c+F*.004,F,.021,.002,"rubber",DARK,24,6)

static func _headset_dock(d) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("headset_dock_mono",Vector3(.217,.7655,.197))],Callable(_native_dock).bind(d))

static func _native_dock(d) -> void:
	var dock:=Vector3(.217,.7655,.197)
	d.box(dock,Vector3(.101,.021,.082),"rubber",BLACK,.004)
	d.shade(dock-U*.0104,.15,.13,.43)
	for s:float in [-1.,1.]:
		d.push(dock+Vector3(.03*s,.036,0),Basis(F,-s*.59))
		d.box(Vector3.ZERO,Vector3(.012,.077,.055),"plastic",BLACK,.006)
		d.ellipsoid(-R*.009*s,Vector3(.01,.033,.024),"rubber",EDGE,20,10)
		d.pop()


static func _cable_box_housing(d,p:Vector3) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("cable_box",p)],Callable(_native_cable_box_housing).bind(d,p),["tournament_light"])

static func _native_cable_box_housing(d,p:Vector3) -> void:
	d.shade(p-U*.048,.394,.179,.49)
	d.box(p,Vector3(.31,.094,.135),"case_powder",BLACK,.009)
	d.box(p+U*.047,Vector3(.313,.008,.138),"mono_satin",EDGE,.003)
	for i in 14:
		d.panel(p+Vector3(-.106+i*.014,.0512,0),R*.005,F*.067,"rubber",DARK)
	d.box(p+Vector3(.124,.051,.041),Vector3(.014,.002,.003),"tournament_light",Color("708394"))


static func _puck_housing(d,puck:Vector3) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("puck_mono",puck)],Callable(_native_puck_housing).bind(d,puck))

static func _native_puck_housing(d,puck:Vector3) -> void:
	d.cylinder(puck-U*.005,puck+U*.016,.038,"case_powder",BLACK,40)
	d.ring(puck+U*.01,U,.038,.0009,"metal",EDGE,32,6)
