extends "res://scripts/career_modal.gd"
## Match dialogs draw on the career canvas. With an embedded Window the
## engine resamples the complete dialog texture at non-integer stretch.
const Desk=preload("res://scripts/link_workspace_ui.gd")
const MINT=Color("#68e5c4")
const GOLD=Color("#ffcb85")
const WELL=Color("#101b29")
const PALE=Color("#b9c9db")
signal close_requested
signal decided(join: bool)
var accent:=MINT
var broadcast_mode:=false
var scroll: ScrollContainer
var _finished:=false

func _build_panel() -> void:
	if broadcast_mode: return
	# Wrapped footer labels can report a tall minimum before their first layout.
	_panel.minimum_size_changed.connect(_schedule_layout)
	var skin:=Desk.box(WELL,Color("#34485e"),26,24,16)
	skin.shadow_color=Color("#00000085")
	skin.shadow_size=22
	skin.shadow_offset=Vector2(0,8)
	_panel.add_theme_stylebox_override("panel",skin)
	var layout:=Desk.v(_panel,20)
	scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	layout.add_child(scroll)
	_body=Desk.v(scroll,16)
	_actions=BoxContainer.new()
	_actions.add_theme_constant_override("separation",12)
	layout.add_child(_actions)

func _layout() -> void:
	_layout_pending=false
	if not is_instance_valid(_panel): return
	var available:=_screen.size
	if available.x<=0 or available.y<=0: available=get_viewport().get_visible_rect().size
	var target:=(available*0.94).floor() if broadcast_mode else desired_size.min((available-Vector2(48,48)).max(Vector2.ONE))
	if not broadcast_mode: _actions.vertical=target.x<560
	_panel.size=target
	_center_panel()

func _cancel() -> void:
	close_requested.emit()

func _finish(join: bool) -> void:
	if not visible or _finished: return
	_finished=true
	decided.emit(join)

func _text(parent: Control,value: String,px: int,tint: Color,strong:=false) -> Label:
	var item:=caption(value,px,tint,strong)
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	parent.add_child(item)
	return item

func _icon(parent: Control,key: String,extent: int,color: Color) -> TextureRect:
	var img:=Fonts.texture(parent,Fonts.icon(key,color))
	img.custom_minimum_size=Vector2(extent,extent)
	img.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return img

func _status(parent:Control,value:String,tint:Color)->void:
	var label:=_text(parent,value,18,tint,true)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal=Control.SIZE_SHRINK_END
	label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	label.add_theme_stylebox_override("normal",Desk.box(Color(tint,0.09),Color(tint,0.34),12,5,8))

func _mark_skip(button:Button)->void:
	button.add_theme_stylebox_override("normal",Desk.box(Color("#352b27"),GOLD,12,8,9))
	button.add_theme_stylebox_override("hover",Desk.box(Color("#49382c"),GOLD,12,8,9))
	button.add_theme_stylebox_override("pressed",Desk.box(Color("#2e251f"),GOLD,12,8,9))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,GOLD)

func _energy(available: int,cost: int,expense: String) -> void:
	var color:=MINT if available>=cost else GOLD
	var row:=Desk.h(_body,10)
	_icon(row,"energy",26,color)
	var info:=_text(row,"Энергия",22,PALE)
	info.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	info.autowrap_mode=TextServer.AUTOWRAP_OFF
	var amount:=_text(row,"%d / 100"%available,22,INK,true)
	amount.autowrap_mode=TextServer.AUTOWRAP_OFF
	amount.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var meter:=ProgressBar.new()
	meter.name="MatchEnergy"
	meter.show_percentage=false
	meter.value=available
	meter.custom_minimum_size.y=10
	meter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	meter.add_theme_stylebox_override("background",Fonts.skin(Color("#2a394b"),Color.TRANSPARENT,5))
	meter.add_theme_stylebox_override("fill",Fonts.skin(color,Color.TRANSPARENT,5))
	row.add_child(meter)
	var debit:=_text(row,"%s  −%d"%[expense,cost],22,GOLD,true)
	debit.size_flags_horizontal=Control.SIZE_SHRINK_END
	debit.autowrap_mode=TextServer.AUTOWRAP_OFF

func _button(parent: Control,value: String,primary: bool) -> Button:
	var b:=Button.new()
	b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	b.text=value
	b.custom_minimum_size.y=58
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio=1.6 if primary else 1.0
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",ModalText.overlay_font(true))
	b.add_theme_font_size_override("font_size",22)
	var fill:=accent if primary else Color("#1b2a3c")
	var edge:=accent if primary else Color("#40536b")
	var fg:=Color("#081822") if primary else INK
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,fg)
	b.add_theme_stylebox_override("normal",Desk.box(fill,edge,12,8,9))
	b.add_theme_stylebox_override("hover",Desk.box(fill.lightened(0.13),accent,12,8,9))
	b.add_theme_stylebox_override("pressed",Desk.box(fill.darkened(0.12),accent,12,8,9))
	b.add_theme_stylebox_override("focus",Fonts.skin(Color.TRANSPARENT,Color("#f0f7ff"),9,2))
	parent.add_child(b)
	_focus_buttons.append(b)
	if primary: _safe_button=b
	return b
