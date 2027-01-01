extends Node3D
## Visual lane traffic driven by the existing StreetTraffic clock and visibility gate.
## The inner eastbound lane is reserved for the animated bus and lead supercar.
const MotorPool := preload("res://apartment_preview/streets/common/motor_pool.gd")
const CYCLE:=36.
const GREEN:=350./24.
const LANES:=[-53.04,-61.03,-65.02]
const MODELS := [&"wedge",&"sport_coupe",&"wedge",&"four_by_four",&"four_by_four",&"tourer"]
const PAINT := ["acea19","be2331","ff710d","f4f1e7","202632","547599"]
const COUNT:=5
var fleets:Array[MultiMesh]=[]

var pool := MotorPool.new()
var shadows := MultiMesh.new()
var lights := MultiMesh.new()
var light_batch: MultiMeshInstance3D

func _ready() -> void:
	var shadow := PlaneMesh.new()
	shadow.size = Vector2(5.62,2.95)
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://apartment_preview/streets/common/contact.gdshader")
	shadow.material = contact
	_batch(shadows,shadow,COUNT*PAINT.size())
	var optics := pool.light_mesh(2.22,.62,.68)
	optics.surface_get_material(0).set_shader_parameter("fleet",true)
	lights.use_custom_data = true
	light_batch = _batch(lights,optics,COUNT*PAINT.size())
	for i in PAINT.size():
		var fleet := MultiMesh.new()
		_batch(fleet,pool.build(MODELS[i],PAINT[i]),COUNT)
		var dim: Vector4 = MotorPool.Coachwork.DIM[MODELS[i]]
		var lens: Vector2 = MotorPool.Coachwork.LENSES[MODELS[i]]
		var rear: float = MotorPool.Coachwork.TAIL_HEIGHT[MODELS[i]]
		for j in COUNT:
			lights.set_instance_custom_data(j*MODELS.size()+i,Color(dim.x,lens.x,lens.y,rear))
		fleets.append(fleet)
	update_positions(0.)

func _batch(batch: MultiMesh, mesh: Mesh, count: int) -> MultiMeshInstance3D:
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = count
	# Cars beyond |X|=103 are deliberately sent to Y=-800, below every
	# supported camera/road. They must not expand the automatic AABB by
	# 800m (or force a GPU bounds readback on every pose). The authored
	# visible envelope includes all lane positions, slopes and full mesh.
	var local:=mesh.get_aabb()
	var pad_x:=maxf(absf(local.position.x),absf(local.end.x))+2.
	var pad_z:=maxf(absf(local.position.z),absf(local.end.z))+2.
	var bottom:=-47.825+local.position.y-2.
	var top:=-42.825+local.end.y+2.
	batch.custom_aabb=AABB(Vector3(-103.-pad_x,bottom,LANES[2]-pad_z),
		Vector3(206.+2.*pad_x,top-bottom,LANES[0]-LANES[2]+2.*pad_z))
	var renderer := MultiMeshInstance3D.new()
	renderer.multimesh = batch
	renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(renderer)
	return renderer

func set_evening(evening: bool) -> void:
	pool.set_evening(evening)
	light_batch.visible = evening

# Integral of linear acceleration up to cruising speed. Time reversal gives
# the approach to a stop, with zero speed at the same end of the curve.
func _distance(seconds:float,speed:float) -> float:
	var t:=maxf(0.,seconds)
	return speed*(t*t/7. if t<3.5 else t-1.75)

func lane_x(seconds: float, lane: int, i: int) -> float:
	var direction := 1. if lane==0 else -1.
	var speed := 11.8-lane*.92
	if i<COUNT:
		var stop := -21.45 if lane==0 else 3.8
		var arrival := 2.45+i*1.72+lane*.48
		var release := GREEN+.36+i*.86+lane*.27
		var t := fposmod(seconds-arrival+12.,CYCLE)-12.+arrival
		return stop+direction*(_distance(t-release,speed)-_distance(arrival-t,speed)-i*7.1)
	# The second wave reaches the zebra while vehicles have green.
	var crossing := 26.8+1.53*(i-COUNT)+lane*.31
	return -8.82+direction*speed*(fposmod(seconds-crossing+CYCLE*.5,CYCLE)-CYCLE*.5)

func update_positions(seconds:float) -> void:
	for lane in LANES.size():
		var yaw:=Basis(Vector3.UP,0. if lane==0 else PI)
		for i in COUNT*2:
			var index:=lane*COUNT*2+i
			var paint:=index%PAINT.size()
			var x := lane_x(seconds,lane,i)
			# The road descends under the decks before the local mesh ends.
			var drop:=smoothstep(94.,103.,absf(x))
			var at:=Vector3(x,-42.825-5.*drop,LANES[lane])
			if absf(x)>103.:at.y=-800.
			lights.set_instance_transform(index,Transform3D(yaw,at))
			shadows.set_instance_transform(index,Transform3D(yaw,at+Vector3.UP*.036))
			fleets[paint].set_instance_transform(index/PAINT.size(),Transform3D(yaw,at))
