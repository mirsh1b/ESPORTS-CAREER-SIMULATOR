extends "res://apartment_preview/room/kit.gd"

## A dropped fabric schoolbag in the gap between the desk and the bed. The
## piping, pocket and both zips follow the same lumpy panel, not a rigid box.
const INK := Color("384d5a")
const WASH := Color("516676")
const STRAP := Color("353c41")
const RUST := Color("964e3c")
const SEAM := Color("293238")
const HARDWARE := Color("827d6a")
const ZIPPER := Color("56504b")
const LABEL := Color("b9b29a")
const RINGS := 32
const SECTIONS := 48

func populate() -> void:
	push(Vector3(.222,0,2.547),Basis(UP,1.396))
	push(UP*.0011)
	_shell()
	_handles()
	_zip()
	_external_pocket()
	_surplus_straps()
	pop()
	shade(Vector3(.005,.0013,.014),.519,.378,.568,true)
	shade(Vector3(0,.00161,.016),.368,.231,.315)
	collider("CanvasBag",Vector3(.0,.198,.013),Vector3(.335,.389,.24))
	pop()

func _signed_pow(v: float, p: float) -> float:
	return signf(v)*pow(absf(v),p)

# u=0.5 is the middle of the front face; v=1 is the top near the handle.
func _pack(u: float,v: float) -> Vector3:
	var t := TAU*(.5-u)
	var cx := _signed_pow(sin(t),.714)
	var cz := _signed_pow(cos(t),.735)
	var puff := pow(1.-pow(absf(1.7*v-.725),3.7),.358)
	var slump := smoothstep(.60,1.,v)
	var base := 1.-smoothstep(.0,.17,v)
	var width := .172*(1.-.078*v-.193*slump)
	var depth := .103*(1.-.11*v-.30*slump)
	var fall := .011*sin(t*4.+v*7.71)*pow(v,4)+.0039*sin(t*2.-v*4.6)*v
	var tuck := .0047*sin(t*7.+v*13.8)*sin(PI*v)
	tuck += .0062*sin(t*3.-v*37.2)*exp(-pow((v-.205)/.165,2))
	tuck += .0035*sin(t*5.+v*9.84)*slump
	var x := cx*(width*puff+tuck)+.0097*sin(v*4.1)-.012*slump
	var z := cz*(depth*puff+tuck)+.019-.063*v
	var y := .004+v*.444+fall+.0028*base*cos(t*4.)
	return Vector3(x,y,z)

func _shell() -> void:
	var coords := PackedVector3Array()
	var colors := PackedColorArray()
	for j in range(RINGS+1):
		var v := float(j)/RINGS
		for i in range(SECTIONS+1):
			var u := float(i)/SECTIONS
			var p := _pack(u,v)
			coords.append(p)
			var rub := .19*smoothstep(.109,.16,absf(p.x))+.23*smoothstep(.71,1.,v)
			rub += .19*(.5+.5*sin(u*TAU*7.37-v*13.4))
			var c := INK.lerp(WASH,rub)
			c = c.lerp(SEAM,1.-smoothstep(.09,.127,v+.019*sin(u*TAU)))
			colors.append(c)
	drape(coords,SECTIONS+1,"cotton",INK,Rect2(.07,.01,3.54,1.46),true,colors)
	# Top yoke and reinforced base. Either edge is an exact cut from the
	# neighbouring panel, so the closures follow the asymmetry at the rim.
	for upper in [true,false]:
		var data := _batch("cotton")
		var base := data.points.size()
		var v := 1.0 if upper else 0.0
		var tint := WASH if upper else SEAM
		var t := _place.basis*RIGHT
		var n := _place.basis*(UP if upper else -UP)
		var c := (_pack(.0,v)+_pack(.5,v))*.5
		data.add(_place*c,n,t,Vector2(.5,.5),tint)
		var loop := PackedVector3Array()
		for i in SECTIONS:
			var p := _pack(float(i)/SECTIONS,v)
			loop.append(p)
			data.add(_place*p,n,t,Vector2(.5+p.x*2.7,.5+p.z*2.7),tint)
			var ix := base+1+i
			var nx := base+1+((i+1)%SECTIONS)
			if upper: data.tri(base,ix,nx)
			else: data.tri(base,nx,ix)
		loop.append(loop[0])
		tube(loop,.0021,"cotton",SEAM,6)
	# Two fading small reinforcement tabs at the shoulder seam.
	for side in [-1,1]:
		var u := .50+float(side)*.124
		var path := PackedVector3Array()
		for j in 17:
			path.append(_pack(u,.128+.76*j/16.))
		tube(path,.00271,"cotton",SEAM,6)

func _webbing(anchors: PackedVector3Array, width: float, guide: Vector3, color: Color) -> void:
	var path := smooth_path(anchors,4)
	var across := guide
	var strap := PackedVector3Array()
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in path.size():
		var through := path[maxi(0,i-1)].direction_to(path[mini(i+1,path.size()-1)])
		across = (across-through*across.dot(through)).normalized()
		if across.length_squared()<.3: across = through.cross(UP).normalized()
		var normal := through.cross(across)
		left.append(path[i]-across*.5*width)
		right.append(path[i]+across*.5*width)
		for j in 5:
			var u := j*.25-.50
			var bulge := .0021*(1.-4.*u*u)
			strap.append(path[i]+across*width*u+normal*bulge)
	drape(strap,5,"cotton",color,Rect2(.03,.04,.109,1.34))
	tube(left,.00128,"cotton",SEAM,5)
	tube(right,.00128,"cotton",SEAM,5)

func _handles() -> void:
	_webbing([Vector3(-.065,.421,-.048),Vector3(-.059,.456,-.066),
		Vector3(-.031,.484,-.076),Vector3(.012,.487,-.075),
		Vector3(.038,.471,-.059),Vector3(.043,.417,-.041)],.022,FRONT,STRAP)
	for sign_value in [-1,1]:
		var f := float(sign_value)
		_webbing([Vector3(.074*f,.38,-.086),Vector3(.108*f,.353,-.122),
			Vector3(.132*f,.30,-.144),Vector3(.159*f,.25,-.138),
			Vector3(.178*f,.174,-.11),Vector3(.179*f,.106,-.073)],.038,RIGHT,INK)
		push(Vector3(.179*f,.116,-.073),Basis(UP,1.39*f))
		box(Vector3.ZERO,Vector3(.048,.038,.009),"rubber",SEAM,.003)
		for y in [-.010,.010]:
			box(UP*y+FRONT*.0046,Vector3(.035,.005,.002),"plastic",Color("20272b"),.0006)
		pop()

func _pull(start: Vector3, end: Vector3) -> void:
	var vector := start.direction_to(end)
	var pivot := start+vector*.006
	var tip := end-vector*.003
	var across := vector.cross(FRONT).normalized()*.0041
	if across.length_squared()<.000008: across=RIGHT*.0041
	tube([start,pivot-across,tip-across*.82,end,tip+across*.82,pivot+across,start],
		.0017,"metal",HARDWARE,6)
	cylinder(start-FRONT*.004,start+FRONT*.001,.004,"metal",ZIPPER,8)

func _zip() -> void:
	# Two joined tracks over the shoulders, with one pull slipped to a side.
	var track := PackedVector3Array()
	for j in 17:
		var v := .231+.769*j/16.
		track.append(_pack(.294,v))
	var a := track[-1]
	var b := _pack(.706,1.)
	for j in range(1,10):
		var u := float(j)/10.
		track.append(a.lerp(b,u)+UP*(sin(u*PI)*.0053))
	for j in range(17):
		var v := 1.-.769*j/16.
		track.append(_pack(.706,v))
	tube(track,.0043,"cotton",SEAM,7)
	var ridge := PackedVector3Array()
	for p in track: ridge.append(p+FRONT*.003)
	tube(ridge,.00165,"metal",ZIPPER,5)
	_pull(track[30]+FRONT*.004,track[30]+Vector3(-.006,-.028,.01))

func _pocket(u: float,v: float) -> Vector3:
	var x := 2.*u-1.
	var y := 2.*v-1.
	var a := .50+.122*x*(1.-.074*pow(y,4.))
	var b := .332+.219*y*(1.-.079*pow(x,6.))
	var body := _pack(a,b)
	var gather := .0024*sin(14.1*x+2.01*y)+.0023*cos(18.*y+.67*x)
	var volume := pow(maxf(0.,(1.-x*x)*(1.-y*y)),.49)
	return body+FRONT*(.0038+(.061+gather)*volume)

func _external_pocket() -> void:
	var points := PackedVector3Array()
	var trim := PackedVector3Array()
	var zip := PackedVector3Array()
	var reflector := PackedVector3Array()
	var material := PackedColorArray()
	for j in 17:
		var v := float(j)/16.
		for i in 23:
			var u := float(i)/22.
			var p := _pocket(u,v)
			points.append(p)
			var col := WASH.lerp(INK,.42+.14*sin(26.82*u-7.15*v))
			material.append(col)
			if j==0: trim.append(p)
			if j==13: zip.append(p+FRONT*.001)
	for j in range(1,17): trim.append(_pocket(1.,float(j)/16.))
	for i in range(21,-1,-1): trim.append(_pocket(float(i)/22.,1.))
	for j in range(15,-1,-1): trim.append(_pocket(0.,float(j)/16.))
	drape(points,23,"cotton",WASH,Rect2(.05,.01,.891,.61),false,material)
	tube(trim,.0022,"cotton",SEAM,7)
	tube(zip,.0031,"cotton",SEAM,6)
	for i in zip.size(): zip[i]+=FRONT*.0026
	tube(zip,.00142,"metal",ZIPPER,5)
	_pull(zip[18]+FRONT*.003,zip[18]+Vector3(-.002,-.026,.018))
	for v in [.645,.702,.755]:
		for i in 21:
			var u := .06+.88*i/20.
			reflector.append(_pocket(u,v)+FRONT*.002)
	drape(reflector,21,"cotton",RUST,Rect2(.02,.07,.738,.058))
	# Off-centre cloth badge, its lower half rubbed almost colourless.
	var badge := PackedVector3Array()
	for j in 5:
		for i in 8:
			badge.append(_pocket(.246+.169*i/7.,.37+.153*j/4.)+FRONT*.0026)
	drape(badge,8,"cotton",LABEL)
	for i in 3:
		var a := _pocket(.282+.038*i,.411)+FRONT*.0032
		var b := _pocket(.282+.038*i,.478)+FRONT*.0032
		cylinder(a,b,.0016,"cotton",INK,5)

func _surplus_straps() -> void:
	_webbing([Vector3(-.180,.124,-.070),Vector3(-.204,.071,-.034),
		Vector3(-.193,.012,.057),Vector3(-.158,.006,.136),Vector3(-.101,.007,.155)],
		.020,RIGHT,STRAP)
	_webbing([Vector3(.179,.119,-.078),Vector3(.198,.045,-.043),
		Vector3(.219,.008,.014),Vector3(.235,.012,.078),Vector3(.202,.012,.151),
		Vector3(.126,.008,.152)],.018,RIGHT,STRAP)
	for p in [Vector3(-.144,.00155,.117),Vector3(.201,.00156,.106)]:
		shade(p-UP*.0011,.154,.181,.35,true)
