extends RefCounted

const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const ClubNames = preload("res://scripts/game_data.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const DisclosureMemory = preload("res://scripts/identity_disclosure_memory.gd")
const LinkIdentity = preload("res://scripts/identity_link.gd")
const Occupations = preload("res://scripts/link_occupations.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const World = preload("res://scripts/faceit_world.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Sessions = preload("res://scripts/party_sessions.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Contract = preload("res://scripts/career_contract_data.gd")
const Channels = preload("res://scripts/link_channel_store.gd")
const LinkVisuals = preload("res://scripts/link_visuals.gd")
const Studio = preload("res://scripts/studio_art.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const RoleUI = preload("res://scripts/role_choice.gd")
const CareerMail = preload("res://scripts/player_mail.gd")
const Desk = preload("res://scripts/link_workspace_ui.gd")
const PURPLE := Color("#a890ff")
const CYAN := Color("#56dce2")
const RED := Color("#ee718b")
const MUTED := Color("#a3aec5")
const INK := Color("#e9edf7")

static func loc(_ui, ru: String, _en: String) -> String:
	return ru

static func style(bg: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.content_margin_left=12
	s.content_margin_right=12
	s.content_margin_top=9
	s.content_margin_bottom=9
	return s

static func label(parent: Control, value: String, size: int=14, color: Color=INK, bold: bool=false) -> Label:
	var l := Label.new()
	l.text=value
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",size)
	if size>=16 or bold: l.add_theme_font_override("font",heading_font(parent.get_theme_default_font()))
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

static var _heading: FontVariation

static func heading_font(base: Font = null) -> FontVariation:
	if base==null: base=ThemeDB.fallback_font
	if _heading==null or _heading.base_font!=base:
		_heading=FontVariation.new()
		_heading.base_font=base
		_heading.variation_embolden=0.55
	return _heading

static func chip(parent: Control, value: String, tint: Color=MUTED) -> void:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var box := style(tint.darkened(0.86),tint.darkened(0.60))
	box.content_margin_left=8
	box.content_margin_right=8
	box.content_margin_top=3
	box.content_margin_bottom=3
	box.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel",box)
	parent.add_child(frame)
	label(frame,value,12,tint).autowrap_mode=TextServer.AUTOWRAP_OFF

static func divider(parent: Control) -> void:
	var sep := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color=Color("#2b2e3b")
	line.thickness=1
	sep.add_theme_stylebox_override("separator",line)
	sep.add_theme_constant_override("separation",10)
	parent.add_child(sep)

static func input_style(control: Control) -> void:
	control.custom_minimum_size.y=38
	control.add_theme_font_size_override("font_size",14)
	control.add_theme_stylebox_override("normal",style(Color("#191c28"),Color("#343847")))
	control.add_theme_stylebox_override("focus",style(Color("#1b1f2c"),PURPLE))

static func role_color(role: String) -> Color:
	match role.to_upper():
		"AWP", "AWPER": return PURPLE
		"IGL": return CYAN
		"SUPPORT": return Color("#9dcc9a")
		"ENTRY": return Color("#efad89")
		_: return Color("#d9c17b")

static func slots(parent: Control, count: int, accent: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	parent.add_child(row)
	for i in range(Rules.MAX_PARTY_SIZE):
		var slot := Panel.new()
		slot.custom_minimum_size=Vector2(12,7)
		var tone := accent if i<count else Color("#353847")
		var skin := StyleBoxFlat.new()
		skin.bg_color=tone
		skin.set_corner_radius_all(3)
		slot.add_theme_stylebox_override("panel",skin)
		row.add_child(slot)
	label(row,"%d/%d"%[count,Rules.MAX_PARTY_SIZE],12,MUTED)

static func panel(parent: Control, bg: Color=Color("#121722"), ratio: float=1.0) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio=ratio
	if parent is BoxContainer and not parent.vertical: p.size_flags_vertical=Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel",style(bg,Color("#2b3345")))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	p.add_child(v)
	return v

static func button(ui, parent: Control, value: String, action: Callable, accent: Color, active: bool=false) -> Button:
	var b: Button=ui._button(value,action,false)
	b.custom_minimum_size.y=36
	b.add_theme_font_size_override("font_size",14)
	if parent is HBoxContainer: b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_stylebox_override("normal",style(accent.darkened(0.64) if active else Color("#1a1d29"),accent.darkened(0.28) if active else Color("#303443")))
	b.add_theme_stylebox_override("hover",style(accent.darkened(0.48) if active else Color("#272b3b"),accent))
	var pressed := style(accent.darkened(0.55),accent)
	b.add_theme_stylebox_override("pressed",pressed)
	b.add_theme_stylebox_override("hover_pressed",pressed)
	b.add_theme_stylebox_override("disabled",style(Color("#181a24"),Color("#292d3b")))
	b.add_theme_stylebox_override("focus",style(Color(0,0,0,0),accent))
	b.add_theme_color_override("font_color",INK)
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",INK)
	b.add_theme_color_override("font_hover_pressed_color",INK)
	b.add_theme_color_override("font_focus_color",INK)
	b.add_theme_color_override("font_disabled_color",MUTED.darkened(0.15))
	b.disabled=ui.match_busy or ui.activity_busy or ui.planner_running
	parent.add_child(b)
	return b

# BoxContainer supports changing orientation without recreating its children.
# React to the actual scroll viewport, not a stale construction-time width.
static func _responsive_columns(ui,parent: Control,width_threshold: float,gap: int) -> BoxContainer:
	var box := BoxContainer.new()
	box.vertical=ui.page_scroll.size.x<width_threshold
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	var viewport := ui.page_scroll as ScrollContainer
	var update := func():
		if not is_instance_valid(box) or box.is_queued_for_deletion() or not is_instance_valid(viewport): return
		var vertical := viewport.size.x<width_threshold
		if box.vertical!=vertical: box.vertical=vertical
	viewport.resized.connect(update)
	box.tree_exiting.connect(func():
		if is_instance_valid(viewport) and viewport.resized.is_connected(update): viewport.resized.disconnect(update),CONNECT_ONE_SHOT)
	return box

static func columns(ui, parent: Control) -> BoxContainer:
	return _responsive_columns(ui,parent,1180.0,10)

# Width is measured against the containing card, not the grid itself.
static func _responsive_grid(parent: Control,grid: GridContainer,wide: int,narrow: int,threshold: float) -> void:
	var update := func():
		if not is_instance_valid(grid) or grid.is_queued_for_deletion(): return
		var desired := wide if parent.size.x>=threshold else narrow
		if grid.columns!=desired: grid.columns=desired
	parent.resized.connect(update)
	update.call_deferred()

# LINK connections stay private until the owner explicitly publishes them.
# Store the UID marker on the existing owned inventory row. Sale/deletion
# removes that row; Trade._put creates a new row without this marker.
const LINK_ACCENTS := [Color("#ac92ff"),Color("#55e0da"),Color("#f5a46f"),Color("#ed8ebf"),Color("#79b5e8"),Color("#90d399"),Color("#efc36c"),Color("#c1cbd9")]
const LINK_COVER_COUNT := 6
const LINK_MOTIF_COUNT := 5
const LINK_BANNER_CACHE_LIMIT := 24

static var _identity_banners: Dictionary={}

static func public_identity_name(person: Dictionary) -> String:
	return LinkIdentity.npc_name(person)

static func _profile_split(ui,parent: Control,first_ratio: float=1.0) -> Array:
	var row:=_responsive_columns(ui,parent,1320.0,12)
	var left:=Desk.v(row,12)
	left.size_flags_stretch_ratio=first_ratio
	return [left,Desk.v(row,12)]

# All summaries are read-only views of already recorded mode-specific data.
# Public activity is a bounded projection, not a second persistent event log.
# Dates are real game days; events on the same day have no invented time.
# Public comparison uses one explicit current account per side; independent
# modes remain keyed by person ID. No combined score or hidden skill data.
# Distinct vector emblems are cached by kind, never by player or account.
static var _achievement_icons: Dictionary={}

# The very same component is used in the interactive Godot prototype.
const PartyFinderView = preload("res://scripts/faceit_party_finder_view.gd")
const CaptainLFGUI = preload("res://scripts/faceit_party_recruitment_ui.gd")
const PartyFinderBadge = preload("res://scripts/faceit_level_badge.gd")
