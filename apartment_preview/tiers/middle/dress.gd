extends "res://apartment_preview/tiers/middle/meshkit.gd"

const P := preload("res://apartment_preview/tiers/middle/plan.gd")
var authored_sconce:=false
const OAK := Color("bd9b75")
const LIGHT_OAK := Color("c2ab8d")
const TEAL := Color("617777")
const DARK := Color("414543")
const MILK := Color("dfdcd0")
const STONE := Color("aab0a6")
const STEEL := Color("939995")
const LINEN := Color("b4baad")

func populate() -> void:
	_folded_rug()
	_shelf()
	_row_of_prints()
	_reading_shelf()
	_reading_sconce()
	_entry()
	_bath_lining()
	_shower()
	_vanity()
	_towels()
	_kitchen_rail()

func _folded_rug() -> void:
	# Two centimetre rough border around a washed denim runner. Keep
	# walking and furniture shapes on their physical floor, not the rug.
	var rows := PackedVector3Array()
	var colors := PackedColorArray()
	for j in 35:
		var v:=float(j)/34.
		for i in 23:
			var u:=float(i)/22.
			var x:=lerpf(1.775,2.52,u)+.011*pow(absf(2.*v-1.),6.)*sin(u*6.4)
			var z:=lerpf(1.099,2.879,v)+.008*pow(absf(2.*u-1.),5.)*cos(v*9.3)
			var h:=.0042+.0015*sin(v*13.9+u*5.7)+.0034*pow(1.-u,19.)*pow(v,5.)
			rows.append(Vector3(x,h,z))
			var trim:=clampf(1.-19.*minf(minf(u,1.-u),minf(v,1.-v)),0.,1.)
			colors.append(Color("818e84").lerp(Color("b1ac95"),trim*.544+.069*sin(v*55.)))
	drape(rows,23,"denim_runner",TEAL,Rect2(0,0,1.52,2.93),false,colors)
	for j in [0,34]:
		for i in 29:
			var u:=float(i)/28.
			var p:=Vector3(1.778+.742*u,.005,1.101 if j==0 else 2.879)
			var f:float=-1. if j==0 else 1.
			tube([p,p+Vector3(.0015,.0006,.0105*f),p+Vector3(.0018,-.00015,.017*f)],.00052,
				"denim_runner",Color("a4a493"),5)

func _shelf() -> void:
	var c:=Vector3(2.777,.543,2.315)
	# Floating narrow shelves with wood edges and a green fabric box.
	for v in [-1,1]:
		var f:=float(v)
		box(c+Vector3(0,0,.427*f),Vector3(.329,.893,.027),"oak",OAK,.0045)
		box(c+Vector3(.11,-.447,.372*f),Vector3(.044,.109,.047),"steel",DARK,.004)
	for y in [.126,.469,.778,.987]:
		box(Vector3(c.x,y,c.z),Vector3(.349,.035,.870),"oak",OAK,.0047,1.12)
	box(c+Vector3(.154,.044,0),Vector3(.031,.847,.835),"laminate",Color("78928c"),.0051)
	for i in 9:
		var t:=float(i)/8.
		var h:=rng.randf_range(.143,.244)
		var z:=c.z-.358+.042*i
		var b:=Color("607f7c").lerp(Color("b59373"),rng.randf_range(.0,.83))
		box(Vector3(c.x,.486+h*.5,z),Vector3(.214,h,.033),"paper",Color("d4cbb6"),.0013)
		box(Vector3(c.x-.115,.487+h*.5,z),Vector3(.017,h+.008,.037),"cloth",b,.0021)
		panel(Vector3(c.x-.124,.515+h*.53,z),FRONT*.020,-UP*.032,"paper",
			Color("c1c4ad").lerp(Color("cbdad2"),t))
	for i in 2:
		var z:=c.z+.139+i*.204
		box(Vector3(c.x,.889,z),Vector3(.289,.174,.183),"cloth",Color("8a9387"),.011)
		box(Vector3(c.x-.153,.917,z),Vector3(.016,.038,.057),"rubber",Color("55615b"),.006)
	var tray:=Vector3(c.x,1.012,c.z+.254)
	box(tray,Vector3(.233,.016,.28),"cloth",Color("455341"),.007)
	for s in [-1,1]:
		box(tray+Vector3(.11*s,.01,0),Vector3(.011,.022,.28),"oak",OAK,.004)
		box(tray+Vector3(0,.01,.134*s),Vector3(.21,.022,.011),"oak",OAK,.004)
	var tag:=tray+Vector3(-.043,.011,.029)
	box(tag,Vector3(.098,.005,.073),"rubber",DARK,.002)
	box(tag+UP*.003,Vector3(.082,.002,.058),"paper",MILK)
	tube([tag+RIGHT*.046,tag+Vector3(.12,.002,-.04),tag+Vector3(.125,.003,.026),tag+RIGHT*.046],.005,"cloth",TEAL,7)
	var key:=tray+Vector3(.032,.012,-.072)
	ring(key,UP,.019,.003,"steel",Color("ffcc72"),24,6)
	box(key-RIGHT*.047,Vector3(.062,.004,.009),"steel",Color("ffc266"))
	var j:=Vector3(c.x-.006,1.018,c.z-.117)
	lathe(j,[Vector2(.0001,.0),Vector2(.039,.0),Vector2(.058,.034),Vector2(.056,.097),Vector2(.047,.128),
		Vector2(.034,.151),Vector2(.036,.170)],"ceramic",Color("d5d4bd"),25)
	var stem:=j+UP*.152
	for i in 13:
		var jx:=float(i)
		var angle:=jx*2.399
		var off:=Vector3(cos(angle),0,sin(angle))
		var stem_tip:=stem+off*(.031+.050*absf(sin(.42*jx)))+UP*(.059+.115*absf(sin(i*.98)))
		tube([stem,stem.lerp(stem_tip,.54)+UP*.012,stem_tip],.00116,
			"leaf",Color("536a55"),6,4)
		var end:=stem_tip+off*(.069+.048*absf(cos(jx*1.3)))+UP*(.038-.069*absf(sin(jx*1.8)))
		_leaf_blade(stem_tip,end,.025+.016*absf(sin(jx*1.73)),jx)
	shade(Vector3(c.x,.00146,c.z),.472,1.027,.357)
	collider("OpenShelves",Vector3(c.x,.531,c.z),Vector3(.343,1.052,.870))

func _leaf_blade(base:Vector3,tip:Vector3,half:float,phase:float) -> void:
	var direction:=base.direction_to(tip)
	var right:=direction.cross(UP).normalized()
	var leaf:=PackedVector3Array()
	var colors:=PackedColorArray()
	var spine:=PackedVector3Array()
	for j in 17:
		var t:=float(j)/16.
		var w:=maxf(.00041,half*pow(maxf(0.,sin(t*PI)),.83)*(1.-.185*t))
		for i in 9:
			var u:=float(i)/4.-1.
			var flutter:=.00122*sin(14.8*t+phase+5.0*u)*u*u
			var arch:=.0104*sin(t*PI)*(1.-.62*u*u)+flutter
			var p:=base.lerp(tip,t)+right*w*u+UP*arch
			leaf.append(p)
			var green:=.29+.12*sin(phase*.82)+.12*sin(t*PI)+.17*exp(-31.*u*u)
			colors.append(Color("506f50").lerp(Color("87946d"),green))
			if i==4:spine.append(p+UP*.00021)
	drape(leaf,9,"leaf",Color("7e9476"),Rect2(0,0,1.0,1.0),false,colors)
	tube(spine,.00037,"leaf",Color("6d855d"),5)

func _row_of_prints() -> void:
	# A landscape diptych. Each contour crosses the seam at the same height.
	for j in 2:
		push(Vector3(.155,1.54,1.888-float(j)*.593),Basis(UP,PI*.5))
		box(Vector3.ZERO,Vector3(.552,.828,.025),"oak",Color("efa960"),.005)
		box(FRONT*.014,Vector3(.515,.791,.007),"paper",Color("ffe7bf"))
		if j==0:
			cylinder(Vector3(.06,.172,.018),Vector3(.06,.172,.020),.109,"paper",Color("ef9d59"),48)
		for layer in 5:
			var pts:=PackedVector3Array()
			for k in 64:
				var x:=float(k)/63.-.5
				var t:=x+j
				var h:=.045-.085*layer+.064*sin(t*4.3+layer*1.72)+.012*cos(t*12.+layer*2.83)
				var z:=.021+.0008*layer
				pts.append(Vector3(x*.486,h,z))
				pts.append(Vector3(x*.486,-.37,z))
			drape(pts,2,"paper",Color("afb08a").lerp(Color("183d31"),layer*.25),FULL)
		pop()
	# Reading ledge with a trailing vine over the headboard.
	box(Vector3(.24,1.61,3.825),Vector3(.215,.036,.625),"oak",OAK,.005)
	for i in 5:
		var h:=.154+.056*sin(i*3.71)
		box(Vector3(.219,1.628+h*.5,3.765+i*.045),Vector3(.139,h,.041),"paper",MILK.lerp(TEAL,i*.23),.003)
	var pot:=Vector3(.24,1.628,3.592)
	cylinder(pot,pot+UP*.139,.069,"porcelain",MILK,28,.085)
	for i in 16:
		var base:=pot+Vector3(.105,.18-.031*i,.024*sin(i))
		var tip:=base+Vector3(.044,-.075,.092*cos(i*3.6))
		cylinder(base,tip,.002,"leaf",TEAL,6)
		_leaf_blade(base,tip,.033,i*.33)

func _reading_shelf() -> void:
	# Compact wall shelf above the bed-side walkway, not another night stand.
	var c:=Vector3(1.884,1.398,4.087)
	box(c,Vector3(.494,.039,.183),"oak",OAK,.0046)
	for s in [-1,1]:
		box(c+Vector3(.169*float(s),-.11,.051),Vector3(.025,.183,.017),"steel",DARK,.004)
	var c0:=c+Vector3(.096,.074,-.021)
	cylinder(c0-UP*.054,c0+UP*.070,.038,"ceramic",Color("b1bbb0"),23,.027)
	ring(c0+UP*.068,UP,.027,.0029,"ceramic",Color("c4cabe"),22,7)
	box(c+Vector3(-.081,.037,-.024),Vector3(.174,.027,.110),"paper",Color("d5c9b9"),.004)
	box(c+Vector3(-.083,.062,-.017),Vector3(.155,.017,.098),"cloth",Color("7c938d"),.004)

func _reading_sconce() -> void:
	if authored_sconce:return
	var p:=Vector3(1.655,1.31,4.105)
	cylinder(p+Vector3(0,.012,.066),p+Vector3(0,.012,.043),.038,
		"steel",Color("a28f72"),19,.033)
	tube([p+Vector3(0,.012,.05),p+Vector3(0,.011,-.014),
		p+Vector3(0,.041,-.052)],.0082,"steel",Color("a28f72"),11,4)
	push(p+Vector3(0,-.026,-.058),Basis(RIGHT,-.21))
	lathe(Vector3.ZERO,[Vector2(.081,-.019),Vector2(.085,-.012),Vector2(.084,.014),
		Vector2(.071,.047),Vector2(.050,.069),Vector2(.027,.080),Vector2(.001,.084)],
		"porcelain",Color("e4dcc8"),28)
	lathe(Vector3.ZERO,[Vector2(.001,.056),Vector2(.038,.054),Vector2(.062,.025),Vector2(.079,-.014)],
		"porcelain",Color("e0d1b3"),26)
	ellipsoid(Vector3(0,.021,0),Vector3(.018,.030,.018),"bulb",Color("fff1d2"),16,9)
	pop()

func _entry() -> void:
	var c:=Vector3(4.029,1.583,4.002)
	box(c,Vector3(.033,.276,.245),"oak",OAK,.006)
	for j in 3:
		var z:=3.924+.077*float(j)
		tube([Vector3(4.005,1.59,z),Vector3(3.966,1.571,z),Vector3(3.954,1.612,z)],
			.0068,"steel",DARK,9,4)
		if j==1:
			var hood:=Vector3(3.925,1.52,z)
			ellipsoid(hood,Vector3(.033,.065,.044),"cloth",Color("6b7770"),14,8)
	box(Vector3(3.815,.019,4.151),Vector3(.415,.031,.049),"rubber",Color("73776f"),.005)
	var shoe_pos:=Vector3(3.849,.038,4.096)
	for i in 2:
		var pp:=shoe_pos+Vector3(.11*float(i),0,0)
		push(pp,Basis(UP,.171+.08*float(i)))
		ellipsoid(Vector3.ZERO,Vector3(.049,.031,.064),"cloth",Color("63716c"),17,9)
		box(Vector3(0,-.013,.018),Vector3(.092,.018,.128),"rubber",Color("4f5b52"),.008)
		pop()

func _tile_face(origin:Vector3,w:float,h:float,dir:Vector3,k:Color,pitch:float=.37) -> void:
	var y:=0.
	var row:=0
	while y<h-.015:
		var ht:=minf(pitch,h-y)
		var x:=0.
		while x<w-.014:
			var wd:=minf(.489,w-x)
			var p:=origin+dir*(x+wd*.5)+UP*(y+ht*.5)
			panel(p,dir*(wd-.0031),-UP*(ht-.00258),"porcelain",
				k.lerp(Color("c7c9c1"),.125*rng.randf()),Rect2(rng.randf(),rng.randf(),wd/.63,ht/.63))
			x+=wd
		y+=ht;row+=1

func _bath_lining() -> void:
	var seams:=Color("8d9690")
	# Ceramic panels over the two common service walls. Dry area is
	# modern semi-matte large-format tile rather than the old mosaic.
	panel(Vector3(4.910,1.12,2.571),RIGHT*1.436,-UP*2.23,"paint",seams)
	_tile_face(Vector3(4.189,.010,2.574),1.389,2.221,RIGHT,Color("c3c6b8"))
	panel(Vector3(4.899,1.11,4.168),-RIGHT*1.433,-UP*2.22,"paint",seams)
	_tile_face(Vector3(5.579,.009,4.166),1.389,2.213,-RIGHT,Color("b3bbae"))
	panel(Vector3(5.586,1.12,3.349),FRONT*1.565,-UP*2.231,"paint",seams)
	_tile_face(Vector3(5.582,.009,2.573),1.575,2.243,FRONT,Color("b9c3b8"))


func _fixture_geometry(path:String,center:Vector3,required:String,node_name:String)->bool:
	if not ResourceLoader.exists(path,"PackedScene"):return false
	var scene:=ResourceLoader.load(path,"PackedScene") as PackedScene
	if scene==null:return false
	var visual:=scene.instantiate() as Node3D
	if visual==null:return false
	if visual.find_child(required,true,false)==null:
		visual.free()
		return false
	# Keep the middle apartment palette, use the authored glaze and polished
	# metal finish coefficients (same chrome as the already fitted mixer).
	var material_cache:Dictionary={}
	for n:Node in visual.find_children("*","MeshInstance3D",true,false):
		var mi:=n as MeshInstance3D
		for i:int in mi.mesh.get_surface_count():
			var source:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if source==null:continue
			var key:=source.resource_name.to_lower()
			var finish:=""
			if key.begins_with("fixtureceramic"):finish="ceramic"
			elif key.begins_with("fixturechrome"):finish="chrome"
			elif key.begins_with("fixturesteel"):finish="steel"
			elif key.begins_with("fixturerubber"):finish="rubber"
			elif key.begins_with("fixturevoids"):finish="void"
			if finish.is_empty():continue
			if not material_cache.has(key):
				var m:=mats.get_surface(finish).duplicate() as StandardMaterial3D
				m.resource_name="Middle fixture / "+finish
				m.vertex_color_use_as_albedo=false
				m.albedo_color=source.albedo_color
				if finish=="chrome" or finish=="steel":
					m.metallic=source.metallic
					m.roughness=source.roughness
				material_cache[key]=m
			mi.set_surface_override_material(i,material_cache[key])
	visual.name=node_name
	visual.position=center
	root.add_child(visual)
	return true

func _shower() -> void:
	var c:=Vector3(5.182,.064,3.648)
	box(c,Vector3(.787,.123,.988),"porcelain",Color("c6cec3"),.0131)
	box(c+Vector3(0,.067,0),Vector3(.750,.015,.943),"stone",Color("c0cabf"),.0059)
	for i in 6:
		box(Vector3(5.16-.025*float(i),.138,3.973),Vector3(.012,.002,.071),"void",Color("727d77"),.00065)
	var line_x:=4.785
	box(Vector3(line_x,.151,3.647),Vector3(.023,.026,.841),"steel",STEEL,.0024)
	box(Vector3(line_x,1.083,4.061),Vector3(.023,1.866,.031),"steel",STEEL,.0038)
	box(Vector3(line_x,2.003,3.647),Vector3(.025,.018,.852),"steel",STEEL,.003)
	panel(Vector3(line_x,1.083,3.904),FRONT*.309,-UP*1.827,"glazing",Color(.71,.854,.912,.49))
	if not _fixture_geometry("res://apartment_preview/assets/photoreal/fixtures/middle_rain_shower.glb",Vector3(5.568,.992,3.691),"MiddleRainHeadHousing","MiddleRainShower"):
		var ptr:=Vector3(5.568,.992,3.691)
		cylinder(ptr,ptr-RIGHT*.076,.027,"chrome",STEEL,17,.018)
		tube([ptr-RIGHT*.075,Vector3(5.494,1.519,3.691),Vector3(5.490,1.881,3.691),
			Vector3(5.406,2.009,3.691),Vector3(5.277,2.009,3.691)],.012,"chrome",STEEL,15,6)
		cylinder(Vector3(5.277,2.015,3.691),Vector3(5.277,1.977,3.691),.088,"steel",STEEL,26,.079)
		for i in 18:
			var a:=TAU*float(i)/18.
			cylinder(Vector3(5.277+.063*cos(a),1.979,3.691+.063*sin(a)),
				Vector3(5.277+.063*cos(a),1.973,3.691+.063*sin(a)),.0032,"rubber",DARK,7)
	# Step pan and fixed glass edge only: do not close the open aisle.
	collider("ShowerTray",c,Vector3(.781,.125,.978))
	collider("ShowerScreen",Vector3(line_x,1.07,3.904),Vector3(.018,1.831,.312))

func _vanity() -> void:
	var a:=Vector3(4.939,.715,2.806)
	box(a,Vector3(.684,.393,.385),"oak",LIGHT_OAK,.011)
	for i in 2:
		var y:=.629+.162*float(i)
		box(Vector3(a.x,y,a.z+.19),Vector3(.668,.146,.039),"oak",OAK,.0056)
		box(Vector3(a.x,y+.048,a.z+.213),Vector3(.169,.014,.019),"steel",DARK,.0025)
	box(Vector3(a.x,.918,a.z),Vector3(.713,.038,.417),"stone",Color("d7d7ca"),.0082)
	if not _fixture_geometry("res://apartment_preview/assets/photoreal/fixtures/middle_vessel_basin.glb",Vector3(a.x,.937,a.z+.017),"MiddleVesselGlazedBody","MiddleVesselBasin"):
		var c:=Vector3(a.x,.94,a.z+.017)
		lathe(c,[Vector2(.181,.001),Vector2(.190,.018),Vector2(.197,.068),Vector2(.185,.080),
			Vector2(.165,.079),Vector2(.134,.062),Vector2(.089,.035),Vector2(.004,.023)],
			"ceramic",MILK,34,Basis.IDENTITY.scaled(Vector3(1.,1.,.844)))
		cylinder(c+UP*.025,c+UP*.030,.019,"chrome",STEEL,18)
		tube([c+Vector3(0,.009,-.178),c+Vector3(0,.152,-.178),c+Vector3(0,.186,-.154),
			c+Vector3(0,.184,-.081),c+Vector3(0,.159,-.075)],.0103,"chrome",STEEL,13,5)
	var m:=Vector3(a.x,1.544,2.590)
	box(m,Vector3(.593,.568,.021),"oak",OAK,.009)
	collider("Vanity",a,Vector3(.705,.421,.424))

func _towels() -> void:
	var c:=Vector3(4.396,1.33,4.126)
	cylinder(c+Vector3(0,0,-.04),c+Vector3(0,0,.037),.013,"steel",STEEL,14)
	cylinder(c+Vector3(0,0,-.038),c+Vector3(.296,0,-.038),.008,"chrome",STEEL,16)
	var cloth:=PackedVector3Array()
	for j in 25:
		var v:=float(j)/24.
		for i in 19:
			var u:=float(i)/18.
			var x:=c.x+.013+.274*u+.009*sin(v*7.)*pow(absf(2.*u-1.),4.)
			cloth.append(Vector3(x,c.y-.383*v,c.z-.051-.025*sin(TAU*2.9*u+v*.49)+.017*v*v))
	drape(cloth,19,"terry_towel",LINEN,Rect2(0,0,.69,1.13))

func _kitchen_rail() -> void:
	# A wall-fastened herb sill on the common wall, above the worktop
	# and away from the restored fridge's door/hand transfer.
	var a:=Vector3(3.103,1.716,1.057)
	box(a,Vector3(.158,.033,.526),"oak",OAK,.0043)
	for i in 3:
		var p:=a+Vector3(.0,.017,.15*(float(i)-1.))
		lathe(p,[Vector2(.036,0.),Vector2(.041,.014),Vector2(.052,.073),Vector2(.050,.082)],
			"ceramic",Color("d0cfc0").lerp(Color("8ca79a"),.24*float(i)),21)
		cylinder(p+UP*.077,p+UP*.078,.041,"paint",Color("555e4d"),17)
		for j in 5:
			var f:=float(j)
			var tip:=p+Vector3(.025*cos(f*2.399),.132+.016*absf(sin(f)),.030*sin(f*2.399))
			tube([p+UP*.077,tip],.0021,"paint",Color("657e63"),6)
			ellipsoid(tip,Vector3(.018,.012,.008),"paint",Color("8aa080"),13,7,Basis(UP,f*.57))
