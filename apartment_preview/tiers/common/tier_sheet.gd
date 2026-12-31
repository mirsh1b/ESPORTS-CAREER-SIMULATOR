extends CanvasLayer
## Authored in Godot controls, not a menu overlay in the normal game.
signal selected(id:StringName)
signal backed_out
const Typography:=preload("res://scripts/ui_text_readability.gd")
const Housing:=preload("res://scripts/housing.gd")
const Spec:=preload("res://apartment_preview/tiers/spec.gd")
var sheet:Control
var shade:ColorRect
var stack:VBoxContainer
var title:Label
var status:Label
var choices:Dictionary={}
var back:Button
var moving:=false

func _style_button(button:Button, destination:bool) -> void:
	button.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	button.add_theme_font_override("font",Typography.overlay_font(destination))
	button.add_theme_color_override("font_color",Color("eef4fa") if destination else Color("baccdf"))
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var skin:=StyleBoxFlat.new()
	skin.set_corner_radius_all(9)
	skin.set_border_width_all(1)
	skin.bg_color=Color("213348") if destination else Color("152237")
	skin.border_color=Color("405773") if destination else Color("2c435d")
	button.add_theme_stylebox_override("normal",skin)
	var hover:=skin.duplicate() as StyleBoxFlat
	hover.bg_color=Color("18534d") if destination else Color("253c54")
	hover.border_color=Color("56e6c1") if destination else Color("74a8ff")
	button.add_theme_stylebox_override("hover",hover)
	var pressed:=hover.duplicate() as StyleBoxFlat
	pressed.bg_color=hover.bg_color.darkened(0.18)
	button.add_theme_stylebox_override("pressed",pressed)
	var focus:=hover.duplicate() as StyleBoxFlat
	focus.bg_color=Color.TRANSPARENT
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus",focus)

func _ready() -> void:
	layer=145
	shade=ColorRect.new()
	shade.name="TierCurtain"
	shade.color=Color("0e1821")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	center.name="ApartmentChoice"
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet=center
	var plate:=PanelContainer.new()
	plate.name="TierChoices"
	var sty:=StyleBoxFlat.new()
	sty.bg_color=Color("101a2a")
	sty.border_color=Color("354f6b")
	sty.set_border_width_all(1)
	sty.set_corner_radius_all(16)
	sty.shadow_size=20
	sty.shadow_color=Color(0,0,0,0.42)
	for s in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:sty.set_content_margin(s,28.)
	plate.add_theme_stylebox_override("panel",sty)
	center.add_child(plate)
	stack=VBoxContainer.new()
	stack.custom_minimum_size.x=494.
	stack.add_theme_constant_override("separation",10)
	plate.add_child(stack)
	var strip:=ColorRect.new()
	strip.custom_minimum_size.y=3
	strip.color=Color("56e6c1")
	stack.add_child(strip)
	title=Label.new()
	title.add_theme_font_override("font",Typography.overlay_font(true))
	title.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	title.text="Мои квартиры"
	title.add_theme_font_size_override("font_size",29)
	stack.add_child(title)
	status=Label.new()
	status.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	status.add_theme_font_override("font",Typography.overlay_font())
	status.add_theme_font_size_override("font_size",17)
	status.add_theme_color_override("font_color",Color("a7c3d1"))
	stack.add_child(status)
	for id:StringName in Spec.ORDER:
		var b:=Button.new()
		b.name="To"+String(id).capitalize()
		b.text=Spec.get_spec(id).label
		_style_button(b,true)
		b.custom_minimum_size.y=58.
		b.add_theme_font_size_override("font_size",22)
		b.pressed.connect(_pick.bind(id))
		choices[id]=b
		stack.add_child(b)
	back=Button.new()
	back.name="StayHere"
	back.text="Остаться"
	_style_button(back,false)
	back.custom_minimum_size.y=48.
	back.add_theme_font_size_override("font_size",17)
	back.pressed.connect(_back)
	stack.add_child(back)
	hide()
	set_process_unhandled_input(false)

func open_here(id:StringName,career:Dictionary) -> void:
	moving=false
	shade.color.a=.83
	title.text="Мои квартиры"
	status.text="Снять или купить жильё можно в браузере ПК."
	if not Housing.owns(career,id):
		status.text+="\nПри переезде аренда закончится без возврата оплаты."
	back.show()
	sheet.show()
	var first:Button
	for key:StringName in Spec.ORDER:
		var b:Button=choices[key]
		b.visible=key!=id and Housing.owns(career,key)
		b.disabled=false
		if b.visible and first==null:first=b
	show()
	set_process_unhandled_input(true)
	if first:first.grab_focus.call_deferred()
	else:back.grab_focus.call_deferred()

func cover(id:StringName) -> void:
	moving=true
	sheet.show()
	shade.color.a=1.
	title.text="Готовим квартиру"
	status.text=Spec.get_spec(id).label
	for b:Button in choices.values():b.hide()
	back.hide()
	if not visible:show()

func update_cover_alpha(weight:float) -> void:
	shade.color.a=clampf(weight,0.,1.)
	if weight<.97:sheet.hide()

func close() -> void:
	moving=false
	hide()
	set_process_unhandled_input(false)

func _pick(id:StringName) -> void:
	if visible and not moving:selected.emit(id)

func _back() -> void:
	if visible and not moving:backed_out.emit()

func _unhandled_input(event:InputEvent) -> void:
	if visible and not moving and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
