extends RefCounted

# Public staff only. The caller handles local overrides and caches the result.
static func texture(id: String) -> Texture2D:
	var extension := ".jpg" if id == "npc_staff_25499" else ".png"
	var path := "res://assets/staff/" + id + extension
	var image: Image
	if ResourceLoader.exists(path, "Texture2D"):
		var imported := load(path) as Texture2D
		if imported != null:
			image = imported.get_image()
	elif FileAccess.file_exists(path):
		image = Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	# Frame the upper body in tall studio photos and centre the face in event shots.
	var side := mini(image.get_width(), image.get_height())
	if image.get_height() > image.get_width():
		side = roundi(side * 0.66)
	var frame := Rect2i((image.get_width() - side) >> 1, 0, side, side)
	match id:
		"npc_staff_25499": frame = Rect2i(460, 0, 608, 608) # mowzassa
		"npc_staff_24028": frame = Rect2i(68, 0, 115, 115) # GUM
		"npc_staff_628": frame = Rect2i(85, 0, 171, 171) # coachi
		"npc_900077": frame = Rect2i(14, 0, 168, 168) # B1ad3
	if frame != Rect2i(Vector2i.ZERO, image.get_size()):
		image = image.get_region(frame)
	if image.get_size() != Vector2i(256, 256):
		image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)
