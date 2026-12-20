extends RefCounted

## Interaction choreography is authored in the rig's canonical metres.
## Layout supplies a rigid fixture transform plus the station's world anchors.
## There is no global tier-specific position switch, and absence is identity.
const POINTS := ["approach","eye","focus","target","keyboard","mouse","brace"]

static func read(station:Dictionary)->Transform3D:
	var frame:Variant=station.get("fixture_frame")
	return frame if frame is Transform3D else Transform3D.IDENTITY

static func yaw(frame:Transform3D)->float:
	return atan2(-frame.basis.x.z,frame.basis.x.x)

static func local_entry(station:Dictionary,frame:Transform3D)->Dictionary:
	if frame==Transform3D.IDENTITY:
		return station
	var result:=station.duplicate(false)
	var inverse:=frame.affine_inverse()
	for key:String in POINTS:
		if result.has(key) and result[key] is Vector3:
			result[key]=inverse*result[key]
	result.erase("fixture_frame")
	return result

static func local_angles(world:Vector3,frame:Transform3D)->Vector3:
	world.y-=yaw(frame)
	return world

static func world_angles(local:Vector3,frame:Transform3D)->Vector3:
	local.y+=yaw(frame)
	return local

static func pressure(field:PackedVector3Array,frame:Transform3D)->PackedVector3Array:
	if frame==Transform3D.IDENTITY:
		return field
	var result:=PackedVector3Array()
	result.resize(field.size())
	for i in field.size():
		var p:=frame*Vector3(field[i].x,0.,field[i].z)
		p.y=field[i].y # Y is pressure depth, not height within the fixture.
		result[i]=p
	return result
