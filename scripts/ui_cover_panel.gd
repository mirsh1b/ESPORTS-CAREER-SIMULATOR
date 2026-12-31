extends RefCounted

# A clipped backdrop only. The content is a sibling, so controls retain
# native focus, input and text rendering, including on scaled canvases.
const HEADING = preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")

static func mount(parent: PanelContainer,art: Texture2D,tint: Color,x: int,y: int) -> MarginContainer:
	var mask:=Panel.new()
	mask.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shape:=StyleBoxFlat.new()
	shape.bg_color=Color.WHITE
	shape.set_corner_radius_all(16)
	mask.add_theme_stylebox_override("panel",shape)
	mask.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	parent.add_child(mask)
	var gradient:=Gradient.new()
	gradient.colors=PackedColorArray([tint,Color(tint,0.87),Color(tint,0.16)])
	gradient.offsets=PackedFloat32Array([0.01,0.33,1.0])
	var shade:=GradientTexture2D.new()
	shade.width=512
	shade.height=1
	shade.gradient=gradient
	for texture in [art,shade]:
		var image:=TextureRect.new()
		image.texture=texture
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if texture==art else TextureRect.STRETCH_SCALE
		mask.add_child(image)
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var padding:=MarginContainer.new()
	for side in ["left","right"]: padding.add_theme_constant_override("margin_"+side,x)
	for side in ["top","bottom"]: padding.add_theme_constant_override("margin_"+side,y)
	parent.add_child(padding)
	return padding
