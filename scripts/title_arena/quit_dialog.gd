extends "res://scripts/career_modal.gd"

## The menu uses the same modal stack, keyboard trap and cancel-first focus
## as career dialogs. Only the short, two-action exit prompt has this layout.
func _build_panel() -> void:
	desired_size=Vector2(862,407)
	var shell:=surface(Color("#0e1929"),Color("#374e69"),16)
	shell.set_content_margin_all(49)
	shell.shadow_color=Color(0,0,0,0.52)
	shell.shadow_size=60
	shell.shadow_offset=Vector2(0,24)
	_panel.add_theme_stylebox_override("panel",shell)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",0)
	_panel.add_child(column)
	var brand:=HBoxContainer.new()
	brand.add_theme_constant_override("separation",17)
	column.add_child(brand)
	var mark:=Fonts.texture(brand,Fonts.crest())
	mark.custom_minimum_size=Vector2(56,56)
	_eyebrow=caption(eyebrow_text,18,GREEN,true)
	_eyebrow.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	brand.add_child(_eyebrow)
	_heading=caption(heading_text,51,INK,true)
	_heading.name="ModalHeading"
	_heading.add_theme_font_override("font",preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf"))
	_heading.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
	_heading.custom_minimum_size.y=95
	column.add_child(_heading)
	var description:=caption(message_text,26,MUTED)
	description.custom_minimum_size.y=70
	description.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	column.add_child(description)
	_actions=BoxContainer.new()
	_actions.add_theme_constant_override("separation",20)
	_actions.size_flags_vertical=Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	column.add_child(_actions)
	_safe_button=_choice("ModalCancel",cancel_text,_cancel,Color("#61f5c5"),Color("#61f5c5"),Color("#06151b"))
	_choice("ModalConfirm",accept_text,_confirm,Color("#35222d"),Color("#74404b"),Color("#ffb6bc"))

func _choice(id: String, title: String, callback: Callable, fill: Color, edge: Color, ink: Color) -> Button:
	var button:=action(title,"secondary",callback)
	button.name=id
	button.custom_minimum_size.y=62
	button.add_theme_stylebox_override("normal",surface(fill,edge,9))
	button.add_theme_stylebox_override("hover",surface(fill.lightened(0.13),edge.lightened(0.20),9))
	button.add_theme_stylebox_override("pressed",surface(fill.darkened(0.12),edge,9))
	var focus:=surface(Color.TRANSPARENT,ink.lightened(0.78),9)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus",focus)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,ink)
	_actions.add_child(button)
	return button
