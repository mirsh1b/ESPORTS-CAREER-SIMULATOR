extends RefCounted
const NeutralPalette = preload("res://scripts/ui_neutral_palette.gd")

# Paint-only refinements: all existing content margins and semantic colors survive.
static func clone_flat(theme: Theme, kind: String, key: String) -> StyleBoxFlat:
	var source: StyleBox = theme.get_stylebox(key,kind) if theme.has_stylebox(key,kind) else ThemeDB.get_default_theme().get_stylebox(key,kind)
	if source is StyleBoxFlat:
		var copy := source.duplicate() as StyleBoxFlat
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
			copy.set_content_margin(side,source.get_margin(side))
		return copy
	var box := StyleBoxFlat.new()
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		box.set_content_margin(side,source.get_margin(side))
	return box

static func card(box: StyleBoxFlat, edge: Color, accent: Color, headed: bool) -> StyleBoxFlat:
	box.border_color = edge.lerp(accent,0.22) if headed else edge
	box.border_width_top = 2 if headed else 1
	box.shadow_color = Color(0,0,0,0.16)
	box.shadow_size = 2
	box.shadow_offset = Vector2(0,1)
	return box

static func progress_fill(box: StyleBoxFlat, ink: Color) -> StyleBoxFlat:
	box.bg_color = ink
	box.border_color = ink.lightened(0.18)
	box.set_border_width_all(0)
	box.border_width_top = 1
	return box

static func polish(theme: Theme, bg: Color, raised: Color, edge: Color, accent: Color, text: Color, muted: Color) -> void:
	for kind in ["VScrollBar","HScrollBar"]:
		for key in ["scroll","grabber","grabber_highlight","grabber_pressed"]:
			var box := clone_flat(theme,kind,key)
			var color := bg.lerp(raised,0.28) if key == "scroll" else (edge.lerp(muted,0.36) if key == "grabber" else (accent if key == "grabber_pressed" else accent.lerp(muted,0.32)))
			box.bg_color = color
			box.border_color = color.lightened(0.08)
			box.set_corner_radius_all(4)
			theme.set_stylebox(key,kind,box)
	for kind in ["HSeparator","VSeparator"]:
		var source: StyleBox = theme.get_stylebox("separator",kind) if theme.has_stylebox("separator",kind) else ThemeDB.get_default_theme().get_stylebox("separator",kind)
		var line := StyleBoxLine.new()
		line.color = edge.lerp(raised,0.22)
		line.vertical = kind == "VSeparator"
		line.thickness = 1
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
			line.set_content_margin(side,source.get_margin(side))
		theme.set_stylebox("separator",kind,line)
	for kind in ["Tree","ItemList"]:
		for key in ["selected","selected_focus"]:
			var selected := clone_flat(theme,kind,key)
			selected.bg_color = raised.lerp(accent,0.17)
			selected.border_color = accent if key == "selected_focus" else edge.lerp(accent,0.48)
			selected.set_corner_radius_all(4)
			selected.border_width_left = 3
			theme.set_stylebox(key,kind,selected)
	for kind in ["CheckBox","CheckButton"]:
		for key in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			theme.set_color(key,kind,text)
		theme.set_color("font_disabled_color",kind,muted.lerp(bg,0.18))
		var focus := clone_flat(theme,kind,"focus")
		focus.bg_color = Color.TRANSPARENT
		focus.border_color = accent.lightened(0.12)
		focus.set_corner_radius_all(5)
		focus.draw_center = false
		theme.set_stylebox("focus",kind,focus)
	theme.set_color("default_color","RichTextLabel",text)
	theme.set_color("font_selected_color","RichTextLabel",text)
	theme.set_color("selection_color","RichTextLabel",accent.darkened(0.52))
	theme.set_color("font_outline_color","RichTextLabel",Color.TRANSPARENT)
	# Native tables and lists use the workspace palette, including their empty
	# surface and header. Keep inherited geometry and semantic row colors.
	for kind in ["Tree","ItemList"]:
		var panel := clone_flat(theme,kind,"panel")
		panel.bg_color=bg.lerp(raised,0.12)
		panel.border_color=edge
		panel.set_corner_radius_all(7)
		theme.set_stylebox("panel",kind,panel)
		theme.set_color("font_color",kind,text)
		theme.set_color("font_selected_color",kind,text)
		theme.set_color("font_hovered_selected_color",kind,text)
	for key in ["title_button_normal","title_button_hover","title_button_pressed"]:
		var header := clone_flat(theme,"Tree",key)
		header.bg_color=raised.lerp(accent,0.05 if key=="title_button_normal" else 0.13)
		header.border_color=edge.lerp(accent,0.35 if key=="title_button_normal" else 0.75)
		header.border_width_bottom=2
		header.set_corner_radius_all(4)
		theme.set_stylebox(key,"Tree",header)
	# Visible keyboard focus must not obscure the input or its current text.
	for kind in ["LineEdit","TextEdit","Button","OptionButton","MenuButton","CheckBox","CheckButton"]:
		var outline := clone_flat(theme,kind,"focus")
		outline.draw_center=false
		outline.border_color=accent.lightened(0.18)
		outline.set_border_width_all(2)
		outline.set_corner_radius_all(6)
		theme.set_stylebox("focus",kind,outline)
	var fill := clone_flat(theme,"ProgressBar","fill")
	theme.set_stylebox("fill","ProgressBar",progress_fill(fill,accent))

static func _finish_state(button: Button, box: StyleBoxFlat) -> void:
	box.bg_color=NeutralPalette.surface(box.bg_color)
	box.border_color=NeutralPalette.surface(box.border_color)
	# Resolve implicit margins before changing any border width.
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		box.set_content_margin(side,box.get_margin(side))
	box.set_corner_radius_all(4)
	box.border_width_bottom = 1
	if not button.text.is_empty() and button.icon == null:
		box.content_margin_left=maxf(7.0,box.content_margin_left)
		box.content_margin_right=maxf(7.0,box.content_margin_right)

static func _focus(button: Button, normal: StyleBoxFlat, accent: Color) -> void:
	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = accent.lightened(0.16)
	focus.set_border_width_all(2)
	focus.draw_center = false
	focus.shadow_size = 0
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: focus.set_content_margin(side,normal.get_margin(side))
	button.add_theme_stylebox_override("focus",focus)

# Only the button factory owns these three fresh resources. Finish them before
# attaching them, so no intermediate overrides or theme notifications escape.
static func install_action(button: Button, accent: Color, normal: StyleBoxFlat, hover: StyleBoxFlat, pressed: StyleBoxFlat) -> void:
	_finish_state(button,normal)
	_finish_state(button,hover)
	_finish_state(button,pressed)
	var hover_pressed := pressed.duplicate() as StyleBoxFlat
	hover_pressed.border_color=pressed.border_color.lerp(accent,0.30)
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",hover_pressed)
	_focus(button,normal,accent)

# Existing controls may inherit shared styles or have distinct pressed states.
static func action(button: Button, accent: Color) -> void:
	for key in ["normal","hover","pressed","hover_pressed"]:
		var source: StyleBox = button.get_theme_stylebox("pressed" if key == "hover_pressed" and not button.has_theme_stylebox_override(key) else key)
		if not source is StyleBoxFlat: continue
		var box := source.duplicate() as StyleBoxFlat
		_finish_state(button,box)
		if key == "hover_pressed": box.border_color = box.border_color.lerp(accent,0.30)
		button.add_theme_stylebox_override(key,box)
	var normal := button.get_theme_stylebox("normal") as StyleBoxFlat
	if normal != null: _focus(button,normal,accent)
