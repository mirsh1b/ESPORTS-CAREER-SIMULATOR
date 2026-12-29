extends SceneTree
## Two complete signal cycles, including each pedestrian's return journey.
const Traffic := preload("res://apartment_preview/streets/common/traffic.gd")
const Avenue := preload("res://apartment_preview/streets/high/avenue.gd")

func _initialize() -> void:
	_run.call_deferred()

func _local_route(tier: String) -> void:
	var traffic := Traffic.new()
	traffic.configure(tier)
	root.add_child(traffic)
	traffic.set_process(false)
	var second := traffic._local_car as MeshInstance3D
	if tier=="starter":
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
		assert(traffic._car.mesh.resource_name=="crossover")
		assert(second.mesh.resource_name=="fastback")
		assert(traffic._oncoming.mesh.resource_name=="fastback")
	var smallest := INF
	for frame in 2400:
		traffic._process(1./60.)
		smallest = minf(smallest,absf(second.position.x-traffic._car.position.x))
		if traffic._oncoming:
			assert(absf(traffic._oncoming.position.z-second.position.z)>2.6)
			assert(absf(traffic._oncoming.position.z-traffic._car.position.z)>2.6)
	assert(smallest>5.)
	traffic.set_traffic_active(false)
	traffic._process(.25)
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
	traffic.set_evening(false)
	assert(not fleet.light_batch.visible)
	for frame in range(int(120*Avenue.CYCLE)):
		traffic._process(1./60.)
		var t := fposmod(traffic._seconds,Avenue.CYCLE)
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
