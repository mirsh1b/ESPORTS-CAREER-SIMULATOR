extends RefCounted
## Existing AcceptDialog handles focus, Escape, cancellation and button signals.
## Keep its native fields and buttons, replacing only the visual treatment.
const Fonts = preload("res://scripts/career_home_kit.gd")
const MINT := Color("#73e2c6")
const BLUE := Color("#87bbff")
const GOLD := Color("#ffc276")
const VIOLET := Color("#c4abff")
const LIME := Color("#c6ee80")
const ROSE := Color("#ff90a5")
const ORANGE := Color("#ff995e")
const TEXT := Color("#f0f5fc")
const SUB := Color("#b5c5d9")
const INSET := 26

static func _box(fill: Color,stroke: Color,radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color=fill
	box.border_color=stroke
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box

static func action(button: Button,tint: Color,primary: bool) -> void:
	var base := tint if primary else Color("#1c293c")
	button.custom_minimum_size=Vector2(maxf(144,button.custom_minimum_size.x),46)
	button.add_theme_font_override("font",Fonts.BOLD)
	button.add_theme_font_size_override("font_size",16)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var ink := Color("#0b1420") if primary else TEXT
		var fill := base
		var edge := base if primary else Color("#384a61")
		match state:
			"hover": fill=base.lightened(0.13);edge=tint
			"pressed": fill=base.darkened(0.12)
			"disabled": fill=Color("#213044");edge=fill;ink=Color("#91a1b5")
			"focus": fill=Color.TRANSPARENT;edge=tint.lightened(0.17)
		var style := _box(fill,edge,9)
		if state=="focus":
			style.set_expand_margin_all(3)
			style.set_border_width_all(2)
		style.set_content_margin_all(10)
		style.content_margin_left=18
		style.content_margin_right=18
		button.add_theme_stylebox_override(state,style)
		button.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",ink)

static func _line(value: String,px: int,ink: Color,bold: bool,width: int) -> Label:
	var label := Label.new()
	label.text=value
	label.add_theme_font_override("font",Fonts.BOLD if bold else Fonts.FONT)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)
	label.add_theme_constant_override("line_spacing",4)
	_wrap(label,width)
	return label

static func _wrap(label: Label,width: int) -> void:
	# A wrapped label measured at width zero reports a line per character.
	# Seed the real width before AcceptDialog computes its minimum height.
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size.x=width
	label.custom_minimum_size.x=width

static func _shell(dialog: AcceptDialog,tint: Color) -> void:
	dialog.set_meta(&"decision_surface",true)
	dialog.borderless=true
	dialog.transparent_bg=true
	dialog.unresizable=true
	dialog.exclusive=true
	var theme := Theme.new()
	var panel := _box(Color("#0f1929").lerp(tint,0.022),Color("#34455d").lerp(tint,0.16),16)
	panel.set_content_margin_all(INSET)
	panel.content_margin_bottom=22
	panel.border_width_top=3
	theme.set_stylebox("panel","AcceptDialog",panel)
	theme.set_constant("buttons_separation","AcceptDialog",22)
	theme.set_constant("buttons_min_width","AcceptDialog",204)
	theme.set_constant("buttons_min_height","AcceptDialog",46)
	dialog.theme=theme
	var ok := dialog.get_ok_button()
	action(ok,tint,true)
	if dialog is ConfirmationDialog:
		var cancel := (dialog as ConfirmationDialog).get_cancel_button()
		if cancel.text in ["","Cancel"]: cancel.text="Отмена"
		action(cancel,tint,false)
		ok.custom_minimum_size.x=202
	else:
		if ok.text=="OK": ok.text="Закрыть"
	var row := ok.get_parent() as HBoxContainer
	if row: row.add_theme_constant_override("separation",10)

static func _header(dialog: AcceptDialog,body: VBoxContainer,section: String,tint: Color,width: int) -> void:
	var header := VBoxContainer.new()
	header.name="DecisionHeader"
	header.add_theme_constant_override("separation",7)
	var tag := _line(section,13,tint,true,width)
	header.add_child(tag)
	header.add_child(_line(dialog.title,25,TEXT,true,width))
	var rule := ColorRect.new()
	rule.color=Color("#314056")
	rule.custom_minimum_size.y=1
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	header.add_child(rule)
	body.add_child(header)
	body.move_child(header,0)

static func _show(dialog: AcceptDialog,body: VBoxContainer,width: int) -> void:
	body.custom_minimum_size.x=width
	body.size.x=width
	# Reused dialogs may have had a much longer previous message.
	dialog.reset_size()
	dialog.popup_centered(Vector2i(width+INSET*2,1))

static func ask(dialog: AcceptDialog,section: String,tint: Color,verb: String,width: int=504) -> void:
	_shell(dialog,tint)
	dialog.get_ok_button().text=verb
	var previous := dialog.get_node_or_null("DecisionBody")
	if previous:
		dialog.remove_child(previous)
		previous.queue_free()
	var body := VBoxContainer.new()
	body.name="DecisionBody"
	body.add_theme_constant_override("separation",13)
	dialog.add_child(body)
	var text := dialog.dialog_text
	# The native label still stores dialog_text for callers, but must not force a one-line minimum.
	dialog.get_label().clip_text=true
	dialog.get_label().hide()
	_header(dialog,body,section,tint,width)
	var first := true
	for line in text.split("\n",false):
		var lead := first and line.length()<94
		var total := line.begins_with("К оплате") or line.begins_with("Ты доплачиваешь")
		body.add_child(_line(line,19 if lead or total else 17,tint if total else (TEXT if first else SUB),lead or total,width))
		first=false
	_show(dialog,body,width)

static func form(dialog: AcceptDialog,body: VBoxContainer,section: String,tint: Color,width: int=504) -> void:
	_shell(dialog,tint)
	body.add_theme_constant_override("separation",12)
	var previous := body.get_node_or_null("DecisionHeader")
	if previous:
		body.remove_child(previous)
		previous.queue_free()
	for child in body.get_children():
		if child is Label:
			_wrap(child,width)
			if child.get_theme_font_size("font_size")<16: child.add_theme_font_size_override("font_size",16)
		elif child is LineEdit or child is SpinBox or child is OptionButton:
			child.custom_minimum_size.y=44
			child.add_theme_font_size_override("font_size",17)
	_header(dialog,body,section,tint,width)
	_show(dialog,body,width)
