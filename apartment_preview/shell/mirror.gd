extends MeshInstance3D
## A small, single-bounce plane mirror. The virtual eye is reflected behind
## the medicine cabinet. Its offset frustum is the physical glass rectangle,
## not a centered second copy of the player's screen. Layer 20 excludes the
## mirror from its own view. The extra pass is idle outside the sight lines
## through the real doorways, even when the viewer is still close to the glass.

const CENTER := Vector3(5.788,1.523,3.376)
const PANEL := Vector2(.42,.63)
const MIRROR_LAYER := 1 << 19
const TARGET_SIZE := Vector2i(320,480)

var _view: SubViewport
var _eye: Camera3D
var _surface: StandardMaterial3D

func _ready() -> void:
	name = "BathroomSilver"
	position = CENTER
	var plate := QuadMesh.new()
	plate.size = PANEL
	mesh = plate
	layers = MIRROR_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface = StandardMaterial3D.new()
	_surface.resource_name = "finish/bathroom_silver"
	_surface.albedo_color = Color(.84,.9,.88)
	_surface.roughness = .128
	_surface.metallic = .88
	material_override = _surface
	if DisplayServer.get_name() == "headless":
		set_process(false)
	else:
		_create_view()

func _create_view() -> void:
	_view = SubViewport.new()
	_view.name = "Reflection"
	_view.size = TARGET_SIZE
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.handle_input_locally = false
	_view.gui_disable_input = true
	_view.use_occlusion_culling = false
	_view.world_3d = get_world_3d()
	add_child(_view)
	_eye = Camera3D.new()
	_eye.name = "VirtualEye"
	_eye.cull_mask = 1
	_eye.keep_aspect = Camera3D.KEEP_HEIGHT
	_view.add_child(_eye)
	_eye.current = true
	_surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_surface.albedo_color = Color(.89,.94,.92)
	_surface.albedo_texture = _view.get_texture()
	_surface.uv1_scale = Vector3(-1,1,1)
	_surface.uv1_offset = Vector3(1,0,0)

func _seen_through(pupil: Vector3, split_x: float, z_min: float, z_max: float) -> bool:
	if pupil.x >= split_x:
		return true
	var dx := split_x-pupil.x
	var shallow := dx/(CENTER.x+.5*PANEL.x-pupil.x)
	var deep := dx/(CENTER.x-.5*PANEL.x-pupil.x)
	return lerpf(pupil.z,CENTER.z,shallow) >= z_min and lerpf(pupil.z,CENTER.z,deep) <= z_max

func _visible_to(camera: Camera3D) -> bool:
	var pupil := camera.global_position
	if pupil.z < CENTER.z+.025 or not (camera.cull_mask & MIRROR_LAYER):
		return false
	if not _seen_through(pupil,5.23,3.48,4.30) or not _seen_through(pupil,3.95,3.35,4.30):
		return false
	# Frustum versus the whole rectangle, not merely its centre. Otherwise
	# a thin visible sliver freezes while crossing the edge of the doorway.
	for plane: Plane in camera.get_frustum():
		var radius := (.5*PANEL).dot(Vector2(plane.normal.x,plane.normal.y).abs())
		if plane.distance_to(CENTER) > radius+.002:
			return false
	return true

func _project(pupil: Vector3) -> void:
	var depth := pupil.z-CENTER.z
	var reflected := pupil - Vector3.BACK*(2.*depth)
	var offset := Vector2(pupil.x-CENTER.x,CENTER.y-pupil.y)
	_eye.global_transform = Transform3D(Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD),reflected)
	_eye.set_frustum(PANEL.y,offset,depth,12.)

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not _visible_to(camera):
		if _view != null and _view.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if _view == null:
		_create_view()
	_project(camera.global_position)
	if _view.render_target_update_mode != SubViewport.UPDATE_WHEN_VISIBLE:
		_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
