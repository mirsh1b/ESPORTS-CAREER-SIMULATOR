extends "res://apartment_preview/room/kit.gd"

## Three real, continuous runs from behind the desk to the rear sockets.
## The reserve U loops rise as the case is pulled out; a wire never stretches
## from a fixed point in the cubby. One skinned surface, updated only in transit.
const PINS := [Vector3(-.205,.353,-.049), Vector3(-.209,.132,.005), Vector3(-.207,.206,-.052)]
const FEED := [.424,.542,.486]
const RADIUS := [.00356,.00321,.00218]
const JACKET := [Color("363431"),Color("393840"),Color("4b4644")]
const GUIDE := .574
const CLAMP := .665
const HANG := .0165
const BEND := .019
const SPAN := 8
const SIDES := 7
const CURVES := 5
const BUDGET := [1.73,1.61,1.61]
var rig:Skeleton3D
var _skin:=Skin.new()
var _last:=Transform3D.IDENTITY
var rest:=Transform3D.IDENTITY
var _cast:Node3D
var _flat:Node3D
var _body_fade:StandardMaterial3D
var _plate_fade:StandardMaterial3D

func populate() -> void:
	# The premium desk has its own PC and never assembles this cable run.
	rig=Skeleton3D.new()
	rig.name="Slack"
	root.add_child(rig)
	# Installed cable guides on the reverse side of the overhead divider.
	box(Vector3(.080,.604,.483),Vector3(.058,.018,.164),"walnut",Color("958368"),.0014)
	box(Vector3(.077,.629,.423),Vector3(.015,.056,.018),"walnut",Color("958368"),.0014)
	box(Vector3(.077,.629,.541),Vector3(.015,.056,.018),"walnut",Color("958368"),.0014)
	for k in 3:
		var p := Vector3(.080,GUIDE,FEED[k])
		cylinder(p-FRONT*.009,p+FRONT*.009,.0144,"rubber",Color("504d45"),14)
		cylinder(p-FRONT*.012,p+FRONT*.012,.004,"metal",Color("a09178"),10)
		for s in [-1,1]:
			box(p+Vector3(.0,.011,s*.010),Vector3(.015,.024,.002),"metal",Color("8b847b"),.00065)
	_flush("Guides")
	_bind()
	_contacts()

func _run_at(k:int,body:Transform3D) -> PackedVector3Array:
	var p:Vector3=body*PINS[k]
	var z:float=FEED[k]
	var dx:=clampf((body.origin.x-.4)/.618,0.,1.)
	var yaw:=clampf(atan2(-body.basis.x.z,body.basis.x.x)/(PI*.5),0.,1.)
	var q:float=[.0,.035,.017][k]
	var lip:float=[.447,.512,.486][k]
	var held_z:float=.509+PINS[k].z
	var v:float=[.0,-.041,-.022][k]
	var b:float=[.0,.014,-.011][k]
	# Rest, forward pull and right-angle presentation share control keys.
	# The final two rings remain tangent to the socket strain relief.
	var pts:=PackedVector3Array([
		Vector3(.099,GUIDE,z),
		Vector3(.103,.415,z).lerp(Vector3(.147,.326,z),dx),
		Vector3(.103,maxf(p.y-.116,.146),z-.009).lerp(Vector3(.272,.216+v,z+.003),dx).lerp(Vector3(.362,.221+v,z+.025),yaw),
		Vector3(.106,maxf(p.y-.169,.099),z-.024).lerp(Vector3(.395,.146+v,lip),dx).lerp(Vector3(.554,.149+v,lip+.062),yaw),
		Vector3(.124,maxf(p.y-.182,.082),z-.035).lerp(Vector3(.532,.16+v,held_z),dx).lerp(Vector3(.741,.121+v,lip+.111),yaw),
		Vector3(.139,maxf(p.y-.133,.104),p.z-.031).lerp(Vector3(.645,.16+(p.y-.18)*.33+v,held_z),dx).lerp(Vector3(.813,.117+v,p.z+.001),yaw),
		Vector3(.143,p.y-.052,p.z-.011).lerp(Vector3(.730,lerpf(.143+v,p.y,.79),p.z),dx).lerp(Vector3(p.x-.061-q*.32,p.y*.62+.018,p.z+.058+b),yaw),
		p-body.basis.x*lerpf(.025,.047,dx),p])
	return smooth_path(pts,CURVES)

func path_at(k:int,body:Transform3D) -> PackedVector3Array:
	var run:=_run_at(k,body)
	var run_length:=.0
	for i in range(1,run.size()): run_length+=run[i-1].distance_to(run[i])
	var z:float=FEED[k]
	# The actual polygonal lengths, not ideal arcs: no cumulative drift.
	var arc:=2.*SPAN*sin(PI/(2.*SPAN))*(HANG+BEND)
	var dip:float=(CLAMP+GUIDE+arc+run_length-BUDGET[k])*.5
	var pts:=PackedVector3Array([Vector3(.028,CLAMP,z)])
	for i in range(SPAN+1):
		var a:=PI*i/SPAN
		pts.append(Vector3(.028+HANG*(1.-cos(a)),dip-HANG*sin(a),z))
	for i in SPAN:
		var a:=PI*i/SPAN
		pts.append(Vector3(.061+BEND*(1.-cos(a)),GUIDE+BEND*sin(a),z))
	pts.append_array(run)
	return pts

func _frames(k:int,body:Transform3D) -> Array[Transform3D]:
	var pts:=path_at(k,body)
	var posed:Array[Transform3D]=[]
	var across:=FRONT
	for j in pts.size():
		var dir:=pts[maxi(0,j-1)].direction_to(pts[mini(pts.size()-1,j+1)])
		across=(across-dir*across.dot(dir)).normalized()
		posed.append(Transform3D(Basis(across,dir,across.cross(dir)),pts[j]))
	return posed

func _bind() -> void:
	var b:=Batch.new()
	var bones:=PackedInt32Array()
	var weights:=PackedFloat32Array()
	for k in 3:
		var path:=_frames(k,rest)
		for j in path.size():
			var joint:=rig.get_bone_count()
			var frame:=path[j]
			rig.add_bone("Line%d_%02d"%[k,j])
			rig.set_bone_rest(joint,frame)
			rig.set_bone_pose(joint,frame)
			_skin.add_bind(joint,frame.affine_inverse())
			for i in range(SIDES+1):
				var u:=float(i)/SIDES
				var n:=frame.basis.x*cos(TAU*u)+frame.basis.z*sin(TAU*u)
				var point:Vector3=frame.origin+n*RADIUS[k]
				b.add(point,n,n.cross(frame.basis.y),Vector2(u,float(j)/(path.size()-1)),JACKET[k])
				bones.append_array(PackedInt32Array([joint,0,0,0]))
				weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
				if i>0 and j>0:
					var v:=b.points.size()-1
					b.face(v-SIDES-2,v-SIDES-1,v,v-1)
	var arr:=b.arrays()
	arr[Mesh.ARRAY_BONES]=bones
	arr[Mesh.ARRAY_WEIGHTS]=weights
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	mesh.surface_set_name(0,"pc_cable")
	mesh.surface_set_material(0,mats.get_surface("pc_cable"))
	var cords:=MeshInstance3D.new()
	cords.name="ComputerLeads"
	cords.skeleton=NodePath("..")
	cords.mesh=mesh
	cords.skin=_skin
	cords.custom_aabb=AABB(Vector3(.0,.0,.35),Vector3(1.11,.70,.50))
	rig.add_child(cords)
	_last=rest

func _contacts() -> void:
	var base:=root
	_cast=Node3D.new()
	_cast.name="CaseContact"
	base.add_child(_cast)
	root=_cast
	shade(Vector3(.006,.00122,0.),.489,.278,.49)
	for x in [-.142,.128]:
		for z in [-.073,.073]:
			shade(Vector3(x,.00154,z),.072,.071,.58,true)
	_flush("CaseShadow")
	_body_fade=_fade_material(root)
	_flat=Node3D.new()
	_flat.name="CoverContact"
	base.add_child(_flat)
	root=_flat
	shade(Vector3(0.,.00131,0.),.423,.407,.54)
	_flush("PlateShadow")
	_plate_fade=_fade_material(root)
	root=base

func _fade_material(group:Node3D) -> StandardMaterial3D:
	var geom:=group.get_child(0) as MeshInstance3D
	var tint:=mats.get_surface("ao").duplicate() as StandardMaterial3D
	geom.material_override=tint
	group.visible=false
	return tint

func pose(body:Transform3D,cover:Transform3D,flat:float) -> void:
	if not body.is_equal_approx(_last):
		var index:=0
		for k in 3:
			for frame in _frames(k,body):
				rig.set_bone_pose(index,frame)
				index+=1
		_last=body
		_cast.visible=body.origin.x>.668
		if _cast.visible:
			var p:=body.origin
			_cast.transform=Transform3D(body.basis,Vector3(p.x,0.,p.z))
			_body_fade.albedo_color.a=smoothstep(.668,.923,p.x)*lerpf(1.,.36,clampf(p.y/.076,0.,1.))
	_flat.visible=flat>.57
	if _flat.visible:
		var p:=cover*Vector3(0.,.193,0.)
		_flat.position=Vector3(p.x,0.,p.z)
		_plate_fade.albedo_color.a=smoothstep(.57,.98,flat)
