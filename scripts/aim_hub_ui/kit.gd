extends RefCounted

const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
const ViewportFit = preload("res://scripts/ui_viewport_fit.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const UISizes = preload("res://scripts/interface_ui.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const SharedSkin = preload("res://scripts/interface_ui.gd")
const World = preload("res://scripts/faceit_world.gd")
const FaceitAccounts = preload("res://scripts/faceit_accounts.gd")
const FaceitBadge = preload("res://scripts/faceit_level_badge.gd")
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Assets = preload("res://scripts/visual_assets.gd")
const LiveDuelView = preload("res://scripts/aim_live_duel_view.gd")
const TYPE = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const BRAND = preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
const BG := Color("#090e19")
const PANEL := Color("#111b2b")
const ALT := Color("#1b2a40")
const LINE := Color("#30435e")
const ORANGE := Color("#ff993d")
const WHITE := Color("#f2f6fc")
const MUTED := Color("#b1c2db")
const GREEN := Color("#4cdba9")
const RED := Color("#ff7b83")
const VIOLET := Color("#b39aff")
const GOLD := Color("#ffd27a")
const ACTIVE := Color("#33261f")
const INPUT := Color("#101a28")
const SKY := Color("#79c8ff")
const MonthlyUI = preload("res://scripts/aim_monthly_ui.gd")
const ProfileDates = preload("res://scripts/career_dates.gd")
const TABS := ["DUELS", "CUPS", "HISTORY", "LADDER", "MONTHLY", "PROFILES"]
const FILTERS := ["ALL", "RIFLE", "PISTOL", "AWP"]

static var _theme: Theme

static func _localized(_ui, _en: String, ru: String) -> String:
	return ru

static func surface(fill: Color, edge: Color = LINE, pad: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = SharedSkin.surface_tint(fill)
	s.border_color = SharedSkin.surface_tint(edge)
	s.set_border_width_all(1)
	s.set_corner_radius_all(9)
	s.anti_aliasing = true
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s

static func _flat(fill: Color, radius: int = 8, x: int = 0, y: int = 0) -> StyleBoxFlat:
	var skin := surface(fill,Color.TRANSPARENT,0)
	skin.set_border_width_all(0)
	skin.set_corner_radius_all(radius)
	skin.content_margin_left = x
	skin.content_margin_right = x
	skin.content_margin_top = y
	skin.content_margin_bottom = y
	return skin

static func platform_theme() -> Theme:
	if _theme != null: return _theme
	var t := Theme.new()
	t.default_font = TYPE
	t.default_font_size = UISizes.FONT_BODY
	t.set_color("font_color","Label",WHITE)
	for kind in ["Button","OptionButton"]:
		t.set_color("font_color",kind,WHITE)
		t.set_color("font_hover_color",kind,WHITE)
		t.set_color("font_disabled_color",kind,MUTED)
		t.set_stylebox("normal",kind,surface(ALT,LINE,7))
		t.set_stylebox("hover",kind,surface(Color("#21334a"),Color("#3e5874"),7))
		t.set_stylebox("pressed",kind,surface(ACTIVE,ORANGE,7))
		t.set_stylebox("disabled",kind,surface(PANEL,LINE,7))
	t.set_stylebox("panel","PanelContainer",surface(PANEL))
	SharedSkin.apply_control_skin(t,BG,ALT,LINE,ORANGE,WHITE,MUTED)
	t.set_stylebox("background","ProgressBar",_flat(LINE,3))
	t.set_stylebox("fill","ProgressBar",_flat(ORANGE,3))
	t.set_stylebox("panel","TabContainer",_flat(Color.TRANSPARENT,0,0,6))
	for kind in ["TabBar","TabContainer"]:
		t.set_stylebox("tab_selected",kind,_flat(ACTIVE,7,16,8))
		t.set_stylebox("tab_unselected",kind,_flat(Color.TRANSPARENT,7,16,8))
		t.set_stylebox("tab_hovered",kind,_flat(ALT,7,16,8))
		t.set_color("font_selected_color",kind,ORANGE)
		t.set_color("font_unselected_color",kind,MUTED)
		t.set_color("font_hovered_color",kind,WHITE)
		t.set_constant("h_separation",kind,6)
		t.set_font("font",kind,BOLD)
		t.set_font_size("font_size",kind,UISizes.TextReadability.CONTROL_TEXT)
	_theme = t
	return t

static func label(value: String, font_size: int = 14, color: Color = WHITE, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size",UISizes.compact_font(font_size))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.tooltip_text=value
	return l

static func strong_label(value: String, font_size: int = 18, tint: Color = WHITE, wrap: bool = false) -> Label:
	var l := label(value,font_size,tint,wrap)
	l.add_theme_font_override("font",BOLD)
	return l

static func fixed_label(value: String, font_size: int, tint: Color = WHITE, minimum: float = 0.0) -> Label:
	var l := strong_label(value,font_size,tint)
	l.clip_text = false
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.custom_minimum_size.x = minimum
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func column(parent: Control, gap: int = 8) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", gap)
	parent.add_child(c)
	return c

static func row(parent: Control, gap: int = 8) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_constant_override("separation", gap)
	parent.add_child(r)
	return r

static func panel(parent: Control, title: String = "", edge: Color = LINE, fill: Color = PANEL, pad: int = 10) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel",surface(fill,edge,pad))
	parent.add_child(p)
	var c := column(p,8)
	if not title.is_empty():
		c.add_child(strong_label(title,18,WHITE,true))
	return c

static func action(parent: Control, title: String, callback: Callable, primary: bool = false, selected: bool = false, height: int = UISizes.BUTTON_HEIGHT) -> Button:
	var b := Button.new()
	b.text = title
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.tooltip_text = title
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var normal := _flat(ORANGE) if primary else surface(ACTIVE if selected else ALT,ORANGE if selected else LINE,5)
	var hover := _flat(Color("#ffb061")) if primary else surface(Color("#23384e"),Color("#416080"),5)
	var pressed := _flat(Color("#ec852d")) if primary else surface(ACTIVE,ORANGE,5)
	var focus := surface(Color.TRANSPARENT,ORANGE,0)
	focus.set_border_width_all(2)
	b.begin_bulk_theme_override()
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",hover)
	b.add_theme_stylebox_override("pressed",pressed)
	b.add_theme_stylebox_override("hover_pressed",pressed)
	b.add_theme_stylebox_override("disabled",_flat(ALT,8,5,5))
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_font_override("font",BOLD if primary or selected else TYPE)
	b.add_theme_font_size_override("font_size",UISizes.TextReadability.CONTROL_TEXT+2 if primary else UISizes.TextReadability.CONTROL_TEXT)
	b.add_theme_color_override("font_color",BG if primary else (ORANGE if selected else WHITE))
	for state in ["font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,BG if primary else WHITE)
	b.add_theme_color_override("font_disabled_color",Color("#8094ae"))
	b.end_bulk_theme_override()
	if callback.is_valid(): b.pressed.connect(callback)
	parent.add_child(b)
	return b

# Common tab treatment, including the development workspace outside the arena.
static func style_tab(button: Button, selected: bool) -> void:
	button.begin_bulk_theme_override()
	var normal := _flat(ACTIVE if selected else Color.TRANSPARENT,7,12,4)
	if selected:
		normal.border_color = ORANGE
		normal.border_width_bottom = 2
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",_flat(Color("#233549"),7,12,4))
	button.add_theme_stylebox_override("pressed",_flat(ACTIVE,7,12,4))
	button.add_theme_stylebox_override("disabled",_flat(ACTIVE if selected else Color.TRANSPARENT,7,12,4))
	button.add_theme_font_override("font",BOLD)
	button.add_theme_font_size_override("font_size",UISizes.TextReadability.CONTROL_TEXT)
	button.add_theme_constant_override("h_separation",9)
	button.add_theme_color_override("font_color",ORANGE if selected else Color("#bdcce0"))
	button.add_theme_color_override("font_pressed_color",ORANGE)
	button.add_theme_color_override("font_focus_color",ORANGE if selected else WHITE)
	button.add_theme_color_override("icon_normal_color",Color("#ffbc60") if selected else Color.WHITE)
	button.add_theme_color_override("icon_hover_color",Color.WHITE)
	button.end_bulk_theme_override()

static func metric(parent: Control, caption: String, value: String, tint: Color = WHITE) -> void:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if parent is FlowContainer: frame.custom_minimum_size.x = 130
	var face := _flat(ALT,6,12,8)
	face.border_width_left = 3
	face.border_color = SKY if tint==WHITE else tint
	frame.add_theme_stylebox_override("panel",face)
	parent.add_child(frame)
	var c := column(frame,2)
	c.add_child(label(caption,14,MUTED,true))
	c.add_child(strong_label(value,23,tint))

static func meter(parent: Control, value: float, maximum: float = 100.0, height: int = 6) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = maxf(1.0, maximum)
	bar.value = clampf(value, 0.0, bar.max_value)
	bar.custom_minimum_size.y = height
	bar.show_percentage = false
	parent.add_child(bar)
	return bar

static func line(parent: Control, left: String, right: String, tint: Color = WHITE) -> void:
	var r := row(parent, 5)
	var a := label(left, 13, MUTED, true)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(a)
	var b := label(right, 13, tint, true)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(b)

static func heading(parent: Control, title: String, subtitle: String, _glyph: String = "TARGET") -> void:
	var copy := column(parent,3)
	copy.add_child(strong_label(title,28,WHITE,true))
	if not subtitle.is_empty(): copy.add_child(label(subtitle,15,MUTED,true))

static func avatar(parent: Control, ui, id: String, size_value: int = UISizes.LIST_AVATAR) -> void:
	parent.add_child(Assets.view(Assets.account_avatar(ui.career, id), Vector2(size_value, size_value)))

static func name_for(ui, id: String) -> String:
	if id == "you":
		return str(ui.career.get("player_name", "PLAYER"))
	if id.is_empty():
		return "—"
	var p := World.profile(ui.career, id)
	return str(p.get("name", id))

static func profile_link(ui,parent: Control,id: String,caption: String,font_size: int = 13,tint: Color = WHITE) -> Button:
	var link: Button = ui._nickname_button(id,caption,font_size,tint)
	parent.add_child(link)
	return link

# AIM uses player identities, not FACEIT aliases. Index live contracts once
# per board redraw, never while ranking or in a saved monthly snapshot.
static func ladder_context(career: Dictionary) -> Dictionary:
	return ClubBadge.ui_context(career,false)

static func _ladder_player(career: Dictionary,id: String) -> Dictionary:
	if id=="you": return career
	if id.is_empty() or id.begins_with("npc_alt_"): return {}
	var person := FaceitAccounts.owner(career,id)
	if str(person.get("id",""))!=id or bool(person.get("is_alias",false)): return {}
	if person.has("retired_day") or bool(person.get("retired",false)): return {}
	return person

static func _ladder_team(ui,id: String,person: Dictionary,context: Dictionary) -> String:
	var tag := ClubBadge.current(ui,id,true,context)
	if not tag.is_empty(): return ClubBadge.title(tag)
	# Read the actual amateur side, not a draft, invitation or former lineup.
	var pro: Dictionary = ui.career.get("pro_career",{})
	var team: Dictionary = pro.get("amateur",{})
	if pro.get("contract",{}).is_empty() and not team.is_empty() and not bool(team.get("archived",false)):
		if id=="you" or id in team.get("roster",[]):
			return str(team.get("name","")).strip_edges()
	if id=="you": return ""
	var mix_id := str(person.get("career_life",{}).get("mix",""))
	if mix_id.is_empty(): return ""
	var mix: Dictionary = ui.career.get("living_world",{}).get("mixes",{}).get(mix_id,{})
	return str(mix.get("name","")).strip_edges() if id in mix.get("roster",[]) else ""

static func ladder_identity(ui,parent: Control,id: String,caption: String,font_size: int,tint: Color,context: Dictionary,detail: String = "",badge_size: float = 32.0) -> Button:
	var person := _ladder_player(ui.career,id)
	var team := ""
	if not person.is_empty():
		var elo := _primary_faceit_elo(ui.career,id)
		if elo>=100:
			var badge := FaceitBadge.make(elo,ui.ui_language=="ru",badge_size,0,FaceitBadge.COMPACT_MATCH_SIZE)
			badge.tooltip_text = "FACEIT · основной аккаунт\n" + badge.tooltip_text
			parent.add_child(badge)
		team = _ladder_team(ui,id,person,context)
	var copy := column(parent,0)
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nick := profile_link(ui,copy,id,caption,font_size,tint)
	nick.add_theme_font_override("font",BOLD)
	if not team.is_empty():
		nick.tooltip_text += "\nКоманда: " + team
		detail += ("   ·   " if not detail.is_empty() else "") + team
	if not detail.is_empty():
		var sub := label(detail,15 if font_size>=18 else 14,MUTED if team.is_empty() else SKY)
		sub.mouse_filter = Control.MOUSE_FILTER_PASS
		copy.add_child(sub)
	return nick

static func profile_line(ui,parent: Control,title: String,id: String,tint: Color = WHITE) -> void:
	var r := row(parent,5)
	var key := label(title,13,MUTED,true)
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(key)
	profile_link(ui,r,id,name_for(ui,id),13,tint)

# A compact real-result ribbon; no new state or simulation work.
static func result_ribbon(parent: Control,wins: int,losses: int,height: int=5) -> void:
	var track := row(parent,2)
	track.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for i in range(2):
		var count: int = wins if i==0 else losses
		if count<=0: continue
		var segment := ColorRect.new()
		segment.color = GREEN if i==0 else RED
		segment.custom_minimum_size.y=height
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.size_flags_stretch_ratio=float(count)
		segment.mouse_filter=Control.MOUSE_FILTER_IGNORE
		track.add_child(segment)
	if wins+losses<=0:
		var empty := ColorRect.new()
		empty.color=LINE
		empty.custom_minimum_size.y=height
		empty.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		empty.mouse_filter=Control.MOUSE_FILTER_IGNORE
		track.add_child(empty)

static func winrate(wins: int, count: int) -> String:
	return "%.1f%%" % (100.0 * float(wins) / count) if count > 0 else "—"

# Include only rendered evidence, not the underlying full round histories.
static func _primary_faceit_elo(career: Dictionary,id: String) -> int:
	if id.is_empty() or id.begins_with("npc_alt_"): return -1
	if id=="you": return int(FaceitAccounts.value(career,"main","elo",-1))
	var person := FaceitAccounts.owner(career,id)
	if person.is_empty() or bool(person.get("faceit_no_account",false)): return -1
	return int(person.get("elo",-1))

static func _cup_stamp(stamp: int) -> String:
	return Calendar.date_text(floori(float(stamp)/1440.0)+1)+" "+Calendar.clock_text(stamp%1440)

static func cell(parent: Control, value: String, width: float, tint: Color = WHITE, expand: bool = false) -> Label:
	var l := label(value,13,tint)
	l.custom_minimum_size.x = width
	if not expand: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l
