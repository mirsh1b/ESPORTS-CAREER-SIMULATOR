extends RefCounted
## Presentation only. The existing editor, section router and clock own all state.
const K = preload("res://scripts/career_home_kit.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Clock = preload("res://scripts/career_home_clock.gd")
const Art = preload("res://scripts/calendar_banner.gd")
const FONT = K.FONT
const BOLD = K.BOLD
const BG := K.BG
const PAPER := Color("#161f2c")
const FIELD := Color("#101823")
const RAISED := Color("#202c3c")
const EDGE := Color("#2c394b")
const LINE := Color("#2b3747")
const INK := K.INK
const MUTED := K.MUTED
const SUB := Color("#90a2ba")
const ORANGE := K.ORANGE
const BLUE := Color("#84bbff")
const TEAL := Color("#58d5b1")
const LILAC := Color("#bb9aff")
const GOLD := Color("#ffcd84")
const RED := Color("#ff969c")
const CLEAR := Color.TRANSPARENT
const EXPAND := Control.SIZE_EXPAND_FILL
const CENTER := Control.SIZE_SHRINK_CENTER
const WAIT := "Сначала заверши текущую активность."
const SHAPES := {
	"schedule":"<path d='M9 5h12M9 12h12M9 19h12M3 5h1M3 12h1M3 19h1'/>",
	"grid":"<rect x='3' y='3' width='7' height='7' rx='1.5'/><rect x='14' y='3' width='7' height='7' rx='1.5'/><rect x='3' y='14' width='7' height='7' rx='1.5'/><rect x='14' y='14' width='7' height='7' rx='1.5'/>",
	"history":"<path d='M3 10a9 9 0 1 1 1.8 7M3 4v6h6M12 7v5l3 2'/>",
	"clock":"<circle cx='12' cy='12' r='9'/><path d='M12 7v5l4 2'/>",
	"stop":"<rect x='5' y='5' width='14' height='14' rx='2' fill='currentColor'/>",
	"back":"<path d='M15 5l-7 7 7 7'/>",
	"next":"<path d='M9 5l7 7-7 7'/>",
	"reset":"<path d='M3 10a9 9 0 1 1 1 7M3 4v6h6'/>",
	"repeat":"<path d='M3 12V9a3 3 0 0 1 3-3h14m-3-3 3 3-3 3M21 12v3a3 3 0 0 1-3 3H4m3-3-3 3 3 3'/>",
	"check":"<path d='M4 13l5 5L20 6' stroke-width='2.6'/>",
	"train":"<path d='M3 14l7-7 4 4 6-6M15 5h5v5M3 20h18'/>",
	"target":"<circle cx='12' cy='12' r='7.5'/><circle cx='12' cy='12' r='1'/><path d='M12 2v5M12 17v5M2 12h5M17 12h5'/>",
	"duel":"<path d='M3 19V5l6 4v6zM21 5v14l-6-4V9z'/><path d='M13 3l-2 18' stroke-width='1.4'/>",
	"faceit":"<path d='M2 4l20 8-20 8 7-8z' fill='currentColor' stroke='none'/>",
	"fast":"<path d='M3 5l9 7-9 7zM12 5l9 7-9 7z'/>",
	"moon":"<path d='M20 15.4A9 9 0 0 1 8.6 4a8.6 8.6 0 1 0 11.4 11.4Z'/>",
	"cup":"<path d='M7 3h10v7a5 5 0 0 1-10 0zM7 5H3v2a5 5 0 0 0 4 5m10-7h4v2a5 5 0 0 1-4 5M12 15v5M7 21h10'/>",
	"rest":"<path d='M3 16h18M5 16v4m14-4v4M5 16v-6a2 2 0 0 1 4 0v2h9a3 3 0 0 1 3 3v1M9 12H5'/>",
	"minus":"<path d='M5 12h14'/>",
	"plus":"<path d='M5 12h14M12 5v14'/>"
}
static var _icons := {}

static func icon(key: String, tint: Color = INK) -> Texture2D:
	if not SHAPES.has(key): return K.icon(key,tint)
	var id := key+tint.to_html()
	if _icons.has(id): return _icons[id] as Texture2D
	var hex := "#"+tint.to_html(false)
	var xml := "<svg xmlns='http://www.w3.org/2000/svg' width='80' height='80' viewBox='0 0 24 24'><g stroke='%s' stroke-width='1.9' stroke-linejoin='round' stroke-linecap='round' fill='none'>%s</g></svg>"%[hex,str(SHAPES[key]).replace("currentColor",hex)]
	var img := Image.new()
	if img.load_svg_from_string(xml)!=OK: return null
	img.generate_mipmaps()
	_icons[id]=ImageTexture.create_from_image(img)
	return _icons[id] as Texture2D

static func glyph(parent: Control, key: String, tint: Color, px: int) -> TextureRect:
	var img := K.texture(parent,icon(key,tint))
	img.custom_minimum_size=Vector2(px,px)
	img.size_flags_vertical=CENTER
	return img

static func skin(fill: Color, edge: Color = CLEAR, radius: int = 12, x: int = 0, y: int = 0) -> StyleBoxFlat:
	var style := K.skin(fill,edge,radius)
	style.content_margin_top=y
	style.content_margin_bottom=y
	style.content_margin_left=x
	style.content_margin_right=x
	return style

static func box(parent: Control, horizontal: bool, gap: int = 12, ratio: float = 1.0) -> BoxContainer:
	var node: BoxContainer=HBoxContainer.new() if horizontal else VBoxContainer.new()
	node.add_theme_constant_override("separation",gap)
	node.size_flags_horizontal=EXPAND
	node.size_flags_stretch_ratio=ratio
	parent.add_child(node)
	return node

static func row(parent: Control, gap: int = 12) -> HBoxContainer:
	return box(parent,true,gap) as HBoxContainer

static func col(parent: Control, gap: int = 10) -> VBoxContainer:
	return box(parent,false,gap) as VBoxContainer

static func flow(parent: Control, gap: int = 10) -> HFlowContainer:
	var node := HFlowContainer.new()
	node.size_flags_horizontal=EXPAND
	node.add_theme_constant_override("h_separation",gap)
	node.add_theme_constant_override("v_separation",gap)
	parent.add_child(node)
	return node

static func grid(parent: Control, columns: int, gap: int = 10) -> GridContainer:
	var node := GridContainer.new()
	node.size_flags_horizontal=EXPAND
	node.columns=columns
	node.add_theme_constant_override("h_separation",gap)
	node.add_theme_constant_override("v_separation",gap)
	parent.add_child(node)
	return node

static func pad(parent: Control, x: int, y: int) -> MarginContainer:
	var frame := MarginContainer.new()
	frame.size_flags_horizontal=EXPAND
	for edge in ["left","right","top","bottom"]:
		frame.add_theme_constant_override("margin_"+edge,x if edge in ["left","right"] else y)
	parent.add_child(frame)
	return frame

static func body(parent: Control, width: float) -> VBoxContainer:
	return col(pad(parent,44 if width>=1550 else (24 if width>=740 else 12),14),18)

static func card(parent: Control, inset: int = 24, gap: int = 14, fill: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=EXPAND
	panel.add_theme_stylebox_override("panel",skin(fill,EDGE,16,inset,inset))
	parent.add_child(panel)
	return col(panel,gap)

static func banner(parent: Control, width: float, height: int = 152) -> BoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",skin(CLEAR,CLEAR))
	frame.custom_minimum_size.y=height
	parent.add_child(frame)
	var art := Art.new()
	frame.add_child(art)
	var line := box(pad(frame,30 if width>=740 else 16,20),width>=1180,16)
	line.size_flags_vertical=CENTER
	return line

static func text(parent: Control, value: String, px: int = 16, tint: Color = INK, bold: bool = false, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text=value
	label.add_theme_font_override("font",BOLD if bold else FONT)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tint)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if wrap:
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal=EXPAND
	parent.add_child(label)
	return label

static func line(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.color=LINE
	rule.custom_minimum_size.y=1
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)

static func badge(parent: Control, key: String, tint: Color, size: int = 52) -> void:
	var tile := PanelContainer.new()
	tile.custom_minimum_size=Vector2(size,size)
	tile.size_flags_vertical=CENTER
	tile.add_theme_stylebox_override("panel",skin(PAPER.lerp(tint,0.12),CLEAR,12))
	tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(tile)
	var center := CenterContainer.new()
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tile.add_child(center)
	glyph(center,key,tint,roundi(size*0.55))

static func style(b: Button, variant: String = "", symbol: String = "", height: int = 46, px: int = 16, side: int = 16) -> void:
	b.focus_mode=Control.FOCUS_ALL
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y=height
	b.add_theme_font_override("font",BOLD)
	b.add_theme_font_size_override("font_size",px)
	var primary := variant=="primary"
	var quiet := variant in ["quiet","tab"]
	var accent := RED if variant=="danger" else ORANGE
	var bg := accent if primary else (CLEAR if quiet else RAISED)
	var edge := CLEAR if quiet or primary else Color("#344358")
	var fg := BG if primary else (MUTED if quiet else INK)
	var down := ORANGE.lightened(0.06) if primary else Color("#324155")
	var hover := ORANGE.lightened(0.18) if primary else Color("#293748")
	if variant in ["tab","chosen"]: down=Color("#3a2a27")
	if variant=="danger":
		bg=Color("#412529")
		fg=RED
		edge=Color("#814149")
	b.add_theme_stylebox_override("normal",skin(bg,edge,10,side,0))
	b.add_theme_stylebox_override("hover",skin(hover,CLEAR if primary else EDGE,10,side,0))
	b.add_theme_stylebox_override("pressed",skin(down,ORANGE if variant=="chosen" else CLEAR,10,side,0))
	b.add_theme_stylebox_override("hover_pressed",b.get_theme_stylebox("pressed"))
	b.add_theme_stylebox_override("disabled",skin(Color("#1b2635"),EDGE,10,side,0))
	var focus := K.skin(CLEAR,Color("#ffe3c3"),10,2)
	focus.draw_center=false
	b.add_theme_stylebox_override("focus",focus)
	for state in ["font_color","font_focus_color","icon_normal_color","icon_focus_color"]:
		b.add_theme_color_override(state,fg)
	for state in ["font_pressed_color","font_hover_pressed_color","icon_pressed_color","icon_hover_pressed_color"]:
		b.add_theme_color_override(state,ORANGE if variant in ["tab","chosen"] else fg)
	b.add_theme_color_override("font_hover_color",BG if primary else INK)
	b.add_theme_color_override("font_disabled_color",Color("#8594aa"))
	b.add_theme_color_override("icon_disabled_color",Color("#8594aa"))
	b.add_theme_color_override("icon_hover_color",BG if primary else INK)
	if not symbol.is_empty():
		b.icon=icon(symbol,Color.WHITE)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",21)
		b.add_theme_constant_override("h_separation",9)
		b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if b.text.is_empty(): b.custom_minimum_size.x=height

static func action(parent: Control, node_name: String, title: String, callback: Callable, disabled: bool, variant: String = "", symbol: String = "", hint: String = "", reason: String = WAIT) -> Button:
	var b := Button.new()
	b.name=node_name
	b.text=title
	b.disabled=disabled
	b.accessibility_name=hint if not hint.is_empty() else title
	style(b,variant,symbol,48,16,10 if title.is_empty() else 18)
	UI.set_button_hint(b,reason,hint)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

# Native section buttons remain in the fixed area. Only their visual treatment
# changes; they still participate in the shell's focus and navigation model.
static func mount(ui, tabs: HFlowContainer, width: float) -> void:
	ui.shell_topbar.visible=false
	var strip := Clock.new()
	ui.page_container.add_child(strip)
	strip.attach(ui)
	var scroll: ScrollContainer=ui.page_scroll
	var follow := scroll.follow_focus
	scroll.follow_focus=true
	strip.tree_exiting.connect(func():
		if is_instance_valid(scroll): scroll.follow_focus=follow
	)
	var wide := width>=1120
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",skin(BG,CLEAR,0,44 if width>=1550 else (24 if width>=740 else 12),12))
	var original := tabs.get_parent()
	original.remove_child(tabs)
	original.add_child(frame)
	var header := box(frame,wide,24 if wide else 10)
	var title := row(header,12)
	title.size_flags_horizontal=Control.SIZE_FILL
	glyph(title,"calendar",ORANGE,32)
	text(title,"Календарь",29,INK,true)
	header.add_child(tabs)
	tabs.size_flags_horizontal=EXPAND
	tabs.size_flags_vertical=CENTER
	tabs.add_theme_constant_override("h_separation",6)
	var symbols := {"PLAN":"schedule","WEEK":"grid","TODAY":"sunrise","HISTORY":"history"}
	for key in symbols:
		var b: Button=ui.page_section_buttons[key]
		b.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		b.clip_text=false
		style(b,"tab",symbols[key],47,17,20)
		b.disabled=ui.planner_running and key!="PLAN"
		UI.set_button_hint(b,"Сначала останови симуляцию.")
	if width>=1400:
		var note := row(header,9)
		note.size_flags_horizontal=Control.SIZE_SHRINK_END
		glyph(note,"cup",GOLD,20)
		text(note,"Клубные матчи в 18:00",15,MUTED)

static func caption(value: String) -> String:
	if value==value.to_upper() and value.to_lower()!=value and not value.is_empty() and value.unicode_at(0)>=0x0400:
		return value.left(1)+value.substr(1).to_lower()
	return value
