extends Node
## Culls only the exterior layers of the main eye when no north-window
## aperture can intersect its frustum. Light/probe/mirror masks and the
## street's geometry, shadow casters, animation and state remain unchanged.
const EXTERIOR_MASK := (1 << 15) | (1 << 16)
const PAD := .10
var _apartment:Node3D
var _windows:Array[AABB]=[]
var _window_rooms:Array[Rect2]=[]
var _walls:Array[AABB]=[]
var _eye:Camera3D
var _masked:=0
var _xf:=Transform3D()
var _projection:=Vector4.ZERO
var _rect:=Vector2.ZERO
var _aspect:=-1
var _projection_kind:=-1
var _dirty:=true

func configure(apartment:Node3D) -> void:
	_apartment=apartment
	var spec:Dictionary=apartment.get_meta("tier_spec")
	for key in spec.windows:
		var w:Dictionary=spec.windows[key]
		# Thicker than all three actual north wall reveals. False positives
		# are harmless; an aperture is never clipped at a frame's edge.
		_windows.append(AABB(Vector3(w.from-PAD,w.sill-PAD,w.z-.40),
			Vector3(w.to-w.from+2.*PAD,w.lintel-w.sill+2.*PAD,.80)))
		_window_rooms.append(spec[key])
	# Only actual, static opaque structural boxes, already conservatively
	# inset by the architecture builder. Never infer opacity from a mesh
	# bounding box (doors, curtains and glass are deliberately excluded).
	var shell:=apartment.get_node_or_null("Shell")
	if shell:
		for instance:OccluderInstance3D in shell.find_children("*","OccluderInstance3D",true,false):
			var box:=instance.occluder as BoxOccluder3D
			if not box:continue
			var xf:=apartment.global_transform.affine_inverse()*instance.global_transform
			# Axis-aligned solids are the only admitted proof. Reject any
			# transformed/rotated box instead of growing a false occluder.
			if not xf.basis.is_equal_approx(Basis.IDENTITY):continue
			var extent:=box.size-Vector3.ONE*.030
			if minf(extent.x,minf(extent.y,extent.z))<=.012:continue
			_walls.append(AABB(xf.origin-extent*.5,extent))
	process_priority=100
	# Headless has no actual viewport render.
	set_process(DisplayServer.get_name()!="headless")

func _restore():
	if is_instance_valid(_eye) and _masked:
		_eye.cull_mask |= _masked
	_masked=0

func _exit_tree():
	_restore()

static func aperture_in_frustum(box:AABB, xf:Transform3D, planes:Array[Plane]) -> bool:
	var middle:=xf*(box.position+box.size*.5)
	var half:=box.size*.5
	for plane:Plane in planes:
		var local_normal:=xf.basis.transposed()*plane.normal
		var radius:=half.dot(local_normal.abs())
		if plane.distance_to(middle)>radius+.01:
			return false
	return true

# The perspective shadow volume of a convex opaque box is convex. If
# segments from the eye to all eight padded aperture corners intersect
# the *same* inset wall, every ray through that aperture is blocked.
# A combination of partial occluders is deliberately never assumed.
func _covered(aperture:AABB,eye:Vector3)->bool:
	for wall:AABB in _walls:
		if wall.has_point(eye):continue
		var all:=true
		for i in 8:
			if wall.intersects_segment(eye,aperture.get_endpoint(i))==null:
				all=false
				break
		if all:return true
	return false

func _process(_delta:float):
	if not is_instance_valid(_apartment):return
	var viewport:=_apartment.get_viewport()
	var camera:=viewport.get_camera_3d()
	if camera!=_eye:
		_restore()
		_eye=camera
		_dirty=true
	if not is_instance_valid(camera):return
	# User/scene-authored custom cull masks are preserved, not replaced.
	var pose:=camera.get_camera_transform()
	var projection:=Vector4(camera.fov,camera.size,camera.near,camera.far)
	var rect:=viewport.get_visible_rect().size
	if not _dirty and pose==_xf and projection==_projection and rect==_rect and _aspect==camera.keep_aspect and _projection_kind==camera.projection:return
	_xf=pose
	_projection=projection
	_rect=rect
	_aspect=camera.keep_aspect
	_projection_kind=camera.projection
	_dirty=false
	var local:=_apartment.to_local(pose.origin)
	var spec:Dictionary=_apartment.get_meta("tier_spec")
	var extent:Vector2=spec.footprint
	var safe_near:=maxf(.20,camera.near*4.)
	# The proof is valid only for a normal perspective camera inside the
	# apartment envelope. QA/editor free-flight and external views fail open.
	if camera.projection!=Camera3D.PROJECTION_PERSPECTIVE or local.x<.02 or local.z<safe_near or local.y<.02 or local.x>extent.x-.02 or local.z>extent.y-.02 or local.y>float(spec.ceiling)-.02:
		_restore()
		return
	var planes:=camera.get_frustum()
	for i in _windows.size():
		var aperture:AABB=_windows[i]
		if not aperture_in_frustum(aperture,_apartment.global_transform,planes):continue
		# In the window's own physical room the aperture is normally
		# visible. Fail open rather than ray-test every static wall.
		if _window_rooms[i].has_point(Vector2(local.x,local.z)) or not _covered(aperture,local):
			_restore()
			return
	var present:=camera.cull_mask & EXTERIOR_MASK
	_masked|=present
	if present:
		camera.cull_mask &= ~present
