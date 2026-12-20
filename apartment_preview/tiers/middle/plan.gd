extends RefCounted

## Independent geometry, in metres. The exterior street alone is shifted
## down 24 m. The floor and player keep the original +Y convention.
const WIDTH := 5.72
const DEPTH := 4.30
const CEILING := 2.64
const WALL := .13
const ROOM_DIVIDER := 3.03
const BATH_SIDE := 4.14
const BATH_FRONT := 2.52
const KITCHEN_END := 2.45
const WINDOW_SILL := .82
const WINDOW_HEAD := 2.23
const WINDOW_ROOM := Vector2(1.62,2.89)
const WINDOW_KITCHEN := Vector2(3.42,5.02)
const DOOR_ROOM := Vector2(3.04,3.98)
const DOOR_BATH := Vector2(2.96,3.80)
const DOOR_KITCHEN := Vector2(3.08,4.05)
const DOOR_ENTRY := Vector2(3.16,4.04)
const DOOR_HEAD := 2.105
const DESK_ORIGIN := Vector3(2.18,0,.133)
const BED_ORIGIN := Vector3(.10,0,-1.10)
const KITCHEN_ORIGIN := Vector3(-1.08,0,0)
const DESK_APPROACH := Vector3(.38,0,1.473)
const CASE_APPROACH := Vector3(1.78,0,1.80)
const DESK_PALM := Vector3(1.43,.75517,.831)
const BED_APPROACH := Vector3(1.765,0,3.30)
const ENTRY_APPROACH := Vector3(3.60,0,3.585)
const ROOM_WINDOW_APPROACH := Vector3(2.26,0,.78)
const KITCHEN_WINDOW_APPROACH := Vector3(4.29,0,.80)
const AREA_LIMIT := 25.

static func area_upper_bound() -> float:
	return WIDTH*DEPTH

static func desk_frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP,-PI*.5),DESK_ORIGIN)

static func bed_frame() -> Transform3D:
	return Transform3D(Basis.IDENTITY,BED_ORIGIN)

static func kitchen_frame() -> Transform3D:
	return Transform3D(Basis.IDENTITY,KITCHEN_ORIGIN)

static func windows() -> Dictionary:
	return {
		"room":{"center":Vector3((WINDOW_ROOM.x+WINDOW_ROOM.y)*.5,(WINDOW_SILL+WINDOW_HEAD)*.5,.075),
			"normal":Vector3.BACK,"width":WINDOW_ROOM.y-WINDOW_ROOM.x,
			"height":WINDOW_HEAD-WINDOW_SILL,"approach":ROOM_WINDOW_APPROACH},
		"kitchen":{"center":Vector3((WINDOW_KITCHEN.x+WINDOW_KITCHEN.y)*.5,(WINDOW_SILL+WINDOW_HEAD)*.5,.075),
			"normal":Vector3.BACK,"width":WINDOW_KITCHEN.y-WINDOW_KITCHEN.x,
			"height":WINDOW_HEAD-WINDOW_SILL,"approach":KITCHEN_WINDOW_APPROACH}}
