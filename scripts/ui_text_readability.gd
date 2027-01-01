extends Node
const Motion = preload("res://scripts/ui_motion.gd")
## Native UI typography only. No time, saves, gameplay or input handling.
## Apply once to new text controls after construction, including controls
## created by a local tab, dialog, paginated list or live widget.

# Logical sizes at the native 2133 x 1200 canvas. Keep digits and short
# captions distinct from prose, navigation and display headings.
const REGULAR = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const CAPTION := 15
const BODY := 17
const CONTROL_TEXT := 16
const HEADING := 22
const TOOLTIP := 18
# Painted axes cannot inherit font sizes from the native theme.
const CHART_TEXT := 16
# Object IDs keep the deferred queue non-owning without a WeakRef per label.
var _pending := PackedInt64Array()
var _scheduled := false
var _hover_button: Button
var _hover_down := false

# Small floating panels share a denser glyph atlas at fractional canvas scales.
# Keep the original font resources untouched for the rest of the interface.
static var _overlay_fonts:Dictionary={}

static func overlay_font(bold:bool=false) -> FontFile:
	if not _overlay_fonts.has(bold):
		var face:FontFile=(BOLD if bold else REGULAR).duplicate()
		face.oversampling=2.0
		_overlay_fonts[bold]=face
	return _overlay_fonts[bold]

static func label_size(requested: int) -> int:
	# Give shared labels semantic minimums before they enter the tree.
	if requested <= 12: return CAPTION
	if requested <= 14: return CONTROL_TEXT
	if requested <= 16: return BODY
	if requested <= 19: return 19
	return maxi(requested,HEADING)

# Local skins also author sizes directly. Remember the original only when
# changing it so repeated layout, reparenting and resize remain reversible.
const SMALL_HEIGHT := 900
const SMALL_CONTROL_TEXT := 19
const SIZE_META := &"_nr_type_size"
var _small := false

static func _apply_size(control: Control,key: String,minimum: int) -> void:
	var current:=control.get_theme_font_size(key)
	if key!="font_size":
		if current<minimum: control.add_theme_font_size_override(key,minimum)
		return
	var original:=current
	if control.has_meta(SIZE_META):
		var previous: Vector2i=control.get_meta(SIZE_META)
		if current==previous.y: original=previous.x
	var target:=original
	if original>=18 and original<=21: target=17
	elif original>=22 and original<=25: target=20
	elif original>=26 and original<=31: target=24
	var window:=control.get_tree().root if control.is_inside_tree() else null
	if window!=null and window.size.y<SMALL_HEIGHT:
		minimum=maxi(minimum,18 if minimum==CAPTION else SMALL_CONTROL_TEXT)
	target=maxi(target,minimum)
	if current!=target:
		control.set_meta(SIZE_META,Vector2i(original,target))
		control.add_theme_font_size_override(key,target)

# Native controls in a flow need a useful minimum width even if ellipsis
# removes their natural text minimum. Never force dense HBox/table columns.
static func fit_flow_button(button: Button) -> void:
	if not button.get_parent() is FlowContainer: return
	fit_caption(button)

# Also used by explicit sizing requests before a button joins the tree.
static func fit_caption(button: Button) -> void:
	if button.text.is_empty(): return
	if button is CheckBox or button is CheckButton: return
	var font: Font=button.get_theme_font("font")
	var font_size := maxi(CONTROL_TEXT,button.get_theme_font_size("font_size"))
	var width := 0.0
	for line in button.text.split("\n"):
		width=maxf(width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	if button is OptionButton and button.fit_to_longest_item:
		for i in button.item_count:
			width=maxf(width,font.get_string_size(button.get_item_text(i),HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	var padding := button.get_theme_stylebox("normal").get_minimum_size().x
	var extra := 24.0 if button is OptionButton else 8.0
	# Branded text+icon actions need room for both, not just the caption.
	if button.icon!=null:
		var icon_width := float(button.icon.get_width())
		var icon_limit := button.get_theme_constant("icon_max_width")
		if icon_limit>0: icon_width=minf(icon_width,float(icon_limit))
		if button.expand_icon: icon_width=minf(icon_width,float(font_size)*1.5)
		extra+=icon_width+float(button.get_theme_constant("h_separation"))
	var limit := 400.0 if button.get_parent() is FlowContainer else 260.0
	button.custom_minimum_size.x=maxf(button.custom_minimum_size.x,ceilf(minf(limit,width+padding+extra)))
	if width+padding+extra>limit:
		button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if button.tooltip_text.is_empty(): button.tooltip_text=button.text

# Controls reused by paginated lists may be created after the initial layout.
# Give ordinary wrapped prose a readable column without expanding tiny cells.
static func fit_wrapped_label(label: Label) -> float:
	if label.text.is_empty() or label.autowrap_mode==TextServer.AUTOWRAP_OFF or label.clip_text or label.text_overrun_behavior!=TextServer.OVERRUN_NO_TRIMMING: return -1.0
	if not label.get_parent() is VBoxContainer: return -1.0
	if label.max_lines_visible>0: return -1.0
	var font: Font=label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var natural := 0.0
	for line in label.text.split("\n"):
		natural=maxf(natural,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	if natural>0.0:
		label.custom_minimum_size.x=maxf(label.custom_minimum_size.x,ceilf(minf(96.0,natural)))
	return natural

static func supported(node: Node) -> bool:
	return node is Label or node is Button or node is LineEdit or node is TextEdit or node is Tree or node is ItemList or node is RichTextLabel or node is TabBar or node is TabContainer or node is ProgressBar

# Built-in text menus are rebuilt by Godot when the selection or edit state
# changes. Preserve IDs, shortcuts, check marks and native editing behaviour.
const EDIT_CAPTIONS := {
	"Emoji & Symbols":"Эмодзи и символы",
	"Cut":"Вырезать", "Copy":"Копировать", "Paste":"Вставить",
	"Select All":"Выделить всё", "Clear":"Очистить",
	"Undo":"Отменить", "Redo":"Повторить",
	"Text Writing Direction":"Направление текста",
	"Same as Layout Direction":"Как в интерфейсе",
	"Auto-Detect Direction":"Автоматически",
	"Left-to-Right":"Слева направо", "Right-to-Left":"Справа налево",
	"Display Control Characters":"Показать служебные символы",
	"Insert Control Character":"Вставить служебный символ",
	"Left-to-Right Mark (LRM)":"Метка слева направо (LRM)",
	"Right-to-Left Mark (RLM)":"Метка справа налево (RLM)",
	"Start of Left-to-Right Embedding (LRE)":"Вложение слева направо (LRE)",
	"Start of Right-to-Left Embedding (RLE)":"Вложение справа налево (RLE)",
	"Start of Left-to-Right Override (LRO)":"Задать слева направо (LRO)",
	"Start of Right-to-Left Override (RLO)":"Задать справа налево (RLO)",
	"Pop Direction Formatting (PDF)":"Сбросить направление (PDF)",
	"Arabic Letter Mark (ALM)":"Метка арабской буквы (ALM)",
	"Left-to-Right Isolate (LRI)":"Изоляция слева направо (LRI)",
	"Right-to-Left Isolate (RLI)":"Изоляция справа налево (RLI)",
	"First Strong Isolate (FSI)":"Изоляция по первому знаку (FSI)",
	"Pop Direction Isolate (PDI)":"Завершить изоляцию (PDI)",
	"Zero-Width Joiner (ZWJ)":"Соединитель нулевой ширины (ZWJ)",
	"Zero-Width Non-Joiner (ZWNJ)":"Разделитель нулевой ширины (ZWNJ)",
	"Word Joiner (WJ)":"Соединитель слов (WJ)",
	"Soft Hyphen (SHY)":"Мягкий перенос (SHY)"
}

static func _prepare_edit_menu(menu: PopupMenu) -> void:
	for i in menu.item_count:
		var caption := menu.get_item_text(i)
		if EDIT_CAPTIONS.has(caption):
			menu.set_item_text(i,EDIT_CAPTIONS[caption])
		var child := menu.get_item_submenu_node(i)
		if child: _prepare_edit_menu(child)
	menu.add_theme_font_override("font",overlay_font())
	menu.add_theme_font_size_override("font_size",17)
	menu.add_theme_constant_override("v_separation",11)
	menu.add_theme_constant_override("h_separation",12)
	if not menu.has_theme_stylebox_override("panel"):
		var base := menu.get_theme_stylebox("panel")
		if base is StyleBoxFlat:
			var panel := base.duplicate() as StyleBoxFlat
			panel.set_corner_radius_all(9)
			panel.set_content_margin_all(10)
			panel.set_border_width_all(1)
			panel.border_color=panel.bg_color.lightened(0.20)
			menu.add_theme_stylebox_override("panel",panel)
	menu.reset_size()


static func polish_popup(popup: PopupMenu) -> void:
	for key in ["font_size","separator_font_size"]:
		if popup.get_theme_font_size(key)<CONTROL_TEXT:
			popup.add_theme_font_size_override(key,CONTROL_TEXT)
	if popup.get_theme_constant("v_separation")<8:
		popup.add_theme_constant_override("v_separation",8)

static func polish(node: Node) -> float:
	# Exact approved native designs own their scoped geometry and palette.
	if bool(node.get_meta(&"nr_exact_design",false)): return -1.0
	# Display titles, painted logos and custom charts retain their own sizing.
	if node is Label:
		var label := node as Label
		var prose := label.text.length()>32 or label.text.contains("\n")
		var minimum := BODY if prose else CAPTION
		if label.has_meta(&"nr_control_text"): minimum=CONTROL_TEXT
		_apply_size(label,"font_size",minimum)
		if prose and label.get_parent() is VBoxContainer and not label.clip_text and label.text_overrun_behavior==TextServer.OVERRUN_NO_TRIMMING and label.max_lines_visible<=0:
			label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if prose and label.autowrap_mode!=TextServer.AUTOWRAP_OFF and label.get_theme_constant("line_spacing")<2:
			label.add_theme_constant_override("line_spacing",2)
		var natural := fit_wrapped_label(label)
		if (label.clip_text or label.text_overrun_behavior!=TextServer.OVERRUN_NO_TRIMMING) and label.tooltip_text.is_empty() and not label.text.is_empty():
			label.tooltip_text=label.text
			if label.mouse_filter==Control.MOUSE_FILTER_IGNORE: label.mouse_filter=Control.MOUSE_FILTER_PASS
		return natural
	elif node is Button:
		var button := node as Button
		_apply_size(button,"font_size",CONTROL_TEXT)
		if not button.text.is_empty():
			if button.tooltip_text.is_empty():
				button.tooltip_text=button.text
			fit_flow_button(button)
	elif node is Tree:
		var tree := node as Tree
		_apply_size(tree,"font_size",CONTROL_TEXT)
		_apply_size(tree,"title_button_font_size",CAPTION)
		if tree.get_theme_constant("v_separation")<5:
			tree.add_theme_constant_override("v_separation",5)
	elif node is RichTextLabel:
		var rich := node as RichTextLabel
		for key in ["normal_font_size","bold_font_size","italics_font_size","bold_italics_font_size","mono_font_size"]:
			_apply_size(rich,key,BODY)
	elif node is PopupMenu:
		polish_popup(node)
	elif node is Window:
		if node.get_theme_font_size("title_font_size")<BODY:
			node.add_theme_font_size_override("title_font_size",BODY)
	elif node is TabContainer:
		_apply_size(node,"font_size",CONTROL_TEXT)
		_apply_size(node.get_tab_bar(),"font_size",CONTROL_TEXT)
	elif node is LineEdit or node is TextEdit or node is ItemList or node is TabBar:
		_apply_size(node as Control,"font_size",CONTROL_TEXT)
	elif node is ProgressBar:
		if node.show_percentage: _apply_size(node as Control,"font_size",CAPTION)
	return -1.0

static func apply_theme(theme: Theme) -> void:
	if theme.default_font == null:
		theme.default_font = REGULAR
	theme.default_font_size=BODY
	for kind in ["TabBar","TabContainer"]:
		theme.set_font("font",kind,BOLD)
	for kind in ["Tree","ItemList"]:
		theme.set_constant("v_separation",kind,6)
	for kind in ["Button","OptionButton","CheckButton","CheckBox","LineEdit","TextEdit","Tree","ItemList","PopupMenu","TabBar","TabContainer"]:
		theme.set_font_size("font_size",kind,CONTROL_TEXT)
	theme.set_font_size("title_button_font_size","Tree",CAPTION)
	theme.set_font_size("separator_font_size","PopupMenu",CONTROL_TEXT)
	theme.set_constant("v_separation","PopupMenu",8)
	for key in ["normal_font_size","bold_font_size","italics_font_size","bold_italics_font_size","mono_font_size"]:
		theme.set_font_size(key,"RichTextLabel",BODY)
	theme.set_font_size("font_size","TooltipLabel",TOOLTIP)
	theme.set_constant("line_spacing","TooltipLabel",4)
	theme.set_font_size("title_font_size","Window",BODY)

func _ready() -> void:
	# Godot opens the project theme before the first font import. Set Inter
	# on that shared resource when the UI starts, before building controls.
	var fallback := load("res://themes/navy_fallback.tres") as Theme
	if fallback != null and fallback.default_font == null:
		fallback.default_font = REGULAR
	_small=get_window().size.y<SMALL_HEIGHT
	get_window().size_changed.connect(_resize_type)
	get_tree().node_added.connect(_on_node_added)

func _resize_type() -> void:
	var small:=get_window().size.y<SMALL_HEIGHT
	if small==_small: return
	_small=small
	for node in get_parent().find_children("*","Control",true,false):
		if supported(node): polish(node)

func _on_node_added(node: Node) -> void:
	# Exact controls already opt out of polish. Tabs and windows still
	# need their motion hooks, even when they own their typography.
	if node.has_meta(&"nr_exact_design") and bool(node.get_meta(&"nr_exact_design")) and not (node is TabContainer or node is Window): return
	var root := get_parent()
	if root==null or not (supported(node) or node is Window) or not root.is_ancestor_of(node): return
	if node is PopupMenu:
		var owner_control := node.get_parent()
		if owner_control is LineEdit or owner_control is TextEdit or owner_control is RichTextLabel:
			node.about_to_popup.connect(_prepare_edit_menu.bind(node))
		elif owner_control is OptionButton and (node.max_size.y==0 or node.max_size.y>1200):
			# Cap unbounded lists, keeping per-screen limits and native keyboard scrolling.
			node.max_size=Vector2i(node.max_size.x if node.max_size.x>0 else 2133,372)
			if not node.has_theme_font_override("font"):
				node.add_theme_font_override("font",overlay_font())
	_pending.append(node.get_instance_id())
	if _scheduled: return
	_scheduled=true
	call_deferred("_flush")

func _flush() -> void:
	_scheduled=false
	var root := get_parent()
	var batch := _pending
	_pending=PackedInt64Array()
	if root==null: return
	for id in batch:
		var node := instance_from_id(id) as Node
		if is_instance_valid(node) and node.is_inside_tree() and root.is_ancestor_of(node):
			polish(node)
			if node is TabContainer: Motion.watch_tabs(node,root)
			elif node is Window: Motion.watch_window(node,root)

# One lightweight hover lookup per visible workspace instead of a callback or
# process on each of the thousands of controls created by profiles and lists.
func _process(_delta: float) -> void:
	var root := get_parent()
	if not is_instance_valid(_hover_button): _hover_button=null
	if not Motion.enabled(root):
		Motion.clear_feedback(_hover_button)
		_hover_button=null
		_hover_down=false
		return
	var hovered: Control = get_viewport().gui_get_hovered_control()
	while is_instance_valid(hovered) and not hovered is Button:
		hovered=hovered.get_parent() as Control
	var button := hovered as Button
	if is_instance_valid(button) and (button.disabled or not root.is_ancestor_of(button) or not button.is_visible_in_tree()):
		button=null
	var down := is_instance_valid(button) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if button!=_hover_button:
		Motion.feedback(_hover_button,Color.WHITE,0.09)
		_hover_button=button
		_hover_down=down
		Motion.feedback(button,Color(0.94,0.94,0.94,1.0) if down else Color(1.045,1.045,1.045,1.0))
	elif down!=_hover_down:
		_hover_down=down
		Motion.feedback(button,Color(0.94,0.94,0.94,1.0) if down else Color(1.045,1.045,1.045,1.0))

func _exit_tree() -> void:
	# The hovered button may already have left with its parent workspace.
	if is_instance_valid(_hover_button): Motion.clear_feedback(_hover_button)
