extends CanvasLayer
## Scene-owned, viewport-relative modal. No embedded Window coordinates or
## OS popup size. Only presentation/input here; callbacks own game rules.
const Motion = preload("res://scripts/ui_motion.gd")
const BG := Color("#101a2a")
const EDGE := Color("#30435e")
const INK := Color("#eef4fa")
const MUTED := Color("#a8b8cb")
const BLUE := Color("#74a8ff")
const GREEN := Color("#56f5c5")
const AMBER := Color("#ffc18c")
const RED := Color("#ff9a9d")

signal confirmed
signal canceled

var heading_text := "Подтверждение"
var eyebrow_text := "КАРЬЕРА / ПОДТВЕРЖДЕНИЕ"
var message_text := ""
var accept_text := "Подтвердить"
var cancel_text := "Отмена"
var destructive := false
var notice_only := false
var desired_size := Vector2(840,380)
var close_allowed := true
var _screen: Control
var _panel: PanelContainer
var _body: VBoxContainer
var _footer: VBoxContainer
var _heading: Label
var _eyebrow: Label
var _actions: BoxContainer
var _safe_button: Button
var _focus_buttons: Array[Button]=[]
var _previous_focus: WeakRef
var _layout_pending := false

func _ready() -> void:
	layer=120
	process_mode=Node.PROCESS_MODE_ALWAYS
	hide()
	_screen=Control.new()
	_screen.name="ModalScreen"
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter=Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color=Color(0.018,0.027,0.045,0.70)
	_screen.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_panel=PanelContainer.new()
	_panel.name="ModalPanel"
	var shell := surface(BG,EDGE,16)
	shell.shadow_color=Color(0,0,0,0.55)
	shell.shadow_size=20
	shell.shadow_offset=Vector2(0,8)
	_panel.add_theme_stylebox_override("panel",shell)
	_screen.add_child(_panel)
	_panel.resized.connect(_center_panel)
	var margins := MarginContainer.new()
	for side in ["left","right"]: margins.add_theme_constant_override("margin_"+side,24)
	for side in ["top","bottom"]: margins.add_theme_constant_override("margin_"+side,18)
	_panel.add_child(margins)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	margins.add_child(column)
	var strip := ColorRect.new()
	strip.custom_minimum_size.y=3
	strip.color=RED if destructive else BLUE
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	column.add_child(strip)
	_eyebrow=caption(eyebrow_text,16,BLUE)
	column.add_child(_eyebrow)
	_heading=caption(heading_text,34,INK,true)
	_heading.name="ModalHeading"
	column.add_child(_heading)
	var scroll := ScrollContainer.new()
	scroll.name="ModalBodyScroll"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	column.add_child(scroll)
	_body=VBoxContainer.new()
	_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation",10)
	scroll.add_child(_body)
	var line := HSeparator.new()
	line.add_theme_stylebox_override("separator",surface(EDGE,EDGE,0))
	column.add_child(line)
	_footer=VBoxContainer.new()
	_footer.add_theme_constant_override("separation",8)
	column.add_child(_footer)
	_actions=BoxContainer.new()
	_actions.add_theme_constant_override("separation",8)
	_footer.add_child(_actions)
	_build_content()
	_screen.resized.connect(_schedule_layout)
	visibility_changed.connect(_on_visibility)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_on_visibility()
	_schedule_layout()

func _build_content() -> void:
	_body.add_child(caption(message_text,22,MUTED))
	if not notice_only:
		_safe_button=action(cancel_text,"secondary",_cancel)
		_safe_button.name="ModalCancel"
		_actions.add_child(_safe_button)
	var ok := action(accept_text,"danger" if destructive else "primary",_confirm)
	ok.name="ModalConfirm"
	_actions.add_child(ok)
	if notice_only: _safe_button=ok

func popup_centered(_legacy_size: Vector2i=Vector2i.ZERO) -> void:
	if not is_inside_tree() or not is_instance_valid(_screen): return
	if visible: return
	var old := get_viewport().gui_get_focus_owner()
	_previous_focus=weakref(old) if is_instance_valid(old) else null
	show()
	_layout()
	_focus_safe.call_deferred()
	if Motion.enabled_in_tree(get_parent()): Motion.reveal(_panel,0.12,0.86)

func _schedule_layout() -> void:
	if _layout_pending: return
	_layout_pending=true
	_layout.call_deferred()

func _layout() -> void:
	_layout_pending=false
	if not is_instance_valid(_screen) or not is_instance_valid(_panel): return
	var available := _screen.size
	if available.x<=0 or available.y<=0: available=get_viewport().get_visible_rect().size
	var target := Vector2(minf(desired_size.x,maxf(1,available.x-32)),minf(desired_size.y,maxf(1,available.y-32)))
	_actions.vertical=target.x<650
	_panel.size=target
	_center_panel()

func _center_panel() -> void:
	if not is_instance_valid(_screen) or not is_instance_valid(_panel): return
	_panel.position=Vector2(maxf(0,(_screen.size.x-_panel.size.x)*0.5),maxf(0,(_screen.size.y-_panel.size.y)*0.5))

func _on_visibility() -> void:
	if is_instance_valid(_screen): _screen.visible=visible
	set_process_input(visible)
	set_process_unhandled_input(visible)
	if not visible:
		if is_instance_valid(_panel): Motion.reset(_panel)
		if _previous_focus!=null:
			var old: Variant=_previous_focus.get_ref()
			_previous_focus=null
			if is_instance_valid(old) and old is Control: _restore_focus.call_deferred(weakref(old))

func _restore_focus(previous: WeakRef) -> void:
	var old := previous.get_ref() as Control
	if not is_instance_valid(old) or not old.is_visible_in_tree() or not is_inside_tree(): return
	var focused := get_viewport().gui_get_focus_owner()
	if focused==null or (_screen!=null and _screen.is_ancestor_of(focused)): old.grab_focus()

func _on_focus_changed(control: Control) -> void:
	if visible and is_instance_valid(control) and not _screen.is_ancestor_of(control):
		_focus_safe.call_deferred()

func _focus_safe() -> void:
	if not visible or not close_allowed: return
	if is_instance_valid(_safe_button) and _safe_button.is_visible_in_tree() and not _safe_button.disabled:
		_safe_button.grab_focus()

func _input(event: InputEvent) -> void:
	if not visible: return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if close_allowed: _cancel()
		return
	if event is InputEventKey and event.pressed and event.keycode==KEY_TAB:
		get_viewport().set_input_as_handled()
		var available: Array[Button]=[]
		for button in _focus_buttons:
			if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled: available.append(button)
		if available.is_empty(): return
		var focus := get_viewport().gui_get_focus_owner()
		var current := available.find(focus) if focus is Button else -1
		var step := -1 if event.shift_pressed else 1
		var next := (available.size()-1 if event.shift_pressed else 0) if current<0 else posmod(current+step,available.size())
		available[next].grab_focus()

func _unhandled_input(_event: InputEvent) -> void:
	if visible: get_viewport().set_input_as_handled()

func _confirm() -> void:
	if not visible or not close_allowed: return
	hide()
	confirmed.emit()

func _cancel() -> void:
	if not visible or not close_allowed: return
	hide()
	canceled.emit()

func caption(value: String,points: int,color: Color,strong: bool=false) -> Label:
	var label := Label.new()
	label.text=value
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",color)
	label.add_theme_constant_override("outline_size",0)
	if strong:
		var font := FontVariation.new()
		font.base_font=label.get_theme_font("font")
		font.variation_embolden=0.35
		label.add_theme_font_override("font",font)
	return label

func action(value: String,kind: String,callback: Callable) -> Button:
	var button := Button.new()
	button.text=value
	button.custom_minimum_size.y=54
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.clip_text=true
	button.tooltip_text=value
	button.add_theme_font_size_override("font_size",21)
	var fill := Color("#19273e")
	var edge := Color("#405773")
	var foreground := INK
	if kind=="primary":
		fill=Color("#13584f")
		edge=Color("#56f5c5")
	elif kind=="danger":
		fill=Color("#41252f")
		edge=Color("#98535e")
		foreground=Color("#ffd5d6")
	button.add_theme_color_override("font_color",foreground)
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_color_override("font_pressed_color",Color.WHITE)
	button.add_theme_color_override("font_disabled_color",Color("#7e91a4"))
	button.add_theme_stylebox_override("normal",surface(fill,edge,9))
	button.add_theme_stylebox_override("hover",surface(fill.lightened(0.12),edge.lightened(0.16),9))
	button.add_theme_stylebox_override("pressed",surface(fill.darkened(0.12),edge,9))
	button.add_theme_stylebox_override("disabled",surface(Color("#1a2532"),Color("#304052"),9))
	var focus := surface(Color.TRANSPARENT,BLUE,9)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus",focus)
	button.pressed.connect(callback)
	_focus_buttons.append(button)
	return button

static func surface(fill: Color,border: Color,radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(0)
	return style

static func notice(owner: Node,title: String,message: String,danger: bool=false) -> void:
	if is_instance_valid(owner.get_node_or_null("CareerNotice")): return
	var script := load("res://scripts/career_modal.gd") as Script
	var dialog: CanvasLayer=script.new()
	dialog.set("heading_text",title)
	dialog.set("message_text",message)
	dialog.set("notice_only",true)
	dialog.set("destructive",danger)
	dialog.set("accept_text","Понятно")
	dialog.connect("confirmed",dialog.queue_free)
	dialog.connect("canceled",dialog.queue_free)
	dialog.name="CareerNotice"
	owner.add_child(dialog)
	dialog.call("popup_centered")
