extends RefCounted
## The Blender meshes use metres, Y up after glTF import. Wall pieces
## face +Z. Workstation parts are already in their moving parent's frame.
const WALLS:={
	&"starter":preload("res://apartment_preview/modules/starter.glb"),
	&"middle":preload("res://apartment_preview/modules/middle.glb"),
	&"high":preload("res://apartment_preview/modules/high.glb")
}
const ARMS:=[
	preload("res://apartment_preview/modules/arms_1.glb"),
	preload("res://apartment_preview/modules/arms_2.glb"),
	preload("res://apartment_preview/modules/arms_3.glb"),
	preload("res://apartment_preview/modules/arms_4.glb")
]
const INTAKES:=[
	preload("res://apartment_preview/modules/chassis_1.glb"),
	preload("res://apartment_preview/modules/chassis_2.glb"),
	preload("res://apartment_preview/modules/chassis_3.glb"),
	preload("res://apartment_preview/modules/chassis_4.glb")
]

static func bed_wall(tier:StringName) -> Node3D:
	var wall:Node3D=WALLS[tier].instantiate()
	wall.name="HeadboardWall"
	wall.rotation.y=-PI*.5 if tier==&"high" else PI
	match tier:
		&"starter":wall.position=Vector3(.66,0,5.50)
		&"middle":wall.position=Vector3(.80,0,4.17)
		&"high":wall.position=Vector3(3.496,0,1.71)
	return wall

static func arms(level:int) -> Node3D:
	var pair:Node3D=ARMS[level-1].instantiate()
	pair.name="Armrests"
	return pair

static func intake(level:int) -> Node3D:
	var vents:Node3D=INTAKES[level-1].instantiate()
	vents.name="AirIntake"
	return vents
