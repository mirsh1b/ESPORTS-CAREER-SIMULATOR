extends Button
## Replaces "Next morning" in situ. Escape is handled only after the focused
## control and modal dialogs have had a chance to consume the key.
const STOP := "Остановить перемотку"
const SETTLING := "Останавливаем…"
const SLOT_SIZE := Vector2(264,36)

func _init() -> void:
	name = "GlobalStopMorning"
	text = STOP
	tooltip_text = "Esc · Остановить после текущего действия. Пройденное время не вернётся."
	custom_minimum_size = SLOT_SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	add_theme_font_size_override("font_size", 17)
	for kind in ["normal", "hover", "pressed", "disabled"]:
		var panel := StyleBoxFlat.new()
		panel.set_corner_radius_all(7)
		panel.set_border_width_all(1)
		panel.content_margin_left = 32
		panel.content_margin_right = 10
		panel.bg_color = {"normal":Color("#632933"), "hover":Color("#903342"),
			"pressed":Color("#4a1f2c"), "disabled":Color("#30262e")}[kind]
		panel.border_color = Color("#693944") if kind == "disabled" else Color("#ff8389")
		add_theme_stylebox_override(kind, panel)
		add_theme_color_override("font_color" if kind == "normal" else "font_" + kind + "_color",
			Color("#ffd8ca") if kind == "disabled" else Color.WHITE)
	hide()
	set_process_unhandled_input(false)

func _draw() -> void:
	draw_rect(Rect2(14, floorf(size.y / 2.0) - 5, 10, 10), Color("#ffd8ca") if disabled else Color.WHITE)

func sync(active: bool, stopping: bool) -> void:
	if visible != active: visible = active
	if disabled != stopping: disabled = stopping
	var caption := SETTLING if stopping else STOP
	if text != caption: text = caption
	if is_processing_unhandled_input() != (active and not stopping):
		set_process_unhandled_input(active and not stopping)

func _unhandled_input(event: InputEvent) -> void:
	if disabled or not is_visible_in_tree() or not event is InputEventKey: return
	if not event.pressed or event.echo or event.keycode != KEY_ESCAPE: return
	if event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed: return
	var owner_control := get_viewport().gui_get_focus_owner()
	if owner_control is LineEdit or owner_control is TextEdit: return
	get_viewport().set_input_as_handled()
	pressed.emit()
