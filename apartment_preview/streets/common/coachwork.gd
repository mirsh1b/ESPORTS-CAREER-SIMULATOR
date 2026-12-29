extends RefCounted
## Street traffic models in metres. +X is the nose, Y=0 is the road.
## Each body is built once, then shared by all vehicles of its type and paint.
const Craft := preload("res://apartment_preview/kitchen/craft.gd")
const AXLE := Basis(Vector3.RIGHT,PI*.5)
const END := Basis(Vector3.BACK,PI*.5)
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
# bumper, half track including the arch, axle offset, tyre radius
const DIM := {
	&"saloon":Vector4(2.12,.834,1.254,.31),
	&"estate":Vector4(2.22,.862,1.32,.323),
	&"fastback":Vector4(2.36,.922,1.406,.349),
	&"crossover":Vector4(2.29,.944,1.365,.371),
	&"wedge":Vector4(2.285,1.004,1.34,.353),
	&"four_by_four":Vector4(2.245,.973,1.43,.414),
	&"tourer":Vector4(2.408,.985,1.433,.358),
}
# Lens span and height. Used for both the actual lamps and the road shader.
const LENSES := {
	&"saloon":Vector2(.59,.643), &"estate":Vector2(.61,.673),
	&"fastback":Vector2(.682,.667), &"crossover":Vector2(.693,.812),
	&"wedge":Vector2(.719,.507), &"four_by_four":Vector2(.702,1.009),
	&"tourer":Vector2(.714,.628)
}
var c := Craft.new()
var car := Node3D.new()
var model: StringName
var length_x: float
var width: float
var axle: float
var radius: float
var lens: Vector2
var ground: float

func make(kind: StringName, body: Material, glass: Material, head: Material, tail: Material) -> ArrayMesh:
	model = kind
	var dim: Vector4 = DIM[kind]
	length_x = dim.x
	width = dim.y
	axle = dim.z
	radius = dim.w
	lens = LENSES[model]
	c.materials.body = body
	c.materials.glass = glass
	c.materials.light = head
	c.materials.red = tail
	c.swatch("trim","12151c",.46,.14,0.,true)
	c.swatch("rubber","191a20",.78)
	c.swatch("alloy","b6bfc7",.26,.61)
	c.swatch("brake","40434a",.46,.45)
	c.swatch("caliper","bd3021",.37,.32)
	c.swatch("plate","e2e1d7",.5)
	var rim := ShaderMaterial.new()
	rim.shader = preload("res://apartment_preview/streets/common/spokes.gdshader")
	rim.set_shader_parameter("hub",Vector2(axle,radius))
	c.materials.rim = rim
	match model:
		&"wedge": _supercar()
		&"four_by_four": _offroad()
		&"saloon",&"estate": _classic()
		_: _modern()
	for s: float in [-1.,1.]:
		for x: float in [-axle,axle]:
			_wheel(x,s)
	c.bake()
	var mesh: ArrayMesh = car.get_child(0).mesh
	mesh.resource_name = String(kind)
	car.free()
	return mesh

# Sections wrap from sill to sill. The bottom of each side panel follows
# the circular wheel opening. Recessed black liners close the wheel wells.
func _shell(hip: float, hood: float, tail: float, clearance: float) -> void:
	ground = clearance
	var xs: Array[float] = [-length_x,-length_x+.118]
	var arch := radius+.038
	for x: float in [-axle,axle]:
		xs.append(x-arch-.034)
		for j in 13:
			xs.append(x-arch*cos(PI*j/12.))
		xs.append(x+arch+.034)
		if x<0.: xs.append(0.)
	xs.append(length_x-.118)
	xs.append(length_x)
	var last: Array[Vector3] = []
	var modern := model in [&"wedge",&"tourer",&"fastback",&"crossover"]
	for x in xs:
		var dx := absf(absf(x)-axle)
		var low := ground
		if dx<=arch+.0001: low = radius+sqrt(maxf(0.,arch*arch-dx*dx))
		var belt := lerpf(hip,hood if x>0. else tail,smoothstep(.53,length_x,absf(x)))
		var edge := smoothstep(length_x-.52,length_x,absf(x))
		var w := width-edge*(.139 if modern else .064)-.035*smoothstep(.21,.60,dx)
		var shoulder := maxf(belt,low+.048)
		var crease := lerpf(low,shoulder,.78)
		var deck := belt+(.03 if modern else .014)
		# Keep the entire tread under the fender even on a descending bonnet.
		var crown := maxf(deck,low+.026)
		var ring: Array[Vector3] = [
			Vector3(x,low,-w+.014), Vector3(x,crease,-w),
			Vector3(x,shoulder-.027,-w+.026),Vector3(x,shoulder,-w+.098),
			Vector3(x,crown,-w+.285),Vector3(x,deck+.012,0.),
			Vector3(x,crown,w-.285),Vector3(x,shoulder,w-.098),
			Vector3(x,shoulder-.027,w-.026),Vector3(x,crease,w),Vector3(x,low,w-.014)]
		if last:
			for j in ring.size()-1:
				c.quad(car,last[j],ring[j],ring[j+1],last[j+1],"body")
			for j in [0,10]:
				var inset := Z*(.258 if j==0 else -.258)
				c.quad(car,last[j],last[j]+inset,ring[j]+inset,ring[j],"trim")
		if is_equal_approx(absf(x),length_x):
			for j in range(1,9):
				var u := ring[j]
				var v := ring[j+1]
				c.quad(car,Vector3(x,ground,u.z),Vector3(x,ground,v.z),v,u,"body")
		last = ring
	c.box(car,Vector3(0,ground+.125,0),Vector3(length_x*2.-.08,.24,width*2.-.48),"trim",.036)
	for s: float in [-1.,1.]:
		c.box(car,Vector3(0,ground+.027,s*(width-.041)),Vector3(2.*(axle-arch),.072,.105),"trim",.018)
		var end_height := hood if s>0 else tail
		c.box(car,Vector3(s*(length_x-.11),(ground+end_height)*.5,0),Vector3(.228,end_height-ground,width*2.-(.415 if modern else .334)),"body",.046)
		for x: float in [-axle,axle]:
			var prev := Vector3.ZERO
			for i in 13:
				var a := PI*i/12.
				var p := Vector3(x+arch*cos(a),radius+arch*sin(a),s*(width-.012))
				if i: c.rod(car,prev,p,.018 if modern else .022,"trim",5)
				prev = p

func _wheel(x: float, s: float) -> void:
	var home := Vector3(x,radius,s*(width-.126))
	var face := Vector3(x,radius,s*(width-.009))
	var classic := model in [&"saloon",&"estate"]
	var rim := radius*(.595 if classic else (.69 if model==&"four_by_four" else .765))
	var axis := AXLE
	c.cyl(car,home,radius,.225,"rubber",24,axis)
	c.cyl(car,face+Z*s*.013,rim,.036,"alloy",24,axis)
	c.cyl(car,face+Z*s*.019,rim-.014,.029,"trim",24,axis)
	if classic:
		c.cyl(car,face+Z*s*.035,rim*.68,.02,"alloy",14,axis)
		c.cyl(car,face+Z*s*.037,rim*.31,.023,"trim",12,axis)
	else:
		c.cyl(car,face+Z*s*.032,rim*.76,.009,"brake",16,axis)
		c.box(car,face+Vector3(-rim*.61,0,s*.035),Vector3(.051,.154,.02),"caliper")
	var count := 8 if classic else (6 if model==&"four_by_four" else 5)
	for j in count:
		var a := TAU*j/count
		var b := Basis(Z,a)
		var p := face+b.x*(rim*.52)+Z*s*.042
		c.box(car,p,Vector3(rim*.89,.034 if not classic else .027,.021),"rim",0.,b)
		if not classic:
			var split := Basis(Z,a+.334)
			c.box(car,p+b.y*(rim*.146),Vector3(rim*.815,.018,.018),"rim",0.,split)
	c.cyl(car,face+Z*s*.054,.057,.032,"trim",12,axis)
	c.cyl(car,face+Z*s*.074,.027,.014,"alloy",9,axis)

# Body-coloured perimeter, smoked glass, pillars and mirror stalks.
func _cabin(base: Vector2, top: Vector2, sill: Vector2, roof: float, half: float, split: bool) -> void:
	var w := width-.102
	c.box(car,Vector3((top.x+top.y)*.5,roof,0),Vector3(top.y-top.x+.054,.072,half*2.+.038),"body",.035)
	for s: float in [-1.,1.]:
		var a := Vector3(base.x,sill.x,s*w)
		var b := Vector3(base.y,sill.y,s*w)
		var e := Vector3(top.y,roof,s*half)
		var d := Vector3(top.x,roof,s*half)
		var depth := .034 if model==&"wedge" else .108
		c.quad(car,a-UP*depth,b-UP*depth,b,a,"body")
		c.quad(car,a,b,e,d,"glass")
		# Tapered rear quarter and black rubber surround.
		var offset := Z*s*.011
		var quarter := .14 if split else .196
		c.quad(car,a+offset,a.lerp(b,quarter)+offset,d.lerp(e,.084)+offset,d+offset,"body")
		c.rod(car,b,e,.051,"trim",6)
		c.rod(car,a,b,.018,"trim",5)
		c.rod(car,d,e,.032,"body",6)
		c.rod(car,a,d,.052,"body",7)
		c.rod(car,b+offset*2.,e+offset*2.,.042,"body",7)
		if split: c.rod(car,a.lerp(b,.53),d.lerp(e,.54),.048,"trim",6)
		var mirror := b+Vector3(-.202,.081,s*.208)
		c.rod(car,b-X*.067,mirror,.026,"trim",6)
		c.egg(car,mirror,Vector3(.093,.063,.098),"trim",8,5)
		var edge := a if s<0. else b
		var ridge := d if s<0. else e
		var left := Vector3(edge.x,edge.y,-w)
		var right := Vector3(edge.x,edge.y,w)
		c.quad(car,left-UP*depth,right-UP*depth,right,left,"body")
		c.quad(car,left,right,
			Vector3(ridge.x,roof,half),Vector3(ridge.x,roof,-half),"glass")
		c.rod(car,left,right,.018,"trim",6)
		if s>0.:
			var blade := edge.lerp(ridge,.092)+X*.012
			for i in 2:
				var pivot := Vector3(edge.x,edge.y,(i-.21)*w)
				var tip := Vector3(blade.x,blade.y,pivot.z-w*.671)
				c.rod(car,pivot,tip,.01,"trim",4)

func _door_seams(side: float, sill: float, coupe: bool) -> void:
	var bottom := ground+.092
	var front := axle-radius-.152
	for x: float in [-front,-.132,front]:
		if coupe and absf(x)<.2: continue
		var z := side*(width-.036)
		var lower := Vector3(.9*x,bottom,z)
		var belt := Vector3(x,sill-.132,z+side*.009)
		c.rod(car,lower,belt,.006,"trim",4)
		c.rod(car,belt,Vector3(x,sill-.037,z-.033*side),.006,"trim",4)

func _plate(side: float, y: float, overhang: float) -> void:
	var p := Vector3(side*(length_x+overhang),y,0)
	c.box(car,p,Vector3(.026,.132,.476),"trim")
	c.box(car,p+X*side*.015,Vector3(.012,.108,.443),"plate")
	for j in 6:
		var glyph := p+Vector3(side*.023,0,(j-2.5)*.061)
		var h := .044 if j in [0,4,5] else .067
		c.box(car,glyph,Vector3(.005,h,.012),"trim")
		if j!=2:
			c.box(car,glyph+Vector3(0,h*.4,.014),Vector3(.005,.01,.031),"trim")
			c.box(car,glyph+Vector3(0,0,.026),Vector3(.005,h*.88,.009),"trim")

func _supercar() -> void:
	_shell(.766,.477,.786,.117)
	_cabin(Vector2(-1.325,1.19),Vector2(-.758,.246),Vector2(.826,.743),1.118,.644,false)
	c.box(car,Vector3(-.257,1.154,0),Vector3(.945,.013,1.064),"trim",.006)
	# Recessed engine cover, transverse slats, twin stays and carbon wing.
	c.box(car,Vector3(-1.745,.831,0),Vector3(.816,.028,1.221),"trim")
	for j in 6:
		c.box(car,Vector3(-1.406-.132*j,.86,0),Vector3(.072,.037,1.154),"body",.009,Basis(Z,-.22))
	c.box(car,Vector3(-2.111,1.003,0),Vector3(.209,.047,1.94),"trim",.021,Basis(Z,-.14))
	c.box(car,Vector3(length_x-.105,.139,0),Vector3(.353,.076,1.879),"trim",.027)
	c.box(car,Vector3(-length_x-.01,.599,0),Vector3(.087,.281,1.645),"trim",.034)
	c.box(car,Vector3(-length_x-.017,.72,0),Vector3(.102,.038,1.564),"red")
	for s: float in [-1.,1.]:
		c.rod(car,Vector3(-1.929,.838,s*.513),Vector3(-2.104,1.,s*.513),.035,"trim",6)
		c.box(car,Vector3(-2.103,1.016,s*.951),Vector3(.216,.119,.024),"body")
		# Triangular side intakes and sharply swept running lights.
		var z := s*(width-.021)
		var lower := Vector3(-.886,.216,z)
		var upper := Vector3(-.99,.733,z)
		var tip := Vector3(-.329,.596,z)
		c.triangle(car,lower,tip,upper,"trim")
		c.rod(car,tip,upper,.027,"body",5)
		c.rod(car,lower,Vector3(.89,.188,z),.026,"body",5)
		c.rod(car,Vector3(.65,.277,z),Vector3(.882,.743,z),.007,"trim",4)
		c.box(car,Vector3(-.407,.687,z),Vector3(.132,.022,.021),"trim")
		var lamp := Vector3(length_x+.004,.467,s*.639)
		c.box(car,lamp,Vector3(.071,.125,.423),"trim",.022,Basis(X,-s*.162))
		var sweep := Vector3(1.803,.598,s*.847)
		var brow := Vector3(length_x+.029,.539,s*.432)
		var outer := Vector3(length_x+.029,.566,s*.834)
		c.triangle(car,brow,outer,sweep,"trim")
		c.rod(car,outer,sweep,.012,"light",5)
		var joint := lamp+Vector3(.043,0,.026*s)
		for y: float in [-.05,.05]:
			c.rod(car,joint,joint+Vector3(0,y,-.178*s),.014,"light",5)
		c.rod(car,joint,joint+Vector3(0,.026,.148*s),.016,"light",5)
		var lower_vent := Vector3(length_x+.023,.197,s*.845)
		var inner := Vector3(length_x+.023,.209,s*.284)
		var high := Vector3(length_x+.023,.378,s*.722)
		c.triangle(car,lower_vent,inner,high,"trim")
		c.rod(car,inner,high,.018,"body",5)
		var front := Vector3(length_x+.028,.194,0)
		var corner := Vector3(length_x+.028,.19,s*.251)
		var lip := Vector3(length_x+.028,.337,s*.512)
		c.quad(car,front,corner,lip,front+UP*.143,"trim")
		c.rod(car,corner,lip,.014,"body",5)
		c.cyl(car,Vector3(-length_x-.06,.538,s*.396),.078,.104,"alloy",9,END)
		c.cyl(car,Vector3(-length_x-.115,.538,s*.396),.059,.012,"trim",9,END)
		for j in 3:
			c.box(car,Vector3(-length_x+.032,.21,s*(.42+.142*j)),Vector3(.244,.17,.029),"trim")
	_plate(-1.,.347,.029)

func _offroad() -> void:
	# Upright greenhouse, exposed hinges, boxed wings and rear-mounted spare.
	_shell(1.195,1.163,1.18,.304)
	_cabin(Vector2(-2.128,.986),Vector2(-2.038,.732),Vector2(1.222,1.222),1.929,.824,true)
	c.box(car,Vector3(-.63,1.985,0),Vector3(2.97,.057,1.744),"body",.025)
	c.box(car,Vector3(.082,2.016,0),Vector3(.833,.017,1.205),"glass")
	c.box(car,Vector3(1.56,1.212,0),Vector3(1.23,.106,1.203),"body",.039)
	c.box(car,Vector3(length_x,1.033,0),Vector3(.11,.495,1.648),"body",.047)
	c.box(car,Vector3(length_x+.068,.997,0),Vector3(.039,.381,1.031),"trim",.014)
	for j in 11:
		c.box(car,Vector3(length_x+.093,.998,(j-5)*.088),Vector3(.017,.316,.025),"alloy")
	c.cyl(car,Vector3(length_x+.112,1.008,0),.108,.033,"alloy",18,END)
	c.cyl(car,Vector3(length_x+.133,1.008,0),.086,.027,"trim",16,END)
	c.cyl(car,Vector3(-2.347,1.179,0),.418,.236,"rubber",24,END)
	c.cyl(car,Vector3(-2.471,1.179,0),.382,.036,"alloy",24,END)
	c.cyl(car,Vector3(-2.495,1.179,0),.351,.036,"body",24,END)
	for s: float in [-1.,1.]:
		var z := width*s
		c.rod(car,Vector3(-1.24,1.214,.87*s),Vector3(-1.24,1.937,.831*s),.057,"body",6)
		c.box(car,Vector3(-.61,2.038,.77*s),Vector3(2.57,.049,.043),"trim")
		c.box(car,Vector3(0,.382,z),Vector3(1.93,.077,.185),"alloy",.022)
		c.box(car,Vector3(-.088,.967,z),Vector3(3.96,.079,.063),"trim")
		c.box(car,Vector3(-.088,.988,z+s*.033),Vector3(3.96,.018,.012),"alloy")
		for x: float in [-.972,.014,.923]:
			c.box(car,Vector3(x,.816,z),Vector3(.014,.757,.021),"trim")
			for y: float in [.633,1.093]:
				c.box(car,Vector3(x,y,z),Vector3(.085,.074,.042),"body")
			if x<.5: c.box(car,Vector3(x+.162,1.124,z),Vector3(.179,.038,.061),"trim")
		for x: float in [-axle,axle]:
			c.box(car,Vector3(x,.913,z),Vector3(.878,.106,.157),"body",.04)
			for k: int in [-1,1]:
				c.rod(car,Vector3(x+k*.399,.909,z),Vector3(x+k*.493,.528,z),.066,"body",6)
		c.box(car,Vector3(length_x*s,.551,0),Vector3(.177,.327,1.878),"trim",.057)
		c.box(car,Vector3(length_x*s,.616,0),Vector3(.189,.14,1.77),"body",.033)
		var light := Vector3(length_x+.071,lens.y,s*lens.x)
		c.cyl(car,light,.166,.057,"trim",20,END)
		c.cyl(car,light+X*.032,.136,.013,"light",20,END)
		c.cyl(car,light+X*.043,.102,.017,"trim",16,END)
		c.cyl(car,light+X*.056,.056,.014,"glass",12,END)
		c.box(car,Vector3(2.019,1.22,s*.768),Vector3(.179,.084,.093),"light",.032)
		c.box(car,Vector3(-length_x-.097,.669,s*.687),Vector3(.042,.102,.349),"red",.022)
	_plate(1.,.55,.105)
	_plate(-1.,.55,.105)

func _classic() -> void:
	var long_roof := model==&"estate"
	if long_roof:
		for x: float in [-1.34,.234]:
			c.box(car,Vector3(x,1.628,0),Vector3(.076,.046,1.269),"trim")
	_shell(.907,.796,.858,.192)
	_cabin(Vector2(-1.89 if long_roof else -1.383,1.047),
		Vector2(-1.747 if long_roof else -.879,.516),Vector2(.911,.907),1.501 if long_roof else 1.388,.645,true)
	c.box(car,Vector3(length_x+.018,.659,0),Vector3(.035,.26,1.43),"trim")
	for j in 5:
		c.box(car,Vector3(length_x+.048,.556+j*.048,0),Vector3(.025,.014,.764),"alloy")
	for s: float in [-1.,1.]:
		_door_seams(s,.907,false)
		c.box(car,Vector3(length_x*s,.38,0),Vector3(.162,.11,1.632),"alloy",.035)
		c.box(car,Vector3(length_x*s,.395,0),Vector3(.179,.037,1.547),"trim")
		c.box(car,Vector3(0,.729,(width-.014)*s),Vector3(3.83,.024,.044),"alloy")
		for x: float in [-.84,.052]:
			c.box(car,Vector3(x,.813,(width-.021)*s),Vector3(.149,.032,.048),"alloy")
		if long_roof:
			c.box(car,Vector3(-.559,1.599,s*.571),Vector3(2.112,.067,.041),"alloy")
			for x: float in [-1.34,.234]:
				c.box(car,Vector3(x,1.559,s*.571),Vector3(.062,.109,.065),"trim")
			c.box(car,Vector3(length_x+.052,lens.y,s*lens.x),Vector3(.047,.154,.311),"light",.02)
		else:
			for j in 2:
				var p := Vector3(length_x+.04,lens.y,s*(.471+.193*j))
				c.cyl(car,p,.094,.048,"alloy",14,END)
				c.cyl(car,p+X*.03,.077,.036,"light",14,END)
		c.box(car,Vector3(-length_x-.014,.66,s*.546),Vector3(.068,.144,.364),"red",.031)
		_plate(s,.483,.066)

func _modern() -> void:
	var lifted := model==&"crossover"
	var gt := model==&"tourer"
	var roof := 1.661 if lifted else (1.292 if gt else 1.437)
	var sill := .997 if lifted else (.813 if gt else .916)
	_shell(sill,lens.y+.093,sill-.022,.226 if lifted else .151)
	var a := -1.873 if lifted else -1.772
	var b := .894 if gt else 1.304
	var back := -1.58 if lifted else -1.01
	var front := .211 if gt else .534
	if lifted: c.box(car,Vector3(-1.61,roof,0),Vector3(.258,.064,1.427),"body",.026)
	_cabin(Vector2(a,b),Vector2(back,front),Vector2(sill+.042,sill+.012),roof,.697,not gt)
	c.box(car,Vector3((back+front)*.5,roof+.037,0),Vector3(front-back-.112,.016,1.25),"glass")
	c.box(car,Vector3(length_x+.016,lens.y-.129,0),Vector3(.046,.306,1.05),"trim",.021)
	c.box(car,Vector3(length_x+.02,ground+.07,0),Vector3(.073,.104,1.601),"trim",.024)
	c.box(car,Vector3(-length_x-.014,sill-.091,0),Vector3(.063,.108,1.581),"trim")
	c.box(car,Vector3(-length_x-.046,sill-.071,0),Vector3(.014,.036,1.518),"red")
	for j in 4:
		c.box(car,Vector3(length_x+.048,lens.y-.229+j*.063,0),Vector3(.019,.011,.907),"alloy")
	for s: float in [-1.,1.]:
		var z := (width-.022)*s
		_door_seams(s,sill,gt)
		var intake := Vector3(length_x+.016,ground+.196,s*.658)
		c.box(car,intake,Vector3(.048,.146,.204),"trim",.018)
		c.box(car,intake+X*.028,Vector3(.013,.019,.168),"alloy")
		if lifted:
			c.rod(car,Vector3(back,roof+.068,.62*s),Vector3(front,roof+.068,.62*s),.03,"alloy",6)
		c.box(car,Vector3(-.653,sill-.11,z),Vector3(.157,.033,.031),"alloy")
		if not gt: c.box(car,Vector3(.191,sill-.11,z),Vector3(.157,.033,.031),"alloy")
		c.box(car,Vector3(0,ground+.12,z),Vector3(1.864,.022,.024),"alloy")
		var p := Vector3(length_x+.019,lens.y,s*lens.x)
		c.box(car,p,Vector3(.099,.138,.429),"trim",.046,Basis(X,-s*.129))
		c.rod(car,p+Vector3(.061,-.026,-s*.194),p+Vector3(.052,.026,s*.167),.024,"light",6)
		c.box(car,Vector3(-length_x-.036,sill-.123,s*.613),Vector3(.076,.056,.346),"red")
		c.cyl(car,Vector3(-length_x+.004,ground+.084,s*.604),.069,.137,"alloy",10,END)
		c.cyl(car,Vector3(-length_x-.067,ground+.084,s*.604),.047,.012,"trim",10,END)
		_plate(s,ground+.269,.074)
