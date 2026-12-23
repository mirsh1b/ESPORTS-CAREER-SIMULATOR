extends "res://apartment_preview/room/kit.gd"
## Dining wall, table and lighting in breakfast-table coordinates.
var tier:StringName
const GOLD:=Color("d8ae77")
const CREAM:=Color("f7e6be")
const DARK:=Color("1c3038")

func populate() -> void:
	var wall:=Basis(UP,PI*.5)
	match tier:
		&"starter":
			push(Vector3(4.01,0,.92),wall)
			_spices()
			_pendant(Vector3(.113,2.50,.325),Color("b65839"),.84)
		&"middle":
			push(Vector3(3.08,0,.958),wall)
			_prints()
			_bowl(Vector3(.269,.747,.311))
			_pendant(Vector3(-.193,2.64,.346),Color("587c72"),.66)
		&"high":
			push(Vector3(3.58,0,.917),wall)
			_coffee_bar()
			_bowl(Vector3(.17,.739,.431))
	pop()

func _pendant(at:Vector3,tint:Color,length:float) -> void:
	cylinder(at,at-UP*.039,.045,"iron",DARK)
	cylinder(at,at-UP*length,.0035,"rubber",DARK,8)
	var p:=at-UP*length
	lathe(p,[Vector2(.16,.0),Vector2(.163,.007),Vector2(.133,.025),Vector2(.084,.065),
		Vector2(.043,.124),Vector2(.026,.13),Vector2(.026,.167),Vector2(.002,.167)],"enamel",tint,36)
	ring(p+UP*.004,UP,.16,.004,"metal",GOLD,36)
	ellipsoid(p,Vector3(.126,.027,.126),"bulb",CREAM)
	_warm_pool(p-UP*.066)

func _warm_pool(p:Vector3) -> void:
	var light:=OmniLight3D.new()
	light.position=_place*p
	light.light_energy=.45
	light.light_color=Color("ffce93")
	light.light_specular=.19
	light.omni_range=1.43
	light.omni_attenuation=.82
	root.add_child(light)

func _spices() -> void:
	var p:=Vector3(-.184,1.43,.087)
	box(p,Vector3(.602,.022,.167),"walnut",GOLD,.004)
	for x:float in [-.245,.245]:
		var a:=p+RIGHT*x-FRONT*.076
		cylinder(a-UP*.094,a+FRONT*.114,.006,"metal",DARK,8)
	cylinder(p+Vector3(-.29,.041,.08),p+Vector3(.29,.041,.08),.004,"metal",GOLD)
	for x:float in [-.29,.29]:
		cylinder(p+Vector3(x,.0,.08),p+Vector3(x,.041,.08),.004,"metal",GOLD)
	for i in 5:
		var jar:=p+Vector3((i-2)*.11,.011,0)
		var pigment:Color=[Color("b25b3c"),Color("c39332"),Color("608266"),Color("854c3b"),Color("d7b575")][i]
		cylinder(jar,jar+UP*.108,.042,"ceramic",pigment,20)
		cylinder(jar+UP*.105,jar+UP*.119,.044,"metal",GOLD,20)
		cylinder(jar+UP*.049,jar+UP*.077,.0425,"paper",CREAM,20)
		for j in i+1:
			var x:=(j-i*.5)*.008
			box(jar+Vector3(x,.063,.0426-x*x*11.),Vector3(.003,.011,.002),"paper",DARK)

func _prints() -> void:
	for i in 2:
		var p:=Vector3(-.285+.54*i,1.308,.017)
		box(p,Vector3(.431,.542,.028),"walnut",GOLD,.005)
		box(p+FRONT*.014,Vector3(.406,.515,.004),"paper",CREAM)
		var colour:=Color("cf7951") if i==0 else Color("46736a")
		cylinder(p+Vector3(.057,.104,.018),p+Vector3(.057,.104,.021),.088,"paper",colour,42)
		for j in 8:
			var path:=PackedVector3Array()
			for k in 27:
				var t:=k/26.
				path.append(p+Vector3(.334*(t-.5),-.18+.026*j+.041*sin(t*5.+.14*j+PI*i),.024))
			tube(path,.006,"paper",DARK.lerp(colour,j/8.),6)

func _bowl(p:Vector3) -> void:
	lathe(p,[Vector2(.066,0),Vector2(.075,.008),Vector2(.11,.056),Vector2(.111,.065),
		Vector2(.103,.065),Vector2(.072,.019),Vector2(.001,.019)],"ceramic",CREAM,28)
	ring(p+UP*.064,UP,.108,.0028,"metal",GOLD)
	for i in 4:
		var a:=Basis(UP,i*TAU/3.)
		var fruit:=p+(a.x*.049+UP*.058 if i<3 else UP*.114)
		ellipsoid(fruit,Vector3(.041,.038,.042),"enamel",Color("ee912e") if i!=1 else Color("aab946"))
		cylinder(fruit+UP*.036,fruit+UP*.048,.002,"walnut",DARK,6)
		ellipsoid(fruit+UP*.045+a.x*.016,Vector3(.024,.003,.009),"leaf",Color("5b8a52"),12,5,a)

func _coffee_bar() -> void:
	# The top floor is open plan. The divider sits on the existing bench.
	collider("CoffeeDivider",Vector3(0,1.42,.017),Vector3(1.09,1.37,.048))
	box(Vector3(0,1.42,.005),Vector3(1.09,1.37,.024),"black_glass",DARK,.009)
	for i in 26:
		box(Vector3(-.50+.04*i,1.425,.028),Vector3(.026,1.35,.025),"walnut",Color("956244"),.004)
	for y in [1.315,1.806]:
		box(Vector3(0,y,.131),Vector3(1.08,.025,.225),"iron",DARK,.004)
		box(Vector3(0,y-.014,.203),Vector3(.997,.006,.014),"lamp_lining",CREAM)
		_warm_pool(Vector3(0,y-.07,.224))
	for i in 4:
		var p:=Vector3(-.386+.157*i,1.328,.12)
		cylinder(p,p+UP*.171,.062,"enamel",Color("375453") if i%2 else DARK,24)
		cylinder(p+UP*.166,p+UP*.19,.064,"metal",GOLD,24)
		cylinder(p+UP*.046,p+UP*.098,.063,"paper",CREAM,24)
	for i in 3:
		var p:=Vector3(.22+.092*i,1.328,.146)
		lathe(p,[Vector2(.03,0),Vector2(.04,.074),Vector2(.035,.075),Vector2(.028,.01)],
			"ceramic",CREAM,20)
		ring(p+Vector3(.04,.038,0),FRONT,.019,.004,"ceramic",CREAM,16)
	# Lever espresso machine with gauge and drip tray behind the saucer.
	var base:=Vector3(.083,.74,.138)
	box(base+UP*.144,Vector3(.319,.286,.179),"iron",DARK,.02)
	box(base+Vector3(0,.224,.098),Vector3(.32,.107,.116),"metal",GOLD,.017)
	box(base+Vector3(0,.012,.134),Vector3(.307,.024,.15),"metal",DARK,.009)
	for i in 17:
		box(base+Vector3((i-8)*.016,.025,.148),Vector3(.005,.003,.097),"metal",GOLD)
	var gauge:=base+Vector3(0,.228,.159)
	cylinder(gauge,gauge+FRONT*.005,.037,"ceramic",CREAM,26)
	ring(gauge+FRONT*.006,FRONT,.037,.003,"iron",DARK)
	cylinder(gauge+FRONT*.007,gauge+Vector3(.012,.023,.007),.002,"iron",DARK)
	for x:float in [-.106,.106]:
		var knob:=gauge+RIGHT*x
		cylinder(knob,knob+FRONT*.017,.023,"rubber",DARK)
	cylinder(base+Vector3(0,.172,.12),base+Vector3(0,.137,.12),.04,"metal",GOLD)
	cylinder(base+Vector3(0,.148,.12),base+Vector3(.112,.148,.205),.012,"walnut",GOLD)
