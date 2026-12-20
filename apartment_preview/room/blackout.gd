extends "res://apartment_preview/room/kit.gd"

## One panel of the pair. Folds, sewn hems and rolled selvedges are bound
## to a sparse cloth lattice. Seven rigid rings travel on the same rail.
## Folding happens in the skin; no per-frame mesh generation or CPU cloth sim.
const BRASS := Color("958059")
const HEM := Color("667560")
const RAIL := 2.344
const TOP := 2.289
const HEM_HEIGHT := .074
const CENTRE := 1.96
const OPEN := .693
const OVERLAP := .036
const TRAVEL := OPEN+OVERLAP
const STEPS := 8
const ROWS := 46
const X_SEGS := 84
const RINGS := 7
const HANGERS := .084
const ROOT_INDEX := 4*(STEPS+1)
const CENTRE_FOLD := .243
const SKIN_UNITS := 65535
var _sign := 1.0
var _grip := .4
var _front := .247
var _row_y := PackedFloat32Array()
var _params: Dictionary = {}
var _rig := Skeleton3D.new()
var _links := Skin.new()
var _bottom: MeshInstance3D
var _rest_shadow := 0.0
var _last := -1.0

func set_side(right: bool) -> void:
	_sign = 1.0 if right else -1.0
	_grip = (TOP-(1.38 if right else 1.49))/(TOP-HEM_HEIGHT)
	_front = .247 if right else .292
	_row_y = PackedFloat32Array([0.,_grip,.737,1.])

func grasp(closed_fraction: float) -> Vector3:
	return Vector3(CENTRE+_sign*(OPEN-TRAVEL*closed_fraction),TOP-_grip*(TOP-HEM_HEIGHT),_front)

func _ring_u(i: int) -> float:
	return lerpf(HANGERS,.993,float(i)/(RINGS-1))

func _corner(v: float) -> float:
	# Leave the meeting edges slightly unstraight without introducing an
	# open slit at any height. Hands always touch the corresponding seam.
	return .005*(sin(7.21*v)-sin(7.21*_grip))+.006*(v-_grip)

func _outer(v: float) -> float:
	return 1.086+.007*sin(v*9.41+_sign)+.024*v

func _pleat(u: float,v: float) -> Vector3:
	var t := (u-HANGERS)/(.993-HANGERS)
	var phase := TAU*6.0*t+v*(.49*sin(u*17.9+_sign*.7+v*.54)+.22*cos(v*6.+u*23.))
	var x := lerpf(OPEN+_corner(v),_outer(v),u)
	var ripple := sin(phase+.40)*.0013+sin(2.0*phase+v*5.2)*.00085
	x += ripple*sin(u*PI)*sin(v*PI*.72)
	var z := CENTRE_FOLD-.039*cos(phase)+.006*sin(2.0*phase)
	z += .0021*sin(3.1*phase+9*v)*sin(PI*v)
	z += .009*v*sin(u*31.0-v*3.1)+v*v*.020+.006*sin(u*8.6+v*8.)
	# The left leaf passes in front of the right leaf by 45 mm. Restrict
	# deep pleats near the overlap; the two leading folds do not intersect.
	var tip := _front+.005*(sin(11*v)-sin(11*_grip))
	z = lerpf(tip,z,smoothstep(.04,.115,u))
	var scallop := .011*(.5-.5*cos(phase))
	var hem := .007*sin(21*u+_sign)+.0037*cos(43*u)
	var y := lerpf(TOP,HEM_HEIGHT,v)-scallop*pow(1.-v,12.)+hem*pow(v,13.)
	return Vector3(CENTRE+_sign*x,y,z)

func populate() -> void:
	_rig.name = "Tracks"
	for i in ROOT_INDEX+RINGS:
		_rig.add_bone("Carrier_%02d"%i)
		_links.add_bind(i,Transform3D.IDENTITY)
	root.add_child(_rig)
	_fabric()
	_lining()
	_rings()
	_rest_shadow = CENTRE+_sign*.897
	shade(Vector3(_rest_shadow,.00158,.257),.570,.313,.233)
	_sew()
	pose(0.0)

func _store(id: String, parameters: PackedVector2Array) -> void:
	var all: PackedVector2Array = _params.get(id,PackedVector2Array())
	all.append_array(parameters)
	assert(all.size()==_batch(id).points.size(), "Curtain vertex registration failed: "+id)
	_params[id] = all

func _fabric() -> void:
	var pts := PackedVector3Array()
	var coords := PackedVector2Array()
	var colors := PackedColorArray()
	# Order both sheets left to right. Their outward normals face the room.
	for j in range(ROWS+1):
		var v := float(j)/ROWS
		for i in range(X_SEGS+1):
			var u := float(i)/X_SEGS
			if _sign<0: u=1.-u
			var p := _pleat(u,v)
			pts.append(p)
			coords.append(Vector2(u,v))
			var tint := clampf(.785+(p.z-.196)*2.65,.704,1.0)
			tint *= 1.0-.12*exp(-v*33.0)-.16*exp(-(1.0-v)*18.0)
			tint *= .983+.016*sin(53.35*u+v*.65)*sin(8.76*u+v*2.35)
			colors.append(Color(.98*tint,tint,.99*tint))
	drape(pts,X_SEGS+1,"drape",WHITE,Rect2(.03,.11,1.84,3.22),false,colors)
	_store("drape",coords)

	# Reinforcing tape and two stitches just inside the two folded hems.
	for lower in [false,true]:
		var ribbon := PackedVector3Array()
		coords = PackedVector2Array()
		for q in 4:
			for i in range(X_SEGS+1):
				var u := float(i)/X_SEGS
				if _sign<0: u=1.-u
				var offset:float = [0.,.0028,.021,.024][q]
				if lower: offset=.024-offset
				var v := 1.-offset/(TOP-HEM_HEIGHT) if lower else offset/(TOP-HEM_HEIGHT)
				var p := _pleat(u,v)
				var relief := .0034 if q==1 or q==2 else .0012
				ribbon.append(p+FRONT*relief)
				coords.append(Vector2(u,v))
		drape(ribbon,X_SEGS+1,"cotton",HEM,Rect2(0,0,1.81,.046))
		_store("cotton",coords)

	# Physical double-fold at the leading edges, not an alpha card.
	for inner in [true,false]:
		var roll := PackedVector3Array()
		var hem := PackedVector3Array()
		var fold_uv := PackedVector2Array()
		coords = PackedVector2Array()
		var u := 0.0 if inner else 1.0
		for j in range(ROWS+1):
			var v := float(j)/ROWS
			var p := _pleat(u,v)
			roll.append(p)
			for k in 8: coords.append(Vector2(u,v))
			for k in 3:
				var b := float(k)/2.
				if _sign<0: b=1.-b
				if not inner: b=1.-b
				var a := lerpf(u,.028 if inner else .972,b)
				hem.append(_pleat(a,v)+FRONT*(.0011+.0018*sin(PI*b)))
				fold_uv.append(Vector2(a,v))
		tube(roll,.0049,"cotton",Color("526b60"),7)
		_store("cotton",coords)
		drape(hem,3,"cotton",Color("78816d"),Rect2(.03,.07,.042,3.22))
		_store("cotton",fold_uv)

func _lining() -> void:
	# A second physical opaque layer behind the folded face. It lies just
	# forward of the gauze. Window light hits the lining rather than the
	# outward ridges. Both layers share the same ring and hem trajectory.
	var lining := PackedVector3Array()
	var params := PackedVector2Array()
	const ROW_COUNT := 23
	const WIDTH := 28
	for j in range(ROW_COUNT+1):
		var v := float(j)/ROW_COUNT
		for i in range(WIDTH+1):
			var u := float(i)/WIDTH
			if _sign<0: u=1.-u
			var p := _pleat(u,v)
			# The rear edge also overlaps but the two linings do not sit on
			# the same plane. Tulle and plant are both further behind.
			var tremble := .0018*sin(37.1*u+4.31*v)+.00085*sin(23.4*u-4.1*v)
			p.z = .1818-.00342*_sign+tremble
			p.y += .0048*(2.*v-1.)
			lining.append(p)
			params.append(Vector2(u,v))
	drape(lining,WIDTH+1,"cotton",Color("3a413a"),Rect2(.01,.07,1.66,3.10))
	_store("cotton",params)

func _rings() -> void:
	for i in RINGS:
		var p := _pleat(_ring_u(i),0.)
		var mark := Vector2(-1.,float(ROOT_INDEX+i))
		# Each ring, clip and ferrule is rigid; the billowing cloth below
		# cannot scale the brass. The centre bracket always stays clear.
		var old := _batch("metal").points.size()
		ring(Vector3(p.x,RAIL,.223),RIGHT,.024,.0027,"metal",BRASS,20,6)
		cylinder(Vector3(p.x,RAIL-.022,.223),p,.0034,"metal",BRASS,9)
		var data := PackedVector2Array()
		data.resize(_batch("metal").points.size()-old)
		data.fill(mark)
		_store("metal",data)
		old = _batch("iron").points.size()
		box(p+Vector3(0,-.006,.004),Vector3(.013,.018,.016),"iron",BRASS,.002)
		data = PackedVector2Array()
		data.resize(_batch("iron").points.size()-old)
		data.fill(mark)
		_store("iron",data)

func _sew() -> void:
	var cloth := ArrayMesh.new()
	for id: String in _batches:
		var data: Batch = _batches[id]
		var geometry := data.arrays()
		if id=="ao":
			var shadow := ArrayMesh.new()
			shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,geometry)
			shadow.surface_set_name(0,id)
			shadow.surface_set_material(0,mats.get_surface(id))
			_bottom = MeshInstance3D.new()
			_bottom.name = "UnderHem"
			_bottom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_bottom.mesh = shadow
			root.add_child(_bottom)
			continue
		_bind(geometry,_params[id])
		var section := cloth.get_surface_count()
		cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,geometry)
		cloth.surface_set_material(section,mats.get_surface(id))
		cloth.surface_set_name(section,id)
	var item := MeshInstance3D.new()
	item.name = "Blackout"
	item.skeleton = NodePath("..")
	item.skin = _links
	item.mesh = cloth
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	# A conservative bound covers both extremes and the small trailing wave.
	var box_bounds := cloth.get_aabb().grow(.096)
	box_bounds = box_bounds.merge(AABB(box_bounds.position-RIGHT*TRAVEL*_sign,box_bounds.size))
	item.custom_aabb = box_bounds
	_rig.add_child(item)
	_params.clear()
	_batches.clear()

func _bind(data: Array, params: PackedVector2Array) -> void:
	var indices := PackedInt32Array()
	var weights := PackedFloat32Array()
	indices.resize(params.size()*4)
	weights.resize(params.size()*4)
	for i in params.size():
		var p := params[i]
		var k := i*4
		if p.x<0:
			indices[k]=int(p.y)
			weights[k]=1.
			continue
		var cell := mini(STEPS-1,floori(p.x*STEPS))
		var row := 0 if p.y<_grip else (1 if p.y<.737 else 2)
		var u := p.x*STEPS-cell
		var v := inverse_lerp(_row_y[row],_row_y[row+1],p.y)
		var first := cell+row*(STEPS+1)
		indices[k]=first
		indices[k+1]=first+1
		indices[k+2]=first+STEPS+1
		indices[k+3]=first+STEPS+2
		var a := roundi((1.-u)*(1.-v)*SKIN_UNITS)
		var b := mini(SKIN_UNITS-a,roundi(u*(1.-v)*SKIN_UNITS))
		var c := mini(SKIN_UNITS-a-b,roundi((1.-u)*v*SKIN_UNITS))
		weights[k] = float(a)/SKIN_UNITS
		weights[k+1] = float(b)/SKIN_UNITS
		weights[k+2] = float(c)/SKIN_UNITS
		weights[k+3] = float(SKIN_UNITS-a-b-c)/SKIN_UNITS
	data[Mesh.ARRAY_BONES] = indices
	data[Mesh.ARRAY_WEIGHTS] = weights

func _progress(u: float, v: float, phase: float, closing: bool) -> float:
	# A brief delay at the lower hem and in successive folds. The hand
	# contacts follow the exact timing curve; the last fold then settles.
	var lag := .072*maxf(0.,v-_grip)/(1.-_grip)+.032*sin(PI*u)
	var f := smoothstep(lag,1.+lag,phase)
	return f if closing else 1.-f

func pose(closed_fraction: float, phase := -1., closing := true) -> void:
	if phase<0 and _last==closed_fraction: return
	_last = closed_fraction
	var foot := closed_fraction
	for j in 4:
		var v := _row_y[j]
		for i in range(STEPS+1):
			var u := float(i)/STEPS
			var f := _progress(u,v,phase,closing) if phase>=0. else closed_fraction
			var dx := -_sign*TRAVEL*(1.-u)*f
			var W := 1.0-.223*f*smoothstep(0.,.125,u)
			var billow := sin(PI*f)*maxf(0.,v-_grip)
			var dy := .010*billow*sin(17.31*u+3.45*f+_sign)
			var dz := CENTRE_FOLD*(1.-W)+billow*(.031+.011*cos(19.2*u+f*6.3))
			var index := j*(STEPS+1)+i
			_rig.set_bone_pose_scale(index,Vector3(1.,1.,W))
			_rig.set_bone_pose_position(index,Vector3(dx,dy,dz))
			if j==3 and i==0: foot=f
	for i in RINGS:
		var u := _ring_u(i)
		var f := _progress(u,0.,phase,closing) if phase>=0. else closed_fraction
		_rig.set_bone_pose_position(ROOT_INDEX+i,RIGHT*(-_sign*TRAVEL*(1.-u)*f))
	var width := 1.+TRAVEL*foot/.570
	var centre := _rest_shadow-_sign*TRAVEL*.5*foot
	_bottom.scale = Vector3(width,1.,1.)
	_bottom.position = Vector3(centre-width*_rest_shadow,0.,0.)
