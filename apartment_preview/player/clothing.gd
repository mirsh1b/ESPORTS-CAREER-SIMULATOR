extends Skeleton3D
## Continuous clothing skin. Bone origins are in actor space, which is
## world-aligned. Each end follows the corresponding physical contact solver.
const Garment = preload("res://apartment_preview/player/suit.res")
const Art = preload("res://apartment_preview/art/materials.gd")
var spans := PackedFloat32Array()

func _ready() -> void:
	_bind("Back",Vector3.ZERO,Vector3.UP*.554)
	for n in [-1.,1.]:
		var suffix := "L" if n<0. else "R"
		var hip := Vector3(.10977*n,-.002,.0038)
		var knee := Vector3(.15253*n,-.428,-.03075)
		var ankle := Vector3(.19636*n,-.863,-.01892)
		var shoulder := Vector3(.18818*n,.465,-.02142)
		var elbow := Vector3(.35529*n,.273,-.01923)
		var wrist := Vector3(.48825*n,.1464,-.20683)
		_bind("Thigh"+suffix,hip,knee)
		_bind("Shin"+suffix,knee,ankle)
		_bind("Foot"+suffix,ankle,ankle+Vector3.FORWARD*.19)
		_bind("Arm"+suffix,shoulder,elbow)
		_bind("Sleeve"+suffix,elbow,wrist)
	reset_bone_poses()
	var suit := MeshInstance3D.new()
	suit.mesh = Garment
	suit.name = "Tracksuit"
	suit.layers = 1<<18
	suit.skeleton = NodePath("..")
	suit.skin = create_skin_from_rest_transforms()
	suit.extra_cull_margin = 2.
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .91
	mat.metallic_specular = .18
	var knit := Art.get_mat("cotton")
	mat.albedo_texture = knit.albedo_texture
	mat.normal_texture = knit.normal_texture
	mat.normal_enabled = mat.normal_texture!=null
	mat.normal_scale = .29
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	suit.material_override = mat
	add_child(suit)

func _bind(label:String,a:Vector3,b:Vector3) -> void:
	var index := add_bone(label)
	spans.append(a.distance_to(b))
	set_bone_rest(index,Transform3D(_basis(b-a,Vector3.RIGHT),a))

static func _basis(axis:Vector3,side:Vector3) -> Basis:
	var z := axis.normalized()
	var y := z.cross(side).normalized()
	if y.length_squared()<.01:
		y = z.cross(Vector3.UP if absf(z.y)<.9 else Vector3.FORWARD).normalized()
	return Basis(y.cross(z),y,z)

func fit(index:int,a:Vector3,b:Vector3,side:Vector3) -> void:
	var axis := b-a
	if axis.length_squared()<.000001:
		return
	var frame := _basis(axis,side)
	frame.z *= axis.length()/spans[index]
	set_bone_pose(index,Transform3D(frame,a))

func legs(n:float,hip:Vector3,knee:Vector3,ankle:Vector3,heel:Vector3,toe:Vector3,side:Vector3,sole:Vector3) -> void:
	var offset := 1 if n<0. else 6
	fit(offset,hip,knee,side)
	fit(offset+1,knee,ankle,side)
	fit(offset+2,ankle,ankle+(toe-heel).normalized()*.19,sole)

func arms(n:float,shoulder:Vector3,elbow:Vector3,wrist:Vector3,side:Vector3) -> void:
	var offset := 4 if n<0. else 9
	fit(offset,shoulder,elbow,side)
	fit(offset+1,elbow,wrist,side)

func stow(n:float,shoulder:Vector3) -> void:
	# Kitchen actions supply a separate pair of arms.
	for i in [4,5] if n<0. else [9,10]:
		set_bone_pose(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.01),shoulder))
