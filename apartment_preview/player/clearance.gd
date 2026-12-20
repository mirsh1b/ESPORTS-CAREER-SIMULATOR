## Local pose constraints for narrow passages. Physics still owns locomotion;
## only the free walk's clothing and gait conform to the space around it.
extends RefCounted

var _query := PhysicsShapeQueryParameters3D.new()
var _faces:Array[Plane] = []
var _heights:PackedVector2Array = []
var _weight := 0.

func _init() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = .55
	shape.height = 1.51
	_query.shape = shape
	_query.collision_mask = 1

## One small overlap query for all limbs together. The apartment has box
## colliders, including the movable chair/backrest and folding bathroom door.
## Use their live orientation, not a second hand-maintained furniture list.
func gather(world:World3D,feet:Vector3,weight:float) -> void:
	_weight = weight
	_faces.clear()
	_heights.clear()
	if weight<=0.:
		return
	_query.transform.origin = feet+Vector3.UP*.799
	for hit in world.direct_space_state.intersect_shape(_query):
		var body:CollisionObject3D = hit.collider
		var owner_id := body.shape_find_owner(hit.shape)
		var col := body.shape_owner_get_owner(owner_id) as CollisionShape3D
		if not col or not col.shape is BoxShape3D:
			continue
		var frame := col.global_transform
		var half_size:Vector3 = col.shape.size*.5
		var point := frame.affine_inverse()*feet
		point = frame*point.clamp(-half_size,half_size)
		point.y = feet.y
		var toward := point-feet
		if toward.length_squared() < .00004:
			continue
		# The nearest point gives a continuous normal around table corners.
		_faces.append(Plane(toward.normalized(),point))
		var h := half_size.y*frame.basis.y.length()
		_heights.append(Vector2(frame.origin.y-h,frame.origin.y+h))

func active() -> bool:
	return not _faces.is_empty()

## Project only on the horizontal. A forearm can move freely above a table
## or in front of a window ledge, while toes still stop at the cabinet.
func fit(p:Vector3,radius:float,low:float,high:float,axis:Vector3=Vector3.ZERO,depth:float=0.) -> Vector3:
	var adjusted := p
	for i in _faces.size():
		var y := _heights[i]
		if low>y.y or high<y.x:
			continue
		var face := _faces[i]
		var extent := radius
		if depth>0.:
			var u := face.normal.dot(axis)
			extent = sqrt(lerpf(depth*depth,radius*radius,u*u))
		var overlap := face.distance_to(adjusted)+extent
		if overlap>0.:
			adjusted -= face.normal*overlap
	return p.lerp(adjusted,_weight)

## Move toe, heel and ankle together so the sock never shrinks against a wall.
func foot_shift(heel:Vector3,toe:Vector3,ankle:Vector3) -> Vector3:
	var shift := Vector3.ZERO
	for i in _faces.size():
		if _heights[i].x>ankle.y+.077:
			continue
		var face := _faces[i]
		var d := maxf(face.distance_to(heel)+.058,face.distance_to(toe)+.056)
		d = maxf(d,face.distance_to(ankle)+.090)+shift.dot(face.normal)
		if d>0.:
			shift -= face.normal*d
	return shift*_weight
