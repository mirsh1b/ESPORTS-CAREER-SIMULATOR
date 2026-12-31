extends RefCounted

# Contact at the underside of the headband, in workstation metres.
const SADDLE:=Vector3(.827,1.049,.505)
const SCALE:=1.17
const BAND:=Vector3(0,.112,-.0077)

static func hanging_pose() -> Transform3D:
	var facing:=Basis(Vector3.UP,PI*.5)*SCALE
	return Transform3D(facing,SADDLE-facing*BAND)
