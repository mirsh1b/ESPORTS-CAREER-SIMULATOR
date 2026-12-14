extends SubViewport

## Render the actual, empty 3D location once for a server without a bundled
## photograph. Don't keep an extra 3D world alive in the menu or during play.
static var _photos: Dictionary = {}

static func request(tile: TextureRect, slug: String, scene: PackedScene) -> void:
	if _photos.has(slug):
		tile.texture = _photos[slug]
		return
	if DisplayServer.get_name() == "headless" or not tile.is_inside_tree() or tile.get_viewport().disable_3d: return
	var still = new()
	tile.add_child(still)
	still.call_deferred("_capture", slug, scene)

func _init() -> void:
	world_3d = World3D.new()
	size = Vector2i(400, 232)
	gui_disable_input = true
	audio_listener_enable_3d = false
	render_target_update_mode = SubViewport.UPDATE_DISABLED

func _capture(slug: String, scene: PackedScene) -> void:
	var tile := get_parent() as TextureRect
	if not is_inside_tree() or not is_instance_valid(tile) or not tile.is_visible_in_tree():
		queue_free()
		return
	if not _photos.has(slug):
		add_child(scene.instantiate())
		render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_inside_tree(): return
		var frame := get_texture().get_image()
		if frame and not frame.is_empty():
			frame.generate_mipmaps()
			_photos[slug] = ImageTexture.create_from_image(frame)
	if is_instance_valid(tile) and _photos.has(slug):
		tile.texture = _photos[slug]
	queue_free()
