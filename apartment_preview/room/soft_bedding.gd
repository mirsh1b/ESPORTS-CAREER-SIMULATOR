extends RefCounted

## One small skin for the blanket, pillowcase and their stitched rims. The
## compression is driven by actual seat / head contact from the player, not a
## free-running loop. No mesh updates or secondary physics while walking.
enum Joint { STILL, LOAD, EDGE_L, EDGE_R, HEAD, SIDE_L, SIDE_R, CHIN, CROWN }
const NAMES := [&"Pin",&"Body",&"FoldLeft",&"FoldRight",&"Head",&"Left",&"Right",&"Front",&"Rear"]
const HEAD_TARGET := Vector3(.667,.604,5.007)
const WEIGHT_LIMIT := 65535
var _bones: Skeleton3D
var _skin: Skin
const LoadField := preload("res://apartment_preview/room/bed_load.gd")
var field := LoadField.new()
var _pillow_skin:Skin
var _rest := 0.0

func make(parent: Node3D) -> void:
	_bones = Skeleton3D.new()
	_bones.name = "Fabric"
	_skin = Skin.new()
	for i in NAMES.size():
		_bones.add_bone(NAMES[i])
		if i > 0: _bones.set_bone_parent(i,Joint.STILL)
		_skin.add_bind(i,Transform3D.IDENTITY)
	_pillow_skin=_skin.duplicate() as Skin
	field.make(_bones,_skin)
	parent.add_child(_bones)

func mount(label: String, mesh: ArrayMesh) -> void:
	var item := MeshInstance3D.new()
	item.name = label + "_Solid"
	item.skeleton = NodePath("..")
	item.skin = _pillow_skin if label=="Pillowcase" else _skin
	item.mesh = mesh
	item.extra_cull_margin = .085
	_bones.add_child(item)

# All weights are normalised once. Quantise to the four native 16-bit skin
# weights with a residual on the fixed joint. That keeps coincident stitching
# and fabric positions together even far from the mesh's local origin.
func bind(data:Array, is_pillow:bool, columns:=0, rows:=0) -> void:
	if not is_pillow:
		field.attach(data,columns,rows)
		return
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var links := PackedInt32Array()
	var blend := PackedFloat32Array()
	links.resize(points.size()*4)
	blend.resize(points.size()*4)
	for i in points.size():
		var p := points[i]
		var j := i*4
		var m := 0.0
		var l := 0.0
		var n := 0.0
		var u := (p.x-HEAD_TARGET.x)/.261
		var v := (p.z-HEAD_TARGET.z)/.156
		var radial := Vector2(u,v).length()
		# Preserve the seam and the low underside. The little ridge on
		# either side rises and turns out as the filling is displaced.
		var top := smoothstep(.521,.576,p.y)
		m = (1.0-smoothstep(.19,.835,radial))*top
		var rim := smoothstep(.24,.66,radial)*(1.0-smoothstep(.745,1.14,radial))
		var available := minf(1.0-m,rim*top)
		var side := u*u/maxf(.00001,u*u+v*v)
		l = side*available
		n = (1.0-side)*available
		links[j+1] = Joint.HEAD
		links[j+2] = Joint.SIDE_L if u<0 else Joint.SIDE_R
		links[j+3] = Joint.CHIN if v<0 else Joint.CROWN
		var main := roundi(m*WEIGHT_LIMIT)
		var flap := mini(WEIGHT_LIMIT-main,roundi(l*WEIGHT_LIMIT))
		var tip := mini(WEIGHT_LIMIT-main-flap,roundi(n*WEIGHT_LIMIT))
		blend[j] = float(WEIGHT_LIMIT-main-flap-tip)/WEIGHT_LIMIT
		blend[j+1] = float(main)/WEIGHT_LIMIT
		blend[j+2] = float(flap)/WEIGHT_LIMIT
		blend[j+3] = float(tip)/WEIGHT_LIMIT
	data[Mesh.ARRAY_BONES] = links
	data[Mesh.ARRAY_WEIGHTS] = blend

func _fold(bone: int, axis: Vector3, angle: float, point: Vector3, offset: Vector3) -> void:
	var turn := Quaternion(axis,angle)
	_bones.set_bone_pose_rotation(bone,turn)
	_bones.set_bone_pose_position(bone,point-turn*point+offset)

func body(v: float) -> void:
	field.classic(clampf(v,0.,1.))

func head(v: float) -> void:
	var w := clampf(v,0.,1.)
	if _rest==w or not is_instance_valid(_bones): return
	_rest = w
	_bones.set_bone_pose_position(Joint.HEAD,Vector3.DOWN*(.024*w))
	for sign_value in [-1,1]:
		var side := float(sign_value)
		var ridge := HEAD_TARGET+Vector3.RIGHT*(.188*side)
		_fold(Joint.SIDE_L if sign_value<0 else Joint.SIDE_R,Vector3.BACK,.118*side*w,
			ridge,Vector3(.0036*side,.0033,0)*w)
		ridge = HEAD_TARGET+Vector3.BACK*(.111*side)
		_fold(Joint.CHIN if sign_value<0 else Joint.CROWN,Vector3.RIGHT,-.151*side*w,
			ridge,Vector3(0,.0026,.0023*side)*w)
