extends MeshInstance3D
## A small, single-bounce plane mirror. The virtual eye is reflected behind
## the medicine cabinet. Its offset frustum is the physical glass rectangle,
## not a centered second copy of the player's screen. Layer 20 excludes the
## mirror from its own view. The extra pass is idle outside the viewing frustum.

const CENTER := Vector3(5.788,1.523,3.376)
const PANEL := Vector2(.42,.63)
const MIRROR_LAYER := 1 << 19
var center:=CENTER
var panel:=PANEL
var portals:Array[Dictionary]=[]

static func mount(host:Node3D, at:Vector3, size:Vector2, yaw:float=0.) -> void:
	var glass:=new()
	glass.center=at
	glass.panel=size
	glass.rotation.y=yaw
	host.add_child(glass)

var _view: SubViewport
var _eye: Camera3D
var _surface: StandardMaterial3D

func _ready() -> void:
	name = "BathroomSilver"
	var apartment:=get_parent()
	while apartment and not apartment.has_meta("tier_spec"):
		apartment=apartment.get_parent()
	if apartment:
		var spec:Dictionary=apartment.get_meta("tier_spec")
		if spec.bath.has_point(Vector2(center.x,center.z)):
			portals.append(spec.links.hall_bath)
			portals.append(spec.links.room_hall)
	position = center
	var plate := QuadMesh.new()
	plate.size = panel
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
		# Soft fill from the vanity strip, confined to the face and clothing.
		var fill:=OmniLight3D.new()
		fill.name="VanityFill"
		fill.position=Vector3(-panel.x*.38,panel.y*.46,.055)
		fill.light_color=Color("ffe5d4")
		fill.light_energy=.39
		fill.light_specular=.18
		fill.light_cull_mask=(1 << 17) | (1 << 18)
		fill.omni_range=1.65
		fill.omni_attenuation=.72
		add_child(fill)

func _create_view() -> void:
	_view = SubViewport.new()
	_view.name = "Reflection"
	_view.size = Vector2i(roundi(768.*panel.aspect()),768)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.handle_input_locally = false
	_view.gui_disable_input = true
	_view.use_occlusion_culling = false
	_view.world_3d = get_world_3d()
	add_child(_view)
	_eye = Camera3D.new()
	_eye.name = "VirtualEye"
	_eye.cull_mask = 1 | (1 << 17) | (1 << 18)
	_eye.keep_aspect = Camera3D.KEEP_HEIGHT
	_view.add_child(_eye)
	_eye.current = true
	_surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_surface.albedo_color = Color(.97,.99,.99)
	_surface.metallic = 0.
	_surface.albedo_texture = _view.get_texture()
	_surface.uv1_scale = Vector3(-1,1,1)
	_surface.uv1_offset = Vector3(1,0,0)

func _visible_to(camera: Camera3D) -> bool:
	var pupil:=to_local(camera.global_position)
	if pupil.z<.025 or pupil.length()>6. or not (camera.cull_mask & MIRROR_LAYER):
		return false
	# Both bathroom portals are in constant-X walls. Reject the entire
	# panel only when both of its edges miss a doorway on the same side.
	var eye:=camera.global_position
	for portal in portals:
		if eye.x>=portal.at: continue
		var distance:=global_position.x-eye.x
		var fraction:float=portal.at-eye.x
		var a:=lerpf(eye.z,global_position.z,fraction/(distance+.5*panel.x))
		var b:=lerpf(eye.z,global_position.z,fraction/(distance-.5*panel.x))
		if maxf(a,b)<portal.from or minf(a,b)>portal.to: return false
	for plane:Plane in camera.get_frustum():
		var normal:=global_basis.transposed()*plane.normal
		var radius:=(.5*panel).dot(Vector2(normal.x,normal.y).abs())
		if plane.distance_to(global_position)>radius+.002:
			return false
	return true

# Select a render target near the projected height. Hysteresis prevents
# repeated reallocations while idle breathing straddles a threshold.
func _resolution(camera:Camera3D) -> void:
	var edge:=global_basis.y*panel.y*.5
	var height:=camera.unproject_position(global_position+edge).distance_to(
		camera.unproject_position(global_position-edge))
	var pixels:=_view.size.y
	if height>pixels*.89 or height<pixels*.36:
		var target:=768 if height>342. else (384 if height>171. else 192)
		if target!=pixels: _view.size=Vector2i(roundi(target*panel.aspect()),target)

func _project(pupil: Vector3) -> void:
	# Work in glass coordinates. The 15th-floor vanity faces south-to-north.
	var local:=to_local(pupil)
	var reflected:=to_global(Vector3(local.x,local.y,-local.z))
	var offset:=Vector2(local.x,-local.y)
	_eye.global_transform=Transform3D(global_basis*Basis(Vector3.UP,PI),reflected)
	_eye.set_frustum(panel.y,offset,local.z,16.)

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not _visible_to(camera):
		if _view != null and _view.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if _view == null:
		_create_view()
	_resolution(camera)
	_project(camera.global_position)
	if _view.render_target_update_mode != SubViewport.UPDATE_WHEN_VISIBLE:
		_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
