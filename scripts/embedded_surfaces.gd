extends CanvasLayer
## Embedded windows are composited as textures after the root's stretch.
## Keep layout, hit testing and popup positioning in logical coordinates.
## Only increase the backing raster, including the glyph atlas used to draw it.
const MAX_PIXELS := 7200000.0
const STAMP := &"_ecs_raster_size"
var shade := ColorRect.new()

func _ready() -> void:
	layer = 115
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(0.012,0.023,0.046,0.58)
	shade.hide()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_pre_draw.connect(_prepare)

func _prepare() -> void:
	var dim := false
	for window in get_tree().root.get_embedded_subwindows():
		if not window.visible or window.is_queued_for_deletion(): continue
		if window.has_meta(&"decision_surface"): dim = true
		if window.get_meta(STAMP,Vector2i.ZERO) == window.size: continue
		_raster(window)
	if shade.visible != dim: shade.visible = dim

func _raster(window: Window) -> void:
	var size := window.size
	if size.x <= 0 or size.y <= 0: return
	if not window.has_meta(STAMP):
		# Godot restores the default render target when re-opening a popup.
		window.visibility_changed.connect(_invalidate.bind(window))
		window.size_changed.connect(_invalidate.bind(window))
	window.set_meta(STAMP,size)
	var factor := clampf(sqrt(MAX_PIXELS / (float(size.x)*size.y)),1.0,2.0)
	var pixels := Vector2i((Vector2(size)*factor).round())
	var target := window.get_viewport_rid()
	window.oversampling_override = factor
	RenderingServer.viewport_set_size(target,pixels.x,pixels.y)
	var transform := window.get_final_transform().scaled(Vector2(pixels)/Vector2(size))
	RenderingServer.viewport_set_global_canvas_transform(target,transform)

func _invalidate(window: Window) -> void:
	window.set_meta(STAMP,Vector2i.ZERO)
