extends "res://apartment_preview/room/kit.gd"

## Wooden one-and-a-half bed; head faces +Z. Unfolded fabric coordinates are
## wrapped around the mattress, with a circular rim and longer pleated return.
const BED_X := .66
const TOP := .498
const HEAD_Z := 5.303
const FOOT_Z := 3.34
const SHEET := Color("f5eddb")
const STITCH := Color("b4a893")
const TARNISH := Color("938060")
const EDGE := Color("48626c")
const INTERVALS_X := 94
const INTERVALS_Z := 104

const Fabric := preload("res://apartment_preview/room/soft_bedding.gd")
const Photo := preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")
var fabric := Fabric.new()
var training_top:=false

# The owned desk/PC can keep the exact material rebuilt in the setup pass.
# Only the bed/nightstand instance receives the original furniture wood grade.
func assemble(parent:Node3D,palette:Surfaces,family:String,seed_value:int) -> Node3D:
	var fitted:=super.assemble(parent,palette,family,seed_value)
	for item:MeshInstance3D in fitted.find_children("*","MeshInstance3D",true,false):
		if not item.mesh is ArrayMesh:continue
		var mesh:=item.mesh as ArrayMesh
		for i in mesh.get_surface_count():
			if mesh.surface_get_name(i)!="walnut":continue
			var old:=item.get_active_material(i) as StandardMaterial3D
			if not old:continue
			if old.albedo_texture and old.albedo_texture.resource_path.begins_with(Photo.PATH):continue
			var wood:=old.duplicate() as StandardMaterial3D
			if Photo.bind(wood,"room/bed_walnut",.65,1.):
				wood.resource_name="Bed / old lacquered wood"
				item.set_surface_override_material(i,wood)
	return fitted

func populate() -> void:
	fabric.make(root)
	push(Vector3(BED_X,0,0))
	_cover()
	if training_top:
		_sweatshirt()
	# Mattress, side cord and the exposed patterned fitted sheet.
	box(Vector3(0,.3915,4.313),Vector3(1.13,.158,1.964),"linen",SHEET,.035,1.12)
	for x in [-.561,.561]:
		tube([Vector3(x,.423,3.345),Vector3(x,.423,5.272)],.0033,"cotton",STITCH,7)
	box(Vector3(0,.4708,5.022),Vector3(1.079,.0016,.49),"paper",Color("c7baa5"))
	panel(Vector3(0,.4720,5.022),RIGHT*1.082,FRONT*.494,"linen",SHEET,Rect2(.02,.07,2.18,1.06))
	_sew("Counterpane",false)
	_pillow()
	_sew("Pillowcase",true)
	_frame()
	pop()
	_nightstand()

func _sew(label: String, pillow: bool) -> void:
	var mesh := ArrayMesh.new()
	# The shadow under the pillow stays still while the near foam folds.
	for id: String in _batches.keys():
		if id in ["ao","ao_round"]: continue
		var batch: Batch = _batches[id]
		_ambient(label,id,batch)
		var data := batch.arrays()
		fabric.bind(data,pillow,INTERVALS_X+1 if id=="plaid" else 0,INTERVALS_Z+1)
		var index := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		mesh.surface_set_name(index,id)
		mesh.surface_set_material(index,mats.get_surface(id))
		_batches.erase(id)
	fabric.mount(label,mesh)

func _frame() -> void:
	var varnish := Color("efceb1")
	var trim := Color("a8947f")
	var leg := Color("bf9d77")
	var side_rail := Color("e2be97")
	shade(Vector3(0,.0013,4.32),1.512,2.38,.54)
	for x in [-.545,.545]:
		for z in [3.355,5.272]:
			box(Vector3(x,.119,z),Vector3(.077,.236,.065),"walnut",leg,.005,1.3)
			box(Vector3(x,.032,z),Vector3(.080,.017,.068),"iron",TARNISH,.003)
			box(Vector3(x,.011,z),Vector3(.061,.020,.051),"rubber",Color("3c3830"),.001)
			shade(Vector3(x,.0018,z),.165,.137,.49,true)
	for x in [-.579,.579]:
		box(Vector3(x,.274,4.318),Vector3(.034,.191,1.997),"walnut",side_rail,.002,1.05)
		box(Vector3(x,.192,4.318),Vector3(.039,.017,1.992),"walnut",trim,.002)
		box(Vector3(x,.347,4.318),Vector3(.041,.045,2.017),"walnut",varnish,.004)
	box(Vector3(0,.284,4.321),Vector3(1.134,.063,1.964),"walnut",trim,.005)
	box(Vector3(0,.517,5.335),Vector3(1.204,.686,.054),"walnut",varnish,.009,1.2)
	box(Vector3(0,.852,5.332),Vector3(1.212,.037,.066),"walnut",trim,.008)
	for x in [-.569,.569]:
		box(Vector3(x,.539,5.304),Vector3(.038,.611,.019),"walnut",trim,.005)
	for y in [.728,.795]:
		box(Vector3(0,y,5.306),Vector3(1.106,.013,.012),"walnut",trim,.003)
		box(Vector3(0,y+.004,5.299),Vector3(1.104,.002,.003),"iron",TARNISH)
	box(Vector3(0,.289,3.302),Vector3(1.205,.237,.042),"walnut",varnish,.006)
	box(Vector3(0,.402,3.305),Vector3(1.21,.026,.046),"walnut",trim,.004)
	collider("Bed", Vector3(0,.246,4.321),Vector3(1.209,.492,2.083))
	collider("Headboard",Vector3(0,.650,5.333),Vector3(1.21,.434,.062))
	marker("Pillow",Vector3(0,.61,4.99))

## The physical drop of a blanket wraps around the mattress edge. At the two
## foot corners the excess gathers as a radial fold instead of stretching flat.
func _fold(a: float,b: float) -> Vector3:
	var x := -.621+a*1.498
	var z := 3.093+b*1.74
	z += .019*sin(x*6.8+1.93)*b*b+.008*sin(x*15.3+1.6)*b*b
	x += .008*sin(z*9.3)+.014*sin(z*5.6)
	var dx := x-clampf(x,-.535,.553)
	var dz := minf(0.0,z-3.334)
	var over := sqrt(dx*dx+dz*dz)
	var wrinkle := .0024*sin(x*13.4-z*14.1)+.0018*sin(x*9.3+z*24.4+.88)
	wrinkle += .00275*sin(x*29.12+z*8.46+sin(z*16.1))
	wrinkle += .0013*sin(x*41.42-z*24.4+sin(x*21.5))
	var right_side := smoothstep(.32,.54,x)
	var left_side := smoothstep(.29,.54,-x)
	wrinkle += .006*right_side*sin(x*18+z*22.2)+.007*left_side*sin(z*16.7+x*22.1)
	# Soft diagonal gathering near the foot, away from the torso.
	wrinkle += (.011*exp(-pow((z-3.535-absf(x-.28)*.43)/.062,2))-
		.005*exp(-pow((z-3.615-absf(x-.28)*.43)/.050,2))) * smoothstep(.16,.42,x)
	wrinkle += .007*exp(-pow((z-4.665+x*.21)/.042,2))*smoothstep(.10,.36,-x)
	# The foot catches at one corner; draws of different lengths disappear
	# into the yarn. Keep the centre and the two hand plants unchanged.
	var left := smoothstep(.351,.478,-x)
	var right := smoothstep(.355,.489,x)*(1.-smoothstep(3.84,4.05,z))
	var catch := z-3.397+(x+.425)*.63+.021*sin(x*26.1)
	wrinkle += left*(.024*exp(-pow(catch/.056,2))+.012*exp(-pow((catch-.103)/.044,2)))
	var valley := x+.481-.048*sin(z*9.52)-.013*cos(z*12.18)
	wrinkle += left*(.013*exp(-pow(valley/.041,2))-.0037*exp(-pow((valley-.058)/.051,2)))
	var lip := z-3.661-.55*(x-.452)+.043*sin(6.7*x-.46)
	wrinkle += right*(.014*exp(-pow(lip/.056,2))+.009*exp(-pow((lip+.114)/.036,2)))
	var flounce := exp(-pow((z-3.358)/.079,2))*(1.-smoothstep(3.35,3.38,z))
	wrinkle += flounce*(.010*sin(17.9*x+.16)+.006*sin(33.34*x-.75))
	var y := TOP+wrinkle
	if over>.000001:
		var r := .073
		var arc := minf(over/r,PI*.5)
		var drop := maxf(over-r*PI*.5,0.0)
		var edge_sway := smoothstep(.062,.21,over)
		var direction := atan2(dz,dx)
		var folds := .013*sin(z*18.62+x*21.33+direction*4)+.007*sin(z*32.1-x*42.91)
		var out := maxf(.001, r*sin(arc)+edge_sway*(.023+folds+.008*sin(x*27.3)))
		x += dx*(out/over-1.0)
		z += dz*(out/over-1.0)
		y -= r*(1.0-cos(arc))+drop
		y += edge_sway*(.013*cos(z*11.31)+.009*sin(x*19.81))
		# A little more of the throw has slipped over one side. Preserve
		# clearance at the wood rail where the player leans on the bed.
		y += edge_sway*(.036*exp(-pow((z-4.477)/.215,2))-.019*exp(-pow((z-3.842)/.171,2)))
	return Vector3(x,y,z)

func _seam(points: PackedVector3Array) -> PackedVector3Array:
	# Several centimetres of fabric can gather at the same corner. Preserve
	# the edge without forcing a 4 mm cord to fold through itself.
	var clean := PackedVector3Array([points[0]])
	for i in range(1,points.size()-1):
		var p := points[i]*.66+(points[i-1]+points[i+1])*.17
		if p.distance_to(clean[-1]) >= .0075:
			clean.append(p)
	if clean[-1].distance_to(points[-1]) < .0075:
		clean.remove_at(clean.size()-1)
	clean.append(points[-1])
	return clean

func _cover() -> void:
	var cloth := PackedVector3Array()
	var colors := PackedColorArray()
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var end := PackedVector3Array()
	for j in range(INTERVALS_Z+1):
		var b := float(j)/INTERVALS_Z
		for i in range(INTERVALS_X+1):
			var a := float(i)/INTERVALS_X
			var p := _fold(a,b)
			cloth.append(p)
			var luminance := (1.0-.17*clampf((.49-p.y)/.24,0,1)-
				.067*maxf(0.0,sin(p.x*24+p.z*10.0)))
			colors.append(Color(luminance,luminance*.986,luminance*.962))
			if i==0: left.append(p)
			if i==INTERVALS_X: right.append(p)
			if j==0: end.append(p)
	drape(cloth,INTERVALS_X+1,"plaid",WHITE,Rect2(.03,.07,2.32,2.67),false,colors)
	tube(_seam(right),.004,"cotton",EDGE,7)
	tube(left,.004,"cotton",EDGE,6)
	tube(end,.005,"cotton",EDGE,7)
	# A folded band near the pillow. The light underside is exposed only at the return.
	var folded := PackedVector3Array()
	var top_seam := PackedVector3Array()
	var lip_seam := PackedVector3Array()
	for k in 10:
		var t := float(k)/9
		for i in range(INTERVALS_X+1):
			var a := float(i)/INTERVALS_X
			var b := 1.0-.052*(1.0-t)
			var p := _fold(a,b)
			var lip := .006+.005*pow(absf(t*2.0-1.0),2)
			var sign_rhs := smoothstep(.775,.845,a)
			p += Vector3(lip*sign_rhs,lip*(1.0-sign_rhs),.002*sin(17.0*a))
			if k == 0: top_seam.append(p)
			if k == 9: lip_seam.append(p)
			folded.append(p)
	drape(folded,INTERVALS_X+1,"plaid",Color("e7ebd8"),Rect2(.03,.35,2.32,.132))
	tube(top_seam,.0058,"cotton",Color("76827d"),7)
	tube(lip_seam,.0062,"cotton",EDGE,7)
	# A few thread ends terminate the rounded rim.
	for j in 17:
		var u := float(j)/16
		var start := _fold(1,.33+u*.14)
		tube([start,start+Vector3(.002,-rng.randf_range(.005,.012),.002)],.00062,"cotton",STITCH,4)
	shade(Vector3(0,.4732,5.056),.886,.437,.37,true)

func _pillow_half_width() -> float:
	return .365

func _pillow() -> void:
	push(Vector3(.004,.520,5.057),Basis(UP,-.046))
	var width:=_pillow_half_width()
	var upper := PackedVector3Array()
	var lower := PackedVector3Array()
	var colors := PackedColorArray()
	var rim := PackedVector3Array()
	var back := PackedVector3Array()
	var rt := PackedVector3Array()
	var lt := PackedVector3Array()
	for j in 33:
		var b := float(j)/16.0-1.0
		for i in 53:
			var a := float(i)/26.0-1.0
			var x := width*a*(1-.055*b*b+.021*sin(b*9.1))
			var z := .205*b*(1-.078*a*a+.015*sin(a*14.0))
			# Tuck the piped edges between the folded duvet and upholstered
			# headboard. Do not shift the calibrated centre under the head.
			z+=.022*smoothstep(.10,.20,-z)-.024*smoothstep(.04,.20,z)
			var roundness := pow(maxf(0,(1.0-pow(absf(a),2.40))*(1-b*b)),.415)
			var sx := smoothstep(.64,.99,absf(a))
			var sy := smoothstep(.63,.99,absf(b))
			# Each corner bends down under the weight of the piping; narrow
			# diagonal gathers terminate naturally before the centre.
			var pinch := .0047*sx*sin(9.9*b+a*3.1)+.003*sy*cos(18.4*a+3.1*b)
			pinch -= .011*sx+.008*sy+.008*sx*sy
			pinch += .0035*sx*sin(25*b-11*a)+.0023*sy*cos(34*a+13*b)
			var dent := -.017*exp(-pow((b+.19)*2.1,2)-pow(a*2.7,2))
			var crease := .0048*sy*sin(x*46.1+z*31.4)*roundness
			crease += .005*sx*cos(x*27.3-z*54.1)*roundness
			var dart := a-.66+b*.275+.046*cos(6.5*b)
			crease -= .009*exp(-pow(dart/.044,2))*smoothstep(.42,.91,-b)*roundness
			crease -= .008*exp(-pow((dart-.093)/.052,2))*smoothstep(.38,.93,-b)*roundness
			crease -= .011*exp(-pow((a+.655-.19*b)/.063,2))*smoothstep(.32,.89,b)*roundness
			var y := .105*roundness+pinch+dent*roundness+crease
			var p := Vector3(x,y,z)
			upper.append(p)
			# The fitted sheet is at .472 m. Flatten only the underside;
			# preserve the head target, perimeter and pressure weights.
			lower.append(Vector3(x,maxf(-.0477,-.051*roundness+pinch),z))
			colors.append(Color("fefffd").lerp(Color("c8c0ab"),.13*(sx+sy)))
			if i==0: lt.append(p)
			if i==52: rt.append(p)
			if j==0: rim.append(p)
			if j==32: back.append(p)
	lower.reverse()
	# Reverse X only to point the underside outwards, not the top cloth.
	var underside := PackedVector3Array()
	for j in 33:
		for i in 53:
			underside.append(lower[(32-j)*53+i])
	drape(upper,53,"linen",SHEET,Rect2(0,0,1.44,.817),false,colors)
	drape(underside,53,"linen",Color("cfc2ac"),Rect2(0,0,1.44,.817))
	back.reverse()
	lt.reverse()
	rim.append_array(rt.slice(1))
	rim.append_array(back.slice(1))
	rim.append_array(lt.slice(1))
	tube(rim,.0038,"cotton",STITCH,7)
	pop()

func _nightstand() -> void:
	# Facing north into the room. Keep the standing approach clear.
	push(Vector3(1.590,0,5.109),Basis(UP,PI))
	var warm := Color("f3cd95")
	for x in [-.17,.17]:
		for z in [-.143,.143]:
			box(Vector3(x,.071,z),Vector3(.038,.138,.038),"walnut",warm,.003)
	box(Vector3(0,.307,0),Vector3(.445,.375,.385),"walnut",Color("c6aa87"),.004)
	box(Vector3(0,.324,.19),Vector3(.414,.337,.018),"rubber",Color("322821"),.002)
	box(Vector3(0,.504,0),Vector3(.466,.026,.409),"walnut",warm,.004)
	for i in 2:
		var y := .229+i*.171
		box(Vector3(0,y,.202),Vector3(.401,.164,.015),"walnut",Color("ddc7ae"),.003,1.58)
		cylinder(Vector3(0,y,.209),Vector3(0,y,.228),.009,"metal",TARNISH,16)
		ellipsoid(Vector3(0,y,.232),Vector3(.017,.017,.012),"enamel",Color("604839"),14,8)
	shade(Vector3(0,.0013,0),.619,.555,.49)
	collider("Bedside",Vector3(0,.258,.007),Vector3(.462,.517,.433))
	# Analogue clock, two wound bells, a tiny handle and cast legs.
	push(Vector3(.087,.609,.049),Basis(UP,-.34))
	var case_color := Color("6c8078")
	cylinder(Vector3(0,0,-.039),Vector3(0,0,.008),.071,"enamel",case_color,40)
	cylinder(Vector3(0,0,.008),Vector3(0,0,.011),.0625,"paper",Color("ddd5be"),40)
	ring(Vector3(0,0,.014),FRONT,.065,.005,"metal",TARNISH,44,7)
	for i in 12:
		var a := TAU*i/12.0
		var xy := Vector3(sin(a),cos(a),0)
		cylinder(xy*.050+FRONT*.012,xy*.058+FRONT*.012,.0013,"rubber",Color("3e4343"),6)
	# Both apartment clocks share the same winter evening: 16:27.
	var hour_angle := TAU*(4.0+27.0/60.0)/12.0
	var minute_angle := TAU*27.0/60.0
	var hour_tip := Vector3(sin(hour_angle)*.031,cos(hour_angle)*.031,.013)
	var minute_tip := Vector3(sin(minute_angle)*.047,cos(minute_angle)*.047,.014)
	cylinder(FRONT*.013,hour_tip,.0023,"rubber",Color("39382f"),8)
	cylinder(FRONT*.014,minute_tip,.0016,"rubber",Color("39382f"),8)
	cylinder(FRONT*.013,FRONT*.015,.0045,"enamel",Color("964835"),14)
	for side in [-1,1]:
		var s := float(side)
		cylinder(Vector3(s*.038,-.049,-.015),Vector3(s*.052,-.092,-.005),.004,"metal",TARNISH,9)
		cylinder(Vector3(s*.031,.054,-.014),Vector3(s*.041,.076,-.014),.003,"metal",TARNISH,9)
		ellipsoid(Vector3(s*.045,.075,-.014),Vector3(.034,.016,.027),"enamel",case_color,19,9,Basis(FRONT,-s*.55))
	tube([Vector3(-.024,.065,-.015),Vector3(-.019,.098,-.015),Vector3(.019,.098,-.015),
		Vector3(.024,.065,-.015)],.002,"metal",TARNISH,6,3)
	shade(Vector3(0,-.0915,0),.175,.113,.44,true)
	pop()
	push(Vector3(-.103,.517,.044),Basis(UP,.08))
	for i in 2:
		box(Vector3(0,.012+i*.024,0),Vector3(.137,.024,.196),"paper",Color("bead8c"),.0013)
		box(Vector3(0,.023+i*.024,0),Vector3(.14,.002,.20),"paper",Color("8b513e") if i else Color("56716f"),.00065)
	panel(Vector3(0,.0483,0),RIGHT*.14,FRONT*.2,"print",WHITE,Rect2(.287,.525,.27,.374))
	shade(Vector3(0,.00048,0),.192,.234,.37)
	pop()
	pop()

# Folded training top follows the same deforming surface as the duvet.
func _sweatshirt() -> void:
	var ink:=Color("535e88")
	var cloth:=PackedVector3Array()
	for j in 35:
		for i in 29:
			var u:=i/28.
			var v:=j/34.
			var point:=_fold(.58+.37*u,.167+.222*v+.013*cos(u*6.))
			var t:=smoothstep(.75,.833,.58+.37*u)
			var puff:=.021+.019*sin(u*13.+v*6.)+.014*sin(v*19.-u*10.)+.047*pow(maxf(0.,sin(PI*v)),.55)
			point+=Vector3(t,.98-t,0)*maxf(.014,puff)
			cloth.append(point)
	drape(cloth,29,"cotton",ink,Rect2(0,0,.81,.77))
	var hood:=Vector3(.325,.567,3.63)
	ellipsoid(hood,Vector3(.171,.066,.132),"cotton",ink,24,12)
	ellipsoid(hood+UP*.042,Vector3(.106,.028,.072),"cotton",Color("161722"),24,10)
	for side:float in [-1.,1.]:
		var start:=hood+Vector3(.082,.035,.038*side)
		tube([start,start+Vector3(.068,-.006,.023*side),start+Vector3(.142,-.037,.003)],.003,"cotton",Color("aea992"),7)
