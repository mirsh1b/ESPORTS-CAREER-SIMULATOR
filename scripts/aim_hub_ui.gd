extends RefCounted

const ViewportFit = preload("res://scripts/ui_viewport_fit.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")

const AgeUI = preload("res://scripts/player_age_ui.gd")
const UISizes = preload("res://scripts/interface_ui.gd")

const Aim = preload("res://scripts/aim_hub.gd")
const SharedSkin = preload("res://scripts/interface_ui.gd")
const World = preload("res://scripts/faceit_world.gd")
const FaceitAccounts = preload("res://scripts/faceit_accounts.gd")
const FaceitBadge = preload("res://scripts/faceit_level_badge.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Assets = preload("res://scripts/visual_assets.gd")
const LiveDuelView = preload("res://scripts/aim_live_duel_view.gd")
const SurfacePolish = preload("res://scripts/ui_surface_polish.gd")
const WorkspaceArt = preload("res://scripts/ui_workspace_art.gd")
const BG := Color("#19151e")
const PANEL := Color("#27202b")
const ALT := Color("#352a36")
const LINE := Color("#514052")
const ORANGE := Color("#ff922f")
const WHITE := Color("#f0f1f3")
const MUTED := Color("#a3aec2")
const GREEN := Color("#62d65d")
const RED := Color("#ff6576")
const VIOLET := Color("#b39aff")
const GOLD := Color("#ffd27a")
const MonthlyUI = preload("res://scripts/aim_monthly_ui.gd")
const ProfileDates = preload("res://scripts/career_dates.gd")
const ProfileGraph = preload("res://scripts/profile_charts.gd")
const TABS := ["DUELS", "CUPS", "HISTORY", "LADDER", "MONTHLY", "PROFILES"]
const FILTERS := ["ALL", "RIFLE", "PISTOL", "AWP"]
static var _theme: Theme
static var _display_font: FontVariation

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

static func platform_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = UISizes.FONT_BODY
	t.set_color("font_color", "Label", WHITE)
	t.set_color("font_color", "Button", WHITE)
	t.set_color("font_hover_color", "Button", WHITE)
	t.set_color("font_disabled_color", "Button", MUTED)
	for kind in ["Button","OptionButton"]:
		t.set_stylebox("normal", kind, surface(ALT))
		t.set_stylebox("hover", kind, surface(Color("#2b3445"), ORANGE))
		t.set_stylebox("pressed", kind, surface(Color("#3a251b"), ORANGE))
		t.set_stylebox("disabled", kind, surface(PANEL))
	t.set_stylebox("panel", "PanelContainer", surface(PANEL))
	t.set_stylebox("background", "ProgressBar", surface(Color("#282b30"), Color("#282b30"), 0))
	t.set_stylebox("fill", "ProgressBar", surface(ORANGE, ORANGE, 0))
	SharedSkin.apply_control_skin(t, BG, ALT, LINE, ORANGE, WHITE, MUTED)
	for kind in ["TabBar","TabContainer"]:
		t.set_stylebox("tab_selected",kind,surface(Color("#39291e"),ORANGE,8))
		t.set_stylebox("tab_unselected",kind,surface(ALT,LINE,8))
		t.set_stylebox("tab_hovered",kind,surface(ALT.lightened(0.08),VIOLET,8))
		t.set_color("font_selected_color",kind,ORANGE)
		t.set_constant("h_separation",kind,5)
	_theme = t
	return t

static func label(value: String, font_size: int = 14, color: Color = WHITE, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", maxi(UISizes.compact_font(font_size),14 if wrap else 13))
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
	if _display_font==null:
		_display_font = FontVariation.new()
		_display_font.base_font = preload("res://scripts/interface_ui.gd").make_theme().default_font
		if _display_font.base_font==null: _display_font.base_font=ThemeDB.fallback_font
		_display_font.variation_embolden = 0.45
	var l := label(value,font_size,tint,wrap)
	l.add_theme_font_override("font",_display_font)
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
	var card := surface(fill, edge.lerp(VIOLET,0.18) if not title.is_empty() else edge, pad)
	if not title.is_empty(): card.border_width_left=2
	p.add_theme_stylebox_override("panel", SurfacePolish.card(card,ORANGE if edge==ORANGE else VIOLET,edge==ORANGE))
	parent.add_child(p)
	var c := column(p, 8)
	if not title.is_empty():
		var title_row := row(c,7)
		var mark := ColorRect.new()
		mark.color = ORANGE if edge==ORANGE else VIOLET
		mark.custom_minimum_size = Vector2(3,18)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_row.add_child(mark)
		var title_label := strong_label(title,17,WHITE,true)
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_child(title_label)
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
	var normal := surface(ORANGE if primary else (Color("#39291e") if selected else ALT),ORANGE if primary or selected else LINE,5)
	if primary or selected:
		normal.border_width_bottom = 3
		normal.shadow_color = Color(ORANGE,0.12)
		normal.shadow_size = 3
	b.add_theme_stylebox_override("normal",normal)
	if primary:
		b.add_theme_font_size_override("font_size",17)
	b.add_theme_stylebox_override("hover", surface(Color("#ff7127") if primary else Color("#3b3028"), ORANGE, 5))
	var pressed := surface(Color("#e95a16") if primary else Color("#4c3021"), ORANGE, 5)
	b.add_theme_stylebox_override("pressed",pressed)
	b.add_theme_stylebox_override("hover_pressed",pressed)
	b.add_theme_stylebox_override("disabled", surface(Color("#202633"), LINE, 5))
	b.add_theme_color_override("font_color", Color("#1b130c") if primary else (ORANGE if selected else WHITE))
	b.add_theme_color_override("font_hover_color", Color("#1b130c") if primary else WHITE)
	b.add_theme_color_override("font_pressed_color", Color("#1b130c") if primary else WHITE)
	b.add_theme_color_override("font_hover_pressed_color",Color("#1b130c") if primary else WHITE)
	b.add_theme_color_override("font_focus_color",Color("#1b130c") if primary else (ORANGE if selected else WHITE))
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = VIOLET
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(9)
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_color_override("font_disabled_color", MUTED)
	if callback.is_valid(): b.pressed.connect(callback)
	parent.add_child(b)
	return b

static func metric(parent: Control, caption: String, value: String, tint: Color = WHITE) -> void:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if parent is FlowContainer: frame.custom_minimum_size.x = 118
	var ink := VIOLET if tint==WHITE else tint
	var skin := surface(Color("#1c2230").lerp(ink,0.045),ink.darkened(0.65),8)
	skin.border_width_top = 2
	frame.add_theme_stylebox_override("panel",SurfacePolish.metric(skin,ink))
	parent.add_child(frame)
	var c := column(frame,2)
	var title := label(caption,12,MUTED,true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(title)
	var l := strong_label(value,26,tint)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.y = 31
	c.add_child(l)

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

static func heading(parent: Control, title: String, subtitle: String, glyph: String = "TARGET") -> void:
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation",10)
	parent.add_child(strip)
	var rail := ColorRect.new()
	rail.color=ORANGE
	rail.custom_minimum_size.x=5
	rail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	strip.add_child(rail)
	mark(strip,Vector2(42,42),ORANGE,glyph)
	var copy := column(strip,2)
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	copy.add_child(strong_label(title,28,WHITE,true))
	copy.add_child(label(subtitle,13,MUTED,true))
	var line := HSeparator.new()
	parent.add_child(line)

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

class HeroPattern extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		if size.x<1.0 or size.y<1.0: return
		var w := size.x
		var h := size.y
		# Scalable vector banner; a restrained orange/indigo tactical HUD.
		var bg := PackedVector2Array([Vector2(0,0),Vector2(w,0),Vector2(w,h),Vector2(0,h)])
		draw_polygon(bg,PackedColorArray([Color("#191e2a"),Color("#261f2d"),Color("#171b27"),Color("#151a25")]))
		for i in range(13):
			var x := w*0.36+float(i)*w*0.022
			draw_line(Vector2(x,0),Vector2(x-h*0.9,h),Color(0.87,0.48,0.18,0.075),1.0,true)
		for i in range(3):
			var y := (float(i)+1.0)*h/4.0
			draw_line(Vector2(w*0.31,y),Vector2(w*0.67,y),Color(0.57,0.64,0.85,0.10),1.0,true)
		var center := Vector2(w*0.49,h*0.50)
		var rad := h*0.39
		for i in range(3):
			draw_arc(center,rad*(0.6+0.38*i),0.0,TAU,64,Color(1.0,0.56,0.2,0.09+0.035*i),1.5,true)
		for i in range(4):
			var d := Vector2.RIGHT.rotated(i*PI*0.5)
			draw_line(center+d*rad*0.45,center+d*rad*1.35,Color(1.0,0.56,0.2,0.3),2.0,true)
		draw_line(Vector2(0,h-1),Vector2(w*0.34,h-1),Color(1.0,0.57,0.18,0.55),2.0,true)

static func _live_duel(ui,parent: Control) -> void:
	var session: Dictionary = ui.aim_live_session
	var mode := str(session.get("mode","RIFLE"))
	var live: Control = panel(parent,"ДУЭЛЬ В ЭФИРЕ",ORANGE,Color("#172131"),12)
	live.name = "AimLive"
	var hero: Control = row(live,12)
	var picture: TextureRect = Assets.view(Assets.aim_arena_art(mode),Vector2(220,108)) as TextureRect
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero.add_child(picture)
	var identity: Control = column(hero,4)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_child(strong_label("ТЕКУЩАЯ ДУЭЛЬ  /  1 НА 1",20,ORANGE))
	identity.add_child(label("%s  ·  %s"%[mode,str(session.get("map","AIM ARENA"))],13,MUTED,true))
	var opponent: Label = label("Соперник  ·  "+str(session.get("opponent_name","OPPONENT")),16,WHITE,true)
	opponent.name = "AimLiveOpponent"
	identity.add_child(opponent)
	var combat: Control = LiveDuelView.new() as Control
	combat.name = "AimLiveCombat"
	combat.custom_minimum_size = Vector2(0,126)
	combat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	combat.call("configure",Assets.aim_arena_art(mode),str(session.get("player_name","ИГРОК")),str(session.get("opponent_name","СОПЕРНИК")))
	live.add_child(combat)
	var status: Label = label("РАЗМИНКА  ·  10 МИН",14,ORANGE,true)
	status.name = "AimLiveStatus"
	live.add_child(status)
	var round_label: Label = label("РАЗМИНКА",12,MUTED)
	round_label.name = "AimLiveRound"
	live.add_child(round_label)
	var time_label: Label = label("Игровое время  ·  0 / %d мин"%Calendar.AIM_MAX_MINUTES,12,MUTED)
	time_label.name = "AimLiveTime"
	live.add_child(time_label)
	var progress: ProgressBar = meter(live,0.0,100.0,8)
	progress.name = "AimLiveProgress"
	var timeline: HFlowContainer = HFlowContainer.new()
	timeline.name = "AimLiveTimeline"
	timeline.add_theme_constant_override("h_separation",5)
	timeline.add_theme_constant_override("v_separation",5)
	for i in range(25):
		var tile: PanelContainer = PanelContainer.new()
		tile.name = "AimLiveRound%d"%i
		tile.custom_minimum_size = Vector2(36,30)
		tile.add_theme_stylebox_override("panel",surface(Color("#202a39"),LINE,3))
		var mark: Label = label("%02d"%(i+1),11,MUTED)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tile.add_child(mark)
		timeline.add_child(tile)
	live.add_child(timeline)
	live.add_child(label("10 мин разминка  ·  3 игровых минуты на раунд  ·  перерыв после 12-го раунда",12,MUTED,true))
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
	var combat: Control = live.find_child("AimLiveCombat",true,false) as Control
	if is_instance_valid(combat):
		combat.call("set_score",score)
		var last_event: Variant = session.get("last_event",{})
		if last_event is Dictionary and not last_event.is_empty():
			combat.call("play_event",last_event)
	var status: Label = live.find_child("AimLiveStatus",true,false) as Label
	if is_instance_valid(status):
		match phase:
			"WARMUP": status.text = "РАЗМИНКА  ·  10 МИН"
			"HALFTIME": status.text = "ПЕРЕРЫВ  ·  ПОСЛЕ 12 РАУНДОВ"
			"FINISHED": status.text = "МАТЧ ЗАВЕРШЁН"
			_: status.text = "LIVE MATCH  ·  %d : %d"%[int(score[0]),int(score[1])]
	var round_label: Label = live.find_child("AimLiveRound",true,false) as Label
	if is_instance_valid(round_label):
		if phase=="FINISHED":
			round_label.text = "ИТОГ  ·  %d РАУНДОВ"%rounds.size()
		elif current>0:
			round_label.text = "РАУНД %d  ·  ДО 13 ПОБЕД"%current
		else:
			round_label.text = "РАЗМИНКА"
	var time_label: Label = live.find_child("AimLiveTime",true,false) as Label
	if is_instance_valid(time_label):
		if phase=="FINISHED":
			time_label.text = "Матч занял %d игровых минут"%elapsed
		else:
			time_label.text = "Игровое время  ·  %d / %d мин"%[elapsed,total]
	var progress: ProgressBar = live.find_child("AimLiveProgress",true,false) as ProgressBar
	if is_instance_valid(progress): progress.value = float(ui.activity_progress)
	var timeline: HFlowContainer = live.find_child("AimLiveTimeline",true,false) as HFlowContainer
	if is_instance_valid(timeline):
		for i in range(timeline.get_child_count()):
			var tile: PanelContainer = timeline.get_child(i) as PanelContainer
			var mark: Label = tile.get_child(0) as Label
			if i<rounds.size():
				var won := int(rounds[i])==0
				var tint: Color = GREEN if won else RED
				mark.text = "W" if won else "L"
				mark.add_theme_color_override("font_color",tint)
				tile.add_theme_stylebox_override("panel",surface(Color("#20372d") if won else Color("#39242a"),tint,3))
			else:
				mark.text = "%02d"%(i+1)
				mark.add_theme_color_override("font_color",MUTED)
				tile.add_theme_stylebox_override("panel",surface(Color("#202a39"),LINE,3))
			tile.visible = phase!="FINISHED" or i<rounds.size()

static func build(ui) -> void:
	Aim.sync_cups(ui.career)
	var s := Aim.state(ui.career)
	var cal := Calendar.state(ui.career)
	var busy: bool = ui.activity_busy or ui.match_busy
	var root := panel(ui.page_container, "", Color("#202328"), BG, 6)
	root.name = "AimHubWebsite"
	root.theme = platform_theme()
	var outer := root.get_parent() as Control
	outer.custom_minimum_size.y = 0.0
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var compact_cups: bool=ui.aim_tab=="CUPS"
	var hero := panel(root,"",Color("#4a3c39"),Color("#181e2a"),5 if compact_cups else 8)
	hero.name = "AimHero"
	var banner := HeroPattern.new()
	var hero_frame := hero.get_parent() as PanelContainer
	hero_frame.add_child(banner)
	hero_frame.move_child(banner,0)
	var browser := row(hero,12)
	if ui.get_viewport_rect().size.x>=1050.0: WorkspaceArt.place(browser,"AIM",Vector2(64,40) if compact_cups else Vector2(80,54))
	else: mark(browser,Vector2(40,40) if compact_cups else Vector2(58,58))
	var identity := column(browser,2)
	var brand := strong_label("AIM HUB",30 if compact_cups else 34,WHITE)
	if compact_cups and ui.get_viewport_rect().size.x>=1250.0:
		var title_line := row(identity,12)
		brand.custom_minimum_size.x=125
		title_line.add_child(brand)
		var tagline := label("СОРЕВНОВАТЕЛЬНАЯ АРЕНА  /  ОТДЕЛЬНЫЙ AIM ELO",12,ORANGE)
		tagline.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tagline.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		title_line.add_child(tagline)
	else:
		identity.add_child(brand)
		identity.add_child(label("СОРЕВНОВАТЕЛЬНАЯ АРЕНА  /  ОТДЕЛЬНЫЙ AIM ELO",12,ORANGE,true))
	var profile_frame := panel(browser,"",Color("#45445a"),Color("#202330"),4 if compact_cups else 8)
	var profile := row(profile_frame,8)
	profile_frame.get_parent().size_flags_horizontal = Control.SIZE_SHRINK_END
	profile_frame.custom_minimum_size.x = 230
	avatar(profile,ui,"you",34 if compact_cups else 44)
	var player := column(profile,0 if compact_cups else 2)
	player.custom_minimum_size.x = 140
	profile_link(ui,player,"you",str(ui.career.get("player_name","PLAYER")),17,WHITE)
	var elo_label := strong_label("AIM Elo  %d"%int(s["elo"]),17,ORANGE)
	elo_label.name="AimHeroElo"
	player.add_child(elo_label)
	var energy := label("Энергия %d/100"%int(cal["energy"]),13,MUTED)
	energy.custom_minimum_size.x = 110
	energy.name = "AimEnergy"
	player.add_child(energy)
	var close := action(browser,"← Назад",Callable(ui,"_aim_close"),false,false,34)
	close.name = "AimBrowserClose"
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.custom_minimum_size.x = 116
	close.disabled = busy
	var page := column(root,5 if compact_cups else 8)
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation",7)
	tabs.add_theme_constant_override("v_separation",5)
	page.add_child(tabs)
	var tab_codes := {"DUELS":"01","CUPS":"02","HISTORY":"03","LADDER":"04","MONTHLY":"05","PROFILES":"06"}
	for tab in TABS:
		var b := action(tabs, "%s  /  %s"%[tab_codes[tab],_tab_name(ui,tab)], Callable(ui,"_aim_switch_tab").bind(tab),false,ui.aim_tab==tab,34 if compact_cups else 42)
		b.name = "AimTab"+tab
		# FlowContainer wraps at smaller resolutions; do not rely on clipped text
		# or icon-only minimum sizes to lay out the six real tab captions.
		var tab_font: Font=b.get_theme_font("font")
		b.custom_minimum_size.x=maxf(114.0,ceilf(tab_font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x+46.0))
		b.icon = Assets.nav_icon({"DUELS":"AIM","CUPS":"TOURNAMENTS","HISTORY":"STATS","LADDER":"LADDER","MONTHLY":"LADDER","PROFILES":"ROSTER"}[tab],false)
		b.add_theme_color_override("icon_normal_color",ORANGE if ui.aim_tab==tab else MUTED)
		b.add_theme_color_override("icon_hover_color",ORANGE)
		b.add_theme_color_override("icon_pressed_color",ORANGE)
		b.disabled = busy
	var development := action(tabs,"07  /  Тренировки и навыки",Callable(ui,"_open_career_page").bind("TRAINING"),false,false,34 if compact_cups else 42)
	development.name="AimDevelopment"
	development.disabled=busy
	development.custom_minimum_size.x=210
	if ui.activity_busy and ui.activity_name=="AIM_DUEL":
		_live_duel(ui,page)
		if ui.aim_tab=="CUPS":
			_cups(ui,page,s)
		return
	if ui.aim_tab=="PROFILES":
		_platform_profile(ui,page)
		return
	ui._build_duel_challenges(page)
	match ui.aim_tab:
		"CUPS": _cups(ui, page, s)
		"HISTORY": _history(ui, page, s)
		"LADDER": _ladder(ui, page, s)
		"MONTHLY": MonthlyUI.build(ui,page)
		_: _duels(ui, page, s, cal)

# The platform profile uses the same recorded duel ledger as the general profile.
# Never resolve a FACEIT alias to its hidden owner.
static func _profile_card(parent: Control, tint: Color = VIOLET, fill: Color = Color("#152033")) -> VBoxContainer:
	var shell := PanelContainer.new()
	shell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := surface(fill,tint.darkened(0.65),9)
	skin.border_width_top=2
	shell.add_theme_stylebox_override("panel",skin)
	parent.add_child(shell)
	return column(shell,5)

static func _profile_caption(parent: Control, text: String, tint: Color = VIOLET) -> void:
	parent.add_child(strong_label(text,13,tint,true))

static func _profile_metric(parent: Control, title: String, text: String, tint: Color) -> void:
	var box := _profile_card(parent,tint,Color("#101b2c"))
	box.add_child(label(title,13,MUTED,true))
	var value := strong_label(text,26,tint)
	value.custom_minimum_size.y=30
	box.add_child(value)

static func _profile_mode_ink(mode: String) -> Color:
	match mode:
		"RIFLE": return Color("#ffb25f")
		"PISTOL": return Color("#7fcfdc")
		"AWP": return VIOLET
		_: return MUTED

static func _profile_mode_name(ui,mode: String) -> String:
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
	var modes := _profile_card(parent,VIOLET)
	modes.name="AimProfileDisciplines"
	_profile_caption(modes,"ДИСЦИПЛИНЫ / УЧЁТ")
	var total := 0
	for mode in Aim.MODES:
		var record: Dictionary=report["modes"].get(mode,{})
		total+=maxi(0,int(record.get("played",0)))
	var track := row(modes,2)
	for mode in Aim.MODES:
		var record: Dictionary=report["modes"].get(mode,{})
		var played := maxi(0,int(record.get("played",0)))
		if played==0: continue
		var segment := ColorRect.new()
		segment.color=_profile_mode_ink(mode)
		segment.custom_minimum_size.y=7
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.size_flags_stretch_ratio=float(played)
		segment.tooltip_text="%s · %.1f%%"%[_profile_mode_name(ui,mode),100.0*float(played)/float(maxi(1,total))]
		track.add_child(segment)
	if total==0:
		var empty := ColorRect.new()
		empty.color=Color("#30425b")
		empty.custom_minimum_size.y=7
		empty.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		track.add_child(empty)
	for mode in Aim.MODES:
		var record: Dictionary=report["modes"].get(mode,{})
		var played := maxi(0,int(record.get("played",0)))
		var wins := clampi(int(record.get("wins",0)),0,played)
		var tint := _profile_mode_ink(mode)
		var card := _profile_card(modes,tint,Color("#101b2c").lerp(tint,0.045))
		var headline := row(card,5)
		var title := strong_label(_profile_mode_name(ui,mode),15,tint)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		headline.add_child(title)
		headline.add_child(fixed_label(winrate(wins,played),16,tint,62))
		var sub := row(card,4)
		var games := label("%d дуэлей"%played,13,MUTED)
		games.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		sub.add_child(games)
		sub.add_child(fixed_label("%.1f%%"%(100.0*float(played)/float(total)) if total>0 else "—",13,WHITE,58))
		var bar := meter(card,float(wins),float(maxi(1,played)),5)
		bar.add_theme_stylebox_override("background",surface(Color("#26364c"),Color("#26364c"),0))
		bar.add_theme_stylebox_override("fill",surface(tint,tint,0))
		bar.tooltip_text="Процент побед в этой дисциплине"
	modes.add_child(label("Доля записанных дуэлей · процент побед",12,MUTED,true))

static func _profile_history(ui,parent: Control,report: Dictionary) -> void:
	var card := _profile_card(parent,Color("#7598c3"))
	card.name="AimProfileHistory"
	var header := row(card,6)
	var title := strong_label("ИСТОРИЯ ДУЭЛЕЙ",15,WHITE)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var filter := OptionButton.new()
	filter.name="AimProfileHistoryFilter"
	filter.custom_minimum_size.x=125
	for caption in ["Все дуэли","Рейтинговые","Остальные"]: filter.add_item(caption)
	header.add_child(filter)
	var previous := action(header,"‹",func(): pass,false,false,30)
	previous.name="AimProfileHistoryPrevious"
	previous.custom_minimum_size.x=34
	previous.size_flags_horizontal=Control.SIZE_SHRINK_END
	var count := fixed_label("",13,MUTED,62)
	header.add_child(count)
	var next := action(header,"›",func(): pass,false,false,30)
	next.name="AimProfileHistoryNext"
	next.custom_minimum_size.x=34
	next.size_flags_horizontal=Control.SIZE_SHRINK_END
	var body := column(card,3)
	body.name="AimProfileHistoryRows"
	var navigation := {"page":0}
	var recent: Array=report["recent"]
	var page_size := 4 if ui.get_viewport_rect().size.y<900.0 else 6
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
			body.add_child(label("Нет сохранённых дуэлей для этого фильтра.",14,MUTED,true))
			return
		var headings := row(body,6)
		var opponent := label("СОПЕРНИК",12,MUTED)
		opponent.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		headings.add_child(opponent)
		headings.add_child(fixed_label("РЕЖИМ",12,MUTED,92))
		headings.add_child(fixed_label("СЧЁТ",12,MUTED,64))
		headings.add_child(fixed_label("Δ ELO",12,MUTED,62))
		headings.add_child(fixed_label("ДАТА",12,MUTED,92))
		for i in range(page*page_size,mini(rows.size(),(page+1)*page_size)):
			var entry: Dictionary=rows[i]
			var won := bool(entry.get("won",false))
			var tint := GREEN if won else RED
			var shell := PanelContainer.new()
			shell.name="AimProfileDuelRow"
			var skin := surface(Color("#111d2e").lerp(tint,0.04),Color("#30435a"),4)
			skin.border_width_left=3
			skin.border_color=tint.darkened(0.5)
			shell.add_theme_stylebox_override("panel",skin)
			body.add_child(shell)
			var line := row(shell,6)
			var identity := row(line,5)
			identity.add_child(fixed_label("W" if won else "L",14,tint,20))
			var id := str(entry.get("opponent",""))
			var opponent_name := str(entry.get("name",id))
			if id=="you": opponent_name=str(ui.career.get("player_name","You"))
			var person := World.profile(ui.career,id) if not id.is_empty() and not id.begins_with("npc_alt_") else {}
			if not person.is_empty() and not bool(person.get("is_alias",false)):
				avatar(identity,ui,id,23)
				var link := action(identity,opponent_name,Callable(ui,"_aim_open_platform_profile").bind(id),false,false,25)
				link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
				link.alignment=HORIZONTAL_ALIGNMENT_LEFT
			else:
				var name_label := label(opponent_name,14,WHITE)
				name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				name_label.tooltip_text=opponent_name
				identity.add_child(name_label)
			var mode := str(entry.get("mode",""))
			line.add_child(fixed_label(_profile_mode_name(ui,mode),12,_profile_mode_ink(mode),92))
			line.add_child(fixed_label("%d:%d"%[entry["score"],entry["against"]],15,tint,64))
			var delta: Variant=entry.get("delta")
			var ink := MUTED if delta==null or int(delta)==0 else (GREEN if int(delta)>0 else RED)
			line.add_child(fixed_label("%+d"%int(delta) if delta!=null else "—",14,ink,62))
			var date := ProfileDates.date(int(entry["day"]))
			line.add_child(fixed_label("%02d.%02d.%04d"%[date["day"],date["month"],date["year"]],12,MUTED,92))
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

static func _profile_performance(ui,parent: Control,report: Dictionary,days: int) -> void:
	var card := _profile_card(parent,VIOLET)
	card.name="AimProfilePerformance"
	_profile_caption(card,"ПРОИЗВОДИТЕЛЬНОСТЬ / РЕАЛЬНЫЕ РЕЗУЛЬТАТЫ")
	var played := int(report["played"])
	var wins := int(report["wins"])
	var losses := int(report["losses"])
	var metrics := row(card,5)
	_profile_metric(metrics,"AIM ELO",str(report["rating"]),ORANGE)
	_profile_metric(metrics,"Пик ELO",str(report["peak"]) if report["peak"]!=null else "—",VIOLET)
	_profile_metric(metrics,"Победы",winrate(wins,played),GREEN)
	var summary := metrics if _profile_available_width(ui)>=1420.0 else row(card,5)
	_profile_metric(summary,"Дуэли",str(played),WHITE)
	_profile_metric(summary,"Победы / поражения","%d / %d"%[wins,losses],WHITE)
	_profile_metric(summary,"Кубки",str(report["titles"]) if report["titles"]!=null else "—",GOLD)
	result_ribbon(card,wins,losses,5)
	card.add_child(label("ELO текущий · остальные итоги за период · кубки отдельно",12,MUTED,true))
	if days>0 and (int(report["since"])==0 or int(report["since"])>int(ui.career.get("day",1))-days+1):
		card.add_child(label("Неполный архив: старые результаты могут отсутствовать.",12,GOLD,true))
	if played==0: card.add_child(label("Нет записанных дуэлей за период.",13,MUTED,true))
	var trend := _profile_card(parent,Color("#7598c3"))
	_profile_caption(trend,"ДОЛЯ ВЫИГРАННЫХ РАУНДОВ / ПОСЛЕДНИЕ 20 ДУЭЛЕЙ",Color("#7fcfdc"))
	var points: Array=[]
	for entry in report["recent"].slice(0,20): points.push_front(profile_round_share(entry))
	var graph := ProfileGraph.new()
	graph.name="AimProfileTrend"
	graph.configure("TREND",points,PackedStringArray(["Раньше","Недавно"]),Color("#7fcfdc"))
	graph.custom_minimum_size.y=95
	trend.add_child(graph)

static func _profile_available_width(ui) -> float:
	var scroll := ui.page_scroll as ScrollContainer
	return scroll.size.x-32.0 if is_instance_valid(scroll) and scroll.size.x>0.0 else ui.get_viewport_rect().size.x-32.0

# Public competition results only; private decision traits stay hidden.
static func _profile_cup_career(ui,parent:Control,id:String,embedded:bool=false) -> void:
	var book := Aim.cup_career_report(ui.career,id)
	if book.is_empty(): return
	var card := column(parent,4) if embedded else _profile_card(parent,GOLD)
	card.name="AimProfileCupCareer"
	if not embedded: _profile_caption(card,"ТУРНИРНАЯ КАРЬЕРА",GOLD)
	card.add_child(label("Учёт с "+Calendar.date_text(int(book.get("since",1))),11,MUTED,true))
	var picker := OptionButton.new()
	picker.name="AimCupCareerPeriod"
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.add_child(picker)
	picker.add_item("Все зафиксированные результаты")
	var months: Dictionary=book.get("months",{})
	var keys: Array=months.keys()
	keys.sort_custom(func(x,y): return int(x)>int(y))
	for key in keys: picker.add_item(ProfileDates.month_title(int(key),ui.ui_language))
	var content := column(card,4)
	var render := func(index:int):
		for child in content.get_children():
			content.remove_child(child)
			child.queue_free()
		var totals: Dictionary=book.get("total",{}) if index==0 else months.get(keys[index-1],{})
		var titles := int(totals.get("titles",0))
		var entries := int(totals.get("entered",0))
		# Compact detail rows instead of four large nested metric cards.
		line(content,"Титулы / финалы","%d / %d"%[titles,int(totals.get("finals",0))],GOLD)
		line(content,"Кубки / победы","%d / %d"%[entries,int(totals.get("wins",0))],WHITE)
		line(content,"Доля титулов","%.1f%%"%(100.0*float(titles)/maxi(1,entries)),GOLD)
		line(content,"Призовые","$%d"%int(totals.get("prizes",0)),GREEN)
		line(content,"Взносы","$%d"%int(totals.get("fees",0)),MUTED)
		var net := int(totals.get("prizes",0))-int(totals.get("fees",0))
		line(content,"Чистый доход",("+$%d"%net) if net>=0 else ("−$%d"%absi(net)),GREEN if net>0 else RED if net<0 else MUTED)
		line(content,"Лучший выигрыш","$%d"%int(totals.get("best_prize",0)),GOLD)
		var largest := int(totals.get("largest_title",0))
		if largest>0: line(content,"Крупнейший выигранный кубок",str(largest),GOLD)
		if index==0:
			for mode in Aim.MODES:
				var record: Dictionary=book.get("modes",{}).get(mode,{})
				if not record.is_empty():
					line(content,mode,"%d титулов / %d кубков"%[int(record.get("titles",0)),int(record.get("entered",0))],_profile_mode_ink(mode))
	picker.item_selected.connect(render)
	render.call(0)

static func _profile_cup_experience(ui,parent:Control,id:String,days:int,embedded:bool=false) -> void:
	var aim: Dictionary=ui.career.get("aim_hub",{})
	var saved: Variant=aim.get("recent_cups",[]) if id=="you" else aim.get("npc_stats",{}).get(id,{}).get("recent_cups",[])
	if not saved is Array: return
	var today := int(ui.career.get("day",1))
	var entries: Array=[]
	for item in saved:
		if not item is Dictionary: continue
		var age := today-int(item.get("day",today))
		if age<0 or (days>0 and age>=days): continue
		entries.append(item)
	if entries.is_empty(): return
	var card := column(parent,4) if embedded else _profile_card(parent,GOLD)
	card.name="AimProfileRecentCups"
	_profile_caption(card,"ПОСЛЕДНИЕ КУБКИ",GOLD)
	var history := column(card,4)
	for i in range(entries.size()):
		var item: Dictionary=entries[i]
		var entry_row := column(history,2)
		entry_row.visible=i<4
		if i>0: entry_row.add_child(HSeparator.new())
		var line_row := row(entry_row,6)
		var description := column(line_row,1)
		description.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		description.add_child(strong_label(str(item.get("mode",""))+" · "+Calendar.date_text(int(item.get("day",today))),12,WHITE,true))
		var champion := bool(item.get("champion",false))
		var detail := "ЧЕМПИОН" if champion else "Побед в парах: %d"%int(item.get("wins",0))
		description.add_child(label(detail,11,GOLD if champion else MUTED,true))
		var prize := int(item.get("prize",0))
		var fee := int(item.get("fee",0))
		var net := prize-fee
		var amount := column(line_row,1)
		amount.add_child(fixed_label(("+$%d"%net) if net>=0 else ("−$%d"%absi(net)),15,GREEN if net>0 else RED if net<0 else MUTED))
		amount.add_child(fixed_label("Чистыми",10,MUTED))
		var opponents: Variant=item.get("opponents",[])
		if opponents is Array and not opponents.is_empty():
			var last: Variant=opponents.back()
			if last is Dictionary:
				var other := str(last.get("id",""))
				if not other.is_empty() and not other.begins_with("npc_alt_"):
					var encounter := row(entry_row,4)
					var result_text := "ПОБЕДА" if bool(last.get("won",false)) else "ПОРАЖЕНИЕ"
					encounter.add_child(fixed_label(result_text,10,GREEN if bool(last.get("won",false)) else RED))
					var opponent_link := profile_link(ui,encounter,other,name_for(ui,other),11,MUTED)
					opponent_link.tooltip_text="Последняя сыгранная пара в этом кубке"
	if entries.size()>4:
		var more := action(card,"Показать все %d"%entries.size(),Callable(),false,false,28)
		more.pressed.connect(func():
			var expanded: bool=not history.get_child(4).visible
			for i in range(4,history.get_child_count()): history.get_child(i).visible=expanded
			more.text="Свернуть список" if expanded else "Показать все %d"%entries.size()
			more.tooltip_text=more.text)

# A single compact tournament summary. Detailed month archive and recent
# results are built only on demand; no empty panel for new profiles.
static func _profile_cups_section(ui,parent:Control,id:String,days:int) -> void:
	var book := Aim.cup_career_report(ui.career,id)
	var aim: Dictionary=ui.career.get("aim_hub",{})
	var saved: Variant=aim.get("recent_cups",[]) if id=="you" else aim.get("npc_stats",{}).get(id,{}).get("recent_cups",[])
	var has_recent := false
	var today := int(ui.career.get("day",1))
	if saved is Array:
		for item in saved:
			if not item is Dictionary: continue
			var age := today-int(item.get("day",today))
			if age>=0 and (days==0 or age<days):
				has_recent=true
				break
	if book.is_empty() and not has_recent: return
	var card := _profile_card(parent,GOLD)
	card.name="AimProfileCupsSection"
	_profile_caption(card,"ТУРНИРНАЯ КАРЬЕРА",GOLD)
	if not book.is_empty():
		var total: Dictionary=book.get("total",{})
		line(card,"Учтённые титулы / кубки","%d / %d"%[int(total.get("titles",0)),int(total.get("entered",0))],GOLD)
		var net := int(total.get("prizes",0))-int(total.get("fees",0))
		line(card,"Чистый доход",("+$%d"%net) if net>=0 else ("−$%d"%absi(net)),GREEN if net>0 else RED if net<0 else MUTED)
	var details := column(card,4)
	details.hide()
	var toggle := action(card,"Подробности и архив  ▾",Callable(),false,false,28)
	toggle.name="AimProfileCupsToggle"
	# Keep expansion local to the viewed profile; changing the player resets it.
	toggle.pressed.connect(func():
		if details.visible:
			details.hide()
			toggle.text="Подробности и архив  ▾"
		else:
			if details.get_child_count()==0:
				details.add_child(HSeparator.new())
				_profile_cup_career(ui,details,id,true)
				_profile_cup_experience(ui,details,id,days,true)
			details.show()
			toggle.text="Скрыть подробности  ▴"
		toggle.tooltip_text=toggle.text)
	card.move_child(toggle,details.get_index())

static func _platform_profile(ui, page: Control) -> void:
	var id := str(ui.get_meta("aim_platform_profile","you"))
	var person := World.profile(ui.career,id)
	# Load lazily: the shared stats service imports AIM, not its platform UI.
	var stats = load("res://scripts/profile_mode_stats.gd")
	var bar := row(page,6)
	var back := action(bar,"‹ Назад",Callable(ui,"_aim_back_from_platform_profile"),false,false,32)
	back.name="AimProfileBack"
	back.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x=92
	var title := strong_label("ПРОФИЛЬ ИГРОКА / AIM HUB",16,VIOLET)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var mine := action(bar,"Мой профиль",Callable(ui,"_aim_open_platform_profile").bind("you"),false,id=="you",32)
	mine.name="AimProfileMine"
	mine.size_flags_horizontal=Control.SIZE_SHRINK_END
	mine.custom_minimum_size.x=126
	if person.is_empty() or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)):
		page.add_child(label("Этот профиль недоступен.",14,MUTED,true))
		return
	var root := column(page,6)
	root.name="AimPlatformProfile"
	root.set_meta("profile_id",id)
	var controls := row(root,6)
	var hint := label("Отдельный рейтинг 1 на 1 · сохранённые результаты",13,MUTED,true)
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	controls.add_child(hint)
	var period := OptionButton.new()
	period.name="ProfileAimPeriod"
	period.custom_minimum_size=Vector2(170,32)
	for caption in ["За всё время","За 30 дней","За 365 дней"]: period.add_item(caption)
	period.select(clampi(int(ui.get_meta("profile_aim_period",0)),0,2))
	controls.add_child(period)
	var content := column(root,6)
	content.name="AimProfileRecordedStats"
	var render := func(index: int):
		ui.set_meta("profile_aim_period",index)
		for child in content.get_children():
			content.remove_child(child)
			child.queue_free()
		var days: int=[0,30,365][index]
		var report: Dictionary=stats.duels(ui.career,person,days)
		var layout: BoxContainer=row(content,8) if _profile_available_width(ui)>=960.0 else column(content,6)
		var left := column(layout,6)
		if layout is HBoxContainer:
			left.custom_minimum_size.x=260
			left.size_flags_horizontal=Control.SIZE_FILL
		var dossier := _profile_card(left,ORANGE)
		dossier.name="AimProfileDossier"
		_profile_caption(dossier,"PLAYER DOSSIER / AIM",ORANGE)
		var hero := row(dossier,8)
		avatar(hero,ui,id,60)
		var copy := column(hero,2)
		copy.add_child(strong_label(str(person.get("name",id)),24,WHITE,true))
		var role := RoleDisplay.preferred(ui.career if id=="you" else person)
		copy.add_child(label(role,13,RoleDisplay.ink(role)))
		var score := row(dossier,6)
		var rating := strong_label(str(report["rating"]),34,ORANGE)
		rating.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		score.add_child(rating)
		score.add_child(fixed_label("AIM ELO",13,MUTED,70))
		var link := action(dossier,"Профиль LINK  ↗",Callable(ui,"_open_link_identity").bind(id),false,false,32)
		link.name="AimGeneralProfile"
		_profile_modes(ui,left,report)
		var right := column(layout,6)
		_profile_performance(ui,right,report,days)
		_profile_cups_section(ui,right,id,days)
		_profile_history(ui,right,report)
	period.item_selected.connect(render)
	render.call(period.selected)

# Read-only projection of the same eligibility/arrival windows used by search.
static func _queue_stamp(c: Dictionary) -> int:
	return (int(c.get("day",1))-1)*1440+int(c.get("calendar",{}).get("minute",0))

static func _update_duel_queue(ui,host: Control) -> void:
	var stamp := _queue_stamp(ui.career)
	var bucket := floori(float(stamp)/3.0)
	if int(host.get_meta("queue_bucket",-1))==bucket: return
	var pools := Aim.queue_snapshot(ui.career)
	var total := 0
	for mode in Aim.MODES:
		var count: int = pools[mode].size()
		total += count
		var value := host.find_child("AimQueue"+mode,true,false) as Label
		if is_instance_valid(value):
			value.text = "%s  %d"%[mode,count]
			value.add_theme_color_override("font_color",ORANGE if mode==ui.aim_mode else WHITE)
	var status := host.find_child("AimQueueStatus",true,false) as Label
	if is_instance_valid(status):
		var minute := posmod(stamp,1440)
		status.text = "● LIVE · ищут %d · %02d:%02d"%[total,minute/60,minute%60]
	host.set_meta("queue_bucket",bucket)

static func refresh_duel_queue(ui) -> void:
	if ui.active_page!="AIM" or ui.aim_tab!="DUELS" or not is_instance_valid(ui.page_container): return
	var host := ui.page_container.find_child("AimQueueLive",true,false) as Control
	if is_instance_valid(host) and host.is_visible_in_tree(): _update_duel_queue(ui,host)

static func _queue_widget(ui,parent: Control) -> void:
	var host := panel(parent,"",LINE,Color("#151e28"),5)
	host.name = "AimQueueLive"
	host.add_theme_constant_override("separation",3)
	var status := label("",12,GREEN)
	status.name = "AimQueueStatus"
	status.mouse_filter = Control.MOUSE_FILTER_STOP
	status.tooltip_text = "Доступные NPC, которые сейчас ищут рейтинговую дуэль. Обновление каждые 3 игровые минуты."
	host.add_child(status)
	var modes := row(host,4)
	for mode in Aim.MODES:
		var tile := panel(modes,"",ORANGE.darkened(0.35) if mode==ui.aim_mode else LINE,ALT,3)
		var value := strong_label("",13,WHITE)
		value.name = "AimQueue"+mode
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(value)
	_update_duel_queue(ui,host)

static func _duels(ui, page: Control, s: Dictionary, cal: Dictionary) -> void:
	var offer := Aim.money_offer(ui.career)
	page.add_child(strong_label("Дуэли 1 на 1",32,WHITE,true))
	page.add_child(label("Соревновательная арена · выбери дисциплину и найди соперника",15,MUTED,true))
	var stats := HFlowContainer.new()
	stats.add_theme_constant_override("h_separation",7)
	stats.add_theme_constant_override("v_separation",7)
	page.add_child(stats)
	metric(stats, "AIM Elo", str(int(s["elo"])), ORANGE)
	metric(stats, "Пик", str(int(s["peak"])))
	metric(stats, "Победы", str(int(s["wins"])), GREEN)
	metric(stats, "Поражения", str(int(s["losses"])), RED)
	metric(stats, "Процент побед", winrate(int(s["wins"]), int(s["played"])))
	metric(stats,"Кубки",str(int(s["titles"])),ORANGE)
	metric(stats,"Призовые","$%d"%int(s["prize"]),ORANGE)
	var cash_title := "Денежные дуэли" + (" · 1" if not offer.is_empty() else "")
	var views := subviews(ui,page,"AimDuelView",["Рейтинг","Сила и сообщество",cash_title])
	var duel_tabs := views[0].get_parent() as TabContainer
	_cash_duels(ui,views[2],offer)
	var available_width: float = ui.page_scroll.size.x if is_instance_valid(ui.page_scroll) and ui.page_scroll.size.x>100.0 else ui.get_viewport_rect().size.x
	var horizontal: bool = available_width >= 1100.0
	var content: Control = row(views[0],12) if horizontal else column(views[0])
	var info_content: Control = row(views[1],8) if horizontal else column(views[1])
	var info_left := column(info_content,6)
	var info_right := column(info_content,6)
	var left := column(content)
	left.size_flags_stretch_ratio = 1.65
	var selection := panel(left, "ВЫБЕРИ ДИСЦИПЛИНУ",LINE,PANEL,12)
	selection.add_child(label("1v1 · до 13 победных раундов · %d–%d мин · %d энергии" % [Calendar.AIM_MINUTES,Calendar.AIM_MAX_MINUTES,Calendar.AIM_ENERGY],13,MUTED,true))
	var modes := HFlowContainer.new()
	modes.add_theme_constant_override("h_separation",8)
	modes.add_theme_constant_override("v_separation",8)
	selection.add_child(modes)
	for i in range(Aim.MODES.size()):
		var mode: String = Aim.MODES[i]
		var selected: bool = ui.aim_mode == mode
		var discipline_ink: Color = [Color("#ffb25f"),Color("#7fcfdc"),Color("#b39aff")][i]
		var mode_ink := ORANGE if selected else discipline_ink
		var card := panel(modes, "",mode_ink if selected else discipline_ink.darkened(0.65),Color("#30241d") if selected else ALT.lerp(discipline_ink,0.045),7)
		(card.get_parent() as PanelContainer).custom_minimum_size.x=152
		var badge_row := row(card,4)
		mark(badge_row,Vector2(30,26),mode_ink)
		var code := strong_label("0%d / %s"%[i+1,mode],18,mode_ink)
		code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		badge_row.add_child(code)
		var picture := Assets.view(Assets.aim_arena_art(mode),Vector2(0,72 if ui.get_viewport_rect().size.y<820.0 else (106 if ui.get_viewport_rect().size.y<1000.0 else 136)))
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		card.add_child(picture)
		var choose := action(card, "ВЫБРАНО" if selected else "ВЫБРАТЬ", Callable(ui, "_aim_select_mode").bind(i), false, selected, 37)
		choose.name = "AimMode" + mode
		choose.disabled = ui.match_busy or ui.activity_busy
		var caption := label(Aim.map_pool_label(mode), 12, MUTED)
		caption.tooltip_text = Aim.map_pool_description(mode)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(caption)
		var mode_stat: Dictionary = s["mode_stats"].get(mode,{})
		var played := int(mode_stat.get("played",0))
		var wins := int(mode_stat.get("wins",0))
		var discipline_stats := label("%d дуэлей · %d побед" % [played,wins],13,MUTED,true)
		discipline_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(discipline_stats)
		var rate := meter(card,float(wins),float(maxi(1,played)),4)
		rate.add_theme_stylebox_override("fill",surface(discipline_ink,discipline_ink,0))
		rate.mouse_filter=Control.MOUSE_FILTER_STOP
		rate.tooltip_text="Винрейт: "+winrate(wins,played)
	if not offer.is_empty():
		var invitation := action(left,"Есть предложение денежной дуэли →",func(): duel_tabs.current_tab = 2,false,false,38)
		invitation.name = "AimCashInvitation"
		invitation.disabled = ui.match_busy or ui.activity_busy
	var mechanics := panel(info_left, "МЕХАНИЧЕСКАЯ СИЛА")
	var power := Aim.power(ui.career, ui.aim_mode)
	mechanics.add_child(label("%.1f / 100" % power, 29, WHITE))
	meter(mechanics, power)
	var weights: Dictionary = Aim.WEIGHTS[ui.aim_mode]
	var labels := {"aim":"Аим","reaction":"Реакция","spray":"Спрей","movement":"Движение","crosshair":"Прицел","clutch":"Самообладание","positioning":"Позиция"}
	for key in weights:
		var r := row(mechanics, 6)
		var l := label(str(labels.get(key,key)) if ui.ui_language == "ru" else str(Attributes.LABELS.get(key,key)), 13, MUTED, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		var bar := meter(r, float(weights[key]) * 100.0)
		bar.custom_minimum_size.x = 60
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value := label("%.0f%%" % (float(weights[key])*100.0), 13)
		value.custom_minimum_size.x = 42
		r.add_child(value)
	var right := column(content)
	var today := panel(right, "ДУЭЛИ СЕГОДНЯ")
	var today_limit := Calendar.MAX_AIM_CUP if int(cal["aim"])>Calendar.MAX_AIM else Calendar.MAX_AIM
	line(today,"Дуэли / энергия","%d / %d   ·   %d / 100"%[int(cal["aim"]),today_limit,int(cal["energy"])],ORANGE)
	var slots := row(today, 4)
	for i in range(Calendar.MAX_AIM_CUP if int(cal["aim"])>Calendar.MAX_AIM else Calendar.MAX_AIM):
		var c := ColorRect.new()
		c.color = ORANGE if i < int(cal["aim"]) else Color("#29435e")
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.custom_minimum_size.y = 7
		slots.add_child(c)
	line(today,"Лимит с кубками",str(Calendar.MAX_AIM_CUP))
	meter(today, float(cal["energy"]))
	var rules := panel(info_right, "ПРАВИЛА ДУЭЛИ")
	line(rules, "Формат", "1v1")
	line(rules, "До", "13 раундов")
	line(rules, "Длительность", "%d–%d мин" % [Calendar.AIM_MINUTES,Calendar.AIM_MAX_MINUTES])
	line(rules, "Темп", "10 мин разминка · 3 мин/раунд")
	line(rules, "Стоимость", str(Calendar.AIM_ENERGY))
	var d: Dictionary = s["mode_stats"].get(ui.aim_mode,{})
	line(rules, "Победы / дуэли", "%d / %d" % [int(d.get("wins",0)),int(d.get("played",0))])
	var reason := Calendar.reason(ui.career, "AIM_DUEL")
	var controls := panel(right,"РЕЙТИНГОВЫЙ ПОДБОР",ORANGE,Color("#18263a"),7)
	controls.name = "AimRankedControls"
	controls.add_theme_constant_override("separation",7)
	var map_summary := label("%s  /  %s  ·  1v1" % [ui.aim_mode,Aim.map_pool_label(ui.aim_mode)],14,ORANGE,true)
	map_summary.tooltip_text = Aim.map_pool_description(ui.aim_mode)
	controls.add_child(map_summary)
	right.move_child(controls.get_parent(),0)
	_queue_widget(ui,controls)
	duel_tabs.tab_changed.connect(func(index: int):
		if index==0: refresh_duel_queue(ui))
	var p: Dictionary = World.profile(ui.career,ui.aim_opponent) if not ui.aim_opponent.is_empty() else {}
	var found := not p.is_empty()
	var slot := panel(controls,"",GREEN.darkened(0.5) if found else LINE,Color("#1b2b26") if found else ALT,5)
	slot.name = "AimOpponentSlot"
	var slot_row := row(slot,6)
	slot_row.custom_minimum_size.y = 44
	slot_row.mouse_filter = Control.MOUSE_FILTER_PASS
	if found: avatar(slot_row,ui,str(p["id"]),36)
	else: mark(slot_row,Vector2(36,36),MUTED)
	var info := column(slot_row,1)
	info.add_child(label("СОПЕРНИК НАЙДЕН" if found else "ПОДБОР СОПЕРНИКА",11,GREEN if found else MUTED))
	if found:
		var details := row(info,5)
		profile_link(ui,details,str(p["id"]),str(p["name"]),15)
		details.add_child(fixed_label("%d Elo"%Aim.rating(ui.career,p),12,ORANGE,65))
	else:
		var waiting := label("Готов к поиску",15,WHITE)
		waiting.custom_minimum_size.y = 19
		info.add_child(waiting)
	var actions := row(controls,5)
	var search := action(actions,"НАЙТИ ДУЭЛЬ" if not found else "Другой соперник",Callable(ui,"_aim_find"),not found,false,46)
	search.name = "AimFind"
	var play := action(actions,"ИГРАТЬ",Callable(ui,"_aim_play").bind(false),found,false,46)
	play.name = "AimPlay"
	var blocked: bool = ui.match_busy or ui.activity_busy or not reason.is_empty()
	search.disabled = blocked
	play.disabled = blocked or not found
	var hint: String = ui._t("Finish the current activity first.") if ui.match_busy or ui.activity_busy else ui._t(reason)
	SharedSkin.set_button_hint(search,hint)
	SharedSkin.set_button_hint(play,hint if found else "Сначала найди соперника")
	var notice := label(ui._t(reason) if not reason.is_empty() else (ui.aim_notice if not ui.aim_notice.is_empty() else "%d мин · %d энергии"%[Calendar.AIM_MINUTES,Calendar.AIM_ENERGY]),12,RED if not reason.is_empty() else MUTED)
	notice.custom_minimum_size.y = 17
	controls.add_child(notice)
	_recent_panels(ui,views[0],s,horizontal)
	var feed := panel(info_right,"ПОСЛЕДНИЕ ДУЭЛИ ИГРОКОВ")
	feed.name = "AimNpcDuels"
	if s["npc_history"].is_empty():
		feed.add_child(label("Пока нет записанных дуэлей. Продвинь игровое время.",13,MUTED,true))
	for duel in s["npc_history"].slice(0,3 if ui.get_viewport_rect().size.y<820.0 else 6):
		if not duel is Dictionary:
			continue
		var r := row(feed,6)
		profile_link(ui,r,str(duel.get("a","")),str(duel.get("a_name","—")),14)
		r.add_child(fixed_label("%d : %d"%[int(duel.get("our_score",0)),int(duel.get("enemy_score",0))],14,WHITE,58))
		profile_link(ui,r,str(duel.get("b","")),str(duel.get("name","—")),14)
		r.add_child(label("%s · %+d / %+d" % [str(duel.get("mode","")),int(duel.get("a_delta",0)),int(duel.get("b_delta",0))],12,MUTED,true))

static func _recent_panels(ui, parent: Control, s: Dictionary, horizontal: bool) -> void:
	var strip: Control = row(parent,10) if horizontal else column(parent)
	var recent := panel(strip,"ТВОЯ ПОСЛЕДНЯЯ ДУЭЛЬ")
	recent.name = "AimRecentSummary"
	if s["history"].is_empty():
		recent.add_child(label("Пока нет матчей",18,WHITE,true))
		recent.add_child(label("История начнётся с первой сыгранной дуэли.",13,MUTED,true))
	else:
		var last: Dictionary = s["history"][0]
		var rr := row(recent,7)
		avatar(rr,ui,str(last.get("b","")),32)
		profile_link(ui,rr,str(last.get("b","")),str(last.get("name","—")),16)
		rr.add_child(fixed_label("%d : %d"%[int(last.get("our_score",0)),int(last.get("enemy_score",0))],20,GREEN if bool(last.get("won",false)) else RED,70))
		var meta_row := row(recent,4)
		var outcome := label("ПОБЕДА" if bool(last.get("won",false)) else "ПОРАЖЕНИЕ",12,GREEN if bool(last.get("won",false)) else RED)
		outcome.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		meta_row.add_child(outcome)
		meta_row.add_child(fixed_label(str(last.get("mode","")),12,VIOLET))
		meta_row.add_child(fixed_label("%+d Elo"%int(last.get("elo_delta",0)) if bool(last.get("ranked",false)) else "—",12,ORANGE))
		result_ribbon(recent,int(last.get("our_score",0)),int(last.get("enemy_score",0)),4)
	var open := action(recent,"Вся история →",Callable(ui,"_aim_switch_tab").bind("HISTORY"),false,false,32)
	open.disabled = ui.match_busy or ui.activity_busy
	var community := panel(strip,"СООБЩЕСТВО / ПОСЛЕДНЕЕ")
	community.name = "AimCommunityPreview"
	for duel in s["npc_history"].slice(0,2):
		if not duel is Dictionary: continue
		var rr := row(community,5)
		var left_score := int(duel.get("our_score",0))
		var right_score := int(duel.get("enemy_score",0))
		profile_link(ui,rr,str(duel.get("a","")),str(duel.get("a_name","—")),13,GREEN if left_score>right_score else WHITE)
		rr.add_child(fixed_label("%d : %d"%[left_score,right_score],15,VIOLET,62))
		profile_link(ui,rr,str(duel.get("b","")),str(duel.get("name","—")),13,GREEN if right_score>left_score else WHITE)
	if s["npc_history"].is_empty():
		community.add_child(label("Пока нет записанных дуэлей",14,MUTED,true))
	var power_panel := panel(strip,"СИЛА ДИСЦИПЛИНЫ")
	var power_value := Aim.power(ui.career,ui.aim_mode)
	var power_row := row(power_panel,4)
	mark(power_row,Vector2(32,32),VIOLET)
	var power_label := strong_label("%s / %.1f"%[ui.aim_mode,power_value],23,VIOLET)
	power_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	power_row.add_child(power_label)
	var power_bar := meter(power_panel,power_value,100,6)
	power_bar.add_theme_stylebox_override("fill",surface(VIOLET,VIOLET,0))
	power_panel.add_child(label("На основе реальных навыков",13,MUTED,true))

static func _cash_duels(ui, page: Control, offer: Dictionary) -> void:
	var cash_layout: Control = row(page,8) if ui.get_viewport_rect().size.x >= 1060.0 else column(page)
	var cash_search := panel(cash_layout,"ПОИСК ДУЭЛИ НА ДЕНЬГИ",ORANGE,PANEL,12)
	cash_search.name = "AimCashSearch"
	cash_search.size_flags_stretch_ratio = 1.4
	var balance := int(Aim._cup_wallet(ui.career,"you").get("balance",0))
	var reason := Calendar.reason(ui.career,"AIM_DUEL")
	var grouped: bool = not ui.party_ids.is_empty()
	var busy: bool = ui.match_busy or ui.activity_busy
	var balance_row := row(cash_search,10)
	metric(balance_row,"Доступный баланс","$%d"%balance,ORANGE)
	metric(balance_row,"AIM Elo","Не меняется")
	cash_search.add_child(label("Выбери дисциплину и нажми сумму для поиска. У соперника тоже должны быть деньги.",14,MUTED,true))
	var modes := row(cash_search,6)
	for i in range(Aim.MODES.size()):
		var mode: String = Aim.MODES[i]
		var pick := action(modes,mode,Callable(ui,"_aim_select_mode").bind(i),false,ui.aim_mode==mode,38)
		pick.name = "AimCashMode"+mode
		pick.disabled = busy
	var stakes := row(cash_search,6)
	for stake in [5,25,50,100,250]:
		var available: bool = balance>=int(stake) and not busy and not grouped and reason.is_empty() and offer.is_empty()
		var stake_card := panel(stakes,"",GOLD.darkened(0.5) if available else LINE,ALT.lerp(GOLD,0.06) if available else PANEL,3)
		stake_card.add_theme_constant_override("separation",2)
		var search := action(stake_card,"$%d"%stake,Callable(ui,"_aim_find_money").bind(stake),false,false,36)
		var pot := label("Банк $%d"%(2*stake),11,GOLD if available else MUTED)
		pot.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		stake_card.add_child(pot)
		search.name = "AimCashStake%d"%stake
		search.tooltip_text = "Взнос $%d · Победитель получает $%d"%[stake,2*stake]
		search.disabled = busy or grouped or not reason.is_empty() or balance<stake or not offer.is_empty()
		var cash_reason: String = ui._t("Finish the current activity first.") if busy else ui._t("LEAVE YOUR PARTY FIRST") if grouped else ui._t(reason) if not reason.is_empty() else "Недостаточно денег для этого взноса." if balance<stake else "Сначала ответь на текущее предложение."
		SharedSkin.set_button_hint(search,cash_reason,search.tooltip_text)
	if grouped:
		cash_search.add_child(label("Выйди из группы, чтобы искать денежную дуэль.",14,RED,true))
	elif not reason.is_empty():
		cash_search.add_child(label(ui._t(reason),14,RED,true))
	elif balance<5:
		cash_search.add_child(label("Нужно минимум $5. Рейтинговые дуэли бесплатны.",14,MUTED,true))
	elif not ui.aim_notice.is_empty():
		cash_search.add_child(label(ui.aim_notice,14,MUTED,true))
	var cash_card := panel(cash_layout,"ПРЕДЛОЖЕНИЕ ДУЭЛИ",ORANGE if not offer.is_empty() else VIOLET,Color("#1c1c2d"),12)
	var notes := row(page,8)
	var rule := panel(notes,"КАК ЭТО РАБОТАЕТ")
	rule.add_child(label("Оба игрока вносят одинаковую сумму. Победитель получает банк.",14,MUTED,true))
	var risk := panel(notes,"ЧИСТЫЙ РЕЗУЛЬТАТ")
	risk.add_child(label("Победа: +взнос  /  Поражение: −взнос",16,GOLD,true))
	risk.add_child(label("Рейтинговый Elo не меняется.",13,MUTED,true))
	if offer.is_empty():
		mark(cash_card,Vector2(0,88),VIOLET,"CASH")
		var empty := label("Нет предложения",24,WHITE,true)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cash_card.add_child(empty)
		cash_card.add_child(label("Денежные дуэли редки. Поиск может занять время и закончиться без соперника.",14,MUTED,true))
		return
	var offer_row := row(cash_card,8)
	avatar(offer_row,ui,str(offer["id"]),48)
	profile_link(ui,offer_row,str(offer["id"]),name_for(ui,str(offer["id"])),19)
	cash_card.add_child(label(str(offer["text"]),14,WHITE,true))
	line(cash_card,"Дисциплина",str(offer.get("mode","RIFLE")),ORANGE)
	var stake := int(offer["stake"])
	line(cash_card,"Твой взнос","$%d"%stake)
	line(cash_card,"Победитель получает","$%d"%(2*stake),GREEN)
	line(cash_card,"Чистый результат","+$%d / -$%d"%[stake,stake])
	line(cash_card,"Истекает через","%d мин"%maxi(0,int(offer.get("expires",0))-int(Calendar.state(ui.career)["minute"])))
	var buttons := row(cash_card,6)
	var accept := action(buttons,"ПРИНЯТЬ",Callable(ui,"_aim_play").bind(false,"",true),true,false,42)
	accept.name = "AimCashAccept"
	accept.disabled = busy or grouped or not reason.is_empty() or balance<stake
	SharedSkin.set_button_hint(accept,ui._t("Finish the current activity first.") if busy else ui._t("LEAVE YOUR PARTY FIRST") if grouped else ui._t(reason) if not reason.is_empty() else "Недостаточно денег для этого взноса.")
	var decline := action(buttons,"ОТКАЗАТЬСЯ",func():
		Aim.state(ui.career)["money_offer"] = {}
		ui._save_faceit_social()
		ui._show_page("AIM"),false,false,42)
	decline.name = "AimCashDecline"
	decline.disabled = busy

# Original vector trophies: three silhouettes, not a generic currency icon.
# No runtime texture downloads, timers or animated redraws.
class CupEmblem extends Control:
	var tier: int = 0
	var ink := Color("#b39aff")
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var s := minf(size.x,size.y)/96.0
		if s<=0.0: return
		draw_set_transform(size*0.5,0.0,Vector2(s,s))
		draw_circle(Vector2.ZERO,41,Color(ink,0.045),true,-1.0,true)
		draw_arc(Vector2.ZERO,39,0.0,TAU,64,Color(ink,0.26),1.0,true)
		draw_arc(Vector2.ZERO,45,-PI*0.8,PI*0.1,40,Color(ink,0.38),1.0,true)
		for side in [-1,1]:
			var x := float(side)
			if tier==2:
				for i in range(3):
					var y := -16.0+float(i)*12.0
					draw_colored_polygon(PackedVector2Array([Vector2(x*19,y+8),Vector2(x*(39-i*4),y-6),Vector2(x*(28-i*2),y+9)]),Color(ink,0.24+0.12*i))
			else:
				draw_polyline(PackedVector2Array([Vector2(x*18,-19),Vector2(x*31,-19),Vector2(x*31,-4),Vector2(x*25,3),Vector2(x*15,4)]),Color(ink,0.80),2.6,true)
		var outline := PackedVector2Array([Vector2(-19,-24),Vector2(19,-24),Vector2(17,-4),Vector2(10,9),Vector2(4,13),Vector2(4,24),Vector2(15,27),Vector2(15,32),Vector2(-15,32),Vector2(-15,27),Vector2(-4,24),Vector2(-4,13),Vector2(-10,9),Vector2(-17,-4)])
		draw_colored_polygon(outline,ink.darkened(0.58))
		var shine := PackedVector2Array([Vector2(-19,-24),Vector2(0,-24),Vector2(0,13),Vector2(-10,9),Vector2(-17,-4)])
		draw_colored_polygon(shine,ink.darkened(0.27))
		outline.append(outline[0])
		draw_polyline(outline,ink,1.8,true)
		draw_line(Vector2(-20,-24),Vector2(20,-24),ink.lightened(0.42),2.4,true)
		draw_line(Vector2(-14,28),Vector2(14,28),ink.lightened(0.15),1.5,true)
		if tier==0:
			draw_arc(Vector2(0,-8),7,0,TAU,32,ink.lightened(0.45),2,true)
			draw_circle(Vector2(0,-8),2.0,ink.lightened(0.35))
		elif tier==1:
			draw_polyline(PackedVector2Array([Vector2(-9,-12),Vector2(0,-3),Vector2(9,-12)]),ink.lightened(0.45),2.2,true)
			draw_polyline(PackedVector2Array([Vector2(-9,-5),Vector2(0,4),Vector2(9,-5)]),ink.lightened(0.25),2.2,true)
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(-10,-13),Vector2(-5,-5),Vector2(0,-16),Vector2(5,-5),Vector2(10,-13),Vector2(8,1),Vector2(-8,1)]),ink.lightened(0.42))
		draw_set_transform(Vector2.ZERO)

static func _cup_ink(fund: int) -> Color:
	return GOLD if fund>=200 else (ORANGE if fund>=50 else VIOLET)

# Branding follows the event class rather than the changing cash pool.
static func _cup_class_fund(cup: Dictionary) -> int:
	if int(cup.get("format_version",0))==Aim.EVENING_VERSION:
		match int(cup.get("entry_fee",0)):
			0: return 10
			2: return 50
			5: return 200
	return Aim.prize_pool(cup)

static func _cup_title(ui, fund: int) -> String:
	if fund==10: return "КУБОК НОВИЧКОВ"
	if fund==50: return "КУБОК ПРЕТЕНДЕНТОВ"
	if fund==200: return "КУБОК МАСТЕРОВ"
	return "ЕЖЕДНЕВНЫЙ КУБОК"

static func _cup_status(ui,status: String) -> String:
	match status:
		"OPEN": return "РЕГИСТРАЦИЯ"
		"PENDING": return "СКОРО"
		"STARTED","ACTIVE": return "ИДЁТ ТУРНИР"
		"FINISHED","CHAMPION","ELIMINATED": return "ЗАВЕРШЁН"
		"CANCELLED": return "ОТМЕНЁН"
		"EXPIRED": return "ВРЕМЯ ВЫШЛО"
		_: return status

static func _cup_status_color(status: String) -> Color:
	return GREEN if status=="OPEN" else (ORANGE if status in ["ACTIVE","STARTED"] else (RED if status in ["CANCELLED","EXPIRED"] else MUTED))

static func _cup_chip(parent: Control,caption: String,ink: Color) -> void:
	var chip := PanelContainer.new()
	chip.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	chip.add_theme_stylebox_override("panel",surface(Color("#131923").lerp(ink,0.09),ink.darkened(0.58),4))
	parent.add_child(chip)
	chip.add_child(fixed_label(caption,11,ink))

static func _cup_countdown(ui,reg: Dictionary,now: int) -> String:
	var status := str(reg.get("status",""))
	var at := int(reg.get("open",now)) if status=="PENDING" else int(reg.get("close",now))
	if not status in ["OPEN","PENDING"]: return _cup_status(ui,status)
	var left := maxi(0,at-now)
	return "До регистрации %02d:%02d"%[left/60,left%60] if status=="PENDING" else "До старта %02d:%02d"%[left/60,left%60]

# Entire compact event tile is one real button. Decorative children never
# steal clicks; the existing selection callback and busy lock are unchanged.
static func _cup_tile_passive(node: Node) -> void:
	if node is Control: node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in node.get_children(): _cup_tile_passive(child)

static func _cup_card(ui,parent:Control,event:Dictionary,selected:bool,now:int) -> void:
	var id := str(event["id"])
	var fund := Aim.prize_pool(event)
	var class_fund := _cup_class_fund(event)
	var ink := _cup_ink(class_fund)
	var status := str(event["status"])
	var capacity := maxi(1,int(event["capacity"]))
	var enrolled: Array=event["roster"]
	var fee := Aim.entry_fee(event)
	var frame := PanelContainer.new()
	frame.name="AimCupCard_"+id
	frame.custom_minimum_size.x=310
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",surface(Color.TRANSPARENT,Color.TRANSPARENT,0))
	parent.add_child(frame)
	var pick := Button.new()
	pick.name="AimCupSelect_"+id
	pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pick.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	pick.disabled=ui.match_busy or ui.activity_busy
	pick.pressed.connect(Callable(ui,"_aim_pick_cup").bind(id))
	pick.tooltip_text=_cup_title(ui,class_fund)+" · BO1 → BO3\nПризовой фонд $%d\n"%fund+("Взнос $%d"%fee if fee>0 else "Бесплатно")
	for mode in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var active: bool=mode in ["hover","pressed","hover_pressed","focus"]
		var skin:=surface(Color("#1b2230").lerp(ink,0.12 if selected else 0.035),ink if selected or active else LINE,0)
		skin.set_border_width_all(2 if selected else 1)
		skin.set_corner_radius_all(10)
		if selected:
			skin.shadow_color=Color(ink,0.14)
			skin.shadow_size=5
		if mode=="focus": skin.draw_center=false
		pick.add_theme_stylebox_override(mode,skin)
	frame.add_child(pick)
	var margin:=MarginContainer.new()
	pick.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,11)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,8)
	var card:=column(margin,5)
	var main:=row(card,9)
	var art:=CupEmblem.new()
	art.ink=ink
	art.tier=2 if class_fund>=200 else (1 if class_fund>=50 else 0)
	art.custom_minimum_size=Vector2(50,50)
	art.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	main.add_child(art)
	var copy:=column(main,4)
	var top:=row(copy,6)
	var title:=strong_label(_cup_title(ui,class_fund),13,ink)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.clip_text=false
	title.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	top.add_child(title)
	_cup_chip(top,_cup_status(ui,status),_cup_status_color(status))
	var mode_ink := Color("#f0ad5b") if str(event["mode"])=="RIFLE" else (Color("#79c8df") if str(event["mode"])=="PISTOL" else Color("#b39aff"))
	var details:=row(copy,6)
	_cup_chip(details,str(event["mode"]),mode_ink)
	var prize_copy:=column(details,0)
	prize_copy.add_child(strong_label("$%d"%fund,18,GOLD))
	prize_copy.add_child(label("ПРИЗОВОЙ ФОНД",8,MUTED))
	var seats:=column(details,0)
	seats.add_child(strong_label("%d / %d"%[enrolled.size(),capacity],16,WHITE))
	seats.add_child(label("УЧАСТНИКИ",8,MUTED))
	var fee_copy:=column(details,0)
	fee_copy.add_child(strong_label("$%d"%fee if fee>0 else "FREE",13,GREEN if fee==0 else ORANGE))
	fee_copy.add_child(label("ВЗНОС",8,MUTED))
	var progress:=meter(card,float(enrolled.size()),float(capacity),5)
	progress.add_theme_stylebox_override("fill",surface(ink,ink,0))
	var foot:=row(card,4)
	var countdown:=label(_cup_countdown(ui,event,now),10,MUTED)
	countdown.name="AimCupCountdown"
	countdown.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	countdown.clip_text=false
	countdown.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	foot.add_child(countdown)
	foot.add_child(fixed_label(Calendar.clock_text(int(event["close"])%1440),12,WHITE,48))
	_cup_tile_passive(margin)
	var needed:=margin.get_combined_minimum_size()
	pick.custom_minimum_size=Vector2(maxf(310.0,needed.x),maxf(104.0,needed.y))
	pick.tooltip_text+="\n"+str(event["mode"])+" · "+str(enrolled.size())+"/"+str(capacity)+" · "+_cup_countdown(ui,event,now)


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
			if i < played.size():
				pair = played[i]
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
	const CARD_W := 292.0
	const CARD_H := 176.0
	const PITCH := 190.0
	const GAP := 46.0
	const HEAD := 36.0
	var stages: Array=[]
	var ink := Color("#ff922f")
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_PASS
		queue_redraw()
	func match_center(stage:int,index:int) -> Vector2:
		var factor := float(1<<stage)
		return Vector2(float(stage)*(CARD_W+GAP)+CARD_W*0.5,HEAD+(float(index)+0.5)*PITCH*factor)
	func _draw() -> void:
		if stages.is_empty(): return
		# Distinct column lanes make a 64-person draw readable at a glance.
		for stage in range(stages.size()):
			var x := float(stage)*(CARD_W+GAP)
			var lane := Rect2(Vector2(x,0),Vector2(CARD_W,size.y))
			draw_rect(lane,Color(ink,0.035 if stage==stages.size()-1 else 0.015))
			draw_line(Vector2(x,HEAD-8),Vector2(x+CARD_W,HEAD-8),Color(ink,0.55 if stage==stages.size()-1 else 0.18),1.0,true)
		for stage in range(stages.size()-1):
			for i in range(stages[stage].size()):
				var src := match_center(stage,i)+Vector2(CARD_W*0.5,0)
				var dst := match_center(stage+1,i>>1)-Vector2(CARD_W*0.5,0)
				var middle := src.x+GAP*0.5
				var match_row: Dictionary=stages[stage][i]
				var winner := str(match_row.get("winner",""))
				var bye := bool(match_row.get("bye",false))
				var tint := Color("#3d495b") if winner.is_empty() else (Color("#ffad60") if winner=="you" else (Color("#7f9e97") if bye else ink))
				# Stop at each next-round input separately, rather than drawing
				# the two paths over one shared vertical segment.
				dst.y+=-12.0 if i%2==0 else 12.0
				var points := PackedVector2Array([src,Vector2(middle,src.y),Vector2(middle,dst.y),dst])
				if not winner.is_empty(): draw_polyline(points,Color(tint,0.12),6.0,true)
				draw_polyline(points,tint,2.2 if not winner.is_empty() else 1.2,true)
				draw_circle(src,2.5,tint,true,-1.0,true)
				draw_circle(dst,2.5,tint,true,-1.0,true)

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
		var extent := canvas.custom_minimum_size
		if extent.x<=0 or extent.y<=0: return
		var ratio := field.size/extent
		draw_style_box(_background(),Rect2(Vector2.ZERO,size))
		for stage in range(canvas.stages.size()):
			for i in range(canvas.stages[stage].size()):
				var pair: Dictionary=canvas.stages[stage][i]
				var center := field.position+canvas.match_center(stage,i)*ratio
				var own: bool=pair.get("a","")=="you" or pair.get("b","")=="you"
				var resolved: bool=not str(pair.get("winner","")).is_empty()
				var tint := Color("#ffad60") if own else (Color("#67c79d") if resolved else Color("#4b576b"))
				var width := maxf(2.0,CupTreeCanvas.CARD_W*ratio.x*0.78)
				var height := maxf(1.0,CupTreeCanvas.CARD_H*ratio.y*0.65)
				draw_rect(Rect2(center-Vector2(width,height)*0.5,Vector2(width,height)),tint)
		var horizontal := viewport_scroll.get_h_scroll_bar()
		var vertical := viewport_scroll.get_v_scroll_bar()
		var origin := Vector2(horizontal.value,vertical.value)
		var visible_size := Vector2(horizontal.page,vertical.page).min(extent)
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
		var pos := fraction*canvas.custom_minimum_size
		viewport_scroll.scroll_horizontal=roundi(pos.x-viewport_scroll.get_h_scroll_bar().page*0.5)
		viewport_scroll.scroll_vertical=roundi(pos.y-viewport_scroll.get_v_scroll_bar().page*0.5)
		queue_redraw()

static func _round_captions(ui,capacity: int) -> Array:
	var captions: Array=[]
	for stage in range(Aim.rounds_for(capacity)):
		var left := capacity>>stage
		match left:
			2: captions.append("Финал · BO3")
			4: captions.append("Полуфинал")
			8: captions.append("Четвертьфинал")
			_: captions.append("1/%d финала" % (left if ui.ui_language!="ru" else left>>1))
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

# FACEIT Elo/level and AIM Elo are independent ratings. For NPCs without a
# linked FACEIT account, the public career Elo is still valid profile data.
static func _cup_faceit_elo(ui,id:String) -> int:
	if id.is_empty(): return -1
	var profile := _cup_participant_profile(ui,id)
	if profile.is_empty(): return -1
	if id=="you":
		var account_elo := int(FaceitAccounts.value(ui.career,"main","elo",profile.get("elo",650)))
		return account_elo if account_elo>=100 else int(profile.get("elo",650))
	return int(profile.get("elo",-1))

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
	var profile := _cup_participant_profile(ui,id)
	return Aim.rating(ui.career,profile) if not profile.is_empty() else -1

static func _cup_player_signature(ui,id:String) -> Array:
	if id.is_empty(): return [id]
	var record := _cup_aim_record(ui.career,id)
	return [id,_cup_faceit_elo(ui,id),_cup_aim_rating(ui,id),int(record["played"]),int(record["wins"])]

static func _cup_entrant_card(ui,parent:Control,id:String,seed:int) -> VBoxContainer:
	var own := id=="you"
	var card := panel(parent,"",ORANGE if own else LINE,Color("#1a202d") if not id.is_empty() else Color("#171d28"),7)
	card.name="AimCupEntrant_%02d"%seed
	card.custom_minimum_size=Vector2(238,112)
	if id.is_empty():
		var top_empty := row(card,6)
		top_empty.add_child(fixed_label("SEED %02d"%seed,11,MUTED,62))
		_cup_chip(top_empty,"СВОБОДНО",MUTED)
		var vacant := row(card,6)
		var plus := CupEmblem.new()
		plus.ink=Color("#566176")
		plus.tier=0
		plus.custom_minimum_size=Vector2(32,32)
		vacant.add_child(plus)
		var vacant_copy := column(vacant,1)
		vacant_copy.add_child(strong_label("Свободное место",13,WHITE))
		vacant_copy.add_child(label("Ожидает подтверждённого участника",10,MUTED,true))
		card.add_child(label("Заявка появится после регистрации",9,MUTED))
		return card
	var profile := _cup_participant_profile(ui,id)
	var faceit_elo := _cup_faceit_elo(ui,id)
	var aim_elo := _cup_aim_rating(ui,id)
	var record := _cup_aim_record(ui.career,id)
	var head := row(card,5)
	head.add_child(fixed_label("%02d"%seed,11,MUTED,24))
	avatar(head,ui,id,32)
	var identity := column(head,1)
	var nick := profile_link(ui,identity,id,name_for(ui,id),13,ORANGE if own else WHITE)
	nick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var faceit_text := "FACEIT %s · LVL %s"%[("%d"%faceit_elo) if faceit_elo>=100 else "—",("%d"%FaceitBadge.level(faceit_elo)) if faceit_elo>=100 else "—"]
	identity.add_child(label(faceit_text,10,VIOLET,true))
	if faceit_elo>=100:
		var badge := FaceitBadge.make(faceit_elo,ui.ui_language=="ru",24.0)
		badge.tooltip_text="FACEIT · "+badge.tooltip_text
		head.add_child(badge)
		var level := fixed_label("LVL %d"%FaceitBadge.level(faceit_elo),10,VIOLET,36)
		level.name="AimCupFaceitLevel"
		head.add_child(level)
	else:
		head.add_child(fixed_label("LVL —",10,MUTED,36))
	var ratings := row(card,5)
	var aim_label := fixed_label("AIM ELO %s"%("%d"%aim_elo if aim_elo>=0 else "—"),11,ORANGE,104)
	aim_label.name="AimCupAimElo"
	ratings.add_child(aim_label)
	var rating_class := "НОВИЧОК" if aim_elo>=0 and aim_elo<1000 else ("СИЛЬНЫЙ" if aim_elo>=2000 else "УЧАСТНИК")
	ratings.add_child(label(rating_class,9,MUTED))
	var played := int(record["played"])
	var wins := int(record["wins"])
	var losses := int(record["losses"])
	var wr_text := "AIM WR — · 0 матчей" if played<=0 else "AIM WR %.1f%% · %dW / %dL"%[float(record["winrate"]),wins,losses]
	var wr := label(wr_text,10,GREEN if played>0 and float(record["winrate"])>=50.0 else (RED if played>0 else MUTED))
	wr.name="AimCupAimWinrate"
	var mode_tips:=PackedStringArray()
	for mode in ["RIFLE","PISTOL","AWP"]:
		var mode_record:Dictionary=record["modes"].get(mode,{})
		if int(mode_record.get("played",0))>0:
			mode_tips.append("%s %.1f%% (%d/%d)"%[mode,float(mode_record["winrate"]),int(mode_record["wins"]),int(mode_record["played"])])
	wr.tooltip_text="Общий винрейт всех сохранённых AIM-дуэлей. "+str(played)+" матчей."+("\n"+" · ".join(mode_tips) if not mode_tips.is_empty() else "")
	card.add_child(wr)
	var bar := meter(card,float(wins),float(maxi(1,played)),4)
	bar.name="AimCupWinrateBar"
	bar.add_theme_stylebox_override("fill",surface(GREEN if played>0 else LINE,GREEN if played>0 else LINE,0))
	bar.tooltip_text=wr_text
	if not profile.is_empty():
		card.tooltip_text="%s · FACEIT %s · AIM Elo %s · %s"%[name_for(ui,id),str(faceit_elo) if faceit_elo>=100 else "—",str(aim_elo) if aim_elo>=0 else "—",wr_text]
	return card

static func _cup_bracket_player(ui,parent:Control,id:String,score:String,won:bool,projected:bool) -> void:
	var own := id=="you"
	var plate := PanelContainer.new()
	var edge := ORANGE if own else (GOLD if won else LINE)
	plate.add_theme_stylebox_override("panel",surface(Color("#30251f") if own else (Color("#29251f") if won else Color("#191f2a")),edge,4))
	parent.add_child(plate)
	var stack := column(plate,1)
	var top := row(stack,4)
	if not id.is_empty():
		avatar(top,ui,id,24)
		var faceit_elo := _cup_faceit_elo(ui,id)
		if faceit_elo>=100: top.add_child(FaceitBadge.make(faceit_elo,ui.ui_language=="ru",22.0))
		var identity := column(top,0)
		var nick := profile_link(ui,identity,id,name_for(ui,id)+( " *" if projected else ""),11,ORANGE if own else (GOLD if won else WHITE))
		nick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var level_text := "FACEIT %d · LVL %d"%[faceit_elo,FaceitBadge.level(faceit_elo)] if faceit_elo>=100 else "FACEIT — · LVL —"
		var level := label(level_text,9,VIOLET if faceit_elo>=100 else MUTED)
		level.name="AimCupPlayerFaceitLevel"
		identity.add_child(level)
	else:
		top.add_child(label("BYE · свободный проход",10,MUTED))
	var score_label := fixed_label(score,15,GOLD if won else WHITE,28)
	top.add_child(score_label)
	if id.is_empty():
		stack.add_child(label("Матч без соперника",9,MUTED))
		return
	var record := _cup_aim_record(ui.career,id)
	var aim_elo := _cup_aim_rating(ui,id)
	var aim_stats := label("AIM %s  ·  WR %s"%[str(aim_elo) if aim_elo>=0 else "—","—" if int(record["played"])==0 else "%.1f%%"%float(record["winrate"])],9,ORANGE)
	aim_stats.name="AimCupPlayerAimWinrate"
	aim_stats.tooltip_text="%d побед · %d поражений · %d дуэлей"%[int(record["wins"]),int(record["losses"]),int(record["played"])]
	stack.add_child(aim_stats)
	var bar := meter(stack,float(record["wins"]),float(maxi(1,int(record["played"]))),3)
	bar.add_theme_stylebox_override("fill",surface(GREEN if int(record["played"])>0 else LINE,GREEN if int(record["played"])>0 else LINE,0))

static func _cup_faceit_badge(ui,parent: Control,id: String) -> void:
	var elo := _cup_faceit_elo(ui,id)
	if elo>=100:
		var badge := FaceitBadge.make(elo,ui.ui_language=="ru")
		badge.custom_minimum_size=Vector2(23,23)
		badge.tooltip_text="FACEIT · "+badge.tooltip_text
		parent.add_child(badge)
	else:
		var placeholder := Control.new()
		placeholder.custom_minimum_size=Vector2(23,23)
		placeholder.mouse_filter=Control.MOUSE_FILTER_IGNORE
		parent.add_child(placeholder)

static func _pair_signature(pair: Dictionary,cup: Dictionary) -> Array:
	var scores: Array=[]
	for map_result in pair.get("maps",[]):
		scores.append([int(map_result.get("our_score",0)),int(map_result.get("enemy_score",0))])
	var projected: Array=cup.get("projected",[])
	return [pair.get("a",""),pair.get("b",""),pair.get("winner",""),pair.get("score",""),bool(pair.get("bye",false)),bool(pair.get("forfeit",false)),int(pair.get("best_of",1)),scores,pair.get("a","") in projected,pair.get("b","") in projected,int(pair.get("stage",-1))==int(cup.get("stage",-2)) and cup.get("status","")=="ACTIVE",bool(cup.get("display_live",false)) and int(pair.get("stage",-1))==int(cup.get("stage",-2)) and (pair.get("a","")=="you" or pair.get("b","")=="you")]

static func _bracket(ui,parent:Control,cup:Dictionary) -> void:
	var bracket := panel(parent,"",LINE,BG,6)
	bracket.add_theme_constant_override("separation",4)
	bracket.name="AimCupBracket"
	var stages := cup_pairs(cup)
	if stages.is_empty(): return
	var captions := _round_captions(ui,int(cup.get("capacity",8)))
	var ribbon := HFlowContainer.new()
	ribbon.name="AimBracketRibbon"
	ribbon.add_theme_constant_override("h_separation",5)
	ribbon.add_theme_constant_override("v_separation",4)
	var toolbar := row(bracket,6)
	var picker := OptionButton.new()
	picker.name="AimBracketRound"
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	picker.custom_minimum_size.x=130
	picker.fit_to_longest_item=false
	picker.add_item("Вся сетка")
	for caption in captions: picker.add_item(str(caption))
	picker.add_item("Мой путь")
	var event_key := str(cup.get("id","preview"))
	var selected := int(ui.get_meta("AimBracketRoundIndex",0)) if str(ui.get_meta("AimBracketRoundEvent",""))==event_key else (mini(int(cup.get("stage",0))+1,stages.size()) if stages.size()>3 else 0)
	selected=clampi(selected,0,stages.size()+1)
	picker.select(selected)
	toolbar.add_child(picker)
	var previous := action(toolbar,"‹",func():
		var choice := maxi(0,picker.selected-1)
		picker.select(choice)
		picker.item_selected.emit(choice),false,false,34)
	previous.size_flags_horizontal=Control.SIZE_SHRINK_END
	previous.custom_minimum_size.x=38
	var following := action(toolbar,"›",func():
		var choice := mini(picker.item_count-1,picker.selected+1)
		picker.select(choice)
		picker.item_selected.emit(choice),false,false,34)
	following.size_flags_horizontal=Control.SIZE_SHRINK_END
	following.custom_minimum_size.x=38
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
		if is_instance_valid(scroll): scroll.set_deferred("scroll_vertical",0),false,false,34)
	jump.custom_minimum_size.x=94
	jump.size_flags_horizontal=Control.SIZE_SHRINK_END
	var mini_toggle := action(toolbar,"Мини-карта",Callable(),false,false,34)
	mini_toggle.name="AimBracketMiniToggle"
	mini_toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	mini_toggle.custom_minimum_size.x=100
	mini_toggle.toggle_mode=true
	mini_toggle.set_pressed_no_signal(bool(ui.get_meta("AimBracketMiniExpanded",false)))
	mini_toggle.toggled.connect(func(open: bool):
		ui.set_meta("AimBracketMiniExpanded",open)
		var map := bracket.find_child("AimBracketMiniMap",true,false) as Control
		if is_instance_valid(map): map.visible=open)
	var overview := HFlowContainer.new()
	overview.name="AimBracketTotals"
	overview.add_theme_constant_override("h_separation",6)
	var status_band := HFlowContainer.new()
	status_band.add_theme_constant_override("h_separation",10)
	status_band.add_theme_constant_override("v_separation",3)
	bracket.add_child(status_band)
	status_band.add_child(ribbon)
	status_band.add_child(overview)
	var legend := HFlowContainer.new()
	legend.add_theme_constant_override("h_separation",3)
	status_band.add_child(legend)
	_cup_chip(legend,"ТВОЙ МАТЧ",ORANGE)
	_cup_chip(legend,"ПОБЕДИТЕЛЬ",GOLD)
	_cup_chip(legend,"BYE · без матча",MUTED)
	var live := label("",12,GREEN)
	live.clip_text=false
	live.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	live.name="AimBracketLiveStatus"
	status_band.add_child(live)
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
	if ribbon.get_meta("revision",[])!=progress_signature:
		for child in ribbon.get_children():
			ribbon.remove_child(child)
			child.queue_free()
		for stage in range(stages.size()):
			var r: Array=progress_signature[stage]
			var color := GREEN if int(r[0])+int(r[1])==int(r[2]) else (ORANGE if bool(r[3]) else MUTED)
			_cup_chip(ribbon,"%s  %d/%d"%[str(captions[stage]),int(r[0])+int(r[1]),int(r[2])],color)
		ribbon.set_meta("revision",progress_signature)
	_refresh_bracket_totals(ui,bracket,stages)
	_refresh_match_inspector(ui,bracket,cup,stages)
	var status := bracket.find_child("AimBracketLiveStatus",true,false) as Label
	var ended: bool=str(cup.get("status","")) in ["FINISHED","CHAMPION","ELIMINATED","EXPIRED","CANCELLED"]
	status.text="АРХИВ · итоговые результаты" if ended else "● LIVE · обновляется по игровому времени"
	status.add_theme_color_override("font_color",MUTED if ended else GREEN)
	var mini_toggle := bracket.find_child("AimBracketMiniToggle",true,false) as Button
	if is_instance_valid(mini_toggle): mini_toggle.disabled=selection!=0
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
			overview_map.custom_minimum_size.y=72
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
				var h := strong_label(str(captions[stage]),13,ORANGE if stage==stages.size()-1 else WHITE)
				h.position=Vector2(stage*(CupTreeCanvas.CARD_W+CupTreeCanvas.GAP),0)
				h.size=Vector2(CupTreeCanvas.CARD_W,32)
				h.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				h.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
				canvas.add_child(h)
		else:
			var grid := GridContainer.new()
			grid.columns=2 if ui.get_viewport_rect().size.x<1550.0 else 3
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
			if selection==0:
				var canvas := layout as CupTreeCanvas
				slot.position=canvas.match_center(int(pair["stage"]),int(pair["match_index"]))-Vector2(CupTreeCanvas.CARD_W,CupTreeCanvas.CARD_H)*0.5
				slot.size=Vector2(CupTreeCanvas.CARD_W,CupTreeCanvas.CARD_H)
		if selection>0 and not same_items: layout.move_child(slot,i)
		var signature := _pair_signature(pair,cup)
		signature.append_array(_cup_player_signature(ui,str(pair.get("a",""))))
		signature.append_array(_cup_player_signature(ui,str(pair.get("b",""))))
		if fingerprints.get(key,[])==signature: continue
		var was_present := fingerprints.has(key)
		for child in slot.get_children():
			slot.remove_child(child)
			child.queue_free()
		if selection==stages.size()+1:
			slot.add_child(strong_label(str(captions[int(pair["stage"])]),12,MUTED))
		_bracket_pair(ui,slot,pair,cup,bracket)
		fingerprints[key]=signature
		if was_present and slot.is_visible_in_tree() and not str(pair.get("winner","")).is_empty():
			slot.modulate=Color(1.0,1.0,1.0,0.78)
			slot.create_tween().tween_property(slot,"modulate:a",1.0,0.18)
	if selection==stages.size()+1:
		var empty := layout.get_node_or_null("AimPathEmpty") as Label
		if items.is_empty() and not is_instance_valid(empty):
			empty=label("Запишись на кубок, чтобы увидеть свой путь.",14,MUTED,true)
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

static func _bracket_pair(ui,parent:Control,pair:Dictionary,cup:Dictionary,bracket:Control=null) -> void:
	var mine: bool=pair.get("a","")=="you" or pair.get("b","")=="you"
	var bye := bool(pair.get("bye",false))
	var finished := not str(pair.get("winner","")).is_empty()
	var forfeit := bool(pair.get("forfeit",false))
	var best_of := int(pair.get("best_of",1))
	var current: bool = int(pair.get("stage",-1))==int(cup.get("stage",-2)) and str(cup.get("status",""))=="ACTIVE"
	var playing: bool=current and mine and bool(cup.get("display_live",false)) and not finished
	var edge := ORANGE if mine else (Color("#705438") if finished and not bye else LINE)
	var c := panel(parent,"",edge,Color("#302319") if mine else Color("#221e2a"),3)
	var frame := c.get_parent() as Control
	frame.custom_minimum_size=Vector2(CupTreeCanvas.CARD_W,CupTreeCanvas.CARD_H)
	frame.tooltip_text="%s · M%02d · BO%d"%[_round_captions(ui,int(cup.get("capacity",8)))[int(pair.get("stage",0))],int(pair.get("match_index",0))+1,best_of]
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation",2)
	var head := row(c,4)
	var match_caption := "M%02d"%(int(pair.get("match_index",0))+1)
	if is_instance_valid(bracket):
		var inspect := action(head,match_caption+"  ↗",func():
			bracket.set_meta("inspected_match",_match_key(pair))
			_refresh_match_inspector(ui,bracket,bracket.get_meta("cup_model",{}),bracket.get_meta("cup_stages",[])),false,false,22)
		inspect.name="AimInspectMatch"
		inspect.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		inspect.custom_minimum_size.x=58
		inspect.add_theme_font_size_override("font_size",11)
		inspect.tooltip_text="Открыть детали матча"
		inspect.add_theme_stylebox_override("normal",surface(Color("#202a39"),LINE,2))
	else:
		head.add_child(fixed_label(match_caption,10,MUTED))
	var status := "● LIVE" if playing else ("BYE" if bye else ("НЕЯВКА" if forfeit else ("СЫГРАН" if finished else ("СЛЕДУЮЩИЙ" if current else "ОЖИДАНИЕ"))))
	var tag := label(status,10,ORANGE if current and not finished else (GREEN if finished and not bye and not forfeit else MUTED))
	tag.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(tag)
	var scores: PackedStringArray=str(pair.get("score","—:—")).split(":")
	for i in range(2):
		var id := str(pair.get("a" if i==0 else "b",""))
		var won: bool = not id.is_empty() and id==str(pair.get("winner",""))
		var projected: bool=id in cup.get("projected",[])
		_cup_bracket_player(ui,c,id,scores[i] if scores.size()==2 else "—",won,projected)
	var map_scores: Array[String]=[]
	if best_of==3:
		for map_result in pair.get("maps",[]):
			map_scores.append("%d:%d"%[int(map_result["our_score"]),int(map_result["enemy_score"])])
	var footer := "BO%d"%best_of
	if bye: footer="Проход без игры"
	elif not map_scores.is_empty(): footer+=" · "+" / ".join(map_scores)
	var details := label(footer,10,MUTED)
	details.tooltip_text=footer
	details.mouse_filter=Control.MOUSE_FILTER_STOP
	c.add_child(details)

static func _refresh_bracket_totals(ui,bracket:Control,stages:Array) -> void:
	var totals := bracket.find_child("AimBracketTotals",true,false) as HFlowContainer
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
	for child in totals.get_children():
		totals.remove_child(child)
		child.queue_free()
	_cup_chip(totals,"СЫГРАНО %d"%played,GREEN)
	_cup_chip(totals,"BYE %d"%byes,MUTED)
	if forfeits>0: _cup_chip(totals,"НЕЯВКИ %d"%forfeits,RED)
	_cup_chip(totals,"ОСТАЛОСЬ %d"%(matches-played-byes-forfeits),ORANGE)

# Match details are derived only from actual recorded rounds and maps.
# The inspector follows its match key, even when that match settles.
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
	if inspector.get_meta("revision",[])==signature:
		inspector.show()
		return
	inspector.set_meta("revision",signature)
	for child in inspector.get_children():
		inspector.remove_child(child)
		child.queue_free()
	var details := panel(inspector,"",_cup_ink(_cup_class_fund(cup)),Color("#111824"),8)
	var top := row(details,6)
	var captions := _round_captions(ui,int(cup.get("capacity",8)))
	var title := strong_label("%s  /  M%02d"%[str(captions[int(match_row["stage"])]),int(match_row["match_index"])+1],15,WHITE)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close := action(top,"×",func():
		bracket.set_meta("inspected_match","")
		inspector.hide(),false,false,28)
	close.custom_minimum_size.x=34
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	var versus := row(details,6)
	var scores: PackedStringArray=str(match_row.get("score","—:—")).split(":")
	for side in range(2):
		var id := str(match_row.get("a" if side==0 else "b",""))
		var winner: bool=not id.is_empty() and id==str(match_row.get("winner",""))
		var team := column(versus,2)
		if not id.is_empty(): avatar(team,ui,id,30)
		profile_link(ui,team,id,name_for(ui,id),14,GREEN if winner else (ORANGE if id=="you" else WHITE))
		var number := strong_label(scores[side] if scores.size()==2 else "—",25,GREEN if winner else WHITE)
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		team.add_child(number)
	if bool(match_row.get("bye",false)):
		details.add_child(label("Проход без игры. Карта не игралась.",12,MUTED,true))
	elif bool(match_row.get("forfeit",false)):
		details.add_child(label("Неявка. История раундов не выдумывается.",12,MUTED,true))
	else:
		var maps: Array=match_row.get("maps",[])
		if maps.is_empty() and not match_row.get("rounds",[]).is_empty():
			maps=[{"rounds":match_row["rounds"]}]
		for i in range(maps.size()):
			var map_result: Dictionary=maps[i]
			var rounds: Array=map_result.get("rounds",[])
			if rounds.is_empty(): continue
			var track := HFlowContainer.new()
			track.add_theme_constant_override("h_separation",3)
			track.add_theme_constant_override("v_separation",3)
			details.add_child(fixed_label("КАРТА %d"%(i+1),11,MUTED))
			details.add_child(track)
			for j in range(rounds.size()):
				var side:=int(rounds[j])
				if side!=0 and side!=1: continue
				var tile:=ColorRect.new()
				tile.color=Color("#70d8a5") if side==0 else Color("#718cc2")
				tile.custom_minimum_size=Vector2(12,9)
				tile.tooltip_text="%s %d · %s"%["Раунд",j+1,name_for(ui,str(match_row.get("a" if side==0 else "b","")))]
				track.add_child(tile)
		if maps.is_empty():
			details.add_child(label("Раунды появятся после завершения реальной карты.",12,MUTED,true))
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
	var seen := {}
	for raw in draw:
		var id := str(raw)
		if id.is_empty(): continue
		if not id in confirmed or seen.has(id): return false
		seen[id]=true
	for raw in confirmed:
		if not str(raw).is_empty() and not seen.has(str(raw)): return false
	return seen.size()>=2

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
	if preview:
		var copied:=reg.duplicate()
		copied["draw"]=reg.get("draw",[]).duplicate()
		bracket=Aim.preview_bracket(copied)
		bracket["id"]=str(reg["id"])
		bracket["status"]=str(reg["status"])
		bracket["first_prize"]=Aim.prize_for(reg,true)
		bracket["second_prize"]=Aim.prize_for(reg,false)
	else:
		bracket=bracket.duplicate()
	bracket["display_live"]=display_live and active
	var reason := "ACTIVE_CUP" if active else Aim.entry_reason_for(ui.career,reg,s)
	var play_reason := Calendar.reason(ui.career,"AIM_DUEL",true) if active else ""
	var now := (int(ui.career.get("day",1))-1)*1440+int(ui.career.get("calendar",{}).get("minute",0))
	var blocked: bool=ui.match_busy or ui.activity_busy or not play_reason.is_empty() or (active and now+Calendar.AIM_MINUTES>Aim.deadline_stamp(cup))
	return {"state":s,"events":events,"reg":reg,"cup":cup,"active":active,"bracket":bracket,"preview":preview,"reason":reason,"blocked":blocked,"now":now}

static func _cup_view_revision(data: Dictionary) -> Array:
	var revision: Array=[]
	for event in data["events"]:
		revision.append([str(event["id"]),str(event["status"]),event["roster"].duplicate(),Aim.prize_pool(event)])
	for raw_id in data["reg"].get("roster",[]):
		var id := str(raw_id)
		var participant: Dictionary=data["state"] if id=="you" else data["state"].get("npc_stats",{}).get(id,{})
		revision.append([id,int(participant.get("played",0)),int(participant.get("wins",0))])
	var bracket: Dictionary=data["bracket"]
	var stages := [] if bool(data["preview"]) else cup_pairs(bracket)
	var visible: Array=[]
	for stage in stages:
		for pair in stage: visible.append(_pair_signature(pair,bracket))
	revision.append([data["reg"]["id"],data["reason"],data["blocked"],data["active"],data["preview"],bracket.get("champion",""),bracket.get("status",""),visible,int(data["state"].get("played",0))])
	return revision

static func _cups(ui,page:Control,_s:Dictionary) -> void:
	var host := column(page,5)
	host.name="AimCupLiveHost"
	_refresh_cup_host(ui,host)

# Called by settled clock updates, signup/withdraw and map completion.
# No timer invokes the simulation engine. Unchanged clock ticks touch labels.
static func refresh_cups(ui) -> bool:
	if ui.active_page!="AIM" or ui.aim_tab!="CUPS" or not is_instance_valid(ui.page_container): return false
	var host := ui.page_container.find_child("AimCupLiveHost",true,false) as Control
	if not is_instance_valid(host): return false
	_refresh_cup_host(ui,host)
	var busy: bool=ui.match_busy or ui.activity_busy
	for tab in TABS:
		var button := ui.page_container.find_child("AimTab"+tab,true,false) as Button
		if is_instance_valid(button): button.disabled=busy
	var close := ui.page_container.find_child("AimBrowserClose",true,false) as Button
	if is_instance_valid(close): close.disabled=busy
	var elo := ui.page_container.find_child("AimHeroElo",true,false) as Label
	if is_instance_valid(elo): elo.text="AIM Elo  %d"%int(ui.career.get("aim_hub",{}).get("elo",0))
	return true

static func _refresh_cup_host(ui,host:Control) -> void:
	var data := _cup_view_data(ui)
	if data.is_empty(): return
	var revision := _cup_view_revision(data)
	var old: Control=host.find_child("AimCupBracket",true,false) as Control
	var old_frame: Control=null
	var old_scroll := Vector2i.ZERO
	var old_scroll_node: ScrollContainer=null
	var key := str(data["reg"]["id"])
	if host.get_meta("cup_revision",[])!=revision:
		if is_instance_valid(old) and not ui.activity_busy:
			var picker := old.find_child("AimBracketRound",true,false) as OptionButton
			if is_instance_valid(picker) and picker.get_popup().visible: return
		if is_instance_valid(old) and str(host.get_meta("cup_event",""))==key:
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
	else:
		for event in data["events"]:
			var card := host.find_child("AimCupCard_"+str(event["id"]),true,false) as Control
			if not is_instance_valid(card): continue
			var countdown := card.find_child("AimCupCountdown",true,false) as Label
			if is_instance_valid(countdown): countdown.text=_cup_countdown(ui,event,int(data["now"]))
	var progress := host.find_child("AimCupMapProgress",true,false) as ProgressBar
	if is_instance_valid(progress): progress.value=float(ui.activity_progress)

static func _draw_cups(ui,page:Control,data:Dictionary,old_frame:Control=null) -> void:
	var s: Dictionary=data["state"]
	var events: Array=data["events"]
	var reg: Dictionary=data["reg"]
	var cup: Dictionary=data["cup"]
	var active: bool=data["active"]
	var roster: Array=reg["roster"]
	var capacity := int(reg.get("capacity",8))
	var listing := panel(page,"",LINE,BG,3)
	var cards := HFlowContainer.new()
	cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation",7)
	cards.add_theme_constant_override("v_separation",5)
	listing.add_child(cards)
	var now := (int(ui.career.get("day",1))-1)*1440+int(Calendar.state(ui.career)["minute"])
	for event in events:
		_cup_card(ui,cards,event,str(event["id"])==str(reg["id"]),now)
	var wide: bool = ui.page_scroll.size.x>=1050.0
	var content: Control = row(page,6) if wide else column(page)
	var body := column(content,4)
	body.size_flags_stretch_ratio = 3.2
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var titles := ["Сетка","Участники и правила"]
	if not wide: titles.append("Регистрация")
	var views := ViewportFit.tabs(ui,body,"AimCupView",titles,false)
	var bracket_view: Control = views[0]
	var roster_view: Control = views[1]
	var side: Control
	if wide:
		side=ViewportFit.scroller(content)
		var side_scroll := side.get_parent() as ScrollContainer
		side_scroll.custom_minimum_size.x=260
		side_scroll.size_flags_stretch_ratio=1.0
	else:
		side=views[2]
	ViewportFit.attach(ui,content)
	var class_fund := _cup_class_fund(reg)
	var ink := _cup_ink(class_fund)
	var conditions := panel(side,"",ink,PANEL,10)
	conditions.add_child(strong_label(_cup_title(ui,_cup_class_fund(reg)),18,ink,true))
	_cup_chip(conditions,_cup_status(ui,str(reg["status"])),_cup_status_color(str(reg["status"])))
	var purse := row(conditions,6)
	var purse_art := CupEmblem.new()
	purse_art.ink=ink
	purse_art.tier=2 if capacity>=64 else (1 if capacity>=32 else 0)
	purse_art.custom_minimum_size=Vector2(58,58)
	purse.add_child(purse_art)
	var purse_text := column(purse,2)
	purse_text.add_child(strong_label("$%d"%Aim.prize_pool(reg),29,WHITE))
	purse_text.add_child(label("ОБЩИЙ ФОНД",11,MUTED))
	line(conditions,"Записано","%d / %d"%[roster.size(),capacity],ink)
	var fill := meter(conditions,float(roster.size()),float(capacity),7)
	fill.add_theme_stylebox_override("fill",surface(ink,ink,0))
	conditions.add_child(HSeparator.new())
	conditions.name = "AimCupRegistration"
	line(conditions,"Открытие",_cup_stamp(int(reg["open"])))
	line(conditions,"Закрытие / старт",_cup_stamp(int(reg["close"])))
	line(conditions,"Лимит рейтинга AIM",str(int(reg["max_elo"])) if int(reg.get("max_elo",0))>0 else "Открытый")
	var awards := row(conditions,6)
	metric(awards,"1-е место","$%d"%Aim.prize_for(reg,true),GOLD)
	metric(awards,"2-е место","$%d"%Aim.prize_for(reg,false),WHITE)
	if Aim.pooled_prizes(reg):
		line(conditions,"Собрано взносов","$%d"%Aim.collected_fees(reg),GREEN)
		line(conditions,"Максимальный фонд","$%d"%(capacity*Aim.entry_fee(reg)))
		line(conditions,"Распределение","80% / 20%")
		conditions.add_child(label("Все взносы идут в призовые. Фонд фиксируется при закрытии регистрации.",12,MUTED,true))
	if Aim.semifinal_prize(reg)>0:
		line(conditions,"3–4-е места","$%d"%Aim.semifinal_prize(reg))
	if Aim.entry_fee(reg)>0:
		line(conditions,"Вступительный взнос","$%d"%Aim.entry_fee(reg),ORANGE)
	else:
		line(conditions,"Вступительный взнос","БЕСПЛАТНО",GREEN)
	line(conditions,"Сыграть 5 дуэлей","%d / 5" % mini(5,int(s["played"])),GREEN if int(s["played"])>=5 else MUTED)
	var own_faceit:=_cup_faceit_elo(ui,"you")
	var own_aim:=_cup_aim_rating(ui,"you")
	var own_record:=_cup_aim_record(ui.career,"you")
	var own_form:=panel(conditions,"ТВОЯ ФОРМА",VIOLET,Color("#171d29"),6)
	var own_identity:=row(own_form,5)
	avatar(own_identity,ui,"you",30)
	profile_link(ui,own_identity,"you",name_for(ui,"you"),13,ORANGE)
	if own_faceit>=100:
		own_identity.add_child(FaceitBadge.make(own_faceit,ui.ui_language=="ru",24.0))
		own_identity.add_child(fixed_label("LVL %d"%FaceitBadge.level(own_faceit),10,VIOLET,38))
	line(own_form,"FACEIT ELO",str(own_faceit) if own_faceit>=100 else "—",VIOLET)
	line(own_form,"AIM ELO",str(own_aim) if own_aim>=0 else "—",ORANGE)
	var own_wr: String="— · 0 матчей" if int(own_record["played"])==0 else "%.1f%% · %dW / %dL"%[float(own_record["winrate"]),int(own_record["wins"]),int(own_record["losses"])]
	line(own_form,"AIM WINRATE",own_wr,GREEN if int(own_record["played"])>0 else MUTED)
	var own_bar:=meter(own_form,float(own_record["wins"]),float(maxi(1,int(own_record["played"]))),4)
	own_bar.add_theme_stylebox_override("fill",surface(GREEN if int(own_record["played"])>0 else LINE,GREEN if int(own_record["played"])>0 else LINE,0))
	var reason: String=data["reason"]
	var statuses := {"INJURED":"Недоступно из-за травмы","NO_MONEY":"Недостаточно денег для участия","REGISTERED":"Ты записан — продвинь время до старта","COMPLETED":"Твой кубок завершён","FULL":"Все места заняты","CLOSED":"Регистрация закрыта","NOT_OPEN":"Регистрация ещё не открыта","QUALIFICATION":"Сначала сыграй 5 дуэлей","ACTIVE_CUP":"Заверши текущий кубок","RATING_LIMIT":"Рейтинг выше лимита — выбери открытый кубок"}
	if active:
		var names := _round_captions(ui,int(cup["capacity"]))
		var final := Aim.is_final(cup)
		conditions.add_child(strong_label(str(names[int(cup["stage"])])+("" if final else " · BO1"),19,ORANGE,true))
		if final:
			var series := Aim.final_series(cup)
			var wins: Array = series["wins"]
			var own_score: Array = wins if series["a"]=="you" else [wins[1],wins[0]]
			line(conditions,"Счёт серии","%d:%d"%own_score,ORANGE)
			line(conditions,"Следующая карта","%d / 3"%(series["maps"].size()+1))
			line(conditions,"За карту","%d %s · %d %s"%[Calendar.AIM_MINUTES,"мин",Calendar.AIM_ENERGY,"энергии"])
		var opponent_id := Aim.next_opponent(cup)
		var matchup := panel(conditions,"СЛЕДУЮЩИЙ МАТЧ",ink,Color("#111620"),6)
		for player_id in ["you",opponent_id]:
			var person := row(matchup,6)
			if not str(player_id).is_empty(): avatar(person,ui,str(player_id),30)
			profile_link(ui,person,str(player_id),name_for(ui,str(player_id)),14,ORANGE if player_id=="you" else WHITE)
			var profile: Dictionary = ui.career if player_id=="you" else World.profile(ui.career,str(player_id))
			if not profile.is_empty(): person.add_child(fixed_label("%d"%Aim.rating(ui.career,profile),13,MUTED,35))
		line(conditions,"Сыграть до",_cup_stamp(Aim.deadline_stamp(cup)))
		var next := action(conditions,"ИГРАТЬ СЛЕДУЮЩУЮ КАРТУ" if final else "ИГРАТЬ ЭТАП КУБКА",Callable(ui,"_aim_play").bind(true),true,false,42)
		next.name = "AimCupPlay"
		next.disabled=bool(data["blocked"])
		conditions.move_child(next,1)
		if bool(data["bracket"].get("display_live",false)):
			conditions.add_child(strong_label("● КАРТА ИДЁТ",13,ORANGE))
			var progress := meter(conditions,float(ui.activity_progress),100.0,8)
			progress.name="AimCupMapProgress"
	else:
		conditions.add_child(label(str(statuses.get(reason,"Регистрация открыта" if reason.is_empty() else reason)),15,GREEN if reason in ["","REGISTERED"] else ORANGE,true))
		var fee_amount := Aim.entry_fee(reg)
		var enter_text := "ЗАПИСАТЬСЯ · $%d"%fee_amount if fee_amount>0 else "ЗАПИСАТЬСЯ"
		var enter := action(conditions,enter_text,Callable(ui,"_aim_enter_cup"),true,false,42)
		if fee_amount>0:
			enter.tooltip_text="Списание при записи; возврат при выходе до старта или отмене кубка."
		enter.name = "AimCupEnter"
		enter.disabled = ui.match_busy or ui.activity_busy or not reason.is_empty()
		conditions.move_child(enter,1)
		if reg["status"]=="OPEN" and roster.has("you"):
			var leave := action(conditions,"ОТМЕНИТЬ ЗАЯВКУ",Callable(ui,"_aim_leave_cup"))
			leave.name = "AimCupWithdraw"
			leave.disabled = ui.match_busy or ui.activity_busy
	var rules := panel(roster_view,"ПРАВИЛА",LINE,PANEL,6)
	var modern := int(reg.get("format_version",0))==Aim.EVENING_VERSION
	rules.add_child(label("Жеребьёвка после закрытия регистрации. Нужно минимум два участника; размер сетки зависит от фактического состава. BYE не считается сыгранной картой." if modern else "Старый кубок: требуется полный состав. Кубковые дуэли не меняют AIM Elo.",13,MUTED,true))
	if modern:
		rules.add_child(label("Участники записываются добровольно. На решение влияют фонд, взнос, доход, прошлые результаты, знакомые соперники и занятость. Полный состав не гарантирован.",12,MUTED,true))
	line(rules,"Формат","BO1 → BO3")
	line(rules,"Приз финалиста","$%d" % Aim.prize_for(reg,false))
	var bracket: Dictionary=data["bracket"]
	var preview: bool=data["preview"]
	if preview:
		if is_instance_valid(old_frame): old_frame.queue_free()
		var lobby := panel(bracket_view,"",ink,Color("#141c2a"),10)
		lobby.name="AimCupLobby"
		var cancelled: bool=reg["status"]=="CANCELLED"
		var unavailable: bool=reg["status"] in ["STARTED","FINISHED"]
		var hero:=row(lobby,10)
		var hero_art:=CupEmblem.new()
		hero_art.ink=ink
		hero_art.tier=2 if capacity>=64 else (1 if capacity>=32 else 0)
		hero_art.custom_minimum_size=Vector2(58,58)
		hero.add_child(hero_art)
		var hero_copy:=column(hero,2)
		var hero_title:=strong_label(_cup_title(ui,class_fund)+" · "+str(reg["mode"]),19,ink,true)
		hero_copy.add_child(hero_title)
		hero_copy.add_child(label("СЕТКА ФИКСИРУЕТСЯ ПОСЛЕ ЗАКРЫТИЯ РЕГИСТРАЦИИ" if not cancelled and not unavailable else ("КУБОК ОТМЕНЁН" if cancelled else "АРХИВ СОСТАВА"),10,MUTED,true))
		var hero_status:=column(hero,1)
		_cup_chip(hero_status,_cup_status(ui,str(reg["status"])),_cup_status_color(str(reg["status"])))
		var metrics:=row(lobby,7)
		metric(metrics,"ПОДТВЕРЖДЕНО",str(roster.size()),GREEN if not roster.is_empty() else ink)
		metric(metrics,"СВОБОДНЫЕ МЕСТА",str(maxi(0,capacity-roster.size())),WHITE)
		metric(metrics,"ПРИЗОВОЙ ФОНД","$%d"%Aim.prize_pool(reg),GOLD)
		metric(metrics,"ФОРМАТ","BO1 → BO3",VIOLET)
		var roster_meter:=meter(lobby,float(roster.size()),float(capacity),7)
		roster_meter.add_theme_stylebox_override("fill",surface(ink,ink,0))
		roster_meter.tooltip_text="%d / %d подтверждённых заявок"%[roster.size(),capacity]
		var timeline:=row(lobby,6)
		line(timeline,"ОТКРЫТИЕ",_cup_stamp(int(reg["open"])),MUTED)
		line(timeline,"ЖЕРЕБЬЁВКА",_cup_stamp(int(reg["close"])),ink)
		line(timeline,"ВСТУПИТЕЛЬНЫЙ ВЗНОС","$%d"%Aim.entry_fee(reg) if Aim.entry_fee(reg)>0 else "БЕСПЛАТНО",GREEN)
		var grid_head:=row(lobby,6)
		grid_head.add_child(strong_label("ПОСЕВ И УЧАСТНИКИ",13,WHITE))
		var grid_note:=label("Показаны первые 16 мест · только подтверждённые заявки",10,MUTED)
		grid_note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		grid_head.add_child(grid_note)
		var people:=GridContainer.new()
		people.name="AimCupLobbyGrid"
		var width: float = float(ui.page_scroll.size.x)
		people.columns=4 if width>=1450.0 else (3 if width>=1050.0 else (2 if width>=650.0 else 1))
		people.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		people.add_theme_constant_override("h_separation",7)
		people.add_theme_constant_override("v_separation",7)
		lobby.add_child(people)
		for index in range(mini(16,capacity)):
			var id:=str(roster[index]) if index<roster.size() else ""
			_cup_entrant_card(ui,people,id,index+1)
		if roster.is_empty():
			lobby.add_child(label("Пока нет подтверждённых заявок. Пустые слоты не являются NPC и заполнятся только после реальной регистрации.",11,MUTED,true))
		elif roster.size()>16:
			lobby.add_child(label("Ещё %d участников — во вкладке «Участники и правила»."%(roster.size()-16),11,MUTED,true))
	else:
		if is_instance_valid(old_frame):
			bracket_view.add_child(old_frame)
			var old := old_frame.get_node("AimCupBracket") as Control
			_sync_bracket(ui,old,bracket,cup_pairs(bracket))
		else:
			_bracket(ui,bracket_view,bracket)
	if not preview and bracket.has("champion"):
		var champion := panel(bracket_view,"",GOLD,Color("#29251c"),5)
		var champion_row := row(champion,10)
		champion_row.add_child(fixed_label("ЧЕМПИОН",15,WHITE))
		champion_row.add_child(VSeparator.new())
		var champion_id := str(bracket["champion"])
		var emblem := CupEmblem.new()
		emblem.tier=2
		emblem.ink=GOLD
		emblem.custom_minimum_size=Vector2(36,36)
		champion_row.add_child(emblem)
		avatar(champion_row,ui,champion_id,36)
		var winner_copy := column(champion_row,1)
		profile_link(ui,winner_copy,champion_id,name_for(ui,champion_id),16,GOLD)
		winner_copy.add_child(label("Приз чемпиона",12,MUTED))
		champion_row.add_child(fixed_label("$%d"%Aim.prize_for(bracket,true),23,GOLD))
		bracket_view.move_child(champion.get_parent(),0)
	var entrants := panel(roster_view,"ЗАПИСАВШИЕСЯ ИГРОКИ",LINE,PANEL,6)
	entrants.name = "AimCupEntrants"
	roster_view.move_child(entrants.get_parent(),0)
	var roster_grid:=GridContainer.new()
	roster_grid.name="AimCupEntrantsGrid"
	roster_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var roster_width: float = float(ui.page_scroll.size.x)
	roster_grid.columns=4 if roster_width>=1450.0 else (3 if roster_width>=1050.0 else (2 if roster_width>=650.0 else 1))
	roster_grid.add_theme_constant_override("h_separation",8)
	roster_grid.add_theme_constant_override("v_separation",8)
	var roster_pages:=maxi(1,ceili(float(capacity)/16.0))
	var roster_event:=str(reg["id"])
	var roster_page:=clampi(int(ui.get_meta("AimCupRosterPage",0)),0,roster_pages-1) if str(ui.get_meta("AimCupRosterEvent",""))==roster_event else 0
	var pagination:=row(entrants,6)
	pagination.add_child(label("%d подтверждено · %d мест"%[roster.size(),capacity],11,MUTED))
	var prev:=action(pagination,"‹",func():
		ui.set_meta("AimCupRosterEvent",roster_event)
		ui.set_meta("AimCupRosterPage",roster_page-1)
		page.remove_meta("cup_revision")
		refresh_cups(ui),false,false,28)
	prev.disabled=roster_page==0 or ui.match_busy or ui.activity_busy
	prev.visible=roster_pages>1
	pagination.add_child(fixed_label("%d / %d"%[roster_page+1,roster_pages],12,MUTED,66))
	var next_page:=action(pagination,"›",func():
		ui.set_meta("AimCupRosterEvent",roster_event)
		ui.set_meta("AimCupRosterPage",roster_page+1)
		page.remove_meta("cup_revision")
		refresh_cups(ui),false,false,28)
	next_page.disabled=roster_page+1>=roster_pages or ui.match_busy or ui.activity_busy
	next_page.visible=roster_pages>1
	pagination.visible=roster_pages>1
	entrants.add_child(roster_grid)
	for i in range(roster_page*16,mini(capacity,(roster_page+1)*16)):
		var id:=str(roster[i]) if i<roster.size() else ""
		_cup_entrant_card(ui,roster_grid,id,i+1)
	if not active and preview and not cup.is_empty() and cup.has("champion"):
		var previous := panel(roster_view,"ТВОЙ ПОСЛЕДНИЙ КУБОК",LINE,PANEL,6)
		profile_line(ui,previous,"Чемпион",str(cup["champion"]),GREEN)
		line(previous,"Приз","$%d" % int(cup.get("prize",0)))

static func cell(parent: Control, value: String, width: float, tint: Color = WHITE, expand: bool = false) -> Label:
	var l := label(value,13,tint)
	l.custom_minimum_size.x = width
	if not expand: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

static func _history(ui, page: Control, s: Dictionary) -> void:
	heading(page,"История дуэлей","Архив карьеры · рейтинг, кубки, товарищеские и денежные","HISTORY")
	var source: Array = s["history"]
	var recent_wins := 0
	for match_row in source:
		if match_row is Dictionary:
			recent_wins += int(bool(match_row.get("won",false)))
	var summary := row(panel(page))
	metric(summary,"Сохранено дуэлей",str(source.size()))
	metric(summary,"Победы",str(recent_wins),GREEN)
	metric(summary,"Поражения",str(source.size()-recent_wins),RED)
	metric(summary,"Процент побед",winrate(recent_wins,source.size()))
	if int(s.get("played",0))>source.size():
		page.add_child(label("%d ранних дуэлей не сохранились в прежних версиях игры."%(int(s["played"])-source.size()),12,MUTED,true))
	var indices: Array = []
	for i in range(source.size()):
		if not source[i] is Dictionary:
			continue
		if ui.aim_history_filter == "ALL" or str(source[i].get("mode","")) == ui.aim_history_filter:
			indices.append(i)
	var content: Control = row(page,10) if ui.get_viewport_rect().size.x >= 1100.0 else column(page)
	var history := panel(content,"МАТЧИ")
	history.size_flags_stretch_ratio = 1.3
	var filter := OptionButton.new()
	filter.name = "AimHistoryFilter"
	for mode in FILTERS:
		filter.add_item("Все дисциплины" if mode=="ALL" else mode)
	filter.select(maxi(0,FILTERS.find(ui.aim_history_filter)))
	filter.item_selected.connect(Callable(ui,"_aim_filter_history"))
	history.add_child(filter)
	var head := row(history,4)
	cell(head,"День",37,MUTED)
	cell(head,"Соперник",60,MUTED,true)
	cell(head,"Режим",52,MUTED)
	cell(head,"Счёт",45,MUTED)
	cell(head,"Elo",41,MUTED)
	var page_size := 5 if ui.get_viewport_rect().size.y<820.0 else (8 if ui.get_viewport_rect().size.y<1000.0 else 10)
	var pages := maxi(1, ceili(float(indices.size())/float(page_size)))
	ui.aim_history_page = clampi(ui.aim_history_page,0,pages-1)
	var start: int = ui.aim_history_page * page_size
	var visible := indices.slice(start,start+page_size)
	if not int(ui.aim_history_index) in visible:
		ui.aim_history_index = int(visible[0]) if not visible.is_empty() else -1
	for idx in visible:
		var r: Dictionary = source[idx]
		var tint := GREEN if bool(r.get("won",false)) else RED
		var selected: bool = int(idx)==int(ui.aim_history_index)
		var linebox := panel(history,"",ORANGE if selected else LINE,Color("#302319") if selected else ALT,3)
		var rrow := row(linebox,4)
		cell(rrow,str(int(r.get("day",1))),37,MUTED)
		if ui.get_viewport_rect().size.x>=1450.0: avatar(rrow,ui,str(r.get("b","")),24)
		var opponent := profile_link(ui,rrow,str(r.get("b","")),str(r.get("name","—")),13)
		opponent.custom_minimum_size.x = 60
		var type_ink := ORANGE if bool(r.get("ranked",false)) else (GOLD if r.has("money_stake") else (VIOLET if bool(r.get("friendly_challenge",false)) else WHITE))
		var mode_cell := cell(rrow,str(r.get("mode","—")),52,type_ink)
		mode_cell.mouse_filter=Control.MOUSE_FILTER_STOP
		mode_cell.tooltip_text="Рейтинг" if bool(r.get("ranked",false)) else ("Деньги" if r.has("money_stake") else ("Товарищеская" if bool(r.get("friendly_challenge",false)) else "Кубок"))
		var report := action(rrow,"%d:%d" % [int(r.get("our_score",0)),int(r.get("enemy_score",0))],Callable(ui,"_aim_pick_history").bind(int(idx)),false,selected,28)
		report.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		report.custom_minimum_size.x = 55
		report.tooltip_text = "Открыть разбор дуэли"
		report.add_theme_color_override("font_color",tint)
		var score_skin := surface(ALT.lerp(tint,0.12),ORANGE if selected else tint.darkened(0.60),3)
		report.add_theme_stylebox_override("normal",score_skin)
		cell(rrow,"%+d" % int(r.get("elo_delta",0)) if bool(r.get("ranked",false)) else "—",41,tint)
	if visible.is_empty():
		history.add_child(label("Дуэлей пока нет.",16,MUTED,true))
	var pager := row(history)
	var first := action(pager,"«",Callable(ui,"_aim_history_turn").bind(-int(ui.aim_history_page)),false,false,30)
	first.tooltip_text = "Самые новые дуэли"
	first.disabled = ui.aim_history_page==0
	var prev := action(pager,"‹",Callable(ui,"_aim_history_turn").bind(-1),false,false,30)
	prev.disabled = ui.aim_history_page==0
	var counter := fixed_label("%d / %d" % [ui.aim_history_page+1,pages],14,MUTED,62)
	counter.mouse_filter=Control.MOUSE_FILTER_STOP
	counter.tooltip_text="Показано %d–%d из %d"%[start+1 if not visible.is_empty() else 0,start+visible.size(),indices.size()]
	pager.add_child(counter)
	var next := action(pager,"›",Callable(ui,"_aim_history_turn").bind(1),false,false,30)
	next.disabled = ui.aim_history_page+1>=pages
	var oldest := action(pager,"»",Callable(ui,"_aim_history_turn").bind(pages-1-int(ui.aim_history_page)),false,false,30)
	oldest.tooltip_text = "Самые ранние дуэли"
	oldest.disabled = next.disabled
	var detail := panel(content,"РАЗБОР ДУЭЛИ")
	detail.name = "AimHistoryDetail"
	if ui.aim_history_index < 0:
		detail.add_child(label("Выбери завершённую дуэль.",14,MUTED,true))
		return
	var last: Dictionary = source[ui.aim_history_index]
	var tint := GREEN if bool(last.get("won",false)) else RED
	detail.add_child(label("%s · %s · %s" % [str(last.get("mode","")),str(last.get("map","")),"День %d"%int(last.get("day",1))],13,MUTED))
	var result_frame := panel(detail,"",tint.darkened(0.55),PANEL.lerp(tint,0.06),7)
	var duel := row(result_frame)
	var a := column(duel,4)
	avatar(a,ui,"you",46)
	var own_link := profile_link(ui,a,"you",name_for(ui,"you"),16)
	own_link.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var center := column(duel,4)
	var score := strong_label("%d : %d" % [int(last.get("our_score",0)),int(last.get("enemy_score",0))],32,tint)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(score)
	var outcome := strong_label("ПОБЕДА" if bool(last.get("won",false)) else "ПОРАЖЕНИЕ",15,tint)
	outcome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(outcome)
	var score_share := row(center,2)
	var scores := [maxi(0,int(last.get("our_score",0))),maxi(0,int(last.get("enemy_score",0)))]
	for side in range(2):
		if scores[side]==0: continue
		var segment := ColorRect.new()
		segment.color = GREEN if side==0 else RED
		segment.custom_minimum_size.y=4
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.size_flags_stretch_ratio=float(scores[side])
		segment.mouse_filter=Control.MOUSE_FILTER_IGNORE
		score_share.add_child(segment)
	var b := column(duel,4)
	avatar(b,ui,str(last.get("b","")),46)
	var enemy_link := profile_link(ui,b,str(last.get("b","")),str(last.get("name","—")),16)
	enemy_link.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if int(last.get("best_of",1))==3:
		line(detail,"Финал · BO3","Карта %d · серия %s" % [int(last.get("series_map",1)),str(last.get("series_score",""))],ORANGE)
	var is_cash := last.has("money_stake")
	var is_ranked := bool(last.get("ranked",false))
	var kind := "Рейтинг" if is_ranked else ("Денежная дуэль" if is_cash else ("Товарищеская дуэль" if bool(last.get("friendly_challenge",false)) else "Кубок"))
	line(detail,"Тип дуэли",kind,ORANGE)
	line(detail,"AIM Elo","%+d" % int(last.get("elo_delta",0)) if is_ranked else "Без изменений",tint if is_ranked else MUTED)
	if is_cash:
		line(detail,"Взнос","$%d"%int(last.get("money_stake",0)))
		var profit := int(last.get("money_profit",0))
		line(detail,"Чистый результат",("+$%d"%profit) if profit>=0 else ("-$%d"%absi(profit)),GREEN if profit>=0 else RED)
	_round_breakdown(ui,detail,last)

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
		custom_minimum_size = Vector2(0,94)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = " "
		resized.connect(queue_redraw)
	func _draw() -> void:
		if points.is_empty(): return
		var font := ThemeDB.fallback_font
		var area := Rect2(31,12,maxf(1.0,size.x-46),maxf(1.0,size.y-32))
		var bound := 1
		for p in points: bound = maxi(bound,absi(int(p["diff"])))
		var zero := area.get_center().y
		for tick in [-bound,0,bound]:
			var y := zero-float(tick)/bound*area.size.y*0.5
			draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),LINE if tick!=0 else MUTED.darkened(0.25),1.0,true)
			draw_string(font,Vector2(2,y+4),"%+d"%tick if tick!=0 else "0",HORIZONTAL_ALIGNMENT_LEFT,-1,11,MUTED)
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
		draw_string(font,Vector2(area.position.x,size.y-3),"0",HORIZONTAL_ALIGNMENT_LEFT,-1,10,MUTED)
		draw_string(font,Vector2(area.end.x-15,size.y-3),str(points.size()),HORIZONTAL_ALIGNMENT_LEFT,-1,10,MUTED)
	func _get_tooltip(at: Vector2) -> String:
		if points.is_empty(): return ""
		var index := clampi(roundi((at.x-31)/maxf(1.0,size.x-46)*points.size())-1,0,points.size()-1)
		var p: Dictionary = points[index]
		return ("Раунд %d · %d:%d · отрыв %+d" if ru else "Round %d · %d:%d · lead %+d")%[index+1,int(p["a"]),int(p["b"]),int(p["diff"])]

static func _round_breakdown(ui,detail: Control,last: Dictionary) -> void:
	var data := round_report(last)
	if data.is_empty():
		detail.add_child(label("Подробная последовательность раундов этой дуэли недоступна.",12,MUTED,true))
		return
	var summary := row(detail,5)
	for spec in [["Макс. отрыв","+%d"%int(data["lead"]),GREEN],["Макс. отставание","-%d"%int(data["deficit"]),RED],["Серии · В/П","%d / %d"%data["streaks"],WHITE]]:
		var tile := panel(summary,"",LINE,ALT,4)
		tile.add_theme_constant_override("separation",1)
		var caption := label(str(spec[0]),11,MUTED,true)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(caption)
		var value := strong_label(str(spec[1]),18,spec[2])
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(value)
	var plot := panel(detail,"",LINE,Color("#111722"),5)
	plot.add_child(label("ДИНАМИКА ДУЭЛИ · разница раундов",12,MUTED,true))
	var chart := DuelMomentum.new()
	chart.name = "AimMomentumChart"
	chart.points = data["points"]
	chart.ru = ui.ui_language=="ru"
	plot.add_child(chart)
	var caption := label("ХРОНОЛОГИЯ · зелёный: победа / красный: поражение",12,MUTED,true)
	detail.add_child(caption)
	var flow := HFlowContainer.new()
	flow.name = "AimRoundTimeline"
	flow.add_theme_constant_override("h_separation",3)
	flow.add_theme_constant_override("v_separation",3)
	detail.add_child(flow)
	for i in range(data["points"].size()):
		var p: Dictionary = data["points"][i]
		var won := int(p["side"])==0
		var ink := GREEN if won else RED
		var block := PanelContainer.new()
		block.add_theme_stylebox_override("panel",surface(Color("#21412b") if won else Color("#492429"),ink,3))
		block.custom_minimum_size = Vector2(28,30)
		block.tooltip_text = "Раунд %d · %s · счёт %d:%d"%[i+1,"ПОБЕДА" if won else "ПОРАЖЕНИЕ",int(p["a"]),int(p["b"])]
		block.mouse_filter = Control.MOUSE_FILTER_STOP
		flow.add_child(block)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation",0)
		block.add_child(stack)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for text_value in [str(i+1),"%d:%d"%[int(p["a"]),int(p["b"])]]:
			var l := label(text_value,11,ink)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stack.add_child(l)

static func _ladder_width(ui, index: int) -> float:
	var base := [52.0,98.0,82.0,82.0,94.0,94.0,82.0]
	var factor := clampf(ui.get_viewport_rect().size.x/1100.0,0.8,1.55)
	return base[index]*factor

static func _ladder(ui, page: Control, s: Dictionary) -> void:
	heading(page,"Ладдер AIM HUB","Общий рейтинг · Все дисциплины · Заработанный Elo","CHART")
	var ranks := Aim.ladder(ui.career)
	var own_rank := 0
	var own_row: Dictionary = {}
	var active_count := 0
	for i in range(ranks.size()):
		if bool(ranks[i]["ranked"]): active_count += 1
		if ranks[i]["id"] == "you":
			own_row = ranks[i]
			if bool(ranks[i]["ranked"]): own_rank = i+1
	var summary := row(panel(page))
	metric(summary,"Твоё место","#%d" % own_rank if own_rank>0 else "Без места",ORANGE)
	metric(summary,"В рейтинге","%d / %d"%[active_count,ranks.size()])
	metric(summary,"AIM Elo",str(int(s["elo"])),ORANGE)
	metric(summary,"Пик",str(int(s["peak"])))
	metric(summary,"Winrate",winrate(int(s["wins"]),int(s["played"])))
	var board := panel(page)
	board.name = "AimLadderTable"
	board.add_theme_constant_override("separation",4)
	var head := panel(board,"",LINE,Color("#141924"),3)
	var r := row(head,5)
	cell(r,"#",_ladder_width(ui,0),MUTED)
	cell(r,"Игрок",100,MUTED,true)
	cell(r,"AIM Elo",_ladder_width(ui,1),MUTED)
	cell(r,"Пик",_ladder_width(ui,2),MUTED)
	cell(r,"Дуэли",_ladder_width(ui,3),MUTED)
	cell(r,"В / П",_ladder_width(ui,4),MUTED)
	cell(r,"Winrate",_ladder_width(ui,5),MUTED)
	cell(r,"Сила",_ladder_width(ui,6),MUTED)
	for child in r.get_children():
		if child is Label: child.add_theme_font_size_override("font_size",15)
	var limit := active_count
	# Reserve space for the personal row and pager at all standard resolutions.
	var page_size := clampi(floori((ui.page_scroll.size.y-420.0)/70.0),3,12)
	var pages := maxi(1,ceili(float(limit)/float(page_size)))
	var current := clampi(int(ui.get_meta("aim_ladder_page",0)),0,pages-1)
	ui.set_meta("aim_ladder_page",current)
	for i in range(current*page_size,mini(limit,(current+1)*page_size)):
		_ladder_row(ui,board,ranks[i],i+1,s)
	if own_rank==0:
		_ladder_row(ui,board,own_row,0,s)
	elif own_rank<=current*page_size or own_rank>mini(limit,(current+1)*page_size):
		_ladder_row(ui,board,ranks[own_rank-1],own_rank,s)
	var pager := row(board,5)
	var first := action(pager,"«",func(): ui.set_meta("aim_ladder_page",0); ui._show_page("AIM"))
	first.disabled = current==0
	var previous := action(pager,"‹",func(): ui.set_meta("aim_ladder_page",current-1); ui._show_page("AIM"))
	previous.name = "AimLadderPrevious"
	previous.disabled = current==0
	pager.add_child(fixed_label("%d / %d"%[current+1,pages],14,MUTED,78))
	var next := action(pager,"›",func(): ui.set_meta("aim_ladder_page",current+1); ui._show_page("AIM"))
	next.name = "AimLadderNext"
	next.disabled = current>=pages-1
	var last_page := action(pager,"»",func(): ui.set_meta("aim_ladder_page",pages-1); ui._show_page("AIM"))
	last_page.disabled = current>=pages-1
	if own_rank>0:
		var my_page := action(pager,"Моё место",func(): ui.set_meta("aim_ladder_page",floori(float(own_rank-1)/page_size)); ui._show_page("AIM"))
		my_page.name = "AimLadderMyRank"
		my_page.disabled = own_rank>current*page_size and own_rank<=mini(limit,(current+1)*page_size)
	board.add_child(label("Место получают только сыгравшие рейтинговую дуэль. Новые игроки начинают с 0 Elo." if int(s["rating_version"])>=Aim.RATING_VERSION else "История прежнего рейтинга сохранена.",12,MUTED,true))

# A small fixed-width rank plaque, shared by lifetime and seasonal boards.
static func rank_style(rank_label: Label,rank: int,tint: Color,own: bool=false) -> void:
	if rank<1 or (rank>5 and not own): return
	rank_label.add_theme_font_size_override("font_size",14)
	var plate := surface(Color("#19202b").lerp(tint,0.15),tint.darkened(0.42),0)
	plate.set_corner_radius_all(5)
	plate.border_width_bottom=2
	rank_label.add_theme_stylebox_override("normal",plate)

static func _ladder_row(ui, board: Control, p: Dictionary, rank: int, s: Dictionary) -> void:
	var own: bool = p["id"]=="you"
	var medals := [GOLD,Color("#bac9e5"),Color("#dc9c74")]
	var rank_ink: Color = medals[rank-1] if rank in [1,2,3] else MUTED
	var fill := Color("#33271d") if own else (PANEL.lerp(rank_ink,0.12) if rank in [1,2,3] else (ALT if rank%2==0 else PANEL))
	var c := panel(board,"",ORANGE if own else (rank_ink.darkened(0.55) if rank in [1,2,3] else LINE),fill,3)
	var r := row(c,7)
	r.custom_minimum_size.y=50
	var rank_label := cell(r,str(rank) if rank>0 else "—",_ladder_width(ui,0),ORANGE if own else rank_ink)
	rank_style(rank_label,rank,ORANGE if own else rank_ink,own)
	var person := row(r,7)
	person.custom_minimum_size.x = 190
	avatar(person,ui,str(p["id"]),34)
	var profile: Dictionary = ui.career if own else World.profile(ui.career,str(p["id"]))
	person.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation",1)
	person.add_child(identity)
	var nick := profile_link(ui,identity,str(p["id"]),AgeUI.append_caption(str(p["name"]),profile,int(ui.career.get("day",1)),ui.ui_language),18,ORANGE if own else WHITE)
	var preferred := RoleDisplay.preferred(profile)
	var role_label := label(preferred,16,RoleDisplay.ink(preferred))
	identity.add_child(role_label)
	role_label.tooltip_text=RoleDisplay.hint(preferred,ui.ui_language=="ru",false)
	var age_hint := AgeUI.hint(profile,int(ui.career.get("day",1)),ui.ui_language)
	if not age_hint.is_empty(): nick.tooltip_text += "\n"+age_hint
	var npc_stat: Dictionary = s["npc_stats"].get(p["id"],{})
	if not own:
		nick.tooltip_text += " · "+"Титулы AIM / призовые"+": %d / $%d" % [int(npc_stat.get("cup_titles",0)),int(npc_stat.get("cup_prize",0))]
	var elo_cell := cell(r,str(int(p["elo"])),_ladder_width(ui,1),ORANGE if own else (rank_ink if rank in [1,2,3] else WHITE))
	elo_cell.add_theme_font_size_override("font_size",19)
	var stats: Dictionary = s if own else s["npc_stats"].get(p["id"],{})
	cell(r,str(int(stats.get("peak",0))) if not stats.is_empty() else "—",_ladder_width(ui,2))
	cell(r,str(int(stats.get("played",0))) if not stats.is_empty() else "—",_ladder_width(ui,3))
	cell(r,"%d / %d" % [int(stats.get("wins",0)),int(stats.get("losses",0))] if not stats.is_empty() else "—",_ladder_width(ui,4))
	cell(r,winrate(int(stats.get("wins",0)),int(stats.get("played",0))) if not stats.is_empty() else "—",_ladder_width(ui,5))
	cell(r,"%.1f" % Aim.power(profile,ui.aim_mode) if not profile.is_empty() else "—",_ladder_width(ui,6))
	for child in r.get_children():
		if child is Label:
			child.add_theme_font_size_override("font_size",19 if child==elo_cell else 16)
