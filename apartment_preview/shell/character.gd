extends RefCounted
## Liabilities of age kept at human scale: tiny nail heads, paint flakes and
## a dog-eared illustrated paper reminder. Nothing floats over the room as UI.
const Batch := preload("res://apartment_preview/shell/batch.gd")
const R := Vector3.RIGHT
const U := Vector3.UP
const D := Vector3.BACK
var g: Batch
var rng := RandomNumberGenerator.new()

func build(batch: Batch) -> void:
	g = batch
	rng.seed = 912871
	g.begin("AgeAndRepairs")
	_notice()
	_meter()
	_switch_wear()
	_pencil_marks()
	_pinheads()
	_skirt_age()
	_power_strip()
	g.flush()

func _notice() -> void:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "finish/light_poster"
	var path := "res://apartment_preview/shell/lights_poster.svg"
	if ResourceLoader.exists(path):
		mat.albedo_texture = load(path) as Texture2D
	else:
		var paper := Image.load_from_file(path)
		if paper and not paper.is_empty():
			paper.generate_mipmaps()
			mat.albedo_texture = ImageTexture.create_from_image(paper)
	mat.roughness = .91
	mat.metallic_specular = .11
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	g.materials["poster"] = mat
	var rot := Basis(U,PI*.5)*Basis(D,-.042)
	var center := Vector3(4.012,1.485,2.944)
	var half := Vector2(.129,.172)
	var rows := []
	for i in 12:
		var row := PackedVector3Array()
		for j in 10:
			var u := float(j)/9.
			var t := float(i)/11.
			var warp := .0013*sin(t*5+u*.777)+.001*cos(t*16.+.31*u)
			warp += .013*pow(t,6)*pow(u,4) + .002*pow(t,2)*pow(1.-u,2)
			row.append(center+rot*Vector3(half.x*(2.*u-1.),half.y*(1.-2.*t),warp))
		rows.append(row)
	var batch := g.surface("poster")
	batch.skin(rows,false,false)
	for i in 12:
		for j in 10:
			batch.uv[i*10+j] = Vector2(float(j)/9.,float(i)/11.)
	for side: float in [-1.,1.]:
		var pin := center+rot*Vector3(.112*side,.152,.003)
		g.tube(pin-rot.z*.008,pin+rot.z*.001,.0035,"brass_worn",8)
		g.oval(pin+rot.z*.002,Vector3(.005,.008,.008),"carmine",9)
	var edge := center-R*.010-rot.y*half.y
	g.feather(edge-rot.x*half.x,edge+rot.x*half.x,-rot.y*.053,.29)
	g.feather(edge-rot.x*half.x,edge-rot.x*half.x+rot.y*half.y*2.,-rot.x*.024,.16)

func _meter() -> void:
	var c := Vector3(4.088,2.147,2.835)
	g.box(c,Vector3(.004,.075,.088),"milk")
	var low := c+Vector3(.0023,-.03,0)
	var top := c+Vector3(.0023,.031,0)
	g.surface("sunflower").quad(top,top,low+D*.035,low-D*.035,R)
	g.tube(top,low-D*.035,.0018,"ebony",6)
	g.tube(top,low+D*.035,.0018,"ebony",6)
	g.tube(low+D*.035,low-D*.035,.0018,"ebony",6)
	for segment in [[Vector2(.015,-.004),Vector2(-.004,.008)],
			[Vector2(-.004,.008),Vector2(-.004,-.007)],
			[Vector2(-.004,-.007),Vector2(-.021,.001)]]:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		g.tube(c+Vector3(.003,a.x,a.y),c+Vector3(.003,b.x,b.y),.002,"iron",6)

func _flake(p: Vector3, across: Vector3, up: Vector3, key: String) -> void:
	var n := across.cross(up).normalized()
	var w := .36*across
	var h := .57*up
	g.surface(key).quad(p-across-h,p+w-up,p+across+h*.46,p-w+up,n)

func _switch_wear() -> void:
	# Hand wear around toggle plates. Keep faces just beyond the wall.
	for loc in [[Vector3(3.90,1.45,3.155),-R],[Vector3(5.37,1.45,2.45),-D],
		[Vector3(4.,1.45,5.215),R],[Vector3(5.18,1.45,4.53),-R]]:
		var forward: Vector3 = loc[1]
		var x := U.cross(forward)
		var center: Vector3 = loc[0]+forward*.0012
		g.spot(center,x*.123,U*.144,.145)
		g.spot(center+U*.004+forward*.0001,x*.076,U*.086,.183)
		for j in 6:
			var edge := center+forward*.0004+x*rng.randf_range(-.050,.050)-U*rng.randf_range(.047,.06)
			_flake(edge,x*rng.randf_range(.0004,.0022),U*rng.randf_range(.001,.003),"wax" if j%3 else "ivory")

func _pencil_marks() -> void:
	# A sequence of old height ticks on the interior reveal. Visible only
	# very close to the wooden frame, not an interface or current stat.
	for i in 6:
		var y := 1.195+.098*i+.015*cos(i*2.7)
		var p := Vector3(3.935,y,3.3786)
		var w := rng.randf_range(.012,.029)
		g.bar(p,p+Vector3(w,rng.randf_range(-.002,.002),0),.00084,.00042,"khaki")
		g.bar(p+Vector3(.004,-.003,0),p+Vector3(.005,.006,0),.00081,.00047,"khaki")
		if i in [1,3]:
			g.bar(p+Vector3(.001,.007,0),p+Vector3(.016,.006,0),.00065,.00041,"khaki")

func _pinheads() -> void:
	for y: float in [.188,.279,.82,1.201,1.730,1.973]:
		for z: float in [3.313,4.337]:
			var p := Vector3(3.882,y,z)
			g.tube(p,p+R*.009,.0014,"brass_worn",6)
		for z: float in [3.439,4.342]:
			var p := Vector3(5.162,y,z)
			g.tube(p,p+R*.009,.0014,"steel_old",6)

func _skirt_age() -> void:
	for edge in [
		[Vector3(.020,0,.231),D,5.035,R],[Vector3(.142,0,5.480),R,3.569,-D],
		[Vector3(3.880,0,.101),D,3.168,-R],[Vector3(3.880,0,4.38),D,1.03,-R],
		[Vector3(4.020,0,2.60),D,.65,R],[Vector3(5.16,0,4.36),D,1.042,-R],
		[Vector3(4.02,0,.164),D,2.105,R],[Vector3(5.28,0,2.430),R,1.41,-D]
	]:
		var length: float = edge[2]
		var direction: Vector3 = edge[1]
		var normal: Vector3 = edge[3]
		var j := 0.
		while j < length:
			j += rng.randf_range(.31,.43)
			if j > length: break
			var nail: Vector3 = edge[0]+direction*j+U*rng.randf_range(.034,.052)
			g.tube(nail-normal*.002,nail+normal*.0005,.0017,"steel_old",6)
		for i in roundi(length*4.):
			var p: Vector3 = edge[0]+direction*rng.randf_range(0.,length)+U*rng.randf_range(.011,.064)
			_flake(p,U.cross(normal)*rng.randf_range(.0007,.0053),U*rng.randf_range(.0008,.0018),
				"wool" if i%3 else "wax")

func _power_strip() -> void:
	var o := Vector3(.009,.267,1.327)
	g.rounded_box(o,Vector3(.020,.084,.148),.008,"jamb_dark",Basis(R,.012))
	g.rounded_box(o+R*.009,Vector3(.015,.078,.143),.007,"ivory",Basis(R,.012))
	for s: float in [-1.,1.]:
		var point := o + D*.034*s
		g.tube(point+R*.016,point+R*.021,.029,"wax",24)
		g.tube(point+R*.021,point+R*.022,.025,"ivory",24)
		for p: float in [-1.,1.]:
			var hole := point + R*.022 + D*.0095*p
			g.tube(hole,hole+R*.001,.0035,"ebony",8)
	for s: float in [-1.,1.]:
		var nut := o+R*.018 + U*.026*s
		g.tube(nut,nut+R*.002,.0028,"brass_worn",8)
	var plug := o-D*.034
	g.tube(plug+R*.021,plug+R*.039,.018,"ivory",18,.016)
	g.rounded_box(plug+Vector3(.041,-.006,0),Vector3(.028,.039,.032),.011,"ivory")
	g.tube(plug+Vector3(.042,-.021,0),plug+Vector3(.042,-.048,0),.009,"jamb_dark",10,.006)
	# The back brace starts above Y=.39. The cord loops below it, behind
	# the sitter's feet, and ends at the desk agent's actual strip inlet.
	var path := Curve3D.new()
	path.bake_interval = .016
	path.add_point(Vector3(.051,.221,1.293),Vector3.ZERO,Vector3(-.003,-.036,0))
	path.add_point(Vector3(.061,.083,1.285),Vector3(-.012,.067,.002),Vector3(.013,-.064,-.002))
	path.add_point(Vector3(.122,.005,1.275),Vector3(-.033,.001,.004),Vector3(.035,-.001,-.004))
	path.add_point(Vector3(.221,.005,1.215),Vector3(-.008,.001,.048),Vector3(.008,-.001,-.048))
	path.add_point(Vector3(.205,.005,1.081),Vector3(.004,0,.043),Vector3(-.004,0,-.041))
	path.add_point(Vector3(.212,.022,1.009),Vector3(-.001,-.005,.014),Vector3(0,.002,-.009))
	path.add_point(Vector3(.212,.026,.982),Vector3(0,0,.014))
	g.line(path.get_baked_points(),.0041,"ivory",8)
	g.tube(Vector3(.212,.026,.978),Vector3(.212,.026,1.003),.008,"jamb_dark",10,.006)
	g.spot(Vector3(.001,.262,1.327),D*.137,U*.093,.20)
