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
	if callback.is_valid(): b.pressed.connect(callback)
	parent.add_child(b)
	return b

# Common tab treatment, including the development workspace outside the arena.
static func style_tab(button: Button, selected: bool) -> void:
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

static func _tab_name(ui, tab: String) -> String:
	match tab:
		"DUELS": return "Дуэли"
		"CUPS": return "Кубки"
		"HISTORY": return "История"
		"MONTHLY": return "Ладдер месяца"
		"PROFILES": return "Профили"
		_: return "Ладдер"

# Keep dense secondary content on a separate local tab instead of below
# the primary matchmaking/cup actions. Hidden tabs never define min size.
static func subviews(ui,parent: Control,key: String,titles: Array) -> Array:
	var tabs := TabContainer.new()
	tabs.name = key+"Views"
	tabs.use_hidden_tabs_for_min_size = false
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(tabs)
	var views: Array = []
	for i in range(titles.size()):
		var view := VBoxContainer.new()
		view.add_theme_constant_override("separation",6)
		tabs.add_child(view)
		tabs.set_tab_title(i,str(titles[i]))
		views.append(view)
	tabs.current_tab = clampi(int(ui.get_meta(key,0)),0,views.size()-1)
	tabs.tab_changed.connect(func(index: int): ui.set_meta(key,index))
	return views

class ArenaMark extends Control:
	var ink := Color("#ff922f")
	var glyph := "TARGET"
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var center := size*0.5
		var radius := minf(size.x,size.y)*0.34
		if radius<=0.0: return
		if glyph=="CHART":
			var origin := center+Vector2(-radius*0.9,radius*0.8)
			draw_line(origin,origin+Vector2(0,-radius*1.65),Color(ink,0.6),1.5,true)
			draw_line(origin,origin+Vector2(radius*1.8,0),Color(ink,0.6),1.5,true)
			for i in range(3):
				var height := radius*(0.62+0.43*i)
				var rect := Rect2(origin+Vector2(radius*(0.2+0.54*i),-height),Vector2(radius*0.36,height))
				draw_rect(rect,Color(ink,0.24))
				draw_rect(rect,ink,false,1.3,true)
			return
		if glyph=="HISTORY":
			draw_arc(center,radius,0,TAU,48,ink,2.0,true)
			draw_arc(center,radius*1.21,-PI*0.3,PI*1.15,32,Color(ink,0.3),1.0,true)
			draw_line(center,center+Vector2(0,-radius*0.58),ink,2.0,true)
			draw_line(center,center+Vector2(radius*0.46,radius*0.18),ink,2.0,true)
			draw_circle(center,2.0,ink)
			return
		if glyph=="CUP":
			var rim := center+Vector2(0,-radius*0.72)
			var bowl := PackedVector2Array([rim+Vector2(-radius*0.58,0),rim+Vector2(radius*0.58,0),center+Vector2(radius*0.40,radius*0.30),center+Vector2(0,radius*0.56),center+Vector2(-radius*0.40,radius*0.30)])
			draw_colored_polygon(bowl,Color(ink,0.22))
			draw_polyline(PackedVector2Array([bowl[0],bowl[1],bowl[2],bowl[3],bowl[4],bowl[0]]),ink,1.8,true)
			draw_arc(rim+Vector2(-radius*0.63,radius*0.39),radius*0.37,PI*0.5,PI*1.5,24,ink,1.8,true)
			draw_arc(rim+Vector2(radius*0.63,radius*0.39),radius*0.37,-PI*0.5,PI*0.5,24,ink,1.8,true)
			draw_line(bowl[3],center+Vector2(0,radius*0.94),ink,2.0,true)
			draw_line(center+Vector2(-radius*0.48,radius*0.94),center+Vector2(radius*0.48,radius*0.94),ink,2.0,true)
			return
		if glyph=="CASH":
			for i in range(3):
				var c := center+Vector2((i-1)*radius*0.65,(1-i)*radius*0.35)
				draw_circle(c,radius*0.62,Color("#25203c"))
				draw_arc(c,radius*0.62,0,TAU,48,ink,2,true)
				draw_arc(c-Vector2(0,radius*0.12),radius*0.20,0.0,PI*1.5,20,ink,1.8,true)
				draw_arc(c+Vector2(0,radius*0.12),radius*0.20,PI,PI*2.5,20,ink,1.8,true)
				draw_line(c-Vector2(0,radius*0.39),c+Vector2(0,radius*0.39),ink,1.7,true)
			return
		for i in range(3):
			draw_arc(center,radius*(0.62+0.20*i),0,TAU,64,Color(ink,0.16+0.18*i),1.5,true)
		for i in range(4):
			var d := Vector2.RIGHT.rotated(i*PI*0.5)
			draw_line(center+d*radius*0.74,center+d*radius*1.35,ink,2.4,true)
		draw_circle(center,3.0,ink)
		for i in range(3):
			var x := size.x*0.76+float(i)*7.0
			draw_line(Vector2(x,size.y*0.12),Vector2(x-12,size.y*0.36),Color(ink,0.3),1.0,true)

static func mark(parent: Control, extent: Vector2, tint: Color = ORANGE, glyph: String = "TARGET") -> void:
	var art := ArenaMark.new()
	art.custom_minimum_size = extent
	art.ink = tint
	art.glyph = glyph
	parent.add_child(art)

# Aim's native brand strip: static range markings, no background processing.
class HeroPattern extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x<1040.0 or size.y<12.0: return
		var center := Vector2(size.x*0.47,size.y*0.5)
		var radius := size.y*0.4
		var step := 20.0
		var columns := mini(19,floori(size.x*0.16/step))
		for x in range(-columns,columns+1):
			var strength := 1.0-absf(float(x)/columns)
			var pos := center+Vector2(x*step,0)
			var ink := Color(SKY,0.12*strength)
			draw_line(pos-Vector2(0,radius),pos+Vector2(0,radius),ink,1)
			draw_line(pos-Vector2(0,4),pos+Vector2(0,4),Color(SKY,0.4*strength),1)
		for y in [-1,0,1]:
			var pos := center+Vector2(0,y*step)
			draw_line(pos-Vector2(columns*step,0),pos+Vector2(columns*step,0),Color(SKY,0.10),1)
		for k in range(4):
			var a := PI*0.5*k
			var axis := Vector2.RIGHT.rotated(a)
			draw_arc(center,radius,a+0.12,a+PI/2.0-0.12,18,Color(ORANGE,0.38),1.2,true)
			draw_line(center+axis*radius*0.5,center+axis*radius*1.12,Color(ORANGE,0.68),1.8,true)
		draw_arc(center,radius*0.65,0,TAU,48,Color(ORANGE,0.25),1,true)
		draw_circle(center,2,Color(ORANGE,0.8),true,-1,true)

class ArenaBrand extends Control:
	func _draw() -> void:
		var center := Vector2(size.y,size.y)*0.5
		var radius := size.y*0.36
		for i in range(4):
			var angle := i*PI*0.5
			var axis := Vector2.RIGHT.rotated(angle)
			draw_arc(center,radius,angle+0.20,angle+PI*0.5-0.20,16,ORANGE,3.8,true)
			draw_line(center+axis*radius*0.53,center+axis*radius*1.26,ORANGE,2.4,true)
		draw_circle(center,radius*0.19,WHITE,true,-1,true)
		var px := int(size.y*0.91)
		var pos := Vector2(size.y+9,roundf((size.y+BRAND.get_ascent(px)-BRAND.get_descent(px))*0.5))
		draw_string(BRAND,pos,"AIM",HORIZONTAL_ALIGNMENT_LEFT,-1,px,WHITE)
		pos.x += BRAND.get_string_size("AIM ",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		draw_string(BRAND,pos,"HUB",HORIZONTAL_ALIGNMENT_LEFT,-1,px,ORANGE)

static func _divider(parent: Control, tall: bool = false) -> void:
	var divider := ColorRect.new()
	divider.color = LINE
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tall:
		divider.custom_minimum_size = Vector2(1,24)
		divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		divider.custom_minimum_size.y = 1
	parent.add_child(divider)

static func brand_bar(parent: Control, subtitle: String, compact: bool = false, dense: bool = false) -> HBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",_flat(PANEL,10,14 if dense else 16,5 if dense else 8))
	parent.add_child(frame)
	frame.add_child(HeroPattern.new())
	var hero := column(frame,0)
	hero.name = "AimHero"
	var bar := row(hero,12 if compact or dense else 16)
	var wordmark := ArenaBrand.new()
	wordmark.name = "AimHubLogo"
	if dense:
		bar.custom_minimum_size.y = 38 if compact else 42
		wordmark.custom_minimum_size = Vector2(134,34) if compact else Vector2(148,38)
	else:
		bar.custom_minimum_size.y = 40 if compact else 48
		wordmark.custom_minimum_size = Vector2(140,36) if compact else Vector2(169,44)
	wordmark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wordmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(wordmark)
	if not compact: _divider(bar,true)
	var section := label(subtitle if not compact else "",15,MUTED)
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(section)
	return bar

# Keep the arena alive while the player checks the draw: switching views
# must neither restart the current replay nor navigate away from AIM.
static func _live_cup(ui,page: Control,s: Dictionary) -> void:
	var hero := row(page,12)
	var arena := column(page,0)
	var tournament := column(page,0)
	tournament.hide()
	_live_duel(ui,arena,hero)
	var toggle := action(hero,"Сетка и участники  →",Callable(),false,false,42)
	toggle.name = "AimCupSwitchView"
	toggle.toggle_mode = true
	toggle.custom_minimum_size.x = 212
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toggle.tooltip_text = "Открыть турнир. Дуэль продолжится без паузы."
	toggle.toggled.connect(func(show_draw: bool) -> void:
		arena.visible = not show_draw
		tournament.visible = show_draw
		toggle.text = "←  Вернуться к дуэли" if show_draw else "Сетка и участники  →"
		toggle.tooltip_text = "Показать арену" if show_draw else "Открыть турнир. Дуэль продолжится без паузы.")
	_cups(ui,tournament,s)

static func _live_cup_title(ui) -> String:
	# Use the pre-map snapshot, not the next stage or a projected winner.
	var cup: Dictionary = ui.get_meta("aim_display_cup",{})
	var title := "Кубковая дуэль"
	for event in ui.career.get("aim_hub",{}).get("daily_cups",[]):
		if str(event["id"])==str(cup.get("id",ui.aim_cup_id)):
			title = _cup_title(ui,_cup_class_fund(event))
			break
	if int(cup.get("capacity",0))>=2:
		var rounds := _round_captions(ui,int(cup["capacity"]))
		var stage := int(cup.get("stage",-1))
		if stage>=0 and stage<rounds.size(): title += "   ·   "+str(rounds[stage])
	return title

static func _live_duel(ui,parent: Control,cup_hero: HBoxContainer=null) -> void:
	var session: Dictionary = ui.aim_live_session
	var mode := str(session.get("mode","RIFLE"))
	var compact := UISizes.workspace_size(ui).x<1100
	var cup := is_instance_valid(cup_hero)
	var live := panel(parent,"",LINE,PANEL,12 if cup else 16)
	live.name = "AimLive"
	live.add_theme_constant_override("separation",10 if cup else 14)
	var hero := cup_hero if cup else row(live,12)
	mark(hero,Vector2(42,42),ORANGE)
	var title := column(hero,2)
	var kind := str({"RANKED":"Рейтинговая","CUP":"Кубковая","CHALLENGE":"Товарищеская","MONEY":"Денежная"}.get(session.get("type",""),"Текущая"))
	title.add_child(strong_label(_live_cup_title(ui) if cup else kind+" дуэль",22))
	title.add_child(label("%s   ·   %s"%[mode,str(session.get("map","Арена"))],16,MUTED))
	var opponent := strong_label("Соперник   ·   "+str(session.get("opponent_name","Соперник")),18)
	opponent.name = "AimLiveOpponent"
	opponent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opponent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hero.add_child(opponent)
	var combat := LiveDuelView.new() as Control
	combat.name = "AimLiveCombat"
	combat.connect("result_visible",func() -> void: refresh_live_duel(ui))
	combat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	combat.call("configure",Assets.aim_arena_art(mode),str(session.get("player_name","Игрок")),str(session.get("opponent_name","Соперник")),mode,str(session.get("map","")))
	# The cup arena owns the remaining viewport, after the real browser,
	# toolbar and timeline heights. Fit the hall, players and HUD together.
	var stage := Control.new()
	if cup:
		ViewportFit.attach(ui,live.get_parent() as Control)
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.custom_minimum_size.y = 214.0
	else:
		var space := UISizes.workspace_size(ui)
		var arena_height := clampf(minf(space.y-326.0,space.x*0.304),214.0,638.0)
		var flat_height := clampf(minf(space.y-500.0,space.x*0.2),214.0,428.0)
		stage.custom_minimum_size.y = arena_height
		combat.connect("flat_mode_changed", func(flat: bool) -> void:
			stage.custom_minimum_size.y = flat_height if flat else arena_height)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	live.add_child(stage)
	stage.add_child(combat)
	stage.resized.connect(func():
		var view := stage.size
		if cup:
			var aspect := LiveDuelView.ArenaStage.DESIGN_ASPECT
			view.x = minf(view.x,view.y*aspect)
			view.y = view.x/aspect
			combat.position = (stage.size-view)*0.5
		var factor := maxf(1.0,minf(view.y/214.0,view.x/960.0))
		combat.size = view/factor
		combat.scale = Vector2.ONE*factor)
	# Keep references local to this specific replay, including after a resize.
	var hud := {"combat":combat}
	var state := row(live,8)
	for item in [["AimLiveStatus",ORANGE,HORIZONTAL_ALIGNMENT_LEFT],["AimLiveRound",WHITE,HORIZONTAL_ALIGNMENT_CENTER],["AimLiveTime",MUTED,HORIZONTAL_ALIGNMENT_RIGHT]]:
		var field := strong_label("",16,item[1])
		field.name = item[0]
		field.horizontal_alignment = item[2]
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		state.add_child(field)
		hud[item[0]]=field
	var progress := meter(live,0.0,100.0,6)
	progress.name = "AimLiveProgress"
	var timeline := GridContainer.new()
	timeline.name = "AimLiveTimeline"
	timeline.columns = 13 if compact else 25
	timeline.add_theme_constant_override("h_separation",5)
	timeline.add_theme_constant_override("v_separation",5)
	for i in 25:
		var tile := PanelContainer.new()
		tile.name = "AimLiveRound%d"%i
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size.y = 40
		var number := strong_label("",15,MUTED)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tile.add_child(number)
		timeline.add_child(tile)
	live.add_child(timeline)
	hud["progress"]=progress
	hud["timeline"]=timeline
	hud["skins"]=[_flat(PANEL.lerp(GREEN,0.14),6),_flat(PANEL.lerp(RED,0.14),6),_flat(ALT,6)]
	live.set_meta("aim_hud",hud)
	live.add_child(label("%d мин разминка   ·   %d мин на раунд   ·   перерыв после 12-го раунда"%[Calendar.AIM_WARMUP_MINUTES,Calendar.AIM_ROUND_MINUTES],15,MUTED,true))
	refresh_live_duel(ui)

static func refresh_live_duel(ui) -> void:
	if not is_instance_valid(ui.page_container): return
	var live: Control = ui.page_container.find_child("AimLive",true,false) as Control
	if not is_instance_valid(live): return
	var session: Dictionary = ui.aim_live_session
	if session.is_empty(): return
	var score: Array = session.get("score",[0,0])
	var rounds: Array = session.get("rounds",[])
	var phase := str(session.get("phase","WARMUP"))
	var current := int(session.get("current_round",0))
	var elapsed := int(session.get("elapsed_minutes",0))
	var total := int(session.get("duration_minutes",Calendar.AIM_MAX_MINUTES))
	var hud: Dictionary=live.get_meta("aim_hud",{})
	if hud.is_empty(): return
	var combat := hud["combat"] as Control
	if is_instance_valid(combat):
		combat.call("set_score",score)
		var last_event: Variant = session.get("last_event",{})
		if last_event is Dictionary and not last_event.is_empty():
			combat.call("play_event",last_event,phase in ["HALFTIME","FINISHED"])
		# The stored result is final before the camera starts. Do not spoil
		# the replay in the score strip, status, tooltip or round timeline.
		if combat.call("round_pending") and not rounds.is_empty():
			score = combat.call("visible_score")
			rounds = rounds.slice(0,rounds.size()-1)
	var status: Label = hud["AimLiveStatus"] as Label
	if is_instance_valid(status):
		match phase:
			"WARMUP": status.text = "РАЗМИНКА  ·  10 МИН"
			"HALFTIME": status.text = "ПЕРЕРЫВ  ·  ПОСЛЕ 12 РАУНДОВ"
			"FINISHED": status.text = "МАТЧ ЗАВЕРШЁН"
			_:
				# Same left/right order as the player panels after the break.
				var first := 1 if current>12 else 0
				status.text = "В ЭФИРЕ   ·   %d : %d"%[int(score[first]),int(score[1-first])]
	var round_label: Label = hud["AimLiveRound"] as Label
	if is_instance_valid(round_label):
		if phase=="FINISHED":
			round_label.text = "ИТОГ  ·  %d РАУНДОВ"%rounds.size()
		elif current>0:
			round_label.text = "РАУНД %d  ·  ДО 13 ПОБЕД"%current
		else:
			round_label.text = "РАЗМИНКА"
	var time_label: Label = hud["AimLiveTime"] as Label
	if is_instance_valid(time_label):
		if phase=="FINISHED":
			time_label.text = "Матч занял %d игровых минут"%elapsed
		else:
			time_label.text = "Игровое время  ·  %d / %d мин"%[elapsed,total]
	var progress: ProgressBar = hud["progress"] as ProgressBar
	if is_instance_valid(progress): progress.value = float(ui.activity_progress)
	var timeline := hud["timeline"] as GridContainer
	if is_instance_valid(timeline):
		for i in range(timeline.get_child_count()):
			var tile: PanelContainer = timeline.get_child(i) as PanelContainer
			# The camera may reveal a point between two clock publications.
			# Repaint only newly visible/changed results, never a pending round.
			var side := int(int(rounds[i])!=0) if i<rounds.size() else 2
			tile.visible = phase!="FINISHED" or i<rounds.size()
			if int(tile.get_meta("aim_side",-1))==side: continue
			tile.set_meta("aim_side",side)
			var mark: Label = tile.get_child(0) as Label
			if i<rounds.size():
				var won := int(rounds[i])==0
				var tint: Color = GREEN if won else RED
				mark.text = "%02d %s"%[i+1,"+" if won else "−"]
				tile.tooltip_text = "Раунд %d · %s"%[i+1,"Победа" if won else "Поражение"]
				mark.add_theme_color_override("font_color",tint)
			else:
				mark.text = "%02d"%(i+1)
				tile.tooltip_text = ""
				mark.add_theme_color_override("font_color",MUTED)
			tile.add_theme_stylebox_override("panel",hud["skins"][side])

static func build(ui) -> void:
	Aim.sync_cups(ui.career)
	var s := Aim.state(ui.career)
	var cal := Calendar.state(ui.career)
	var busy: bool = ui.activity_busy or ui.match_busy
	var size := UISizes.workspace_size(ui)
	var compact := size.x<1050.0
	var root := column(ui.page_container,6)
	root.name = "AimHubWebsite"
	root.theme = platform_theme()
	var browser := brand_bar(root,"Арена дуэлей 1 на 1",compact,true)
	avatar(browser,ui,"you",34 if compact else 38)
	var profile := column(browser,0)
	profile.size_flags_horizontal = Control.SIZE_SHRINK_END
	profile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	profile.custom_minimum_size.x = 142 if compact else 188
	var who := profile_link(ui,profile,"you",str(ui.career.get("player_name","Игрок")),16,WHITE)
	who.add_theme_font_override("font",BOLD)
	var elo_label := strong_label("AIM Elo  %d"%int(s["elo"]),14,ORANGE)
	elo_label.name = "AimHeroElo"
	profile.add_child(elo_label)
	_divider(browser,true)
	var energy := label("Энергия %d/100"%int(cal["energy"]),15,WHITE)
	energy.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	energy.clip_text = false
	energy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	energy.name = "AimEnergy"
	browser.add_child(energy)
	var close := action(browser,"←  Назад",Callable(ui,"_aim_close"),false,false,36)
	close.name = "AimBrowserClose"
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.custom_minimum_size.x = 106
	close.disabled = busy
	var page := column(root,9)
	var nav := PanelContainer.new()
	nav.add_theme_stylebox_override("panel",_flat(PANEL,9,5,3))
	page.add_child(nav)
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation",4)
	tabs.add_theme_constant_override("v_separation",4)
	nav.add_child(tabs)
	var icons := {"DUELS":"AIM","CUPS":"TOURNAMENTS","HISTORY":"STATS","LADDER":"LADDER","MONTHLY":"CALENDAR","PROFILES":"ROSTER"}
	for tab in TABS + ["TRAINING"]:
		var develops: bool = tab=="TRAINING"
		var caption := "Тренировки и навыки" if develops else _tab_name(ui,tab)
		var callback := Callable(ui,"_open_career_page").bind("TRAINING") if develops else Callable(ui,"_aim_switch_tab").bind(tab)
		var b := action(tabs,caption,callback,false,false,34)
		b.name = "AimDevelopment" if develops else "AimTab"+tab
		b.icon = Assets.nav_icon(str(icons.get(tab,"TRAINING")))
		style_tab(b,ui.aim_tab==tab)
		b.custom_minimum_size.x = ceilf(BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,UISizes.TextReadability.CONTROL_TEXT).x)+60.0
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.disabled = busy

	if ui.activity_busy and ui.activity_name=="AIM_DUEL":
		if ui.aim_tab=="CUPS": _live_cup(ui,page,s)
		else: _live_duel(ui,page)
		return
	if ui.aim_tab=="PROFILES":
		_platform_profile(ui,page)
		return
	ui._build_duel_challenges(page)
	match ui.aim_tab:
		"CUPS": _cups(ui, page, s)
		"HISTORY":
			var archive := column(page,9)
			archive.name = "AimHistoryBody"
			_history(ui,archive,s)
		"LADDER": _ladder(ui, page, s)
		"MONTHLY": MonthlyUI.build(ui,page)
		_: _duels(ui, page, s, cal)

# The platform profile uses the same recorded duel ledger as the general profile.
# Never resolve a FACEIT alias to its hidden owner.
static func _profile_card(parent: Control, gap: int=10) -> VBoxContainer:
	var body:=panel(parent,"",LINE,PANEL,14)
	body.add_theme_constant_override("separation",gap)
	return body

static func _profile_caption(parent: Control, text: String, tint: Color=WHITE) -> void:
	parent.add_child(strong_label(text,19,tint,true))

static func _profile_mode_ink(mode: String) -> Color:
	match mode:
		"RIFLE": return ORANGE
		"PISTOL": return SKY
		"AWP": return VIOLET
		_: return MUTED

static func _profile_mode_name(_ui,mode: String) -> String:
	match mode:
		"RIFLE": return "Винтовки"
		"PISTOL": return "Пистолеты"
		"AWP": return "Снайпер"
		_: return mode

# Read-only projection of actual saved results, not a reconstructed Elo curve.
static func profile_round_share(entry: Dictionary) -> Variant:
	var scored := int(entry.get("score",0))
	var conceded := int(entry.get("against",0))
	if scored<0 or conceded<0 or scored+conceded<=0: return null
	return 100.0*float(scored)/float(scored+conceded)

static func _profile_modes(ui,parent: Control,report: Dictionary) -> void:
	var modes:=_profile_card(parent,13)
	modes.name="AimProfileDisciplines"
	_profile_caption(modes,"Дисциплины")
	var total:=0
	for mode in Aim.MODES:
		var record: Dictionary=report["modes"].get(mode,{})
		total+=maxi(0,int(record.get("played",0)))
	var track:=row(modes,2)
	for mode in Aim.MODES:
		var record: Dictionary=report["modes"].get(mode,{})
		var played:=maxi(0,int(record.get("played",0)))
		if played==0: continue
		var segment:=ColorRect.new()
		segment.color=_profile_mode_ink(mode)
		segment.custom_minimum_size.y=7
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.size_flags_stretch_ratio=float(played)
		segment.tooltip_text="%s · %.1f%%"%[_profile_mode_name(ui,mode),100.0*float(played)/float(maxi(1,total))]
		track.add_child(segment)
	if total==0:
		var empty:=ColorRect.new()
		empty.color=LINE
		empty.custom_minimum_size.y=7
		empty.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		track.add_child(empty)
	for mode in Aim.MODES:
		var record: Dictionary=report["modes"].get(mode,{})
		var played:=maxi(0,int(record.get("played",0)))
		var wins:=clampi(int(record.get("wins",0)),0,played)
		var tint:=_profile_mode_ink(mode)
		var card:=panel(modes,"",ALT,ALT,11)
		var head:=row(card,9)
		var preview:=Assets.view(Assets.aim_arena_art(mode),Vector2(94,59)) as TextureRect
		preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		head.add_child(preview)
		var info:=column(head,4)
		info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		info.add_child(strong_label(_profile_mode_name(ui,mode),17,tint))
		var share: String="%.1f%%"%(100.0*float(played)/float(total)) if total>0 else "—"
		info.add_child(label("Дуэлей: %d  ·  %s"%[played,share],14,MUTED,true))
		var rate:=column(head,4)
		rate.size_flags_horizontal=Control.SIZE_SHRINK_END
		rate.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		rate.add_child(fixed_label("Победы",14,MUTED,73))
		rate.add_child(fixed_label(winrate(wins,played),18,WHITE,73))
		var bar:=meter(card,float(wins),float(maxi(1,played)),5)
		bar.add_theme_stylebox_override("background",_flat(LINE,3))
		bar.add_theme_stylebox_override("fill",_flat(tint,3))
		bar.tooltip_text="Процент побед в этой дисциплине"
	modes.add_child(label("Доля дуэлей считается по записям с известной дисциплиной.",14,MUTED,true))

static func _profile_history(ui,parent: Control,report: Dictionary) -> void:
	var card := _profile_card(parent,8)
	card.name="AimProfileHistory"
	var header := row(card,6)
	var title := strong_label("История дуэлей",19,WHITE)
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var filter := OptionButton.new()
	filter.name="AimProfileHistoryFilter"
	filter.custom_minimum_size=Vector2(182,34)
	for caption in ["Все дуэли","Рейтинговые","Остальные"]: filter.add_item(caption)
	header.add_child(filter)
	var previous := action(header,"‹",Callable(),false,false,34)
	previous.name="AimProfileHistoryPrevious"
	previous.custom_minimum_size.x=44
	previous.add_theme_font_size_override("font_size",21)
	previous.tooltip_text="Предыдущая страница"
	previous.size_flags_horizontal=Control.SIZE_SHRINK_END
	var count := fixed_label("",15,WHITE,74)
	count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	header.add_child(count)
	var next := action(header,"›",Callable(),false,false,34)
	next.name="AimProfileHistoryNext"
	next.custom_minimum_size.x=44
	next.add_theme_font_size_override("font_size",21)
	next.tooltip_text="Следующая страница"
	next.size_flags_horizontal=Control.SIZE_SHRINK_END
	var body := column(card,3)
	body.name="AimProfileHistoryRows"
	var navigation := {"page":0}
	var recent: Array=report["recent"]
	var page_size := 4 if UISizes.workspace_size(ui).y<860.0 else 6
	var render := func():
		for child in body.get_children():
			body.remove_child(child)
			child.queue_free()
		var rows: Array=recent.filter(func(entry: Dictionary):
			return filter.selected==0 or bool(entry.get("ranked",true))==(filter.selected==1))
		var pages := maxi(1,ceili(float(rows.size())/float(page_size)))
		navigation["page"]=clampi(int(navigation["page"]),0,pages-1)
		var page := int(navigation["page"])
		count.text="%d / %d"%[page+1,pages]
		count.tooltip_text="%d сохранённых дуэлей"%rows.size()
		previous.disabled=page==0
		next.disabled=page>=pages-1
		if rows.is_empty():
			var empty:=column(body,12)
			empty.custom_minimum_size.y=158
			empty.alignment=BoxContainer.ALIGNMENT_CENTER
			var no_results:=strong_label("Пока нет дуэлей за выбранный период" if recent.is_empty() else "Для этого фильтра нет дуэлей",17,MUTED,true)
			no_results.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			empty.add_child(no_results)
			if not recent.is_empty():
				var clear:=action(empty,"Показать все дуэли",func():
					filter.select(0)
					filter.item_selected.emit(0),false,false,37)
				clear.custom_minimum_size.x=212
				clear.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			elif str(ui.get_meta("aim_platform_profile","you"))=="you":
				var start:=action(empty,"Перейти к дуэлям  →",Callable(ui,"_aim_switch_tab").bind("DUELS"),true,false,40)
				start.name="AimProfileOpenDuels"
				UISizes.fit_flow_button(start)
				start.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			return
		var headings := row(body,6)
		var opponent := label("  Соперник",14,MUTED)
		opponent.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		headings.add_child(opponent)
		var wide:=_profile_available_width(ui)>=1350
		if wide: headings.add_child(fixed_label("Формат",14,MUTED,170))
		headings.add_child(fixed_label("Дисциплина",14,MUTED,138))
		headings.add_child(fixed_label("Счёт",14,MUTED,89))
		headings.add_child(fixed_label("Δ Elo",14,MUTED,85))
		headings.add_child(fixed_label("Дата",14,MUTED,122))
		var inset:=Control.new()
		inset.custom_minimum_size.x=3
		headings.add_child(inset)
		for i in range(page*page_size,mini(rows.size(),(page+1)*page_size)):
			var entry: Dictionary=rows[i]
			var won := bool(entry.get("won",false))
			var tint := GREEN if won else RED
			var shell := PanelContainer.new()
			shell.name="AimProfileDuelRow"
			var skin := _flat(ALT if i%2==0 else PANEL,6,9,4)
			shell.add_theme_stylebox_override("panel",skin)
			body.add_child(shell)
			var line := row(shell,6)
			var identity := row(line,9)
			var marker:=fixed_label("В" if won else "П",15,tint,26)
			marker.add_theme_stylebox_override("normal",_flat(Color(tint,0.13),5,4,2))
			marker.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			marker.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			identity.add_child(marker)
			var id := str(entry.get("opponent",""))
			var opponent_name := str(entry.get("name",id))
			if id=="you": opponent_name=str(ui.career.get("player_name","Ты"))
			var person := World.profile(ui.career,id) if not id.is_empty() and not id.begins_with("npc_alt_") else {}
			if not person.is_empty() and not bool(person.get("is_alias",false)):
				avatar(identity,ui,id,34)
				var link := action(identity,opponent_name,Callable(ui,"_aim_open_platform_profile").bind(id),false,false,25)
				link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
				link.alignment=HORIZONTAL_ALIGNMENT_LEFT
				link.add_theme_font_override("font",BOLD)
				link.add_theme_font_size_override("font_size",16)
			else:
				var name_label := label(opponent_name,14,WHITE)
				name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				name_label.tooltip_text=opponent_name
				identity.add_child(name_label)
			var mode := str(entry.get("mode",""))
			if wide: line.add_child(fixed_label("Рейтинговая" if bool(entry.get("ranked",true)) else "Без рейтинга",15,MUTED,170))
			line.add_child(fixed_label(_profile_mode_name(ui,mode),15,_profile_mode_ink(mode),138))
			line.add_child(fixed_label("%d : %d"%[entry["score"],entry["against"]],17,tint,89))
			var delta: Variant=entry.get("delta")
			var ink := MUTED if delta==null or int(delta)==0 else (GREEN if int(delta)>0 else RED)
			line.add_child(fixed_label("%+d"%int(delta) if delta!=null else "—",16,ink,85))
			var date := ProfileDates.date(int(entry["day"]))
			line.add_child(fixed_label("%02d.%02d.%04d"%[date["day"],date["month"],date["year"]],15,MUTED,122))
			for cell in line.get_children():
				if cell is Label: cell.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	previous.pressed.connect(func():
		navigation["page"]=int(navigation["page"])-1
		render.call())
	next.pressed.connect(func():
		navigation["page"]=int(navigation["page"])+1
		render.call())
	filter.item_selected.connect(func(_index: int):
		navigation["page"]=0
		render.call())
	render.call()

# Percentages are not Elo. Use a fixed 0–100% axis and leave gaps for unknown
# round counts. No focus or hit target is added to the surrounding duel rows.
class RoundShareChart extends Control:
	var samples: Array=[]
	var hovered: int=-1
	func _ready() -> void:
		custom_minimum_size.y=141
		mouse_filter=Control.MOUSE_FILTER_PASS
		mouse_exited.connect(func():
			hovered=-1
			queue_redraw()
		)
	func _plot() -> Rect2:
		return Rect2(56,12,maxf(1.0,size.x-66),maxf(1.0,size.y-41))
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var area:=_plot()
			var pick: int=floori((event.position.x-area.position.x)*samples.size()/area.size.x) if area.has_point(event.position) else -1
			if pick!=hovered:
				hovered=pick
				queue_redraw()
	func _draw() -> void:
		var plot:=_plot()
		if samples.is_empty():
			draw_string(TYPE,Vector2(0,size.y*0.52),"Нет сохранённых раундов за этот период",HORIZONTAL_ALIGNMENT_CENTER,size.x,CHART_FONT_SIZE,MUTED)
			return
		for i in range(3):
			var y:=plot.position.y+plot.size.y*i/2.0
			draw_line(Vector2(plot.position.x,y),Vector2(plot.end.x,y),LINE,1.3,true)
			draw_string(TYPE,Vector2(0,y+5),"%d%%"%(100-50*i),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		var step:=plot.size.x/samples.size()
		for i in range(samples.size()):
			var sample: Dictionary=samples[i]
			var score: Variant=sample["share"]
			var x:=plot.position.x+step*(float(i)+0.5)
			if score==null:
				draw_string(TYPE,Vector2(x-8,plot.end.y-5),"—",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
				continue
			var h:=plot.size.y*float(score)/100.0
			var y:=plot.end.y-h
			var w:=minf(step*0.65,56.0)
			var ink:=GREEN if bool(sample["won"]) else RED
			draw_rect(Rect2(x-w/2,y,w,h),Color(ink,0.56 if i==hovered else 0.22))
			draw_rect(Rect2(x-w/2,y-2,w,4),ink)
			if step>62 and samples.size()>1:
				draw_string(BOLD,Vector2(x-step/2.0,y-6 if y>22 else y+19),"%d%%"%roundi(float(score)),HORIZONTAL_ALIGNMENT_CENTER,step,CHART_FONT_SIZE,WHITE if i==hovered else ink)
		var initial: String=samples.front()["date"]
		var final: String=samples.back()["date"]
		draw_string(TYPE,Vector2(plot.position.x,plot.end.y+21),initial,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		if final!=initial:
			draw_string(TYPE,Vector2(plot.position.x,plot.end.y+21),final,HORIZONTAL_ALIGNMENT_RIGHT,plot.size.x,CHART_FONT_SIZE,MUTED)
		var focus:=hovered if hovered>=0 and hovered<samples.size() else samples.size()-1
		var current: Dictionary=samples[focus]
		var score_text: String="%.1f%%"%float(current["share"]) if current["share"]!=null else "—"
		var summary: String="%s    ·    %d : %d    ·    %s"%[current["date"],current["score"],current["against"],score_text]
		if plot.size.x>=520:
			draw_string(BOLD,Vector2(plot.position.x,plot.end.y+21),summary,HORIZONTAL_ALIGNMENT_CENTER,plot.size.x,CHART_FONT_SIZE,WHITE)

static func _profile_performance(ui,parent: Control,report: Dictionary,days: int) -> void:
	var card:=_profile_card(parent,8)
	card.name="AimProfilePerformance"
	var played:=int(report["played"])
	var wins:=int(report["wins"])
	var losses:=int(report["losses"])
	var metrics:=row(card,9)
	metric(metrics,"Пик AIM Elo",str(report["peak"]) if report["peak"]!=null else "—",ORANGE)
	metric(metrics,"Дуэли",str(played))
	metric(metrics,"Победы / поражения","%d / %d"%[wins,losses])
	var summary:=metrics if _profile_available_width(ui)>=1150.0 else row(card,8)
	metric(summary,"Винрейт",winrate(wins,played),GREEN if wins>losses else (RED if losses>wins else WHITE))
	metric(summary,"Выиграно кубков",str(report["titles"]) if report["titles"]!=null else "—",GOLD)
	result_ribbon(card,wins,losses,5)
	if days>0 and (int(report["since"])==0 or int(report["since"])>int(ui.career.get("day",1))-days+1):
		card.add_child(label("Неполный архив: старые результаты могут отсутствовать.",14,GOLD,true))
	elif played==0:
		card.add_child(label("Нет сводных данных за период." if not report["recent"].is_empty() else "Нет записанных дуэлей за период.",14,MUTED,true))
	var trend:=_profile_card(parent,4)
	var heading_row:=row(trend)
	var heading_title:=strong_label("Доля выигранных раундов",19,WHITE)
	heading_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading_row.add_child(heading_title)
	var entries: Array=report["recent"].slice(0,20)
	heading_row.add_child(fixed_label("Последние дуэли: %d"%entries.size(),14,MUTED))
	var graph:=RoundShareChart.new()
	graph.name="AimProfileTrend"
	for entry in entries:
		graph.samples.push_front({
			"share":profile_round_share(entry), "won":entry.get("won",false),
			"score":int(entry.get("score",0)), "against":int(entry.get("against",0)),
			"date":Calendar.date_text(int(entry["day"]))
		})
	trend.add_child(graph)

static func _profile_available_width(ui) -> float:
	var scroll := ui.page_scroll as ScrollContainer
	return scroll.size.x-32.0 if is_instance_valid(scroll) and scroll.size.x>0.0 else ui.get_viewport_rect().size.x-32.0

# Public competition results only; private decision traits stay hidden.
static func _profile_cup_career(ui,parent:Control,book:Dictionary) -> void:
	if book.is_empty(): return
	var card:=column(parent,10)
	card.name="AimProfileCupCareer"
	var header:=row(card,8)
	var heading:=strong_label("Кубки с "+Calendar.date_text(int(book.get("since",1))),17,WHITE)
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var picker:=OptionButton.new()
	picker.name="AimCupCareerPeriod"
	picker.custom_minimum_size=Vector2(205,35)
	header.add_child(picker)
	picker.add_item("Вся карьера")
	var months: Dictionary=book.get("months",{})
	var keys: Array=months.keys()
	keys.sort_custom(func(x,y): return int(x)>int(y))
	for key in keys: picker.add_item(ProfileDates.month_title(int(key),ui.ui_language))
	var content:=column(card,9)
	var render:=func(index:int):
		for child in content.get_children():
			content.remove_child(child)
			child.queue_free()
		var totals: Dictionary=book.get("total",{}) if index==0 else months.get(keys[index-1],{})
		var titles:=int(totals.get("titles",0))
		var entries:=int(totals.get("entered",0))
		var net:=int(totals.get("prizes",0))-int(totals.get("fees",0))
		var largest:=int(totals.get("largest_title",0))
		var metrics:=HFlowContainer.new()
		metrics.add_theme_constant_override("h_separation",7)
		metrics.add_theme_constant_override("v_separation",7)
		content.add_child(metrics)
		var figures:=[
			["Титулы / финалы","%d / %d"%[titles,int(totals.get("finals",0))],GOLD],
			["Кубки / победы","%d / %d"%[entries,int(totals.get("wins",0))],WHITE],
			["Доля титулов","%.1f%%"%(100.0*float(titles)/maxi(1,entries)),GOLD],
			["Крупнейшая победа","%d уч."%largest if largest>0 else "—",GOLD],
			["Призовые","$%d"%int(totals.get("prizes",0)),GREEN],
			["Взносы","$%d"%int(totals.get("fees",0)),MUTED],
			["Чистый доход",("+$%d"%net) if net>=0 else ("−$%d"%absi(net)),GREEN if net>0 else RED if net<0 else MUTED],
			["Лучший выигрыш","$%d"%int(totals.get("best_prize",0)),GOLD]
		]
		for pair in figures:
			var tile:=panel(metrics,"",ALT,ALT,10)
			tile.get_parent().custom_minimum_size.x=174
			tile.add_theme_constant_override("separation",3)
			tile.add_child(label(pair[0],14,MUTED,true))
			tile.add_child(strong_label(pair[1],22,pair[2]))
		if index==0:
			for mode in Aim.MODES:
				var record: Dictionary=book.get("modes",{}).get(mode,{})
				if not record.is_empty():
					line(content,_profile_mode_name(ui,mode),"Титулов: %d  ·  Кубков: %d"%[int(record.get("titles",0)),int(record.get("entered",0))],_profile_mode_ink(mode))
	picker.item_selected.connect(render)
	render.call(0)

# Filter once per selected profile period. Paginate in place instead of
# constructing every opponent link and expanding the whole document.
static func _recent_profile_cups(ui,id:String,days:int) -> Array:
	var aim: Dictionary=ui.career.get("aim_hub",{})
	var saved: Variant=aim.get("recent_cups",[]) if id=="you" else aim.get("npc_stats",{}).get(id,{}).get("recent_cups",[])
	var entries: Array=[]
	if not saved is Array: return entries
	var today:=int(ui.career.get("day",1))
	for item in saved:
		if not item is Dictionary: continue
		var age:=today-int(item.get("day",today))
		if age>=0 and (days==0 or age<days): entries.append(item)
	return entries

static func _cup_record(ui,history: Control,item: Dictionary) -> void:
	var entry:=column(history,3)
	var headline:=row(entry,6)
	var mode:=str(item.get("mode",""))
	var day:=int(item.get("day",ui.career.get("day",1)))
	var title:=strong_label(_profile_mode_name(ui,mode)+"   ·   "+Calendar.date_text(day),16,_profile_mode_ink(mode))
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	headline.add_child(title)
	var net:=int(item.get("prize",0))-int(item.get("fee",0))
	var amount:=fixed_label(("+$%d"%net) if net>=0 else ("−$%d"%absi(net)),16,GREEN if net>0 else RED if net<0 else MUTED)
	amount.mouse_filter=Control.MOUSE_FILTER_PASS
	amount.tooltip_text="Приз: $%d   ·   Взнос: $%d"%[int(item.get("prize",0)),int(item.get("fee",0))]
	headline.add_child(amount)
	var champion:=bool(item.get("champion",false))
	var detail:=row(entry,8)
	detail.add_child(fixed_label("Чемпион" if champion else "Побед: %d"%int(item.get("wins",0)),14,GOLD if champion else MUTED))
	var opponents: Variant=item.get("opponents",[])
	if not opponents is Array or opponents.is_empty(): return
	var last: Variant=opponents.back()
	if not last is Dictionary: return
	var other:=str(last.get("id",""))
	if other.is_empty() or other.begins_with("npc_alt_"): return
	var won:=bool(last.get("won",false))
	detail.add_child(fixed_label("·   Победа над" if won else "·   Поражение от",14,GREEN if won else RED))
	var opponent:=profile_link(ui,detail,other,name_for(ui,other),14,WHITE)
	opponent.tooltip_text+=" · Последняя сыгранная пара в этом кубке"

static func _profile_cup_experience(ui,parent:Control,entries:Array) -> void:
	if entries.is_empty(): return
	var card:=column(parent,9)
	card.size_flags_stretch_ratio=0.76
	card.name="AimProfileRecentCups"
	var head:=row(card,6)
	var heading:=strong_label("Последние кубки",18,GOLD)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	head.add_child(heading)
	var previous:=action(head,"‹",Callable(),false,false,35)
	previous.name="AimProfileCupsPrevious"
	previous.tooltip_text="Предыдущие кубки"
	var count:=fixed_label("",15,WHITE,56)
	count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	head.add_child(count)
	var next:=action(head,"›",Callable(),false,false,35)
	next.name="AimProfileCupsNext"
	next.tooltip_text="Следующие кубки"
	for arrow in [previous,next]:
		arrow.custom_minimum_size.x=43
		arrow.size_flags_horizontal=Control.SIZE_SHRINK_END
		arrow.add_theme_font_size_override("font_size",21)
	var history:=column(card,8)
	var per_page:=4
	var last_page:=floori(float(entries.size()-1)/per_page)
	var navigation:={"page":0}
	var render:=func(requested:int):
		var page:=clampi(requested,0,last_page)
		navigation["page"]=page
		previous.disabled=page==0
		next.disabled=page==last_page
		count.text="%d / %d"%[page+1,last_page+1]
		for child in history.get_children():
			history.remove_child(child)
			child.queue_free()
		var first:=page*per_page
		for i in range(first,mini(first+per_page,entries.size())):
			if i>first: history.add_child(HSeparator.new())
			_cup_record(ui,history,entries[i])
	previous.pressed.connect(func(): render.call(int(navigation["page"])-1))
	next.pressed.connect(func(): render.call(int(navigation["page"])+1))
	render.call(0)

# A single compact tournament summary. Detailed month archive and recent
# results are built only on demand; no empty panel for new profiles.
static func _profile_cups_section(ui,parent:Control,id:String,days:int,report:Dictionary) -> void:
	var book:=Aim.cup_career_report(ui.career,id)
	var entries:=_recent_profile_cups(ui,id,days)
	if book.is_empty() and entries.is_empty():
		_profile_history(ui,parent,report)
		return
	var card:=_profile_card(parent)
	card.name="AimProfileCupsSection"
	var bar:=row(card,14)
	bar.add_child(Assets.view(Assets.nav_icon("TOURNAMENTS"),Vector2(24,24)))
	var title:=strong_label("Кубки за карьеру",18,GOLD)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	bar.add_child(title)
	if not book.is_empty():
		var total: Dictionary=book.get("total",{})
		var titles:=fixed_label("Титулов: %d из %d"%[int(total.get("titles",0)),int(total.get("entered",0))],15,WHITE)
		titles.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		bar.add_child(titles)
		var net:=int(total.get("prizes",0))-int(total.get("fees",0))
		var income:=fixed_label("Чистыми: "+(("+$%d"%net) if net>=0 else ("−$%d"%absi(net))),15,GREEN if net>0 else RED if net<0 else MUTED)
		income.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		bar.add_child(income)
	var toggle:=action(bar,"Результаты кубков  →",Callable(),false,false,36)
	toggle.name="AimProfileCupsToggle"
	toggle.custom_minimum_size.x=202
	toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	var history:=column(parent,0)
	_profile_history(ui,history,report)
	var details:=_profile_card(parent)
	var shell:=details.get_parent() as PanelContainer
	shell.hide()
	toggle.pressed.connect(func():
		if shell.visible:
			shell.hide()
			history.show()
			toggle.text="Результаты кубков  →"
		else:
			if details.get_child_count()==0:
				var columns: BoxContainer=row(details,24) if _profile_available_width(ui)>=1150 else column(details,14)
				_profile_cup_career(ui,columns,book)
				_profile_cup_experience(ui,columns,entries)
			history.hide()
			shell.show()
			toggle.text="←  История дуэлей"
		toggle.tooltip_text=toggle.text)

static func _platform_profile_club(ui,parent: Control,id: String) -> void:
	# This is a player's public AIM profile, not a FACEIT account lookup or
	# a historical team label. Use the same current contract as the ladder.
	if _ladder_player(ui.career,id).is_empty(): return
	var tag := ClubBadge.current(ui,id,true)
	var club := ClubBadge.title(tag)
	if club.is_empty(): return
	var team := row(parent,6)
	team.name="AimProfileClub"
	var mark := Assets.ClubMarks.texture(tag)
	if mark!=null:
		var icon := Assets.view(mark,Vector2(20,20))
		icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		team.add_child(icon)
	var caption := strong_label("Команда · "+club,14,SKY)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	team.add_child(caption)

static func _platform_profile(ui, page: Control) -> void:
	var id := str(ui.get_meta("aim_platform_profile","you"))
	var person := World.profile(ui.career,id)
	# Load lazily: the shared stats service imports AIM, not its platform UI.
	var stats = load("res://scripts/profile_mode_stats.gd")
	var bar := row(page,12)
	var back := action(bar,"←  Назад",Callable(ui,"_aim_back_from_platform_profile"),false,false,38)
	back.name="AimProfileBack"
	back.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x=115
	var title := strong_label("Профиль игрока",25,WHITE)
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var mine := action(bar,"Мой профиль",Callable(ui,"_aim_open_platform_profile").bind("you"),false,id=="you",38)
	mine.name="AimProfileMine"
	mine.size_flags_horizontal=Control.SIZE_SHRINK_END
	UISizes.fit_flow_button(mine)
	if person.is_empty() or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)):
		page.add_child(label("Этот профиль недоступен.",14,MUTED,true))
		return
	var root := column(page,6)
	root.name="AimPlatformProfile"
	root.set_meta("profile_id",id)
	var period := OptionButton.new()
	period.name="ProfileAimPeriod"
	period.custom_minimum_size=Vector2(186,38)
	period.tooltip_text="Период для показателей, графика и истории дуэлей"
	for caption in ["За всё время","За 30 дней","За 365 дней"]: period.add_item(caption)
	period.select(clampi(int(ui.get_meta("profile_aim_period",0)),0,2))
	bar.add_child(period)
	bar.move_child(period,mine.get_index())
	var content := column(root,6)
	content.name="AimProfileRecordedStats"
	var render := func(index: int):
		ui.set_meta("profile_aim_period",index)
		for child in content.get_children():
			content.remove_child(child)
			child.queue_free()
		var days: int=[0,30,365][index]
		var report: Dictionary=stats.duels(ui.career,person,days)
		var layout: BoxContainer=row(content,12) if _profile_available_width(ui)>=1080.0 else column(content,10)
		var left:=column(layout,12)
		if layout is HBoxContainer:
			left.custom_minimum_size.x=clampf(_profile_available_width(ui)*0.27,348.0,590.0)
			left.size_flags_horizontal=Control.SIZE_FILL
		var dossier:=_profile_card(left,14)
		dossier.name="AimProfileDossier"
		var hero:=row(dossier,15)
		avatar(hero,ui,id,90 if _profile_available_width(ui)<1420 else 116)
		var copy:=column(hero,4)
		copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var nickname:=strong_label(str(person.get("name",id)),28,WHITE)
		nickname.mouse_filter=Control.MOUSE_FILTER_PASS
		copy.add_child(nickname)
		var role:=RoleDisplay.preferred(ui.career if id=="you" else person)
		copy.add_child(strong_label(RoleDisplay.title(role,true),16,RoleDisplay.ink(role)))
		_platform_profile_club(ui,copy,id)
		var score:=row(dossier,10)
		var rating:=strong_label(str(report["rating"]),40,ORANGE)
		rating.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		score.add_child(rating)
		var caption:=fixed_label("Текущий AIM Elo",15,MUTED)
		caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		score.add_child(caption)
		var link:=action(dossier,"Профиль LINK  ↗",Callable(ui,"_open_link_identity").bind(id),false,false,39)
		link.name="AimGeneralProfile"
		_profile_modes(ui,left,report)
		var right:=column(layout,11)
		_profile_performance(ui,right,report,days)
		_profile_cups_section(ui,right,id,days,report)
	period.item_selected.connect(render)
	render.call(period.selected)

# Read-only projection of the same eligibility/arrival windows used by search.
static func _queue_stamp(c: Dictionary) -> int:
	return (int(c.get("day",1))-1)*1440+int(c.get("calendar",{}).get("minute",0))

static func _update_duel_queue(ui,host: Control) -> void:
	var stamp := _queue_stamp(ui.career)
	if int(host.get_meta("queue_tick",-1))==stamp: return
	host.set_meta("queue_tick",stamp)
	var ticket := int(host.get_meta("ticket",0))
	var blocked_until := int(host.get_meta("blocked_until",0))
	var left := maxi(0,blocked_until-stamp)
	var pending := Aim.ranked_offer(ui.career) if ticket>0 else {}
	if not ui.activity_busy and not ui.match_busy and not ui.planner_running:
		if (blocked_until>0 and left==0) or (ticket>0 and int(pending.get("ticket",0))!=ticket):
			ui.call_deferred("_refresh_aim_pairing")
			return
	var prompt := host.get_node("AimRankedPrompt") as Label
	if left>0:
		prompt.text="После отказа: ещё %d мин до рейтинговой дуэли."%left
	elif ticket>0:
		prompt.text="Время на ответ: %d мин   ·   Режим уже определён"%maxi(0,int(pending.get("until",stamp))-stamp)
	elif Aim.state(ui.career).get("ranked_draw","") in Aim.MODES:
		prompt.text="Соперник вышел из очереди. Режим сохранён."
	else:
		prompt.text="Режим определится, когда найдётся соперник."
	var bucket := floori(float(stamp)/3.0)
	if int(host.get_meta("queue_bucket",-1))==bucket: return
	var total := 0
	for person in Aim.ranked_pool(ui.career,true):
		if str(person.id)!=str(pending.get("id","")): total+=1
	var status := host.get_node("AimQueueStatus") as Label
	var minute := posmod(stamp,1440)
	status.text="●   В поиске: %d    ·    %02d:%02d"%[total,minute/60,minute%60]
	host.set_meta("queue_bucket",bucket)

static func refresh_duel_queue(ui) -> void:
	if ui.active_page!="AIM" or ui.aim_tab!="DUELS" or not is_instance_valid(ui.page_container): return
	var tabs := ui.page_container.find_child("AimDuelViewViews",true,false) as TabContainer
	if not is_instance_valid(tabs) or not tabs.is_visible_in_tree(): return
	if tabs.current_tab==0:
		var host := tabs.find_child("AimQueueLive",true,false) as Control
		if is_instance_valid(host): _update_duel_queue(ui,host)
	if not tabs.has_meta("offer_end"): return
	var stamp := _queue_stamp(ui.career)
	if stamp==int(tabs.get_meta("offer_tick",-1)): return
	tabs.set_meta("offer_tick",stamp)
	var left := int(tabs.get_meta("offer_end"))-stamp
	var clock := tabs.find_child("AimCashCountdown",true,false) as Label
	if not is_instance_valid(clock): return
	if left>=0:
		clock.text = "Осталось %d мин"%left
		return
	# Do not settle, roll another offer or change the wallet from a clock tick.
	# Dismissal follows the same handler as declining an outstanding invitation.
	tabs.remove_meta("offer_end")
	tabs.set_tab_title(2,"Денежные дуэли")
	clock.text = "Предложение истекло"
	clock.add_theme_color_override("font_color",RED)
	var accept := tabs.find_child("AimCashAccept",true,false) as Button
	accept.disabled = true
	SharedSkin.set_button_hint(accept,clock.text)
	var dismiss := tabs.find_child("AimCashDecline",true,false) as Button
	dismiss.text = "Закрыть"
	dismiss.tooltip_text = dismiss.text
	var invitation := tabs.find_child("AimCashInvitation",true,false) as Button
	if is_instance_valid(invitation): invitation.visible = false
	var help := tabs.find_child("AimCashHelp",true,false) as Label
	if is_instance_valid(help): help.text = "Закрой истёкшее предложение для нового поиска."

static func _queue_widget(ui,parent: Control,offer: Dictionary,remaining: int) -> void:
	var host := column(parent,6)
	host.name="AimQueueLive"
	host.set_meta("ticket",int(offer.get("ticket",0)))
	if remaining>0: host.set_meta("blocked_until",_queue_stamp(ui.career)+remaining)
	var status := strong_label("",15,GREEN)
	status.name="AimQueueStatus"
	status.mouse_filter=Control.MOUSE_FILTER_STOP
	status.tooltip_text="Одна очередь для всех трёх дисциплин. Обновляется каждые три игровые минуты."
	host.add_child(status)
	var prompt := label("",16,GOLD if remaining>0 else MUTED,true)
	prompt.name="AimRankedPrompt"
	host.add_child(prompt)
	_update_duel_queue(ui,host)

# Keep the entire performance line in one strip, not seven individual cards.
static func _record_line(parent: Control, title: String, records: Array, wide: bool) -> void:
	var frame := panel(parent,"",Color.TRANSPARENT,PANEL,10)
	var bar: Control = row(frame,12) if wide else column(frame)
	var heading_label := strong_label(title,24)
	heading_label.custom_minimum_size.x = 220
	heading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(heading_label)
	var stats := row(bar,12 if wide else 6)
	for item in records:
		if wide: _divider(stats,true)
		var pair := column(stats,0)
		pair.add_child(label(str(item[0]),15,MUTED))
		pair.add_child(strong_label(str(item[1]),22,item[2]))

static func _duel_ink(mode: String) -> Color:
	match mode:
		"PISTOL": return VIOLET
		"AWP": return SKY
		_: return ORANGE

static func _ignore_card_content(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control: _ignore_card_content(child)

# Ranked cards describe each possible outcome. They cannot select a mode.
static func _discipline(parent: Control, index: int, stats: Dictionary, compact: bool,draw: String) -> void:
	var mode: String=Aim.MODES[index]
	var selected := draw==mode
	var ink := _duel_ink(mode)
	var games := int(stats.get("played",0))
	var wins := int(stats.get("wins",0))
	var choice := Panel.new()
	choice.name="AimMode"+mode
	choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	choice.custom_minimum_size.y=230 if compact else 348
	choice.mouse_filter=Control.MOUSE_FILTER_PASS
	choice.accessibility_name=mode+" · "+("Выпал этот режим" if selected else "Случайный подбор")
	choice.tooltip_text=mode+"  ·  "+Aim.map_pool_description(mode)+"\nПобеды: %d / %d  ·  %s"%[wins,games,winrate(wins,games)]
	var normal := surface(ALT,ORANGE if selected else LINE,0)
	normal.set_border_width_all(2)
	choice.add_theme_stylebox_override("panel",normal)
	parent.add_child(choice)
	var layers := column(choice,0)
	layers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,6)
	var art := PanelContainer.new()
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	layers.add_child(art)
	var picture := Assets.view(Assets.aim_arena_art(mode),Vector2.ZERO)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.add_child(picture)
	var shade := GradientTexture2D.new()
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color(BG,0),Color(BG,0.94)])
	shade.fill_from = Vector2(0,0.28)
	shade.fill_to = Vector2(0,1)
	shade.width = 2
	shade.height = 96
	var fade := Assets.view(shade,Vector2.ZERO)
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	art.add_child(fade)
	var copy := panel(art,"",Color.TRANSPARENT,Color.TRANSPARENT,10)
	var status := fixed_label("✓  ВЫПАЛО" if selected else ("ШАНС  1/3" if draw.is_empty() else "—"),14,BG if selected else WHITE)
	status.add_theme_stylebox_override("normal",_flat(ORANGE if selected else Color(BG,0.88),5,10,5))
	status.size_flags_horizontal = Control.SIZE_SHRINK_END
	copy.add_child(status)
	copy.add_spacer(false)
	var word := strong_label(mode,32 if compact else 40,WHITE)
	word.add_theme_font_override("font",BRAND)
	copy.add_child(word)
	var details := panel(layers,"",Color.TRANSPARENT,Color.TRANSPARENT,8)
	details.add_theme_constant_override("separation",6)
	details.add_child(label(Aim.map_pool_description(mode),15,WHITE))
	var numbers := row(details)
	var record := label("Победы    %d / %d"%[wins,games],15,MUTED)
	record.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	numbers.add_child(record)
	numbers.add_child(fixed_label(winrate(wins,games),16,ink))
	var bar := meter(details,wins,maxi(1,games),5)
	bar.add_theme_stylebox_override("fill",_flat(ink,3))
	_ignore_card_content(layers)

# Aim.money_offer resolves a new daily record at midnight, even for a
# search that started a few minutes before it.
static func _cash_offer_deadline(offer: Dictionary) -> int:
	return mini(1439,int(offer.get("expires",0)))

static func _duels(ui, page: Control, s: Dictionary, cal: Dictionary) -> void:
	var offer := Aim.money_offer(ui.career)
	var area := UISizes.workspace_size(ui)
	var wide := area.x>=1140.0
	var compact := area.y<920.0
	var power := Aim.power(ui.career,ui.aim_mode)
	_record_line(page,"Дуэли 1 на 1",[
		["AIM Elo",int(s["elo"]),ORANGE],["Пик",int(s["peak"]),WHITE],["Победы",int(s["wins"]),GREEN],
		["Поражения",int(s["losses"]),RED],["Винрейт",winrate(int(s["wins"]),int(s["played"])),WHITE],
		["Кубки",int(s["titles"]),GOLD],["Призовые","$%d"%int(s["prize"]),GOLD]],wide)
	var cash_title := "Денежные дуэли" + (" · 1" if not offer.is_empty() else "")
	var views := subviews(ui,page,"AimDuelView",["Рейтинг","Сила и сообщество",cash_title])
	var duel_tabs := views[0].get_parent() as TabContainer
	duel_tabs.tab_changed.connect(func(_index: int):
		refresh_duel_queue(ui))
	if not offer.is_empty():
		duel_tabs.set_meta("offer_end",(int(ui.career["day"])-1)*1440+_cash_offer_deadline(offer))
	var arena: Control = views[0]
	arena.add_theme_constant_override("separation",10)
	var content: Control = row(arena,10) if wide else column(arena)
	if wide and not compact:
		ViewportFit.attach(ui,duel_tabs)
		content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var selection := panel(content,"",LINE,PANEL,12)
	selection.get_parent().size_flags_stretch_ratio = 2.0
	selection.add_theme_constant_override("separation",10)
	var intro := row(selection)
	var ranked_offer := Aim.ranked_offer(ui.career)
	var draw := str(ranked_offer.get("mode",""))
	intro.add_child(fixed_label("Случайный режим" if draw.is_empty() else "Режим дуэли: "+draw,21))
	var format_line := label("До 13 победных раундов   ·   %d–%d мин   ·   %d энергии"%[Calendar.AIM_MINUTES,Calendar.AIM_MAX_MINUTES,Calendar.AIM_ENERGY],15,MUTED)
	format_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	format_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.add_child(format_line)
	var modes := row(selection,10)
	# On tall workspaces give spare height to the arena art, not larger HUD text.
	if wide and not compact:
		modes.custom_minimum_size.y = clampf(minf(area.y*0.36,area.x*0.20),348.0,402.0)
	modes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in Aim.MODES.size():
		_discipline(modes,i,s["mode_stats"].get(Aim.MODES[i],{}),compact,draw)
	if not offer.is_empty():
		var invitation := action(selection,"Есть предложение денежной дуэли →",func(): duel_tabs.current_tab = 2,false,true,36)
		invitation.name = "AimCashInvitation"
		invitation.disabled = ui.match_busy or ui.activity_busy
	_ranked_controls(ui,content,cal,compact,ranked_offer)
	_recent_panels(ui,arena,s,wide,duel_tabs)
	_strength(ui,views[1],s,wide,power)
	_cash_duels(ui,views[2],offer)

static func _ranked_controls(ui,parent: Control,cal: Dictionary,compact: bool,offer: Dictionary) -> void:
	var controls := panel(parent,"",LINE,PANEL,12)
	controls.name = "AimRankedControls"
	controls.add_theme_constant_override("separation",7 if compact else 10)
	var title := row(controls)
	var heading_label := strong_label("Рейтинговый подбор",21)
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(heading_label)
	var draw := str(offer.get("mode",""))
	var remaining := Aim.ranked_wait(ui.career)
	title.add_child(fixed_label("Одна очередь" if draw.is_empty() else draw,18,ORANGE if draw.is_empty() else _duel_ink(draw)))
	_queue_widget(ui,controls,offer,remaining)
	_divider(controls)
	var limit := maxi(int(cal["aim"]),Calendar.recent_count(ui.career,"AIM"))
	var today := row(controls)
	today.add_child(fixed_label("Дуэли за сутки   %d / %d"%[limit,Calendar.MAX_AIM_CUP if limit>Calendar.MAX_AIM else Calendar.MAX_AIM],15,WHITE))
	var extra := label("С кубками до %d"%Calendar.MAX_AIM_CUP,15,MUTED)
	extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	extra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	today.add_child(extra)
	var slots := row(controls,4)
	for i in Calendar.MAX_AIM_CUP:
		var part := Panel.new()
		part.custom_minimum_size.y = 7
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tone := ORANGE if i<Calendar.MAX_AIM else GOLD
		part.add_theme_stylebox_override("panel",_flat(tone if i<limit else (LINE if i<Calendar.MAX_AIM else Color("#40372e")),3))
		part.tooltip_text = "Дуэли" if i<Calendar.MAX_AIM else "Дополнительные дуэли кубков"
		slots.add_child(part)
	var reason := Calendar.reason(ui.career,"AIM_DUEL",false,-1,true)
	var p: Dictionary = World.profile(ui.career,str(offer.id)) if not offer.is_empty() else {}
	var found := not p.is_empty()
	var busy: bool = ui.match_busy or ui.activity_busy or ui.planner_running
	controls.add_spacer(false)
	var slot := panel(controls,"",Color.TRANSPARENT,PANEL.lerp(GREEN,0.09) if found else INPUT,10)
	slot.name = "AimOpponentSlot"
	var sides := row(slot,10)
	sides.custom_minimum_size.y = 50
	if found: avatar(sides,ui,str(p["id"]),44)
	else: mark(sides,Vector2(44,44),MUTED)
	var info := column(sides,3)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(label("СОПЕРНИК НАЙДЕН" if found else "СОПЕРНИК",13,GREEN if found else MUTED))
	if found:
		var details := row(info,5)
		profile_link(ui,details,str(p["id"]),str(p["name"]),18).add_theme_font_override("font",BOLD)
		details.add_child(fixed_label("%d Elo"%Aim.rating(ui.career,p),16,ORANGE))
	else:
		var availability := "Временная блокировка" if remaining>0 else ("Поиск недоступен" if busy or not reason.is_empty() else "Готов к поиску")
		info.add_child(strong_label("Идёт поиск" if ui.aim_ranked_searching else availability,18))
	controls.add_spacer(false)
	var actions := row(controls,8)
	var ticket := int(offer.get("ticket",0))
	var searching: bool=ui.aim_ranked_searching
	var search := action(actions,"Отменить поиск" if searching else "Найти дуэль",Callable(ui,"_aim_cancel_search" if searching else "_aim_find"),not found and not searching,false,50)
	search.name="AimFind"
	search.visible=not found
	var decline := action(actions,"Отклонить",Callable(ui,"_aim_decline").bind(ticket),false,false,50)
	decline.name="AimDecline"
	decline.visible=found
	decline.disabled=busy or not found
	var floor_value := 0 if int(Aim.state(ui.career).rating_version)>=Aim.RATING_VERSION else 100
	var warning := "Отказ: −%d AIM Elo (не ниже %d) и %d игровых минут без поиска рейтинговой дуэли."%[Aim.DECLINE_ELO,floor_value,Aim.DECLINE_MINUTES]
	decline.tooltip_text=warning
	decline.add_theme_color_override("font_color",RED)
	var play := action(actions,"Принять",Callable(ui,"_aim_play").bind(false,"",false,ticket),found,false,50)
	play.name="AimPlay"
	play.visible=found
	play.size_flags_stretch_ratio=1.5
	search.disabled=ui.aim_cancel_requested if searching else (busy or remaining>0 or not reason.is_empty() or found)
	play.disabled=busy or remaining>0 or not reason.is_empty() or not found
	var hint: String=ui._t("Finish the current activity first.") if busy else ui._t(reason)
	if remaining>0: hint="После отказа временно недоступны только рейтинговые дуэли."
	SharedSkin.set_button_hint(search,"" if searching else hint)
	SharedSkin.set_button_hint(play,hint if found else "Сначала найди соперника")
	var message: String=ui.aim_notice
	if found: message=warning if reason.is_empty() else ui._t(reason)+"  ·  "+warning
	elif remaining>0: message="Ограничение не касается кубков, тренировок и денежных дуэлей."
	elif not reason.is_empty(): message=ui._t(reason)
	elif message.is_empty(): message="Поиск до 30 игровых минут. До подбора отмена бесплатна."
	var notice := label(message,15,GOLD if found else (RED if not reason.is_empty() else MUTED),true)
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	controls.add_child(notice)

static func _community(ui, parent: Control, rows: Array, count: int, detailed: bool) -> void:
	if rows.is_empty():
		parent.add_child(label("Пока нет завершённых дуэлей других игроков.",16,MUTED,true))
		return
	for duel in rows.slice(0,count):
		if not duel is Dictionary: continue
		var entry := row(parent,8)
		var left := int(duel.get("our_score",0))
		var right := int(duel.get("enemy_score",0))
		var mode := str(duel.get("mode",""))
		entry.add_child(fixed_label(mode,14,_duel_ink(mode),60))
		var id := str(duel.get("a",""))
		avatar(entry,ui,id,32)
		profile_link(ui,entry,id,str(duel.get("a_name","—")),16,GREEN if left>right else WHITE)
		entry.add_child(fixed_label("%d : %d"%[left,right],17,WHITE,72))
		var id_b := str(duel.get("b",""))
		profile_link(ui,entry,id_b,str(duel.get("name","—")),16,GREEN if right>left else WHITE).alignment = HORIZONTAL_ALIGNMENT_RIGHT
		avatar(entry,ui,id_b,32)
		if detailed:
			entry.add_child(fixed_label("%+d / %+d"%[int(duel.get("a_delta",0)),int(duel.get("b_delta",0))],14,MUTED,96))

static func _recent_panels(ui, parent: Control, s: Dictionary, wide: bool, tabs: TabContainer) -> void:
	var strip: Control = row(parent,10) if wide else column(parent)
	var recent := panel(strip,"Последняя дуэль",LINE,PANEL,12)
	recent.name = "AimRecentSummary"
	if s["history"].is_empty():
		recent.add_child(label("Здесь появится результат первой дуэли.",16,MUTED,true))
	else:
		var last: Dictionary = s["history"][0]
		var rr := row(recent,9)
		var won := bool(last.get("won",false))
		avatar(rr,ui,str(last.get("b","")),38)
		profile_link(ui,rr,str(last.get("b","")),str(last.get("name","—")),17)
		rr.add_child(fixed_label("%d : %d"%[int(last.get("our_score",0)),int(last.get("enemy_score",0))],22,GREEN if won else RED,70))
		var outcome := "Победа" if won else "Поражение"
		line(recent,"%s   ·   %s"%[outcome,str(last.get("mode",""))],"%+d Elo"%int(last.get("elo_delta",0)) if bool(last.get("ranked",false)) else "Без рейтинга",ORANGE)
		result_ribbon(recent,int(last.get("our_score",0)),int(last.get("enemy_score",0)),4)
	recent.add_spacer(false)
	var open := action(recent,"Вся история →",Callable(ui,"_aim_switch_tab").bind("HISTORY"),false,false,36)
	open.disabled = ui.match_busy or ui.activity_busy
	var community := panel(strip,"Дуэли сообщества",LINE,PANEL,12)
	community.name = "AimCommunityPreview"
	community.get_parent().size_flags_stretch_ratio = 1.3
	var preview_rows := 4 if wide and UISizes.workspace_size(ui).y>=960.0 else 3
	_community(ui,community,s["npc_history"],preview_rows,false)
	var strength := panel(strip,"Сила по дисциплинам",LINE,PANEL,12)
	for mode in Aim.MODES:
		_duel_stat(row(strength,8),mode,"%.1f / 100"%Aim.power(ui.career,mode),_duel_ink(mode))
	strength.add_spacer(false)
	action(strength,"Вклад навыков →",func(): tabs.current_tab = 1,false,false,36)

static func _duel_stat(parent: Control, key: String, value: String, ink: Color = WHITE) -> Label:
	var name_label := strong_label(key,17)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(name_label)
	var field := fixed_label(value,18,ink)
	parent.add_child(field)
	return field

static func _strength(ui,page: Control,s: Dictionary,wide: bool,power: float) -> void:
	var body: Control = row(page,12) if wide else column(page)
	var mechanics := panel(body,"Вклад навыков",LINE,PANEL,18)
	var ink := _duel_ink(ui.aim_mode)
	_mode_picker(ui,mechanics,"AimStrengthMode")
	var title := row(mechanics,8)
	mark(title,Vector2(40,40),ink,"CHART")
	_duel_stat(title,ui.aim_mode,"Сила   %.1f / 100"%power,ink)
	_divider(mechanics)
	var weights: Dictionary = Aim.WEIGHTS[ui.aim_mode]
	var labels := {"aim":"Аим","reaction":"Реакция","spray":"Спрей","movement":"Движение","crosshair":"Прицел","clutch":"Самообладание","positioning":"Позиция"}
	var skills: Dictionary = ui.career.get("development",{}).get("attributes",{})
	for key in weights:
		var r := row(mechanics,10)
		r.custom_minimum_size.y = 38
		r.add_child(fixed_label(str(labels.get(key,key)),16,WHITE,152))
		r.add_child(fixed_label("%.1f"%float(skills.get(key,35.0)),16,MUTED,58))
		var bar := meter(r,float(weights[key])*100.0,100,9)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("fill",_flat(ink,4))
		r.add_child(fixed_label("%.0f%%"%(float(weights[key])*100.0),16,ink,54))
	mechanics.add_child(label("Число рядом с навыком показывает твой уровень. Процент справа показывает вес навыка в дисциплине.",15,MUTED,true))
	var info := column(body,12)
	var feed := panel(info,"Дуэли сообщества  ·  счёт и изменение Elo",LINE,PANEL,14)
	feed.name = "AimNpcDuels"
	_community(ui,feed,s["npc_history"],6,true)
	var rules := panel(info,"Условия дуэли",LINE,PANEL,14)
	var d: Dictionary = s["mode_stats"].get(ui.aim_mode,{})
	line(rules,"Формат","1 на 1 до 13 победных раундов")
	line(rules,"Длительность","%d–%d мин  ·  %d энергии"%[Calendar.AIM_MINUTES,Calendar.AIM_MAX_MINUTES,Calendar.AIM_ENERGY])
	line(rules,"Темп","%d мин разминка  ·  %d мин на раунд"%[Calendar.AIM_WARMUP_MINUTES,Calendar.AIM_ROUND_MINUTES])
	line(rules,"Победы / дуэли  ·  "+ui.aim_mode,"%d / %d"%[int(d.get("wins",0)),int(d.get("played",0))])

static func _mode_picker(ui, parent: Control, prefix: String) -> void:
	var modes := row(parent,8)
	for i in Aim.MODES.size():
		var mode: String = Aim.MODES[i]
		var pick := action(modes,mode,Callable(ui,"_aim_select_mode").bind(i),false,ui.aim_mode==mode,44)
		pick.name = prefix+mode
		pick.disabled = ui.match_busy or ui.activity_busy

static func _cash_duels(ui, page: Control, offer: Dictionary) -> void:
	var cash_layout: Control = row(page,12) if UISizes.workspace_size(ui).x>=1100.0 else column(page)
	var cash_search := panel(cash_layout,"",LINE,PANEL,18)
	cash_search.name = "AimCashSearch"
	cash_search.get_parent().size_flags_stretch_ratio = 1.3
	cash_search.add_theme_constant_override("separation",16)
	var balance := int(Aim._cup_wallet(ui.career,"you").get("balance",0))
	var reason := Calendar.reason(ui.career,"AIM_DUEL",false,-1,true)
	var grouped: bool = not ui.party_ids.is_empty()
	var busy: bool = ui.match_busy or ui.activity_busy
	var header := row(cash_search,10)
	mark(header,Vector2(42,42),GOLD,"CASH")
	_duel_stat(header,"Дуэль за игровые доллары","Баланс    $%d"%balance,GOLD)
	_divider(cash_search)
	cash_search.add_child(strong_label("Дисциплина",18))
	_mode_picker(ui,cash_search,"AimCashMode")
	cash_search.add_child(strong_label("Взнос",18))
	cash_search.add_child(label("Нажми на сумму, чтобы начать поиск. У соперника должен быть такой же взнос.",16,MUTED,true))
	var stakes := row(cash_search,8)
	var blocked: String = ui._t("Finish the current activity first.") if busy else ("Сначала выйди из группы." if grouped else ui._t(reason))
	for stake in [5,25,50,100,250]:
		var hint := blocked
		if hint.is_empty() and not offer.is_empty(): hint = "Сначала ответь на предложение."
		if hint.is_empty() and balance<stake: hint = "Недостаточно денег для этого взноса."
		var stake_card := column(stakes,7)
		var search := action(stake_card,"$%d"%stake,Callable(ui,"_aim_find_money").bind(stake),false,false,62)
		search.name = "AimCashStake%d"%stake
		search.disabled = not hint.is_empty()
		search.add_theme_font_override("font",BOLD)
		search.add_theme_font_size_override("font_size",22)
		search.add_theme_color_override("font_color",GOLD)
		SharedSkin.set_button_hint(search,hint,"Взнос $%d · Победитель получает $%d"%[stake,2*stake])
		var pot := label("Банк $%d"%(2*stake),15,MUTED)
		pot.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		stake_card.add_child(pot)
	var note: String = ui.aim_notice
	if not blocked.is_empty() and (not busy or note.is_empty()): note = blocked
	elif not offer.is_empty(): note = "Сначала ответь на предложение."
	elif balance<5: note = "Для поиска нужно минимум $5. Рейтинговые дуэли бесплатны."
	if not note.is_empty():
		var help := label(note,15,RED if grouped or not reason.is_empty() else ORANGE,true)
		help.name = "AimCashHelp"
		cash_search.add_child(help)
	cash_search.add_spacer(false)
	_divider(cash_search)
	cash_search.add_child(label("Победитель получает оба взноса. Чистый выигрыш или потеря равны твоему взносу. AIM Elo не меняется.",16,MUTED,true))
	var cash_card := panel(cash_layout,"Предложение дуэли",ORANGE if not offer.is_empty() else LINE,PANEL,18)
	cash_card.add_theme_constant_override("separation",14)
	if offer.is_empty():
		cash_card.add_spacer(false)
		mark(cash_card,Vector2(0,86),MUTED,"CASH")
		var empty := strong_label("Нет предложений",22,WHITE,true)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cash_card.add_child(empty)
		var info := label("Поиск длится до 30 игровых минут. Если соперника не найдётся, деньги останутся у тебя.",16,MUTED,true)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cash_card.add_child(info)
		cash_card.add_spacer(false)
		return
	var offer_row := row(cash_card,12)
	avatar(offer_row,ui,str(offer["id"]),54)
	profile_link(ui,offer_row,str(offer["id"]),name_for(ui,str(offer["id"])),20).add_theme_font_override("font",BOLD)
	offer_row.add_child(fixed_label(str(offer.get("mode","RIFLE")),17,ORANGE))
	var quote := panel(cash_card,"",Color.TRANSPARENT,ALT,12)
	quote.add_child(label(str(offer["text"]),17,WHITE,true))
	var stake := int(offer["stake"])
	var money := row(cash_card)
	metric(money,"Твой взнос","$%d"%stake)
	metric(money,"Банк","$%d"%(2*stake),GOLD)
	metric(money,"Чистый выигрыш","+$%d"%stake,GREEN)
	var until := _cash_offer_deadline(offer)
	var expires := maxi(0,until-int(Calendar.state(ui.career)["minute"]))
	_duel_stat(row(cash_card),"Действует до "+Calendar.clock_text(until),"Осталось %d мин"%expires,ORANGE).name = "AimCashCountdown"
	cash_card.add_spacer(false)
	var buttons := row(cash_card,8)
	var accept := action(buttons,"Принять",Callable(ui,"_aim_play").bind(false,"",true),true,false,48)
	accept.name = "AimCashAccept"
	accept.disabled = not blocked.is_empty() or balance<stake
	SharedSkin.set_button_hint(accept,blocked if not blocked.is_empty() else "Недостаточно денег для этого взноса.")
	var decline := action(buttons,"Отказаться",func():
		Aim.state(ui.career)["money_offer"] = {}
		ui._save_faceit_social()
		ui._show_page("AIM"),false,false,48)
	decline.name = "AimCashDecline"
	decline.disabled = busy

# Original vector trophies: three silhouettes, not a generic currency icon.
# No runtime texture downloads, timers or animated redraws.
# Cup graphics are drawn at their actual display size. The larger variant
# illustrates the empty draw; it never creates pretend matches or players.
class CupEmblem extends Control:
	var tier:=0
	var ink:=Color("#7dd2ed")
	var poster:=false

	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _facet(points:PackedVector2Array,fill:Color) -> void:
		draw_colored_polygon(points,fill)
		points.append(points[0])
		draw_polyline(points,fill,0.8,true)

	func _draw() -> void:
		var scale_factor:=minf(size.x/(390.0 if poster else 196.0),size.y/(286.0 if poster else 196.0))
		if scale_factor<=0.0: return
		draw_set_transform(size*0.5,0.0,Vector2.ONE*scale_factor)
		var gold:=ink.lightened(0.61)
		var dark:=ink.darkened(0.58)
		var mid:=ink.darkened(0.24)
		if poster:
			for ring in range(10,0,-1):
				draw_circle(Vector2.ZERO,62.0+ring*8.0,Color(ink,0.012),true,-1.0,true)
			for r in [88.,100.,122.]:
				draw_arc(Vector2.ZERO,r,0.,TAU,96,Color(ink,0.14),1.0,true)
			# Bracket filaments expand with the poster. Keep the emblem itself
			# square, leaving the timing and action text outside its drawing area.
			var reach:=minf(568.,size.x/(scale_factor*2.)-12.)
			for side in [-1.,1.]:
				for half in [-1.,1.]:
					var anchor:=Vector2(side*134.,half*41.)
					var a:=Vector2(side*76.,0.)
					draw_polyline([a,Vector2(side*103.,0.),Vector2(side*103.,anchor.y),anchor],Color(ink,.52),1.6,true)
					for offset in [-23.,23.]:
						var target:=Vector2(side*182.,anchor.y+offset)
						draw_polyline([anchor,Vector2(side*152.,anchor.y),Vector2(side*152.,target.y),target],Color(ink,.41),1.5,true)
						draw_circle(target,2.4,Color(ink,.8),true,-1.,true)
						if reach>292.:
							var branch:=Vector2(side*224.,target.y)
							draw_line(target,branch,Color(ink,.32),1.5,true)
							for end in [-12.,12.]:
								var leaf:=Vector2(side*268.,branch.y+end)
								draw_polyline([branch,Vector2(branch.x,leaf.y),leaf],Color(ink,.22),1.4,true)
								var length:float=(reach-268.)*(.46 if absf(leaf.y)>64. else .66)
								draw_line(leaf,leaf+Vector2(side*length,0.),Color(ink,.09),1.2,true)
								draw_circle(leaf,2.,Color(ink,.35),true,-1.,true)
					draw_circle(anchor,3.,ink,true,-1.,true)
				for k in range(3):
					var p:=Vector2(side*(149.+k*17.),0.)
					draw_line(p-Vector2(3,0),p+Vector2(3,0),Color(ink,.3),1.2,true)
				if reach>416.:
					for k in range(9):
						var point:=Vector2(side*(reach-k*9.),0.)
						draw_line(point-Vector2(0,5),point+Vector2(0,5),Color(ink,.4-.04*k),1.5,true)
			for k in range(16):
				var v:=Vector2.from_angle(k*TAU/16.)
				draw_line(v*86.,v*(94. if k%4==0 else 90.),Color(ink,.5),1.4,true)
			draw_arc(Vector2.ZERO,100.,2.34,3.8,28,Color(ink,.67),1.6,true)
			draw_arc(Vector2.ZERO,100.,-1.18,-.25,28,Color(ink,.67),1.6,true)
		else:
			draw_circle(Vector2.ZERO,93,Color(ink,0.055),true,-1.,true)
			draw_arc(Vector2.ZERO,91,-2.36,.1,44,Color(ink,.28),2.,true)
			draw_arc(Vector2.ZERO,91,.76,3.24,44,Color(ink,.28),2.,true)

		# Two metal handles, with a different silhouette for each class.
		for signum in [-1,1]:
			var x:=float(signum)
			if tier==1:
				for wing in 3:
					var y:float=-51.+wing*19.
					_facet([Vector2(x*37,y),Vector2(x*(87.-wing*9.),y-14),Vector2(x*(71.-wing*9.),y+6),Vector2(x*29,y+17)],ink.darkened(.14*wing))
			else:
				var handle:=PackedVector2Array([Vector2(x*45,-49),Vector2(x*74,-49),Vector2(x*69,-20),Vector2(x*58,-5),Vector2(x*27,9)])
				draw_polyline(handle,dark,11.,true)
				draw_polyline(handle,ink,6.,true)
				draw_line(handle[0],handle[1],gold,3.,true)
				if tier==2:
					for k in 4:
						var y:float=-10.+k*12.
						_facet([Vector2(x*(66.-k*10.),y),Vector2(x*(80.-k*9.),y-8),Vector2(x*(70.-k*10.),y+7),Vector2(x*(53.-k*10.),y+13)],mid.lightened(k*.08))
		_facet([Vector2(-12,10),Vector2(12,10),Vector2(10,39),Vector2(30,53),Vector2(-30,53),Vector2(-10,39)],mid)
		_facet([Vector2(-8,12),Vector2(0,12),Vector2(0,41),Vector2(-21,51),Vector2(-29,51),Vector2(-10,38)],gold)
		_facet([Vector2(-38,53),Vector2(38,53),Vector2(43,70),Vector2(-43,70)],dark)
		_facet([Vector2(-38,53),Vector2(-13,53),Vector2(-20,70),Vector2(-43,70)],mid)
		draw_line(Vector2(-38,53),Vector2(38,53),gold,4.,true)
		draw_line(Vector2(-45,72),Vector2(45,72),ink,5.,true)
		draw_line(Vector2(-14,62),Vector2(14,62),ink,3.,true)
		var top:=49. if tier==0 else 55.
		_facet([Vector2(-top,-57),Vector2(top,-57),Vector2(39,-7),Vector2(20,15),Vector2(0,23),Vector2(-20,15),Vector2(-39,-7)],mid)
		_facet([Vector2(-top,-57),Vector2(-25,-57),Vector2(-17,-6),Vector2(0,23),Vector2(-20,15),Vector2(-39,-7)],ink)
		_facet([Vector2(-top,-57),Vector2(-39,-57),Vector2(-29,-6),Vector2(-39,-7)],gold)
		_facet([Vector2(19,-57),Vector2(top,-57),Vector2(39,-7),Vector2(20,15),Vector2(0,23),Vector2(19,-8)],dark)
		_facet([Vector2(-top,-56),Vector2(34,-56),Vector2(-35,-31)],Color(gold,.31))
		draw_line(Vector2(-top-4,-59),Vector2(top+4,-59),ink,10.,true)
		draw_line(Vector2(-top-4,-63),Vector2(top+4,-63),gold,3.,true)
		match tier:
			0:
				draw_arc(Vector2(0,-22),13.,0.,TAU,32,gold,3.5,true)
				draw_circle(Vector2(0,-22),5.,gold,true,-1.,true)
			1:
				for y in [-32.,-19.]:
					draw_polyline([Vector2(-15,y),Vector2(0,y+11),Vector2(15,y)],gold,5.,true)
			_:
				_facet([Vector2(-19,-34),Vector2(-9,-23),Vector2(0,-39),Vector2(9,-23),Vector2(19,-34),Vector2(14,-12),Vector2(-14,-12)],gold)
				draw_line(Vector2(-14,-7),Vector2(14,-7),gold,3.,true)
		draw_set_transform(Vector2.ZERO)

static func _cup_ink(fund:int) -> Color:
	return Color("#ffcd68") if fund>=200 else (Color("#b7a0ff") if fund>=50 else Color("#81d6ed"))

# The event class is independent of its live prize pool.
static func _cup_class_fund(cup:Dictionary) -> int:
	if int(cup.get("format_version",0))==Aim.EVENING_VERSION:
		match int(cup.get("entry_fee",0)):
			0: return 10
			2: return 50
			5: return 200
	return Aim.prize_pool(cup)

static func _cup_title(_ui,fund:int) -> String:
	match fund:
		10: return "Кубок новичков"
		50: return "Кубок претендентов"
		200: return "Кубок мастеров"
		_: return "Ежедневный кубок"

static func _cup_status(_ui,status:String) -> String:
	match status:
		"OPEN": return "Запись открыта"
		"PENDING": return "Скоро"
		"STARTED","ACTIVE": return "Идёт турнир"
		"FINISHED","CHAMPION","ELIMINATED": return "Завершён"
		"CANCELLED": return "Отменён"
		"EXPIRED": return "Время вышло"
		_: return "Нет данных"

static func _cup_status_color(status:String) -> Color:
	match status:
		"OPEN": return GREEN
		"ACTIVE","STARTED": return ORANGE
		"CANCELLED","EXPIRED": return RED
		_: return MUTED

static func _cup_skin(fill:Color,x:int=0,y:int=0,radius:int=10,edge:Color=Color.TRANSPARENT) -> StyleBoxFlat:
	var skin:=StyleBoxFlat.new()
	skin.bg_color=fill
	skin.set_corner_radius_all(radius)
	skin.content_margin_left=x
	skin.content_margin_right=x
	skin.content_margin_top=y
	skin.content_margin_bottom=y
	if edge.a>0:
		skin.border_color=edge
		skin.set_border_width_all(1)
	return skin

static func _cup_section(parent:Control,fill:Color=PANEL,pad:int=16,gap:int=12) -> VBoxContainer:
	var box:=PanelContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel",_cup_skin(fill,pad,pad,12))
	parent.add_child(box)
	return column(box,gap)

static func _cup_rule(parent:Control) -> void:
	var rule:=ColorRect.new()
	rule.color=LINE
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rule.custom_minimum_size.y=1
	parent.add_child(rule)

static func _cup_chip(parent:Control,caption:String,ink:Color) -> void:
	var chip:=PanelContainer.new()
	chip.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	chip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override("panel",_cup_skin(PANEL.lerp(ink,.12),10,5,8))
	parent.add_child(chip)
	chip.add_child(fixed_label(caption,14,ink))

static func _cup_bar(parent:Control,value:float,maximum:float,ink:Color,height:int=6) -> ProgressBar:
	var bar:=meter(parent,value,maximum,height)
	bar.add_theme_stylebox_override("background",_cup_skin(LINE,0,0,3))
	bar.add_theme_stylebox_override("fill",_cup_skin(ink,0,0,3))
	return bar

static func _cup_art(parent:Control,fund:int,extent:float,large:bool=false) -> CupEmblem:
	var art:=CupEmblem.new()
	art.tier=2 if fund>=200 else (1 if fund>=50 else 0)
	art.ink=_cup_ink(fund)
	art.poster=large
	art.custom_minimum_size=Vector2(extent,extent)
	art.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(art)
	return art

static func _cup_info(parent:Control,key:String,value:String,tint:Color=WHITE) -> void:
	var info:=row(parent,10)
	var caption:=label(key,16,MUTED,true)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	info.add_child(caption)
	var result:=fixed_label(value,17,tint)
	result.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	result.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	info.add_child(result)

static func _cup_countdown(ui,reg:Dictionary,now:int) -> String:
	var status:=str(reg.get("status",""))
	if status not in ["OPEN","PENDING"]: return _cup_status(ui,status)
	var stamp:=int(reg["open"] if status=="PENDING" else reg["close"])
	var remaining:=maxi(0,stamp-now)
	var clock:="%02d:%02d"%[remaining/60,remaining%60]
	return "До записи "+clock if status=="PENDING" else "До старта "+clock

# The whole tile remains a native focusable button. All of its children
# are decorative and must pass pointer input through to the tile.
static func _cup_tile_passive(node:Node) -> void:
	if node is Control: node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in node.get_children(): _cup_tile_passive(child)

static func _cup_card(ui,parent:Control,event:Dictionary,selected:bool,now:int) -> void:
	var id:=str(event["id"])
	var compact:=float(ui.page_scroll.size.x)<1600.
	var class_fund:=_cup_class_fund(event)
	var ink:=_cup_ink(class_fund)
	var status:=str(event["status"])
	var capacity:=maxi(1,int(event["capacity"]))
	var enrolled:Array=event["roster"]
	var fee:=Aim.entry_fee(event)
	var frame:=PanelContainer.new()
	frame.name="AimCupCard_"+id
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	parent.add_child(frame)
	var pick:=Button.new()
	pick.name="AimCupSelect_"+id
	pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pick.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	pick.disabled=ui.match_busy or ui.activity_busy
	pick.pressed.connect(Callable(ui,"_aim_pick_cup").bind(id))
	var title:=_cup_title(ui,class_fund)
	var start:=Calendar.clock_text(int(event["close"])%1440)
	pick.tooltip_text="%s · %s\nЗапись с %s · старт %s"%[title,event["mode"],_cup_stamp(int(event["open"])),start]
	pick.accessibility_name="%s, %s. Старт %s. Заявок %d из %d."%[title,event["mode"],start,enrolled.size(),capacity]
	for mode in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var hovered:bool=mode in ["hover","pressed","hover_pressed"]
		var fill:=Color("#33261f") if selected else PANEL
		var edge:=ORANGE if selected else (LINE.lightened(.20) if hovered else Color.TRANSPARENT)
		var skin:=_cup_skin(fill.lightened(.04) if hovered else fill,0,0,12,edge)
		if selected: skin.set_border_width_all(2)
		if mode=="focus":
			skin=_cup_skin(Color.TRANSPARENT,0,0,12,WHITE)
			skin.set_border_width_all(2)
		pick.add_theme_stylebox_override(mode,skin)
	frame.add_child(pick)
	var margin:=MarginContainer.new()
	pick.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,10 if compact else 14)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,7 if compact else 10)
	var card:=column(margin,5 if compact else 8)
	var head:=row(card,7 if compact else 10)
	_cup_art(head,class_fund,40. if compact else 55.)
	var names:=column(head,2)
	names.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var heading:=strong_label(title,18 if compact else 21,WHITE)
	heading.clip_text=false
	heading.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	names.add_child(heading)
	var subtitle:="%s   ·   Старт %s" if compact else "%s   ·   BO1 → BO3   ·   Старт %s"
	names.add_child(label(subtitle%[event["mode"],start],15,ink))
	var phase:=column(head,2)
	phase.size_flags_horizontal=Control.SIZE_SHRINK_END
	phase.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var state:=_cup_status(ui,status)
	if status=="OPEN":
		if enrolled.has("you"): state="Ты в списке"
		elif enrolled.size()>=capacity: state="Мест нет"
	elif status=="STARTED" and enrolled.has("you"): state="Мой кубок"
	var tag:=fixed_label(state,14 if compact else 16,_cup_status_color(status))
	tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	phase.add_child(tag)
	var countdown:=fixed_label(_cup_countdown(ui,event,now),14,MUTED)
	countdown.name="AimCupCountdown"
	countdown.visible=status in ["OPEN","PENDING"]
	countdown.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	phase.add_child(countdown)
	var details:=row(card,7 if compact else 10)
	for item in [["Фонд","$%d"%Aim.prize_pool(event),WHITE],["Взнос","$%d"%fee if fee>0 else "Бесплатно",WHITE if fee>0 else GREEN],["Заявки" if compact else "Участники","%d / %d"%[enrolled.size(),capacity],WHITE]]:
		var field:=row(details,7)
		field.alignment=BoxContainer.ALIGNMENT_CENTER
		var description:=fixed_label(item[0],14,MUTED)
		description.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		field.add_child(description)
		field.add_child(fixed_label(item[1],18,item[2]))
	_cup_bar(card,float(enrolled.size()),float(capacity),ORANGE if selected else ink,5)
	_cup_tile_passive(margin)
	var needed:=margin.get_combined_minimum_size()
	pick.custom_minimum_size=Vector2(maxf(385. if compact else 455.,needed.x),maxf(96. if compact else 119.,needed.y))

static func cup_pairs(cup: Dictionary) -> Array:
	var stages: Array = []
	var capacity := int(cup.get("capacity",8))
	var entrants: Array = cup.get("roster", []).duplicate() if cup.get("roster", []) is Array else []
	for stage in range(Aim.rounds_for(capacity)):
		stages.append([])
		var played: Array = cup.get("results", []).filter(func(r) -> bool: return r is Dictionary and int(r.get("stage",-1)) == stage)
		var next: Array = []
		for i in range((capacity >> 1) >> stage):
			var pair := {"a": str(entrants[i*2]) if i*2 < entrants.size() else "", "b": str(entrants[i*2+1]) if i*2+1 < entrants.size() else "", "score":"—:—", "winner":""}
			var current: Array=cup.get("clock_slots",[])
			if i < played.size():
				pair = played[i]
			elif stage==int(cup.get("stage",-1)) and i<current.size() and not current[i].is_empty():
				pair=current[i]
			elif Aim.is_final(cup,stage):
				pair["best_of"] = 3
				if cup.get("status","")=="ACTIVE" and Aim.is_final(cup):
					var series := Aim.final_series(cup)
					if not series.is_empty():
						pair["a"] = series["a"]
						pair["b"] = series["b"]
						pair["score"] = "%d:%d" % series["wins"]
						pair["maps"] = series["maps"]
			# Add display metadata on a shallow copy, never mutate saved results.
			pair=pair.duplicate()
			pair["stage"]=stage
			pair["match_index"]=i
			stages[stage].append(pair)
			next.append(str(pair.get("winner","")))
		entrants = next
	return stages

# The complete bracket uses one coordinate system for all match cards
# and connectors; varying font metrics cannot displace the winner paths.

class CupTreeCanvas extends Control:
	const CARD_W := 334.0
	const CARD_H := 128.0
	const PITCH := 136.0
	const GAP := 32.0
	const HEAD := 35.0
	var stages: Array=[]
	var ink := Color("#ff993d")
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_PASS
		size_flags_horizontal=Control.SIZE_EXPAND_FILL
		resized.connect(arrange)
		queue_redraw()
	func card_width() -> float:
		var count:=maxi(1,stages.size())
		return clampf(floorf((size.x-(count-1)*GAP)/count),CARD_W,570.)
	func column_x(stage:int) -> float:
		var width:=card_width()
		var start:=maxf(0.,floorf((size.x-stages.size()*(width+GAP)+GAP)*.5))
		return start+stage*(width+GAP)
	func arrange() -> void:
		var width:=card_width()
		for stage in stages.size():
			var heading:=get_node_or_null("Round%d"%stage) as Label
			if is_instance_valid(heading):
				heading.position=Vector2(column_x(stage),0)
				heading.size=Vector2(width,HEAD-6)
			for index in stages[stage].size():
				var slot:=get_node_or_null("AimMatch_%d_%d"%[stage,index]) as Control
				if not is_instance_valid(slot): continue
				slot.position=match_center(stage,index)-Vector2(width,CARD_H)*.5
				slot.size=Vector2(width,CARD_H)
		queue_redraw()
	func match_center(stage:int,index:int) -> Vector2:
		var factor := float(1<<stage)
		return Vector2(column_x(stage)+card_width()*.5,HEAD+(float(index)+0.5)*PITCH*factor)
	func seat_y(stage:int,index:int,side:int) -> float:
		var seat:=get_node_or_null("AimMatch_%d_%d/Card/Players/Seat%d"%[stage,index,side]) as Control
		if not is_instance_valid(seat) or seat.size.y<=0.: return match_center(stage,index).y
		return roundf(seat.get_global_rect().get_center().y-global_position.y)
	func _draw() -> void:
		if stages.is_empty(): return
		var width:=card_width()
		# Distinct column lanes make a 64-person draw readable at a glance.
		for stage in range(stages.size()):
			var x := column_x(stage)
			var lane := Rect2(Vector2(x,0),Vector2(width,size.y))
			draw_rect(lane,Color(ink,0.035 if stage==stages.size()-1 else 0.015))
			draw_line(Vector2(x,HEAD-8),Vector2(x+width,HEAD-8),Color(ink,0.55 if stage==stages.size()-1 else 0.18),1.0,true)
		for stage in range(stages.size()-1):
			for i in range(stages[stage].size()):
				var src := match_center(stage,i)+Vector2(width*0.5,0)
				var dst := match_center(stage+1,i>>1)-Vector2(width*0.5,0)
				var middle := src.x+GAP*0.5
				var match_row: Dictionary=stages[stage][i]
				var winner := str(match_row.get("winner",""))
				var bye := bool(match_row.get("bye",false))
				var tint := Color("#3b516c") if winner.is_empty() else (Color("#ff993d") if winner=="you" else (Color("#7f9e97") if bye else ink))
				# Stop at each next-round input separately, rather than drawing
				# the two paths over one shared vertical segment.
				dst.y=seat_y(stage+1,i>>1,i%2)
				if not winner.is_empty():
					src.y=seat_y(stage,i,0 if winner==str(match_row.get("a","")) else 1)
				var points := PackedVector2Array([src,Vector2(middle,src.y),Vector2(middle,dst.y),dst])
				if not winner.is_empty(): draw_polyline(points,Color(tint,0.12),6.0,true)
				draw_polyline(points,tint,2.2 if not winner.is_empty() else 1.2,true)
				draw_circle(src,2.5,tint,true,-1.0,true)
				var tip:=dst-Vector2(1,0)
				draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-6,-4),tip+Vector2(-6,4)]),tint)

# Read-only navigation overview of the real canvas. No polling and no
# per-frame redraw: only data changes, resizing or scrollbar movement.
class CupMiniMap extends Control:
	var canvas: CupTreeCanvas
	var viewport_scroll: ScrollContainer
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		resized.connect(queue_redraw)
	func area() -> Rect2:
		return Rect2(Vector2(8,7),Vector2(maxf(1.0,size.x-16.0),maxf(1.0,size.y-14.0)))
	func _draw() -> void:
		if not is_instance_valid(canvas) or not is_instance_valid(viewport_scroll): return
		var field := area()
		var extent := canvas.size
		if extent.x<=0 or extent.y<=0: return
		var ratio := field.size/extent
		draw_style_box(_background(),Rect2(Vector2.ZERO,size))
		for stage in range(canvas.stages.size()):
			for i in range(canvas.stages[stage].size()):
				var pair: Dictionary=canvas.stages[stage][i]
				var center := field.position+canvas.match_center(stage,i)*ratio
				var own: bool=pair.get("a","")=="you" or pair.get("b","")=="you"
				var resolved: bool=not str(pair.get("winner","")).is_empty()
				var tint := Color("#ff993d") if own else (Color("#4cdba9") if resolved else Color("#4b576b"))
				var width := maxf(2.0,canvas.card_width()*ratio.x*0.78)
				var height := maxf(1.0,CupTreeCanvas.CARD_H*ratio.y*0.65)
				draw_rect(Rect2(center-Vector2(width,height)*0.5,Vector2(width,height)),tint)
		var horizontal := viewport_scroll.get_h_scroll_bar()
		var vertical := viewport_scroll.get_v_scroll_bar()
		# Hidden axes may retain the page length from the preceding layout.
		var origin := Vector2(horizontal.value if horizontal.visible else 0.,vertical.value if vertical.visible else 0.)
		var visible_size := Vector2(horizontal.page if horizontal.visible else extent.x,vertical.page if vertical.visible else extent.y).min(extent)
		var visible_box := Rect2(field.position+origin*ratio,visible_size*ratio).intersection(field)
		draw_rect(visible_box,Color(canvas.ink,0.12))
		draw_rect(visible_box,canvas.ink,false,1.5,true)
	func _background() -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color=Color("#101722")
		box.border_color=Color("#374359")
		box.set_border_width_all(1)
		box.set_corner_radius_all(6)
		return box
	func _gui_input(event:InputEvent) -> void:
		if not is_instance_valid(canvas) or not is_instance_valid(viewport_scroll): return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			_go(event.position)
			accept_event()
		elif event is InputEventMouseMotion and (event.button_mask&MOUSE_BUTTON_MASK_LEFT)!=0:
			_go(event.position)
			accept_event()
	func _go(point:Vector2) -> void:
		var field := area()
		var fraction := ((point-field.position)/field.size).clamp(Vector2.ZERO,Vector2.ONE)
		var pos := fraction*canvas.size
		viewport_scroll.scroll_horizontal=roundi(pos.x-viewport_scroll.get_h_scroll_bar().page*0.5)
		viewport_scroll.scroll_vertical=roundi(pos.y-viewport_scroll.get_v_scroll_bar().page*0.5)
		queue_redraw()

static func _round_captions(_ui,capacity: int) -> Array:
	var captions: Array=[]
	for stage in range(Aim.rounds_for(capacity)):
		var left := capacity>>stage
		match left:
			2: captions.append("Финал · BO3")
			4: captions.append("Полуфинал")
			8: captions.append("Четвертьфинал")
			_: captions.append("1/%d финала" % (left>>1))
	return captions

# Large brackets are interactive: draw the selected round only, or open
# the whole connected tree in a two-axis scroll area.
# Projection only: path indices come from the original draw, and the path
# stops at the actual elimination. Unknown future opponents stay unknown.
static func player_path(cup: Dictionary,stages: Array) -> Array:
	var roster: Array=cup.get("roster",[])
	var slot := roster.find("you")
	var path: Array=[]
	if slot<0: return path
	for stage in range(stages.size()):
		var index := slot>>(stage+1)
		if index>=stages[stage].size(): break
		var pair: Dictionary=stages[stage][index]
		path.append(pair)
		if not str(pair.get("winner","")).is_empty() and pair["winner"]!="you": break
	return path

static func _match_key(pair: Dictionary) -> String:
	return "%d:%d"%[int(pair.get("stage",0)),int(pair.get("match_index",0))]

# Include only rendered evidence, not the underlying full round histories.
static func _primary_faceit_elo(career: Dictionary,id: String) -> int:
	if id.is_empty() or id.begins_with("npc_alt_"): return -1
	if id=="you": return int(FaceitAccounts.value(career,"main","elo",-1))
	var person := FaceitAccounts.owner(career,id)
	if person.is_empty() or bool(person.get("faceit_no_account",false)): return -1
	return int(person.get("elo",-1))

static func _cup_participant_profile(ui,id:String) -> Dictionary:
	if id.is_empty(): return {}
	return ui.career if id=="you" else World.profile(ui.career,id)

# Cup results archive scores and entry fees, not historical FACEIT ratings.
# Never pass an absent account or a fabricated starting Elo to the rank helper.
static func _cup_faceit_badge(ui,parent:Control,id:String) -> HBoxContainer:
	var elo:=_primary_faceit_elo(ui.career,id)
	var group:=row(parent,6)
	group.name="AimCupPlayerFaceitLevel"
	group.size_flags_horizontal=Control.SIZE_SHRINK_END
	group.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	group.alignment=BoxContainer.ALIGNMENT_CENTER
	group.custom_minimum_size.x=111
	var tip:="FACEIT · нет данных об уровне"
	if elo>=100:
		var profile:=_cup_participant_profile(ui,id)
		var archived:=profile.has("retired_day") or bool(profile.get("retired",false))
		var badge:=FaceitBadge.make(elo,ui.ui_language=="ru",40.0)
		tip=("FACEIT · последний известный рейтинг" if archived else "FACEIT · текущий рейтинг")+"\n"+badge.tooltip_text
		badge.tooltip_text=tip
		group.add_child(badge)
	var rank:=column(group,0)
	rank.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	rank.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	rank.add_child(fixed_label("FACEIT",13,MUTED,65))
	var points:=fixed_label("%d ELO"%elo if elo>=100 else "—",15,WHITE if elo>=100 else MUTED,65)
	points.name="AimCupPlayerFaceitElo"
	rank.add_child(points)
	group.tooltip_text=tip
	group.mouse_filter=Control.MOUSE_FILTER_PASS
	return group

static func _cup_aim_record(career:Dictionary,id:String) -> Dictionary:
	var hub: Dictionary=career.get("aim_hub",{})
	var stats: Dictionary=hub if id=="you" else hub.get("npc_stats",{}).get(id,{})
	var played := maxi(0,int(stats.get("played",0)))
	var wins := clampi(int(stats.get("wins",0)),0,played)
	var modes: Dictionary=stats.get("mode_stats",{}) if stats.get("mode_stats",{}) is Dictionary else {}
	var mode_rows := {}
	for mode in ["RIFLE","PISTOL","AWP"]:
		var item: Dictionary=modes.get(mode,{})
		var count := maxi(0,int(item.get("played",0)))
		var won := clampi(int(item.get("wins",0)),0,count)
		mode_rows[mode]={"played":count,"wins":won,"winrate":100.0*float(won)/float(count) if count>0 else -1.0}
	return {"played":played,"wins":wins,"losses":played-wins,"winrate":100.0*float(wins)/float(played) if played>0 else -1.0,"modes":mode_rows}

static func _cup_aim_rating(ui,id:String) -> int:
	if id.is_empty(): return -1
	var profile:=_cup_participant_profile(ui,id)
	if profile.is_empty(): return -1
	# The hub already normalized this state. Do not rescan the active
	# tournament and registration for each portrait in a 64-player draw.
	var state:Dictionary=ui.career.get("aim_hub",{})
	if state.has("rating_version") and state.has("npc_delta") and state.has("elo"):
		return Aim._rating_from_state(state,profile)
	return Aim.rating(ui.career,profile)

static func _cup_player_signature(ui,id:String) -> Array:
	if id.is_empty(): return [id]
	var state:Dictionary=ui.career.get("aim_hub",{})
	var record:Dictionary=state if id=="you" else state.get("npc_stats",{}).get(id,{})
	return [id,_primary_faceit_elo(ui.career,id),_cup_aim_rating(ui,id),int(record.get("played",0)),int(record.get("wins",0))]

static func _cup_entrant_card(ui,parent:Control,id:String,seed:int) -> VBoxContainer:
	# A number denotes roster order, never a promised seed or opponent.
	var own:=id=="you"
	var card:=_cup_section(parent,Color("#33261f") if own else ALT,8,4)
	card.name="AimCupEntrant_%02d"%seed
	var main:=row(card,10)
	var position:=fixed_label("%02d"%seed,15,ORANGE if own else MUTED,25)
	position.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	main.add_child(position)
	avatar(main,ui,id,38)
	var identity:=column(main,2)
	identity.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var nick:=profile_link(ui,identity,id,name_for(ui,id),17,ORANGE if own else WHITE)
	nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var aim:=_cup_aim_rating(ui,id)
	var ratings:=row(identity,7)
	var aim_text:=label("AIM Elo  "+(str(aim) if aim>=0 else "—"),14,MUTED)
	aim_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	aim_text.name="AimCupAimElo"
	ratings.add_child(aim_text)
	var account:=_cup_faceit_badge(ui,main,id)
	account.name="AimCupFaceitLevel"
	var stats:=column(main,5)
	stats.size_flags_horizontal=Control.SIZE_SHRINK_END
	stats.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	stats.custom_minimum_size.x=152
	var record:=_cup_aim_record(ui.career,id)
	var played:=int(record["played"])
	var wins:=int(record["wins"])
	var win_text:="%.1f%% побед"%float(record["winrate"]) if played>0 else "Нет дуэлей"
	var wr:=fixed_label(win_text,15,GREEN if played>0 and wins*2>=played else MUTED)
	wr.name="AimCupAimWinrate"
	wr.mouse_filter=Control.MOUSE_FILTER_PASS
	var tips:=PackedStringArray(["Дуэли AIM: %d побед из %d"%[wins,played]])
	for mode in ["RIFLE","PISTOL","AWP"]:
		var part:Dictionary=record["modes"][mode]
		if int(part["played"])>0: tips.append("%s  %.1f%%  (%d/%d)"%[mode,part["winrate"],part["wins"],part["played"]])
	wr.tooltip_text="\n".join(tips)
	stats.add_child(wr)
	var bar:=_cup_bar(stats,float(wins),float(played),GREEN,4)
	bar.name="AimCupWinrateBar"
	bar.tooltip_text=wr.tooltip_text
	return card

static func _cup_bracket_player(ui,parent:Control,id:String,score:String,won:bool,empty_caption:String) -> HBoxContainer:
	var own:=id=="you"
	var strip:=row(parent,6)
	strip.custom_minimum_size.y=40
	strip.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if id.is_empty():
		var waiting:=label(empty_caption,15,MUTED)
		waiting.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		waiting.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		strip.add_child(waiting)
	else:
		avatar(strip,ui,id,32)
		var identity:=column(strip,0)
		identity.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var name_color:=ORANGE if own else (GREEN if won else WHITE)
		var nick:=profile_link(ui,identity,id,name_for(ui,id),17,name_color)
		nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var record:=_cup_aim_record(ui.career,id)
		var aim:=_cup_aim_rating(ui,id)
		var percent:="—" if int(record["played"])==0 else "%.1f%%"%float(record["winrate"])
		var prefix:="AIM Elo" if score.is_empty() else "AIM"
		var stats:=label("%s %s · %s"%[prefix,str(aim) if aim>=0 else "—",percent],14,MUTED)
		stats.name="AimCupPlayerAimWinrate"
		stats.tooltip_text="AIM Elo: %s · победы: %s\n%d побед, %d поражений"%[str(aim) if aim>=0 else "—",percent,record["wins"],record["losses"]]
		stats.mouse_filter=Control.MOUSE_FILTER_PASS
		identity.add_child(stats)
		_cup_faceit_badge(ui,strip,id)
	if not score.is_empty():
		var result:=fixed_label(score,20,GREEN if won else (MUTED if score=="—" else WHITE),32)
		result.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if score!="—":
			result.add_theme_stylebox_override("normal",_cup_skin(Color(GREEN,.12) if won else Color(BG,.42),2,3,6))
		strip.add_child(result)
	return strip

static func _pair_signature(pair: Dictionary,cup: Dictionary) -> Array:
	var scores: Array=[]
	for map_result in pair.get("maps",[]):
		scores.append([int(map_result.get("our_score",0)),int(map_result.get("enemy_score",0))])
	var projected: Array=cup.get("projected",[])
	return [pair.get("a",""),pair.get("b",""),pair.get("winner",""),pair.get("score",""),bool(pair.get("bye",false)),bool(pair.get("forfeit",false)),int(pair.get("best_of",1)),scores,pair.get("a","") in projected,pair.get("b","") in projected,int(pair.get("stage",-1))==int(cup.get("stage",-2)) and cup.get("status","")=="ACTIVE",bool(cup.get("display_live",false)) and int(pair.get("stage",-1))==int(cup.get("stage",-2)) and (pair.get("a","")=="you" or pair.get("b","")=="you")]

static func _bracket(ui,parent:Control,cup:Dictionary) -> void:
	var bracket := _cup_section(parent,PANEL,7,6)
	bracket.name="AimCupBracket"
	var stages := cup_pairs(cup)
	if stages.is_empty(): return
	var captions := _round_captions(ui,int(cup.get("capacity",8)))
	var ribbon := HFlowContainer.new()
	ribbon.name="AimBracketRibbon"
	ribbon.add_theme_constant_override("h_separation",5)
	ribbon.add_theme_constant_override("v_separation",4)
	var toolbar := row(bracket,7)
	var picker := OptionButton.new()
	picker.name="AimBracketRound"
	picker.custom_minimum_size.x=180
	picker.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	picker.fit_to_longest_item=false
	picker.add_item("Вся сетка")
	for caption in captions: picker.add_item(str(caption))
	picker.add_item("Мой путь")
	var event_key := str(cup.get("id","preview"))
	# A short draw fits on the finals screen, including both semifinals.
	# Larger fields open on the current stage instead of the full scroll.
	var selected:=0
	if str(ui.get_meta("AimBracketRoundEvent",""))==event_key:
		selected=int(ui.get_meta("AimBracketRoundIndex",0))
	elif stages.size()>3:
		selected=mini(int(cup.get("stage",0))+1,stages.size())
	elif stages.size()<=2 and (int(cup.get("stage",0))>=stages.size()-1 or not str(cup.get("champion","")).is_empty()):
		selected=stages.size()
	selected=clampi(selected,0,stages.size()+1)
	picker.select(selected)
	toolbar.add_child(picker)
	var previous := action(toolbar,"‹",func():
		var choice := maxi(0,picker.selected-1)
		picker.select(choice)
		picker.item_selected.emit(choice),false,false,31)
	previous.size_flags_horizontal=Control.SIZE_SHRINK_END
	previous.custom_minimum_size.x=38
	previous.tooltip_text="Предыдущий раунд"
	var following := action(toolbar,"›",func():
		var choice := mini(picker.item_count-1,picker.selected+1)
		picker.select(choice)
		picker.item_selected.emit(choice),false,false,31)
	following.size_flags_horizontal=Control.SIZE_SHRINK_END
	following.custom_minimum_size.x=38
	following.tooltip_text="Следующий раунд"
	var jump := action(toolbar,"Мой матч",func():
		var model: Dictionary=bracket.get_meta("cup_model",{})
		var rounds: Array=bracket.get_meta("cup_stages",[])
		var path := player_path(model,rounds)
		var choice := 1
		for pair in path:
			if pair.get("a","")=="you" or pair.get("b","")=="you":
				choice=int(pair["stage"])+1
		picker.select(choice)
		picker.item_selected.emit(choice)
		var scroll := bracket.find_child("AimBracketScroll",true,false) as ScrollContainer
		if is_instance_valid(scroll): scroll.set_deferred("scroll_vertical",0),false,false,31)
	jump.custom_minimum_size.x=114
	jump.tooltip_text="Перейти к последнему матчу с твоим участием"
	jump.size_flags_horizontal=Control.SIZE_SHRINK_END
	var mini_toggle := action(toolbar,"Мини-карта",Callable(),false,false,31)
	mini_toggle.name="AimBracketMiniToggle"
	mini_toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	mini_toggle.custom_minimum_size.x=132
	mini_toggle.tooltip_text="Обзор всей сетки. Нажми или перетащи для перехода к матчу."
	mini_toggle.toggle_mode=true
	mini_toggle.set_pressed_no_signal(bool(ui.get_meta("AimBracketMiniExpanded",false)))
	mini_toggle.toggled.connect(func(open: bool):
		ui.set_meta("AimBracketMiniExpanded",open)
		var map := bracket.find_child("AimBracketMiniMap",true,false) as Control
		if is_instance_valid(map): map.visible=open)
	var summary:=label("",15,MUTED)
	summary.name="AimBracketTotals"
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	summary.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	summary.mouse_filter=Control.MOUSE_FILTER_PASS
	toolbar.add_child(summary)
	var live:=fixed_label("",15,GREEN)
	live.name="AimBracketLiveStatus"
	live.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	live.mouse_filter=Control.MOUSE_FILTER_PASS
	toolbar.add_child(live)
	bracket.add_child(ribbon)
	var inspector := column(bracket,4)
	inspector.name="AimMatchInspector"
	inspector.hide()
	var target := column(bracket,0)
	target.name="AimBracketTarget"
	bracket.set_meta("cup_picker",picker)
	bracket.set_meta("cup_previous",previous)
	bracket.set_meta("cup_following",following)
	bracket.set_meta("cup_jump",jump)
	bracket.set_meta("cup_target",target)
	bracket.set_meta("cup_model",cup)
	bracket.set_meta("cup_stages",stages)
	picker.item_selected.connect(func(index:int):
		var model: Dictionary=bracket.get_meta("cup_model",{})
		var rounds: Array=bracket.get_meta("cup_stages",[])
		ui.set_meta("AimBracketRoundEvent",str(model.get("id","preview")))
		ui.set_meta("AimBracketRoundIndex",index)
		_sync_bracket(ui,bracket,model,rounds,index))
	_sync_bracket(ui,bracket,cup,stages,selected)

static func _bracket_items(cup:Dictionary,stages:Array,selection:int) -> Array:
	if selection==stages.size()+1: return player_path(cup,stages)
	if selection>0:
		var pairs: Array=stages[selection-1].duplicate()
		pairs.sort_custom(func(a:Dictionary,b:Dictionary) -> bool:
			var own_a: bool=a.get("a","")=="you" or a.get("b","")=="you"
			var own_b: bool=b.get("a","")=="you" or b.get("b","")=="you"
			return own_a if own_a!=own_b else int(a["match_index"])<int(b["match_index"]))
		return pairs
	var all: Array=[]
	for stage in stages: all.append_array(stage)
	return all

# Fit the bracket scroll to the actual tab viewport, not a percentage of
# the whole window. The bracket frame survives live refresh/reparenting.
class CupScrollBudget extends Node:
	var target: ScrollContainer
	var outer: ScrollContainer
	var pending: bool=false
	func _ready() -> void:
		target.item_rect_changed.connect(schedule)
		target.visibility_changed.connect(schedule)
		schedule()
	func bind(view: ScrollContainer) -> void:
		if outer!=view:
			if is_instance_valid(outer) and outer.resized.is_connected(schedule):
				outer.resized.disconnect(schedule)
			outer=view
			if is_instance_valid(outer): outer.resized.connect(schedule)
		schedule()
	func schedule() -> void:
		if pending or not is_inside_tree(): return
		pending=true
		fit.call_deferred()
	func fit() -> void:
		pending=false
		if not is_instance_valid(target) or not is_instance_valid(outer): return
		if not target.is_visible_in_tree() or not outer.is_ancestor_of(target): return
		var top:=target.get_global_rect().position.y-outer.get_global_rect().position.y+float(outer.scroll_vertical)
		var bar:=outer.get_h_scroll_bar()
		var reserve:=bar.size.y if bar.visible else 0.0
		var available:=maxf(168.0,floorf(outer.size.y-top-reserve-12.0))
		if absf(target.custom_minimum_size.y-available)>0.5: target.custom_minimum_size.y=available

static func _bind_cup_scroll_budget(bracket: Control,scroll: ScrollContainer) -> void:
	var ancestor: Node=bracket.get_parent()
	while is_instance_valid(ancestor) and not ancestor is ScrollContainer:
		ancestor=ancestor.get_parent()
	if not ancestor is ScrollContainer: return
	var budget:=scroll.get_node_or_null("AimCupScrollBudget") as CupScrollBudget
	if not is_instance_valid(budget):
		budget=CupScrollBudget.new()
		budget.name="AimCupScrollBudget"
		budget.target=scroll
		scroll.add_child(budget)
	budget.bind(ancestor as ScrollContainer)

static func _sync_bracket(ui,bracket:Control,cup:Dictionary,stages:Array,selection:int=-1) -> void:
	if stages.is_empty(): return
	var picker: OptionButton=bracket.get_meta("cup_picker")
	var previous: Button=bracket.get_meta("cup_previous")
	var following: Button=bracket.get_meta("cup_following")
	var jump: Button=bracket.get_meta("cup_jump")
	var target: Control=bracket.get_meta("cup_target")
	var captions := _round_captions(ui,int(cup.get("capacity",8)))
	if selection<0:
		selection=picker.selected
		if str(ui.get_meta("AimBracketRoundEvent",""))!=str(cup.get("id","")) and cup.get("status","")=="ACTIVE" and stages.size()>3:
			selection=mini(int(cup.get("stage",0))+1,stages.size())
	selection=clampi(selection,0,stages.size()+1)
	picker.select(selection)
	bracket.set_meta("cup_model",cup)
	bracket.set_meta("cup_stages",stages)
	previous.disabled=selection==0
	following.disabled=selection==stages.size()+1
	jump.disabled=player_path(cup,stages).is_empty()
	var ribbon := bracket.find_child("AimBracketRibbon",true,false) as HFlowContainer
	var progress_signature: Array=[]
	for stage in range(stages.size()):
		var played := 0
		var byes := 0
		for pair in stages[stage]:
			if bool(pair.get("bye",false)): byes+=1
			elif not str(pair.get("winner","")).is_empty(): played+=1
		progress_signature.append([played,byes,stages[stage].size(),int(cup.get("stage",-1))==stage])
	# On the tree the same stage totals live directly above each lane.
	# In a round or route view they become one-click round filters instead.
	ribbon.visible=selection>0
	var ribbon_key:=[selection,progress_signature]
	if ribbon.visible and ribbon.get_meta("revision",[])!=ribbon_key:
		for child in ribbon.get_children():
			ribbon.remove_child(child)
			child.queue_free()
		for stage in range(stages.size()):
			var r:Array=progress_signature[stage]
			var number:=stage+1
			var text:="%s   %d/%d"%[captions[stage],int(r[0])+int(r[1]),int(r[2])]
			var btn:=action(ribbon,text,func():
				picker.select(number)
				picker.item_selected.emit(number),false,selection==number,32)
			btn.clip_text=false
			btn.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
			btn.add_theme_stylebox_override("normal",_cup_skin(Color("#33261f") if selection==number else ALT,14,5,7,ORANGE if selection==number else Color.TRANSPARENT))
			if selection!=number and int(r[0])+int(r[1])==int(r[2]): btn.add_theme_color_override("font_color",GREEN)
			btn.tooltip_text="%s. Завершено: %d из %d, из них без игры: %d."%[captions[stage],int(r[0])+int(r[1]),int(r[2]),int(r[1])]
		ribbon.set_meta("revision",ribbon_key)
	_refresh_bracket_totals(ui,bracket,stages)
	_refresh_match_inspector(ui,bracket,cup,stages)
	var status := bracket.find_child("AimBracketLiveStatus",true,false) as Label
	var ended: bool=str(cup.get("status","")) in ["FINISHED","CHAMPION","ELIMINATED","EXPIRED","CANCELLED"]
	status.text="Архив" if ended else "● LIVE"
	status.tooltip_text="Итоговые результаты" if ended else "Обновляется по игровому времени"
	status.add_theme_color_override("font_color",MUTED if ended else GREEN)
	var mini_toggle := bracket.find_child("AimBracketMiniToggle",true,false) as Button
	if is_instance_valid(mini_toggle): mini_toggle.visible=selection==0
	var items := _bracket_items(cup,stages,selection)
	var keys: Array=[]
	for pair in items: keys.append(_match_key(pair))
	var layout_key: Array=[str(cup.get("id","")),int(cup.get("capacity",8)),selection]
	var scroll := target.find_child("AimBracketScroll",true,false) as ScrollContainer
	var same_layout: bool=is_instance_valid(scroll) and target.get_meta("layout_key",[])==layout_key
	var same_items: bool=same_layout and target.get_meta("keys",[])==keys
	var slots: Dictionary=target.get_meta("slots",{}) if same_layout else {}
	var fingerprints: Dictionary=target.get_meta("fingerprints",{}) if same_layout else {}
	var layout: Control=null
	if not same_layout:
		for child in target.get_children():
			target.remove_child(child)
			child.queue_free()
		scroll=ScrollContainer.new()
		scroll.name="AimBracketScroll"
		scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size.y=168.0
		scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
		target.add_child(scroll)
		if selection==0:
			var canvas := CupTreeCanvas.new()
			canvas.stages=stages
			canvas.ink=_cup_ink(_cup_class_fund(cup))
			canvas.custom_minimum_size=Vector2(stages.size()*(CupTreeCanvas.CARD_W+CupTreeCanvas.GAP)-CupTreeCanvas.GAP,CupTreeCanvas.HEAD+maxi(1,stages[0].size())*CupTreeCanvas.PITCH)
			scroll.add_child(canvas)
			layout=canvas
			var overview_map := CupMiniMap.new()
			overview_map.name="AimBracketMiniMap"
			overview_map.canvas=canvas
			overview_map.viewport_scroll=scroll
			overview_map.custom_minimum_size.y=48 if stages.size()<=3 else 68
			overview_map.visible=bool(ui.get_meta("AimBracketMiniExpanded",false))
			overview_map.tooltip_text="Нажми или перетащи, чтобы перемещаться по всей сетке"
			target.add_child(overview_map)
			target.move_child(overview_map,0)
			scroll.get_h_scroll_bar().value_changed.connect(func(_value:float):
				if is_instance_valid(overview_map): overview_map.queue_redraw())
			scroll.get_v_scroll_bar().value_changed.connect(func(_value:float):
				if is_instance_valid(overview_map): overview_map.queue_redraw())
			scroll.get_h_scroll_bar().changed.connect(overview_map.queue_redraw)
			scroll.get_v_scroll_bar().changed.connect(overview_map.queue_redraw)
			for stage in range(stages.size()):
				var h:=strong_label("",16,WHITE)
				h.name="Round%d"%stage
				h.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				h.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
				canvas.add_child(h)
		else:
			var grid := GridContainer.new()
			scroll.resized.connect(_fit_cup_grid.bind(scroll,grid))
			grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			grid.add_theme_constant_override("h_separation",8)
			grid.add_theme_constant_override("v_separation",8)
			scroll.add_child(grid)
			layout=grid
		target.set_meta("layout",layout)
	else:
		layout=target.get_meta("layout")
		if selection==0:
			var canvas := layout as CupTreeCanvas
			canvas.stages=stages
			canvas.queue_redraw()
			var current_map := target.get_node_or_null("AimBracketMiniMap") as CupMiniMap
			if is_instance_valid(current_map): current_map.queue_redraw()
	# Only add/remove a slot when the selected path changes. Stable match IDs
	# preserve the scroll container and unaffected clickable profile controls.
	for key in slots.keys():
		if key in keys: continue
		var old: Control=slots[key]
		layout.remove_child(old)
		old.queue_free()
		slots.erase(key)
		fingerprints.erase(key)
	for i in range(items.size()):
		var pair: Dictionary=items[i]
		var key := _match_key(pair)
		var slot: VBoxContainer=slots.get(key) as VBoxContainer
		if not is_instance_valid(slot):
			slot=VBoxContainer.new()
			slot.name="AimMatch_"+key.replace(":","_")
			slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			layout.add_child(slot)
			slots[key]=slot
		if selection>0 and not same_items: layout.move_child(slot,i)
		var signature := _pair_signature(pair,cup)
		signature.append_array(_cup_player_signature(ui,str(pair.get("a",""))))
		signature.append_array(_cup_player_signature(ui,str(pair.get("b",""))))
		var showcase:=selection==stages.size() and int(pair.get("best_of",1))==3
		if showcase and stages.size()>1:
			for feeder in stages[stages.size()-2]:
				signature.append(_pair_signature(feeder,cup))
				for side in ["a","b"]:
					signature.append(_cup_player_signature(ui,str(feeder.get(side,""))))
		if fingerprints.get(key,[])==signature: continue
		var was_present := fingerprints.has(key)
		for child in slot.get_children():
			slot.remove_child(child)
			child.queue_free()
		if selection==stages.size()+1:
			slot.add_child(strong_label(str(captions[int(pair["stage"])]),12,MUTED))
		if showcase: _cup_final_showcase(ui,slot,pair,cup,stages,bracket)
		else: _bracket_pair(ui,slot,pair,cup,bracket)
		fingerprints[key]=signature
		if was_present and slot.is_visible_in_tree() and not str(pair.get("winner","")).is_empty():
			slot.modulate=Color(1.0,1.0,1.0,0.78)
			slot.create_tween().tween_property(slot,"modulate:a",1.0,0.18)
	if selection==0:
		var tree:=layout as CupTreeCanvas
		for stage in stages.size():
			var h:=tree.get_node("Round%d"%stage) as Label
			var r:Array=progress_signature[stage]
			var count:=int(r[0])+int(r[1])
			h.text="%s    %d/%d"%[captions[stage],count,r[2]]
			h.add_theme_color_override("font_color",GREEN if count==int(r[2]) else (ORANGE if r[3] else WHITE))
			h.mouse_filter=Control.MOUSE_FILTER_PASS
			h.tooltip_text="Завершено: %d из %d. Без игры: %d."%[count,r[2],r[1]]
		if not same_items: tree.arrange()
	else:
		_fit_cup_grid(scroll,layout as GridContainer)
	if selection==stages.size()+1:
		var empty := layout.get_node_or_null("AimPathEmpty") as Label
		if items.is_empty() and not is_instance_valid(empty):
			empty=label("В этом кубке нет твоих матчей.",14,MUTED,true)
			empty.name="AimPathEmpty"
			empty.custom_minimum_size.x=220
			layout.add_child(empty)
		elif not items.is_empty() and is_instance_valid(empty):
			layout.remove_child(empty)
			empty.queue_free()
	target.set_meta("slots",slots)
	target.set_meta("fingerprints",fingerprints)
	target.set_meta("layout_key",layout_key)
	target.set_meta("keys",keys)
	_bind_cup_scroll_budget(bracket,scroll)


static func _fit_cup_grid(scroll:ScrollContainer,grid:GridContainer) -> void:
	if not is_instance_valid(grid) or not is_instance_valid(scroll): return
	var columns:=floori((scroll.size.x-12.)/(CupTreeCanvas.CARD_W+8.))
	grid.columns=clampi(columns,1,mini(4,maxi(1,grid.get_child_count())))

# An opening-round bye can be visible before the engine records it.
# Later rounds without a feeder result have no known opponent yet.
static func _cup_waits_for_bye(pair:Dictionary) -> bool:
	if int(pair.get("stage",-1))!=0 or not str(pair.get("winner","")).is_empty(): return false
	return str(pair.get("a","")).is_empty()!=str(pair.get("b","")).is_empty()

static func _cup_score_parts(pair:Dictionary) -> PackedStringArray:
	var parts:=str(pair.get("score","—:—")).split(":")
	if parts.size()!=2: return PackedStringArray(["—","—"])
	for i in 2: parts[i]=parts[i].strip_edges().trim_suffix(".0")
	return parts

# One final would otherwise stretch a single small bracket node from
# edge to edge. Use that space for both finalists and the two feeder pairs.
static func _cup_final_showcase(ui,parent:Control,pair:Dictionary,cup:Dictionary,stages:Array,bracket:Control) -> void:
	var fund:=_cup_class_fund(cup)
	var ink:=_cup_ink(fund)
	var hero:=_cup_section(parent,ALT,18,14)
	hero.name="AimCupFinal"
	var sides:=row(hero,16)
	var scores:=_cup_score_parts(pair)
	for i in 2:
		var id:=str(pair.get("a" if i==0 else "b",""))
		var player:=column(sides,8)
		player.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if id.is_empty():
			player.add_child(fixed_label("Финалист %d"%(i+1),22,MUTED))
			player.add_child(fixed_label("Победитель полуфинала %d"%(i+1),15,MUTED))
		else:
			var won:=str(pair.get("winner",""))==id
			var portrait:=row(player,0)
			portrait.alignment=BoxContainer.ALIGNMENT_CENTER
			avatar(portrait,ui,id,70)
			var link:=profile_link(ui,player,id,name_for(ui,id),22,ORANGE if id=="you" else WHITE)
			link.alignment=HORIZONTAL_ALIGNMENT_CENTER
			var elo:=_cup_aim_rating(ui,id)
			var stats:=_cup_aim_record(ui.career,id)
			var winrate:="%.1f%% побед"%stats["winrate"] if int(stats["played"])>0 else "Нет дуэлей"
			var aim:=fixed_label("AIM Elo  %s  ·  %s"%[str(elo) if elo>=0 else "—",winrate],15,MUTED)
			aim.name="AimCupPlayerAimWinrate"
			player.add_child(aim)
			var rank:=_cup_faceit_badge(ui,player,id)
			rank.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			if won: player.add_child(fixed_label("Чемпион",17,GOLD))
		if i==0:
			var series:=column(sides,6)
			series.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			series.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			var art:=_cup_art(series,fund,136.)
			art.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			var score:=" : ".join(scores)
			series.add_child(fixed_label(score,32,WHITE))
			var state:="Финал    ·    BO3"
			if pair.get("forfeit",false): state="Техническая победа"
			elif not str(pair.get("winner","")).is_empty(): state="Итог серии"
			elif pair.get("maps",[]).size()>0: state="Счёт серии"
			series.add_child(fixed_label(state,16,ink,205))
	var maps:=row(hero,10)
	var results:Array=pair.get("maps",[])
	for i in 3:
		var value:="—"
		if results.size()>i: value="%d : %d"%[int(results[i].get("our_score",0)),int(results[i].get("enemy_score",0))]
		var card:=_cup_section(maps,PANEL,11,3)
		card.add_child(fixed_label("Карта %d"%(i+1),15,MUTED))
		card.add_child(fixed_label(value,20,ink if value!="—" else MUTED))
	var inspect:=action(hero,"Подробности финала   ↗",func():
		bracket.set_meta("inspected_match",_match_key(pair))
		_refresh_match_inspector(ui,bracket,bracket.get_meta("cup_model",{}),bracket.get_meta("cup_stages",[])),false,false,37)
	inspect.name="AimInspectMatch"
	if stages.size()<2: return
	parent.add_child(strong_label("Полуфиналы",19,WHITE))
	var feeds:=row(parent,10)
	for previous in stages[stages.size()-2]:
		_bracket_pair(ui,feeds,previous,cup,bracket)

static func _bracket_pair(ui,parent:Control,pair:Dictionary,cup:Dictionary,bracket:Control=null) -> void:
	var mine:bool=pair.get("a","")=="you" or pair.get("b","")=="you"
	var bye:=bool(pair.get("bye",false))
	var finished:=not str(pair.get("winner","")).is_empty()
	var forfeit:=bool(pair.get("forfeit",false))
	var best_of:=int(pair.get("best_of",1))
	var stage:=int(pair.get("stage",0))
	var index:=int(pair.get("match_index",0))
	var current:=stage==int(cup.get("stage",-2)) and str(cup.get("status",""))=="ACTIVE"
	var playing:=current and mine and bool(cup.get("display_live",false)) and not finished
	var waiting:=not finished and not current
	var c:=_cup_section(parent,ACTIVE if mine else (PANEL.lerp(ALT,.38) if waiting else ALT),7,3)
	var frame:=c.get_parent() as Control
	frame.name="Card"
	c.name="Players"
	frame.custom_minimum_size=Vector2(CupTreeCanvas.CARD_W,CupTreeCanvas.CARD_H)
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if mine: frame.add_theme_stylebox_override("panel",_cup_skin(ACTIVE,7,7,9,ORANGE))
	elif waiting: frame.add_theme_stylebox_override("panel",_cup_skin(PANEL.lerp(ALT,.38),7,7,9,LINE))
	var head:=row(c,4)
	var caption:="Матч %02d   ·   BO%d"%[index+1,best_of]
	if is_instance_valid(bracket):
		var inspect:=action(head,caption+"   ↗",func():
			bracket.set_meta("inspected_match",_match_key(pair))
			_refresh_match_inspector(ui,bracket,bracket.get_meta("cup_model",{}),bracket.get_meta("cup_stages",[])),false,false,23)
		inspect.name="AimInspectMatch"
		inspect.alignment=HORIZONTAL_ALIGNMENT_LEFT
		inspect.tooltip_text="Открыть подробности матча"
		inspect.custom_minimum_size.x=146
		inspect.add_theme_font_size_override("font_size",15)
		inspect.add_theme_stylebox_override("normal",_cup_skin(Color.TRANSPARENT))
		inspect.add_theme_stylebox_override("hover",_cup_skin(LINE,3,1,6))
		inspect.add_theme_color_override("font_color",ORANGE if mine else WHITE)
	else:
		head.add_child(fixed_label(caption,14,MUTED))
	var status:="Ожидание"
	var tint:=MUTED
	if playing:
		status="В игре"
		tint=GREEN
	elif bye: status="Без игры"
	elif _cup_waits_for_bye(pair): status="Нет пары"
	elif forfeit:
		status="Неявка"
		tint=RED
	elif finished:
		status="Сыгран"
		tint=GREEN
	elif current:
		status="Твой матч" if mine else "Готов"
		tint=ORANGE if mine else SKY
	var tag:=fixed_label(status,14,tint)
	tag.name="AimCupMatchState"
	tag.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if tint!=MUTED:
		tag.add_theme_stylebox_override("normal",_cup_skin(Color(tint,.11),8,2,6))
	head.add_child(tag)
	if best_of==3 and not pair.get("maps",[]).is_empty():
		var map_scores:=PackedStringArray()
		for result in pair["maps"]:
			map_scores.append("%d:%d"%[result["our_score"],result["enemy_score"]])
		tag.mouse_filter=Control.MOUSE_FILTER_PASS
		tag.tooltip_text="Счёт по картам: "+"  /  ".join(map_scores)
	var scores:=_cup_score_parts(pair)
	for i in 2:
		var id:=str(pair.get("a" if i==0 else "b",""))
		var won:=not id.is_empty() and id==str(pair.get("winner",""))
		# A later round with two undecided feeders is not a double bye.
		var empty:="Без соперника" if bye or stage==0 else "Победитель матча %02d"%(index*2+i+1)
		var seat:=_cup_bracket_player(ui,c,id,scores[i],won,empty)
		seat.name="Seat%d"%i
		var canvas:=parent.get_parent() as CupTreeCanvas
		if is_instance_valid(canvas): seat.resized.connect(canvas.queue_redraw)
		if i==0: _cup_rule(c)

static func _refresh_bracket_totals(ui,bracket:Control,stages:Array) -> void:
	var totals := bracket.find_child("AimBracketTotals",true,false) as Label
	if not is_instance_valid(totals): return
	var matches:=0
	var played:=0
	var byes:=0
	var forfeits:=0
	for stage in stages:
		for pair in stage:
			matches+=1
			if bool(pair.get("bye",false)): byes+=1
			elif bool(pair.get("forfeit",false)): forfeits+=1
			elif not str(pair.get("winner","")).is_empty(): played+=1
	var revision: Array=[matches,played,byes,forfeits]
	if totals.get_meta("revision",[])==revision: return
	totals.set_meta("revision",revision)
	var parts:=PackedStringArray(["Сыграно: %d"%played])
	if byes>0: parts.append("Без игры: %d"%byes)
	if forfeits>0: parts.append("Неявки: %d"%forfeits)
	parts.append("Осталось: %d"%(matches-played-byes-forfeits))
	totals.text="    ·    ".join(parts)
	totals.tooltip_text=totals.text+"\nОранжевый контур отмечает твои матчи. Зелёный счёт показывает победителя."

# Details are projected only from rounds in the recorded result.
static func _refresh_match_inspector(ui,bracket:Control,cup:Dictionary,stages:Array) -> void:
	var inspector := bracket.find_child("AimMatchInspector",true,false) as Control
	if not is_instance_valid(inspector): return
	var key := str(bracket.get_meta("inspected_match",""))
	if key.is_empty():
		inspector.hide()
		return
	var match_row: Dictionary={}
	for stage in stages:
		for pair in stage:
			if _match_key(pair)==key:
				match_row=pair
				break
		if not match_row.is_empty(): break
	if match_row.is_empty():
		inspector.hide()
		return
	var round_history: Array=[match_row.get("rounds",[])]
	for map_result in match_row.get("maps",[]): round_history.append(map_result.get("rounds",[]))
	var signature := [key,_pair_signature(match_row,cup),round_history]
	for side in ["a","b"]:
		signature.append(_cup_player_signature(ui,str(match_row.get(side,""))))
	if inspector.get_meta("revision",[])==signature:
		inspector.show()
		return
	inspector.set_meta("revision",signature)
	for child in inspector.get_children():
		inspector.remove_child(child)
		child.queue_free()
	# Keep the draw in place when opening a result. The round strip sits
	# beside the score on wide screens and flows beneath it only if needed.
	var panel:=_cup_section(inspector,ALT,8,0)
	var bar:=row(panel,10)
	var flow:=HFlowContainer.new()
	flow.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation",16)
	flow.add_theme_constant_override("v_separation",5)
	bar.add_child(flow)
	var top:=row(flow,12)
	top.size_flags_stretch_ratio=2.2
	top.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var captions:=_round_captions(ui,int(cup.get("capacity",8)))
	var heading:=column(top,0)
	heading.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	heading.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var title:=fixed_label(str(captions[int(match_row["stage"])]),15,WHITE)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	heading.add_child(title)
	heading.add_child(label("Матч %02d"%[int(match_row["match_index"])+1],15,MUTED))
	var close:=action(bar,"×",func():
		bracket.set_meta("inspected_match","")
		inspector.hide(),false,false,28)
	close.custom_minimum_size.x=32
	close.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	close.tooltip_text="Закрыть подробности"
	var versus:=row(top,10)
	var score:=_cup_score_parts(match_row)
	var bye:=bool(match_row.get("bye",false))
	var waiting_bye:=_cup_waits_for_bye(match_row)
	var forfeited:=bool(match_row.get("forfeit",false))
	var colors:=[Color("#70ddcd"),Color("#beabff")]
	for side in 2:
		var id:=str(match_row.get("a" if side==0 else "b",""))
		var winner:=not id.is_empty() and id==str(match_row.get("winner",""))
		var team:=row(versus,7)
		var points:=fixed_label(score[side],25,GREEN if winner else WHITE,38)
		points.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if not id.is_empty():
			team.alignment=BoxContainer.ALIGNMENT_END if side==0 else BoxContainer.ALIGNMENT_BEGIN
			var identity:=column(team,1)
			identity.custom_minimum_size.x=136
			identity.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			identity.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			var person:=profile_link(ui,identity,id,name_for(ui,id),18,colors[side])
			person.alignment=HORIZONTAL_ALIGNMENT_RIGHT if side==0 else HORIZONTAL_ALIGNMENT_LEFT
			var aim:=_cup_aim_rating(ui,id)
			var points_aim:=label("AIM Elo  "+(str(aim) if aim>=0 else "—"),14,MUTED)
			points_aim.horizontal_alignment=person.alignment
			identity.add_child(points_aim)
			var rank:=_cup_faceit_badge(ui,team,id)
			avatar(team,ui,id,32)
			if side==0: team.move_child(rank,0)
		else:
			var wait:=label("Без соперника" if bye or waiting_bye else "Соперник не определён",16,MUTED)
			wait.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			wait.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT if side==0 else HORIZONTAL_ALIGNMENT_LEFT
			wait.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			team.add_child(wait)
		team.add_child(points)
		if side==0:
			versus.add_child(fixed_label(":",20,MUTED))
		else:
			team.move_child(points,0)
			if not id.is_empty():
				team.move_child(team.get_child(-1),1)
	var details:=column(flow,2)
	details.custom_minimum_size.x=360
	details.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if bye:
		details.add_child(label("Проход без соперника. Карта не игралась.",15,MUTED,true))
	elif waiting_bye:
		details.add_child(label("Нет пары. Проход без игры подтвердится при обновлении сетки.",15,MUTED,true))
	else:
		# A forfeited BO3 can still contain real earlier maps.
		if forfeited:
			var winner:=str(match_row.get("winner",""))
			var caption:="Техническая победа: %s. Соперник не вышел на матч."%name_for(ui,winner) if not winner.is_empty() else "Неявка на матч."
			details.add_child(label(caption,15,MUTED,true))
		var maps:Array=match_row.get("maps",[])
		if maps.is_empty() and not match_row.get("rounds",[]).is_empty():
			maps=[{"rounds":match_row["rounds"]}]
		var has_rounds:=false
		for i in maps.size():
			var record:Dictionary=maps[i]
			var rounds:Array=record.get("rounds",[])
			if rounds.is_empty(): continue
			has_rounds=true
			var track:=row(details,3)
			var map_score:="%d : %d"%[int(record["our_score"]),int(record["enemy_score"])] if record.has("our_score") and record.has("enemy_score") else ""
			var legend:=fixed_label("Карта %d    %s"%[i+1,map_score],15,MUTED,120 if not map_score.is_empty() else 66)
			legend.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
			legend.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			track.add_child(legend)
			var total:=[0,0]
			for j in rounds.size():
				var side:=int(rounds[j])
				if side not in [0,1]: continue
				total[side]+=1
				var tile:=ColorRect.new()
				tile.color=colors[side]
				tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				tile.size_flags_vertical=Control.SIZE_SHRINK_CENTER
				tile.custom_minimum_size=Vector2(4,16)
				var winner_id:=str(match_row.get("a" if side==0 else "b",""))
				tile.tooltip_text="Раунд %d   ·   %s   ·   %d : %d"%[j+1,name_for(ui,winner_id),total[0],total[1]]
				track.add_child(tile)
		if not has_rounds and not forfeited:
			var blank:="История раундов не сохранилась." if not match_row.get("winner","").is_empty() else "Раунды появятся после завершения карты."
			details.add_child(label(blank,15,MUTED,true))
	inspector.show()

static func _cup_stamp(stamp: int) -> String:
	return Calendar.date_text(floori(float(stamp)/1440.0)+1)+" "+Calendar.clock_text(stamp%1440)

# Read the actual settled tournament ledger, without calling daily_events()
# or simulating anything from a UI refresh.
static func _confirmed_bracket(reg: Dictionary,bracket: Dictionary) -> bool:
	if reg.get("status","") not in ["STARTED","FINISHED"] or bracket.is_empty(): return false
	if str(bracket.get("id","legacy"))!=str(reg.get("id","legacy")): return false
	var confirmed: Array=reg.get("roster",[])
	var draw: Variant=bracket.get("roster",[])
	if not draw is Array: return false
	# Linear set equality, including a duplicate check on both ledgers.
	var accepted:={}
	for raw in confirmed:
		var id:=str(raw)
		if id.is_empty(): continue
		if accepted.has(id): return false
		accepted[id]=true
	if accepted.size()<2: return false
	for raw in draw:
		var id:=str(raw)
		if not id.is_empty() and not accepted.erase(id): return false
	return accepted.is_empty()

static func _cup_play_message(reason:String) -> String:
	# Common calendar messages already have translations in the shared UI.
	if reason.begins_with("Team practice at "):
		return "Командная тренировка в %s. Оставь время на неё."%reason.get_slice(" ",3).trim_suffix(".")
	match reason:
		"Reserve energy for the next team practice.": return "Оставь энергию на командную тренировку."
		"Amateur cup scheduled at 18:00. Leave time for it.": return "В 18:00 любительский кубок. Оставь время на него."
		_: return SharedSkin.translate(reason)

static func _cup_view_data(ui) -> Dictionary:
	var s: Dictionary=ui.career.get("aim_hub",{})
	var events: Array=s.get("daily_cups",[])
	var reg: Dictionary={}
	for event in events:
		if str(event.get("id",""))==ui.aim_cup_id:
			reg=event
			break
	if reg.is_empty():
		for event in events:
			if event.get("roster",[]).has("you") and event.get("status","") in ["OPEN","STARTED"]:
				reg=event
				break
	if reg.is_empty():
		for event in events:
			if event.get("status","") in ["OPEN","PENDING"]:
				reg=event
				break
	if reg.is_empty() and not events.is_empty(): reg=events.back()
	if reg.is_empty(): return {}
	ui.aim_cup_id=str(reg["id"])
	var cup: Dictionary=s.get("cup",{})
	var frozen: Dictionary=ui.get_meta("aim_display_cup",{})
	var display_live: bool=ui.activity_busy and ui.activity_name=="AIM_DUEL" and not frozen.is_empty()
	if display_live and str(frozen.get("id",""))==str(reg["id"]):
		cup=frozen
		reg=reg.duplicate()
		reg["status"]="STARTED"
		var presented: Array=events.duplicate()
		for index in range(presented.size()):
			if str(presented[index].get("id",""))==str(reg["id"]): presented[index]=reg
		events=presented
	var active: bool=cup.get("status","")=="ACTIVE" and str(cup.get("id","legacy"))==str(reg["id"])
	var bracket: Dictionary=cup if active else reg.get("bracket",{})
	# An old cached or projected bracket must never override the registration ledger.
	var preview := not _confirmed_bracket(reg,bracket)
	# An unopened draw only needs the public ledger. No preview seeding,
	# candidate reads or random duel creation during a clock refresh.
	bracket={} if preview else bracket.duplicate()
	bracket["display_live"]=display_live and active
	var reason := "ACTIVE_CUP" if active else Aim.entry_reason_for(ui.career,reg,s)
	var now := (int(ui.career.get("day",1))-1)*1440+int(ui.career.get("calendar",{}).get("minute",0))
	var busy:bool=ui.match_busy or ui.activity_busy
	var play_reason:=""
	var walkover:=false
	if active:
		# _aim_play advances byes and already-settled finals directly.
		# Only a real duel needs the full calendar reservation.
		var opponent:=Aim.next_opponent(cup)
		walkover=opponent.is_empty() or World.profile(ui.career,opponent).is_empty()
		if Aim.is_final(cup):
			var series:=Aim.final_series(cup)
			walkover=walkover or series.is_empty() or maxi(int(series["wins"][0]),int(series["wins"][1]))>=2
		if not busy:
			if cup.get("awaiting_round",false):
				play_reason="Остальные матчи ещё идут. Продвинь время до следующего раунда."
			elif not walkover:
				play_reason=Aim.cup_start_block(ui.career,cup)
				if play_reason.is_empty(): play_reason=_cup_play_message(Calendar.reason(ui.career,"AIM_DUEL",true,Calendar.AIM_MAX_MINUTES))
	var blocked:=busy or not play_reason.is_empty()
	return {"state":s,"events":events,"reg":reg,"cup":cup,"active":active,"bracket":bracket,"preview":preview,
		"reason":reason,"blocked":blocked,"play_reason":play_reason,"walkover":walkover,"now":now}

static func _cup_view_revision(ui,data:Dictionary) -> Array:
	var own_faceit:=_primary_faceit_elo(ui.career,"you")
	# A synchronous probe can compare the current membership directly against
	# the previous owned snapshot. Only copy live arrays when keeping it.
	var rosters: Array=[]
	var revision: Array=[own_faceit,rosters]
	for event in data["events"]:
		var id:=str(event["id"])
		var status:=str(event["status"])
		var roster: Variant=event["roster"]
		rosters.append(roster if roster is Array else roster.duplicate())
		revision.append([id,status,Aim.prize_pool(event)])
	for raw_id in data["reg"].get("roster",[]):
		var id := str(raw_id)
		var participant: Dictionary=data["state"] if id=="you" else data["state"].get("npc_stats",{}).get(id,{})
		var faceit:=own_faceit if id=="you" else _primary_faceit_elo(ui.career,id)
		revision.append([id,faceit,int(participant.get("played",0)),int(participant.get("wins",0)),int(data["state"].get("npc_delta",{}).get(id,0))])
	var bracket: Dictionary=data["bracket"]
	# Only read the settled records. Building the entire projected tree on
	# every minute tick used to duplicate work even when nothing had changed.
	var state:Dictionary=data["state"]
	var results:Array=bracket.get("results",[])
	var series:Variant=bracket.get("final_series",{})
	var draw_roster: Variant=bracket.get("roster",[])
	rosters.append(draw_roster if draw_roster is Array else draw_roster.duplicate())
	revision.append([data["reg"]["id"],data["reason"],data["blocked"],data["play_reason"],data["walkover"],
		data["active"],data["preview"],bracket.get("champion",""),bracket.get("status",""),bracket.get("stage",-1),
		bracket.get("capacity",0),bracket.get("next_round_at",-1),bracket.get("prize",-1),bracket.get("display_live",false),
		results.size(),results.hash(),hash(series),hash(bracket.get("clock_slots",[])),bracket.get("deadline_stamp",-1),int(state.get("played",0)),int(state.get("wins",0)),int(state.get("elo",0))])
	return revision


static func _own_cup_revision_rosters(revision: Array) -> void:
	var rosters: Array=revision[1]
	for index in range(rosters.size()):
		# Keep the old shallow snapshot semantics. Legal rosters store IDs;
		# any legacy non-array container was copied during projection.
		if rosters[index] is Array: rosters[index]=rosters[index].duplicate()

static func _cups(ui,page:Control,_s:Dictionary) -> void:
	var host := column(page,9)
	host.name="AimCupLiveHost"
	_refresh_cup_host(ui,host)

static func cup_host(ui) -> Control:
	if ui.active_page!="AIM" or ui.aim_tab!="CUPS" or not is_instance_valid(ui.page_container): return null
	return ui.page_container.find_child("AimCupLiveHost",true,false) as Control


# Called by settled clock updates, signup/withdraw and map completion.
# No timer invokes the simulation engine. Unchanged clock ticks touch labels.
static func refresh_cups(ui) -> bool:
	var host := cup_host(ui)
	if not is_instance_valid(host): return false
	_refresh_cup_host(ui,host)
	var busy: bool=ui.match_busy or ui.activity_busy
	if host.get_meta("cup_busy",not busy)!=busy:
		host.set_meta("cup_busy",busy)
		for tab in TABS:
			var button:=ui.page_container.find_child("AimTab"+tab,true,false) as Button
			if is_instance_valid(button): button.disabled=busy
		for key in ["AimBrowserClose","AimDevelopment"]:
			var extra:=ui.page_container.find_child(key,true,false) as Button
			if is_instance_valid(extra): extra.disabled=busy
	var rating:=int(ui.career.get("aim_hub",{}).get("elo",0))
	if int(host.get_meta("cup_header_rating",-1))!=rating:
		host.set_meta("cup_header_rating",rating)
		var elo:=ui.page_container.find_child("AimHeroElo",true,false) as Label
		if is_instance_valid(elo): elo.text="AIM Elo  %d"%rating
	return true

static func _refresh_cup_host(ui,host:Control) -> void:
	var data := _cup_view_data(ui)
	if data.is_empty():
		if host.get_meta("cup_revision",[])!=["empty"]:
			for child in host.get_children():
				host.remove_child(child)
				child.queue_free()
			host.set_meta("cup_revision",["empty"])
			_cup_section(host).add_child(label("На сегодня кубков нет.",18,MUTED))
		return
	var revision := _cup_view_revision(ui,data)
	if host.get_meta("cup_revision",[])!=revision:
		var old: Control=host.find_child("AimCupBracket",true,false) as Control
		if is_instance_valid(old) and not old.has_meta("cup_picker"): old=null
		var old_frame: Control=null
		var old_scroll := Vector2i.ZERO
		var old_scroll_node: ScrollContainer=null
		var key := str(data["reg"]["id"])
		if is_instance_valid(old) and not ui.activity_busy:
			var picker := old.find_child("AimBracketRound",true,false) as OptionButton
			if is_instance_valid(picker) and picker.get_popup().visible: return
		# Freeze the new signature before detaching or drawing controls.
		_own_cup_revision_rosters(revision)
		if is_instance_valid(old) and str(host.get_meta("cup_event",""))==key and not data["preview"] and int(old.get_meta("cup_model",{}).get("capacity",0))==int(data["bracket"].get("capacity",0)):
			var scroll := old.find_child("AimBracketScroll",true,false) as ScrollContainer
			if is_instance_valid(scroll):
				old_scroll_node=scroll
				old_scroll=Vector2i(scroll.scroll_horizontal,scroll.scroll_vertical)
			old_frame=old.get_parent() as Control
			old_frame.get_parent().remove_child(old_frame)
		for child in host.get_children():
			host.remove_child(child)
			child.queue_free()
		_draw_cups(ui,host,data,old_frame)
		if is_instance_valid(old_frame):
			var scroll := old_frame.find_child("AimBracketScroll",true,false) as ScrollContainer
			if is_instance_valid(scroll) and scroll==old_scroll_node:
				scroll.set_deferred("scroll_horizontal",old_scroll.x)
				scroll.set_deferred("scroll_vertical",old_scroll.y)
		host.set_meta("cup_revision",revision)
		host.set_meta("cup_event",key)
	elif int(host.get_meta("cup_minute",-1))!=int(data["now"]):
		for event in data["events"]:
			if event.get("status","") not in ["OPEN","PENDING"]: continue
			var card := host.find_child("AimCupCard_"+str(event["id"]),true,false) as Control
			if not is_instance_valid(card): continue
			var countdown := card.find_child("AimCupCountdown",true,false) as Label
			if is_instance_valid(countdown): countdown.text=_cup_countdown(ui,event,int(data["now"]))
	host.set_meta("cup_minute",int(data["now"]))
	if data["bracket"].get("display_live",false):
		var progress:=host.find_child("AimCupMapProgress",true,false) as ProgressBar
		if is_instance_valid(progress): progress.value=float(ui.activity_progress)

static func _cup_limit(reg:Dictionary) -> String:
	if str(reg.get("eligibility_band",""))=="ROOKIE": return "Для новичков"
	if int(reg.get("max_elo",0))>0: return "До %d AIM Elo"%int(reg["max_elo"])
	return "Открытый кубок"

static func _cup_schedule(parent:Control,reg:Dictionary,ink:Color) -> void:
	var steps:=[["Начало записи",int(reg["open"])],["Жеребьёвка",int(reg["close"])]]
	if reg.has("deadline_stamp"): steps.append(["Явка до" if int(reg.get("format_version",0))==Aim.EVENING_VERSION else "Сыграть до",int(reg["deadline_stamp"])])
	var rail:=Control.new()
	rail.custom_minimum_size.y=20
	rail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(rail)
	var count:=steps.size()
	var active:=0 if reg["status"]=="PENDING" else 1
	rail.draw.connect(func():
		var pitch:=rail.size.x/count
		for index in count:
			var point:=Vector2((index+.5)*pitch,10.)
			var color:=ink if index==active else (GREEN if index<active else MUTED)
			if index<count-1:
				rail.draw_line(point+Vector2(12.,0.),point+Vector2(pitch-12.,0.),Color(color,.4) if index<active else LINE,2.,true)
			if index==active: rail.draw_arc(point,9.,0.,TAU,32,Color(ink,.55),1.6,true)
			rail.draw_circle(point,4.5,color,true,-1.,true))
	rail.resized.connect(rail.queue_redraw)
	var dates:=row(parent,0)
	for i in steps.size():
		var step:Array=steps[i]
		var part:=column(dates,3)
		var stamp:=int(step[1])
		var display:=Calendar.clock_text(stamp%1440)
		if stamp/1440!=int(reg["open"])/1440: display=_cup_stamp(stamp)
		part.add_child(fixed_label(display,23,ink if i==active else (GREEN if i<active else WHITE)))
		part.add_child(fixed_label(str(step[0]),15,MUTED))

static func _cup_registration(ui,parent:Control,data:Dictionary) -> void:
	var reg:Dictionary=data["reg"]
	var reason:=str(data["reason"])
	var status:=str(reg["status"])
	var entered:bool=reg["roster"].has("you")
	var fee:=Aim.entry_fee(reg)
	var played:=mini(5,int(data["state"].get("played",0)))
	var busy:bool=ui.match_busy or ui.activity_busy
	var messages:={
		"INJURED":"Из-за травмы пока нельзя участвовать.",
		"NO_MONEY":"На взнос не хватает денег.",
		"REGISTERED":"Место за тобой. Если планы сменятся, отмени заявку до старта. При занятости на жеребьёвке взнос вернётся.",
		"BUSY":"Сначала закончи текущую игру или поиск.",
		"COMPLETED":"Для тебя турнир завершён.",
		"FULL":"Все места заняты.",
		"CLOSED":"Запись закрыта.",
		"NOT_OPEN":"Запись с "+_cup_stamp(int(reg["open"])),
		"QUALIFICATION":"Для участия сыграй 5 дуэлей в AIM HUB.",
		"ACTIVE_CUP":"Ты уже участвуешь в другом кубке.",
		"RATING_LIMIT":"Выбери кубок без ограничения по рейтингу." if reg.get("eligibility_band","")!="ROOKIE" else "Этот кубок только для новичков. Выбери открытый кубок."
	}
	var title:="Заявка принята" if entered and status=="OPEN" else "Регистрация"
	parent.add_child(strong_label(title,20,WHITE))
	if status=="OPEN" and entered:
		var leave:=action(parent,"Отменить заявку",Callable(ui,"_aim_leave_cup"),false,false,40)
		leave.name="AimCupWithdraw"
		leave.disabled=busy
		if fee>0: leave.tooltip_text="До старта можно отменить заявку и вернуть взнос."
	else:
		var caption:="Записаться   ·   $%d"%fee if fee>0 else "Записаться бесплатно"
		var enter:=action(parent,caption,Callable(ui,"_aim_enter_cup"),true,false,42)
		enter.name="AimCupEnter"
		enter.disabled=busy or not reason.is_empty()
		if fee>0: enter.tooltip_text="Списание при записи. Возврат при выходе до старта или отмене кубка."
	if not reason.is_empty():
		var ink:=GREEN if reason=="REGISTERED" else (MUTED if reason=="NOT_OPEN" else ORANGE)
		parent.add_child(label(str(messages.get(reason,reason)),16,ink,true))
	elif fee>0:
		parent.add_child(label("Взнос спишется при записи. До старта его можно вернуть.",15,MUTED,true))
	if reason=="ACTIVE_CUP":
		for other in data["events"]:
			if other.get("id","")==reg["id"] or other.get("status","") not in ["OPEN","STARTED"] or not other.get("roster",[]).has("you"): continue
			var resume:=action(parent,"Перейти к моему кубку   →",Callable(ui,"_aim_pick_cup").bind(str(other["id"])),false,false,35)
			resume.disabled=busy
			break
	_cup_rule(parent)
	_cup_info(parent,"Категория",_cup_limit(reg))
	_cup_info(parent,"Дуэли для участия","%d / 5"%played,GREEN if played>=5 else WHITE)
	_cup_bar(parent,played,5,GREEN if played>=5 else ORANGE,5)
	if played<5 and not entered:
		var duels:=action(parent,"Перейти к дуэлям   →",Callable(ui,"_aim_switch_tab").bind("DUELS"),false,false,35)
		duels.disabled=busy

static func _cup_play_panel(ui,parent:Control,data:Dictionary) -> void:
	var cup:Dictionary=data["cup"]
	var final:=Aim.is_final(cup)
	var names:=_round_captions(ui,int(cup["capacity"]))
	var stage:=clampi(int(cup.get("stage",0)),0,names.size()-1)
	var live:=bool(data["bracket"].get("display_live",false))
	var walkover:=bool(data["walkover"])
	var opponent:=Aim.next_opponent(cup)
	parent.add_child(strong_label(str(names[stage])+("" if final else "   ·   BO1"),20,ORANGE,true))
	if final:
		var series:=Aim.final_series(cup)
		if not series.is_empty():
			var wins:Array=series["wins"]
			var own_score:Array=wins if series["a"]=="you" else [wins[1],wins[0]]
			_cup_info(parent,"Счёт серии","%d : %d"%own_score)
			if not walkover: _cup_info(parent,"Карта","%d / 3"%(series["maps"].size()+1))
	var players:=_cup_section(parent,ALT,8,4)
	players.name="AimCupCurrentMatch"
	_cup_bracket_player(ui,players,"you","",false,"")
	_cup_rule(players)
	_cup_bracket_player(ui,players,opponent,"",false,"Без соперника")
	if not walkover:
		var deadline:=Aim.deadline_stamp(cup)
		if cup.get("clocked",false):
			if not live and not cup.get("awaiting_round",false): _cup_info(parent,"Начни карту до",_cup_stamp(deadline),ORANGE)
		else:
			_cup_info(parent,"Сыграть до",_cup_stamp(deadline))
			if not live: _cup_info(parent,"Последний старт карты",_cup_stamp(deadline-Calendar.AIM_MAX_MINUTES),ORANGE)
		_cup_info(parent,"На карту","до %d мин  ·  %d энергии"%[Calendar.AIM_MAX_MINUTES,Calendar.AIM_ENERGY])
	var caption:="Дальше по сетке" if walkover else ("Играть следующую карту" if final else "Играть матч")
	if cup.get("awaiting_round",false):
		caption="Ждём остальные пары"
		if cup.has("next_round_at"): _cup_info(parent,"Ближайший результат",_cup_stamp(int(cup["next_round_at"])))
	var play:=action(parent,"Карта идёт" if live else caption,Callable(ui,"_aim_play").bind(true),true,false,41)
	play.name="AimCupPlay"
	play.disabled=bool(data["blocked"])
	if live:
		var progress:=_cup_bar(parent,float(ui.activity_progress),100.0,ORANGE,8)
		progress.name="AimCupMapProgress"
	elif not str(data["play_reason"]).is_empty():
		parent.add_child(label(str(data["play_reason"]),16,ORANGE,true))
	elif walkover and opponent.is_empty():
		parent.add_child(label("Проход без игры не расходует время на дуэль.",15,MUTED,true))

static func _cup_awards(parent:Control,reg:Dictionary) -> void:
	var prizes:=_cup_section(parent,PANEL,14,9)
	var total:=row(prizes)
	var title:=strong_label("Заявленный фонд" if reg["status"]=="CANCELLED" else "Призовой фонд",20,WHITE)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	total.add_child(title)
	total.add_child(fixed_label("$%d"%Aim.prize_pool(reg),23,GOLD))
	if reg["status"]=="CANCELLED":
		var caption:="Взносы возвращены участникам." if Aim.entry_fee(reg)>0 else "Призы не разыграны."
		prizes.add_child(label(caption,15,MUTED,true))
		return
	var shares:=row(prizes,8)
	for index in 2:
		var share:=_cup_section(shares,ALT,9,3)
		share.add_child(label("%d-е место"%(index+1),15,MUTED))
		share.add_child(strong_label("$%d"%Aim.prize_for(reg,index==0),21,GOLD if index==0 else WHITE))
	if Aim.semifinal_prize(reg)>0: _cup_info(prizes,"3–4-е места","$%d каждому"%Aim.semifinal_prize(reg))
	if Aim.pooled_prizes(reg):
		var pending:bool=reg.get("status","") in ["PENDING","OPEN"]
		var maximum:=int(reg["capacity"])*Aim.entry_fee(reg)
		if pending: prizes.add_child(label("Фонд из взносов, до $%d. Суммы станут окончательными при жеребьёвке."%maximum,15,MUTED,true))
		else: prizes.add_child(label("Сумма взносов на момент жеребьёвки.",15,MUTED,true))

static func _cup_my_form(ui,parent:Control) -> void:
	var own:=_cup_section(parent,PANEL,14,8)
	var aim:=_cup_aim_rating(ui,"you")
	var record:=_cup_aim_record(ui.career,"you")
	var played:=int(record["played"])
	var wins:=int(record["wins"])
	var hero:=row(own,12)
	avatar(hero,ui,"you",42)
	var player:=column(hero,2)
	profile_link(ui,player,"you",name_for(ui,"you"),18,WHITE)
	player.add_child(label("AIM Elo  "+(str(aim) if aim>=0 else "—"),15,ORANGE))
	_cup_faceit_badge(ui,hero,"you")
	var summary:="Нет дуэлей" if played==0 else "%.1f%%   ·   %d В / %d П"%[record["winrate"],wins,record["losses"]]
	_cup_info(own,"Победы в AIM",summary,GREEN if played>0 else MUTED)
	_cup_bar(own,wins,played,GREEN,5)

static func _cup_sidebar(ui,side:Control,data:Dictionary) -> void:
	side.add_theme_constant_override("separation",8)
	var reg:Dictionary=data["reg"]
	var entry:=_cup_section(side,PANEL,14,9)
	entry.name="AimCupRegistration"
	if data["active"]:
		_cup_play_panel(ui,entry,data)
	elif reg["status"] in ["PENDING","OPEN"]:
		_cup_registration(ui,entry,data)
	else:
		var bracket:Dictionary=data["bracket"]
		var winner:=str(bracket.get("champion",""))
		entry.add_child(strong_label(_cup_title(ui,_cup_class_fund(reg)),21,WHITE,true))
		_cup_chip(entry,_cup_status(ui,str(reg["status"])),_cup_status_color(str(reg["status"])))
		if not winner.is_empty():
			var victor:=row(entry,12)
			_cup_art(victor,200,52.)
			var identity:=column(victor,3)
			identity.add_child(label("Чемпион",15,GOLD))
			profile_link(ui,identity,winner,name_for(ui,winner),18,WHITE)
			victor.add_child(fixed_label("$%d"%Aim.prize_for(bracket,true),21,GOLD))
		if reg.get("status","")=="STARTED" and not data["preview"]:
			var stages:=_round_captions(ui,int(bracket.get("capacity",8)))
			var stage:=int(bracket.get("stage",-1))
			if stage>=0 and stage<stages.size(): _cup_info(entry,"Сейчас",stages[stage],ORANGE)
			if bracket.has("next_round_at"): _cup_info(entry,"Следующий результат",_cup_stamp(int(bracket["next_round_at"])))
		if reg["roster"].has("you") and reg["status"]=="FINISHED":
			var result:Dictionary=bracket if bracket.has("prize") else data["cup"]
			if str(result.get("id",""))==str(reg["id"]) and result.has("prize"):
				_cup_info(entry,"Твой приз","$%d"%int(result["prize"]),GREEN if int(result["prize"])>0 else MUTED)
		_cup_info(entry,"Плановый старт" if reg["status"]=="CANCELLED" else "Старт",_cup_stamp(int(reg["close"])))
		_cup_info(entry,"Участники",str(reg["roster"].size()))
	_cup_awards(side,reg)
	_cup_my_form(ui,side)

# Only the public applications are visible before the draw. No slots
# from the invitation queue, synthetic names or projected matches.
static func _cup_lobby(ui,view:Control,reg:Dictionary,tabs:TabContainer,cols:int) -> void:
	var fund:=_cup_class_fund(reg)
	var ink:=_cup_ink(fund)
	var roster:Array=reg["roster"]
	var status:=str(reg["status"])
	var limit:=int(reg["capacity"])
	var close_time:=Calendar.clock_text(int(reg["close"])%1440)
	var headline:="Запись откроется в "+Calendar.clock_text(int(reg["open"])%1440)
	var caption:="Соперников определит жеребьёвка в "+close_time+"."
	var archive:=status in ["STARTED","FINISHED"]
	match status:
		"OPEN":
			headline="Жеребьёвка в "+close_time
			if roster.size()>=limit: caption="Все места заняты. Пары появятся после закрытия записи."
			elif roster.is_empty(): caption="Заявок пока нет. Пары появятся после закрытия записи."
			else: caption="Свободно мест: %d из %d. Пары появятся после закрытия записи."%[limit-roster.size(),limit]
		"CANCELLED":
			headline="Кубок отменён"
			caption="Для старта нужны хотя бы два участника." if int(reg.get("format_version",0))==Aim.EVENING_VERSION else "Не удалось собрать полный состав."
		"STARTED","FINISHED":
			headline="Сетка недоступна"
			caption="В архиве нет подтверждённых пар. Список участников сохранён."
	var lobby:=_cup_section(view,PANEL,18,14)
	lobby.name="AimCupBracket"
	var hero:=column(lobby,7)
	hero.name="AimCupLobby"
	var preview:=not roster.is_empty()
	if preview:
		var feature:=row(hero,18)
		_cup_art(feature,fund,84.)
		var copy:=column(feature,6)
		copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		copy.add_child(strong_label(headline,27,WHITE,true))
		copy.add_child(label(caption,17,MUTED,true))
		_cup_rule(lobby)
	else:
		var heading:=fixed_label(_cup_title(ui,fund)+"    /    "+str(reg["mode"]),17,ink)
		hero.add_child(heading)
	var grid:=GridContainer.new()
	grid.name="AimCupLobbyGrid"
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.columns=cols if preview else 1
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	if preview:
		var legend:=row(lobby,10)
		var heading:=strong_label("Участники   ·   %d"%roster.size(),20,WHITE)
		heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		heading.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		legend.add_child(heading)
		if roster.size()>cols*3:
			var all:=action(legend,"Весь список   →",func(): tabs.current_tab=1,false,false,34)
			all.custom_minimum_size.x=168
			all.size_flags_horizontal=Control.SIZE_SHRINK_END
		lobby.add_child(grid)
		# Always surface the player's real position, including late entries.
		var shown:=mini(roster.size(),cols*3)
		var own:=roster.find("you")
		for i in shown:
			var index:=own if i==shown-1 and own>=shown else i
			var id:=str(roster[index])
			if not id.is_empty(): _cup_entrant_card(ui,grid,id,index+1)
	else:
		hero.add_child(grid)
		var art:=_cup_art(grid,fund,235.,true)
		art.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		hero.add_child(fixed_label(headline,29,WHITE))
		var note:=label(caption,18,MUTED,true)
		note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		hero.add_child(note)
	if not archive and status!="CANCELLED":
		_cup_schedule(lobby,reg,ink)

# Paging only rebuilds the visible participant rows, not the live tree,
# its inspector, or the whole platform. Keep positions scoped to an event.
static func _cup_entrants_page(ui,view:Control,reg:Dictionary,cols:int,destination:int) -> void:
	ui.set_meta("AimCupRosterEvent",str(reg["id"]))
	ui.set_meta("AimCupRosterPage",destination)
	for child in view.get_children():
		view.remove_child(child)
		child.queue_free()
	var viewport:=view.get_parent() as ScrollContainer
	if is_instance_valid(viewport): viewport.scroll_vertical=0
	_cup_roster(ui,view,reg,cols)

static func _cup_roster(ui,view:Control,reg:Dictionary,cols:int,tabs:TabContainer=null) -> void:
	var roster:Array=reg["roster"]
	var capacity:=int(reg["capacity"])
	var per_page:=cols*6
	var pages:=maxi(1,ceili(float(roster.size())/per_page))
	var same_event:=str(ui.get_meta("AimCupRosterEvent",""))==str(reg["id"])
	var current:=clampi(int(ui.get_meta("AimCupRosterPage",0)),0,pages-1) if same_event else 0
	var entrants:=_cup_section(view,PANEL,14,9)
	entrants.name="AimCupEntrants"
	var head:=row(entrants,10)
	var title:=strong_label("Участники   ·   %d / %d"%[roster.size(),capacity],21,WHITE)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	if pages>1:
		var pager:=row(head,8)
		pager.size_flags_horizontal=Control.SIZE_SHRINK_END
		var own:=roster.find("you")
		if own>=0 and own/per_page!=current:
			var locate:=action(pager,"Найти себя",_cup_entrants_page.bind(ui,view,reg,cols,own/per_page),false,false,33)
			locate.custom_minimum_size.x=125
		for delta in [-1,1]:
			var destination:=current+int(delta)
			var button:=action(pager,"‹" if delta<0 else "›",_cup_entrants_page.bind(ui,view,reg,cols,destination),false,false,33)
			button.custom_minimum_size.x=44
			button.disabled=destination<0 or destination>=pages
			button.tooltip_text="Предыдущая страница" if delta<0 else "Следующая страница"
			if delta<0: pager.add_child(fixed_label("%d / %d"%[current+1,pages],16,WHITE,66))
	_cup_bar(entrants,roster.size(),capacity,_cup_ink(_cup_class_fund(reg)))
	var grid:=GridContainer.new()
	grid.name="AimCupEntrantsGrid"
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.columns=cols
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",8)
	entrants.add_child(grid)
	if roster.is_empty():
		var note:="Запись откроется "+_cup_stamp(int(reg["open"]))+"." if reg["status"]=="PENDING" else "Никто не записался."
		entrants.add_child(label(note,18,MUTED,true))
		return
	# Do not create a second set of player portraits just to hide a tab.
	var populate:=func():
		if not is_instance_valid(grid) or grid.get_child_count()!=0: return
		for index in range(current*per_page,mini(roster.size(),(current+1)*per_page)):
			var id:=str(roster[index])
			if not id.is_empty(): _cup_entrant_card(ui,grid,id,index+1)
	if is_instance_valid(tabs) and tabs.current_tab!=1:
		tabs.tab_changed.connect(func(tab:int):
			if tab==1: populate.call())
	else:
		populate.call()
	entrants.add_child(label("Номер в списке не определяет место в сетке. Наведи курсор на процент побед, чтобы увидеть статистику по дисциплинам.",15,MUTED,true))

static func _cup_rules(ui,view:Control,data:Dictionary) -> void:
	var reg:Dictionary=data["reg"]
	var cup:Dictionary=data["cup"]
	var modern:=int(reg.get("format_version",0))==Aim.EVENING_VERSION
	var fee:=Aim.entry_fee(reg)
	var info:=_cup_section(view,PANEL,16,10)
	info.add_child(strong_label("Условия участия",22,WHITE))
	_cup_info(info,"Категория",_cup_limit(reg))
	_cup_info(info,"Необходимые дуэли AIM","5")
	_cup_info(info,"Вступительный взнос","$%d"%fee if fee>0 else "Бесплатно",ORANGE if fee>0 else GREEN)
	_cup_info(info,"Открытие записи",_cup_stamp(int(reg["open"])))
	_cup_info(info,"Закрытие и старт",_cup_stamp(int(reg["close"])))
	if reg.has("deadline_stamp"): _cup_info(info,"Явка до" if modern else "Нужно успеть до",_cup_stamp(int(reg["deadline_stamp"])))
	if int(reg.get("interest_version",0))>=6 or (modern and reg["status"]=="PENDING"):
		info.add_child(label("Дедлайн действует на выход к первой игре. Начатую карту можно доиграть. На выход к следующей карте даётся %d мин после завершения раунда."%Aim.NEXT_MAP_WINDOW,16,MUTED,true))
	_cup_rule(info)
	info.add_child(strong_label("Как проходит кубок",21,WHITE))
	info.add_child(label("До финала играют одну карту (BO1). В финале нужно выиграть две карты из трёх (BO3). Кубковые дуэли не меняют AIM Elo.",17,WHITE,true))
	if modern:
		info.add_child(label("Для старта нужны минимум два игрока. Размер сетки зависит от числа заявок. Если соперника нет, игрок проходит дальше без сыгранной карты.",16,MUTED,true))
		info.add_child(label("Игроки решают, участвовать ли, с учётом занятости, дохода, фонда, взноса, знакомых соперников и прошлых результатов.",16,MUTED,true))
	else:
		info.add_child(label("Для этого формата нужен полный состав. Жеребьёвка проходит после закрытия записи.",16,MUTED,true))
	if fee>0:
		_cup_rule(info)
		info.add_child(strong_label("Взносы и выплаты",21,WHITE))
		info.add_child(label("Взнос списывается при записи и возвращается при отмене кубка или выходе до старта.",16,MUTED,true))
		if Aim.pooled_prizes(reg):
			_cup_info(info,"Собрано взносов","$%d"%Aim.collected_fees(reg),GREEN)
			_cup_info(info,"Максимальный фонд","$%d"%(int(reg["capacity"])*fee))
			info.add_child(label("Все взносы идут в призовой фонд. Финалист получает 20% с округлением вниз, чемпион забирает остаток.",16,MUTED,true))
	if not data["active"] and data["preview"] and not str(cup.get("champion","")).is_empty():
		var previous:=_cup_section(view,PANEL,18,10)
		previous.add_child(strong_label("Твой последний кубок",19,WHITE))
		profile_line(ui,previous,"Чемпион",str(cup["champion"]),GREEN)
		_cup_info(previous,"Твой приз","$%d"%int(cup.get("prize",0)))

# Group by actual scheduled start, not array order: yesterday's brackets
# may still be running, and a legacy event can occupy an additional date.
static func _cup_cards(ui,page:Control,data:Dictionary) -> void:
	var reg:Dictionary=data["reg"]
	var selected_day:=floori(float(reg["close"])/1440.0)+1
	var groups:Dictionary={}
	for event in data["events"]:
		var day:=floori(float(event["close"])/1440.0)+1
		if not groups.has(day): groups[day]=[]
		groups[day].append(event)
	if groups.size()>1:
		var dates:=HFlowContainer.new()
		dates.name="AimCupDates"
		dates.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		dates.add_theme_constant_override("h_separation",8)
		page.add_child(dates)
		var days:=groups.keys()
		days.sort()
		days.reverse()
		for day in days:
			var events:Array=groups[day]
			var pick:Dictionary=events[0]
			for event in events:
				if event["roster"].has("you"):
					pick=event
					break
				if _cup_class_fund(event)==_cup_class_fund(reg): pick=event
			var caption:=Calendar.date_text(int(day))
			if int(day)==int(ui.career.get("day",1)): caption="Сегодня  ·  "+caption
			var selected:bool=int(day)==selected_day
			var tab:=action(dates,caption,Callable(ui,"_aim_pick_cup").bind(str(pick["id"])),false,selected,35)
			style_tab(tab,selected)
			tab.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
			tab.custom_minimum_size.x=ceilf(BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,UISizes.TextReadability.CONTROL_TEXT).x)+32.
			tab.disabled=selected or ui.match_busy or ui.activity_busy
			if selected: tab.add_theme_color_override("font_disabled_color",ORANGE)
	var cards:=HFlowContainer.new()
	cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation",10)
	cards.add_theme_constant_override("v_separation",8)
	page.add_child(cards)
	for event in groups[selected_day]:
		_cup_card(ui,cards,event,str(event["id"])==str(reg["id"]),int(data["now"]))

static func _draw_cups(ui,page:Control,data:Dictionary,old_frame:Control=null) -> void:
	var reg:Dictionary=data["reg"]
	var bracket:Dictionary=data["bracket"]
	# Cup selection is locked during play. Give the open draw, roster and
	# rules the whole secondary view instead of a wall of disabled tiles.
	if not (ui.activity_busy and ui.activity_name=="AIM_DUEL"):
		_cup_cards(ui,page,data)
	var width:=float(ui.page_scroll.size.x)
	var wide:=width>=1240.
	var content:Control=row(page,10) if wide else column(page)
	var body:=column(content,5)
	body.size_flags_stretch_ratio=2.75
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var titles:=["Сетка","Участники  ·  %d"%reg["roster"].size(),"Правила"]
	if not wide: titles.append("Регистрация" if reg["status"] in ["PENDING","OPEN"] else ("Играть" if data["active"] else "Итоги"))
	var views:=ViewportFit.tabs(ui,body,"AimCupView",titles,false)
	var tabs:=body.get_node("AimCupViewViews") as TabContainer
	var bracket_view:Control=views[0]
	var side:Control
	if wide:
		side=ViewportFit.scroller(content)
		var side_scroll:=side.get_parent() as ScrollContainer
		side_scroll.custom_minimum_size.x=334
		side_scroll.size_flags_stretch_ratio=1.0
	else:
		side=views[3]
	ViewportFit.attach(ui,content)
	var cols:=2 if width>=(1640. if wide else 1190.) else 1
	_cup_sidebar(ui,side,data)
	if data["preview"]:
		if is_instance_valid(old_frame): old_frame.queue_free()
		_cup_lobby(ui,bracket_view,reg,tabs,cols)
	elif is_instance_valid(old_frame):
		bracket_view.add_child(old_frame)
		var old:=old_frame.get_node("AimCupBracket") as Control
		_sync_bracket(ui,old,bracket,cup_pairs(bracket))
	else:
		_bracket(ui,bracket_view,bracket)
	_cup_roster(ui,views[1],reg,cols,tabs)
	_cup_rules(ui,views[2],data)

static func cell(parent: Control, value: String, width: float, tint: Color = WHITE, expand: bool = false) -> Label:
	var l := label(value,13,tint)
	l.custom_minimum_size.x = width
	if not expand: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

static func _history_page_size(area: Vector2) -> int:
	return 5 if area.y<730.0 else (8 if area.y<960.0 else 10)

# Heat only the usual visible public portraits, one per existing result frame.
# No result is published here. If the screen closes or the timer wins, stop;
# row construction always resolves the current identity and texture normally.
static func warm_history_portraits(ui,opponent: String) -> void:
	var session: Dictionary=ui.aim_live_session
	var source: Array=ui.career.get("aim_hub",{}).get("history",[])
	var limit:=_history_page_size(UISizes.workspace_size(ui))
	var ids: Array[String]=[opponent]
	for i in mini(source.size(),limit-1):
		if not source[i] is Dictionary: continue
		var id:=str(source[i].get("b",""))
		if not ids.has(id): ids.append(id)
	for id in ids:
		if id.is_empty() or id=="you" or id.begins_with("npc_alt_"): continue
		await ui.get_tree().process_frame
		if not is_instance_valid(ui) or not ui.is_inside_tree() or ui.active_page!="AIM": return
		if not is_same(ui.aim_live_session,session) or session.get("phase","")!="FINISHED": return
		Assets.account_avatar(ui.career,id)

static func _empty_history_panel(panel_node: Control) -> void:
	for child in panel_node.get_children():
		panel_node.remove_child(child)
		child.queue_free()

# Local clicks at the same settled minute keep the surrounding site, challenges
# and controls. A different ledger, clock boundary or layout uses the full route.
static func refresh_history(ui) -> bool:
	if ui.active_page!="AIM" or ui.aim_tab!="HISTORY" or ui.match_busy or ui.activity_busy or not is_instance_valid(ui.page_container): return false
	var host:=ui.page_container.find_child("AimHistoryBody",true,false) as Control
	if not is_instance_valid(host) or host.is_queued_for_deletion() or not host.has_meta("aim_archive"): return false
	var view: Dictionary=host.get_meta("aim_archive")
	var s: Dictionary=ui.career.get("aim_hub",{})
	if not is_same(s.get("history"),view["source"]) or int(s.get("serial",0))!=view["serial"]: return false
	var source: Array=view["source"]
	if source.size()!=view["size"] or _queue_stamp(ui.career)!=view["stamp"] or UISizes.workspace_size(ui)!=view["area"]: return false
	if ui.aim_history_filter!=view["filter"]:
		_empty_history_panel(host)
		_history(ui,host,s)
		UISizes.stabilize_layout(host)
		return true
	var picked:=int(ui.aim_history_index)
	if ui.aim_history_page!=view["page"] or picked<0:
		var content:=view["content"] as Control
		if not is_instance_valid(content): return false
		_empty_history_panel(content)
		_history_page(ui,content,view)
		UISizes.stabilize_layout(content)
		return true
	var previous:=int(view["picked"])
	var rows: Dictionary=view["rows"]
	var detail:=view["detail"] as Control
	if not rows.has(previous) or not rows.has(picked) or not is_instance_valid(detail): return false
	if not source[picked] is Dictionary: return false
	if previous==picked: return true
	_mark_history_row(rows[previous],false)
	_mark_history_row(rows[picked],true)
	view["picked"]=picked
	_empty_history_panel(detail)
	_history_detail(ui,detail,source[picked])
	UISizes.stabilize_layout(detail)
	return true

static func _history(ui, page: Control, s: Dictionary) -> void:
	var source: Array = s["history"]
	var indices: Array[int] = []
	var wins := 0
	var elo_change := 0
	for i in source.size():
		if not source[i] is Dictionary: continue
		if ui.aim_history_filter!="ALL" and str(source[i].get("mode",""))!=ui.aim_history_filter: continue
		indices.append(i)
		wins += int(bool(source[i].get("won",false)))
		if bool(source[i].get("ranked",false)): elo_change += int(source[i].get("elo_delta",0))
	var area := UISizes.workspace_size(ui)
	var wide := area.x>=1140.0
	var count := indices.size()
	_record_line(page,"История дуэлей",[
		["Дуэлей в архиве" if ui.aim_history_filter=="ALL" else "Дуэлей   ·   "+str(ui.aim_history_filter),count,ORANGE],
		["Победы",wins,GREEN],["Поражения",count-wins,RED],["Винрейт",winrate(wins,count),WHITE],
		["Изменение AIM Elo","%+d"%elo_change if elo_change else "0",WHITE if not elo_change else (GREEN if elo_change>0 else RED)]],wide)
	if int(s.get("played",0))>source.size():
		page.add_child(label("Не сохранились в ранних версиях игры: %d дуэлей."%(int(s["played"])-source.size()),14,MUTED,true))
	var content: Control = row(page,12) if wide else column(page)
	# Retain the filtered offsets only for this open view; never in a save.
	var view := {"source":source,"size":source.size(),"serial":int(s.get("serial",0)),
		"stamp":_queue_stamp(ui.career),"area":area,"filter":ui.aim_history_filter,
		"indices":indices,"content":content}
	page.set_meta("aim_archive",view)
	_history_page(ui,content,view)

static func _history_page(ui,content: Control,view: Dictionary) -> void:
	var area: Vector2=view["area"]
	var full:=area.x>=1590.0
	var source: Array=view["source"]
	var indices: Array[int]=view["indices"]
	var count:=indices.size()
	var history := panel(content,"",LINE,PANEL,14)
	history.get_parent().size_flags_stretch_ratio = 1.17
	history.add_theme_constant_override("separation",6)
	var tools := row(history)
	var title := strong_label("Матчи",21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(title)
	var filter := OptionButton.new()
	filter.name = "AimHistoryFilter"
	filter.custom_minimum_size = Vector2(220,40)
	filter.add_theme_font_size_override("font_size",16)
	for mode in FILTERS:
		filter.add_item("Все дисциплины" if mode=="ALL" else mode)
	filter.select(maxi(0,FILTERS.find(ui.aim_history_filter)))
	filter.item_selected.connect(Callable(ui,"_aim_filter_history"))
	tools.add_child(filter)
	var page_size := _history_page_size(area)
	var pages := maxi(1,ceili(float(count)/float(page_size)))
	ui.aim_history_page = clampi(ui.aim_history_page,0,pages-1)
	var start: int = ui.aim_history_page*page_size
	var visible := indices.slice(start,start+page_size)
	if not int(ui.aim_history_index) in visible:
		ui.aim_history_index = int(visible[0]) if not visible.is_empty() else -1
	var rows: Dictionary={}
	view["page"]=int(ui.aim_history_page)
	view["picked"]=int(ui.aim_history_index)
	view["rows"]=rows
	var picked := int(ui.aim_history_index)
	var picked_portrait: Texture2D
	if not visible.is_empty():
		_history_row(ui,history,{},-1,full,rows)
		for idx in visible:
			var portrait:=_history_row(ui,history,source[idx],idx,full,rows)
			if idx==picked: picked_portrait=portrait
		history.add_spacer(false)
		_history_pager(ui,history,start,visible.size(),count,pages)
	else:
		var message := "После первой дуэли здесь появится счёт и разбор раундов." if source.is_empty() else "Нет дуэлей в дисциплине "+str(ui.aim_history_filter)+". Выбери другой фильтр."
		history.add_child(label(message,16,MUTED,true))
	var detail := panel(content,"",LINE,PANEL,14)
	detail.name = "AimHistoryDetail"
	view["detail"]=detail
	detail.add_theme_constant_override("separation",12)
	if ui.aim_history_index < 0:
		detail.add_child(strong_label("Разбор дуэли",21))
		detail.add_child(label("Выбери завершённую дуэль, чтобы увидеть ход матча.",16,MUTED,true))
		return
	# Both views are built synchronously from this page's selected row.
	_history_detail(ui,detail,source[ui.aim_history_index],picked_portrait if ui.aim_history_index==picked else null)

static func _duel_type(result: Dictionary) -> String:
	if bool(result.get("ranked",false)): return "Рейтинг"
	if result.has("money_stake"): return "Денежная"
	if bool(result.get("friendly_challenge",false)): return "Товарищеская"
	return "Кубок"

static func _history_cell(parent: Control,caption: String,width: int,ink: Color,heavy: bool=false) -> Label:
	var item := strong_label(caption,16,ink) if heavy else label(caption,15,ink)
	item.custom_minimum_size.x = width
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(item)
	return item

static func _mark_history_row(refs: Dictionary,selected: bool) -> void:
	var normal := _flat(ACTIVE if selected else INPUT,7)
	normal.border_color = ORANGE
	normal.border_width_left = 3 if selected else 0
	refs["report"].add_theme_stylebox_override("normal",normal)
	refs["date"].add_theme_color_override("font_color",ORANGE if selected else MUTED)
	refs["arrow"].add_theme_color_override("font_color",ORANGE if selected else MUTED)

# A single hit area for the report. The nickname above it remains a separate
# profile link. The same layout builds the headings and all data rows.
static func _history_row(ui,parent: Control,result: Dictionary,index: int,full: bool,rows: Dictionary) -> Texture2D:
	var public_portrait: Texture2D
	var heading_row := index<0
	var selected: bool = not heading_row and index==ui.aim_history_index
	var tint := GREEN if bool(result.get("won",false)) else RED
	var mode := str(result.get("mode","—"))
	var day := int(result.get("day",1))
	var score := "%d : %d"%[int(result.get("our_score",0)),int(result.get("enemy_score",0))]
	var nickname := str(result.get("name","—"))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	card.custom_minimum_size.y = 34 if heading_row else 51
	parent.add_child(card)
	var report: Button
	if not heading_row:
		report = action(card,"",Callable(ui,"_aim_pick_history").bind(index),false,selected,48)
		report.name = "AimHistoryReport%d"%index
		report.accessibility_name = "Разбор дуэли: %s, %s, %s"%[nickname,mode,score]
		report.tooltip_text = "Открыть разбор   ·   День %d   ·   %s   ·   %s"%[day,_duel_type(result),str(result.get("map","—"))]
	var cells := row(card,8)
	cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var date_label:=_history_cell(cells,"Дата" if heading_row else Calendar.date_text(day),110,ORANGE if selected else MUTED)
	if heading_row:
		var opponent := label("Соперник",15,MUTED)
		opponent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cells.add_child(opponent)
	else:
		var id := str(result.get("b",""))
		var portrait:=Assets.account_avatar(ui.career,id)
		cells.add_child(Assets.view(portrait,Vector2(34,34)))
		# An alternate account keeps its own resolution path in the report.
		if selected and id.begins_with("npc_") and not id.begins_with("npc_alt_"): public_portrait=portrait
		profile_link(ui,cells,id,nickname,16).add_theme_font_override("font",BOLD)
	if full:
		_history_cell(cells,"Тип" if heading_row else _duel_type(result),140,MUTED)
		_history_cell(cells,"Карта" if heading_row else str(result.get("map","—")),177,MUTED)
	_history_cell(cells,"Режим" if heading_row else mode,75,MUTED if heading_row else _duel_ink(mode),not heading_row)
	_history_cell(cells,"Счёт" if heading_row else score,82,MUTED if heading_row else tint,not heading_row)
	var delta := int(result.get("elo_delta",0))
	var ranked := bool(result.get("ranked",false))
	_history_cell(cells,"Elo" if heading_row else ("%+d"%delta if ranked else "—"),55,tint if ranked and delta!=0 else MUTED)
	var arrow:=_history_cell(cells,"" if heading_row else "›",25,ORANGE if selected else MUTED,true)
	if not heading_row:
		rows[index]={"report":report,"date":date_label,"arrow":arrow}
		_mark_history_row(rows[index],selected)
	return public_portrait

static func _history_pager(ui, parent: Control, start: int, shown: int, count: int, pages: int) -> void:
	var pager := row(parent,6)
	var scope := label("%d–%d из %d"%[start+1,start+shown,count],15,MUTED)
	scope.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.add_child(scope)
	var current := int(ui.aim_history_page)
	for spec in [["«","Самые новые дуэли",-current],["‹","Предыдущая страница",-1],["›","Следующая страница",1],["»","Самые ранние дуэли",pages-1-current]]:
		if spec[0]=="›": pager.add_child(fixed_label("%d / %d"%[current+1,pages],16,WHITE,92))
		var delta := int(spec[2])
		var nav := action(pager,str(spec[0]),Callable(ui,"_aim_history_turn").bind(delta),false,false,38)
		nav.name = "AimHistory"+str({"«":"First","‹":"Previous","›":"Next","»":"Last"}[spec[0]])
		nav.size_flags_horizontal = Control.SIZE_SHRINK_END
		nav.custom_minimum_size.x = 48
		nav.tooltip_text = spec[1]
		nav.add_theme_font_size_override("font_size",21)
		nav.disabled = delta==0 or current+delta<0 or current+delta>=pages

# Open the existing history report over LINK. Never switch to the personal
# AIM tab or follow identity links from a public snapshot.
static func open_calendar_duel(ui,last: Dictionary) -> void:
	if not is_instance_valid(ui) or last.is_empty(): return
	var host: Control=ui.page_container
	if not is_instance_valid(host) or not host.is_inside_tree() or host.has_node("AimCalendarDuelReport") or host.has_node("DMVisitReport"): return
	var available := host.get_viewport_rect().size
	var area := Vector2i(mini(760,int(available.x*0.93)),mini(735,int(available.y*0.88)))
	var dialog := AcceptDialog.new()
	dialog.name="AimCalendarDuelReport"
	dialog.title="AIM HUB   /   Разбор дуэли"
	dialog.ok_button_text="Закрыть"
	dialog.exclusive=true
	dialog.add_theme_stylebox_override("panel",surface(BG,LINE,10))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	host.add_child(dialog)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	dialog.add_child(scroll)
	var sheet := column(scroll,9)
	_history_detail(ui,sheet,last,null,float(area.x)-36.0)
	dialog.popup_centered(area)

static func _calendar_duelist(parent: Control,id: String,caption: String) -> void:
	if not id.is_empty() and not id.begins_with("npc_alt_"):
		var portrait := Assets.view(Assets.avatar(id),Vector2(56,56))
		portrait.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		parent.add_child(portrait)
	var nickname := strong_label(caption,17,WHITE,true)
	nickname.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	nickname.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(nickname)

static func _history_detail(ui,detail: Control,last: Dictionary,known_portrait: Texture2D=null,report_width: float=INF) -> void:
	var snapshot := is_finite(report_width)
	var drawn := snapshot and int(last.get("our_score",-1))==int(last.get("enemy_score",-2))
	var tint := MUTED if drawn else (GREEN if bool(last.get("won",false)) else RED)
	var header := row(detail)
	var title := strong_label("Разбор дуэли",21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var day := int(last.get("day",1))
	header.add_child(fixed_label("День %d   ·   %s"%[day,Calendar.date_text(day)],15,MUTED))
	var result := panel(detail,"",Color.TRANSPARENT,INPUT,14)
	var field := row(result)
	var mode := str(last.get("mode","—"))
	field.add_child(fixed_label(mode,15,_duel_ink(mode)))
	var map_name := label(str(last.get("map","—")),15,MUTED)
	map_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_child(map_name)
	var kind := str(last.get("calendar_kind","")) if snapshot else _duel_type(last)
	if not kind.is_empty(): field.add_child(fixed_label(kind,15,ORANGE))
	var duel := row(result)
	var own := column(duel,5)
	if snapshot:
		_calendar_duelist(own,str(last.get("a","")),str(last.get("a_name","—")))
	else:
		avatar(own,ui,"you",62)
		profile_link(ui,own,"you",name_for(ui,"you"),17).alignment = HORIZONTAL_ALIGNMENT_CENTER
	var center := column(duel,3)
	var our := maxi(0,int(last.get("our_score",0)))
	var enemy := maxi(0,int(last.get("enemy_score",0)))
	var score := strong_label("%d : %d"%[our,enemy],36,WHITE)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(score)
	var outcome := strong_label("НИЧЬЯ" if drawn else ("ПОБЕДА" if bool(last.get("won",false)) else "ПОРАЖЕНИЕ"),16,tint)
	outcome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(outcome)
	result_ribbon(center,our,enemy,5)
	var opponent := column(duel,5)
	var id := str(last.get("b",""))
	if snapshot:
		_calendar_duelist(opponent,id,str(last.get("name","—")))
	else:
		if known_portrait==null:
			avatar(opponent,ui,id,62)
		else:
			opponent.add_child(Assets.view(known_portrait,Vector2(62,62)))
		profile_link(ui,opponent,id,str(last.get("name","—")),17).alignment = HORIZONTAL_ALIGNMENT_CENTER
	if int(last.get("best_of",1))==3:
		line(result,"Финал · BO3","Карта %d · серия %s" % [int(last.get("series_map",1)),str(last.get("series_score",""))],ORANGE)
	var ranked := bool(last.get("ranked",false))
	var delta := int(last.get("elo_delta",0))
	var elo_text := "%+d"%delta if ranked else "Без изменений"
	if snapshot and (not last.get("ranked") is bool or (ranked and not last.has("elo_delta"))): elo_text="—"
	_duel_stat(row(result),"AIM Elo",elo_text,tint if ranked and delta!=0 else MUTED)
	if last.has("money_stake"):
		var profit := int(last.get("money_profit",0))
		line(result,"Взнос $%d   ·   чистый результат"%int(last.get("money_stake",0)),("+$%d"%profit) if profit>=0 else ("-$%d"%absi(profit)),GREEN if profit>=0 else RED)
	_round_breakdown(ui,detail,last,report_width)

# Derive every insight from the recorded round sequence; old incomplete records
# retain the final score but never get invented momentum or streak statistics.
static func round_report(result: Dictionary) -> Dictionary:
	var rounds: Variant = result.get("rounds",[])
	if not rounds is Array or rounds.is_empty(): return {}
	var scores := [0,0]
	var points: Array = []
	var streaks := [0,0]
	var run := 0
	var previous := -1
	var lead := 0
	var deficit := 0
	for raw in rounds:
		if not (raw is int or raw is float) or (raw!=0 and raw!=1): return {}
		var side := int(raw)
		scores[side] += 1
		run = run+1 if previous==side else 1
		previous = side
		streaks[side] = maxi(int(streaks[side]),run)
		var difference: int = scores[0]-scores[1]
		lead = maxi(lead,difference)
		deficit = maxi(deficit,-difference)
		points.append({"a":scores[0],"b":scores[1],"side":side,"diff":difference})
	if scores[0]!=int(result.get("our_score",-1)) or scores[1]!=int(result.get("enemy_score",-1)): return {}
	return {"points":points,"lead":lead,"deficit":deficit,"streaks":streaks}

class DuelMomentum extends Control:
	var points: Array = []
	var ru := false
	func _ready() -> void:
		custom_minimum_size = Vector2(0,134)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = " "
		resized.connect(queue_redraw)
	func _draw() -> void:
		if points.is_empty(): return
		var font := TYPE
		var area := Rect2(60,15,maxf(1.0,size.x-75),maxf(1.0,size.y-44))
		var bound := 1
		for p in points: bound = maxi(bound,absi(int(p["diff"])))
		var zero := area.get_center().y
		for tick in [-bound,0,bound]:
			var y := zero-float(tick)/bound*area.size.y*0.5
			draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),LINE if tick!=0 else MUTED.darkened(0.25),1.0,true)
			draw_string(font,Vector2(2,y+4),"%+d"%tick if tick!=0 else "0",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		var last := Vector2(area.position.x,zero)
		for i in range(points.size()):
			var p: Dictionary = points[i]
			var point := Vector2(area.position.x+area.size.x*float(i+1)/points.size(),zero-float(p["diff"])/bound*area.size.y*0.5)
			var ink := GREEN if point.y<zero or (is_equal_approx(point.y,zero) and last.y<=zero) else RED
			var start_zero := is_equal_approx(last.y,zero)
			var end_zero := is_equal_approx(point.y,zero)
			# Round differences change by exactly one, so sign changes pass
			# through zero. Avoid duplicate vertices on those endpoints.
			if start_zero and not end_zero:
				draw_colored_polygon(PackedVector2Array([last,point,Vector2(point.x,zero)]),Color(ink,0.10))
			elif end_zero and not start_zero:
				draw_colored_polygon(PackedVector2Array([last,point,Vector2(last.x,zero)]),Color(ink,0.10))
			elif not start_zero and not end_zero:
				draw_colored_polygon(PackedVector2Array([last,point,Vector2(point.x,zero),Vector2(last.x,zero)]),Color(ink,0.10))
			draw_line(last,point,Color(ink,0.2),5.0,true)
			draw_line(last,point,ink,2.0,true)
			draw_circle(point,2.8,ink)
			last = point
		draw_string(font,Vector2(area.position.x,size.y-3),"0",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		draw_string(font,Vector2(area.position.x,size.y-5),str(points.size()),HORIZONTAL_ALIGNMENT_RIGHT,area.size.x,CHART_FONT_SIZE,MUTED)
	func _get_tooltip(at: Vector2) -> String:
		if points.is_empty(): return ""
		var index := clampi(roundi((at.x-31)/maxf(1.0,size.x-46)*points.size())-1,0,points.size()-1)
		var p: Dictionary = points[index]
		return ("Раунд %d · %d:%d · отрыв %+d" if ru else "Round %d · %d:%d · lead %+d")%[index+1,int(p["a"]),int(p["b"]),int(p["diff"])]

static func _round_breakdown(ui,detail: Control,last: Dictionary,report_width: float=INF) -> void:
	var data := round_report(last)
	if data.is_empty():
		detail.add_child(label("Последовательность раундов этой дуэли не сохранилась.",16,MUTED,true))
		return
	var summary := row(detail,8)
	var lead := int(data["lead"])
	var deficit := int(data["deficit"])
	metric(summary,"Макс. отрыв","+%d"%lead if lead else "0",GREEN)
	metric(summary,"Макс. отставание","−%d"%deficit if deficit else "0",RED)
	metric(summary,"Серии побед / поражений","%d / %d"%data["streaks"])
	var plot := panel(detail,"",Color.TRANSPARENT,INPUT,10)
	plot.add_child(strong_label("Разница в счёте по раундам",16))
	var chart := DuelMomentum.new()
	chart.name = "AimMomentumChart"
	chart.points = data["points"]
	chart.ru = ui.ui_language=="ru"
	plot.add_child(chart)
	var heading_row := row(detail,12)
	var title := strong_label("Ход дуэли",17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_row.add_child(title)
	heading_row.add_child(fixed_label("+  Победа",14,GREEN))
	heading_row.add_child(fixed_label("−  Поражение",14,RED))
	# Wide cells keep scores like 13:12 legible. At normal width the second
	# half starts on a new line, just as in the actual 12-round break.
	var grid := GridContainer.new()
	grid.name = "AimRoundTimeline"
	var width := minf(UISizes.workspace_size(ui).x,report_width)
	grid.columns = 13 if width>=1560 or (width>=830 and width<1140) else 7
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	detail.add_child(grid)
	var skins := [_flat(PANEL.lerp(GREEN,0.12),5,1,6),_flat(PANEL.lerp(RED,0.12),5,1,6)]
	for i in data["points"].size():
		if i==12:
			while grid.get_child_count()%grid.columns!=0: grid.add_child(Control.new())
		var point: Dictionary = data["points"][i]
		var won := int(point["side"])==0
		var ink := GREEN if won else RED
		var block := PanelContainer.new()
		block.add_theme_stylebox_override("panel",skins[0 if won else 1])
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		block.tooltip_text = "Раунд %d · %s · счёт %d:%d"%[i+1,"Победа" if won else "Поражение",int(point["a"]),int(point["b"])]
		block.mouse_filter = Control.MOUSE_FILTER_STOP
		grid.add_child(block)
		var stack := column(block,1)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var number := label("%d  %s"%[i+1,"+" if won else "−"],13,ink)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(number)
		var value := strong_label("%d:%d"%[int(point["a"]),int(point["b"])],14,WHITE)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(value)

static func _ladder(ui, page: Control, s: Dictionary) -> void:
	preload("res://scripts/aim_ladder_ui.gd").new().build(ui, page, s)

# A small fixed-width rank plaque, shared by lifetime and seasonal boards.
static func rank_style(rank_label: Label,rank: int,tint: Color,own: bool=false) -> void:
	if rank<1 or (rank>5 and not own): return
	rank_label.add_theme_font_size_override("font_size",14)
	var plate := surface(Color("#19202b").lerp(tint,0.15),tint.darkened(0.42),0)
	plate.set_corner_radius_all(5)
	plate.border_width_bottom=2
	rank_label.add_theme_stylebox_override("normal",plate)
