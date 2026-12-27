extends RefCounted

const D = preload("res://scripts/stats_ui/history_b.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const WHITE := Color("f4f5f7")
const MUTED := Color("a6abb6")
const ORANGE := Color("ff6828")
const GREEN := Color("66dfae")
const AMBER := Color("ffc266")
const PANEL := Color("191b20")
const EDGE := Color("30333b")
const RAISED := Color("22252c")
const PATHS := {
	"shield":"M10 1L18 4V10Q18 15 10 19Q2 15 2 10V4ZM6 9L9 12L14 7",
	"send":"M2 9L18 2L12 18L9 11ZM9 11L17 3",
	"check":"M5 10L9 14L16 6",
	"file":"M4 2H12L16 6V18H4ZM12 2V7H16M7 10H13M7 14H12",
	"back":"M12 5L7 10L12 15",
	"next":"M8 5L13 10L8 15",
	"clock":"M10 5V10L13 12",
	"history":"M3 3V8H8M3 8A7.5 7.5 0 1 1 3 13M10 6V10L13 12",
	"minus":"M6 10H14",
	"ban":"M5 5L15 15",
	"info":"M10 9V14M10 6V6.5",
	"plus":"M3 10H17M10 3V17",
	"close":"M5 5L15 15M5 15L15 5"
}
static var _icons := {}

static func icon(key: String) -> Texture2D:
	if not _icons.has(key):
		var circle := '<circle cx="10" cy="10" r="8"/>' if key in ["clock","minus","ban","info","confirmed"] else ""
		_icons[key] = D.icon('<g fill="none" stroke="white" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">'+circle+'<path d="'+PATHS.get(key,PATHS.check)+'"/></g>')
	return _icons[key]

static func glyph(parent: Control, key: String, tint: Color, side: int = 20) -> TextureRect:
	var img := Art.view(icon(key),Vector2(side,side))
	img.modulate = tint
	img.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(img)
	return img

static func box(parent: Control, horizontal: bool, gap: int, height: int = 0) -> BoxContainer:
	var node: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
	node.add_theme_constant_override("separation",gap)
	node.custom_minimum_size.y = height
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

static func panel(parent: Node, fill: Color, radius: int = 0, x: int = 0, y: int = 0, border: Color = Color.TRANSPARENT) -> PanelContainer:
	var node := PanelContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := D.skin(fill,border,radius)
	style.content_margin_left = x
	style.content_margin_right = x
	style.content_margin_top = y
	style.content_margin_bottom = y
	node.add_theme_stylebox_override("panel",style)
	parent.add_child(node)
	return node

static func label(parent: Control, value: String, fs: int, color: Color = WHITE, bold: bool = false, wrap: bool = false) -> Label:
	var item := D.label(value,fs,color,bold)
	item.clip_text = false
	item.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if wrap: item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	return item

static func spacer(parent: Control, vertical: bool = false) -> void:
	var item := Control.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if vertical: item.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else: item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(item)

static func action(parent: Control, title: String, key: String, callback: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	D.field(button)
	button.text = title
	button.icon = icon(key)
	button.add_theme_constant_override("icon_max_width",22)
	button.add_theme_constant_override("h_separation",12 if primary else 0)
	button.add_theme_font_override("font",D.BOLD)
	button.add_theme_font_size_override("font_size",19)
	button.custom_minimum_size = Vector2(232,60) if primary else Vector2(39,39)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(callback)
	var ink := Color("170e09") if primary else MUTED
	for prefix in ["","hover_","focus_","pressed_","hover_pressed_"]:
		button.add_theme_color_override("icon_"+("normal_" if prefix.is_empty() else prefix)+"color",ink)
		button.add_theme_color_override("font_"+prefix+"color",ink)
	button.add_theme_color_override("icon_disabled_color",Color("555963"))
	for state in ["normal","hover","pressed","disabled"]:
		var fill := Color("ff611c") if primary else PANEL
		if state=="disabled": fill = RAISED
		elif state!="normal": fill = Color("ff894d") if primary else EDGE
		var style := D.skin(fill,Color.TRANSPARENT if primary else EDGE,10 if primary else 7)
		style.content_margin_left = 22 if primary else 8
		style.content_margin_right = style.content_margin_left
		button.add_theme_stylebox_override(state,style)
	button.add_theme_stylebox_override("focus",D.skin(Color.TRANSPARENT,WHITE,8))
	parent.add_child(button)
	return button

static func topbar(ui, top: HBoxContainer, busy: bool) -> void:
	var brand := box(top,true,10,56)
	var mark := D.picture(D.icon('<path fill="#ff611c" d="M0 8H13L20 2V18Z"/>'))
	mark.custom_minimum_size.x = 40
	brand.add_child(mark)
	label(brand,"FACEIT",26,WHITE,true)
	label(brand,"  │  CS2",18,MUTED,true)
	var search := LineEdit.new()
	search.name = "FaceitSearch"
	search.placeholder_text = "Поиск по нику или номеру заявки"
	search.tooltip_text = "Нажми / для поиска по заявкам"
	search.clear_button_enabled = true
	var field := D.search_box(top,search,44)
	field.custom_minimum_size.x = 464
	field.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	search.add_theme_font_size_override("font_size",17)
	search.text_changed.connect(func(value: String):
		var journal: Node = ui.page_container.get_node_or_null("AntiCheatJournal")
		if journal: journal.apply_search(value))
	spacer(top)
	var menu := MenuButton.new()
	menu.name = "FaceitTopAccount"
	menu.text = Accounts.nickname(ui.career)+"   ⌄"
	menu.clip_text = true
	menu.custom_minimum_size.x = clampf(D.BOLD.get_string_size(menu.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+88,160,320)
	menu.icon = Art.account_avatar(ui.career,"you")
	D.field(menu)
	menu.flat = true
	menu.disabled = busy or ui.room_open
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu.add_theme_font_override("font",D.BOLD)
	menu.add_theme_font_size_override("font_size",18)
	menu.add_theme_constant_override("icon_max_width",40)
	menu.add_theme_constant_override("h_separation",12)
	menu.tooltip_text = Accounts.nickname(ui.career)+" · EU CENTRAL"
	var popup := menu.get_popup()
	popup.add_item("Аккаунты",0)
	popup.add_item("Аватарка",1)
	popup.add_item("Вернуться в карьеру",2)
	popup.id_pressed.connect(func(id: int):
		if id == 2: ui._exit_faceit_workspace()
		else: ui._set_faceit_tab("ACCOUNTS" if id == 0 else "AVATARS"))
	top.add_child(menu)
	D.top_elo(top,int(ui.career["elo"]))
