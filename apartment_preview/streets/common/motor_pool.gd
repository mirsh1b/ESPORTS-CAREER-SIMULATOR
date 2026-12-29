extends RefCounted
## Vehicle axes in metres: nose +X, rear axle -X, tyre contact at y=0.
const Craft := preload("res://apartment_preview/kitchen/craft.gd")
const AXLE := Basis(Vector3.RIGHT,PI*.5)
var finishes: Array[ShaderMaterial] = []
var lamps: Array[StandardMaterial3D] = []
var _craft := Craft.new()
var optics: Array[ShaderMaterial] = []

# Shares one transparent surface between the lenses and wet-road light.
# Cars in a lane all instance the same mesh, including the two light cones.
func light_mesh(nose: float, span: float, height: float) -> ArrayMesh:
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
			var lamp := Vector3((nose+.045)*side,height,edge*span)
			builder.card(lamps_node,lamp,Vector2.ONE,"beam")
	builder.bake()
	var mesh: ArrayMesh = lamps_node.get_child(0).mesh
	lamps_node.free()
	return mesh

func fit_lights(parent: Node3D, nose: float, span: float, height: float) -> ShaderMaterial:
	var lights := MeshInstance3D.new()
	lights.mesh = light_mesh(nose,span,height)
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

func contact(parent: Node3D, size: Vector2, height: float) -> void:
	var shadow := ShaderMaterial.new()
	shadow.shader = preload("res://apartment_preview/streets/common/contact.gdshader")
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = size
	floor_mesh.material = shadow
	var node := MeshInstance3D.new()
	node.mesh = floor_mesh
	node.name = "Contact"
	node.position.y = height
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func build(paint: String, wagon: bool, taxi := false, parked := false) -> ArrayMesh:
	var c := _craft
	var car := Node3D.new()
	c.materials.body = finish(paint)
	c.materials.glass = finish("122536",true)
	c.swatch("trim","12171f",.59,.05,0.,true)
	c.swatch("alloy","a2adb8",.29,.62)
	c.swatch("plate","e1e4dc",.44)
	var light := c.swatch("light","e5f5ff",.17,.23,.42)
	if not parked: lamps.append(light)
	else: light.emission_enabled = false
	c.swatch("red","c71c17",.26,.15,0. if parked else 1.65)
	var roof := 1.55 if wagon else 1.39
	var rear := -1.72 if wagon else -1.08
	var front := .46 if wagon else .38
	# Transverse sections follow the wheel wells and taper at both bumpers.
	var last: Array[Vector3] = []
	for row: Vector4 in [
		Vector4(-2.24,.67,.78,.32),Vector4(-2.14,.86,.93,.22),
		Vector4(-1.85,.92,.97,.19),Vector4(-1.66,.934,.97,.6),
		Vector4(-1.4,.94,.96,.72),Vector4(-1.14,.92,.97,.6),
		Vector4(-.96,.91,.97,.19),Vector4(.96,.91,.91,.19),
		Vector4(1.14,.934,.9,.6),Vector4(1.4,.94,.88,.72),
		Vector4(1.66,.934,.85,.6),Vector4(1.85,.917,.82,.19),
		Vector4(2.13,.83,.76,.225),Vector4(2.23,.67,.67,.32)]:
		var x := row.x
		var w := row.y
		var h := row.z
		var low := row.w
		var ring: Array[Vector3] = [Vector3(x,low,-w+.036),Vector3(x,.72,-w),
			Vector3(x,h-.039,-w+.028),Vector3(x,h,-w+.127),Vector3(x,h+.025,0),
			Vector3(x,h,w-.127),Vector3(x,h-.039,w-.028),Vector3(x,.72,w),Vector3(x,low,w-.036)]
		if last:
			for j in ring.size()-1:
				c.quad(car,last[j],last[j+1],ring[j+1],ring[j],"body")
		last = ring
	c.box(car,Vector3(0,.419,0),Vector3(4.31,.44,1.43),"trim",.08)
	c.box(car,Vector3(-.005,.424,0),Vector3(1.99,.53,1.76),"body",.061)
	c.box(car,Vector3((rear+front)*.5,roof,0),Vector3(front-rear+.055,.087,1.43),"body",.043)
	for side: float in [-1.,1.]:
		var a := Vector3(-1.955,.957,.79*side)
		var b := Vector3(1.185,.918,.782*side)
		var d := Vector3(rear,roof,.697*side)
		var e := Vector3(front,roof,.697*side)
		c.quad(car,a,b,e,d,"glass")
		c.rod(car,a,d,.085,"body",7)
		c.rod(car,b,e,.049,"body",7)
		c.rod(car,a,b,.023,"alloy",6)
		c.rod(car,d,e,.043,"body",6)
		for post: float in [.19,.55,.958]:
			var foot := a.lerp(b,post)
			foot.z = side*.924
			var sill := foot-Vector3.UP*(.62 if post==.55 else .092)
			c.rod(car,foot,sill,.008,"trim",5)
		c.rod(car,a.lerp(b,.55),d.lerp(e,.59),.052,"trim",6)
		if wagon: c.rod(car,d+Vector3.UP*.075,e+Vector3.UP*.075,.024,"alloy",6)
		c.rod(car,Vector3(.84,.966,.77*side),Vector3(.81,1.,1.014*side),.042,"trim",6)
		c.egg(car,Vector3(.81,1.027,1.008*side),Vector3(.108,.068,.105),"body",9,5)
		for door: float in [-.874,.016]:
			c.box(car,Vector3(door,.793,.908*side),Vector3(.159,.033,.039),"alloy",.012)
		c.rod(car,Vector3(-.97,.23,.903*side),Vector3(.97,.23,.903*side),.034,"trim",6)
		c.box(car,Vector3(2.167,.622,.597*side),Vector3(.109,.112,.44),"light",.032,Basis(Vector3.UP,side*.37))
		c.box(car,Vector3(-2.185,.699,.563*side),Vector3(.116,.144,.534),"red",.036,Basis(Vector3.UP,-side*.31))
		for axle: float in [-1.4,1.4]:
			var hub := Vector3(axle,.342,side*.831)
			c.cyl(car,hub,.342,.214,"trim",22,AXLE)
			hub.z = side*.943
			c.cyl(car,hub,.236,.013,"alloy",18,AXLE)
			c.cyl(car,hub,.203,.018,"trim",18,AXLE)
			for i in 5:
				c.box(car,hub+Vector3.BACK*side*.013,Vector3(.427,.031,.023),"alloy",0.,Basis(Vector3.BACK,i*PI/5.))
			c.cyl(car,hub,.062,.047,"alloy",9,AXLE)
		c.box(car,Vector3(2.19*side,.472,0),Vector3(.12,.38,1.385),"body",.059)
		c.box(car,Vector3(2.267*side,.455,0),Vector3(.03,.113,.463),"plate")
	for edge in [Vector2(-1.955,rear),Vector2(1.185,front)]:
		var h := .957 if edge.x<0. else .918
		c.quad(car,Vector3(edge.x,h,-.79),Vector3(edge.x,h,.79),Vector3(edge.y,roof,.697),Vector3(edge.y,roof,-.697),"glass")
	c.box(car,Vector3(2.252,.531,0),Vector3(.025,.254,.92),"trim")
	for i in 3:
		c.box(car,Vector3(2.267,.554+i*.039,0),Vector3(.014,.008,.88),"alloy")
	if taxi: c.box(car,Vector3(-.26,roof+.119,0),Vector3(.213,.157,.61),"light",.044)
	c.bake()
	var mesh: ArrayMesh = car.get_child(0).mesh
	car.free()
	return mesh
