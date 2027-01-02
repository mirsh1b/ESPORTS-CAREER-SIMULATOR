extends RefCounted

# Views in the LINK site only. FACEIT social and party search also use
# LinkSections, so the shared primitives there deliberately stay untouched.
const Icons = preload("res://scripts/link_visuals.gd")
const BG := Color("#0b111b")
const SURFACE := Color("#121a28")
const WELL := Color("#121a28")
const LIFT := Color("#182333")
const LINE := Color("#29374a")
const ACCENT := Color("#b4a1f2")
const MINT := Color("#58d4ae")
const TEXT := Color("#e7edf7")
const DIM := Color("#90a0b7")

const PICK := Color("#2b2541")
const BOLD := preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const REGULAR := preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const RelayColumns := preload("res://scripts/link_relay_columns.gd")

static func relay_columns(ui, parent: Control) -> Container:
	var desk:=RelayColumns.new()
	parent.add_child(desk)
	desk.configure(ui.page_scroll)
	return desk

static var _theme: Theme

static func relay_theme() -> Theme:
	if _theme!=null: return _theme
	_theme=preload("res://scripts/cyber_design.gd").page_theme("SOCIAL").duplicate() as Theme
	_theme.default_font=REGULAR
	_theme.default_font_size=17
	for kind in ["Button","OptionButton","LineEdit","TextEdit","Label","PopupMenu","ItemList"]:
		_theme.set_font("font",kind,REGULAR)
		_theme.set_color("font_color",kind,TEXT)
	for kind in ["Panel","PanelContainer"]: _theme.set_stylebox("panel",kind,box(SURFACE,LINE,14,14,13))
	for kind in ["Button","OptionButton","LineEdit","TextEdit"]:
		_theme.set_stylebox("normal",kind,box(BG if kind in ["LineEdit","TextEdit"] else SURFACE,LINE))
		_theme.set_stylebox("focus",kind,box(Color.TRANSPARENT,ACCENT))
		_theme.set_color("font_placeholder_color",kind,DIM)
	for kind in ["Button","OptionButton"]:
		_theme.set_stylebox("hover",kind,box(LIFT,ACCENT))
		_theme.set_stylebox("pressed",kind,box(PICK,ACCENT))
	return _theme

static func rail_text(button: Button, value: String) -> void:
	button.set_meta("relay_label",value)
	button.text="" if button.get_meta("relay_icons",false) else value
	button.tooltip_text=value
	button.accessibility_name=("Текущий раздел: " if button.get_meta("link_active",false) else "")+value

static func box(fill: Color, stroke: Color=LINE, x: int=12, y: int=8, radius: int=10) -> StyleBoxFlat:
	var skin:=Icons.flat(fill,stroke)
	skin.set_corner_radius_all(radius)
	skin.content_margin_left=x
	skin.content_margin_right=x
	skin.content_margin_top=y
	skin.content_margin_bottom=y
	return skin

static func h(parent: Control, gap: int=10) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	parent.add_child(row)
	return row

static func v(parent: Control, gap: int=6) -> VBoxContainer:
	var stack:=VBoxContainer.new()
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",gap)
	parent.add_child(stack)
	return stack

static func card(parent: Control, ratio: float=1.0, bg: Color=SURFACE, padding: int=16) -> VBoxContainer:
	var surface:=PanelContainer.new()
	surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	surface.size_flags_stretch_ratio=ratio
	surface.add_theme_stylebox_override("panel",box(bg,LINE,padding,padding,13))
	if parent is RelayColumns: parent.mount(surface)
	else: parent.add_child(surface)
	return v(surface,12)

static func line(parent: Control, value: String, px: int=15, color: Color=DIM, grow: bool=true) -> Label:
	var label:=Icons.contact_label(value,px,color)
	if grow:
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	else:
		label.clip_text=false
		label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	parent.add_child(label)
	return label

static func glyph(parent: Control, symbol: String, px: int=24, color: Color=ACCENT) -> TextureRect:
	var img:=TextureRect.new()
	img.texture=Icons.icon(symbol)
	img.modulate=color
	img.custom_minimum_size=Vector2(px,px)
	img.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(img)
	return img

static func search(parent: Control, key: String, hint: String) -> LineEdit:
	var field:=LineEdit.new()
	field.name=key
	field.placeholder_text=hint
	field.custom_minimum_size.y=42
	field.clear_button_enabled=true
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size",16)
	field.add_theme_stylebox_override("normal",box(BG,LINE))
	field.add_theme_stylebox_override("focus",box(BG,ACCENT))
	field.add_theme_color_override("font_placeholder_color",DIM)
	parent.add_child(field)
	return field

static func action(b: Button, primary: bool=false, icon_key: String="", width: int=0, flat: bool=false) -> Button:
	b.begin_bulk_theme_override()
	b.custom_minimum_size=Vector2(width,40)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_stylebox_override("normal",box(ACCENT,ACCENT) if primary else box(Color.TRANSPARENT,Color.TRANSPARENT) if flat else box(LIFT,LINE))
	b.add_theme_stylebox_override("hover",box(Color("#d1c1ff"),Color("#e2d7ff")) if primary else box(Color("#2b2541"),Color("#8577af")))
	b.add_theme_stylebox_override("pressed",box(Color("#ad90f5"),ACCENT) if primary else box(Color("#302845"),ACCENT))
	b.add_theme_stylebox_override("disabled",box(Color("#171e2b"),LINE))
	b.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,Color("#d4c2ff")))
	var tint:=Color("#211833") if primary else TEXT
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,tint)
	b.add_theme_color_override("font_disabled_color",Color("#92899f"))
	if not icon_key.is_empty():
		Icons.decorate(b,icon_key,tint if primary else ACCENT,19)
		if primary:
			b.add_theme_color_override("icon_hover_color",tint)
			b.add_theme_color_override("icon_pressed_color",tint)
	b.end_bulk_theme_override()
	return b

static func menu_style(popup: PopupMenu) -> void:
	popup.add_theme_font_override("font",REGULAR)
	popup.add_theme_font_size_override("font_size",21)
	popup.add_theme_constant_override("v_separation",16)
	popup.add_theme_constant_override("h_separation",10)
	popup.add_theme_color_override("font_color",TEXT)
	popup.add_theme_color_override("font_hover_color",Color.WHITE)
	popup.add_theme_stylebox_override("panel",box(LIFT,LINE,12,9,10))
	popup.add_theme_stylebox_override("hover",box(PICK,ACCENT,8,5,7))

static func message_action(button: Button) -> void:
	action(button)
	button.size_flags_horizontal=Control.SIZE_SHRINK_END
	button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	button.clip_text=false
	button.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	if button is MenuButton:
		button.text="Ещё  ▾"
		button.flat=false
		button.tooltip_text="Действия с сообщением"
		button.accessibility_name=button.tooltip_text
		menu_style(button.get_popup())
	else:
		button.add_theme_color_override("font_color",ACCENT)
		button.add_theme_stylebox_override("normal",box(Color.TRANSPARENT,Color.TRANSPARENT,12,8))

static func quote_style(bar: HBoxContainer, preview: Label, clear: Button) -> void:
	bar.add_theme_constant_override("separation",10)
	bar.move_child(glyph(bar,"MESSAGES",22,ACCENT),0)
	preview.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	preview.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	preview.clip_text=false
	preview.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	preview.max_lines_visible=2
	preview.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	preview.mouse_filter=Control.MOUSE_FILTER_PASS
	preview.add_theme_color_override("font_color",ACCENT)
	clear.text="Отменить"
	clear.tooltip_text="Отменить ответ"
	clear.size_flags_horizontal=Control.SIZE_SHRINK_END
	clear.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	action(clear)

# A filter only changes visible controls. No page rebuild or message-read
# watermark is triggered by checking another segment.
static func tabs(parent: Control, prefix: String, choices: Array, current: String, change: Callable, small: bool=false) -> HBoxContainer:
	var row:=h(parent,4)
	row.name=prefix+"Tabs"
	var group:=ButtonGroup.new()
	for choice in choices:
		var key:=str(choice[0])
		var b:=Button.new()
		b.name=prefix+key
		b.text=str(choice[1])
		b.button_group=group
		b.toggle_mode=true
		b.button_pressed=key==current
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.custom_minimum_size.y=34 if small else 43
		b.add_theme_font_size_override("font_size",14 if small else 17)
		b.add_theme_stylebox_override("normal",box(WELL,Color.TRANSPARENT,4,4,8))
		b.add_theme_stylebox_override("hover",box(LIFT,LINE,4,4,8))
		var active:=box(Color("#2b2541"),Color("#433652"),4,4,8)
		active.border_color=ACCENT
		active.border_width_bottom=3
		b.add_theme_stylebox_override("pressed",active)
		b.add_theme_stylebox_override("hover_pressed",active)
		b.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,ACCENT,4,4,8))
		b.add_theme_color_override("font_color",DIM)
		b.add_theme_color_override("font_pressed_color",TEXT)
		b.add_theme_color_override("font_focus_color",TEXT)
		b.pressed.connect(change.bind(key))
		row.add_child(b)
	return row

# Keep the original read observer and its jump actions. Filtering hides
# message controls, so only rows the player really saw can become read.
static func chat_tools(observer, search_field: LineEdit) -> void:
	var nav: HBoxContainer=observer.jump_button.get_parent()
	if search_field.get_parent()!=nav: search_field.reparent(nav)
	nav.move_child(search_field,0)
	action(observer.jump_button,false,"",225,true)
	observer.jump_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	action(observer.latest_button,false,"",144,true)
	search_field.text_changed.connect(func(_value: String): observer._update_navigation())

# LINK messages store absolute in-career minutes. A missing stamp in an older
# history is not proof of midnight on day one. Zero, however, is a valid stamp.
static func sent_at(absolute_minute: Variant) -> String:
	if not (absolute_minute is int or absolute_minute is float): return ""
	if not is_finite(float(absolute_minute)) or float(absolute_minute)<0 or float(absolute_minute)!=floorf(float(absolute_minute)): return ""
	var minute:=int(absolute_minute)
	return "День %d  ·  %02d:%02d"%[floori(float(minute)/1440.0)+1,floori(float(posmod(minute,1440))/60.0),posmod(minute,60)]

static func portrait(c: Dictionary, person: String, extent: int, circle: bool=false) -> Control:
	var art=preload("res://scripts/visual_assets.gd")
	if person!="you": return Icons.avatar(art.avatar(person),extent,Color.TRANSPARENT,circle)
	var style: Variant=c.get("link_channels",{}).get("profile_style",{})
	var index:=clampi(int(style.get("avatar",-1)),-1,29) if style is Dictionary else -1
	return Icons.avatar(art.avatar("link_player",index),extent,Color.TRANSPARENT,circle)
