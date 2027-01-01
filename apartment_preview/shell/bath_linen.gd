extends RefCounted
## Washroom dressing. A single cut of vinyl bunches on ten curtain rings.
## The two towels hang over their own supports, with continuous rolled hems.

const Batch := preload("res://apartment_preview/shell/batch.gd")
const R := Vector3.RIGHT
const U := Vector3.UP
const D := Vector3.BACK
var g: Batch

func build(batch: Batch) -> void:
	g = batch
	for item in [
		["seafoam","paint","9cbfb1"],["shell","paint","f3e7c8"],
		["thin_green","paint","557f76"],["peach_loop","cotton","c78c66"],
		["cream_loop","cotton","e9d8b8"],["rust_loop","cotton","985946"]
	]:
		var mat := g.materials[item[1]].duplicate() as StandardMaterial3D
		mat.albedo_color = Color.html(item[2])
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.resource_name = "finish/"+item[0]
		g.materials[item[0]] = mat
	g.begin("Textiles")
	_curtain()
	_mat()
	_towels()
	_caddy()
	_paper()
	g.flush()

func _drape(u: float, v: float) -> Vector3:
	var curve := cos(u*9*TAU) + .16*sin(u*3*TAU+.35+v*1.1) + .10*sin(u*11*TAU+v*.45)
	var drop := sin(u*9*PI)
	var x := 5.335 + (.425+v*.102)*u + .024*sin(v*PI)*u + .007*v*sin(TAU*u)
	var y := 2.049 - 1.702*v - .012*drop*drop - v*v*(.013*sin(u*PI*3)+.012*u)
	var z := 4.723 + (.026+v*.018)*curve+.013*sin(2.8*v)-.034*v*v
	return Vector3(x,y,z)

func _curtain() -> void:
	g.tube(Vector3(5.28,2.117,4.728),Vector3(6.80,2.117,4.728),.012,"chrome",14)
	for sx: float in [-1.,1.]:
		var p := Vector3(6.04+.76*sx,2.117,4.728)
		g.tube(p,p-R*.057*sx,.03,"ivory",14,.016)
		g.tube(p,p-R*.013*sx,.038,"enamel",18)
		g.spot(p-R*.001*sx,U*.076,D*.076,.23)
	for i in 10:
		var head := _drape(float(i)/9.,0.)
		var point := Vector3(head.x,2.093,4.732)
		g.line(g.ring(point,D*.037,U*.055,20),.0035,"ivory",6)
		g.tube(head+D*.005-U*.009,head-D*.004-U*.009,.008,"brass_worn",10)
		g.tube(head+D*.006-U*.009,head-D*.005-U*.009,.004,"ebony",10)

	var spans := [
		[.000,.025,"shell",1],[.025,.028,"thin_green",1],[.028,.116,"seafoam",2],
		[.116,.124,"shell",1],[.124,.126,"thin_green",1],[.126,.648,"seafoam",10],
		[.648,.652,"thin_green",1],[.652,.666,"shell",1],[.666,.672,"thin_green",1],
		[.672,.711,"shell",1],[.711,.716,"thin_green",1],[.716,.730,"shell",1],
		[.730,.734,"thin_green",1],[.734,.973,"seafoam",4],[.973,.978,"thin_green",1],
		[.978,1.00,"shell",1]
	]
	for spec in spans:
		var divisions: int = spec[3]
		var rows := []
		for i in divisions+1:
			var row := PackedVector3Array()
			for j in 91:
				row.append(_drape(j/90.,lerpf(spec[0],spec[1],float(i)/divisions)))
			rows.append(row)
		g.surface(spec[2]).skin(rows,false,true)
	for u: float in [0.,1.]:
		var stitch := PackedVector3Array()
		for i in 26:
			stitch.append(_drape(u,i/25.))
		g.line(stitch,.0024,"shell",5)

func _mat() -> void:
	var c := Vector3(5.763,.0065,4.452)
	g.rounded_box(c,Vector3(.699,.011,.429),.005,"bathmat")
	g.spot(c-U*.005,R*.498,D*.302,.41)
	for sx: float in [-1.,1.]:
		for i in 29:
			var p := c+Vector3(sx*.347,-.001,float(i-14)*.0145)
			g.line([p,p+Vector3(sx*.020,.001,.005*sin(float(i)*.58)),
				p+Vector3(sx*(.027+.004*cos(float(i)*1.62)),-.003,.009*sin(float(i)*.62))],
				.0025,"cream_loop",5)
	for dir: float in [-1.,1.]:
		for item in [[.184,.005,"cream_loop"],[.163,.015,"cream_loop"],[.144,.003,"cream_loop"],[.13,.004,"cream_loop"]]:
			g.box(c+Vector3(0,.006,dir*item[0]),Vector3(.695,.0016,item[1]),item[2])
		for item in [[.320,.005],[.30,.010]]:
			g.box(c+Vector3(item[0]*dir,.0066,0),Vector3(item[1],.0016,.423),"cream_loop")
	for i in 5:
		var center := c+R*.113*(i-2)+U*.006
		for sign_x: float in [-1.,1.]:
			for sign_z: float in [-1.,1.]:
				var lo := center+R*(sign_x*.044)
				var hi := center+D*sign_z*.078
				g.bar(lo,hi,.005,.002,"cream_loop",PI*.5)
		g.box(center,Vector3(.016,.0018,.016),"cream_loop",Basis(U,PI*.25))

func _towels() -> void:
	var end1 := Vector3(6.154,1.567,3.319)
	var end2 := Vector3(6.460,1.567,3.319)
	g.tube(end1,end2,.009,"chrome")
	for p in [end1,end2]:
		g.tube(p-D*.079,p,.009,"chrome",10)
		g.tube(p-D*.079,p-D*.068,.025,"steel",14)
		g.oval(p,Vector3.ONE*.030,"chrome",10)
	_towel((end1+end2)*.5,.242,.566,Basis.IDENTITY,1.0)
	_towel(Vector3(5.374,1.468,4.615),.145,.381,Basis(Vector3.FORWARD,U,R),-.55)

func _towel(c: Vector3, width: float, drop: float, rot: Basis, bend: float) -> void:
	var track := [
		Vector2(-.025,-drop*.77),Vector2(-.023,-drop*.37),
		Vector2(-.021,-.11),Vector2(-.021,-.012),
		Vector2(-.016,.014),Vector2(-.006,.021),
		Vector2(.010,.019),Vector2(.020,.008),Vector2(.022,-.025),
		Vector2(.026,-.074),Vector2(.030,-drop*.33),Vector2(.033,-drop*.60),
		Vector2(.026,-drop*.78),Vector2(.026,-drop*.81),Vector2(.027,-drop*.87),
		Vector2(.027,-drop*.89),Vector2(.027,-drop*.91),Vector2(.028,-drop*.985),
		Vector2(.028,-drop)
	]
	var rows := []
	for p: Vector2 in track:
		var t := minf(1.,absf(p.y)/drop)
		var row := PackedVector3Array()
		for j in 23:
			var u := float(j)/22.
			var x := (u-.5)*width*(1-.04*t)+.020*bend*t*t
			var y := p.y+t*(.012*sin(u*6.6+bend+.64)+.005*sin(u*20.))
			var z := p.x+(.002+t*.013)*sin(21.*u+t*.75+bend)+.002*cos(u*16.)
			row.append(c+rot*Vector3(x,y,z))
		rows.append(row)
	for k in rows.size()-1:
		var key := "peach_loop" if bend > 0 else "cream_loop"
		if k in [12,14,16,17]:
			key = "cream_loop" if bend > 0 else "rust_loop"
		elif k == 15:
			key = "rust_loop" if bend > 0 else "peach_loop"
		g.surface(key).skin([rows[k],rows[k+1]],false,false)
	for side in [0,22]:
		var points := PackedVector3Array()
		for row in rows:
			points.append(row[side])
		g.line(points,.0025,"cream_loop",5)

func _caddy() -> void:
	# Two wire shelves in reach of the tub. Each slat has real gaps.
	var p := Vector3(5.36,1.125,5.117)
	for sz: float in [-1.,1.]:
		g.tube(p+Vector3(-.06,-.075,.146*sz),p+Vector3(-.06,.389,.146*sz),.006,"steel")
		for height: float in [.014,.332]:
			var anchor := p+Vector3(0,height,.146*sz)
			g.tube(anchor-R*.08,anchor-R*.052,.014,"chrome")
	for h: float in [0.,.29]:
		var mid := p+U*h
		for i in 7:
			var point := mid+R*(float(i-3)*.020)
			g.tube(point-D*.153,point+D*.153,.0035,"chrome",6)
		for sz: float in [-1.,1.]:
			var a := mid+Vector3(.068,0,.151*sz)
			g.tube(a,a-R*.14,.005,"chrome",8)
			g.tube(a,a+U*.061,.004,"steel",8)
			g.tube(a+U*.057,a+U*.057-R*.13,.004,"chrome",8)
		g.tube(mid+Vector3(.068,.056,-.151),mid+Vector3(.068,.056,.151),.004,"chrome")
	_bottle(p+Vector3(0,.004,-.096),.203,.049,"ivory","cobalt","cobalt")
	_bottle(p+Vector3(.009,.004,-.014),.174,.054,"mint","enamel","ivory")
	_bottle(p+Vector3(-.012,.004,.086),.151,.062,"enamel","jade","mint")
	_bottle(p+Vector3(0,.294,.083),.185,.045,"pale_blue","carmine","enamel")
	g.rounded_box(p+Vector3(0,.301,-.062),Vector3(.075,.019,.119),.009,"pale_blue")
	g.rounded_box(p+Vector3(.002,.320,-.069),Vector3(.056,.026,.080),.012,"shell")

func _bottle(c: Vector3, h: float, w: float, body: String, cap: String, band: String) -> void:
	g.tube(c,c+U*h*.73,w*.5,body,14)
	g.tube(c+U*h*.73,c+U*h*.796,w*.5,body,14,w*.405)
	g.tube(c+U*h*.796,c+U*h*.849,w*.405,body,14,w*.26)
	g.tube(c+U*h*.849,c+U*h*.866,w*.265,body,12)
	g.tube(c+U*h*.866,c+U*h,w*.29,cap,14)
	g.tube(c+U*h*.209,c+U*h*.611,w*.508,band,16)
	g.tube(c+U*h*.621,c+U*h*.652,w*.509,cap,16)
	g.oval(c+Vector3(w*.5,h*.45,0),Vector3(.003,w*.58,w*.48),body,10)

func _paper() -> void:
	var c := Vector3(6.68,.884,4.554)
	if _blender_wc_accessories(c):return
	g.box(c+R*.108,Vector3(.026,.106,.157),"ivory")
	g.box(c+R*.105,Vector3(.029,.069,.113),"steel")
	for sz: float in [-1.,1.]:
		g.tube(c+R*.108+D*sz*.067,c+D*sz*.067,.006,"chrome")
	g.tube(c-D*.073,c+D*.073,.008,"steel")
	g.tube(c-D*.05,c+D*.05,.054,"milk",20)
	g.tube(c-D*.0505,c+D*.0505,.026,"wool",14)
	g.tube(c-D*.0508,c+D*.0508,.021,"rubber",14)
	var arc := []
	for i in 8:
		var t := i/7.
		var a := lerpf(PI*.15,PI*.50,t)
		var origin := c+Vector3(-.055*sin(a),.055*cos(a),0)
		arc.append(PackedVector3Array([origin-D*.049,origin+D*.049]))
	for t in [.37,.83,1.]:
		var edge := c+Vector3(-.055-.010*t*t,-.113*t,0)
		arc.append(PackedVector3Array([edge-D*.049,edge+D*.049-U*.012*t]))
	g.surface("cream_loop").skin(arc,false,false)
	# Slim brush holder below, not in the walk lane.
	var pot := c+Vector3(-.017,-.877,-.018)
	g.tube(pot,pot+U*.167,.060,"ceramic",16,.053)
	g.tube(pot+U*.166,pot+U*.184,.047,"ivory",16,.025)
	g.tube(pot+U*.169,pot+Vector3(-.028,.393,.042),.012,"ivory",10)

func _blender_wc_accessories(at:Vector3) -> bool:
	const path := "res://apartment_preview/assets/photoreal/fixtures/starter_wc_accessories.glb"
	if not ResourceLoader.exists(path,"PackedScene"):return false
	var packed:=ResourceLoader.load(path,"PackedScene") as PackedScene
	if packed==null:return false
	var visual:=packed.instantiate() as Node3D
	if visual==null:return false
	for item in ["AccessoryHolderBackplate","AccessoryRollRod","AccessoryWoundPaper","AccessoryCardboardCore","AccessoryHangingPaper","AccessoryBrushCup","AccessoryBrushHandle","AccessoryBrushTuftArray"]:
		if visual.find_child(item,true,false)==null:
			visual.free();return false
	visual.name="StarterWCAccessoriesVisual"
	visual.position=at
	for item:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		var mat:=item.get_active_material(0)
		if mat==null:continue
		var key:=String(mat.resource_name)
		if key.begins_with("Accessory_steel"):item.material_override=g.materials["steel"]
		elif key.begins_with("Accessory_ivory"):item.material_override=g.materials["ivory"]
		elif key.begins_with("Accessory_ceramic"):item.material_override=g.materials["ceramic"]
		# Paper is intentionally a matte paper material, not the former towel fabric.
	g._zone.add_child(visual)
	return true
