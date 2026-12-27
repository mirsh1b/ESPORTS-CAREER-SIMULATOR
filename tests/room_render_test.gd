extends SceneTree

const Budget = preload("res://apartment_preview/art/render_budget.gd")
const Assembly = preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
const Host = preload("res://apartment_preview/career_room.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var budget := Budget.new()
	for i in 36: budget.sample(28.0)
	for i in 90: budget.sample(35.0 if i < 10 else 11.0)
	assert(budget.level == 0)
	for i in 90: budget.sample(18.5)
	assert(budget.level == 1)
	for i in 126: budget.sample(22.0)
	assert(budget.level == 2)
	for i in 126: budget.sample(12.0)
	assert(budget.level == 2)
	for i in 252: budget.sample(7.5)
	assert(budget.level == 0)
	print("Render budget OK")
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(1920,1080)
	root.add_child(view)
	for tier: StringName in [&"starter",&"middle",&"high"]:
		var flat := Assembly.create(tier)
		flat.get_node("Player").free()
		flat.get_node("Work").free()
		view.add_child(flat)
		var lights := flat.get_node("Lighting")
		var street := lights.get_node("Street")
		var sun := lights.get_node("LowSun" if tier==&"starter" else "DiffuseWinterSun")
		var window: OmniLight3D = lights.daylight.room.sky
		var occluders := flat.find_children("*","OccluderInstance3D",true,false)
		assert(occluders.size() > 5)
		assert(street.call("set_preview_phase",&"day"))
		var noon := window.light_energy
		assert(sun.visible and noon>0.0)
		var snapshot: Dictionary = lights.get_tier_snapshot()
		assert(street.call("set_preview_phase",&"evening"))
		assert(not sun.visible and window.light_energy < noon * 0.2)
		assert(not street.call("set_preview_phase",&"noon"))
		lights.call("set_curtain","room",1.0)
		assert(street.call("set_preview_phase",&"day"))
		assert(window.light_energy < noon * 0.01)
		lights.call("set_curtain","room",0.0)
		assert(is_equal_approx(noon,window.light_energy))
		assert(lights.get_tier_snapshot()==snapshot)
		if RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless":
			for level in [1,2,0]:
				budget.level=level
				budget.apply(view)
				assert(is_equal_approx(view.scaling_3d_scale,Budget.SCALES[level]))
				assert(view.find_world_3d().environment.ssil_enabled==(level!=2))
				assert(view.size==Vector2i(1920,1080))
		print("Lighting OK ",tier," occluders=",occluders.size())
		flat.free()
	view.free()
	await process_frame
	await process_frame
	quit()
