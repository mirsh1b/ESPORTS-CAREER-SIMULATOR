extends Node3D
## Six full-width hinged strips in the tiny bathroom threshold. A single
## narrow body prevents entering the gaps between pleats. The free edge
## and the prompt move to the same end after each operation.
const PANEL_COUNT := 6
const PANEL_WIDTH := .1268
const HEIGHT := 1.947
const X := 5.203
const Z := 3.519
const PARKED := .014
const SHUT := .122
const TIME := .81
const Y := 1.004
const U := Vector3.UP
const R := Vector3.RIGHT
const D := Vector3.BACK

var finishes: Dictionary
var closed := false
var moving := false
var _leaves: Array[Node3D] = []
var _pull: Node3D
var _solid: CollisionShape3D
var _clock := 0.

func _ready() -> void:
	name = "BathFold"
	add_to_group("apt_station")
	var hinge := CylinderMesh.new()
	hinge.top_radius = .0054
	hinge.bottom_radius = .0054
	hinge.height = HEIGHT
	hinge.radial_segments = 8
	hinge.rings = 0
	hinge.material = finishes["ivory"]
	var panel := BoxMesh.new()
	panel.size = Vector3(PANEL_WIDTH,HEIGHT,.008)
	panel.material = finishes["paint"]
	var inset := BoxMesh.new()
	inset.size = Vector3(PANEL_WIDTH-.013,HEIGHT-.04,.009)
	inset.material = finishes["door_paint"]
	for i in PANEL_COUNT:
		var frame := Node3D.new()
		frame.name = "Leaf_%d" % (i+1)
		add_child(frame)
		_leaves.append(frame)
		_mount(frame,panel,Vector3.ZERO)
		_mount(frame,inset,Vector3.ZERO)
		_mount(frame,hinge,Vector3.LEFT*PANEL_WIDTH*.5)
	_pull = Node3D.new()
	_pull.name = "Pull"
	add_child(_pull)
	var trim := BoxMesh.new()
	trim.size = Vector3(.048,HEIGHT,.013)
	trim.material = finishes["jamb_dark"]
	_mount(_pull,trim,Vector3.ZERO)
	for side: float in [-1.,1.]:
		var grip := BoxMesh.new()
		grip.size = Vector3(.012,.137,.025)
		grip.material = finishes["ivory"]
		_mount(_pull,grip,R*side*.051+U*.053-D*.013)
		for y: float in [-.008,.114]:
			var post := BoxMesh.new()
			post.size = Vector3(.024,.014,.016)
			post.material = finishes["steel_old"]
			_mount(_pull,post,R*side*.035+U*y-D*.004)
	var body := StaticBody3D.new()
	body.name = "Blocker"
	_solid = CollisionShape3D.new()
	_solid.shape = BoxShape3D.new()
	body.add_child(_solid)
	add_child(body)
	_place(0.)
	_reserve(0.)
	set_physics_process(false)

func _mount(parent: Node3D, mesh: Mesh, p: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = p
	parent.add_child(instance)

func _travel(weight: float) -> float:
	return lerpf(PARKED,SHUT,weight)

func _place(weight: float) -> void:
	var travel := _travel(weight)
	var depth := sqrt(maxf(0.,PANEL_WIDTH*PANEL_WIDTH-travel*travel))
	for i in PANEL_COUNT:
		var dx := depth if i%2 == 0 else -depth
		var point := Vector3(X+depth*.5,Y,Z+travel*(.5+i))
		_leaves[i].transform = Transform3D(Basis(U,-atan2(travel,dx)),point)
	_pull.position = Vector3(X+.006,Y,Z+PANEL_COUNT*travel+.006)

func _reserve(weight: float) -> void:
	var length := PANEL_COUNT*_travel(weight) + .022
	var shape := _solid.shape as BoxShape3D
	shape.size = Vector3(.190,1.97,length)
	_solid.position = Vector3(5.244,Y,Z-.004+length*.5)

func get_apt_station() -> Dictionary:
	var edge := Z+PANEL_COUNT*(SHUT if closed else PARKED)
	return {"id":"bath_fold", "target":to_global(Vector3(X,1.13,edge)), "radius":1.42,
		"label":"Открыть дверь ванной" if closed else "Закрыть дверь ванной"}

func apt_interact(player: Node3D) -> void:
	if moving:
		return
	if not closed:
		# Do not create a collision inside the player on either side of
		# the opening, including when reversing or mashing the use key.
		var p := to_local(player.global_position)
		var x := clampf(p.x,5.149,5.339)
		var z := clampf(p.z,3.515,4.269)
		if Vector2(p.x-x,p.z-z).length_squared() < .245*.245:
			player.notice("Сделай шаг от проёма")
			return
		_reserve(1.)
	closed = not closed
	moving = true
	_clock = 0.
	player.sound_effect("bath_fold",_pull.global_position,0.,1.03 if closed else .987)
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	_clock = minf(_clock+delta,TIME)
	var t := smoothstep(0.,.96,_clock/TIME)
	var weight := t if closed else 1.-t
	_place(weight)
	if not closed:
		_reserve(weight)
	if _clock >= TIME:
		moving = false
		set_physics_process(false)


func restore_stop(value:bool) -> void:
	closed=value
	moving=false
	_clock=0.
	_place(1. if value else 0.)
	_reserve(1. if value else 0.)
	set_physics_process(false)
