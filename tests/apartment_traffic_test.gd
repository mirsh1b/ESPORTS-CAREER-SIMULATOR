extends SceneTree
## Two complete signal cycles, including each pedestrian's return journey.
const Traffic := preload("res://apartment_preview/streets/common/traffic.gd")
const Walk := preload("res://apartment_preview/streets/common/walk_cycle.gd")
const Avenue := preload("res://apartment_preview/streets/high/avenue.gd")

func _initialize() -> void:
	_run.call_deferred()

func _stride(actor: Walk) -> void:
	var lift := 0.
	var stride: float = Walk.STRIDE*Walk.STEPS[actor.style]
	var mat := actor.head.material_override as ShaderMaterial
	for atlas in ["portraits","swatches"]:
		var tex := mat.get_shader_parameter(atlas) as Texture2D
		assert(tex and tex.get_width()>1000)
	assert(actor.head.mesh.surface_get_array_len(0)>1000)
	var planted := 0
	for frame in 120:
		var phase := frame/120.
		var distance := phase*stride
		actor.pose_on_route(distance*actor.scale.x,1.,phase)
		for i in 2:
			var foot := actor.shoe[i]
			var ankle := actor.shin[i].transform*(Vector3.DOWN*Walk.LIMB)
			assert(foot.position.distance_to(ankle)<.001)
			var heel := foot.transform*Vector3(-.071,-.085,0)
			var toe := foot.transform*Vector3(.177,-.085,0)
			var clearance := minf(heel.y,toe.y)
			assert(clearance>=-.0001)
			lift = maxf(lift,clearance)
			var t := fposmod(phase+.037*actor.style+i*.5,1.)
			if t<Walk.STANCE:
				assert(clearance<.0001)
			if t>.105 and t<.441:
				assert(absf(foot.position.x+t*stride-stride*Walk.STANCE*.5)<.0001)
				planted += 1
			var knee := actor.thigh[i].transform*(Vector3.DOWN*Walk.LIMB)
			assert(knee.distance_to(actor.shin[i].position)<.001)
	assert(planted>=78)
	assert(lift>.1)

func _local_route(tier: String) -> void:
	var traffic := Traffic.new()
	traffic.configure(tier)
	root.add_child(traffic)
	traffic.set_process(false)
	var second := traffic._local_car as MeshInstance3D
	var third := traffic._third_car
	assert(traffic._residents.size()==(4 if tier=="starter" else 6))
	for person in traffic._residents:
		_stride(person)
	if tier=="starter":
		assert(third.mesh.resource_name=="panel_van")
		assert(second.mesh.resource_name=="saloon")
		assert(traffic._body.has_node("ExteriorTrim"))
		var parked := 0
		for node in traffic.get_children():
			if str(node.name).begins_with("Parked_"):
				assert(absf(node.position.z-traffic._car.position.z)>2.35)
				assert(not node.has_node("RunningLights"))
				parked+=1
		assert(parked==3)
	else:
		assert(traffic._residents[1].pram)
		assert(third.mesh.resource_name=="ski_wagon")
		assert(traffic._car.mesh.resource_name=="crossover")
		assert(second.mesh.resource_name=="fastback")
		assert(traffic._oncoming.mesh.resource_name=="fastback")
	var smallest := INF
	for frame in 2400:
		traffic._process(1./60.)
		smallest = minf(smallest,absf(second.position.x-traffic._car.position.x))
		smallest = minf(smallest,absf(third.position.x-traffic._car.position.x))
		smallest = minf(smallest,absf(third.position.x-second.position.x))
		if traffic._oncoming:
			assert(absf(traffic._oncoming.position.z-second.position.z)>2.6)
			assert(absf(traffic._oncoming.position.z-traffic._car.position.z)>2.6)
	assert(smallest>5.)
	traffic.set_traffic_active(false)
	var actor := traffic._residents.back() as Walk
	var location := actor.transform
	var pose := actor.shoe[0].transform
	traffic._process(.25)
	assert(location==actor.transform and pose==actor.shoe[0].transform)
	assert(traffic.debug_tick_count()==2400)
	print("Traffic OK ",tier," 2400 frames, smallest centre spacing ",smallest)
	traffic.free()

func _run() -> void:
	_local_route("starter")
	_local_route("middle")
	var traffic := Traffic.new()
	traffic.configure("high")
	root.add_child(traffic)
	traffic.set_process(false)
	await process_frame
	assert(traffic._walkers.size()==2)
	assert(traffic._residents.size()==6)
	assert(Avenue.MODELS.has(&"sport_coupe"))
	var smallest := INF
	assert(traffic._high_root_nodes[0].has_node("ExteriorTrim"))
	var fleet := traffic._avenue
	assert(traffic._car.mesh.resource_name=="wedge")
	assert(Avenue.MODELS.has(&"four_by_four"))
	assert(fleet.fleets.size()==Avenue.MODELS.size())
	for i in fleet.fleets.size():
		var mesh := fleet.fleets[i].mesh
		assert(mesh.resource_name==Avenue.MODELS[i])
		assert(absf(mesh.get_aabb().position.y)<.01)
		assert(mesh.get_aabb().size.z<2.5)
		var paint_found := false
		for surface in mesh.get_surface_count():
			var material := mesh.surface_get_material(surface) as ShaderMaterial
			if material and material.shader.resource_path.ends_with("clearcoat.gdshader") and not material.get_shader_parameter("glass"):
				assert(material.get_shader_parameter("stripes")==(Avenue.MODELS[i]==&"wedge"))
				paint_found = true
		assert(paint_found)
	traffic.set_evening(true)
	assert(fleet.light_batch.visible)
	traffic.set_sun(Vector3(-.26,-.64,-1.),.75)
	for person in traffic._walkers+traffic._residents:
		assert(person.shadow.get_shader_parameter("daylight")==.75)
		assert(person.head.material_override.get_shader_parameter("dusk")==1.)
	traffic.set_evening(false)
	assert(not fleet.light_batch.visible)
	for frame in range(int(120*Avenue.CYCLE)):
		traffic._process(1./60.)
		var t := fposmod(traffic._seconds,Avenue.CYCLE)
		if frame==26*60:
			assert(traffic._walkers[0].basis.x.normalized().z>.999)
		var bus := traffic._high_root_nodes[0]
		if traffic._car.visible and bus.visible:
			assert(absf(bus.position.x-traffic._car.position.x)>8.5)
		for walker in traffic._walkers:
			assert(not walker.is_processing())
			assert(walker.position.z >= -69. and walker.position.z <= -50.)
			assert(walker.position.x >= -16. and walker.position.x <= -12.)
			assert(absf(bus.position.x-walker.position.x)>6.45 or absf(bus.position.z-walker.position.z)>1.65)
		for lane in Avenue.LANES.size():
			var cars := PackedFloat32Array()
			for i in Avenue.COUNT*2:
				var x := fleet.lane_x(t,lane,i)
				if absf(x)>103.: continue
				cars.append(x)
				for walker in traffic._walkers:
					if absf(Avenue.LANES[lane]-walker.position.z)<1.50:
						assert(absf(walker.position.x-x)>2.88)
			cars.sort()
			for j in range(1,cars.size()):
				smallest = minf(smallest,cars[j]-cars[j-1])
	assert(smallest>7.)
	print("Traffic OK 4320 frames, smallest centre spacing ",smallest)
	traffic.free()
	quit()
