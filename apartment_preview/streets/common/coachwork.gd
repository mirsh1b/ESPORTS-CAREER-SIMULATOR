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
	&"panel_van":Vector4(2.331,.938,1.437,.339),
	&"ski_wagon":Vector4(2.401,.936,1.422,.354),
	&"sport_coupe":Vector4(2.217,.959,1.273,.353),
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
	&"panel_van":Vector2(.684,.786), &"ski_wagon":Vector2(.689,.735),
	&"sport_coupe":Vector2(.661,.669),
	&"saloon":Vector2(.59,.643), &"estate":Vector2(.61,.673),
	&"fastback":Vector2(.682,.667), &"crossover":Vector2(.693,.812),
	&"wedge":Vector2(.719,.507), &"four_by_four":Vector2(.702,1.009),
	&"tourer":Vector2(.714,.628)
}
# Rear lights sit below the grille on the 4x4 and above it on the coupe.
const TAIL_HEIGHT := {
	&"panel_van":.935, &"ski_wagon":.813, &"sport_coupe":.712,
	&"saloon":.66, &"estate":.66, &"fastback":.83, &"crossover":.89,
	&"wedge":.705, &"four_by_four":.669, &"tourer":.71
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

func make(kind: StringName, body: ShaderMaterial, glass: Material, head: Material, tail: Material) -> ArrayMesh:
	model = kind
	var dim: Vector4 = DIM[kind]
	length_x = dim.x
	width = dim.y
	axle = dim.z
	radius = dim.w
	lens = LENSES[model]
	body.set_shader_parameter("stripes",kind==&"wedge")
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
	var metals := {&"wedge":"646677",&"four_by_four":"545968",&"sport_coupe":"c79552",&"tourer":"b59a72",&"fastback":"8c97a5"}
	rim.set_shader_parameter("metal",Color(metals.get(model,"c4cbd0")))
	c.materials.rim = rim
	match model:
		&"panel_van": _van()
		&"sport_coupe": _coupe()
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
	var xs: Array[float] = [-length_x,-length_x+.065,-length_x+.182,-length_x+.325]
	var arch := radius+.038
	for x: float in [-axle,axle]:
		xs.append(x-arch-.034)
		for j in 13:
			xs.append(x-arch*cos(PI*j/12.))
		xs.append(x+arch+.034)
		if x<0.: xs.append_array([-.52,0.,.52])
	xs.append(length_x-.325)
	xs.append(length_x-.182)
	xs.append(length_x-.065)
	xs.append(length_x)
	var sections: Array[PackedVector3Array] = []
	var modern := model in [&"sport_coupe",&"ski_wagon",&"wedge",&"tourer",&"fastback",&"crossover"]
	for x in xs:
		var dx := absf(absf(x)-axle)
		var low := ground
		if dx<=arch+.0001: low = radius+sqrt(maxf(0.,arch*arch-dx*dx))
		var belt := lerpf(hip,hood if x>0. else tail,smoothstep(.53,length_x,absf(x)))
		var edge := smoothstep(length_x-.52,length_x,absf(x))
		var w := width-edge*(.139 if modern else .064)-.035*smoothstep(.21,.60,dx)
		var shoulder := maxf(belt,low+.048)
		var crease := maxf(low+.008, shoulder-(.122 if modern else .086))
		var deck := belt+(.03 if modern else .014)
		# Keep the entire tread under the fender even on a descending bonnet.
		var crown := maxf(deck,low+.026)
		var ring := PackedVector3Array([
			Vector3(x,low,-w+.014), Vector3(x,crease,-w),
			Vector3(x,shoulder-.027,-w+.026),Vector3(x,shoulder,-w+.098),
			Vector3(x,crown,-w+.285),Vector3(x,deck+.012,0.),
			Vector3(x,crown,w-.285),Vector3(x,shoulder,w-.098),
			Vector3(x,shoulder-.027,w-.026),Vector3(x,crease,w),Vector3(x,low,w-.014)])
		if sections:
			var last := sections.back() as PackedVector3Array
			for j in [0,10]:
				var inset := Z*(.258 if j==0 else -.258)
				c.quad(car,last[j],last[j]+inset,ring[j]+inset,ring[j],"trim")
		sections.append(ring)
		if is_equal_approx(absf(x),length_x):
			for j in range(1,9):
				var u := ring[j]
				var v := ring[j+1]
				c.quad(car,Vector3(x,ground,u.z),Vector3(x,ground,v.z),v,u,"body")
	_skin(sections)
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

# Share vertices along the curved fenders. Adjacent columns can be very
# close at an arch, so use unit tangents instead of averaging face areas.
func _skin(sections: Array[PackedVector3Array]) -> void:
	var surface := c._batch(car,"body")
	var start := surface.points.size()
	var columns := sections[0].size()
	for i in sections.size():
		var row := sections[i]
		var behind := sections[maxi(0,i-1)]
		var ahead := sections[mini(i+1,sections.size()-1)]
		for j in columns:
			var along := (row[j]-behind[j]).normalized()+(ahead[j]-row[j]).normalized()
			var across := (row[j]-row[maxi(j-1,0)]).normalized()+(row[mini(j+1,columns-1)]-row[j]).normalized()
			var normal := across.cross(along).normalized()
			surface.add(row[j],normal,Vector2(row[j].x,row[j].z))
			if i and j:
				var k := start+i*columns+j
				surface.quad(k-columns-1,k-columns,k,k-1)

func _wheel(x: float, s: float) -> void:
	var home := Vector3(x,radius,s*(width-.126))
	var face := Vector3(x,radius,s*(width-.009))
	var classic := model in [&"saloon",&"estate",&"panel_van"]
	var rim := radius*(.595 if classic else (.69 if model==&"four_by_four" else .765))
	var axis := AXLE
	# Rounded shoulder, inset wheel lip and raised sidewall bead.
	c.turned(car,home,[
		Vector2(0,-.112),Vector2(radius-.028,-.112),Vector2(radius-.006,-.097),
		Vector2(radius,-.078),Vector2(radius,.078),Vector2(radius-.006,.097),
		Vector2(radius-.028,.113),Vector2(rim+.018,.126),Vector2(rim,.12),
		Vector2(rim,.108),Vector2(0,.108)],"rubber",28,{},axis)
	c.cyl(car,face+Z*s*.013,rim,.036,"alloy",24,axis)
	c.cyl(car,face+Z*s*.019,rim-.014,.029,"trim",24,axis)
	if classic:
		c.cyl(car,face+Z*s*.035,rim*.68,.02,"alloy",14,axis)
		c.cyl(car,face+Z*s*.037,rim*.31,.023,"trim",12,axis)
	else:
		c.cyl(car,face+Z*s*.032,rim*.76,.009,"brake",16,axis)
		c.box(car,face+Vector3(-rim*.61,0,s*.035),Vector3(.051,.154,.02),"caliper")
	var count := 8 if classic else (10 if model==&"four_by_four" else (7 if model==&"tourer" else 5))
	for j in count:
		var a := TAU*j/count
		var b := Basis(Z,a)
		var p := face+b.x*(rim*.52)+Z*s*.042
		c.box(car,p,Vector3(rim*.89,.034 if not classic else .027,.021),"rim",0.,b)
		if model in [&"wedge",&"tourer",&"fastback"]:
			var split := Basis(Z,a+.334)
			c.box(car,p+b.y*(rim*.146),Vector3(rim*.815,.018,.018),"rim",0.,split)
	c.cyl(car,face+Z*s*.054,.057,.032,"trim",12,axis)
	c.cyl(car,face+Z*s*.074,.027,.014,"alloy",9,axis)
	if model in [&"wedge",&"four_by_four"]:
		c.loop(car,face+Z*s*.05,Vector2.ONE*(rim-.015),Vector2(.009,.009),"trim",28,4,axis)

# Body-coloured perimeter, smoked glass, pillars and mirror stalks.
func _cabin(base: Vector2, top: Vector2, sill: Vector2, roof: float, half: float, split: bool) -> void:
	var w := width-.102
	c.box(car,Vector3((top.x+top.y)*.5,roof,0),Vector3(top.y-top.x+.054,.072,half*2.+.038),"body",.035)
	for s: float in [-1.,1.]:
		var a := Vector3(base.x,sill.x,s*w)
		var b := Vector3(base.y,sill.y,s*w)
		var e := Vector3(top.y,roof,s*half)
		var d := Vector3(top.x,roof,s*half)
		var depth := .042 if model==&"wedge" else .108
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
		var mirror := b+Vector3(-.202,.093,s*.182)
		c.rod(car,b-X*.067,mirror,.026,"trim",6)
		if model==&"four_by_four":
			c.box(car,mirror+UP*.04,Vector3(.126,.172,.214),"trim",.037)
		else:
			c.egg(car,mirror,Vector3(.089,.058,.119),"trim",10,6)
			c.egg(car,mirror+UP*.019,Vector3(.091,.046,.117),"body",10,5)
		c.box(car,mirror+Vector3(-.072,.013,0),Vector3(.019,.076,.152),"glass",.009)
		if model not in [&"saloon",&"estate"]:
			c.rod(car,mirror+Vector3(.082,0,-s*.042),mirror+Vector3(.074,0,s*.081),.008,"light",4)
		var edge := a if s<0. else b
		var ridge := d if s<0. else e
		var left := Vector3(edge.x,edge.y,-w)
		var right := Vector3(edge.x,edge.y,w)
		c.quad(car,left-UP*depth,right-UP*depth,right,left,"body")
		if model==&"wedge":
			c.box(car,Vector3(edge.x,edge.y-.055,0),Vector3(.046,.089,1.31),"trim")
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
	c.box(car,Vector3(-length_x-.017,.72,0),Vector3(.102,.025,1.579),"red")
	c.box(car,Vector3(-length_x,.18,0),Vector3(.154,.122,1.671),"trim",.033)
	c.box(car,Vector3(-length_x-.043,.582,0),Vector3(.042,.128,.429),"brake",.016)
	for s: float in [-1.,1.]:
		c.rod(car,Vector3(-1.929,.838,s*.513),Vector3(-2.104,1.,s*.513),.035,"trim",6)
		c.box(car,Vector3(-2.103,1.016,s*.951),Vector3(.216,.119,.024),"body")
		c.rod(car,Vector3(-.754,1.163,s*.076),Vector3(.199,1.163,s*.076),.009,"body",5)
		for blade in 3:
			var x := -1.469-blade*.136
			c.box(car,Vector3(x,.831,s*.748),Vector3(.085,.016,.196),"trim",.006,Basis(UP,s*.4))
		# Triangular side intakes and sharply swept running lights.
		var z := s*(width-.021)
		var lower := Vector3(-.886,.216,z)
		var upper := Vector3(-.906,.733,z)
		var tip := Vector3(-.226,.596,z)
		c.triangle(car,lower,tip,upper,"trim")
		c.rod(car,tip,upper,.022,"body",5)
		for j in 3:
			var u := .22+j*.206
			c.rod(car,lower.lerp(upper,u)+Z*s*.008,lower.lerp(tip,u)+Z*s*.008,.009,"brake",5)
		c.triangle(car,lower,Vector3(.833,.191,z),Vector3(-.761,.304,z),"trim")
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
		var high := Vector3(length_x+.023,.395,s*.797)
		c.quad(car,lower_vent,inner,high-Vector3(0,.01,s*.253),high,"trim")
		c.rod(car,inner,high-Vector3(0,.01,s*.253),.013,"body",5)
		c.rod(car,lower_vent,high,.013,"body",5)
		var front := Vector3(length_x+.028,.194,0)
		var corner := Vector3(length_x+.028,.19,s*.251)
		var lip := Vector3(length_x+.028,.337,s*.512)
		c.quad(car,front,corner,lip,front+UP*.143,"trim")
		c.rod(car,corner,lip,.014,"body",5)
		for j in 3:
			var start := Vector3(-length_x-.063,.698,s*(.785-.103*j))
			c.rod(car,start,start+Vector3(0,-.076,-.073*s),.016,"red",5)
		c.box(car,Vector3(-length_x-.016,.292,s*.543),Vector3(.084,.204,.486),"trim",.032)
		c.box(car,Vector3(-length_x+.032,.355,s*.683),Vector3(.247,.029,.242),"red",.011)
		c.cyl(car,Vector3(-length_x-.06,.538,s*.396),.078,.104,"alloy",9,END)
		c.cyl(car,Vector3(-length_x-.115,.538,s*.396),.059,.012,"trim",9,END)
		for j in 3:
			c.box(car,Vector3(-length_x+.032,.21,s*(.42+.142*j)),Vector3(.244,.17,.029),"brake")
	_plate(-1.,.347,.029)

func _offroad() -> void:
	# Upright greenhouse, exposed hinges, boxed wings and rear-mounted spare.
	_shell(1.195,1.163,1.18,.304)
	_cabin(Vector2(-2.128,.986),Vector2(-2.038,.732),Vector2(1.222,1.222),1.929,.824,true)
	c.box(car,Vector3(-.63,1.985,0),Vector3(2.97,.057,1.744),"body",.025)
	c.box(car,Vector3(.082,2.016,0),Vector3(.833,.017,1.205),"glass")
	c.box(car,Vector3(1.56,1.212,0),Vector3(1.23,.106,1.203),"body",.039)
	c.box(car,Vector3(1.405,1.273,0),Vector3(.498,.045,.838),"trim",.022)
	for k in 5:
		c.box(car,Vector3(1.231+k*.087,1.299,0),Vector3(.039,.017,.704),"brake")
	for k in 4:
		c.box(car,Vector3(-1.214,2.025,(k-1.5)*.352),Vector3(1.119,.022,.042),"body")
	c.box(car,Vector3( .79,1.989,0),Vector3(.155,.095,1.508),"trim",.02)
	for j in 7:
		c.box(car,Vector3(.873,1.986,.182*(j-3)),Vector3(.012,.036,.124),"light")
	c.box(car,Vector3(-2.537,1.18,0),Vector3(.054,.055,.58),"alloy",.014)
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
		c.box(car,Vector3(0,.414,z+s*.038),Vector3(1.82,.028,.113),"trim")
		for pipe in 2:
			var exhaust := Vector3(-.655+.159*pipe,.283,z)
			c.cyl(car,exhaust,.069,.197,"alloy",12,AXLE)
			c.cyl(car,exhaust+Z*s*.101,.055,.012,"trim",12,AXLE)
		c.box(car,Vector3(length_x+.098,.558,s*.679),Vector3(.044,.211,.326),"trim",.019)
		for k in 3:
			c.box(car,Vector3(length_x+.126,.5+.055*k,s*.679),Vector3(.011,.013,.272),"brake")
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
		c.box(car,Vector3(2.019,1.201,s*.768),Vector3(.229,.086,.124),"trim",.026)
		c.box(car,Vector3(2.019,1.238,s*.768),Vector3(.179,.057,.093),"light",.026)
		c.box(car,Vector3(1.132,1.079,z),Vector3(.312,.115,.042),"trim",.012)
		for k in 4:
			c.box(car,Vector3(1.017+.076*k,1.079,z+s*.023),Vector3(.022,.102,.016),"brake",0.,Basis(Z,.22))
		c.box(car,Vector3(-length_x-.097,.669,s*.687),Vector3(.042,.102,.349),"red",.022)
	_plate(1.,.55,.105)
	_plate(-1.,.55,.105)

func _classic() -> void:
	var long_roof := model==&"estate"
	c.swatch("amber","db6722",.24,.15)
	c.rod(car,Vector3(-.369,1.536 if long_roof else 1.421,0),Vector3(-.63,1.793 if long_roof else 1.697,0),.011,"trim",5,.004)
	c.box(car,Vector3(-length_x-.035,.667,0),Vector3(.053,.108,.745),"trim")
	c.cyl(car,Vector3(-length_x-.055,.239,.472),.043,.161,"alloy",10,END)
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
		if long_roof:
			c.rod(car,Vector3(-1.186,.936,.753*s),Vector3(-1.152,1.5,.648*s),.026,"body",5)
		c.box(car,Vector3(length_x+.021,.661,s*.738),Vector3(.066,.145,.081),"amber")
		c.box(car,Vector3(-length_x-.016,.65,s*.74),Vector3(.075,.131,.079),"amber")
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
	var wagon := model==&"ski_wagon"
	var lifted := model==&"crossover"
	var gt := model==&"tourer"
	var roof := 1.516 if wagon else 1.661 if lifted else (1.292 if gt else 1.437)
	var sill := .997 if lifted else (.813 if gt else .916)
	_shell(sill,lens.y+.093,sill-.022,.226 if lifted else .151)
	var a := -2.087 if wagon else -1.873 if lifted else -1.772
	var b := .894 if gt else 1.304
	var back := -1.804 if wagon else -1.58 if lifted else -1.01
	var front := .211 if gt else .534
	if lifted: c.box(car,Vector3(-1.61,roof,0),Vector3(.258,.064,1.427),"body",.026)
	_cabin(Vector2(a,b),Vector2(back,front),Vector2(sill+.042,sill+.012),roof,.697,not gt)
	c.box(car,Vector3((back+front)*.5,roof+.037,0),Vector3(front-back-.112,.016,1.25),"glass")
	if wagon:
		for x: float in [-1.183,.037]:
			c.box(car,Vector3(x,roof+.119,0),Vector3(.093,.054,1.437),"trim",.018)
			for side: int in [-1,1]:
				c.box(car,Vector3(x,roof+.071,side*.579),Vector3(.16,.095,.122),"alloy",.03)
		for side: int in [-1,1]:
			c.rod(car,Vector3(-1.309,.962,side*.839),Vector3(-1.257,roof,.696*side),.035,"body",6)
			c.box(car,Vector3(-length_x-.06,.772,.722*side),Vector3(.056,.209,.061),"red",.02)
		c.box(car,Vector3(-.585,roof+.194,0),Vector3(2.131,.147,.812),"trim",.071,Basis.IDENTITY,2)
		c.box(car,Vector3(-.624,roof+.283,0),Vector3(2.092,.235,.806),"brake",.117,Basis(Z,-.042),3)
		for side: int in [-1,1]:
			c.box(car,Vector3(-.584,roof+.242,.407*side),Vector3(1.903,.025,.014),"trim")
			c.box(car,Vector3(-.995,roof+.239,.414*side),Vector3(.11,.043,.018),"alloy")
		c.box(car,Vector3(-1.835,roof,0),Vector3(.244,.063,1.429),"body",.024)
	var grille := Vector3(length_x+.024,lens.y-.145,0)
	if gt:
		c.egg(car,grille,Vector3(.065,.195,.592),"trim",24,10)
		for k in 13:
			var offset := (k-6)*.081
			var arc := sqrt(1.-pow(offset/.592,2.))
			c.box(car,grille+Vector3(.063*arc,0,offset),Vector3(.014,.319*arc,.014),"alloy")
		c.box(car,Vector3(-length_x+.072,sill+.05,0),Vector3(.14,.08,1.694),"body",.031)
	elif lifted:
		c.box(car,grille,Vector3(.087,.424,1.094),"trim",.04)
		for k in 4:
			c.box(car,grille+Vector3(.048,(k-1.5)*.09,0),Vector3(.015,.021,.992),"alloy")
		c.box(car,Vector3(length_x,.256,0),Vector3(.216,.071,1.184),"alloy",.022)
		c.box(car,Vector3(-length_x-.06,.273,0),Vector3(.077,.078,.953),"alloy",.025)
		c.box(car,Vector3(-1.734,roof-.005,0),Vector3(.039,.032,.611),"red")
		c.rod(car,Vector3(a-.01,sill+.062,.133),Vector3(a+.029,sill+.162,-.426),.013,"trim",5)
	else:
		c.box(car,grille-UP*.103,Vector3(.086,.192,1.164),"trim",.041)
		c.box(car,grille+UP*.145,Vector3(.076,.056,1.051),"trim",.021)
		c.box(car,grille+Vector3(.041,.15,0),Vector3(.012,.014,.991),"light")
	c.box(car,Vector3(length_x+.02,ground+.07,0),Vector3(.073,.104,1.601),"trim",.024)
	c.box(car,Vector3(-length_x-.012,ground+.093,0),Vector3(.108,.199,1.586),"trim",.042)
	c.box(car,Vector3(-length_x-.043,ground+.267,0),Vector3(.103,.163,.576),"trim",.035)
	c.box(car,Vector3(-length_x-.014,sill-.091,0),Vector3(.063,.119,1.581),"trim")
	c.box(car,Vector3(-length_x-.046,sill-.071,0),Vector3(.014,.036,1.518),"red")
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
		if gt:
			for k in 3:
				c.box(car,p+Vector3(.054,0,s*(k-1)*.102),Vector3(.012,.086,.039),"light",0.,Basis(X,-.5*s))
			for k in 3:
				c.box(car,Vector3(.816-k*.078,sill-.178,z),Vector3(.033,.127,.032),"trim",0.,Basis(Z,-.37))
		else:
			c.rod(car,p+Vector3(.061,-.013,-s*.194),p+Vector3(.052,.042,s*.167),.018,"light",6)
			if lifted:
				c.box(car,p+Vector3(.008,-.072,s*.129),Vector3(.078,.149,.092),"trim",.018,Basis(X,.29*s))
				c.rod(car,p+Vector3(.052,.042,s*.167),p+Vector3(.052,-.118,s*.112),.018,"light",6)
				c.box(car,p+Vector3(.057,-.039,0),Vector3(.026,.036,.139),"glass")
			else:
				c.box(car,p+Vector3(.055,-.046,s*.043),Vector3(.018,.014,.231),"light",0.,Basis(X,-.14*s))
		var marker := Vector3(-length_x-.068,sill-.123,s*.613)
		if lifted:
			c.box(car,marker,Vector3(.046,.037,.346),"red")
			c.box(car,marker+Vector3(.008,-.064,s*.151),Vector3(.033,.162,.042),"red")
		elif gt:
			for k in 3:
				c.box(car,marker+Z*s*(k-1)*.112,Vector3(.023,.086,.041),"red",0.,Basis(X,.5*s))
		else:
			c.box(car,marker,Vector3(.021,.017,.336),"red")
		c.box(car,Vector3(-length_x-.068,ground+.164,s*.596),Vector3(.026,.023,.228),"red")
		c.box(car,Vector3(length_x-.103,lens.y+.018,s*(width-.116)),Vector3(.324,.087,.052),"trim",.021,Basis(UP,s*.38))
		c.rod(car,Vector3(length_x+.018,lens.y+.049,s*(width-.152)),Vector3(length_x-.203,lens.y+.057,s*(width-.049)),.012,"light",5)
		c.cyl(car,Vector3(-length_x-.019,ground+.084,s*.604),.069,.137,"alloy",10,END)
		c.cyl(car,Vector3(-length_x-.089,ground+.084,s*.604),.047,.012,"trim",10,END)
		_plate(s,ground+.213 if gt else ground+.269,.103)

# Short-wheelbase courier van with an opaque load space and split back doors.
func _van() -> void:
	c.swatch("amber","d58830",.45)
	_shell(1.039,.898,1.021,.211)
	_cabin(Vector2(-.364,1.511),Vector2(-.416,.864),Vector2(1.069,1.003),1.902,.774,false)
	c.box(car,Vector3(-1.32,1.402,0),Vector3(1.989,1.156,1.767),"body",.093,Basis.IDENTITY,2)
	c.box(car,Vector3(length_x,.715,0),Vector3(.138,.304,1.651),"trim",.056)
	c.box(car,Vector3(length_x+.068,.71,0),Vector3(.044,.156,.751),"brake",.021)
	for i in 3:
		c.box(car,Vector3(length_x+.092,.666+.047*i,0),Vector3(.011,.013,.686),"alloy")
	c.box(car,Vector3(-length_x,.99,0),Vector3(.036,1.443,.019),"trim")
	for s: float in [-1.,1.]:
		c.box(car,Vector3(length_x*s,.371,0),Vector3(.181,.285,1.813),"trim",.053)
		c.box(car,Vector3(length_x+.084,.784,s*.667),Vector3(.064,.112,.324),"light",.026)
		c.box(car,Vector3(-length_x,.952,s*.779),Vector3(.063,.454,.102),"red",.022)
		c.box(car,Vector3(-length_x,1.465,s*.39),Vector3(.043,.53,.694),"trim",.021)
		c.box(car,Vector3(-length_x-.018,1.465,s*.39),Vector3(.025,.486,.658),"glass",.011)
		c.box(car,Vector3(-1.29,1.393,.885*s),Vector3(1.663,.79,.023),"body",.011)
		for j in 3:
			c.box(car,Vector3(-1.698+j*.165,1.487,.905*s),Vector3(.117,.288,.016),"brake" if j<2 else "amber",0.,Basis(Z,-.372))
		c.box(car,Vector3(-1.29,1.153,.903*s),Vector3(1.665,.09,.017),"brake")
		c.box(car,Vector3(-.919,1.026,.916*s),Vector3(.776,.04,.031),"trim")
		c.box(car,Vector3(-.096,.682,.921*s),Vector3(3.783,.085,.043),"trim",.017)
		for x: float in [-.554,-.119]:
			c.box(car,Vector3(x,.937,.906*s),Vector3(.133,.046,.057),"trim",.019)
		c.box(car,Vector3(-.337,.596,.903*s),Vector3(.018,.751,.027),"trim")
		c.rod(car,Vector3(.678,1.071,.856*s),Vector3(.446,1.896,.778*s),.026,"trim",6)
		_plate(s,.408,.098)
	for i in 5:
		c.box(car,Vector3(-1.257,1.988,(i-2)*.302),Vector3(1.569,.019,.063),"body",.009)

# Rear-engined two-door coupe. Loft the roof and the sloped backlight as
# one curve so the side windows meet the C pillars at every section.
func _coupe() -> void:
	_shell(.814,.574,.807,.145)
	var last: Array[Vector3] = []
	var panels := [Vector3(-1.92,.848,.806),Vector3(-1.47,1.018,.757),
		Vector3(-.957,1.212,.683),Vector3(-.638,1.284,.624),
		Vector3(-.39,1.308,.604),Vector3(.014,1.296,.618),
		Vector3(.261,1.248,.638),Vector3(.983,.842,.776)]
	for i in panels.size():
		var p: Vector3 = panels[i]
		var row: Array[Vector3] = [
			Vector3(p.x,.793,-.843),Vector3(p.x,p.y-.041,-p.z),
			Vector3(p.x,p.y,-p.z+.068),Vector3(p.x,p.y+.043,0),
			Vector3(p.x,p.y,p.z-.068),Vector3(p.x,p.y-.041,p.z),
			Vector3(p.x,.793,.843)]
		if last:
			for j in 6:
				var glazed := (i in [2,3,7] and j in [2,3]) or (i in [3,4,5,6,7] and j in [0,5])
				c.quad(car,last[j],row[j],row[j+1],last[j+1],"glass" if glazed else "body")
		last = row
	c.box(car,Vector3(.962,.806,0),Vector3(.072,.093,1.523),"body",.022)
	c.box(car,Vector3(-1.923,.831,0),Vector3(.083,.112,1.546),"body",.038)
	c.box(car,Vector3(-2.127,.918,0),Vector3(.229,.065,1.644),"body",.025,Basis(Z,-.208))
	c.box(car,Vector3(-length_x,.712,0),Vector3(.096,.109,1.604),"trim",.037)
	c.box(car,Vector3(-length_x-.053,.716,0),Vector3(.021,.036,1.561),"red")
	c.box(car,Vector3(length_x,.296,0),Vector3(.076,.224,1.584),"trim",.027)
	for s: float in [-1.,1.]:
		_door_seams(s,.831,true)
		c.rod(car,Vector3(.263,1.202,.639*s),Vector3(.981,.816,.845*s),.026,"body",6)
		c.rod(car,Vector3(-.392,1.273,.608*s),Vector3(-.507,.833,.846*s),.029,"trim",6)
		c.rod(car,Vector3(.618,.84,.83*s),Vector3(.493,.941,1.011*s),.024,"trim",6)
		c.egg(car,Vector3(.493,.941,1.011*s),Vector3(.098,.061,.137),"body",12,6)
		c.box(car,Vector3(-.459,.738,.927*s),Vector3(.142,.028,.023),"trim")
		c.egg(car,Vector3(1.637,.643,.668*s),Vector3(.568,.162,.204),"body",18,9,Basis(Z,-.116))
		var p := Vector3(length_x-.065,.648,.663*s)
		var aim := Basis(Z,.377-PI*.5)
		c.cyl(car,p,.155,.137,"body",22,aim)
		c.cyl(car,p+aim.y*.077,.132,.023,"trim",24,aim)
		c.loop(car,p+aim.y*.097,Vector2.ONE*.104,Vector2.ONE*.014,"light",22,5,aim)
		c.cyl(car,p+aim.y*.099,.057,.024,"glass",16,aim)
		c.box(car,Vector3(length_x+.044,.347,s*.581),Vector3(.027,.027,.29),"light")
		c.cyl(car,Vector3(-length_x,.248,s*.528),.089,.175,"alloy",14,END)
		c.cyl(car,Vector3(-length_x-.087,.248,s*.528),.073,.022,"trim",14,END)
		_plate(s,.423,.059)
