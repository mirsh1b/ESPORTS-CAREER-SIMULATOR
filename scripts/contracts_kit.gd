extends RefCounted

const DecisionUI = preload("res://scripts/decision_ui.gd")

## Native HLTV controls. One page scroller owns scrolling; list rows have no
## nested scroll or minimum width inherited from a nickname or a club name.
const Portal = preload("res://scripts/hltv_design.gd")
const D = preload("res://scripts/cyber_design.gd")
const UI = preload("res://scripts/interface_ui.gd")
const INK := Portal.INK
const SKY := Portal.SKY
const DIM := Portal.MUTED
const EDGE := Portal.Kit.LINE
const PAPER := Portal.Kit.CARD
const DEEP := Portal.Kit.DARK
const TEAL := Portal.Kit.GREEN
const GOLD := Portal.Kit.GOLD
const ROSE := Portal.Kit.RED

static func clear(host: Control) -> void:
	for child in host.get_children():
		host.remove_child(child)
		child.queue_free()

static func flow(parent: Control,gap: int=5) -> HFlowContainer:
	var bar:=HFlowContainer.new()
	bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_theme_constant_override("h_separation",gap)
	bar.add_theme_constant_override("v_separation",4)
	parent.add_child(bar)
	return bar

static func block(parent: Control,accent: Color=EDGE,padding: int=8,fill: Color=PAPER) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin:=Portal.surface(fill,EDGE,padding+3)
	if accent!=EDGE:
		skin.border_color=EDGE.lerp(accent,0.45)
		skin.border_width_top=2
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var col:=D.column(panel)
	col.add_theme_constant_override("separation",7)
	return col

static func line(ui,parent: Control,title: String,tint: Color=INK,px: int=14,strong: bool=false,flex: bool=false) -> Label:
	var label: Label=ui._label("",px,tint,strong)
	label.text=title
	label.add_theme_font_override("font",Portal.Kit.BOLD if strong else Portal.Kit.REG)
	if flex or px>=16: label.add_theme_font_size_override("font_size",px+2)
	label.add_theme_color_override("font_color",tint)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if flex:
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

static func cell(ui,parent: Control,title: String,width: int,tint: Color=INK,strong: bool=false,align: HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT,px: int=14) -> Label:
	var label:=line(ui,parent,title,tint,px,strong)
	label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.horizontal_alignment=align
	label.tooltip_text=title
	label.mouse_filter=Control.MOUSE_FILTER_PASS
	if width<0: label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	else: label.custom_minimum_size.x=width
	return label

static func button(ui,parent: Control,title: String,cb: Callable,primary: bool=false) -> Button:
	var b: Button=ui._button("",cb,primary)
	b.text=title
	b.tooltip_text=title
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_font_override("font",Portal.Kit.BOLD)
	b.custom_minimum_size=Vector2(0,38)
	b.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var normal:=Portal.surface(Color("#72bcff") if primary else Color("#22384b"),SKY if primary else Color("#3d5870"),4)
	normal.content_margin_left=10
	normal.content_margin_right=10
	var hover: StyleBoxFlat=normal.duplicate()
	hover.bg_color=Color("#bce4ff") if primary else Color("#304c64")
	hover.border_color=SKY
	var down: StyleBoxFlat=normal.duplicate()
	down.bg_color=Color("#79bcec") if primary else Color("#284661")
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",hover)
	b.add_theme_stylebox_override("pressed",down)
	b.add_theme_stylebox_override("hover_pressed",hover)
	b.add_theme_stylebox_override("disabled",Portal.surface(DEEP,EDGE,4))
	b.add_theme_color_override("font_color",DEEP if primary else INK)
	b.add_theme_color_override("font_hover_color",DEEP if primary else Color.WHITE)
	b.add_theme_color_override("font_pressed_color",DEEP if primary else INK)
	b.add_theme_color_override("font_disabled_color",Color("#94a9bb"))
	parent.add_child(b)
	return b

static func tab(ui,parent: Control,title: String,cb: Callable,selected: bool) -> Button:
	var b:=button(ui,parent,title,cb)
	b.focus_mode=Control.FOCUS_ALL
	b.toggle_mode=true
	b.set_pressed_no_signal(selected)
	tab_color(b,selected)
	return b

static func tab_color(b: Button,selected: bool) -> void:
	# Active tabs can be clicked again without toggling off.
	b.set_pressed_no_signal(selected)
	Portal.tab(b,selected)
	for state in ["normal","pressed","hover","hover_pressed"]:
		var skin:=Portal.tab_skin(selected or state in ["pressed","hover_pressed"],state in ["hover","hover_pressed"])
		skin.content_margin_left=13
		skin.content_margin_right=13
		skin.content_margin_top=4
		skin.content_margin_bottom=4
		b.add_theme_stylebox_override(state,skin)
	b.add_theme_color_override("font_hover_pressed_color",INK)
	b.add_theme_color_override("font_pressed_color",INK)

static func glyph(b: Button,key: String) -> void:
	b.icon=Portal.Kit.symbol(key)
	b.expand_icon=true
	b.add_theme_constant_override("icon_max_width",18)
	b.add_theme_constant_override("h_separation",7)
	b.add_theme_color_override("icon_normal_color",DIM)
	b.add_theme_color_override("icon_hover_color",INK)
	b.add_theme_color_override("icon_pressed_color",SKY)

static func heading(ui,parent: Control,title: String,key: String,tint: Color=SKY) -> BoxContainer:
	var bar:=D.row(parent,true,9)
	var icon:=Portal.Kit.icon(bar,key,0,0,21,tint)
	icon.custom_minimum_size=Vector2(21,21)
	icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	line(ui,bar,title,INK,17,true,true)
	return bar

static func figure(ui,parent: Control,title: String,value: String,tint: Color=SKY) -> VBoxContainer:
	var box:=block(parent,EDGE,6,DEEP.lerp(tint,0.04))
	box.add_theme_constant_override("separation",2)
	line(ui,box,title,DIM,13,false,true)
	line(ui,box,value,tint,19,true,true)
	return box

static func cash(amount: int) -> String:
	return ("−" if amount<0 else "")+"$"+Portal.Kit.grouped(absi(amount))

static func style_popup(popup: PopupMenu) -> void:
	popup.add_theme_font_override("font",Portal.Kit.REG)
	popup.add_theme_font_size_override("font_size",21)
	popup.add_theme_constant_override("v_separation",16)
	popup.add_theme_stylebox_override("panel",Portal.surface(PAPER,EDGE,12))
	popup.add_theme_stylebox_override("hover",Portal.surface(Color("#284661"),SKY,6))

static func picker(parent: Control,titles: Array,selected: int,tip: String,cb: Callable) -> OptionButton:
	var field:=OptionButton.new()
	field.custom_minimum_size.y=46
	field.tooltip_text=tip
	field.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	field.add_theme_font_override("font",Portal.Kit.REG)
	field.add_theme_font_size_override("font_size",19)
	field.add_theme_stylebox_override("normal",Portal.surface(DEEP,EDGE,8))
	field.add_theme_stylebox_override("hover",Portal.surface(PAPER,SKY,8))
	field.add_theme_stylebox_override("pressed",Portal.surface(PAPER,SKY,8))
	style_popup(field.get_popup())
	for title in titles: field.add_item(str(title))
	field.select(clampi(selected,0,titles.size()-1))
	field.item_selected.connect(cb)
	parent.add_child(field)
	return field

static func pager(ui,parent: Control,page: int,pages: int,cb: Callable) -> void:
	var nav:=D.row(parent,true,4)
	nav.size_flags_horizontal=Control.SIZE_SHRINK_END
	var prev:=button(ui,nav,"‹",func(): cb.call(page-1))
	prev.custom_minimum_size.x=34
	prev.disabled=page<=0
	prev.tooltip_text="Предыдущая страница"
	line(ui,nav,"%d / %d"%[page+1,pages],INK,14,true)
	var next:=button(ui,nav,"›",func(): cb.call(page+1))
	next.custom_minimum_size.x=34
	next.disabled=page>=pages-1
	next.tooltip_text="Следующая страница"

static func page_size(ui,compact: bool=false) -> int:
	# Reserve the header, tabs, filter bar, page control and one status line.
	return clampi(floori((UI.workspace_size(ui).y-230.0)/(58.0 if compact else 39.0)),3,12)

static func busy(ui) -> bool:
	return ui.match_busy or ui.activity_busy or ui.room_open or ui.clock_running or ui.clock_step_active or ui.planner_running or ui.role_selecting or ui.dm_waiting

static func top(ui) -> void:
	if is_instance_valid(ui.page_scroll): ui.page_scroll.set_deferred("scroll_vertical",0)

static func confirm(ui,parent: Control,heading: String,body: String,accept: String,cb: Callable) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title=heading
	dialog.dialog_text=body
	dialog.ok_button_text=accept
	dialog.cancel_button_text="Отмена"
	dialog.exclusive=true
	parent.add_child(dialog)
	dialog.confirmed.connect(cb,CONNECT_ONE_SHOT)
	dialog.visibility_changed.connect(func():
		if not dialog.visible: dialog.queue_free())
	DecisionUI.ask(dialog,"HLTV   /   КАРЬЕРА",DecisionUI.BLUE if accept=="Подать заявку" else DecisionUI.ROSE,accept)
