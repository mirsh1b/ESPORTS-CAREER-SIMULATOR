extends "res://scripts/profile_layout/kit.gd"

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
		label(ui,role_box,preload("res://scripts/club_staff.gd").job(p),18,CYAN,true)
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
	var staff_tag:=preload("res://scripts/club_staff.gd").staff_tag(p)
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
	section_heading(ui,identity_column,localized_text(ui,"PLAYER PROFILE","ПРОФИЛЬ ИГРОКА") if staff_tag.is_empty() else ("ПРОФИЛЬ СКАУТА" if preload("res://scripts/club_staff.gd").job(p)=="Скаут" else "ПРОФИЛЬ ТРЕНЕРА"))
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
	var style_text := label(ui,details,PerformanceModel.style_label(style,ui.ui_language=="ru") if staff_tag.is_empty() else preload("res://scripts/club_staff.gd").job(p)+" · "+club_name(tag),13,MUTED,true)
	if not staff_tag.is_empty():
		var fact:Dictionary=preload("res://scripts/club_staff_catalog.gd").PEOPLE[id]
		if id=="npc_staff_9349": style_text.text="Скаут · MOUZ NXT"
		style_text.text=str(fact.full)+" · "+style_text.text
		style_text.tooltip_text="ELO и статистика матчей относятся к карьере в игре."
		if int(fact.get("maps",0))>0:
			style_text.tooltip_text+="\nКарт в статистике HLTV: %d"%fact.maps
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
			label(ui,performance,"Штаб клуба · "+club_name(tag),17,CYAN,true)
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

# Knowing a profile to 100% unlocks the Scout HUD's displayed skill
# estimates, not the underlying overall rating in public profile pages.
static func _own_ovr(ui,parent: Control,p: Dictionary,development: Dictionary) -> void:
	if str(p.get("id",""))!="you": return
	var ovr:=Attributes.overall(development)
	var rating_label:=label(ui,parent,"%.1f OVR" % ovr,27,color(ovr),true)
	rating_label.name="ProfileOwnOvr"
	emphasize(rating_label)
