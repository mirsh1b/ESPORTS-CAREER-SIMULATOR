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
		var fall := winter.get_node("Light drifts 1")
		var glow := winter.get_node("Promenade/ReflectedLight") as Node3D
		assert(winter.has_node("Skyline/Housing"))
		for mesh: VisualInstance3D in winter.find_children("*","VisualInstance3D",true,false):
			assert(mesh.layers == Street.LAYER)
			assert(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		for phase: StringName in [&"day",&"evening",&"day"]:
			var changed := street.set_preview_phase(phase)
			assert(changed and glow.visible == (phase == &"evening"))
		work.phase = "covering"
		work._suspend()
		var frozen: float = fall.elapsed
		await process_frame
		await process_frame
		assert(not street.can_process() and fall.elapsed == frozen)
		assert(not street.set_preview_phase(&"evening"))
		work._resume()
		await process_frame
		await process_frame
		assert(street.can_process() and fall.elapsed > frozen)
		print("Apartment street OK ",id)
		room.queue_free()
		await process_frame
	view.queue_free()
	await process_frame
	quit()
