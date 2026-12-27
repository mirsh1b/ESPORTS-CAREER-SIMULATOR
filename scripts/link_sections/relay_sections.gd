extends RefCounted

# A single focusable control per destination. Responsive columns are based on
# the space inside LINK (not the monitor or a game's saved window size).
const Desk = preload("res://scripts/link_workspace_ui.gd")
const Layout = preload("res://scripts/interface_ui.gd")

static func deck(parent: Control, maximum: int, cell_width: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	parent.add_child(grid)
	var fit:=func():
		if not is_instance_valid(grid) or grid.is_queued_for_deletion(): return
		var columns:=clampi(floori((grid.size.x+10.0)/(cell_width+10.0)),1,maximum)
		if grid.columns!=columns: grid.columns=columns
	grid.resized.connect(fit)
	fit.call()
	return grid

static func destination(grid: Control, node_name: String, icon: String, title: String, detail: String, route: Callable, enabled: bool=true) -> Button:
	var pick:=Button.new()
	pick.name=node_name
	pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pick.custom_minimum_size.y=83
	pick.focus_mode=Control.FOCUS_ALL
	pick.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	pick.disabled=not enabled
	pick.tooltip_text=title+" · "+detail
	pick.accessibility_name=pick.tooltip_text
	for item in [["normal",Desk.SURFACE,Desk.LINE],["disabled",Desk.SURFACE,Desk.LINE],["hover",Desk.LIFT,Desk.ACCENT.darkened(0.35)],["pressed",Color("#2b2541"),Desk.ACCENT],["hover_pressed",Color("#312b47"),Desk.ACCENT]]:
		pick.add_theme_stylebox_override(item[0],Desk.box(item[1],item[2],0,0,10))
	var focus:=Desk.box(Color.TRANSPARENT,Desk.ACCENT,0,0,10)
	focus.draw_center=false
	focus.set_border_width_all(2)
	pick.add_theme_stylebox_override("focus",focus)
	grid.add_child(pick)
	var inset:=MarginContainer.new()
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pick.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right"]: inset.add_theme_constant_override("margin_"+side,14)
	for side in ["top","bottom"]: inset.add_theme_constant_override("margin_"+side,8)
	var line:=Desk.h(inset,11)
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	Desk.glyph(line,icon,24,Desk.ACCENT)
	var copy:=Desk.v(line,3)
	copy.alignment=BoxContainer.ALIGNMENT_CENTER
	copy.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for row in [[title,17,Desk.TEXT],[detail,13,Desk.DIM]]:
		var label:=Desk.line(copy,row[0],row[1],row[2])
		label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		if row[0]==title: label.add_theme_font_override("font",Layout.strong_font(label.get_theme_default_font()))
		else:
			label.clip_text=false
			label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			label.max_lines_visible=2
			label.custom_minimum_size.y=22
			label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	pick.pressed.connect(route)
	return pick
