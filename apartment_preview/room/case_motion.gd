extends RefCounted

## A real extract / turn / unlatch / lay down cycle. Casing and internal parts
## travel on the same node. The four feet move up before the bottom shelf ends,
## so the metal floor of the chassis never cuts through the veneer.
const START := Vector3(.400,.0645,.509)
const FLOOR := Vector3(1.018,0.,.523)
const VIEW := Vector3(1.590,.437,.602)
const FOCUS := Vector3(1.02,.216,.525)
const APPROACH := Vector3(1.824,0,.648)
const DURATION := 2.45
const CURSOR := Vector3(.610,.325,.509)
const HANDLE := Vector3(.728,.405,.498)
const SIDE_Y := .018
const TOWER_CENTRE := .211
const Hardware := preload("res://apartment_preview/room/tower_hardware.gd")
const Cords := preload("res://apartment_preview/room/case_cords.gd")
const Desk := preload("res://apartment_preview/room/desk.gd")
var moving := false
var opened := false
var time := 0.
var _room: Node3D
var _tower: Node3D
var _art := Hardware.new()
var _cords := Cords.new()
var _position := START+Vector3.UP*TOWER_CENTRE
var _current := {}

func fit(host: Node3D,desk: Desk) -> void:
	_room = host
	_tower = desk.moving_parts["Tower"]
	_art.assemble(_tower,desk.mats,"Casework",381)
	_art.root.position = START
	_cords.rest = Transform3D(Basis.IDENTITY,START)
	_cords.assemble(host,desk.mats,"Tether",7113)
	apply()

func station() -> Dictionary:
	return {
		"id":"case_desk", "kind":"panel", "opened":opened, "moving":moving,
		"duration":DURATION, "blocked":false, "reason":"",
		"label":"Закрыть системник" if opened else "Осмотреть системник",
		"approach":_room.to_global(APPROACH), "eye":_room.to_global(VIEW),
		"focus":_room.to_global(FOCUS), "fov":49., "radius":2.06,
		"target":_room.to_global(CURSOR), "targets":[_room.to_global(CURSOR),_room.to_global(HANDLE)]
	}

func toggle() -> bool:
	if moving: return false
	opened = not opened
	moving = true
	return true

func advance(dt: float, powered: bool) -> void:
	if moving:
		var step := maxf(dt,0.)
		time = move_toward(time,DURATION if opened else 0.,step)
		if absf(time-(DURATION if opened else 0.))<.00001:
			time = DURATION if opened else 0.
			moving = false
		apply()
		# Updating the reflection while the tower moves would schedule
		# dozens of redundant captures. Refresh once from its final pose.
		if not moving and _room.get_parent():
			var lighting:=_lighting()
			if lighting and lighting.has_method("refresh_lighting"):
				lighting.call("refresh_lighting","room")
	if time>0. and powered:
		_art.advance_fans(dt)

func state() -> Dictionary:
	var data := _current.duplicate()
	data["opened"] = opened
	data["moving"] = moving
	data["time"] = time
	data["duration"] = DURATION
	return data

func apply() -> void:
	_current = sample(time)
	var body: Transform3D = _current.body_transform
	_tower.transform = body * Transform3D(Basis.IDENTITY,-START)
	_art.set_cover_pose(body,_current.cover_transform,time)
	_cords.pose(body,_current.cover_transform,_current.flat)
	var p: Vector3 = _current.center
	if _position.distance_squared_to(p)>1.e-12:
		_position = p
		var light := _lighting()
		if light and light.has_method("set_case_position"):
			light.call("set_case_position",p)

func sample(at: float) -> Dictionary:
	var t := clampf(at,0.,DURATION)
	var out := smoothstep(.16,.91,t)
	var lead := smoothstep(.83,1.32,t)
	var yaw := PI*.5*lead
	var drop := smoothstep(.835,1.30,t)
	var origin := Vector3(lerpf(START.x,FLOOR.x,out),START.y*(1.-drop),lerpf(START.z,FLOOR.z,lead))
	# The front-right corner sweeps clear of both the curtain and the rolling chair.
	origin.z += .035*sin(PI*lead)
	origin.y += .011*smoothstep(.12,.28,t)*(1.-drop)
	var turn := Basis(Vector3.UP,yaw)
	var chassis := Transform3D(turn,origin)
	var release := smoothstep(1.56,1.78,t)
	var free := smoothstep(1.704,1.866,t)
	var flat := smoothstep(1.756,2.34,t)
	# First slide the lip out of its locating grooves, then carry it down
	# around the lower rim so the finished outer face rests on the floor.
	var bottom := chassis*Vector3(0.,SIDE_Y,.093)
	bottom += Vector3(.036*free,-.014*flat,.023*release)
	var cover := Transform3D(Basis(Vector3.BACK,-PI*.5*flat)*turn,bottom)
	var left := chassis*Vector3(lerpf(.178,-.132,lead),.289,.096)
	var right := chassis*Vector3(.178,.289,-.096)
	# During the turn slide the trailing hand around the front fascia.
	if t>.66:
		var fold := smoothstep(.66,.917,t)
		var walk := smoothstep(.86,1.29,t)
		right = chassis*Vector3(.178+.023*fold,.289,lerpf(-.096,.059,walk))
	var grip := smoothstep(1.32,1.56,t)
	# Roll each fingertip onto the folded edge before the outside face meets the floor.
	var roll := smoothstep(.57,.98,flat)
	var lip := .376+.012*sin(PI*roll)
	var depth := .0016-.013*roll
	var left_edge := cover*Vector3(-.136,lip,depth)
	var right_edge := cover*Vector3(.136,lip,depth)
	left = left.lerp(left_edge,grip)+Vector3(.023,.016,.0)*sin(PI*grip)
	right = right.lerp(right_edge,grip)+Vector3(.043,.027,-.018)*sin(PI*grip)
	return {
		"left":_room.to_global(left), "right":_room.to_global(right),
		"center":_room.to_global(chassis*Vector3(0.,TOWER_CENTRE,0.)),
		"panel":_room.to_global(cover*Vector3(0.,.193,0.)),
		"yaw":yaw, "flat":flat, "body_transform":chassis, "cover_transform":cover
	}

func _lighting() -> Node:
	var node:Node=_room.get_parent()
	while node!=null:
		var light:=node.get_node_or_null("Lighting")
		if is_instance_valid(light):return light
		node=node.get_parent()
	return null
