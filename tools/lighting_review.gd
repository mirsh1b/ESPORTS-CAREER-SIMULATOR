extends SceneTree
## Capture the real 3D stages without a career or save. Run with --disable-vsync
## --audio-driver Dummy --script res://tools/lighting_review.gd -- <output-dir>
const Assembly = preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
const Aim = preload("res://scripts/aim_arena/stage.gd")
var folder: String
var failures := 0

func _initialize() -> void:
	call_deferred("_review")

func _review() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	folder = ProjectSettings.globalize_path(args[0])
	DirAccess.make_dir_recursive_absolute(folder)
	var view := SubViewport.new()
	view.size = Vector2i(1920,1080)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_2X
	view.use_occlusion_culling = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	for tier: StringName in [&"starter", &"middle", &"high"]:
		if args.size() > 1 and not args.has(tier): continue
		var flat := Assembly.create(tier)
		for branch in ["Player","Work"]:
			flat.get_node(branch).free()
		view.add_child(flat)
		var camera := Camera3D.new()
		camera.fov = 69.0
		camera.near = 0.021
		camera.far = 105.0
		flat.add_child(camera)
		camera.current = true
		var street := flat.get_node("Lighting/Street")
		var spec: Dictionary = flat.get_meta("tier_spec")
		var room: Rect2 = spec.room
		camera.position = Vector3(room.end.x - 0.50,1.52,room.end.y - 0.78)
		if tier == &"starter": camera.position = Vector3(2.68,1.55,3.98)
		camera.look_at(Vector3(room.size.x * 0.34,1.02,0.77))
		street.call("set_preview_phase",&"day")
		await _shot(view, tier + "-day")
		if tier == &"starter":
			camera.position = Vector3(4.66,1.53,2.38)
			camera.look_at(Vector3(5.65,1.06,0.65))
			await _shot(view, "kitchen")
			camera.position = Vector3(2.15,1.45,2.28)
			camera.look_at(Vector3(0.45,0.96,1.05))
			await _shot(view, "desk-day")
		street.call("set_preview_phase",&"evening")
		await _shot(view, tier + "-evening")
		flat.free()
	if args.size() == 1 or args.has("dm"):
		for map in ["dust2","inferno","mirage"]:
			var scene: Node = load("res://scenes/dm/de_" + map + ".tscn").instantiate()
			view.add_child(scene)
			await _shot(view,map)
			scene.free()
	view.free()
	if args.size() == 1 or args.has("aim"):
		var stage := Aim.new()
		root.add_child(stage)
		stage.fit(Vector2(1920,590),1.0)
		stage.backdrop.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await _shot(stage.backdrop, "aim")
		stage.free()
	quit(failures)

func _shot(view: SubViewport, label: String) -> void:
	var rid := view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	for i in 96: await RenderingServer.frame_post_draw
	var gpu := PackedFloat32Array()
	var start := Time.get_ticks_usec()
	for i in 90:
		await RenderingServer.frame_post_draw
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	var elapsed := Time.get_ticks_usec() - start
	gpu.sort()
	print("SHOT ", label, " GPU ms p50=%.3f p95=%.3f" % [gpu[45],gpu[85]], " ms/frame=%.2f" % (elapsed / 90000.0),
		" calls=", view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		" shadows=", view.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	RenderingServer.viewport_set_measure_render_time(rid,false)
	var frame := view.get_texture().get_image()
	if frame == null or frame.is_empty() or frame.save_png(folder.path_join(label + ".png")) != OK:
		failures += 1
	await process_frame
