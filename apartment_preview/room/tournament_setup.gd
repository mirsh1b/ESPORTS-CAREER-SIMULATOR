extends RefCounted

## Studio set, in metres in the desk's local coordinates. The centre of the
## monitor, VESA mount and active mouse area are shared by all three rooms.
const U:=Vector3.UP
const R:=Vector3.RIGHT
const F:=Vector3.BACK
const BLACK:=Color("171624")
const STEEL:=Color("383444")
const DARK:=Color("0c0c14")
const LIT:="tournament_light"
const BLUE:=Color("36a2ff")
const RED:=Color("ff2d78")
static func desk(d) -> void:
	var top:=Vector3(0,.739,.348)
	d.box(top,Vector3(1.74,.032,.696),"case_powder",BLACK,.004)
	d.collider("SteelDesk",top,Vector3(1.74,.032,.696))
	d.box(Vector3(-.016,.7564,.389),Vector3(1.039,.0026,.557),"rubber",Color("21202b"),.001)
	for x:float in [-.534,.502]:
		d.box(Vector3(x,.7578,.389),Vector3(.002,.0006,.556),"plastic",STEEL)
	d.box(Vector3(-.016,.7578,.666),Vector3(1.036,.0007,.002),"rubber",STEEL)
	d.box(Vector3(.0,.756,.068),Vector3(1.5,.008,.083),"metal",STEEL,.003)
	for j in 5:
		for i in 151:
			d.panel(Vector3(-.745+i*.0098+(j%2)*.0049,.76045,.043+j*.012),R*.006,F*.007,"rubber",DARK)
	d.box(Vector3(.0,.759,.122),Vector3(1.48,.008,.012),"metal",DARK,.002)
	for s:float in [-1.,1.]:
		var x:=s*.675
		for dir:float in [-1.,1.]:
			d.push(Vector3(x,.36,.34+dir*.177),Basis(R,-dir*.22))
			d.box(Vector3.ZERO,Vector3(.043,.734,.041),"metal",BLACK,.003)
			d.collider("SteelLeg",Vector3.ZERO,Vector3(.043,.734,.041))
			d.pop()
			d.box(Vector3(x,.011,.34+dir*.255),Vector3(.053,.022,.053),"rubber",DARK,.005)
		d.box(Vector3(x,.296,.34),Vector3(.025,.027,.378),"metal",STEEL,.002)
		d.box(Vector3(x,.706,.338),Vector3(.053,.037,.555),"metal",BLACK,.003)
		d.cylinder(Vector3(x-.023,.295,.34),Vector3(x+.023,.295,.34),.006,"metal",STEEL,14)
	d.box(Vector3(0,.687,.104),Vector3(1.33,.065,.093),"metal",BLACK,.003)
	if not d.top_case:
		d.box(Vector3(.566,.05,.334),Vector3(.25,.029,.525),"case_powder",BLACK,.004)
		d.collider("PCCradle",Vector3(.566,.05,.334),Vector3(.25,.029,.525))
	var host:Node=d.root
	while host and not host.has_meta("tier_id"):host=host.get_parent()
	if not host or host.get_meta("tier_id")!=&"middle":_wall(d)
	var lights:=Node3D.new()
	lights.name="DeskWash"
	d.root.add_child(lights)
	d.moving_parts.DeskWash=lights
	for side:float in [-1.,1.]:
		for high:bool in [false,true]:
			var lamp:=OmniLight3D.new()
			lamp.position=d._place*Vector3(.42*side,1.018 if high else .361,.251 if high else .151)
			lamp.light_color=Color("ff0647") if side<0. else Color("362cff")
			lamp.light_energy=.93 if high else .75
			lamp.omni_range=1.04 if high else 1.36
			lamp.light_specular=.44
			lights.add_child(lamp)
	for i in 192:d.rng.randf()

static func _wall(d) -> void:
	# Four separate sloped facets on each acoustic tile, with recessed joints.
	var batch=d._batch("tournament_wall")
	var radius:=.149
	for row in 7:
		for col in 6:
			var c:=Vector3((col-2.5)*.30,.234+row*.30,.019)
			var corners:=[c+(-R+U)*radius,c+(R+U)*radius,c+(R-U)*radius,c+(-R-U)*radius]
			for face in 4:
				var a:Vector3=corners[face]
				var b:Vector3=corners[(face+1)%4]
				var peak:=c+F*.043
				var n:Vector3=(peak-a).cross(b-a).normalized()
				var value:float=[.36,.71,.99,.81][face]
				if col>2 and face%2==1:value=1.50-value
				var start:int=batch.points.size()
				for point:Vector3 in [a,b,peak]:
					batch.add(d._place*point,d._place.basis*n,d._place.basis*(b-a).normalized(),Vector2.ZERO,Color(value,value,value))
				batch.tri(start,start+1,start+2)
	d.box(Vector3(0,1.134,.009),Vector3(1.802,2.11,.018),"rubber",BLACK,.004)
	d.box(Vector3(0,.048,.045),Vector3(1.80,.092,.057),"plastic",Color("b1aac1"),.005)

static func accessories(d) -> void:
	for x:float in [-.424,.367]:
		var p:=Vector3(x,.819,.325)
		d.cylinder(p-U*.062,p-U*.049,.043,"rubber",BLACK,34)
		d.ring(p-U*.048,U,.041,.002,LIT,BLUE,32,6)
		d.ellipsoid(p,Vector3(.058,.058,.052),"plastic",Color("232231"),28,15)
		d.push(p+U*.015,Basis(R,-.26))
		d.cylinder(F*.041,F*.049,.032,"rubber",DARK,32)
		d.ring(F*.049,F,.026,.004,"speaker_cone",BLACK,32,6)
		d.ellipsoid(F*.049,Vector3(.017,.017,.009),"metal",Color("695261"),24,9)
		d.pop()
		d.ellipsoid(p+Vector3(-.009,-.018,.049),Vector3.ONE*.0014,LIT,Color.WHITE)
	_gamepad(d)
	_lava(d)
	_headphones(d)
	d.push(Vector3(-.47,.764,.567),Basis(U,-.26))
	d.box(Vector3.ZERO,Vector3(.044,.009,.076),"plastic",Color("7e1939"),.004)
	for j in 5:
		for i in 3:
			d.cylinder(Vector3((i-1)*.011,.004,(j-2)*.012),Vector3((i-1)*.011,.006,(j-2)*.012),.003,"rubber",Color("ce8c98"),9)
	d.pop()
	var dial:=Vector3(.249,.769,.288)
	d.box(dial,Vector3(.062,.025,.066),"metal",BLACK,.006)
	d.cylinder(dial+U*.011,dial+U*.028,.023,"metal",STEEL,28)
	d.box(dial+U*.029-F*.016,Vector3(.002,.001,.008),LIT,BLUE)

static func _headphones(d) -> void:
	var foot:=Vector3(-.608,.767,.364)
	d.cylinder(foot-U*.011,foot+U*.006,.064,"metal",BLACK,36)
	d.ring(foot-U*.006,U,.063,.002,LIT,Color("26ff44"),36,8)
	d.cylinder(foot,foot+U*.229,.008,"metal",BLACK,20)
	d.cylinder(foot+U*.229-F*.018,foot+U*.229+F*.052,.009,"rubber",DARK,16)
	d.push(foot+U*.119+F*.037,Basis(U,.22))
	var band:=PackedVector3Array()
	for i in 33:
		var t:float=-1.87+i*3.74/32.
		band.append(Vector3(sin(t)*.083,.024+.095*cos(t),0))
	d.tube(band,.009,"plastic",BLACK,10,1,1.65)
	for s:float in [-1.,1.]:
		d.push(Vector3(s*.071,-.011,0),Basis(F,-s*.44))
		d.ellipsoid(Vector3.ZERO,Vector3(.021,.048,.039),"plastic",DARK,26,13)
		d.ellipsoid(-R*s*.021,Vector3(.015,.046,.039),"rubber",BLACK,26,13)
		d.ring(-R*s*.023,R,.033,.009,"rubber",DARK,24,7)
		d.tube([Vector3(s*.018,0,-.032),Vector3(s*.021,.053,0),Vector3(s*.018,0,.032)],.002,"metal",STEEL,8,7)
		d.pop()
	d.pop()

static func _gamepad(d) -> void:
	d.push(Vector3(-.276,.816,.319),Basis(R,.78))
	d.box(Vector3.ZERO,Vector3(.135,.046,.068),"plastic",BLACK,.021)
	for s:float in [-1.,1.]:
		d.push(Vector3(.052*s,0,.023),Basis(U,s*.26))
		d.ellipsoid(Vector3.ZERO,Vector3(.023,.026,.049),"rubber",DARK,24,12)
		d.pop()
		var stick:=Vector3(.021*s,.023,.013)
		d.cylinder(stick,stick+U*.011,.009,"rubber",STEEL,18)
		d.cylinder(stick+U*.01,stick+U*.014,.011,"rubber",BLACK,18)
	for i in 4:
		var p:=Vector3(.044+.009*cos(i*PI*.5),.021,-.012+.009*sin(i*PI*.5))
		d.cylinder(p,p+U*.005,.0033,"plastic",Color("685567"),14)
	for v in [Vector3(.021,.004,.006),Vector3(.006,.004,.021)]:d.box(Vector3(-.042,.024,-.01),v,"rubber",STEEL,.001)
	d.pop()
	d.box(Vector3(-.276,.771,.311),Vector3(.12,.026,.066),"rubber",DARK,.004)

static func _lava(d) -> void:
	var o:=Vector3(-.65,.755,.151)
	d.lathe(o,[Vector2(.055,0),Vector2(.052,.031),Vector2(.032,.077),Vector2(.045,.15)],"metal",BLACK,40)
	d.lathe(o,[Vector2(.044,.15),Vector2(.048,.19),Vector2(.026,.327)],"lava_glass",Color("ffa235"),40)
	d.lathe(o,[Vector2(.026,.327),Vector2(.015,.387),Vector2(0.,.387)],"metal",BLACK,36)
	for bubble:Vector3 in [Vector3(.001,.17,.002),Vector3(-.012,.194,.006),Vector3(.008,.249,.004),Vector3(-.01,.299,.004)]:
		var radius:=.025 if bubble.y<.27 else .013
		d.ellipsoid(o+bubble,Vector3(radius,radius*1.16,radius),"bulb",Color("ff7c15"),24,13)
	d.box(Vector3(-.609,.762,.214),Vector3(.036,.014,.036),"plastic",BLACK,.003)
	d._moving_begin("Rocker")
	d.cylinder(Vector3(-.609,.767,.214),Vector3(-.609,.788,.214),.009,"metal",STEEL,14)
	d._moving_end()
	d.desk_light=SpotLight3D.new()
	d.desk_light.light_color=Color("ff5930")
	d.desk_light.spot_range=.89
	d.desk_light.spot_angle=68.
	d.desk_light.light_energy=1.25
	d.desk_light.transform=d._place*Transform3D(Basis(R,-PI*.5),o+U*.243)
	d.root.add_child(d.desk_light)
	d.desk_bounce=OmniLight3D.new()
	d.desk_bounce.position=d._place*(o+U*.258)
	d.desk_bounce.light_color=Color("ff4a20")
	d.desk_bounce.light_energy=.78
	d.desk_bounce.omni_range=.58
	d.root.add_child(d.desk_bounce)
	d.set_lamp(true)
