extends "res://scripts/faceit_portal/kit.gd"

const FormStrip = preload("res://scripts/faceit_form_strip.gd")
const AccountsModule = preload("res://scripts/faceit_portal/accounts.gd")
const Lobby = preload("res://scripts/faceit_portal/lobby.gd")

static func _history_list(ui, parent: Control, profile: Dictionary, hud: bool=false, trend_chart=null, resolved: Dictionary={}) -> void:
	var card := panel(ui,parent,"" if hud else "ПОСЛЕДНИЕ МАТЧИ")
	if hud:
		card.name="ProfileHudMatches"
		ProfileHUD.shell(ui,card)
		var top:=HBoxContainer.new()
		card.add_child(top)
		ProfileHUD.label(ui,top,"Последние матчи",19,ProfileHUD.WHITE,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var archive:=orange_button(ui,"Все матчи",func():
			var tabs:=ui.page_container.find_child("ProfileFACEITViewTabs",true,false) as TabContainer
			if tabs!=null and ui.active_page=="PROFILE" and ui.profile_id==str(profile["id"]) and tabs.get_tab_count()>2:
				tabs.current_tab=2,false)
		archive.name="ProfileDossierAllMatches"
		archive.flat=true
		archive.disabled=ui.match_busy or ui.activity_busy
		top.add_child(archive)
		preload("res://scripts/faceit_profile_dossier.gd").action_width(archive,116)
		var heading:=HBoxContainer.new()
		heading.add_theme_constant_override("separation",8)
		card.add_child(heading)
		ProfileHUD.label(ui,heading,"КАРТА / ВРЕМЯ",11,ProfileHUD.MUTED,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var score_head:=ProfileHUD.label(ui,heading,"СЧЁТ",11,ProfileHUD.MUTED)
		score_head.custom_minimum_size.x=64
		score_head.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var kd_head := ProfileHUD.label(ui,heading,"K/D",11,ProfileHUD.MUTED)
		kd_head.custom_minimum_size.x=60
		kd_head.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var rt_head := ProfileHUD.label(ui,heading,"RTG",11,ProfileHUD.MUTED)
		rt_head.custom_minimum_size.x=48
		rt_head.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if str(profile["id"])=="you":
			var elo_head:=ProfileHUD.label(ui,heading,"Δ ELO",11,ProfileHUD.MUTED)
			elo_head.custom_minimum_size.x=82
			elo_head.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		ProfileHUD.label(ui,heading,"",11,ProfileHUD.MUTED).custom_minimum_size.x=7
	var history: Array = profile.get("history",[])
	if history.is_empty():
		line(ui,card,"Сыграй матч, чтобы увидеть результаты." if str(profile["id"])=="you" else "У игрока пока нет записанных матчей.",15,MUTED)
	for i in range(history.size()-1,maxi(-1,history.size()-6),-1):
		if not history[i] is Dictionary: continue
		var item: Dictionary=history[i]
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		# This preview normalizes two display fields. Do not write through to
		# the chart and full history, which retain the original archive record.
		var detail: Dictionary=resolved[i].duplicate() if resolved.has(i) else MatchDetails.history_entry(ui,profile,i)
		var won:=bool(item.get("won",false))
		var result_known: bool=item.get("won") is bool
		var tint:=ProfileHUD.GREEN if result_known and won else ProfileHUD.RED if result_known else ProfileHUD.MUTED
		var map_name:=str(detail.get("map",""))
		var score:=str(detail.get("score",""))
		var delta: String="%+d"%int(detail["delta"]) if detail.has("delta") else "—"
		var media:=VBoxContainer.new()
		media.add_theme_constant_override("separation",3)
		media.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		media.custom_minimum_size.x=46 if hud else 100
		row.add_child(media)
		var picture:=TextureRect.new()
		picture.texture=ArtLoader.map_texture(ui,map_name) if map_name in Art.MAPS else null
		picture.custom_minimum_size=Vector2(46,34) if hud else Vector2(100,26)
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		media.add_child(picture)
		if not hud:
			var result_chip:=PanelContainer.new()
			var badge_skin:=ProfileFinish.style(Color("#1a252b").lerp(tint,0.10),Color("#39434e").lerp(tint,0.38),4)
			badge_skin.set_content_margin_all(2)
			result_chip.add_theme_stylebox_override("panel",badge_skin)
			media.add_child(result_chip)
			var outcome:=line(ui,result_chip,("ПОБЕДА" if won else "ПОРАЖЕНИЕ") if result_known else "—",10,tint,true)
			outcome.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			outcome.autowrap_mode=TextServer.AUTOWRAP_OFF
			outcome.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var map_info:=VBoxContainer.new()
		map_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		map_info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		map_info.add_theme_constant_override("separation",2)
		row.add_child(map_info)
		var title_row:=HBoxContainer.new()
		title_row.add_theme_constant_override("separation",6)
		map_info.add_child(title_row)
		var map_label:=line(ui,title_row,map_name.to_upper() if not map_name.is_empty() else "Матч",13,ProfileHUD.WHITE,true)
		map_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		map_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		map_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if hud:
			var outcome:=line(ui,title_row,("W" if won else "L") if result_known else "—",12,tint,true)
			outcome.tooltip_text="Победа" if result_known and won else ("Поражение" if result_known else "Результат не сохранился")
		var score_label:=line(ui,row if hud else title_row,score if not score.is_empty() else "—",18 if hud else 15,ProfileHUD.WHITE,true)
		score_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		score_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		if hud:
			score_label.custom_minimum_size.x=64
			score_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			score_label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var timing:=ProfileFinish.match_time(map_info,detail,ui.ui_language=="ru",hud)
		timing.name="ProfileRecentMatchTime%d"%i
		var kd_label := line(ui,row,"%d/%d" % [int(item["kills"]),int(item["deaths"])] if item.has_all(["kills","deaths"]) else "—",13,ProfileHUD.WHITE)
		var rating:=ProfileHUD.Insights.rating_of(item)
		var rt_label:=line(ui,row,"%.2f"%rating if rating>=0.0 else "—",18 if hud else 15,ProfileHUD.GREEN if rating>=1.0 else ProfileHUD.RED if rating>=0.0 else MUTED,true)
		if hud:
			kd_label.custom_minimum_size.x=60
			kd_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			rt_label.custom_minimum_size.x=48
			rt_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			for l in [kd_label,rt_label]:
				l.autowrap_mode=TextServer.AUTOWRAP_OFF
				l.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if str(profile["id"])=="you":
			var change := line(ui,row,delta+" ELO" if delta!="—" else delta,13,Color("#79cf98") if delta.begins_with("+") else Color("#eb7878") if delta.begins_with("-") else MUTED,true)
			change.custom_minimum_size.x=64
			change.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			if hud:
				change.custom_minimum_size.x=82
				change.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				change.size_flags_vertical=Control.SIZE_SHRINK_CENTER
				change.autowrap_mode=TextServer.AUTOWRAP_OFF
		detail["map"] = map_name
		detail["score"] = score
		MatchDetails.wrap(ui,card,row,profile,detail,i,52.0 if hud else 64.0,hud)
		if hud:
			var hit:=card.get_child(card.get_child_count()-1) as Button
			ProfileHUD.button(ui,hit)
			var match_style:=hit.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
			match_style.bg_color=Color("#1b232a").lerp(tint,0.045)
			match_style.border_color=Color("#39434e").lerp(tint,0.43)
			match_style.set_corner_radius_all(3)
			match_style.set_border_width_all(0)
			match_style.border_width_left=3
			var selected_style:=match_style.duplicate() as StyleBoxFlat
			selected_style.bg_color=Color("#332a23")
			selected_style.border_color=Color("#ef9e69")
			var hover_style:=selected_style.duplicate() as StyleBoxFlat
			hover_style.bg_color=Color("#362c25")
			var pressed_style:=hover_style.duplicate() as StyleBoxFlat
			pressed_style.bg_color=Color("#402e23")
			hit.add_theme_stylebox_override("normal",match_style)
			hit.add_theme_stylebox_override("hover",hover_style)
			hit.add_theme_stylebox_override("pressed",pressed_style)
			if trend_chart!=null:
				var chart_index:=i-maxi(0,history.size()-20)
				hit.mouse_entered.connect(trend_chart.preview_match.bind(chart_index))
				hit.mouse_exited.connect(trend_chart.preview_match.bind(-1))
				var select_row:=func(index: int):
					hit.add_theme_stylebox_override("normal",selected_style if index==chart_index else match_style)
				trend_chart.match_highlighted.connect(select_row)
				select_row.call(trend_chart.highlighted_index())
	if not hud and str(profile["id"])=="you" and (not ui.faceit_workspace or ui.faceit_tab!="MATCHES"):
		var route:=Callable(ui,"_set_faceit_tab").bind("MATCHES") if ui.faceit_workspace else Callable(ui,"_show_page").bind("STATS")
		var more := orange_button(ui,"ВСЕ МАТЧИ",route,false)
		more.disabled = ui.match_busy or ui.activity_busy
		card.add_child(more)

# FACEIT Play: the real platform's central party, skill strip and matchmaking
# controls. All actions keep the existing simulated game handlers.
# One matchmaking route, no nested copies of the platform navigation.
static func dashboard(ui) -> void:
	var c: Dictionary=ui.career
	var profile:=World.player_profile(c)
	var stats:=World.stats(profile)
	var rank:=World.account_rank(c,"you")
	var available_width := UISizes.workspace_size(ui).x
	var main:=VBoxContainer.new()
	main.name="FaceitPortalBanner"
	main.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation",6)
	const CONTENT_WIDTH := 1760
	var workspace := MarginContainer.new()
	MatchmakingDesign.center(workspace,CONTENT_WIDTH,0)
	workspace.add_theme_constant_override("margin_top",14)
	workspace.add_theme_constant_override("margin_bottom",14)
	ui.page_container.add_child(workspace)
	workspace.add_child(main)
	var wide := available_width>=1100.0
	var spacious := MatchmakingDesign.roomy(ui)
	var elo := int(c["elo"])
	var strip := MarginContainer.new()
	strip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	MatchmakingDesign.center(strip,CONTENT_WIDTH,12)
	strip.add_theme_constant_override("margin_top",26 if spacious else 10)
	ui.fixed_page_bar.add_child(strip)
	var action_card := panel(ui,strip)
	action_card.name = "FaceitQueueAction"
	MatchmakingDesign.lobby_surface(action_card,spacious)
	MatchmakingDesign.lobby_banner(action_card,ArtLoader.map_texture(ui,ui.selected_map))
	var header_row := HBoxContainer.new()
	header_row.custom_minimum_size.y=103 if spacious else 58
	header_row.add_theme_constant_override("separation",32 if spacious else 12)
	action_card.add_child(header_row)
	var intro := VBoxContainer.new()
	intro.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(intro)
	var title := line(ui,intro,"Соревновательный матчмейкинг" if spacious else "Матчмейкинг",36 if spacious else 29,WHITE,true)
	title.add_theme_font_override("font",SiteArt.BOLD)
	title.name = "FaceitPlayTitle"
	var mode := line(ui,intro,"CS2   ·   5 × 5   ·   Рейтинг   ·   EU Central   ·   "+MatchmakingDesign.FORMAT.label(),18 if spacious else 13,Color("#d0d0d5"),true)
	MatchmakingDesign.heading(mode,"aim")
	var rating_row := HBoxContainer.new()
	rating_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rating_row.add_theme_constant_override("separation",12)
	header_row.add_child(rating_row)
	rating_row.add_child(LevelBadge.make(elo,true,72 if spacious else 46,rank))
	var rank_info := VBoxContainer.new()
	rank_info.custom_minimum_size.x = 225 if spacious else 170
	rank_info.alignment = BoxContainer.ALIGNMENT_CENTER
	rating_row.add_child(rank_info)
	line(ui,rank_info,"%d ELO"%elo,32 if spacious else 22,WHITE,true)
	line(ui,rank_info,"Уровень %d   ·   EU %s"%[LevelBadge.level(elo),"#%d"%rank if rank>0 else "—"],17 if spacious else 13,Color("#c7ced9"))
	var setup: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	setup.name="FaceitMatchSetup"
	setup.add_theme_constant_override("separation",17 if spacious else 8)
	main.add_child(setup)
	var maps_col:=Lobby._column(setup,600.0 if wide else 0.0,1.87)
	var queue_col:=Lobby._column(setup,400.0 if wide else 0.0,1.0)
	for col in [maps_col,queue_col]: col.add_theme_constant_override("separation",17 if spacious else 7)
	var party:=panel(ui,maps_col)
	party.name="FaceitPartyCard"
	MatchmakingDesign.lobby_surface(party,spacious)
	ui._build_faceit_party(party)
	var action_row:=VBoxContainer.new()
	action_row.custom_minimum_size.x = 352 if spacious else (260 if wide else 0)
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation",10)
	if wide: header_row.add_child(action_row)
	else: action_card.add_child(action_row)
	# Keep telemetry in the main workspace, not in the fixed action strip.
	# The fixed strip stays one row even during search.
	ui.queue_console=MatchmakingDesign.search_console(ui,maps_col,true)
	ui._build_map_cards(maps_col)
	var queue:=panel(ui,queue_col)
	queue.name="FaceitMatchSettings"
	var ready := _picker_box(queue,8,true)
	var ready_title := line(ui,ready,"Готовность",24 if spacious else 17,WHITE,true)
	ready_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	MatchmakingDesign.heading(ready_title,"wave")
	MatchmakingDesign.lobby_surface(queue,spacious)
	ui._build_faceit_queue(queue)
	var status: Label=ui.match_status_label
	var search_button: Button=ui.find_match_button
	var preferred := queue.find_child("FaceitPreferredMap",true,false) as Label
	var map_header := maps_col.find_child("MapHeader",true,false)
	if preferred and map_header: preferred.reparent(map_header,false)
	# Keep long cooldown and search messages at full column width.
	if not ui.match_busy and not search_button.disabled and status.text=="Готов к поиску матча":
		status.reparent(ready,false)
		status.autowrap_mode=TextServer.AUTOWRAP_OFF
		status.size_flags_horizontal=Control.SIZE_SHRINK_END
		status.text="●  Готов"
		status.add_theme_color_override("font_color",Color("#57daa3"))
	status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	search_button.reparent(action_row,false)
	status.add_theme_font_size_override("font_size",16 if spacious else 13)
	search_button.custom_minimum_size=Vector2(0,72 if spacious else 44)
	search_button.add_theme_font_size_override("font_size",22 if spacious else 18)
	if not ui.match_busy:
		for state in ["font_color","font_hover_color","font_pressed_color"]:
			search_button.add_theme_color_override(state,Color("#17100a"))
	search_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var market:=panel(ui,queue_col)
	market.name="FaceitQueueMarket"
	var market_heading := HBoxContainer.new()
	market.add_child(market_heading)
	var caption := line(ui,market_heading,"Очередь",24 if spacious else 17,WHITE,true)
	MatchmakingDesign.heading(caption,"bars")
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.autowrap_mode=TextServer.AUTOWRAP_OFF
	var live := line(ui,market_heading,"   ●  LIVE",15 if spacious else 12,Color("#61dfad"),true)
	live.autowrap_mode = TextServer.AUTOWRAP_OFF
	live.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	MatchmakingDesign.lobby_surface(market,spacious)
	ui._build_faceit_activity(market)
	var count: Label=ui.queue_count_label
	count.reparent(market,false)
	# Expose live NPC requirements on hover without another row.
	count.visible=false
	caption.mouse_filter=Control.MOUSE_FILTER_PASS
	caption.tooltip_text=count.text
	count.set_meta("summary_caption",weakref(caption))
	var recap:=panel(ui,queue_col)
	recap.name="FaceitSkillStrip"
	MatchmakingDesign.lobby_surface(recap,spacious)
	recap.get_parent().get_parent().size_flags_vertical=Control.SIZE_EXPAND_FILL
	recap.alignment=BoxContainer.ALIGNMENT_CENTER
	var results:=FormStrip.window(profile)
	var summary:=HBoxContainer.new()
	recap.add_child(summary)
	var recent_title:=line(ui,summary,"Последние 20 матчей",21 if spacious else 16,WHITE,true)
	recent_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var wins:=0
	var losses:=0
	for entry in results:
		if not entry is Dictionary or not entry.has("won"): continue
		if entry.won: wins+=1
		else: losses+=1
	if wins+losses>0:
		line(ui,summary,"%d В"%wins,15,FormStrip.HIGH,true)
		line(ui,summary,"  %d П"%losses,15,FormStrip.LOW,true)
	FormStrip.new().setup(recap,results,13)
	var recap_row:=HBoxContainer.new()
	recap_row.add_theme_constant_override("separation",16 if spacious else 7)
	recap.add_child(recap_row)
	var form:=VBoxContainer.new()
	form.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	recap_row.add_child(form)
	line(ui,form,"Форма за 5 игр",17 if spacious else 13,MUTED)
	Lobby._results(ui,form,profile)
	var rate:=VBoxContainer.new()
	rate.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	recap_row.add_child(rate)
	line(ui,rate,"Рейтинг · 20 игр" if spacious else "Рейтинг · 20",17 if spacious else 13,MUTED)
	var rtg:=float(stats.get("rating",-1.0))
	line(ui,rate,("%.2f"%rtg).replace(".",",") if rtg>=0.0 else "—",30 if spacious else 22,FormStrip.ink("RTG","%.2f"%rtg if rtg>=0 else "—",WHITE),true)
	var season:=Rules.sync_season(c)
	var season_info:=VBoxContainer.new()
	season_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	recap_row.add_child(season_info)
	line(ui,season_info,"Сезон %d"%int(season["number"]),17 if spacious else 13,MUTED)
	var change:=elo-int(season["own_start"])
	line(ui,season_info,"%+d ELO"%change,25 if spacious else 19,Color("#61d9aa") if change>0 else Color("#f39aa5") if change<0 else WHITE,true)
	for item in season_info.get_children():
		item.tooltip_text="Осталось %d дн."%Rules.season_days_left(c)
		item.mouse_filter=Control.MOUSE_FILTER_PASS
	var last: Dictionary=c.get("last_match",{})
	if not last.get("lobby",{}).is_empty():
		var recent_match:=orange_button(ui,"Последний матч",Callable(ui,"_open_previous_room"),false)
		var score := line(ui,recent_match,"%d:%d    ›"%[int(last.get("our_score",0)),int(last.get("enemy_score",0))],18 if spacious else 14,WHITE,true)
		score.mouse_filter=Control.MOUSE_FILTER_IGNORE
		score.autowrap_mode=TextServer.AUTOWRAP_OFF
		score.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		score.grow_horizontal=Control.GROW_DIRECTION_BEGIN
		score.offset_left=-116
		score.offset_right=-16
		score.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		MatchmakingDesign.tool_icon(recent_match,"history")
		recent_match.alignment=HORIZONTAL_ALIGNMENT_LEFT
		for state in ["normal","hover","pressed","disabled","focus"]:
			var skin := _native_surface(Color("#24252b"),Color("#36383f")) if state=="normal" else recent_match.get_theme_stylebox(state).duplicate() as StyleBox
			skin.content_margin_left=16
			recent_match.add_theme_stylebox_override(state,skin)
		recent_match.disabled=ui.match_busy or ui.activity_busy
		recent_match.custom_minimum_size.y=45 if spacious else 34
		recent_match.add_theme_font_size_override("font_size",18 if spacious else 14)
		recent_match.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		recap.add_child(recent_match)

static func match_history(ui) -> void:
	var history=load("res://scripts/stats_ui/history_b.gd")
	history.header(ui.page_container)
	var archive_ui=load("res://scripts/stats_ui.gd")
	if archive_ui.build_match_archive(ui,ui.page_container,"FACEIT")==0:
		# Older saves can have recent personal records without a detailed archive.
		var profile:=World.player_profile(ui.career)
		if not profile.get("history",[]).is_empty(): _history_list(ui,ui.page_container,profile,true)

static func profile_metrics(ui, parent: Control, profile: Dictionary, stats: Dictionary, rank: int) -> void:
	var card := panel(ui,parent,"СЕЙЧАС ИГРАЕТ В")
	card.name = "ProfileIdentity"
	var row := HBoxContainer.new()
	card.add_child(row)
	row.add_child(Art.view(ArtLoader.map_texture(ui,"MIRAGE"),Vector2(88,64)))
	var text := Lobby._column(row,130)
	line(ui,text,"CS2 5V5",19,WHITE,true)
	line(ui,text,"%d ELO · LVL %d · EU %s" % [int(profile["elo"]),LevelBadge.level(int(profile["elo"])),"#%d" % rank if rank>0 else "—"],16,ORANGE,true)
	line(ui,text,"Матчи"+": "+str(profile["matches"]),12,MUTED)
	Lobby._metric_row(ui,card,profile,stats)
	Lobby._results(ui,card,profile)
	var status := panel(ui,parent,"СТАТУС АККАУНТА")
	if Moderation.banned(ui.career,str(profile["id"])):
		line(ui,status,"МАТЧМЕЙКИНГ ЗАБЛОКИРОВАН",14,Color("#f27479"),true)
		# Person-wide enforcement is real, but the expiry is not evidence that
		# this particular public account received the original sanction.
		if str(profile["id"])=="you":
			line(ui,status,"До дня"+": "+str(Moderation.ban_until(ui.career,str(profile["id"]))),12,MUTED)
	else:
		line(ui,status,"Нет активной блокировки",13,Color("#61d66c"),true)
	_history_list(ui,parent,profile)

static func profile_sidebar(ui, parent: Control) -> void:
	var c: Dictionary = ui.career
	var s := Accounts.state(c)
	var card := panel(ui,parent,"МОИ АККАУНТЫ"+" · %d/%d" % [s["own"].size(),Accounts.LIMIT])
	for key in s["own"]:
		var id := str(key)
		var row := HBoxContainer.new()
		card.add_child(row)
		row.add_child(Art.view(Art.account_avatar(c,"you",id),Vector2(35,35)))
		var info := Lobby._column(row,90)
		line(ui,info,str(s["own"][key]["name"]),13,ORANGE if key==s["active"] else WHITE,true)
		line(ui,info,"%d ELO" % int(Accounts.value(c,id,"elo",650)),11,MUTED)
	var manage := orange_button(ui,"УПРАВЛЕНИЕ АККАУНТАМИ",Callable(ui,"_set_faceit_tab").bind("ACCOUNTS"),false)
	manage.disabled = ui.match_busy or ui.activity_busy or ui.room_open
	card.add_child(manage)
	Lobby._friends(ui,parent)
	var avatar_card := panel(ui,parent,"НАСТРОЙКА АВАТАРКИ")
	var grid := Lobby._flow(avatar_card)
	var key := "you:"+str(c.get("player_name","ROOKIE"))+":"+Accounts.active_id(c)
	for i in range(6):
		var button := orange_button(ui,"",Callable(ui,"_faceit_set_avatar").bind(i),Accounts.avatar_choice(c)==i)
		button.icon = Art.avatar(key,i)
		button.expand_icon = true
		button.custom_minimum_size = Vector2(48,48)
		button.add_theme_constant_override("icon_max_width",40)
		button.disabled = ui.match_busy or ui.activity_busy or ui.room_open
		grid.add_child(button)
	var picker := orange_button(ui,"ВСЕ АВАТАРКИ",Callable(ui,"_set_faceit_tab").bind("AVATARS"))
	picker.disabled = ui.match_busy or ui.activity_busy or ui.room_open
	avatar_card.add_child(picker)

static func platform_theme() -> Theme:
	if is_instance_valid(_platform_theme):
		return _platform_theme
	var skin := Theme.new()
	skin.default_font_size = UISizes.FONT_BODY
	for type in ["Button","LineEdit","OptionButton","CheckButton","Label","TextEdit","ItemList"]:
		skin.set_color("font_color",type,WHITE)
		skin.set_color("font_hover_color",type,ORANGE)
		skin.set_color("font_pressed_color",type,ORANGE)
		skin.set_color("font_disabled_color",type,MUTED)
	for type in ["Button","LineEdit","OptionButton","TextEdit","ItemList","PopupMenu"]:
		for state in ["normal","hover","pressed","focus","panel","read_only"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Palette.FACEIT_PANEL if state!="hover" else Palette.FACEIT_RAISED
			style.border_color = ORANGE if state in ["focus","pressed"] else Palette.FACEIT_LINE
			style.set_border_width_all(1)
			style.set_corner_radius_all(6)
			style.content_margin_left = 7
			style.content_margin_right = 7
			style.content_margin_top = 6
			style.content_margin_bottom = 6
			skin.set_stylebox(state,type,style)
	SharedSkin.apply_control_skin(skin, BG, Palette.FACEIT_RAISED, Palette.FACEIT_LINE, ORANGE, WHITE, MUTED)
	Palette.finish_faceit_theme(skin)
	# Exact graphite base after shared helpers have applied their career tint.
	skin.set_stylebox("panel","PanelContainer",_native_surface(Palette.FACEIT_PANEL,Palette.FACEIT_LINE))
	skin.set_stylebox("panel","Panel",_native_surface(Palette.FACEIT_PANEL,Palette.FACEIT_LINE))
	skin.set_stylebox("panel","TabContainer",_native_surface(BG,Palette.FACEIT_LINE))
	_platform_theme = skin
	return skin

# Art crops from the approved design mockups. All labels, stats and actions are native controls.
static func _mockup_art(path: String, minimum: Vector2) -> TextureRect:
	var texture: Texture2D = null
	if ResourceLoader.exists(path):
		texture = ResourceLoader.load(path) as Texture2D
	if texture == null:
		texture = Art.faceit_banner()
	var picture := Art.view(texture,minimum)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return picture

static func accounts(ui) -> void:
	AccountsModule.accounts(ui)

static func avatars(ui) -> void:
	AccountsModule.avatars(ui)

static func profile_banner(ui, profile: Dictionary, rank: int, club_tag: String = "", club_name: String = "", verification: Variant=null,passport: Control=null) -> void:
	Lobby.profile_banner(ui, profile, rank, club_tag, club_name, verification,passport)

static func room_overview(ui, lobby: Dictionary, live: bool, parent: Control = null, with_sidebar: bool = false) -> VBoxContainer:
	return Lobby.room_overview(ui, lobby, live, parent, with_sidebar)

static func _clear(parent: Control) -> void:
	Lobby._clear(parent)

static func chrome(ui, sidebar: ScrollContainer, top: HBoxContainer) -> void:
	Lobby.chrome(ui, sidebar, top)

static func _flow(parent: Control) -> HFlowContainer:
	return Lobby._flow(parent)

static func _column(parent: Control, minimum: float, ratio: float = 1.0) -> VBoxContainer:
	return Lobby._column(parent, minimum, ratio)

static func _metric_row(ui, parent: Control, profile: Dictionary, stats: Dictionary) -> void:
	Lobby._metric_row(ui, parent, profile, stats)

static func _results(ui, parent: Control, profile: Dictionary) -> void:
	Lobby._results(ui, parent, profile)

static func _friends(ui, parent: Control) -> void:
	Lobby._friends(ui, parent)
