extends CheckButton
## Native CheckButton, keyboard handling intact. Custom-colour focus and disabled states.
func _init() -> void:
	focus_mode=FOCUS_ALL
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for k in ["checked","unchecked","checked_disabled","unchecked_disabled"]:
		add_theme_icon_override(k,ImageTexture.create_from_image(Image.create_empty(1,1,false,Image.FORMAT_RGBA8)))
	for k in ["normal","pressed","hover","hover_pressed","focus","disabled"]:
		add_theme_stylebox_override(k,StyleBoxEmpty.new())
	toggled.connect(func(_value:bool) -> void: queue_redraw())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func _draw() -> void:
	var w:=64.
	var h:=34.
	var rect:=Rect2((size.x-w)*.5,(size.y-h)*.5,w,h)
	var track:=StyleBoxFlat.new()
	track.bg_color=Color("#ff823d") if button_pressed else Color("#405169")
	if is_hovered(): track.bg_color=track.bg_color.lightened(.14)
	if disabled: track.bg_color=Color("#2e3545")
	track.set_corner_radius_all(20)
	draw_style_box(track,rect)
	draw_circle(Vector2(rect.position.x+(w-17. if button_pressed else 17.),size.y*.5),12,Color("#101722") if button_pressed else Color("#d6dfec"),true,-1,true)
	if has_focus():
		track.bg_color=Color.TRANSPARENT
		track.set_border_width_all(2)
		track.border_color=Color("#ffd098")
		draw_style_box(track,rect.grow(5))
