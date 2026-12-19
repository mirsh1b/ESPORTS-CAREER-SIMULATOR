extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const Audience = preload("res://scripts/streamer_audience_reference.gd")

const ProfileHUD=preload("res://scripts/faceit_profile_hud.gd")
const Editorial = preload("res://scripts/profile_editorial.gd")
const SurfacePolish=preload("res://scripts/ui_surface_polish.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const UISizes = preload("res://scripts/interface_ui.gd")
const ProfileName = preload("res://scripts/profile_name_badge.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const CharacterLinks = preload("res://scripts/character_profile_links.gd")
const Special = preload("res://scripts/special_npc.gd")
const Athlete = preload("res://scripts/athlete_life.gd")

const Attributes = preload("res://scripts/player_attributes.gd")
const PerformanceModel = preload("res://scripts/match_performance.gd")
const Form = preload("res://scripts/player_form.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Roles = preload("res://scripts/role_system.gd")
const RoleChoice = preload("res://scripts/role_choice.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const Data = preload("res://scripts/game_data.gd")
const Portraits = preload("res://scripts/player_portraits.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Bio = preload("res://scripts/player_bio.gd")
const Graph = preload("res://scripts/profile_charts.gd")
const ProStats = preload("res://scripts/pro_stats.gd")
const MatchCalendar = preload("res://scripts/career_calendar.gd")
const MatchDetails = preload("res://scripts/profile_match_details_ui.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const MatchTimeFinish = preload("res://scripts/faceit_profile_finish.gd")
const Layout = preload("res://scripts/interface_ui.gd")
const VisualKit = preload("res://scripts/ui_visuals.gd")
const GREEN := Color("#82bf92")
const CYAN := Color("#8cb3d7")
const GOLD := Color("#eeb65b")
const RED := Color("#f27479")
const WHITE := Color("#e2eaf3")
const MUTED := Color("#9aa9bb")

# Avoid Object.tr(), which is inherited by every GDScript class.
static func localized_text(ui, en: String, ru: String) -> String:
	return ru if str(ui.ui_language) == "ru" else en

static func club_tag(c: Dictionary, p: Dictionary) -> String:
	if p.get("id","") == "you":
		return str(c.get("pro_career",{}).get("contract",{}).get("tag",""))
	# Do not disclose a hidden alt account's true professional identity.
	if bool(p.get("is_alias",false)):
		return ""
	return str(p.get("career_life",{}).get("club",""))

static func club_name(tag: String) -> String:
	return Data.club_display_name(tag) if not tag.is_empty() else ""

static func color(value: float) -> Color:
	return GREEN if value >= 75.0 else (CYAN if value >= 55.0 else (GOLD if value >= 35.0 else RED))


static func _profile_meta_card(ui,parent: Control,heading: String,tint: Color) -> VBoxContainer:
	var frame:=PanelContainer.new()
	frame.custom_minimum_size=Vector2(170,76)
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin:=Layout.surface(Color("#141e2d"),Color(tint.r,tint.g,tint.b,0.42),8)
	skin.set_border_width_all(1)
	skin.border_width_left=3
	for edge in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: skin.set_content_margin(edge,9)
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",5)
	frame.add_child(body)
	var caption:=label(ui,body,heading.to_upper(),10,MUTED,true)
	caption.name="ProfileMetaCaption"
	return body

static func _profile_role_glyph(role: String) -> String:
	match role:
		"ENTRY": return "↗"
		"AWP": return "◎"
		"SUPPORT": return "✚"
		"RIFLER": return "◆"
		"IGL": return "♜"
		_: return "◇"

static func _profile_role_focus(role: String,ru: bool) -> Array:
	match role:
		"ENTRY":
			return ["Первый контакт" if ru else "Opening fights","Реакция" if ru else "Reaction","Передвижение" if ru else "Movement"]
		"AWP":
			return ["Точность" if ru else "Precision","Позиционирование" if ru else "Positioning","Терпение" if ru else "Composure"]
		"SUPPORT":
			return ["Гранаты" if ru else "Utility","Коммуникация" if ru else "Communication","Размены" if ru else "Trading"]
		"RIFLER":
			return ["Аим" if ru else "Aim","Контроль спрея" if ru else "Spray control","Размены" if ru else "Trading"]
		"IGL":
			return ["Чувство игры" if ru else "Game sense","Коммуникация" if ru else "Communication","Тактика" if ru else "Tactics"]
	return []

static func _profile_role_details(ui,p: Dictionary,role: String) -> PanelContainer:
	var ru: bool=str(ui.ui_language)=="ru"
	var tint: Color=RoleChoice.ink(role)
	var frame:=PanelContainer.new()
	frame.name="ProfileRoleDetails"
	frame.visible=false
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin:=Layout.surface(Color("#111b28"),Color(tint.r,tint.g,tint.b,0.48),8)
	skin.set_border_width_all(1)
	skin.border_width_left=3
	for edge in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: skin.set_content_margin(edge,12)
	frame.add_theme_stylebox_override("panel",skin)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	frame.add_child(body)
	var heading_row:=HBoxContainer.new()
	heading_row.add_theme_constant_override("separation",9)
	body.add_child(heading_row)
	var emblem:=PanelContainer.new()
	emblem.custom_minimum_size=Vector2(38,38)
	var emblem_skin:=Layout.surface(Color(tint.r,tint.g,tint.b,0.12),Color(tint.r,tint.g,tint.b,0.48),7)
	emblem_skin.set_border_width_all(1)
	emblem_skin.border_width_bottom=3
	emblem.add_theme_stylebox_override("panel",emblem_skin)
	heading_row.add_child(emblem)
	var emblem_center:=CenterContainer.new()
	emblem.add_child(emblem_center)
	var glyph:=label(ui,emblem_center,_profile_role_glyph(role),22,tint,true)
	glyph.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var heading_copy:=VBoxContainer.new()
	heading_copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading_copy.add_theme_constant_override("separation",1)
	heading_row.add_child(heading_copy)
	label(ui,heading_copy,RoleChoice.title(role,ru),17,tint,true)
	label(ui,heading_copy,localized_text(ui,"ROLE SPECIALTY","СПЕЦИАЛИЗАЦИЯ"),10,MUTED,true)
	var description:=label(ui,body,RoleChoice.description(role,ru),14,WHITE,false)
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var raw_skills: Variant=p.get("role_skills",{})
	var raw_mastery: Variant=p.get("skill",34.0)
	if raw_skills is Dictionary:
		raw_mastery=raw_skills.get(role,raw_mastery)
	var mastery: float=clampf(float(raw_mastery),0.0,100.0)
	var mastery_row:=HBoxContainer.new()
	body.add_child(mastery_row)
	var mastery_caption:=label(ui,mastery_row,localized_text(ui,"ROLE MASTERY","ВЛАДЕНИЕ РОЛЬЮ"),11,MUTED,true)
	mastery_caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label(ui,mastery_row,"%.0f / 100"%mastery,13,tint,true)
	var progress:=ProgressBar.new()
	progress.name="ProfileRoleMastery"
	progress.max_value=100.0
	progress.value=mastery
	progress.show_percentage=false
	progress.custom_minimum_size.y=9
	var progress_bg:=StyleBoxFlat.new()
	progress_bg.bg_color=Color("#283443")
	progress_bg.set_corner_radius_all(5)
	var progress_fill:=StyleBoxFlat.new()
	progress_fill.bg_color=tint
	progress_fill.set_corner_radius_all(5)
	progress.add_theme_stylebox_override("background",progress_bg)
	progress.add_theme_stylebox_override("fill",progress_fill)
	body.add_child(progress)
	var role_matches: Variant=p.get("role_matches",{})
	var matches: int=int(role_matches.get(role,0)) if role_matches is Dictionary else 0
	var match_row:=HBoxContainer.new()
	match_row.add_theme_constant_override("separation",7)
	body.add_child(match_row)
	var match_label:=label(ui,match_row,localized_text(ui,"MATCHES PLAYED AS THIS ROLE","МАТЧЕЙ НА ЭТОЙ РОЛИ"),10,MUTED,true)
	match_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label(ui,match_row,str(matches),12,tint,true)
	var separator:=HSeparator.new()
	body.add_child(separator)
	label(ui,body,localized_text(ui,"RECOMMENDED FOCUS","ПОЛЕЗНО РАЗВИВАТЬ"),10,MUTED,true)
	var focus_row:=HFlowContainer.new()
	focus_row.add_theme_constant_override("h_separation",6)
	focus_row.add_theme_constant_override("v_separation",5)
	body.add_child(focus_row)
	for item in _profile_role_focus(role,ru):
		var chip:=PanelContainer.new()
		chip.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		var chip_skin:=Layout.surface(Color(tint.r,tint.g,tint.b,0.09),Color(tint.r,tint.g,tint.b,0.32),5)
		chip_skin.set_border_width_all(1)
		chip_skin.content_margin_left=8
		chip_skin.content_margin_right=8
		chip_skin.content_margin_top=3
		chip_skin.content_margin_bottom=3
		chip.add_theme_stylebox_override("panel",chip_skin)
		focus_row.add_child(chip)
		label(ui,chip,str(item),11,tint,true)
	return frame

static func label(ui, parent: Control, value: String, size: int = UISizes.FONT_BODY, tint: Color = WHITE, strong: bool = false) -> Label:
	var item: Label = ui._label(value,size,tint,strong)
	parent.add_child(item)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if value.length()>24 else TextServer.AUTOWRAP_OFF
	Layout.readable_label(item)
	return item

static func profile_tab_skin(active: bool, hover: bool=false) -> StyleBoxFlat:
	var fill := Color("#173a43") if active else (Color("#182f3d") if hover else Color("#101c29"))
	var skin := Layout.surface(fill,Color("#56d7ce") if active else Color("#23384a"),7)
	skin.set_border_width_all(0)
	skin.border_width_bottom=2 if active else 1
	skin.content_margin_left=12
	skin.content_margin_right=12
	skin.content_margin_top=5
	skin.content_margin_bottom=5
	return SurfacePolish.tab(skin,Color("#56d7ce"),active,hover)

static func style_profile_nav(button: Button, active: bool) -> void:
	button.add_theme_stylebox_override("normal",profile_tab_skin(active))
	button.add_theme_stylebox_override("hover",profile_tab_skin(active,true))
	var pressed := profile_tab_skin(true)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",pressed)
	var disabled := profile_tab_skin(false)
	disabled.border_color = Color("#283442")
	button.add_theme_stylebox_override("disabled",disabled)
	button.add_theme_color_override("font_color",WHITE if active else MUTED)
	button.add_theme_color_override("font_hover_color",WHITE)
	button.add_theme_color_override("font_pressed_color",WHITE)
	button.add_theme_color_override("font_hover_pressed_color",WHITE)
	button.add_theme_color_override("font_focus_color",WHITE if active else MUTED)
	button.add_theme_color_override("font_disabled_color",MUTED.darkened(0.18))
	button.custom_minimum_size.y=36
	button.add_theme_font_size_override("font_size",14)
	Layout.fit_flow_button(button)

static func style_subtabs(tabs: TabContainer) -> void:
	# Separate the navigation strip from its content. A quiet inactive
	# surface and a cyan underline are clearer than overlapping outlines.
	for spec in [["tab_selected",Color("#173b43"),Color("#56d7ce")],["tab_unselected",Color("#101c29"),Color("#23384a")],["tab_hovered",Color("#193443"),Color("#408a96")]]:
		var skin := Layout.surface(spec[1],spec[2],6)
		skin.set_border_width_all(1)
		if spec[0]=="tab_selected": skin.border_width_bottom=3
		skin.content_margin_left=12
		skin.content_margin_right=12
		skin.content_margin_top=8
		skin.content_margin_bottom=8
		tabs.add_theme_stylebox_override(spec[0],skin)
	var panel := Layout.surface(Color("#0e1926"),Color("#243c50"),9)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		panel.set_content_margin(side,8)
	tabs.add_theme_stylebox_override("panel",panel)
	tabs.add_theme_constant_override("h_separation",4)
	tabs.add_theme_color_override("font_selected_color",WHITE)
	tabs.add_theme_color_override("font_unselected_color",Color("#aab8c6"))
	tabs.add_theme_color_override("font_hovered_color",WHITE)
	tabs.add_theme_font_size_override("font_size",UISizes.TextReadability.CONTROL_TEXT)

static func tab_bar(ui,verification: Variant=null) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",5)
	row.add_theme_constant_override("v_separation",5)
	row.name = "ProfileTabs"
	ui.fixed_page_bar.add_child(row)
	var back_text := localized_text(ui,"BACK TO MATCH","К МАТЧУ") if ui.has_meta("profile_match_return") else localized_text(ui,"BACK","НАЗАД")
	var back: Button = ui._button("‹ "+back_text,Callable(ui,"_back_from_profile"),false)
	if ui.has_meta("profile_match_return"): back.custom_minimum_size.x=130
	back.name = "ProfileBack"
	back.disabled = ui.match_busy or ui.activity_busy
	Layout.set_button_hint(back,ui._t("Finish the current activity first."))
	if not ui.faceit_workspace: style_profile_nav(back,false)
	row.add_child(back)
	var tabs := {"ATTRIBUTES":localized_text(ui,"PROFILE","ПРОФИЛЬ"),"FACEIT":localized_text(ui,"STATISTICS","СТАТИСТИКА") if ui.faceit_workspace else localized_text(ui,"PRO STATS","ПРО-СТАТИСТИКА"),"MODES":localized_text(ui,"OTHER MODES","ДРУГИЕ РЕЖИМЫ"),"CAREER":localized_text(ui,"CAREER / CONTRACT","КАРЬЕРА / КОНТРАКТ"),"SOCIAL":localized_text(ui,"SOCIAL","ОБЩЕНИЕ"),"CHEMISTRY":localized_text(ui,"CHEMISTRY","СЫГРАННОСТЬ")}
	var person_visible: bool=not ui.faceit_workspace or ui.profile_id=="you"
	if not person_visible:
		var profile: Dictionary=load("res://scripts/faceit_world.gd").profile(ui.career,ui.profile_id)
		person_visible=load("res://scripts/link_sections.gd").faceit_connection(ui.career,profile,verification)
	for key in tabs:
		if not person_visible and key in ["MODES","CAREER","CHEMISTRY"]: continue
		# Official statistics are part of the general profile, not a duplicate page.
		if not ui.faceit_workspace and key=="FACEIT":
			continue
		# Relationships are a subtab of FACEIT, not a second profile page.
		if ui.faceit_workspace and key not in ["FACEIT","MODES","CHEMISTRY"] and not (key=="CAREER" and ui.profile_id!="you" and not str(ui.profile_id).begins_with("npc_alt_")):
			continue
		var caption := localized_text(ui,"PROFILE","ПРОФИЛЬ") if ui.faceit_workspace and key=="FACEIT" else str(tabs[key])
		var button: Button = ui._button(caption,Callable(ui,"_set_profile_tab").bind(key),ui.profile_tab==key)
		button.custom_minimum_size.x = 94
		Layout.fit_flow_button(button)
		if not ui.faceit_workspace: style_profile_nav(button,ui.profile_tab==key)
		button.set_meta("profile_tab",key)
		if key=="CHEMISTRY": button.name="ProfileChemistry"
		row.add_child(button)

# Profile-only typography and stat strip. Use the existing theme font on every platform.
static var _emphasis_font: FontVariation

static func emphasize(item: Label) -> void:
	if _emphasis_font == null:
		_emphasis_font = FontVariation.new()
		_emphasis_font.base_font = item.get_theme_font("font")
		_emphasis_font.variation_embolden = 0.35
	item.add_theme_font_override("font",_emphasis_font)

static func section_heading(ui, parent: Control, title: String) -> void:
	var heading := label(ui,parent,title,12,Color("#90c9d1"),true)
	emphasize(heading)

# Presentation-only thresholds; missing samples stay neutral.
static func performance_tint(value: float, available: bool, thresholds: Array) -> Color:
	if not available or not is_finite(value):
		return MUTED
	var palette := [Color("#ef7885"), Color("#e9ad72"), Color("#aabed1"), Color("#62d5a5"), Color("#91f5bd")]
	var tier := 0
	for threshold in thresholds:
		if value >= float(threshold):
			tier += 1
	return palette[tier]

static func profile_stat(ui, parent: Control, title: String, value: String, tint: Color) -> void:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := Layout.surface(Color("#102131").lerp(tint,0.07),Color("#274154").lerp(tint,0.33),7)
	skin.border_width_left=3
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: skin.set_content_margin(side,8)
	tile.add_theme_stylebox_override("panel",skin)
	parent.add_child(tile)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",2)
	tile.add_child(column)
	var caption := label(ui,column,title,11,MUTED,true)
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var number := label(ui,column,value,26 if ui.get_viewport_rect().size.y>=820.0 else 22,tint,true)
	emphasize(number)

static func profile_rule(parent: Control, vertical: bool=false) -> void:
	var rule: Separator = VSeparator.new() if vertical else HSeparator.new()
	var line := StyleBoxLine.new()
	line.color=Color("#294458")
	line.thickness=1
	line.vertical=vertical
	rule.add_theme_stylebox_override("separator",line)
	parent.add_child(rule)

# Character statistics use official maps; FACEIT history is platform-local.
static func official_maps(ui,p: Dictionary) -> Array:
	if bool(p.get("is_alias",false)) or str(p.get("id","")).begins_with("npc_alt_"): return []
	return ProStats.player_maps(ProStats.filtered(ui.career),str(p.get("id","")))

static func official_history(played: Array) -> Array:
	var result: Array=[]
	# The official database returns newest first. The chart expects oldest first.
	for i in range(mini(20,played.size())-1,-1,-1):
		var item: Dictionary=played[i]
		var m: Dictionary=item["match"]
		var row: Array=item["row"]
		var side := int(row[ProStats.SIDE])
		var own := int(m["score_a"] if side==0 else m["score_b"])
		var other := int(m["score_b"] if side==0 else m["score_a"])
		result.append({"map":str(m["map"]),"score":"%d:%d"%[own,other],"won":own>other,"kills":int(row[ProStats.K]),"deaths":int(row[ProStats.D]),"rating":float(row[ProStats.RATING]),"official_map":m,"opponent":str(m["b"] if side==0 else m["a"]),"team":str(m["a"] if side==0 else m["b"])})
	return result

static func official_recent(played: Array) -> Dictionary:
	var summary := ProStats.player_summary(played.slice(0,20))
	if summary.is_empty(): return {"count":0,"rating":-1.0,"kd":0.0,"adr":-1.0,"winrate":0.0}
	return {"count":int(summary["maps"]),"rating":float(summary["rating"]),"kd":float(summary["kd"]),"adr":float(summary["adr"]),"winrate":100.0*float(summary["wins"])/float(summary["maps"])}

# Official match report: all values come from the recorded map.
static func _official_team_header(ui,parent: Control,tag: String,score: int,won: bool) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",4)
	parent.add_child(box)
	var logo := Art.view(Art.logo(tag),Vector2(48,48))
	logo.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	box.add_child(logo)
	var title := label(ui,box,club_name(tag),18,WHITE,true)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var result := label(ui,box,localized_text(ui,"VICTORY","ПОБЕДА") if won else localized_text(ui,"DEFEAT","ПОРАЖЕНИЕ"),12,GREEN if won else RED,true)
	result.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var number := label(ui,box,str(score),42,GREEN if won else RED,true)
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	emphasize(number)

# The old compact map archive stores ratings, not a voted MVP.
# Highlight the highest recorded rating (including exact ties), never invent an award.
static func _best_recorded_rating(m: Dictionary,side: int=-1) -> float:
	var best := -1.0
	for raw in m.get("rows",[]):
		if not raw is Array or raw.size()<11 or (side>=0 and int(raw[ProStats.SIDE])!=side): continue
		var value := float(raw[ProStats.RATING])
		if is_finite(value) and value>=0.0: best=maxf(best,value)
	return best

static func _official_scoreboard(ui,parent: Control,m: Dictionary,side: int,focus_id: String) -> void:
	var tag := str(m["a"] if side==0 else m["b"])
	var won := (int(m["score_a"])>int(m["score_b"]))==(side==0)
	var team := overview_panel(ui,parent,club_name(tag),localized_text(ui,"Winner · official map","Победитель · официальная карта") if won else localized_text(ui,"Defeat · official map","Поражение · официальная карта"))
	var heading_row := HBoxContainer.new()
	heading_row.add_theme_constant_override("separation",5)
	team.add_child(heading_row)
	var heading := label(ui,heading_row,localized_text(ui,"PLAYER / ROLE","ИГРОК / РОЛЬ"),12,MUTED,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.autowrap_mode=TextServer.AUTOWRAP_OFF
	for title in ["K","D","A","ADR","KAST","RTG"]: overview_cell(ui,heading_row,title,48,MUTED,true)
	var best := _best_recorded_rating(m)
	var team_best := _best_recorded_rating(m,side)
	var index := 0
	for raw in m["rows"]:
		if not raw is Array or raw.size()<11 or int(raw[ProStats.SIDE])!=side: continue
		var featured := str(raw[ProStats.ID])==focus_id
		var rtg := float(raw[ProStats.RATING])
		var tint := performance_tint(rtg,is_finite(rtg) and rtg>=0.0,[0.85,1.0,1.15,1.35])
		var top_match := best>=0.0 and is_equal_approx(rtg,best)
		var top_team := not top_match and team_best>=0.0 and is_equal_approx(rtg,team_best)
		var tile := PanelContainer.new()
		var edge := GOLD if top_match else (Color("#b4bfe8") if top_team else (CYAN if featured else (GREEN if won else RED)))
		var skin := Editorial.row_skin(edge,index,false,featured or top_match or top_team)
		skin.set_content_margin_all(5)
		if top_match: skin.border_width_left=4
		if featured: skin.border_width_bottom=2
		tile.add_theme_stylebox_override("panel",skin)
		team.add_child(tile)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",5)
		tile.add_child(row)
		row.add_child(Art.view(Art.avatar(str(raw[ProStats.ID])),Vector2(28,28)))
		var identity := VBoxContainer.new()
		identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		identity.add_theme_constant_override("separation",0)
		row.add_child(identity)
		var nickname := label(ui,identity,str(raw[ProStats.NAME]),14,CYAN if featured else WHITE,true)
		ClubBadge.attach(ui,nickname,tag,ClubBadge.INLINE_SIZE,true)
		nickname.autowrap_mode=TextServer.AUTOWRAP_OFF
		nickname.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var role: String = ui._t(str(raw[ProStats.ROLE])) if not str(raw[ProStats.ROLE]).is_empty() else "—"
		var subtitle := label(ui,identity,role+("  ·  "+localized_text(ui,"VIEWED PLAYER","В ПРОФИЛЕ") if featured else ""),10,MUTED)
		subtitle.autowrap_mode=TextServer.AUTOWRAP_OFF
		subtitle.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if top_match or top_team:
			var award := label(ui,identity,localized_text(ui,"★ TOP RATING","★ ЛУЧШИЙ РЕЙТИНГ") if top_match else localized_text(ui,"◆ TEAM BEST","◆ ЛУЧШИЙ В КОМАНДЕ"),10,edge,true)
			award.autowrap_mode=TextServer.AUTOWRAP_OFF
			award.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		for key in [ProStats.K,ProStats.D,ProStats.A]: overview_cell(ui,row,str(int(raw[key])),48,WHITE)
		var rounds := maxf(1.0,float(m["rounds"]))
		var adr := float(raw[ProStats.DMG])/rounds
		var kast := 100.0*float(raw[ProStats.KAST])/rounds
		overview_cell(ui,row,"%.1f"%adr,48,performance_tint(adr,true,[55.0,70.0,85.0,105.0]))
		overview_cell(ui,row,"%.0f%%"%kast,48,performance_tint(kast,true,[55.0,65.0,75.0,85.0]))
		overview_cell(ui,row,"%.2f"%rtg,48,tint,true)
		index+=1

static func _open_official_map(ui,m: Dictionary,focus_id: String="") -> void:
	var old := ui.get_node_or_null("ProfileOfficialMap") as Window
	if is_instance_valid(old): return
	var window := Window.new()
	window.name="ProfileOfficialMap"
	window.title=localized_text(ui,"PRO · Official match","ПРО · Официальный матч")
	window.transient=true
	window.exclusive=true
	window.visible=false
	ui.add_child(window)
	var close_window := func():
		window.hide()
		window.queue_free()
	window.close_requested.connect(close_window)
	window.window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel"): close_window.call())
	var surface := PanelContainer.new()
	surface.add_theme_stylebox_override("panel",Layout.surface(Color("#0c1826"),Color("#35556a"),6))
	window.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",8)
	surface.add_child(outer)
	var top := HBoxContainer.new()
	outer.add_child(top)
	var heading := label(ui,top,localized_text(ui,"OFFICIAL MATCH REPORT","ОТЧЁТ ОФИЦИАЛЬНОГО МАТЧА"),15,CYAN,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var close: Button=ui._button(localized_text(ui,"Close  ×","Закрыть  ×"),close_window,false)
	style_profile_nav(close,false)
	top.add_child(close)
	var panel := overview_panel(ui,outer,str(m["event"]),"%s · %s · %s"%[str(m["tier"]),MatchCalendar.date_text(int(m["day"])),localized_text(ui,"Official map","Официальная карта")])
	var scoreline := HBoxContainer.new()
	scoreline.add_theme_constant_override("separation",12)
	panel.add_child(scoreline)
	var a := int(m["score_a"])
	var b := int(m["score_b"])
	_official_team_header(ui,scoreline,str(m["a"]),a,a>b)
	var center := VBoxContainer.new()
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	scoreline.add_child(center)
	var art := Art.view(Art.map_art(str(m["map"])),Vector2(126,62))
	art.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	center.add_child(art)
	var map_label := label(ui,center,str(m["map"]).capitalize(),14,WHITE,true)
	map_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var rounds := label(ui,center,"%d %s"%[int(m["rounds"]),localized_text(ui,"rounds","раундов")],11,MUTED)
	rounds.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_official_team_header(ui,scoreline,str(m["b"]),b,b>a)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",8)
	scroll.add_child(body)
	var viewport: Vector2 = ui.get_viewport_rect().size
	var width := mini(1320,int(viewport.x*0.94))
	var teams: BoxContainer=HBoxContainer.new() if width>=1160 else VBoxContainer.new()
	teams.add_theme_constant_override("separation",8)
	body.add_child(teams)
	for side in [0,1]: _official_scoreboard(ui,teams,m,side,focus_id)
	window.popup_centered(Vector2i(width,mini(820,int(viewport.y*0.92))))

static func _wrap_official(ui,parent: Control,row: HBoxContainer,entry: Dictionary,index: int,focus_id: String="") -> void:
	var b: Button=ui._button("",_open_official_map.bind(ui,entry["official_map"],focus_id),false)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y=32
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var margin := MarginContainer.new()
	b.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,6)
	margin.add_child(row)
	label(ui,row,"›",14,CYAN,true)
	MatchDetails._pass(margin)
	parent.add_child(b)
	Layout.fit_anchored_button(b,margin,Vector2(0,6))

static func overview_cell(ui, parent: Control, value: String, extent: float, tint: Color, strong: bool=false) -> Label:
	var item := label(ui,parent,value,12,tint,strong)
	item.custom_minimum_size.x=extent
	item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	item.autowrap_mode=TextServer.AUTOWRAP_OFF
	item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return item

static func overview_panel(ui, parent: Control, title: String, subtitle: String) -> VBoxContainer:
	var panel: VBoxContainer=ui._card(parent,"","",0)
	var frame := panel.get_parent().get_parent() as PanelContainer
	frame.add_theme_stylebox_override("panel",Layout.surface(Color("#102131"),Color("#294459"),9))
	var padding := panel.get_parent() as MarginContainer
	for edge in ["left","right","top","bottom"]: padding.add_theme_constant_override("margin_"+edge,10)
	panel.add_theme_constant_override("separation",5)
	var heading := label(ui,panel,title,19,WHITE,true)
	emphasize(heading)
	label(ui,panel,subtitle,12,MUTED)
	return panel

static func _open_pro_history(parent: Control) -> void:
	var node: Node=parent
	while node!=null and not node is TabContainer:
		node=node.get_parent()
	if node is TabContainer:
		var tabs := node as TabContainer
		if tabs.get_tab_count()>2: tabs.current_tab=2

static func match_desk(ui, parent: Control, p: Dictionary, played: Array=[], full_history: bool=false) -> void:
	var pro: bool=not ui.faceit_workspace
	var history: Array=official_history(played) if pro else (p.get("history",[]) if p.get("history",[]) is Array else [])
	# The hero and the dedicated PRO tab already explain a missing archive.
	if pro and history.is_empty(): return
	var wide: bool=ui.page_scroll.size.x>=1120.0 and not full_history
	var roomy: bool=ui.get_viewport_rect().size.y>=820.0
	var desk: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	desk.name="ProfileMatchDesk"
	desk.add_theme_constant_override("separation",10)
	parent.add_child(desk)
	var table := overview_panel(ui,desk,localized_text(ui,"Recent results","Последние матчи"),localized_text(ui,"PRO · official maps","ПРО · официальные карты") if pro else localized_text(ui,"FACEIT · recorded results","FACEIT · история результатов"))
	table.get_parent().get_parent().size_flags_stretch_ratio=1.35
	var timeline := overview_panel(ui,desk,localized_text(ui,"Rating history","Динамика рейтинга"),localized_text(ui,"Last 20 official maps","Последние 20 официальных карт") if pro else localized_text(ui,"Last 20 matches · recorded rating","Последние 20 матчей · записанный рейтинг"))
	if full_history: desk.move_child(timeline.get_parent().get_parent(),0)
	var trend: Array=[]
	for raw in history.slice(maxi(0,history.size()-20)):
		if raw is Dictionary and (raw.get("rating") is int or raw.get("rating") is float) and is_finite(float(raw["rating"])) and float(raw["rating"])>=0.0:
			trend.append(float(raw["rating"]))
	var chart := Graph.new()
	chart.name="OverviewRatingTrend"
	chart.configure("RATING_TREND",trend,PackedStringArray([localized_text(ui,"No rated matches yet","Пока нет матчей с рейтингом"),localized_text(ui,"Older → newer","Раньше → позже")]))
	chart.custom_minimum_size.y=(112 if roomy else 96) if not full_history else (150 if roomy else 110)
	timeline.add_child(chart)
	if pro and not trend.is_empty():
		var insight := HFlowContainer.new()
		insight.add_theme_constant_override("h_separation",12)
		timeline.add_child(insight)
		var peak: float=float(trend.max())
		var latest: float=float(trend[-1])
		label(ui,insight,localized_text(ui,"LATEST","ПОСЛЕДНИЙ")+"  %.2f"%latest,13,performance_tint(latest,true,[0.85,1.0,1.15,1.35]),true)
		label(ui,insight,localized_text(ui,"BEST IN WINDOW","ЛУЧШИЙ ЗА ПЕРИОД")+"  %.2f"%peak,13,performance_tint(peak,true,[0.85,1.0,1.15,1.35]),true)
		# The form strip follows the same chronological official maps as the chart.
		var form_line := HBoxContainer.new()
		form_line.add_theme_constant_override("separation",3)
		timeline.add_child(form_line)
		for raw in history.slice(maxi(0,history.size()-10)):
			var victory := bool(raw.get("won",false))
			var ink := GREEN if victory else RED
			var block := PanelContainer.new()
			block.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var block_skin := Layout.surface(Color("#102131").lerp(ink,0.12),ink.darkened(0.45),4)
			block_skin.set_content_margin_all(3)
			block.add_theme_stylebox_override("panel",block_skin)
			form_line.add_child(block)
			var mark := label(ui,block,localized_text(ui,"W","В") if victory else localized_text(ui,"L","П"),12,ink,true)
			mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			block.tooltip_text=str(raw.get("map","")).capitalize()+" · "+str(raw.get("score",""))
			mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var headers := HBoxContainer.new()
	headers.add_theme_constant_override("separation",6)
	var header_map := label(ui,headers,localized_text(ui,"MAP / OPPONENT","КАРТА / СОПЕРНИК") if pro else localized_text(ui,"MAP","КАРТА"),11,MUTED,true)
	header_map.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	overview_cell(ui,headers,localized_text(ui,"RESULT","ИТОГ"),60,MUTED)
	overview_cell(ui,headers,"K / D",68,MUTED)
	overview_cell(ui,headers,"RTG",46,MUTED)
	overview_cell(ui,headers,"",12,MUTED)
	var shown:=0
	var row_limit:=20 if full_history else (4 if roomy else 2)
	for i in range(history.size()-1,maxi(-1,history.size()-20-1),-1):
		if shown>=row_limit: break
		if not history[i] is Dictionary: continue
		var entry: Dictionary=history[i] if pro else MatchDetails.history_entry(ui,p,i)
		if not entry.has("map") or not (entry.has("kills") or entry.has("score") or entry.has("profile_match_id") or entry.has("prehistory_id")): continue
		if shown==0: table.add_child(headers)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",6)
		var map_name := str(entry.get("map","—"))
		var thumb := TextureRect.new()
		thumb.texture=Art.map_art(map_name)
		thumb.custom_minimum_size=Vector2(60,34) if pro else Vector2(48,24)
		thumb.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(thumb)
		var names := VBoxContainer.new()
		names.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		names.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		names.add_theme_constant_override("separation",1)
		row.add_child(names)
		var name_label := label(ui,names,map_name.capitalize(),14,WHITE,true)
		name_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if pro:
			var official: Dictionary=entry["official_map"]
			var opponent := str(entry["opponent"])
			var detail_row := HBoxContainer.new()
			detail_row.add_theme_constant_override("separation",4)
			names.add_child(detail_row)
			detail_row.add_child(Art.view(Art.logo(opponent),Vector2(15,15)))
			var sub := label(ui,detail_row,club_name(str(entry["team"]))+" vs "+club_name(opponent),11,MUTED)
			sub.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			sub.autowrap_mode=TextServer.AUTOWRAP_OFF
			sub.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			if full_history:
				var event_label := label(ui,names,MatchCalendar.date_text(int(official["day"]))+" · "+str(official["event"]),11,CYAN)
				event_label.autowrap_mode=TextServer.AUTOWRAP_OFF
				event_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			name_label.tooltip_text=str(official["event"])+" · "+club_name(str(entry["team"]))+" vs "+club_name(opponent)
		else:
			MatchTimeFinish.match_time(names,entry,ui.ui_language=="ru")
		var result_color:=Editorial.outcome(entry)
		var outcome:=str(entry.get("score","—"))
		if outcome=="—" and entry.has("won"): outcome=localized_text(ui,"Win","Победа") if bool(entry["won"]) else localized_text(ui,"Loss","Поражение")
		overview_cell(ui,row,outcome,60,result_color,true)
		overview_cell(ui,row,"%s / %s"%[str(entry.get("kills","—")),str(entry.get("deaths","—"))],68,WHITE)
		var rating: Variant=entry.get("rating")
		var valid_rating: bool=(rating is int or rating is float) and is_finite(float(rating)) and float(rating)>=0.0
		overview_cell(ui,row,"%.2f"%float(rating) if valid_rating else "—",46,performance_tint(float(rating) if valid_rating else 0.0,valid_rating,[0.85,1.0,1.15,1.35]),true)
		if pro: _wrap_official(ui,table,row,entry,i,str(p.get("id","")))
		else: MatchDetails.wrap(ui,table,row,p,entry,i,60.0)
		var button:=table.get_child(-1) as Button
		button.name="ProfileOverviewMatch%d"%i
		button.custom_minimum_size.y=maxf(button.custom_minimum_size.y,(62 if full_history else 46) if pro else 50)
		if pro:
			button.tooltip_text=str(entry["official_map"]["event"])+" · "+club_name(str(entry["team"]))+" vs "+club_name(str(entry["opponent"]))
		button.add_theme_stylebox_override("normal",Editorial.row_skin(result_color,shown))
		button.add_theme_stylebox_override("hover",Editorial.row_skin(result_color,shown,true))
		shown+=1
	if shown==0:
		headers.free()
		var empty := label(ui,table,localized_text(ui,"No official maps recorded yet.","Официальных карт пока нет.") if pro else localized_text(ui,"No matches recorded yet.","В истории пока нет матчей."),14,WHITE,true)
		empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label(ui,table,localized_text(ui,"Results appear after an official match.","Результаты появятся после официального матча.") if pro else localized_text(ui,"Results will appear after the first recorded game.","Результаты появятся после первой записанной игры."),12,MUTED)
	if pro and not full_history and str(ui.profile_tab)=="ATTRIBUTES" and shown>0:
		var more: Button=ui._button(localized_text(ui,"Match history  ›","История ПРО-матчей  ›"),_open_pro_history.bind(parent),false)
		more.name="ProfileOpenProHistory"
		style_profile_nav(more,false)
		table.add_child(more)
	if not pro and str(ui.profile_tab)!="FACEIT":
		var all_matches: Button=ui._button(localized_text(ui,"Open statistics  ›","Открыть статистику  ›"),Callable(ui,"_set_profile_tab").bind("FACEIT"),false)
		all_matches.name="ProfileOverviewStatistics"
		all_matches.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		all_matches.custom_minimum_size.y=28
		Layout.fit_flow_button(all_matches)
		table.add_child(all_matches)

static func _role_card(ui,meta: Control,p: Dictionary,ru: bool,coach: bool) -> void:
	var role_key:=str(p.get("preferred_role","")).to_upper()
	if not RoleChoice.ROLES.has(role_key): role_key="RIFLER"
	var role_tint: Color=CYAN if coach else RoleChoice.ink(role_key)
	var role_box:=_profile_meta_card(ui,meta,localized_text(ui,"ROLE","РОЛЬ"),role_tint)
	(role_box.get_parent() as PanelContainer).name="ProfileRoleMeta"
	if coach:
		label(ui,role_box,"Тренер",18,CYAN,true)
		return
	var role_button:=Button.new()
	role_button.name="ProfileRoleButton"
	role_button.text=_profile_role_glyph(role_key)+"  "+RoleChoice.title(role_key,ru)+"   ▾"
	role_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	role_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	role_button.custom_minimum_size.y=42
	role_button.toggle_mode=true
	role_button.focus_mode=Control.FOCUS_ALL
	role_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	role_button.tooltip_text=RoleChoice.description(role_key,ru)
	role_button.add_theme_font_size_override("font_size",15)
	role_button.add_theme_color_override("font_color",WHITE)
	role_button.add_theme_color_override("font_hover_color",role_tint)
	role_button.add_theme_color_override("font_pressed_color",role_tint)
	var role_skin:=Layout.surface(Color("#172431"),Color(role_tint.r,role_tint.g,role_tint.b,0.58),8)
	role_skin.set_border_width_all(1)
	role_skin.border_width_left=3
	role_skin.content_margin_left=12
	role_skin.content_margin_right=12
	role_skin.content_margin_top=7
	role_skin.content_margin_bottom=7
	role_button.add_theme_stylebox_override("normal",role_skin)
	role_button.add_theme_stylebox_override("hover",Layout.surface(Color("#203343"),role_tint,8))
	role_button.add_theme_stylebox_override("pressed",Layout.surface(Color(role_tint.r,role_tint.g,role_tint.b,0.16),role_tint,8))
	role_button.add_theme_stylebox_override("focus",Layout.surface(Color("#203343"),role_tint,8))
	role_box.add_child(role_button)
	var role_detail:=_profile_role_details(ui,p,role_key)
	role_box.add_child(role_detail)
	role_button.pressed.connect(func() -> void:
		role_detail.visible=role_button.button_pressed
		role_button.text=_profile_role_glyph(role_key)+"  "+RoleChoice.title(role_key,ru)+("   ▴" if role_detail.visible else "   ▾")
		role_button.tooltip_text=localized_text(ui,"Hide role profile","Скрыть профиль роли") if role_detail.visible else RoleChoice.description(role_key,ru)
	)

static func hero(ui, parent: Control, p: Dictionary, recent: Dictionary, development: Dictionary, rank: int, recorded_maps: Variant=null) -> void:
	var id := str(p["id"])
	var staff_tag:=preload("res://scripts/club_staff.gd").coach_tag(p)
	var tag := club_tag(ui.career,p) if staff_tag.is_empty() else staff_tag
	var condition := Form.ensure(p)
	var pro: bool=not ui.faceit_workspace
	var played: Array=(recorded_maps if recorded_maps is Array else official_maps(ui,p)) if pro else []
	if pro: recent=official_recent(played)
	var panel: VBoxContainer = ui._card(parent,"","",0)
	panel.name = "ProfileIdentity"
	var identity_frame := panel.get_parent().get_parent() as PanelContainer
	var skin := Layout.surface(Color("#102131"),Color("#397582"),10)
	skin.border_width_top=1
	skin.border_width_left=3
	identity_frame.add_theme_stylebox_override("panel",skin)
	# A single subtle backdrop, not a collection of decorative cards.
	var gradient := Gradient.new()
	gradient.colors=PackedColorArray([Color("#153f49"),Color("#162b41"),Color("#101e30")])
	gradient.offsets=PackedFloat32Array([0.0,0.42,1.0])
	var backdrop := GradientTexture2D.new()
	backdrop.gradient=gradient
	backdrop.width=256
	backdrop.height=2
	var wash := TextureRect.new()
	wash.name="ProfileHeroBackdrop"
	wash.texture=backdrop
	wash.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	wash.stretch_mode=TextureRect.STRETCH_SCALE
	wash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	identity_frame.add_child(wash)
	identity_frame.move_child(wash,0)
	var padding := panel.get_parent() as MarginContainer
	for edge in ["left","right","top","bottom"]: padding.add_theme_constant_override("margin_"+edge,12 if edge in ["left","right"] else 7)
	panel.add_theme_constant_override("separation",8)
	var wide: bool = ui.page_scroll.size.x>=820.0 and str(ui.profile_tab)!="CAREER" and not p.has("retired_day")
	var full_profile := str(ui.profile_tab) in ["ATTRIBUTES","FACEIT","SOCIAL"]
	var three: bool = wide and full_profile and ui.page_scroll.size.x>=1120.0
	var summary: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	summary.add_theme_constant_override("separation",16 if wide else 10)
	panel.add_child(summary)
	var identity_column := VBoxContainer.new()
	identity_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity_column.size_flags_stretch_ratio=1.2 if three else 0.95
	identity_column.add_theme_constant_override("separation",6)
	summary.add_child(identity_column)
	section_heading(ui,identity_column,localized_text(ui,"PLAYER PROFILE","ПРОФИЛЬ ИГРОКА") if staff_tag.is_empty() else "ПРОФИЛЬ ТРЕНЕРА")
	profile_rule(summary,wide)
	var performance := VBoxContainer.new()
	performance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	performance.size_flags_stretch_ratio=1.0 if three else 1.15
	performance.add_theme_constant_override("separation",6 if ui.get_viewport_rect().size.y>=820.0 else 3)
	summary.add_child(performance)
	section_heading(ui,performance,localized_text(ui,"PRO SCENE","ПРО-СЦЕНА") if pro else "FACEIT")
	var identity := HBoxContainer.new()
	var portrait_size := 120.0 if three else (104.0 if wide else 96.0)
	identity.add_theme_constant_override("separation",14)
	identity_column.add_child(identity)
	if id == "you":
		identity.add_child(Portraits.avatar_button(ui,Vector2(portrait_size,portrait_size),Art.account_avatar(ui.career,id)))
	else:
		identity.add_child(Art.view(Art.account_avatar(ui.career,id),Vector2(portrait_size,portrait_size)))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation",3)
	identity.add_child(details)
	var nickname := ProfileName.add(ui,details,p,str(p["name"]),34 if ui.get_viewport_rect().size.y>=820.0 else 29,WHITE,185.0,"ProfileNickname",not pro)
	emphasize(nickname)
	var audience := Audience.caption(id,ui.ui_language=="ru")
	if not audience.is_empty():
		var audience_label := label(ui,details,audience,13,Audience.tint(id),true)
		audience_label.name="ProfileStreamerAudience"
		audience_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		audience_label.tooltip_text=Audience.tooltip(id,ui.ui_language=="ru")

	var identity_meta := HFlowContainer.new()
	identity_meta.add_theme_constant_override("h_separation",7)
	identity_meta.add_theme_constant_override("v_separation",3)
	details.add_child(identity_meta)
	if Special.is_identity(id):
		var signature := label(ui,identity_meta,"♛ "+Special.profile_status(p,int(ui.career.get("day",1)),ui.ui_language),12,GOLD,true)
		signature.name="EvilArthasStatus"
	if p.has("debut_day") and not bool(p.get("is_alias",false)):
		var debut := Attributes.Dates.date(int(p["debut_day"]))
		label(ui,details,"%s %02d.%02d.%04d"%[localized_text(ui,"DEBUT","ДЕБЮТ"),int(debut["day"]),int(debut["month"]),int(debut["year"])],12,MUTED)
		if p.has("generation_v2"):
			var direction := Attributes.GenerationBlueprint.career_direction(p["generation_v2"])
			var ambition := localized_text(ui,"PRO CAREER","ПРО-КАРЬЕРА") if direction=="COMPETITIVE" else (localized_text(ui,"HOBBY","ХОББИ") if direction=="CASUAL" else localized_text(ui,"BALANCED","БАЛАНС"))
			label(ui,details,localized_text(ui,"GOAL","ЦЕЛЬ")+": "+ambition,12,MUTED)
	var style := PerformanceModel.playing_style(development,str(p["preferred_role"]))
	var style_text := label(ui,details,PerformanceModel.style_label(style,ui.ui_language=="ru") if staff_tag.is_empty() else "Тренер · "+club_name(tag),13,MUTED,true)
	style_text.name = "ProfilePlayingStyle"
	style_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# One responsive metadata strip keeps club, age and role together.
	var meta:=GridContainer.new()
	meta.name="ProfileMetaStrip"
	var meta_width: float=ui.page_scroll.size.x
	meta.columns=3 if meta_width>=1050.0 else (2 if meta_width>=620.0 else 1)
	meta.add_theme_constant_override("h_separation",8)
	meta.add_theme_constant_override("v_separation",8)
	panel.add_child(meta)

	var ru: bool=str(ui.ui_language)=="ru"
	var team_box:=_profile_meta_card(ui,meta,localized_text(ui,"TEAM","КОМАНДА"),Color("#b69aff"))
	(team_box.get_parent() as PanelContainer).name="ProfileTeamMeta"
	var team_row:=HBoxContainer.new()
	team_row.add_theme_constant_override("separation",8)
	team_row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	team_box.add_child(team_row)
	if not tag.is_empty():
		var team_tint: Color=TeamBackdrops.accent(tag)
		var crest:=PanelContainer.new()
		crest.name="ProfileTeamEmblem"
		crest.custom_minimum_size=Vector2(54,54)
		crest.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var crest_skin:=Layout.surface(Color("#101a28").lerp(team_tint,0.10),Color(team_tint.r,team_tint.g,team_tint.b,0.78),9)
		crest_skin.set_border_width_all(1)
		crest_skin.border_width_top=2
		crest_skin.border_width_bottom=3
		crest_skin.content_margin_left=4
		crest_skin.content_margin_right=4
		crest_skin.content_margin_top=4
		crest_skin.content_margin_bottom=4
		crest.add_theme_stylebox_override("panel",crest_skin)
		var crest_center:=CenterContainer.new()
		crest.add_child(crest_center)
		crest_center.add_child(Art.view(Art.logo(tag),Vector2(42,42)))
		crest.tooltip_text=club_name(tag)
		team_row.add_child(crest)
		var team_identity:=VBoxContainer.new()
		team_identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		team_identity.add_theme_constant_override("separation",2)
		team_row.add_child(team_identity)
		var team_link: Button=ui._button(club_name(tag)+"  ↗",Callable(ui,"_open_club_page").bind(tag),false)
		team_link.name="ProfileTeamLink"
		team_link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		team_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		team_link.custom_minimum_size.y=38
		team_link.add_theme_font_size_override("font_size",15)
		team_link.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		team_link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.room_open or ui.role_selecting or ui.dm_waiting
		team_link.tooltip_text=localized_text(ui,"Open club profile","Открыть страницу команды")+" · "+club_name(tag)
		TeamBackdrops.button(team_link,tag)
		team_link.add_theme_color_override("font_hover_color",team_tint)
		team_identity.add_child(team_link)
		var club_tag_label:=label(ui,team_identity,localized_text(ui,"OFFICIAL CLUB","ОФИЦИАЛЬНАЯ КОМАНДА"),10,team_tint,true)
		club_tag_label.name="ProfileTeamTag"
		club_tag_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		var fallback:=localized_text(ui,"FACEIT ACCOUNT","АККАУНТ FACEIT") if bool(p.get("is_alias",false)) else localized_text(ui,"FREE AGENT","СВОБОДНЫЙ АГЕНТ")
		if Athlete.is_athlete(p): fallback=localized_text(ui,"NO CLUB","БЕЗ КОМАНДЫ")
		label(ui,team_row,fallback,16,MUTED,true)

	var age_box:=_profile_meta_card(ui,meta,localized_text(ui,"AGE","ВОЗРАСТ"),CYAN)
	(age_box.get_parent() as PanelContainer).name="ProfileAgeMeta"
	var age_years:=AgeUI.years(p,int(ui.career.get("day",1)))
	var current_age: String=""
	if age_years>=0:
		current_age=AgeUI.caption(p,int(ui.career.get("day",1)),ui.ui_language) if ru else (("≈" if AgeUI.approximate(p) else "")+str(age_years)+" years")
	var age_value:=label(ui,age_box,current_age if not current_age.is_empty() else "—",23,CYAN,true)
	age_value.name="ProfileAgeValue"
	if not current_age.is_empty(): age_value.tooltip_text=localized_text(ui,"Age on the current in-game date: "+current_age,"Возраст на текущую игровую дату: "+current_age)
	label(ui,age_box,localized_text(ui,"CURRENT IN-GAME AGE","ТЕКУЩИЙ ИГРОВОЙ ВОЗРАСТ"),10,MUTED)

	_role_card(ui,meta,p,ru,not staff_tag.is_empty())
	_own_ovr(ui,details,p,development)
	if not bool(p.get("is_alias",false)):
		var pro_level := Attributes.ProGame.level(development)
		var pro_status:=Attributes.ProGame.label(pro_level,ui.ui_language=="ru")
		var pro_tint:=MUTED if pro_level<=0.05 else color(pro_level)
		var pro_text:="%s %.1f / 99"%[localized_text(ui,"PRO PLAY","ПРО-ИГРА"),pro_level]
		if pro_level<=0.05:
			pro_text+="  ·  "+pro_status
		var pro_label := label(ui,details,pro_text,13,pro_tint,true)
		pro_label.name="ProfileProGameLevel"
		pro_label.tooltip_text=pro_status
	var birth := AgeUI.birth_text(p,int(ui.career.get("day",1)))
	if not birth.is_empty():
		label(ui,details,localized_text(ui,"Born: ","Дата рождения: ")+birth,11,MUTED)
	if pro and played.is_empty():
		if staff_tag.is_empty():
			CharacterLinks.empty_pro(ui,performance,tag,p.has("retired_day"))
		else:
			label(ui,performance,"Тренерский штаб · "+club_name(tag),17,CYAN,true)
	else:
		var rating_row := HBoxContainer.new()
		rating_row.add_theme_constant_override("separation",8)
		performance.add_child(rating_row)
		var headline := ("%.2f RTG"%float(recent["rating"]) if int(recent["count"])>0 else "— RTG") if pro else "%d ELO"%int(p["elo"])
		var elo_label := label(ui,rating_row,headline,40 if ui.get_viewport_rect().size.y>=820.0 else 32,performance_tint(float(recent["rating"]),int(recent["count"])>0,[0.85,1.0,1.15,1.35]) if pro else Color("#edb17b"),true)
		emphasize(elo_label)
		elo_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var right := VBoxContainer.new()
		right.custom_minimum_size.x = 112
		rating_row.add_child(right)
		var career_status:=Rules.professional_label(ui.career,str(p.get("id","")))
		var pro_member:=career_status.ends_with("PRO")
		var rank_text := localized_text(ui,"IN ARCHIVE","В АРХИВЕ") if pro else ("%s · EU %s"%["LVL %d"%LevelBadge.level(int(p["elo"])),"#%d"%rank if rank>0 else "—"] if pro_member else "%s · EU %s"%[Rules.label(int(p["elo"])),"#%d"%rank if rank>0 else "—"])
		var rank_label := label(ui,right,rank_text,12 if pro else 14,WHITE,true)
		rank_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		if not pro:
			rank_label.tooltip_text=LevelBadge.description(int(p["elo"]),ru,rank)
		rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label(ui,right,"%s %d" % [localized_text(ui,"MAPS","КАРТЫ") if pro else localized_text(ui,"MATCHES","МАТЧИ"),played.size() if pro else int(p["matches"])],11,MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		profile_rule(performance)
		section_heading(ui,performance,(localized_text(ui,"LAST OFFICIAL MAPS","ПОСЛЕДНИЕ ПРО-КАРТЫ") if pro else localized_text(ui,"LAST MATCHES","ПОСЛЕДНИЕ МАТЧИ"))+" · "+str(int(recent["count"])))
		var stats := GridContainer.new()
		stats.name = "ProfilePerformanceMetrics"
		stats.columns = 2 if three or not wide or ui.page_scroll.size.x<1050.0 else 4
		stats.add_theme_constant_override("h_separation",12)
		stats.add_theme_constant_override("v_separation",5 if ui.get_viewport_rect().size.y>=820.0 else 2)
		performance.add_child(stats)
		if pro:
			var recent_wins := 0
			for entry in played.slice(0,20): recent_wins+=int(ProStats.player_won(entry))
			profile_stat(ui,stats,localized_text(ui,"WINS / LOSSES","ПОБЕДЫ / ПОРАЖЕНИЯ"),"%d / %d"%[recent_wins,int(recent["count"])-recent_wins] if int(recent["count"])>0 else "—",performance_tint(float(recent["winrate"]),int(recent["count"])>0,[35.0,45.0,55.0,65.0]))
		else:
			profile_stat(ui,stats,localized_text(ui,"RATING","РЕЙТИНГ"),"%.2f" % float(recent["rating"]) if float(recent["rating"])>=0 else "—",performance_tint(float(recent["rating"]),float(recent["rating"])>=0 and int(recent["count"])>0,[0.85,1.0,1.15,1.35]))
		profile_stat(ui,stats,"K/D","%.2f" % float(recent["kd"]) if int(recent["count"])>0 else "—",performance_tint(float(recent["kd"]),int(recent["count"])>0,[0.75,0.95,1.15,1.5]))
		profile_stat(ui,stats,"ADR","%.1f" % float(recent["adr"]) if float(recent["adr"])>=0 else "—",performance_tint(float(recent["adr"]),float(recent["adr"])>=0 and int(recent["count"])>0,[55.0,70.0,85.0,105.0]))
		profile_stat(ui,stats,localized_text(ui,"WIN RATE","ПОБЕДЫ, %"),"%.0f%%" % float(recent["winrate"]) if int(recent["count"])>0 else "—",performance_tint(float(recent["winrate"]),int(recent["count"])>0,[35.0,45.0,55.0,65.0]))
	var condition_panel := performance
	if three:
		profile_rule(summary,true)
		condition_panel=VBoxContainer.new()
		condition_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		condition_panel.size_flags_stretch_ratio=1.08
		condition_panel.add_theme_constant_override("separation",7)
		summary.add_child(condition_panel)
	else:
		profile_rule(performance)
	section_heading(ui,condition_panel,localized_text(ui,"PLAYER CONDITION","СОСТОЯНИЕ ИГРОКА"))
	var freshness := Form.freshness(condition)
	var conditions := [[localized_text(ui,"FORM","ФОРМА"),float(condition["form"]),color(float(condition["form"]))],[localized_text(ui,"FRESHNESS","СВЕЖЕСТЬ"),freshness,color(freshness)],[localized_text(ui,"CONFIDENCE","УВЕРЕННОСТЬ"),float(condition["confidence"]),color(float(condition["confidence"]))]]
	# Real condition values are more useful than oversized dials on a
	# pre-debut profile. Short viewports also benefit from horizontal meters.
	if pro and (played.is_empty() or ui.get_viewport_rect().size.y<820.0):
		var meters := VBoxContainer.new()
		meters.name="ProfileConditionCompact"
		meters.add_theme_constant_override("separation",5)
		condition_panel.add_child(meters)
		for item in conditions:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation",6)
			meters.add_child(line)
			var heading := label(ui,line,str(item[0]),12,MUTED,true)
			heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var value := label(ui,line,"%.0f%%"%float(item[1]),13,item[2],true)
			value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			var meter: ProgressBar=ui._progress(clampf(float(item[1]),0.0,100.0),item[2])
			meter.custom_minimum_size=Vector2(0,6)
			meter.show_percentage=false
			meters.add_child(meter)
	else:
		var gauges := HBoxContainer.new()
		gauges.name="ProfileConditionDials"
		gauges.add_theme_constant_override("separation",5)
		condition_panel.add_child(gauges)
		for item in conditions:
			var gauge := Graph.new()
			gauge.configure("GAUGE",[item[1]],PackedStringArray([str(item[0])]),item[2])
			gauges.add_child(gauge)
	var note := label(ui,condition_panel,localized_text(ui,"Sleep restores freshness.","Сон восстанавливает свежесть."),11,MUTED)
	note.tooltip_text=localized_text(ui,"Freshness = 100 − fatigue.","Свежесть = 100 − усталость.")
	# A separate full-width rail avoids squeezing the rating and portrait columns.
	profile_rule(panel)
	CharacterLinks.faceit_button(ui,panel,p)

	if str(ui.profile_tab) in ["ATTRIBUTES","FACEIT"] and not p.has("retired_day"):
		match_desk(ui,parent,p,played)

# The biography is a separate, compact, responsive card. Keep live stats and
# the lifetime chronicle independent of this static background information.
static func biography_content(ui, panel: VBoxContainer, p: Dictionary) -> void:
	var biography := Bio.describe(p,str(ui.ui_language))
	var kind := str(biography.get("kind","PRIVATE"))
	panel.name = "PlayerBiographyCard"
	panel.set_meta("biography_id",str(p.get("id","")))
	panel.set_meta("biography_kind",kind)
	var heading := HFlowContainer.new()
	heading.add_theme_constant_override("h_separation",8)
	panel.add_child(heading)
	label(ui,heading,localized_text(ui,"ABOUT PLAYER","ОБ ИГРОКЕ"),15,WHITE,true)
	var category := ""
	match kind:
		"VERIFIED": category = localized_text(ui,"Real biography","Реальная биография")
		"REFERENCE": category = localized_text(ui,"Reference / game profile","Справка / игровой образ")
		"FICTION": category = localized_text(ui,"Game lore","Игровая история")
		"PLAYER": category = localized_text(ui,"Your career","Твоя карьера")
		_: category = localized_text(ui,"Private","Не раскрыта")
	var tag := label(ui,heading,category,11,MUTED)
	tag.name = "BiographyKind"
	var body := label(ui,panel,str(biography.get("text","")),14,WHITE)
	body.name = "PlayerBiography"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 0
	# Biography is read continuously; the enclosing profile page scrolls naturally.
	var source := str(biography.get("source",""))
	if not source.is_empty() and kind in ["VERIFIED","REFERENCE"]:
		var link := LinkButton.new()
		link.name = "BiographySource"
		link.text = localized_text(ui,"Source ↗","Источник ↗")
		link.tooltip_text = source
		link.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		link.add_theme_font_size_override("font_size",12)
		link.add_theme_color_override("font_color",CYAN)
		# Only open explicit HTTPS URLs from the curated local catalogue.
		if source.begins_with("https://"):
			link.pressed.connect(func(): OS.shell_open(source))
			panel.add_child(link)

static func biography(ui, parent: Control, p: Dictionary) -> void:
	if p.is_empty() or bool(p.get("is_alias",false)) or str(p.get("id","")).begins_with("npc_alt_"):
		return
	var panel: VBoxContainer = ui._card(parent,"","",0)
	biography_content(ui,panel,p)

static func attributes(ui, parent: Control, development: Dictionary, p: Dictionary) -> void:
	var panel: VBoxContainer = ui._card(parent,localized_text(ui,"ATTRIBUTES","ХАРАКТЕРИСТИКИ"),localized_text(ui,"REAL SKILL / 0–100","РЕАЛЬНЫЕ НАВЫКИ / 0–100"),0)
	panel.name = "ProfileAttributes"
	ProfileHUD.shell(ui,panel,Color("#405d68"),Color("#15191f"),10)
	var table := GridContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.columns = 2 if ui.page_scroll.size.x>=800.0 else 1
	table.add_theme_constant_override("h_separation",16)
	panel.add_child(table)
	for group in [Attributes.MECHANICS,Attributes.MENTAL]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation",5)
		table.add_child(col)
		label(ui,col,localized_text(ui,"MECHANICS","МЕХАНИКА") if group==Attributes.MECHANICS else localized_text(ui,"GAME IQ","ИГРОВОЙ ИНТЕЛЛЕКТ"),12,CYAN,true)
		for key in group:
			var cell:=ProfileHUD.panel(ui,col)
			ProfileHUD.shell(ui,cell,Color("#39434e"),Color("#1b222a"),6)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation",6)
			cell.add_child(row)
			var value := float(development["attributes"][key])
			var skill_names_ru := {"aim":"Аим","reaction":"Реакция","spray":"Контроль спрея","movement":"Передвижение","crosshair":"Положение прицела","game_sense":"Чувство игры","positioning":"Позиционирование","utility":"Гранаты","communication":"Коммуникация","clutch":"Клатчи"}
			var skill_label := label(ui,row,localized_text(ui,str(Attributes.LABELS.get(key,key)),str(skill_names_ru.get(key,key))),12,MUTED)
			skill_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			skill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			Layout.readable_label(skill_label)
			var meter: ProgressBar = ui._progress(value,color(value))
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			meter.custom_minimum_size.x = 50
			meter.custom_minimum_size.y = 7
			row.add_child(meter)
			var number := label(ui,row,"%.1f" % value,14,color(value),true)
			number.autowrap_mode = TextServer.AUTOWRAP_OFF
			number.custom_minimum_size.x = 52
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var potential := Attributes.peak_capacity(development)
	label(ui,panel,"%s %.1f  ·  %s %.1f" % [localized_text(ui,"POTENTIAL","ПОТЕНЦИАЛ"),potential,localized_text(ui,"CONSISTENCY","СТАБИЛЬНОСТЬ"),float(development["consistency"])],13,WHITE,true)
	var bar: ProgressBar = ui._progress(potential,GOLD)
	bar.custom_minimum_size.y = 5
	panel.add_child(bar)
	label(ui,panel,"%s %d  ·  %s %.1f" % [localized_text(ui,"PEAK AGE","ВОЗРАСТ ПИКА"),int(development["peak_age"]),localized_text(ui,"PEAK OVR","ПИК OVR"),float(development["peak_ovr"])],12,MUTED)
	var stars := ""
	for i in range(5):
		stars += "★" if i < clampi(roundi(potential/20.0),0,5) else "☆"
	label(ui,panel,stars+"  "+localized_text(ui,"POTENTIAL","ПОТЕНЦИАЛ"),16,GOLD,true)

static func role_radar(ui, parent: Control, p: Dictionary) -> void:
	var role_panel: VBoxContainer = ui._card(parent,localized_text(ui,"ROLE PROFILE","ПРОФИЛЬ РОЛЕЙ"),localized_text(ui,"ROLE MASTERY / 0–100","ВЛАДЕНИЕ РОЛЯМИ / 0–100"),0)
	var radar := Graph.new()
	var values: Array = []
	for role in Roles.ROLES:
		values.append(Roles.skill(p,role))
	radar.configure("RADAR",values,PackedStringArray(Roles.ROLES))
	role_panel.add_child(radar)
	var row := HFlowContainer.new()
	role_panel.add_child(row)
	for role in Roles.ROLES:
		label(ui,row,"%s %.0f" % [role,Roles.skill(p,role)],12,color(Roles.skill(p,role)),true)

static func history(ui, parent: Control, p: Dictionary, recorded_maps: Variant=null) -> void:
	var history_rows: Array = p.get("history",[]) if ui.faceit_workspace else official_history(recorded_maps if recorded_maps is Array else official_maps(ui,p))
	if not ui.faceit_workspace and history_rows.is_empty():
		if not bool(p.get("is_alias",false)) and not str(p.get("id","")).begins_with("npc_alt_"):
			CharacterLinks.empty_pro(ui,parent,club_tag(ui.career,p),p.has("retired_day"))
		return
	var panel: VBoxContainer = ui._card(parent,localized_text(ui,"MATCH RATING TREND","ДИНАМИКА РЕЙТИНГА"),localized_text(ui,"LAST 20 MATCHES WITH RATING","ПОСЛЕДНИЕ 20 МАТЧЕЙ С РЕЙТИНГОМ"),0)
	panel.name = "ProfileHistory"
	var values: Array = []
	for entry in history_rows.slice(maxi(0,history_rows.size()-20)):
		if entry is Dictionary and (entry.get("rating") is float or entry.get("rating") is int) and float(entry["rating"])>=0:
			values.append(float(entry["rating"]))
	var chart := Graph.new()
	chart.name = "RatingTrend"
	chart.configure("TREND",values,PackedStringArray([localized_text(ui,"NO RATED MATCHES YET","ПОКА НЕТ МАТЧЕЙ С РЕЙТИНГОМ"),localized_text(ui,"OLDER → NEWER","РАНЬШЕ → ПОЗЖЕ")]))
	panel.add_child(chart)

# Knowing a profile to 100% unlocks the Scout HUD's displayed skill
# estimates, not the underlying overall rating in public profile pages.
static func _own_ovr(ui,parent: Control,p: Dictionary,development: Dictionary) -> void:
	if str(p.get("id",""))!="you": return
	var ovr:=Attributes.overall(development)
	var rating_label:=label(ui,parent,"%.1f OVR" % ovr,27,color(ovr),true)
	rating_label.name="ProfileOwnOvr"
	emphasize(rating_label)

static func _comparison_elo(p: Dictionary) -> int:
	if bool(p.get("faceit_no_account",false)): return -1
	var value: Variant=p.get("elo")
	if value is int or (value is float and is_finite(value)):
		return int(value) if int(value)>=100 else -1
	return -1

static func _comparison_order(a: Dictionary,b: Dictionary) -> bool:
	var a_elo:=_comparison_elo(a)
	var b_elo:=_comparison_elo(b)
	if a_elo!=b_elo: return a_elo>b_elo
	return str(a.get("id",""))<str(b.get("id",""))

static func compare(ui, parent: Control, p: Dictionary, ladder: Array, rank: int, row_context: Dictionary = {}) -> void:
	var tag := club_tag(ui.career,p)
	var teammates: Array = []
	var same_team := false
	if not tag.is_empty():
		for candidate in ladder:
			if not bool(candidate.get("is_alias",false)) and club_tag(ui.career,candidate)==tag:
				teammates.append(candidate)
		same_team = teammates.size() > 1
	var candidates: Array = []
	if same_team:
		teammates.sort_custom(_comparison_order)
		for candidate in teammates:
			if candidate["id"]!=p["id"] and candidates.size()<4:
				candidates.append(candidate)
	else:
		var center := maxi(0,rank-1)
		for offset in range(1,8):
			for i in [center-offset,center+offset]:
				if i>=0 and i<ladder.size() and ladder[i]["id"]!=p["id"] and candidates.size()<4:
					candidates.append(ladder[i])
	candidates.append(p)
	candidates.sort_custom(_comparison_order)
	var panel: VBoxContainer = ui._card(parent,localized_text(ui,"PLAYER COMPARISON","СРАВНЕНИЕ ИГРОКОВ"),localized_text(ui,"CLUB / FACEIT ELO","КЛУБ / FACEIT ELO") if same_team else localized_text(ui,"NEARBY FACEIT RANKS / ELO","СОСЕДИ ПО РЕЙТИНГУ FACEIT / ELO"),0)
	panel.name = "ProfileComparison"
	for candidate in candidates:
		var selected: bool = candidate["id"]==p["id"]
		var elo:=_comparison_elo(candidate)
		var row := HBoxContainer.new()
		panel.add_child(row)
		var button: Button = ui._profile_button(str(candidate["id"]),str(candidate["name"]),22,0,"",false,row_context)
		ClubBadge.attach_current(ui,button,str(candidate["id"]),true,ClubBadge.INLINE_SIZE,row_context)
		button.custom_minimum_size.x = 90
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = selected
		row.add_child(button)
		var summary: String="%d ELO"%elo if elo>=0 else "—"
		var ink: Color=(GREEN if selected else WHITE) if elo>=0 else MUTED
		var number:=label(ui,row,summary,13,ink,true)
		number.name="ProfileComparisonElo"
		number.tooltip_text=localized_text(ui,"Public FACEIT account rating","Публичный рейтинг аккаунта FACEIT") if elo>=0 else localized_text(ui,"Rating unavailable","Рейтинг недоступен")
		number.mouse_filter=Control.MOUSE_FILTER_PASS
		number.custom_minimum_size.x=65
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

static func career(ui, parent: Control, p: Dictionary) -> void:
	var id := str(p["id"])
	var tag := club_tag(ui.career,p)
	var deal: Dictionary = {}
	if id=="you":
		deal = ui.career.get("pro_career",{}).get("contract",{})
	elif not tag.is_empty() and not bool(p.get("is_alias",false)):
		for entry in ui.career.get("club_market",{}).get("clubs",{}).get(tag,{}).get("roster",[]):
			if entry is Dictionary and str(entry.get("id",""))==id:
				deal = entry
				break
	var panel:=ProfileHUD.panel(ui,parent,localized_text(ui,"CONTRACT STATUS","КОНТРАКТ"),Color("#a34c25"))
	panel.name="ProfileContractHud"
	var staff_tag:=preload("res://scripts/club_staff.gd").coach_tag(p)
	if not staff_tag.is_empty():
		label(ui,panel,"Тренер · "+club_name(staff_tag),17,CYAN,true)
	elif tag.is_empty():
		label(ui,panel,localized_text(ui,"No public club contract.","Нет публичного клубного контракта."),14,MUTED)
	else:
		var identity:=HBoxContainer.new()
		panel.add_child(identity)
		identity.add_child(Art.view(Art.logo(tag),Vector2(48,48)))
		var club_label:=label(ui,identity,club_name(tag),19,ProfileHUD.WHITE,true)
		club_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		club_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if deal.is_empty():
			label(ui,panel,localized_text(ui,"Contract details not available.","Детали контракта недоступны."),13,MUTED)
		else:
			if deal.has("daily"):
				label(ui,panel,"%s $%d" % [localized_text(ui,"WEEKLY SALARY","ЗАРПЛАТА В НЕДЕЛЮ"),int(deal["daily"])*7],16,GREEN,true)
			if deal.has("end"):
				label(ui,panel,"%s %d" % [localized_text(ui,"CONTRACT END DAY","КОНТРАКТ ДО ДНЯ"),int(deal["end"])],13,WHITE)
			if deal.has("buyout"):
				label(ui,panel,"%s $%d" % [localized_text(ui,"BUYOUT","ВЫКУП"),int(deal["buyout"])],13,WHITE)
			if id=="you":
				label(ui,panel,localized_text(ui,"RESERVE","ЗАПАСНОЙ") if int(ui.career.get("pro_career",{}).get("bench_since",0))>0 else localized_text(ui,"STARTER","ОСНОВНОЙ СОСТАВ"),13,GREEN,true)
				panel.add_child(ui._button(localized_text(ui,"OPEN TRANSFERS","ОТКРЫТЬ ТРАНСФЕРЫ"),Callable(ui,"_show_page").bind("CAREER"),true))

static func map_knowledge(ui, parent: Control, development: Dictionary) -> void:
	var panel: VBoxContainer = ui._card(parent,localized_text(ui,"MAP KNOWLEDGE","ЗНАНИЕ КАРТ"),"",0)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",12)
	panel.add_child(row)
	for map_name in Attributes.MAPS:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 95
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var value := float(development["maps"][map_name])
		label(ui,col,"%s · %.1f" % [map_name,value],12,color(value),true).autowrap_mode = TextServer.AUTOWRAP_OFF
		col.add_child(ui._progress(value,color(value)))
