extends SceneTree
## Two complete signal cycles, including each pedestrian's return journey.
const Traffic := preload("res://apartment_preview/streets/common/traffic.gd")
const Avenue := preload("res://apartment_preview/streets/high/avenue.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var traffic := Traffic.new()
	traffic.configure("high")
	root.add_child(traffic)
	traffic.set_process(false)
	await process_frame
	assert(traffic._walkers.size()==2)
	var smallest := INF
	var fleet := traffic._avenue
	for frame in range(int(120*Avenue.CYCLE)):
		traffic._process(1./60.)
		var t := fposmod(traffic._seconds,Avenue.CYCLE)
		var bus := traffic._high_root_nodes[0]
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
					if absf(Avenue.LANES[lane]-walker.position.z)<1.38:
						assert(absf(walker.position.x-x)>2.66)
			cars.sort()
			for j in range(1,cars.size()):
				smallest = minf(smallest,cars[j]-cars[j-1])
	assert(smallest>7.)
	print("Traffic OK 4320 frames, smallest centre spacing ",smallest)
	traffic.free()
	quit()
