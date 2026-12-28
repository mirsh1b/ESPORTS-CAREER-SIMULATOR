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
	if ui.faceit_workspace: preload("res://scripts/faceit_profile_dossier.gd").mast(ui,row,back)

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
