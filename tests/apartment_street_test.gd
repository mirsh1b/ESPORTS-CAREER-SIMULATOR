extends SceneTree

const Assembly := preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
const Street := preload("res://apartment_preview/streets/common/street.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	root.add_child(view)
	for id: StringName in [&"starter",&"middle",&"high"]:
		var room := Assembly.create(id)
		var work := room.get_node("Work")
		work.hosted_mode = true
		view.add_child(room)
		var street := room.get_node("Lighting/Street") as Street
		var winter := street.get_node("Winter")
		var traffic := street.get_node("StreetTraffic")
		if id==&"middle":
			var figures := street.get_node("OutdoorArchitecture").find_children("M_pedestrian_*","MeshInstance3D",true,false)
			assert(not figures.is_empty())
			for figure in figures:
				assert(not figure.visible)
		var wet: Array = winter.get_node("Promenade")._puddles
		assert(wet.size() == (3 if id == &"high" else 1))
		var fall := winter.get_node("Light drifts 1")
		var glow := winter.get_node("Promenade/ReflectedLight") as Node3D
		assert(winter.has_node("Skyline/Housing"))
		for mesh: VisualInstance3D in winter.find_children("*","VisualInstance3D",true,false):
			assert(mesh.layers == Street.LAYER)
			assert(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var wheel := winter.get_node_or_null("Skyline/ObservationWheel") as Node3D
		assert(is_instance_valid(wheel) == (id == &"middle"))
		var skins: Array = winter.get_node("Skyline")._frontages
		assert(skins.size() == (1 if id == &"starter" else 2))
		for mat: ShaderMaterial in skins:
			assert(mat.get_shader_parameter("facade") is Texture2D)
		assert(winter._sky.get_shader_parameter("cirrus") is Texture2D)
		var daylight: Dictionary = room.get_node("Lighting").daylight
		var sky: Light3D = daylight.room.sky
		var noon := 0.
		var cycle := {720:&"day",1019:&"day",1020:&"sunset",1139:&"sunset",1140:&"evening",
			1319:&"evening",1320:&"night",1440:&"night",359:&"night",360:&"dawn",479:&"dawn",480:&"day"}
		for minute: int in cycle:
			var changed := street.set_clock_minute(minute)
			assert(changed and street.phase == cycle[minute])
			assert(glow.visible == (street.phase != &"day"))
			var night_lamps := street.phase != &"day"
			assert((traffic._running_lights.get_shader_parameter("brightness") > .0) == night_lamps)
			if id == &"high":
				var avenue := traffic.get_node("Avenue")
				assert(avenue.light_batch.visible == night_lamps)
				assert(avenue.lights.instance_count == avenue.shadows.instance_count)
			for layer: ShaderMaterial in wet:
				assert((layer.get_shader_parameter("dusk") > .0) == night_lamps)
			for mat: ShaderMaterial in skins:
				assert(mat.get_shader_parameter("dawn") == (street.phase == &"dawn"))
				assert(mat.get_shader_parameter("late") == (street.phase == &"night"))
			if wheel:
				assert(winter.get_node("Skyline")._roofs.materials.rose.emission_enabled == (street.phase != &"day"))
			if id == &"starter":
				assert(winter._pane.get_shader_parameter("late") == (street.phase == &"night"))
			if minute == 720: noon = sky.light_energy
			if street.phase == &"day":
				assert(is_equal_approx(noon,sky.light_energy))
			else:
				assert(sky.light_energy < noon and sky.light_energy > 0.)
		var lighting := room.get_node("Lighting")
		lighting.set_curtain("room",1.)
		street.set_clock_minute(1200)
		assert(sky.light_energy < .02*noon)
		lighting.set_curtain("room",0.)
		street.set_clock_minute(720)
		assert(is_equal_approx(noon,sky.light_energy))
		work.phase = "covering"
		work._suspend()
		var angle := wheel.rotation.z if wheel else 0.
		var frozen: float = fall.elapsed
		var steam: float = winter.get_node("Skyline")._elapsed
		await process_frame
		await process_frame
		assert(not street.can_process() and fall.elapsed == frozen)
		assert(winter.get_node("Skyline")._elapsed == steam)
		if wheel: assert(is_equal_approx(angle,wheel.rotation.z))
		assert(not street.set_preview_phase(&"evening"))
		work._resume()
		await process_frame
		await process_frame
		assert(street.can_process() and fall.elapsed > frozen)
		assert(winter.get_node("Skyline")._elapsed > steam)
		if wheel:
			assert(not is_equal_approx(angle,wheel.rotation.z))
			var cabins: MultiMesh = wheel.get_node("Cabins").multimesh
			assert(cabins.instance_count == 32)
			# The dummy renderer returns identity for every MultiMesh read.
			# Check the authored poses at a quarter turn on all backends,
			# plus the actual instance buffer when a renderer is available.
			var skyline := winter.get_node("Skyline")
			wheel.rotation.z = PI*.5
			skyline._level_cabins()
			for i in cabins.instance_count:
				var local: Transform3D = skyline.cabin_transform(i)
				assert(local.origin.length() > 25.)
				var cabin := wheel.global_transform * local
				assert(cabin.basis.y.is_equal_approx(Vector3.UP))
				if RenderingServer.get_rendering_device() != null:
					assert(cabins.get_instance_transform(i).is_equal_approx(local))
		print("Apartment street OK ",id)
		room.queue_free()
		await process_frame
	view.queue_free()
	await process_frame
	quit()
