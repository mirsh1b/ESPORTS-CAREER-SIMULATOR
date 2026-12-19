extends RefCounted

const Portal = preload("res://scripts/hltv_design.gd")

const BaseUI = preload("res://scripts/interface_ui.gd")
const SurfacePolish = preload("res://scripts/ui_surface_polish.gd")
const VisualKit = preload("res://scripts/ui_visuals.gd")
const BG := Color("#090e19")
const PANEL := Color("#111b2b")
const ALT := Color("#1b2a40")
const CYAN := Color("#56f5c5")
const PINK := Color("#f898b8")
const VIOLET := Color("#b9a6ff")
const GREEN := Color("#78e5ae")
const RED := Color("#ff8e96")
const GOLD := Color("#f1c175")
const WHITE := Color("#f3f8ff")
const MUTED := Color("#b1c2db")
const LINE := Color("#2a394f")
const NAV := ["OVERVIEW","NEWS","PROFILE","TRAINING","CALENDAR","FACEIT","AIM","SOCIAL","LIVE","LADDER","STATS","FACEIT_SEASON","SCENE","CLUBS","PRO_STATS","TOURNAMENTS","CAREER","ROSTER","MARKET","AWARDS","INBOX","MENU"]
const EXTERNAL_PAGES := ["FACEIT","AIM"]
# Fixed route palettes: [canvas, panel, raised, accent]. The semantic
# green/red, team colors and third-party site branding remain independent.
const WORKSPACES := {
	"OVERVIEW":["#090e19","#111b2b","#1b2a40","#56f5c5"],
	"NEWS":["#0a1020","#131e34","#1e2d46","#8cbcfe"],
	"TRAINING":["#0d1220","#151f30","#1b2a40","#ffa158"],
	"CALENDAR":["#090e19","#111b2b","#1b2a40","#56f5c5"],
	"CAREER":["#0b111a","#131e2c","#1b2a3c","#6dbbff"],
	"ROSTER":["#0b111a","#131e2c","#1b2a3c","#6dbbff"],
	"MARKET":["#0b111a","#131e2c","#1b2a3c","#6dbbff"],
	"SCENE":["#0b111a","#131e2c","#1b2a3c","#6dbbff"],
	"CLUBS":["#0b111a","#131e2c","#1b2a3c","#6dbbff"],
	"TOURNAMENTS":["#0b111a","#131e2c","#1b2a3c","#6dbbff"],
	"AWARDS":["#121528","#1c2236","#2b3348","#f5cc75"],
	"PRO_STATS":["#0b111a","#131e2c","#1b2a3c","#6dbbff"],
	"PRO_LIVE":["#0b111a","#131e2c","#1b2a3c","#6dbbff"],
	"INBOX":["#090f1d","#121d30","#1a2a43","#8ec1ff"],
	"SOCIAL":["#0f1221","#191e32","#232b45","#bdaaff"],
	"MENU":["#090e19","#111b2b","#1b2a40","#56f5c5"],
	"CS_UPDATES":["#10161d","#17212c","#23303e","#ffc265"],
	"ACADEMY":["#09171d","#102631","#1c3542","#56f5c5"],
	"SCOUTING":["#0b1424","#111f36","#1b2e49","#74a8ff"]
}

const HLTV_PAGES := ["SCENE","CLUBS","PRO_STATS","TOURNAMENTS","CAREER","ROSTER","MARKET","PRO_LIVE"]

static func is_hltv(page: String) -> bool:
	return page in HLTV_PAGES

static func page_accent(page: String) -> Color:
	var colors: Array=WORKSPACES.get(page,[])
	return Color(colors[3]) if not colors.is_empty() else CYAN

static func page_background(page: String) -> Color:
	var colors: Array=WORKSPACES.get(page,[])
	return Color(colors[0]) if not colors.is_empty() else BG

static func page_panel(page: String) -> Color:
	var colors: Array=WORKSPACES.get(page,[])
	return Color(colors[1]) if not colors.is_empty() else PANEL

static func page_raised(page: String) -> Color:
	var colors: Array=WORKSPACES.get(page,[])
	return Color(colors[2]) if not colors.is_empty() else ALT

static func page_edge(page: String) -> Color:
	return page_raised(page).lerp(page_accent(page),0.16) if WORKSPACES.has(page) else LINE

# A distinct frame treatment for each workspace, with preserved margins.
static func workspace_card(page: String,accent: Color,featured: bool=false) -> StyleBoxFlat:
	if not WORKSPACES.has(page): return panel(accent,featured)
	var skin:=BaseUI.surface(page_panel(page).lerp(accent,0.07 if featured else 0.02),page_edge(page),9)
	skin=SurfacePolish.card(skin,accent,featured)
	if page in ["NEWS","INBOX","SOCIAL"]: skin.set_corner_radius_all(8)
	elif page=="TRAINING":
		# AIM HUB chrome throughout; discipline colors are confined to a slim edge.
		skin.bg_color=page_panel(page).lerp(page_accent(page),0.035 if featured else 0.0)
		skin.border_color=page_edge(page).lerp(page_accent(page),0.16 if featured else 0.0)
		skin.set_corner_radius_all(9)
		skin.set_border_width_all(1)
		skin.border_width_left=3 if featured else 1
		skin.shadow_size=0
	elif is_hltv(page):
		skin.bg_color=page_panel(page)
		skin.border_color=accent.darkened(0.35) if featured else Portal.EDGE
		skin.set_corner_radius_all(3)
		skin.set_border_width_all(0 if featured else 1)
		skin.border_width_top=3 if featured else 1
		skin.shadow_size=0
	elif page in ["CAREER","MARKET","AWARDS"]:
		skin.border_width_top=2 if featured else 1
		skin.border_width_left=1
	return skin

static func enabled(page: String) -> bool:
	return not page in EXTERNAL_PAGES

static func ink(color: Color,page: String="") -> Color:
	if color == BaseUI.ACCENT:
		return page_accent(page) if not page.is_empty() else CYAN
	if color == BaseUI.TEXT:
		return WHITE
	if color == BaseUI.MUTED:
		return MUTED
	return color

# Translate legacy shared surface tokens, not arbitrary team/semantic colors.
static func surface_color(color: Color,page: String="") -> Color:
	if color == BaseUI.BG:
		return page_background(page)
	if color == BaseUI.SIDEBAR or color == BaseUI.PANEL:
		return page_panel(page)
	if color == BaseUI.PANEL_ALT:
		return page_raised(page)
	if color == BaseUI.LINE:
		return page_edge(page)
	if color == BaseUI.ACCENT:
		return page_accent(page) if not page.is_empty() else CYAN
	if color == BaseUI.ACCENT_DARK:
		return page_raised(page).lerp(page_accent(page),0.12) if WORKSPACES.has(page) else Color("#183947")
	return color

static func panel(color: Color = CYAN, strong: bool = false) -> StyleBoxFlat:
	var style := BaseUI.surface(PANEL, LINE, 8)
	style.border_width_top = 1
	style.border_width_left = 3 if strong else 1
	if strong: style.border_color = LINE.lerp(color,0.62)
	style.shadow_color = Color(0, 0, 0, 0.18)
	style.shadow_size = 0
	style.shadow_offset = Vector2.ZERO
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return SurfacePolish.card(style,color,strong)

static func navigation(selected: bool, hover: bool, accent: Color=CYAN) -> StyleBoxFlat:
	var style := BaseUI.surface(Color("#101b2c").lerp(accent,0.12) if selected else (Color("#1b2a40") if hover else Color.TRANSPARENT), accent if selected else Color.TRANSPARENT, 5)
	style.set_border_width_all(0)
	style.border_width_left = 4 if selected else 0
	style.corner_radius_top_left = 0
	style.corner_radius_bottom_left = 0
	style.content_margin_left = 10
	style.content_margin_right = 6
	if selected:
		style.shadow_color = Color.TRANSPARENT
		style.shadow_size = 0
	return style

static func action(button: Button, primary: bool, color: Color = CYAN,page: String="") -> void:
	var raised:=page_raised(page)
	var edge:=page_edge(page)
	# The training workspace uses a stable AIM HUB action surface even for warm
	# disciplines (clutch, team play). Semantic warning labels remain independent.
	if page=="TRAINING" or is_hltv(page):
		color=page_accent(page)
	var normal := BaseUI.surface(color.darkened(0.64) if primary else raised,color.darkened(0.28) if primary else edge,7 if page=="TRAINING" else 5)
	if primary: normal.border_width_bottom = 2
	var hover := BaseUI.surface(color.darkened(0.51) if primary else raised.lerp(color,0.16),color,7 if page=="TRAINING" else 5)
	hover.shadow_color = Color.TRANSPARENT
	hover.shadow_size = 0
	if is_hltv(page):
		normal=Portal.surface(Color("#236293") if primary else raised,Portal.SKY if primary else Portal.EDGE,6)
		hover=Portal.surface(Color("#337bb0") if primary else Color("#375874"),Portal.SKY,6)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = color.darkened(0.60)
	pressed.border_color = color
	pressed.border_width_bottom = 2
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", BaseUI.surface(page_panel(page),edge.darkened(0.25),5))
	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_color_override("font_hover_color", WHITE)
	button.add_theme_color_override("font_pressed_color", WHITE)
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(0.16))
	var focus := BaseUI.surface(Color.TRANSPARENT,color.lightened(0.25),2)
	focus.set_border_width_all(2)
	focus.content_margin_left = 0
	focus.content_margin_right = 0
	focus.content_margin_top = 0
	focus.content_margin_bottom = 0
	focus.draw_center = false
	button.add_theme_stylebox_override("focus",focus)
	BaseUI.SurfaceDetails.action(button,color)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func width(ui) -> float:
	return BaseUI.workspace_size(ui).x

static func row(parent: Control, horizontal: bool, gap: int = 8) -> BoxContainer:
	var box: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box

static func column(parent: Control, ratio: float = 1.0) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = ratio
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	return box

static func accent_card(ui, parent: Control, heading: String, subtitle: String = "", color: Color = CYAN) -> VBoxContainer:
	var body: VBoxContainer = ui._card(parent, heading, subtitle, 0)
	var frame := body.get_parent().get_parent() as PanelContainer
	frame.add_theme_stylebox_override("panel",workspace_card(str(ui.active_page),color,true))
	return body

static func separator(parent: Control) -> void:
	var line := HSeparator.new()
	line.add_theme_stylebox_override("separator", BaseUI.surface(LINE, LINE, 0))
	parent.add_child(line)

static func meter(ui, parent: Control, title: String, value: float, color: Color) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	parent.add_child(line)
	var heading: Label = ui._label(title, 12, MUTED, false)
	heading.custom_minimum_size.x = 94
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(heading)
	var bar: ProgressBar = ui._progress(value, color)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(bar)
	var number: Label = ui._label("%d%%" % roundi(value), 12, WHITE, true)
	number.custom_minimum_size.x = 35
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(number)
	line.set_meta("meter_kind",title)
	line.set_meta("meter_tint",color)
	refresh_meter(line,value)

# Live readings retain the same color semantics as their initial render.
static func refresh_meter(line: HBoxContainer,value: float) -> void:
	var bar := line.get_child(1) as ProgressBar
	var number := line.get_child(2) as Label
	bar.value=clampf(value,0.0,100.0)
	number.text="%d%%"%roundi(value)
	var kind := str(line.get_meta("meter_kind",""))
	var tint: Color=line.get_meta("meter_tint",CYAN)
	if kind=="FATIGUE": tint=RED if value>=75.0 else (GOLD if value>=45.0 else GREEN)
	elif kind=="ENERGY": tint=RED if value<=25.0 else (GOLD if value<=50.0 else GREEN)
	var current := bar.get_theme_stylebox("fill") as StyleBoxFlat
	if current!=null and current.bg_color!=tint:
		var skin := current.duplicate() as StyleBoxFlat
		skin.bg_color=tint
		skin.border_color=tint
		bar.add_theme_stylebox_override("fill",skin)
	number.add_theme_color_override("font_color",tint if kind in ["ENERGY","FATIGUE"] else WHITE)

static func metric(ui, parent: Control, title: String, value: String, color: Color = WHITE) -> void:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var page:=str(ui.active_page)
	var tile := BaseUI.surface(page_raised(page).lerp(color,0.035),page_edge(page).lerp(color,0.40),7)
	tile.set_border_width_all(0)
	tile.border_width_left = 3
	tile.border_width_bottom = 1
	frame.add_theme_stylebox_override("panel", SurfacePolish.metric(tile,color if color!=WHITE else CYAN))
	parent.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	frame.add_child(col)
	var caption: Label = ui._label(title, 12, MUTED, false)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(caption)
	var number: Label = ui._label(value, 25, color, true)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.autowrap_mode = TextServer.AUTOWRAP_OFF if value.length()<=14 else TextServer.AUTOWRAP_WORD_SMART
	col.add_child(number)
	BaseUI.readable_label(number)
	BaseUI.readable_label(caption)

static func header(ui, parent: Control, kicker: String, title: String, description: String) -> void:
	var page := str(ui.active_page)
	if is_hltv(page):
		Portal.banner(ui,parent,ui._t(title),ui._t(description),page)
		return
	var accent := page_accent(page)
	var frame := PanelContainer.new()
	frame.custom_minimum_size.y = 55
	var skin := workspace_card(page,accent,true)
	skin.border_width_left = 3
	frame.add_theme_stylebox_override("panel", skin)
	parent.add_child(frame)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 6 if edge in ["top","bottom"] else 12)
	frame.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	margin.add_child(row)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	row.add_child(box)
	var section: Label = ui._label(kicker, 11, accent, true)
	box.add_child(section)
	var title_label: Label = ui._label(str(ui._t(title)), 30 if page=="TRAINING" else 26, WHITE, true)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title_label)
	if not description.is_empty():
		var detail: Label = ui._label(description, 12, MUTED, false)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(detail)
	# Artwork is decorative, never a mouse target or a compact-layout minimum.
	if width(ui)>=760.0:
		var art := TextureRect.new()
		art.texture = VisualKit.texture(page,true)
		art.custom_minimum_size = Vector2(100,60) if width(ui)>=1050.0 else Vector2(76,46)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(art)


static var _editorial_theme: Theme
static var _workspace_themes: Dictionary={}

static func page_theme(page: String="") -> Theme:
	if WORKSPACES.has(page):
		if _workspace_themes.has(page): return _workspace_themes[page]
		var themed:=page_theme().duplicate() as Theme
		var bg:=page_background(page)
		var raised:=page_raised(page)
		var edge:=page_edge(page)
		var accent:=page_accent(page)
		BaseUI.apply_control_skin(themed,bg,raised,edge,accent,WHITE,MUTED)
		for kind in ["Panel","PanelContainer"]:
			themed.set_stylebox("panel",kind,workspace_card(page,accent))
		if is_hltv(page): Portal.theme_tabs(themed)
		_workspace_themes[page]=themed
		return themed
	if _editorial_theme != null:
		return _editorial_theme
	var skin := BaseUI.make_theme().duplicate() as Theme
	for kind in ["Button","OptionButton","LineEdit","CheckButton","Label","PopupMenu","ItemList"]:
		skin.set_color("font_color",kind,WHITE)
		skin.set_color("font_hover_color",kind,CYAN)
		skin.set_color("font_pressed_color",kind,CYAN)
		skin.set_color("font_disabled_color",kind,MUTED.darkened(0.35))
	for kind in ["Button","OptionButton"]:
		skin.set_stylebox("normal",kind,BaseUI.surface(ALT,LINE,2))
		skin.set_stylebox("hover",kind,BaseUI.surface(ALT.lightened(0.05),CYAN,2))
		skin.set_stylebox("pressed",kind,BaseUI.surface(Color("#183947"),CYAN,2))
		skin.set_stylebox("focus",kind,BaseUI.surface(Color.TRANSPARENT,VIOLET,2))
	for kind in ["Button","OptionButton"]:
		skin.set_stylebox("disabled",kind,BaseUI.surface(PANEL,LINE.darkened(0.35),2))
	skin.set_stylebox("panel","PanelContainer",panel())
	skin.set_stylebox("panel","Panel",panel())
	skin.set_stylebox("background","ProgressBar",BaseUI.surface(ALT,LINE,2))
	skin.set_stylebox("fill","ProgressBar",BaseUI.surface(CYAN,CYAN,2))
	skin.set_stylebox("panel","TabContainer",panel())
	skin.set_stylebox("tab_selected","TabContainer",BaseUI.surface(Color("#183947"),CYAN,2))
	skin.set_stylebox("tab_unselected","TabContainer",BaseUI.surface(ALT,LINE,2))
	skin.set_stylebox("tab_hovered","TabContainer",BaseUI.surface(ALT,VIOLET,2))
	skin.set_stylebox("separator","HSeparator",BaseUI.surface(LINE,LINE,0))
	skin.set_stylebox("separator","VSeparator",BaseUI.surface(LINE,LINE,0))
	skin.set_stylebox("normal","LineEdit",BaseUI.surface(BG,LINE,2))
	skin.set_stylebox("focus","LineEdit",BaseUI.surface(BG,CYAN,2))
	skin.set_stylebox("panel","ItemList",BaseUI.surface(BG,LINE,2))
	skin.set_stylebox("selected","ItemList",BaseUI.surface(Color("#183947"),CYAN.darkened(0.25),2))
	skin.set_stylebox("selected_focus","ItemList",BaseUI.surface(Color("#183947"),CYAN,2))
	skin.set_stylebox("panel","PopupMenu",panel(VIOLET))
	skin.set_stylebox("hover","PopupMenu",BaseUI.surface(Color("#183947"),CYAN,2))
	for kind in ["HScrollBar","VScrollBar"]:
		skin.set_stylebox("scroll",kind,BaseUI.surface(BG,LINE.darkened(0.4),2))
		skin.set_stylebox("grabber",kind,BaseUI.surface(LINE,LINE,2))
		skin.set_stylebox("grabber_highlight",kind,BaseUI.surface(CYAN.darkened(0.42),CYAN,2))
		skin.set_stylebox("grabber_pressed",kind,BaseUI.surface(CYAN.darkened(0.25),CYAN,2))
	BaseUI.apply_control_skin(skin, BG, ALT, LINE, CYAN, WHITE, MUTED)
	_editorial_theme = skin
	return _editorial_theme

static var _profile_icon: Texture2D

static func profile_icon() -> Texture2D:
	if _profile_icon == null:
		var image := Image.new()
		if image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 24 24"><g fill="none" stroke="#d6e8f6" stroke-width="1.7" stroke-linecap="round"><circle cx="12" cy="7" r="4"/><path d="M4 21V18Q4 13 12 13T20 18V21Z"/></g></svg>') == OK:
			_profile_icon = ImageTexture.create_from_image(image)
	return _profile_icon


static var _header_texture: Texture2D
static var _header_checked := false

static func header_texture() -> Texture2D:
	if _header_checked:
		return _header_texture
	_header_checked = true
	var path := "res://assets/cyber_header.svg"
	if ResourceLoader.exists(path,"Texture2D"):
		_header_texture = ResourceLoader.load(path,"Texture2D") as Texture2D
	elif FileAccess.file_exists(path):
		var source := FileAccess.get_file_as_string(path)
		var image := Image.new()
		if not source.is_empty() and image.load_svg_from_string(source) == OK:
			_header_texture = ImageTexture.create_from_image(image)
	return _header_texture
