extends HSlider
## The standard grabber width reserves the travel margin in the native slider.
func _init() -> void:
	min_value=0
	max_value=100
	step=1
	focus_mode=FOCUS_ALL
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	var placeholder:=ImageTexture.create_from_image(Image.create_empty(24,24,false,Image.FORMAT_RGBA8))
	for key in ["grabber","grabber_highlight","grabber_disabled"]:
		add_theme_icon_override(key,placeholder)
	for key in ["slider","grabber_area","grabber_area_highlight","focus"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	value_changed.connect(func(_v:float)->void:queue_redraw())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func _draw() -> void:
	var thumb:=Vector2(12+(size.x-24)*ratio,size.y*.5)
	var base:=StyleBoxFlat.new()
	base.bg_color=Color("#30425b")
	base.set_corner_radius_all(9)
	draw_style_box(base,Rect2(4,thumb.y-5,size.x-8,10))
	if value>0:
		base.bg_color=Color("#ff823d")
		draw_style_box(base,Rect2(4,thumb.y-5,thumb.x-4,10))
	if has_focus() or get_viewport().gui_get_hovered_control()==self: draw_circle(thumb,18,Color("#ffbb8a4c"),true,-1,true)
	draw_circle(thumb,12,Color("#ff8b45"),true,-1,true)
	draw_circle(thumb,8.5,Color("#fdfcf8"),true,-1,true)
	if has_focus(): draw_circle(thumb,18,Color("#ffe4bb"),false,1.8,true)
