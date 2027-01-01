extends RefCounted
# Blender-authored monitor housings. Dynamic LCD, cursor, shaders, power and
# interaction geometry stay in their original game code; the GLBs are visual only.
const DIRECTORY:="res://assets/career_home/monitor_realism/"
static func available(id:String) -> bool:
	return ResourceLoader.exists(DIRECTORY+id+".glb")

static func add(d,id:String,point:Vector3,basis:=Basis.IDENTITY) -> bool:
	if not available(id):return false
	var packed:=load(DIRECTORY+id+".glb") as PackedScene
	if packed==null:return false
	var model:=packed.instantiate() as Node3D
	if model==null:return false
	model.name="RealMonitor_"+id
	d.root.add_child(model)
	model.transform=d._place*Transform3D(basis,point)
	return true

# Arm links are exported with neutral height one meter, endpoints local Y=0,1.
# Rescale axial height only; retain real cross-sectional dimensions.
static func span(d,id:String,a:Vector3,b:Vector3) -> bool:
	var ray:=b-a
	var length:=ray.length()
	if length<.001:return false
	var y:=ray/length
	var right:=Vector3.RIGHT if absf(y.dot(Vector3.RIGHT))<.95 else Vector3.BACK
	var z:=right.cross(y).normalized()
	var x:=y.cross(z).normalized()
	return add(d,id,a,Basis(x,y*length,z))

static func side_base_available() -> bool:
	return available("side_stand_base") and available("side_stand_post") and available("side_joint")

static func arm_available(white:bool) -> bool:
	var suffix:="_white" if white else "_dark"
	return available("arm_base"+suffix) and available("arm_link"+suffix) and available("arm_hinge"+suffix)
