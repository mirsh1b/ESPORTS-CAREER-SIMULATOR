extends CanvasLayer
## Authored in Godot controls, not a menu overlay in the normal game.
signal selected(id:StringName)
signal backed_out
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
	sty.bg_color=Color("1b2935")
	sty.border_color=Color("516c7c")
	sty.set_border_width_all(1)
	sty.set_corner_radius_all(8)
	for s in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:sty.set_content_margin(s,28.)
	plate.add_theme_stylebox_override("panel",sty)
	center.add_child(plate)
	stack=VBoxContainer.new()
	stack.custom_minimum_size.x=452.
	stack.add_theme_constant_override("separation",10)
	plate.add_child(stack)
	title=Label.new()
	title.text="Мои квартиры"
	title.add_theme_font_size_override("font_size",29)
	stack.add_child(title)
	status=Label.new()
	status.add_theme_font_size_override("font_size",17)
	status.add_theme_color_override("font_color",Color("a7c3d1"))
	stack.add_child(status)
	for id:StringName in Spec.ORDER:
		var b:=Button.new()
		b.name="To"+String(id).capitalize()
		b.text=Spec.get_spec(id).label
		b.custom_minimum_size.y=52.
		b.add_theme_font_size_override("font_size",22)
		b.pressed.connect(_pick.bind(id))
		choices[id]=b
		stack.add_child(b)
	back=Button.new()
	back.name="StayHere"
	back.text="Остаться"
	back.custom_minimum_size.y=40.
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
