extends Node3D
## Pull-cord socket under the original bedside lamp. All dimensions in metres.
## The shade belongs to Room. This module owns only the cord and local light.
const ANCHOR := Vector3(1.545,1.128,5.301)
const TARGET := Vector3(1.545,.916,5.301)
const DROP := .189
var lit := false
var room: Node
var string: Node3D
var pendant: Node3D
var return_light: OmniLight3D
var reading_pool: SpotLight3D
var catch_motion: Tween
var pull := .0

func _ready() -> void:
	room = get_node_or_null("../../Room")
	if not room or not room.has_method("set_sconce"):
		return
	_hardware()
	_milkglass()
	_set_power(false, false)
	add_to_group("apt_station")

func get_apt_station() -> Dictionary:
	return {"id":"light_bed","target":to_global(TARGET),"radius":1.49,
		"label":"Потянуть за шнурок • "+("выключить бра" if lit else "включить бра")}

func apt_interact(_player: Node) -> bool:
	if not is_instance_valid(room):
		return false
	if catch_motion and catch_motion.is_valid():
		catch_motion.kill()
	catch_motion = create_tween().set_parallel(true)
	_set_power(not lit, true)
	catch_motion.tween_method(_tug,pull,1.,.092).set_trans(Tween.TRANS_SINE)
	catch_motion.tween_method(_tug,1.,-.12,.136).set_delay(.092).set_trans(Tween.TRANS_QUAD)
	catch_motion.tween_method(_tug,-.12,.0,.122).set_delay(.228).set_trans(Tween.TRANS_SINE)
	var sounds := get_node_or_null("../RoomTone")
	if sounds and sounds.has_method("switch_click"):
		sounds.call("switch_click",to_global(TARGET),lit)
	get_parent().call("refresh_lighting","room")
	return true

func _tug(amount: float) -> void:
	pull = amount
	string.scale.y = 1.+.077*amount
	string.rotation.z = .028*amount
	pendant.position = string.position-string.basis.y*DROP
	pendant.rotation.z = string.rotation.z*.76

func _set_power(on: bool, ease_in: bool) -> void:
	lit = on
	room.call("set_sconce",lit)
	reading_pool.visible = lit
	return_light.visible = lit
	reading_pool.light_energy = .63 if lit and not ease_in else .0
	return_light.light_energy = .44 if lit and not ease_in else .0
	if lit and ease_in:
		catch_motion.tween_property(reading_pool,"light_energy",.63,.105)
		catch_motion.tween_property(return_light,"light_energy",.44,.119)

func _milkglass() -> void:
	# A spot below the lower shoulder gives the clock, book and quilt gentle
	# contact shadows. A separate local return lights the paper behind it.
	reading_pool = SpotLight3D.new()
	reading_pool.name = "ByThePillow"
	reading_pool.position = Vector3(1.542,1.214,5.207)
	reading_pool.basis = Basis.looking_at(Vector3(-.69,-.93,-.365).normalized(),Vector3.UP)
	reading_pool.light_color = Color.html("ffddb5")
	reading_pool.light_size = .056
	reading_pool.light_specular = .32
	reading_pool.spot_angle = 67.
	reading_pool.spot_range = 1.88
	reading_pool.spot_attenuation = 1.10
	reading_pool.spot_angle_attenuation = .87
	reading_pool.shadow_enabled = true
	reading_pool.shadow_normal_bias = .41
	reading_pool.shadow_bias = .014
	reading_pool.shadow_blur = 1.09
	add_child(reading_pool)
	return_light = OmniLight3D.new()
	return_light.name = "WarmPaper"
	return_light.position = Vector3(1.545,1.425,5.213)
	return_light.light_color = Color.html("ffe2c0")
	return_light.light_specular = .08
	return_light.omni_range = 1.62
	return_light.omni_attenuation = .97
	return_light.shadow_enabled = false
	add_child(return_light)

func _hardware() -> void:
	var brass := Color("bd9764")
	var wood := Color("733e26")
	var dark := Color("4c3827")
	var linen := Color("bca688")
	# Moulded eye, twisted lead, brass collar and turned wooden acorn.
	_profile(self,"Eye",ANCHOR,[Vector2(.009,-.007),Vector2(.008,.002),Vector2(.005,.007),
		Vector2(.003,.008),Vector2(.002,.008)],[brass,brass,dark,brass,dark])
	string = Node3D.new()
	string.position = ANCHOR
	string.name = "Cord"
	add_child(string)
	var profile: Array[Vector2] = []
	var hues: Array[Color] = []
	for i in 39:
		profile.append(Vector2(.0016 if i%2==0 else .00138,.005+(DROP-.005)*float(i)/38.))
		hues.append(linen if i%2==0 else Color("8c795b"))
	_profile(string,"BraidedCord",Vector3.ZERO,profile,hues,8)
	pendant = Node3D.new()
	pendant.name = "Pull"
	add_child(pendant)
	_profile(pendant,"Walnut",Vector3.ZERO,[Vector2(.0014,-.002),Vector2(.006,.0),Vector2(.006,.007),
		Vector2(.008,.008),Vector2(.008,.010),Vector2(.006,.012),Vector2(.011,.026),Vector2(.012,.034),
		Vector2(.009,.039),Vector2(.003,.041),Vector2(.0001,.041)],
		[dark,brass,brass,dark,brass,wood,Color("9b5931"),wood,dark,wood,wood])
	_tug(.0)

func _profile(base: Node3D, label: String, p: Vector3, profile: Array, hue: Array, sides := 16) -> void:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in profile.size():
		var a: Vector2 = profile[row]
		var slope: Vector2 = profile[mini(profile.size()-1,row+1)]-profile[maxi(0,row-1)]
		for j in sides:
			var u := TAU*float(j)/sides
			var x := Vector3(cos(u),0.,sin(u))
			builder.set_color(hue[row])
			builder.set_normal((x*slope.y+Vector3.UP*slope.x).normalized())
			builder.add_vertex(x*a.x+Vector3.DOWN*a.y)
			if row:
				var previous := (row-1)*sides+j
				var next := (row-1)*sides+(j+1)%sides
				for point: int in [previous,previous+sides,next,next,previous+sides,next+sides]:
					builder.add_index(point)
	var finish := StandardMaterial3D.new()
	finish.resource_name = "lamp/"+label
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = .58
	var item := MeshInstance3D.new()
	item.name = label
	item.position = p
	item.mesh = builder.commit()
	item.material_override = finish
	base.add_child(item)

func restore_stop(value:bool) -> void:
	if not is_instance_valid(room):return
	if is_instance_valid(catch_motion) and catch_motion.is_valid():catch_motion.kill()
	_tug(0.)
	_set_power(value,false)
