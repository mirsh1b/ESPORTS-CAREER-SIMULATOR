extends RefCounted
const SharedUI = preload("res://scripts/interface_ui.gd")

const C = preload("res://scripts/calendar_ui.gd")
const INK := C.INK
const MUTED := C.SUB
const CYAN := C.BLUE
const GREEN := C.TEAL
const GOLD := C.GOLD
const VIOLET := C.LILAC
const LINE := C.EDGE
const SELECT := C.ACCENT
static var _shared_skins: Dictionary[int, StyleBoxFlat] = {}
static var _shared_focus: StyleBoxFlat

# Date identity survives selection, pointer hover, focus and a busy calendar.
# Explicit content margins keep the hit area and anchored content unchanged.
static func skin(past: bool, weekend: bool, current: bool, selected: bool, hover: bool = false, disabled: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	var bg := Color("#0d1523") if past else (Color("#132535") if weekend else C.PAPER)
	if current: bg=Color("#123733")
	if selected and not past: bg=bg.lerp(SELECT,0.12)
	if hover and not disabled: bg=bg.lerp(SELECT,0.09)
	s.bg_color=bg
	s.border_color=LINE.darkened(0.25) if past else (SELECT.darkened(0.22) if current else (GREEN.darkened(0.62) if weekend else LINE))
	if selected and not past: s.border_color=SELECT
	elif hover and not disabled: s.border_color=s.border_color.lerp(SELECT,0.45)
	s.set_border_width_all(2 if selected and not past else 1)
	if current: s.border_width_top=3
	elif weekend and not past: s.border_width_left=2
	s.set_corner_radius_all(8)
	s.set_content_margin_all(0)
	return s

static func focus_skin() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=Color.TRANSPARENT
	s.border_color=SELECT.lightened(0.15)
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(0)
	s.draw_center=false
	return s

static func _tile_skin(past: bool, weekend: bool, current: bool, selected: bool, hover: bool = false, disabled: bool = false) -> StyleBoxFlat:
	# These resources are immutable after construction. Their colours and
	# dimensions depend only on the six flags, not any day, theme or player.
	var key := int(past) | (int(weekend)<<1) | (int(current)<<2) | (int(selected)<<3) | (int(hover)<<4) | (int(disabled)<<5)
	if not _shared_skins.has(key):
		_shared_skins[key]=skin(past,weekend,current,selected,hover,disabled)
	return _shared_skins[key]

static func timed(value: String) -> bool:
	return value.length()>=5 and value[2]==":" and value.left(2).is_valid_int() and value.substr(3,2).is_valid_int()

static func event_color(value: String) -> Color:
	if timed(value): return GOLD
	if value.begins_with("DM") or value.begins_with("AIM"): return VIOLET
	if value.contains("FACEIT"): return CYAN
	return INK

static func label(value: String, font_size: int, tint: Color) -> Label:
	var l := Label.new()
	l.text=value
	l.add_theme_font_override("font",C.FONT)
	l.add_theme_font_size_override("font_size",maxi(SharedUI.FONT_SECONDARY,font_size))
	l.add_theme_color_override("font_color",tint)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

static func build(grid: GridContainer, row: Dictionary, today: int, selected: int, ru: bool, busy: bool, compact: bool, callback: Callable, group: ButtonGroup) -> Button:
	var day := int(row["day"])
	var past := day<today
	var weekend := int(row["weekday"])>=5
	var current := day==today
	var chosen := day==selected and not past
	var button := Button.new()
	button.name="CalendarMonthDay%d"%day
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.custom_minimum_size=Vector2(0,99 if compact else 109)
	button.clip_contents=true
	button.toggle_mode=true
	button.button_group=group
	button.set_pressed_no_signal(chosen)
	button.disabled=busy or past
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if not button.disabled else Control.CURSOR_ARROW
	button.add_theme_stylebox_override("normal",_tile_skin(past,weekend,current,false))
	button.add_theme_stylebox_override("hover",_tile_skin(past,weekend,current,false,true))
	button.add_theme_stylebox_override("pressed",_tile_skin(past,weekend,current,true))
	button.add_theme_stylebox_override("hover_pressed",_tile_skin(past,weekend,current,true,true))
	button.add_theme_stylebox_override("disabled",_tile_skin(past,weekend,current,chosen,false,true))
	if _shared_focus==null: _shared_focus=focus_skin()
	button.add_theme_stylebox_override("focus",_shared_focus)
	button.pressed.connect(callback.bind(day))
	grid.add_child(button)
	var events: PackedStringArray=row["events"]
	var draft := bool(row.get("draft",false))
	var more := maxi(0,events.size()-2)
	var tooltip := str(row["date"])
	if draft: tooltip+="\n"+("Несохранённый план" if ru else "Unsaved draft")
	if not events.is_empty(): tooltip+="\n"+"\n".join(events)
	var reason := ("Сначала заверши текущую активность." if ru else "Finish the current activity first.") if busy else ("Прошедший день нельзя изменить." if ru else "Past days cannot be edited.")
	SharedUI.set_button_hint(button,reason,tooltip)
	var inset := MarginContainer.new()
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for edge in ["left","right","top","bottom"]: inset.add_theme_constant_override("margin_"+edge,7 if compact else 11)
	button.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := VBoxContainer.new()
	body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation",2)
	inset.add_child(body)
	var top := HBoxContainer.new()
	top.mouse_filter=Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation",4)
	body.add_child(top)
	var number := label(str(row["number"]),21 if compact else 27,MUTED.darkened(0.18) if past else (SELECT if current else (GREEN if weekend else INK)))
	number.add_theme_font_override("font",C.BOLD)
	number.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(number)
	var status_col := VBoxContainer.new()
	status_col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	status_col.add_theme_constant_override("separation",0)
	status_col.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	status_col.custom_minimum_size.x=43 if current and ru else (33 if compact else 45)
	top.add_child(status_col)
	var status := label(("Сегодня" if ru else "Today") if current else str(row["short"]),13 if compact else 14,SELECT if current else (MUTED if past else (GREEN if weekend else MUTED)))
	status.name="CalendarDayStatus%d"%day
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	status.clip_text=true
	status.tooltip_text=button.tooltip_text
	status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	# The full localized label must fit its measured font, including Cyrillic.
	status_col.add_child(status)
	var status_width := status.get_theme_font("font").get_string_size(status.text,HORIZONTAL_ALIGNMENT_LEFT,-1,status.get_theme_font_size("font_size")).x
	status_col.custom_minimum_size.x=maxf(status_col.custom_minimum_size.x,ceilf(status_width)+2.0)
	if draft or more>0:
		var marker := label(("* " if draft else "")+("+%d"%more if more>0 else ""),9 if compact else 10,GOLD if draft else MUTED)
		marker.name="CalendarDayOverflow%d"%day
		marker.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		status_col.add_child(marker)
	for i in range(mini(2,events.size())):
		var tint := MUTED if past or events[i] in ["Свободно","—"] else event_color(events[i])
		var event_row := HBoxContainer.new()
		event_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		event_row.add_theme_constant_override("separation",4)
		body.add_child(event_row)
		var dot := ColorRect.new()
		dot.color=Color.TRANSPARENT if events[i]=="—" else tint.darkened(0.10)
		dot.custom_minimum_size=Vector2(3,9)
		dot.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		dot.mouse_filter=Control.MOUSE_FILTER_IGNORE
		event_row.add_child(dot)
		var line := label(events[i],13 if compact else 14,tint)
		line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.clip_text=true
		line.tooltip_text=button.tooltip_text
		line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		event_row.add_child(line)
	if events.is_empty():
		var empty := label("—" if past else ("Нет событий" if ru else "No events"),10 if compact else 11,MUTED.darkened(0.08))
		empty.clip_text=true
		empty.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		body.add_child(empty)
	return button
