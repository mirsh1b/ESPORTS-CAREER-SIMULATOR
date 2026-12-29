extends RefCounted
## Vehicle axes in metres: nose +X, rear axle -X, tyre contact at y=0.
const Craft := preload("res://apartment_preview/kitchen/craft.gd")
const Coachwork := preload("res://apartment_preview/streets/common/coachwork.gd")
var finishes: Array[ShaderMaterial] = []
var lamps: Array[StandardMaterial3D] = []
var _craft := Craft.new()
var optics: Array[ShaderMaterial] = []

# Shares one transparent surface between the lenses and wet-road light.
# Cars in a lane all instance the same mesh, including the two light cones.
func light_mesh(nose: float, span: float, height: float, tail_height := .68) -> ArrayMesh:
	var light := ShaderMaterial.new()
	light.shader = preload("res://apartment_preview/streets/common/vehicle_lights.gdshader")
	light.set_shader_parameter("nose",nose)
	light.set_shader_parameter("span",span)
	optics.append(light)
	var lamps_node := Node3D.new()
	var builder := Craft.new()
	builder.materials.beam = light
	var flat := Basis(Vector3.RIGHT,-PI*.5)
	for side: int in [-1,1]:
		var reach := 6.1 if side>0 else 2.36
		var midpoint := Vector3((nose+reach*.5-.1)*side,.056,0.)
		builder.card(lamps_node,midpoint,Vector2(reach+.2,4.92),"beam",flat)
		for edge: int in [-1,1]:
			var lamp := Vector3((nose+.082)*side,height if side>0 else tail_height,edge*span)
			builder.card(lamps_node,lamp,Vector2.ONE,"beam")
	builder.bake()
	var mesh: ArrayMesh = lamps_node.get_child(0).mesh
	lamps_node.free()
	return mesh

func fit_lights(parent: Node3D, nose: float, span: float, height: float, tail_height: float) -> ShaderMaterial:
	var lights := MeshInstance3D.new()
	lights.mesh = light_mesh(nose,span,height,tail_height)
	lights.name = "RunningLights"
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(lights)
	return optics.back()


func finish(paint: String, glass := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://apartment_preview/streets/common/clearcoat.gdshader")
	mat.set_shader_parameter("city",preload("res://apartment_preview/streets/textures/brick.png"))
	mat.set_shader_parameter("pigment",Color(paint))
	mat.set_shader_parameter("glass",glass)
	finishes.append(mat)
	return mat

func set_evening(evening: bool) -> void:
	for light in optics:
		light.set_shader_parameter("brightness",.86 if evening else .0)
	for mat in finishes:
		mat.set_shader_parameter("dusk",float(evening))
	for lamp in lamps:
		lamp.emission_energy_multiplier = 3.2 if evening else .42

func contact(parent: Node3D, size: Vector2, height: float, pedestrian := false) -> void:
	var shadow := ShaderMaterial.new()
	shadow.shader = preload("res://apartment_preview/streets/common/contact.gdshader")
	shadow.set_shader_parameter("pedestrian",pedestrian)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = size
	floor_mesh.material = shadow
	var node := MeshInstance3D.new()
	node.mesh = floor_mesh
	node.name = "Contact"
	node.position.y = height
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func build(model: StringName, paint: String, parked := false) -> ArrayMesh:
	var head := _craft.swatch("light","e5f5ff",.17,.23,.42)
	var rear := _craft.swatch("red","c71c17",.26,.15,0. if parked else 1.65)
	if parked: head.emission_enabled = false
	else: lamps.append(head)
	return Coachwork.new().make(model,finish(paint),finish("122536",true),head,rear)

func vehicle(model: StringName, paint: String, parked := false) -> MeshInstance3D:
	var car := MeshInstance3D.new()
	car.mesh = build(model,paint,parked)
	car.name = model
	car.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dim: Vector4 = Coachwork.DIM[model]
	var lens: Vector2 = Coachwork.LENSES[model]
	contact(car,Vector2(dim.x*2.+1.16,dim.y*2.+1.06),.042)
	if not parked: fit_lights(car,dim.x,lens.x,lens.y,Coachwork.TAIL_HEIGHT[model])
	return car
