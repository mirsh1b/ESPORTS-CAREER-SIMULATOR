extends RefCounted
## A non-interactive illustration behind real controls. Only load art when needed.
const Fonts = preload("res://scripts/title_arena/surface.gd")

static func show_in(parent:Control, art:String, tint:Color, heading:String, detail:String, height:int=360) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.y=height
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	parent.add_child(panel)
	var veil:=GradientTexture2D.new()
	veil.gradient=Gradient.new()
	veil.gradient.offsets=PackedFloat32Array([0.0,0.48,1.0])
	veil.gradient.colors=PackedColorArray([Color("#0b111d"),Color("#0b111ddd"),Color("#0b111d47")])
	for tex in [load("res://assets/"+art),veil]:
		var image:=TextureRect.new()
		image.texture=tex
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_SCALE if tex==veil else TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if tex!=veil and art=="cases/case_art.webp":
			image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT
			image.size_flags_horizontal=Control.SIZE_SHRINK_END
			image.custom_minimum_size.x=360
			panel.resized.connect(func(): image.custom_minimum_size.x=minf(panel.size.x*0.54,900))
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		panel.add_child(image)
	var margin:=MarginContainer.new()
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,32)
	panel.add_child(margin)
	var column:=VBoxContainer.new()
	column.alignment=BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation",16)
	margin.add_child(column)
	var rule:=ColorRect.new()
	rule.color=tint
	rule.custom_minimum_size=Vector2(62,5)
	rule.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	column.add_child(rule)
	for big in [true,false]:
		var label:=Label.new()
		label.text=heading if big else detail
		label.add_theme_font_override("font",Fonts.BOLD if big else Fonts.REG)
		label.add_theme_font_size_override("font_size",32 if big else 19)
		label.add_theme_color_override("font_color",Color.WHITE if big else Color("#d6dfec"))
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		column.add_child(label)
	return column

static func action(parent:Control,caption:String,tint:Color,callback:Callable) -> Button:
	var b:=Button.new()
	b.text=caption
	b.custom_minimum_size=Vector2(215,52)
	b.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",Fonts.BOLD)
	b.add_theme_font_size_override("font_size",17)
	for state in ["normal","hover","pressed","focus"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=tint if state=="normal" else tint.lightened(0.25)
		style.set_corner_radius_all(6)
		style.content_margin_left=20
		style.content_margin_right=20
		if state=="focus":
			style.draw_center=false
			style.set_border_width_all(3)
			style.border_color=Color.WHITE
		b.add_theme_stylebox_override(state,style)
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("#08121c"))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b
