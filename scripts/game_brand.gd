extends RefCounted
## The approved artwork is shared by every game-owned brand surface.
## Never use it for an NPC avatar, team logo, or FACEIT platform badge.
const TITLE := "ESPORTS CAREER SIMULATOR"
const FULL_PATH := "res://assets/brand/ftl-brand.webp"
const COMPACT_PATH := "res://assets/brand/ftl-brand-compact.webp"

static func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path,"Texture2D"):
		var texture := ResourceLoader.load(path,"Texture2D") as Texture2D
		if texture != null: return texture
	if FileAccess.file_exists(path):
		var decoded := Image.new()
		if decoded.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) == OK and not decoded.is_empty():
			return ImageTexture.create_from_image(decoded)
	return null

static func view(bounds: Vector2, full: bool = false, node_name: String = "GameBrand") -> TextureRect:
	var image := frame(bounds,node_name)
	apply_texture(image,full)
	return image

static func apply_texture(image: TextureRect, full: bool) -> void:
	image.texture = _texture(FULL_PATH if full else COMPACT_PATH)
	if image.texture == null:
		image.texture = _texture(COMPACT_PATH if full else FULL_PATH)
	if image.texture == null:
		var fallback := Label.new()
		fallback.text = TITLE if full else "ECS"
		fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.add_child(fallback)
		fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func frame(bounds: Vector2, node_name: String) -> TextureRect:
	var image := TextureRect.new()
	image.name = node_name
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = bounds
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.tooltip_text = TITLE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return image
