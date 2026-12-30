extends RefCounted

# A private skin for the browser, never installed on the site or the game.
# Use the actual workspace colors, not the favicon swatches (e.g. AIM is orange).
const Kit = preload("res://scripts/career_home_kit.gd")
const Career = preload("res://scripts/cyber_design.gd")
const Faceit = preload("res://scripts/ui_neutral_palette.gd")
const DM = preload("res://scripts/dm_studio.gd")
const Link = preload("res://scripts/link_workspace_ui.gd")
const Updates = preload("res://scripts/cs_updates_kit.gd")
const WideClock = preload("res://scripts/career_home_clock.gd")

# [canvas, panel, raised, accent]. Keep the full page controllers out of the
# shell's preload graph: opening Home must not load the markets or the inbox.
const PALETTES := {
	"my-career": [Kit.BG, Kit.PANEL, Kit.RAISED, Kit.ACCENT],
	"home": [Kit.BG, Kit.PANEL, Kit.RAISED, Kit.ACCENT],
	"calendar": [Kit.BG, Kit.PANEL, Kit.RAISED, Kit.ACCENT],
	"faceit": [Faceit.FACEIT_BG, Faceit.FACEIT_PANEL, Faceit.FACEIT_RAISED, Faceit.FACEIT_ORANGE],
	"aim": [Color("#0c131f"), Color("#141f2f"), Color("#19283b"), Color("#ff993d")],
	"scrims": [Color("#0c1622"),Color("#102731"),Color("#203e51"),Color("#58edc5")],
	"cybershoke": [DM.BG, DM.SURFACE, DM.TILE, DM.MINT],
	"messages": [Link.BG, Link.SURFACE, Link.LIFT, Link.ACCENT],
	"mail": [Color("#181716"), Color("#242220"), Color("#302d2a"), Color("#ff926d")],
	"achievements": [Color("#0e0d19"), Color("#1b172d"), Color("#32274c"), Color("#c1a8ff")],
	"case-rush": [Color("#11131c"), Color("#1c202b"), Color("#302532"), Color("#ff904f")],
	"skins": [Color("#101822"), Color("#1b2838"), Color("#25384a"), Color("#76cfff")],
	"darknet": [Color("#0e0e14"), Color("#191922"), Color("#22222e"), Color("#ff799c")],
	"cs-updates": [Updates.BG, Updates.PANEL, Updates.RAISED, Updates.GOLD],
}
const CAREER_PAGES := {"scene":"SCENE", "settings":"MENU"}
const BUTTON_BOXES := ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]
const BUTTON_INKS := ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]
const INK := Kit.INK
const DARK := Kit.BG
const WARNING := Color("#ff9d98")

var site: String
var skin: Theme
var canvas: Color
var panel: Color
var raised: Color
var accent: Color
var rule: Color
var muted: Color
var disabled_ink: Color
var clock_surface: StyleBoxFlat

func _init(key: String, base: Theme) -> void:
	site = key
	if PALETTES.has(key):
		var colors: Array = PALETTES[key]
		canvas = colors[0]
		panel = colors[1]
		raised = colors[2]
		accent = colors[3]
	else:
		var page := str(CAREER_PAGES.get(key,"OVERVIEW"))
		canvas = Career.page_background(page)
		panel = Career.page_panel(page)
		raised = Career.page_raised(page)
		accent = Career.page_accent(page)
	rule = raised.lerp(accent,0.14)
	muted = INK.lerp(raised,0.20)
	disabled_ink = INK.lerp(raised,0.44)
	# Replace items on the copy, never edit shared styles or cached fonts.
	skin = base.duplicate() as Theme
	for kind in ["Button","MenuButton","Label","LineEdit","PopupMenu"]:
		skin.set_font("font",kind,Kit.FONT)
	var frame := _box(canvas.lerp(panel,0.37),rule,16,6,0)
	frame.set_border_width_all(0)
	frame.border_width_bottom = 1
	skin.set_type_variation("BrowserFrame","PanelContainer")
	skin.set_stylebox("panel","BrowserFrame",frame)
	skin.set_color("font_color","Label",muted)
	skin.set_color("grip","BrowserFrame",raised.lerp(muted,0.32))
	skin.set_color("marker","BrowserFrame",accent)
	clock_surface = _box(panel,rule,0,0,0)
	clock_surface.border_width_top = 0
	_buttons("Button")
	_buttons("MenuButton")
	_buttons("BrowserCurrent",true)
	_buttons("BrowserTool")
	_buttons("BrowserActiveTool",true)
	_buttons("BrowserTab",false,true)
	_buttons("BrowserCurrentTab",true,true)
	_buttons("BrowserClose",false,true,true)
	_buttons("BrowserCurrentClose",true,true,true)
	_buttons("BrowserClock")
	_buttons("BrowserToggle")
	_address()
	_menus()

static func _box(fill: Color, edge: Color, x: int = 8, y: int = 3, radius: int = 7) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_corner_radius_all(radius)
	box.set_border_width_all(1)
	box.content_margin_left = x
	box.content_margin_right = x
	box.content_margin_top = y
	box.content_margin_bottom = y
	return box

func _focus() -> StyleBoxFlat:
	var ring := _box(Color.TRANSPARENT,accent.lightened(0.58),0,0)
	ring.set_border_width_all(2)
	ring.draw_center = false
	return ring

func _buttons(kind: StringName, current: bool = false, tab: bool = false, close: bool = false) -> void:
	if kind != &"Button" and kind != &"MenuButton":
		skin.set_type_variation(kind,"Button")
	var primary := kind == &"BrowserToggle"
	var tool := kind in [&"BrowserTool",&"BrowserActiveTool"]
	var clock := primary or kind == &"BrowserClock"
	var x := (0 if site in ["faceit","my-career"] else 5) if clock else 8
	if tab: x = 2 if close else 6
	if tool: x = 6
	var y := 0 if clock and site == "faceit" else 3
	var base := panel if tab or tool else raised
	var cue := WARNING if close else accent
	var normal := _box(base.lerp(accent,0.14) if current else base,accent if current else rule,x,y)
	var hover := _box(base.lerp(cue,0.23 if current else 0.13),cue,x,y)
	var pressed := _box(panel.lerp(cue,0.26),cue,x,y)
	var blocked := _box(panel.lerp(accent,0.08) if current else canvas,rule.lerp(canvas,0.36),x,y)
	if primary:
		normal = _box(accent,accent,x,y)
		hover = _box(accent.lightened(0.19),accent.lightened(0.35),x,y)
		pressed = _box(accent,accent.lightened(0.42),x,y)
	if tool:
		if not current: normal.bg_color = Color.TRANSPARENT
		blocked.bg_color = Color.TRANSPARENT
		for box in [normal,hover,pressed,blocked]:
			box.set_border_width_all(0)
		for state in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
			skin.set_color(state,kind,accent if current or state!="icon_normal_color" else muted)
		skin.set_color("icon_disabled_color",kind,muted.darkened(0.43))
	elif tab:
		# The close control and its tab form a single continuous surface.
		for box in [normal,hover,pressed,blocked]:
			box.set_border_width_all(0)
			box.border_width_bottom = 3 if current else 0
			box.corner_radius_bottom_left = 0
			box.corner_radius_bottom_right = 0
			if close: box.corner_radius_top_left = 0
			else: box.corner_radius_top_right = 0
		if current: blocked.border_color = accent.lerp(panel,0.32)
	elif not primary:
		pressed.border_width_bottom = 2
	skin.set_stylebox("normal",kind,normal)
	skin.set_stylebox("hover",kind,hover)
	skin.set_stylebox("pressed",kind,pressed)
	skin.set_stylebox("hover_pressed",kind,pressed)
	skin.set_stylebox("disabled",kind,blocked)
	skin.set_stylebox("focus",kind,_focus())
	for state in BUTTON_INKS:
		skin.set_color(state,kind,DARK if primary else INK)
	skin.set_color("font_disabled_color",kind,disabled_ink)
	if current and not close: skin.set_color("font_color",kind,accent)
	if tab and not current: skin.set_color("font_color",kind,muted)
	if close: skin.set_color("font_hover_color",kind,WARNING)

func _address() -> void:
	var field := _box(canvas.darkened(0.19),rule,14,3,9)
	field.border_color = rule.lerp(raised,0.25)
	skin.set_stylebox("normal","LineEdit",field)
	skin.set_stylebox("read_only","LineEdit",_box(canvas,rule))
	skin.set_stylebox("focus","LineEdit",_focus())
	skin.set_color("font_color","LineEdit",INK)
	skin.set_color("font_uneditable_color","LineEdit",muted)
	skin.set_color("font_placeholder_color","LineEdit",disabled_ink)
	skin.set_color("caret_color","LineEdit",accent)
	skin.set_color("selection_color","LineEdit",accent)
	skin.set_color("font_selected_color","LineEdit",DARK)

func _menus() -> void:
	skin.set_stylebox("panel","PopupMenu",_box(panel,rule,9,7,9))
	skin.set_stylebox("hover","PopupMenu",_box(raised.lerp(accent,0.15),rule,8,4,6))
	skin.set_color("font_color","PopupMenu",INK)
	skin.set_color("font_hover_color","PopupMenu",Color.WHITE)
	skin.set_color("font_disabled_color","PopupMenu",disabled_ink)
	skin.set_stylebox("panel","AcceptDialog",_box(panel,rule,5,3,8))
	for key in ["embedded_border","embedded_unfocused_border"]:
		var border := skin.get_stylebox(key,"AcceptDialog").duplicate() as StyleBoxFlat
		if border != null:
			border.bg_color = raised
			border.border_color = rule
			skin.set_stylebox(key,"AcceptDialog",border)
	skin.set_stylebox("panel","TooltipPanel",_box(raised,rule,5))
	skin.set_stylebox("scroll","HScrollBar",_box(canvas,canvas,4,4,2))
	for key in ["grabber","grabber_highlight","grabber_pressed"]:
		var color := accent if key == "grabber_pressed" else (muted if key == "grabber_highlight" else rule)
		skin.set_stylebox(key,"HScrollBar",_box(color,color,5,3,2))

# This strip is a sibling, not a child of BrowserShell. Its buttons already
# have local overrides. Limit replacement to visual items, not fonts or sizes.
func paint_clock(strip: PanelContainer) -> void:
	# Wide Home/Calendar put decorative captions over the actual Buttons.
	# Recolouring those Buttons now would reveal a second set of glyphs.
	if strip.has_meta(WideClock.WIDE_SKIN_META):
		var wide := strip.get_meta(WideClock.WIDE_SKIN_META) as WideClock
		if is_instance_valid(wide):
			wide.defer_browser_paint(paint_clock.bind(strip))
			return
	strip.add_theme_stylebox_override("panel",clock_surface)
	for node in strip.find_children("*","Button",true,false):
		var button := node as Button
		if button.name == &"GlobalStopMorning": continue
		var kind := &"BrowserToggle" if button.name == &"GlobalTimeToggle" else &"BrowserClock"
		button.begin_bulk_theme_override()
		for state in BUTTON_BOXES:
			button.add_theme_stylebox_override(state,skin.get_stylebox(state,kind))
		for state in BUTTON_INKS:
			button.add_theme_color_override(state,skin.get_color(state,kind))
		button.end_bulk_theme_override()
