extends "res://scripts/cybershoke_ui/kit.gd"

# Use the same recorded career ledger as the profile's weapon bars, not
# session counts or the bounded recent history. No estimated legacy minutes.
static func profile_weapon_share(minutes: int,total_minutes: int) -> float:
	return clampf(100.0*float(minutes)/float(total_minutes),0.0,100.0) if total_minutes>0 else 0.0

# Stable colors by weapon: distribution and row accents agree on every profile.
static func weapon_share_color(weapon: String) -> Color:
	match weapon:
		"AWP": return Color("#8be9a6")
		"AK-47": return Color("#ffc079")
		"M4A1-S": return Color("#6fe1df")
		"M4A4": return Color("#81afff")
		"Desert Eagle": return Color("#f0d47a")
		"USP-S": return Color("#ee9bbf")
		"Glock-18": return Color("#bca4ff")
		_: return Color("#9eb6d0")

static func _weapon_distribution(ui,parent: Control,group: Dictionary,keys: Array,total: int) -> void:
	if total<=0 or keys.is_empty(): return
	var tracked := 0
	for key in keys: tracked+=maxi(0,int(group[key][0]))
	# Do not draw a misleading 100% stack if an inconsistent old ledger
	# contains more weapon minutes than its recorded total.
	if tracked<=0 or tracked>total: return
	var top := row(parent,5)
	var caption := label("Время с оружием",12,STUDIO_MUTE)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(caption)
	var duration := label("%d мин."%total,13,STUDIO_INK)
	duration.custom_minimum_size.x=65
	duration.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(duration)
	var track := PanelContainer.new()
	track.name="DMWeaponDistribution"
	track.custom_minimum_size.y=12
	track.clip_contents=true
	var skin := style(ALT,EDGE,2)
	skin.set_corner_radius_all(4)
	track.add_theme_stylebox_override("panel",skin)
	parent.add_child(track)
	var segments := row(track,0)
	for key in keys:
		var minutes := maxi(0,int(group[key][0]))
		if minutes==0: continue
		var segment := ColorRect.new()
		segment.color=weapon_share_color(str(key))
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.size_flags_stretch_ratio=float(minutes)
		segment.mouse_filter=Control.MOUSE_FILTER_STOP
		segment.tooltip_text="%s · %.1f%% · %d мин"%[str(key),profile_weapon_share(minutes,total),minutes]
		segments.add_child(segment)
	if tracked<total:
		var rest := ColorRect.new()
		rest.color=Color("#354848")
		rest.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rest.size_flags_stretch_ratio=float(total-tracked)
		rest.tooltip_text="Без разбивки: %d мин."%(total-tracked)
		segments.add_child(rest)

static func _weapon_profile_row(ui,parent: Control,weapon: String,a: Array,total: int,leading: bool) -> void:
	var tint := weapon_share_color(weapon)
	var frame := PanelContainer.new()
	var skin := style(ALT.lerp(tint,0.07 if leading else 0.025),tint.darkened(0.52) if leading else EDGE,5)
	skin.border_width_left=3 if leading else 1
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	var body := stack(frame,3)
	var line := row(body,4)
	var art := LoadoutArt.scoreboard_icon(weapon)
	if art!=null:
		var icon := Art.view(art,Vector2(42,19))
		line.add_child(icon)
	var title := label(weapon,15,WHITE)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.tooltip_text=weapon
	line.add_child(title)
	var percentage := profile_weapon_share(int(a[0]),total)
	var share := label("%.1f%%"%percentage if total>0 else "—",17,tint)
	share.name="DMProfileWeaponShare"
	share.set_meta("weapon",weapon)
	share.set_meta("percentage",percentage)
	share.custom_minimum_size.x=64
	share.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	share.tooltip_text="Доля записанного времени DM"
	line.add_child(share)
	var details := row(body,4)
	var performance := label("%s K/D · %s HS"%[DMScores.ratio(int(a[1]),int(a[2])),DMScores.hs_percent(int(a[1]),int(a[3]))],12,STUDIO_INK)
	performance.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	performance.tooltip_text=performance.text
	details.add_child(performance)
	var duration := label("%d мин."%int(a[0]) if int(a[0])>0 else "—",12,STUDIO_MUTE)
	duration.tooltip_text="Только полные минуты. При смене оружия минута засчитывается основному выбору этого отрезка."
	duration.mouse_filter=Control.MOUSE_FILTER_STOP
	duration.custom_minimum_size.x=65
	duration.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	details.add_child(duration)
	studio_bar(body,percentage/100.0,tint)
	if leading:
		frame.tooltip_text="Самое используемое оружие по времени DM"

# Keep the DM profile's chart and history responsive without changing other tabs.
static func _fill_profile_history(tree: Tree,days: Dictionary,dates: Array,compact: bool,note: Label) -> void:
	tree.clear()
	var head := tree.create_item()
	var totals := CareerDM.blank()
	for stamp in dates:
		var daily: Dictionary=days[stamp]
		var weapons: Dictionary=daily["weapons"]
		var date := Calendar.date_text(int(stamp))
		for j in 4: totals[j]+=int(daily["total"][j])
		for weapon in ProfileView.ordered_keys(weapons):
			var a: Array=weapons[weapon]
			var item := tree.create_item(head)
			var kd := DMScores.ratio(int(a[1]),int(a[2]))
			var hs := DMScores.hs_percent(int(a[1]),int(a[3]))
			var minutes_text := str(int(a[0])) if int(a[0])>0 else "—"
			var values: Array
			if compact:
				values=[date,weapon,minutes_text,"%d / %d"%[int(a[1]),int(a[2])]]
			else:
				values=[date,weapon,minutes_text,str(int(a[1])),str(int(a[2])),kd,hs]
			item.set_metadata(0,int(stamp))
			var caption := "%s · %s\n%d K / %d D · %s K/D · %d HS (%s)\nНажми, чтобы посмотреть график к этой дате."%[date,weapon,a[1],a[2],kd,a[3],hs]
			for column in range(values.size()):
				_cell(item,column,str(values[column]),STUDIO_ICE if column==1 else WHITE)
				item.set_tooltip_text(column,caption)
	tree.visible=not dates.is_empty()
	if dates.is_empty():
		note.text="Нет сохранённых дней с подробной статистикой."
	else:
		note.text="На странице: %d дн. · полных мин.: %d · %d K / %d D · %s K/D · %s HS"%[dates.size(),totals[0],totals[1],totals[2],DMScores.ratio(totals[1],totals[2]),DMScores.hs_percent(totals[1],totals[3])]
	note.tooltip_text="Одна строка на оружие за день. Прочерк в минутах: фраги или смерти есть, но этому оружию не зачли целую минуту. Доли посчитаны по сумме на странице."
	note.mouse_filter=Control.MOUSE_FILTER_STOP

static func _build_platform_profile(ui,root: Control,s: Dictionary) -> void:
	# The outer scroll view still handles small windows and tall weapon lists.
	# Only this page opts into filling the available height.
	root.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var host := root.get_parent() as Control
	if is_instance_valid(host): host.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var c: Dictionary=ui.career
	var directory := studio_panel(root,PANEL,STUDIO_EDGE,7)
	var compact_toolbar: bool = UISizes.workspace_size(ui).x < 760.0
	var search := studio_field(LineEdit.new())
	search.name="DMProfileSearch"
	search.placeholder_text="Поиск по никнейму"
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.clear_button_enabled=true
	search.tooltip_text="Введите никнейм. Enter открывает первое совпадение."
	var controls: Control
	var back: Button
	var directory_title: Label
	var mine: Button
	if compact_toolbar:
		# Keep navigation usable on phone/narrow windows. A single horizontal
		# row used to squeeze the back button between fixed-width controls.
		controls=stack(directory,8)
		var heading := row(controls,8)
		back=studio_button(heading,"‹ Назад",Callable(ui,"_dm_back_from_platform_profile"),"DMProfileBack")
		back.size_flags_horizontal=Control.SIZE_FILL
		back.custom_minimum_size=Vector2(96,39)
		directory_title=server_strong("Профили DM",18,WHITE)
		directory_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		directory_title.clip_text=true
		heading.add_child(directory_title)
		var search_controls := row(controls,8)
		search.custom_minimum_size.x=80
		search_controls.add_child(search)
		mine=studio_button(search_controls,"Мой профиль",Callable(ui,"_dm_open_platform_profile").bind("you"),"DMProfileMine")
		mine.size_flags_horizontal=Control.SIZE_FILL
		mine.custom_minimum_size=Vector2(112,39)
	else:
		controls=row(directory,12)
		back=studio_button(controls,"‹ Назад",Callable(ui,"_dm_back_from_platform_profile"),"DMProfileBack")
		back.size_flags_horizontal=Control.SIZE_FILL
		back.custom_minimum_size.x=125
		directory_title=server_strong("Профили DM",20,WHITE)
		directory_title.custom_minimum_size.x=158
		controls.add_child(directory_title)
		controls.add_child(search)
		mine=studio_button(controls,"Мой профиль",Callable(ui,"_dm_open_platform_profile").bind("you"),"DMProfileMine")
		mine.size_flags_horizontal=Control.SIZE_FILL
		mine.custom_minimum_size.x=172
	# Inline suggestions exist only during a search; no full-directory popup.
	var results_note := label("",12,STUDIO_MUTE,true)
	results_note.name="DMProfileSearchHint"
	results_note.hide()
	directory.add_child(results_note)
	var results := ItemList.new()
	results.name="DMProfileSearchResults"
	results.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	results.fixed_icon_size=Vector2i(30,30)
	results.add_theme_font_size_override("font_size",16)
	results.add_theme_constant_override("v_separation",5)
	results.add_theme_stylebox_override("panel",style(PANEL,STUDIO_EDGE,5))
	results.hide()
	directory.add_child(results)
	var selected := str(ui.get_meta("dm_platform_profile","you"))
	var content := stack(root,9)
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var render := func(id: String):
		for child in content.get_children():
			content.remove_child(child)
			child.queue_free()
		# Restored routes go through the same visibility gate as a live click.
		var person := ContactView.profile(c,id)
		if person.is_empty():
			ui.set_meta("dm_platform_profile","")
			Studio.empty(content,ui,"DMUnavailable","Этот профиль недоступен","Выбери другого игрока или открой свой профиль.",false)
			return
		ui.set_meta("dm_platform_profile",id)
		var today := int(c.get("day",1))
		var ledger := ProfileView.entry(s,"career_profiles",id)
		var detail := ProfileView.detail(s,id,today)
		var layout := studio_layout(ui,content)
		layout.size_flags_vertical=Control.SIZE_EXPAND_FILL
		layout.size_flags_stretch_ratio=1.0
		var width: float=UISizes.workspace_size(ui).x
		var identity := studio_side(layout,446 if width>=1700 else 315)
		var header := row(identity,14)
		var dimension := 110 if width>=1700 else 87
		if id=="you": studio_portrait(header,c,id,dimension)
		else: header.add_child(Art.view(Art.portrait(id),Vector2(dimension,dimension)))
		var name_block := stack(header,4)
		var name := str(World.player_profile(c).get("name","Ты")) if id=="you" else str(person.get("name","")).strip_edges()
		if name.is_empty() or (id!="you" and (name==id or not person.get("name") is String)): name="Ник не сохранился"
		name_block.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		name_block.add_child(server_strong(name,27,WHITE))
		var club := str(c.get("pro_career",{}).get("contract",{}).get("tag","")) if id=="you" else str(person.get("career_life",{}).get("club",""))
		name_block.add_child(label("Игрок Deathmatch" if club.is_empty() else club,14,STUDIO_MUTE,true))
		var at:=DM.stamp(c)
		var status_name:=DM.career_status(c,person,at)
		var badge:=career_status_badge(identity,status_name)
		badge.add_theme_font_size_override("font_size",16)
		var titles := _legend_note(s,id)
		if not titles.is_empty():
			identity.add_child(label("DM LEGEND\n"+titles,14,Studio.GOLD,true))
		var old_title: Dictionary = s.get("legacy_legends",{}).get(id,{})
		if not old_title.is_empty():
			var earned := int(old_title.get("day",0))
			identity.add_child(label("Архив · прежнее звание DM LEGEND"+(" · "+Calendar.date_text(earned) if earned>0 else ""),13,MUTED,true))
		var subscription:=DM.subscription_status(c,person,at)
		if subscription!="FREE":
			var subscription_badge:=membership_badge(identity,subscription)
			subscription_badge.add_theme_font_size_override("font_size",14)
		studio_rule(identity)
		var hero := studio_panel(layout)
		var summary := row(hero)
		var legacy := SessionReportUI.personal_view(s) if id=="you" else ProfileView.entry(s,"npc_totals",id)
		var archived: bool=id=="you" and bool(legacy["archive"])
		Studio.copy(summary,"Статистика по архиву" if archived else "Статистика за карьеру",19,WHITE,true,true)
		if archived: Studio.copy(hero,"Только сохранённые тренировки (до 20). Общего итога за карьеру нет.",14,Studio.GOLD,false,true)
		var all_time := []
		for field in ["minutes","k","d","hs"]: all_time.append(CareerDM._whole(legacy.get(field)))
		if all_time[3]>all_time[1]: all_time[3]=-1
		_summary_values(hero,ui,all_time,legacy if id=="you" else {})
		var k_text := str(all_time[1]) if int(all_time[1])>=0 else "—"
		var d_text := str(all_time[2]) if int(all_time[2])>=0 else "—"
		Studio.copy(summary,"Убийства / смерти    %s / %s"%[k_text,d_text],16,MUTED,true)
		var session_count := CareerDM._whole(legacy.get("sessions") if id=="you" else ledger.get("sessions"))
		if id!="you" and session_count==0 and int(detail["minutes"])>0: session_count=-1
		var session_note := str(session_count) if session_count>=0 else "—"
		var minute_note := str(detail["minutes"]) if int(detail["minutes"])>=0 else "—"
		identity.add_child(label("Сессии: %s · полных минут в разбивке: %s"%[session_note,minute_note],13,STUDIO_MUTE,true))
		if bool(detail["incomplete"]) or (bool(legacy["incomplete"]) if id=="you" else not legacy.is_empty() and all_time.has(-1)):
			identity.add_child(label("Сохранилась только часть данных. Показываем подтверждённые записи.",12,Studio.GOLD,true))
		var history_days: Dictionary=detail["days"]
		var has_detail: bool=not detail["maps"].is_empty() or not detail["weapons"].is_empty() or not history_days.is_empty()
		if not has_detail:
			var first_profile := Studio.banner(hero,"DMFirstProfile",ArtLoader.map_texture(ui,str(DM.MAPS[ui.dm_server])),"DM    /    ПРОФИЛЬ","Пока нет подробной истории","После новых тренировок здесь появятся любимые карты, распределение времени и динамика игрока.")
			if id=="you": Studio.banner_action(first_profile,"DMFirstTraining","Выбрать сервер   ›",Callable(ui,"_dm_tab").bind("SERVERS"),ui.activity_busy or ui.match_busy)
		var first := Dates.month_bounds(today).x
		var season := ProfileView.season(c,s,id,first,today)
		var rank := int(season["rank"])
		studio_kicker(identity,"ПОЗИЦИЯ СЕЗОНА")
		var rank_line := row(identity,9)
		var rank_label := server_strong("#%d"%rank if rank>0 else "—",34,STUDIO_MINT)
		# Three- and four-digit places must remain fully visible in the compact
		# dossier row; the old fixed 65 px width clipped #276 to #27.
		rank_label.clip_text=false
		rank_label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		rank_label.custom_minimum_size.x=65 if rank<100 else (88 if rank<1000 else 106)
		rank_line.add_child(rank_label)
		var go_to_season := func():
			if ui.activity_busy or ui.match_busy or not is_same(c,ui.career): return
			if str(ui.get_meta("dm_platform_profile","you"))!=id: return
			var focus := {"month":first,"id":id}
			ui.set_meta("dm_profile_season_focus",focus)
			ui._dm_tab("SEASON")
			# _dm_tab builds synchronously. A blocked transition must not
			# leak its request into an unrelated later visit.
			if ui.has_meta("dm_profile_season_focus"): ui.remove_meta("dm_profile_season_focus")
		var season_link := studio_button(rank_line,Dates.month_title(today,ui.ui_language)+" ›",go_to_season,"DMProfileSeason")
		season_link.disabled=ui.activity_busy or ui.match_busy
		season_link.tooltip_text="Показать игрока в сезонной таблице" if rank>0 else "Открыть сезонный рейтинг"
		var season_note := label(str(season["note"]),13,STUDIO_MUTE,true)
		season_note.name="DMProfileQualification"
		season_note.tooltip_text=ProfileView.season_rules()
		season_note.mouse_filter=Control.MOUSE_FILTER_STOP
		identity.add_child(season_note)
		var global := studio_button(identity,"Профиль LINK  ›",Callable(ui,"_open_link_identity").bind(id),"DMGlobalProfile")
		global.disabled=ui.activity_busy
		var lower := studio_layout(ui,content)
		lower.visible=has_detail
		lower.size_flags_vertical=Control.SIZE_EXPAND_FILL
		lower.size_flags_stretch_ratio=1.8
		for pair in [["maps","Карты"],["weapons","Оружие"]]:
			var is_weapon: bool=pair[0]=="weapons"
			var card := studio_side(lower,(685 if width>=1740 else 307) if is_weapon else (446 if width>=1740 else 275))
			Studio.copy(card,str(pair[1]),18,WHITE,true)
			var tracked_minutes := int(detail[str(pair[0])+"_base"])
			var group: Dictionary=detail[pair[0]]
			var keys := ProfileView.ordered_keys(group)
			if is_weapon:
				_weapon_distribution(ui,card,group,keys,tracked_minutes)
				var ranked: bool=bool(detail["weapons_covered"]) and not keys.is_empty() and int(group[keys[0]][0])>0
				if ranked:
					var favorite := label("Основное: "+str(keys[0]),13,weapon_share_color(str(keys[0])))
					favorite.name="DMFavoriteWeapon"
					favorite.tooltip_text="По записанным минутам DM, не по выбранной роли."
					card.add_child(favorite)
				var grid := GridContainer.new()
				grid.columns=2 if width>=1740 else 1
				grid.add_theme_constant_override("h_separation",7)
				grid.add_theme_constant_override("v_separation",7)
				card.add_child(grid)
				for key in keys:
					_weapon_profile_row(ui,grid,str(key),group[key],tracked_minutes,ranked and key==keys[0])
				if tracked_minutes>0:
					var caption := label("По полным минутам DM",12,STUDIO_MUTE)
					caption.tooltip_text="Минуты с оружием / все минуты подробной истории DM. Старые тренировки без разбивки не учитываются."
					card.add_child(caption)
			else:
				for key in keys:
					var a: Array=group[key]
					var strip := Studio.tile(card,PANEL,11)
					var place := row(strip,9)
					if width>=1740:
						var texture := ArtLoader.map_texture(ui,str(key))
						if texture!=null:
							var photo := Art.view(texture,Vector2(116,73))
							photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
							place.add_child(photo)
					var details := stack(place,5)
					Studio.copy(details,str(key).capitalize(),18,WHITE,true)
					var credited := "%d мин"%int(a[0]) if int(a[0])>0 else "Нет полных минут"
					Studio.copy(details,"%s   /   %s K/D   /   %s HS"%[credited,DMScores.ratio(int(a[1]),int(a[2])),DMScores.hs_percent(int(a[1]),int(a[3]))],15,MUTED,false,true)
					studio_bar(details,profile_weapon_share(int(a[0]),tracked_minutes)/100.0,ICE)
			if keys.is_empty(): card.add_child(label("—",14,MUTED))
		studio_rule(hero)
		var chart_card := stack(hero,6)
		chart_card.visible=has_detail
		chart_card.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var chart_header := row(chart_card,8)
		var chart_title := server_strong("Динамика",18,WHITE)
		chart_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		chart_header.add_child(chart_title)
		var metric := studio_picker(OptionButton.new(),105)
		metric.name="DMProfileMetric"
		for value in ["K/min","HS%","Минуты"]: metric.add_item(value)
		metric.custom_minimum_size.x=105
		chart_header.add_child(metric)
		var period := studio_picker(OptionButton.new(),105)
		period.name="DMProfilePeriod"
		for value in [7,30,90]: period.add_item("%d дн."%value)
		period.custom_minimum_size.x=105
		chart_header.add_child(period)
		var window := {"end":today}
		var chart := CareerChart.new()
		chart.name="DMProfileChart"
		chart_card.add_child(chart)
		chart.studio_mode=true
		chart.size_flags_vertical=Control.SIZE_EXPAND_FILL
		chart.empty_message="Для этого показателя нет данных"
		chart.resized.connect(chart.queue_redraw)
		var chart_caption := label("",12,MUTED,true)
		chart_caption.name="DMProfileChartRange"
		var chart_footer := row(chart_card,5)
		chart_caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		chart_footer.add_child(chart_caption)
		var redraw := func():
			var points := []
			var length: int=[7,30,90][period.selected]
			var last_day := int(window["end"])
			var first_day := maxi(1,last_day-length+1)
			for d in range(first_day,last_day+1):
				var v: Array=history_days[d]["total"] if history_days.has(d) else CareerDM.blank()
				var known: bool=int(v[1])>0 if metric.selected==1 else int(v[0])>0
				points.append({"day":d,"label":Calendar.date_text(d).substr(0,5),"known":known,"minutes":v[0],"k":v[1],"hs":v[3]})
			var unit: String=["Фраги на зачтённую минуту","Доля фрагов в голову","Зачтённые минуты"][metric.selected]
			chart_caption.text="%s – %s · %s. Пропуски: нет данных."%[Calendar.date_text(first_day),Calendar.date_text(last_day),unit]
			chart.configure(points,[1,2,0][metric.selected],"%" if metric.selected==1 else "")
			chart.custom_minimum_size.y=148 if UISizes.workspace_size(ui).y<820.0 else 188
		metric.select(clampi(int(ui.get_meta("dm_profile_metric",0)),0,2))
		period.select(clampi(int(ui.get_meta("dm_profile_period",1)),0,2))
		metric.item_selected.connect(func(i: int):
			ui.set_meta("dm_profile_metric",i)
			redraw.call())
		period.item_selected.connect(func(i: int):
			ui.set_meta("dm_profile_period",i)
			redraw.call())
		# Initial chart render follows the restored history page below.
		var recent := studio_panel(lower)
		var recent_frame := recent.get_parent() as PanelContainer
		recent_frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
		recent.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var history_top: Control=stack(recent,5) if width<490.0 else row(recent,8)
		var history_title := server_strong("История тренировок",18,WHITE,true)
		history_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		history_top.add_child(history_title)
		var history_limit := studio_picker(OptionButton.new(),180)
		history_limit.name="DMProfileHistoryPeriod"
		for count in [7,14,30]: history_limit.add_item("%d активных дн."%count)
		history_limit.select(clampi(int(ui.get_meta("dm_profile_history_period",1)),0,2))
		history_limit.tooltip_text="Активных дней на странице. Архив отсортирован от новых тренировок к старым."
		history_top.add_child(history_limit)
		var pager := row(recent,6)
		var pages := studio_picker(OptionButton.new(),154)
		pages.name="DMProfileHistoryPage"
		pages.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		pages.fit_to_longest_item=false
		pages.tooltip_text="Даты активных тренировок. На старых страницах график заканчивается последним днём страницы."
		var page_state := {"index":0}
		var newer := studio_button(pager,"‹",func(): pages.item_selected.emit(int(page_state["index"])-1),"DMProfileNewer")
		pager.add_child(pages)
		var older := studio_button(pager,"›",func(): pages.item_selected.emit(int(page_state["index"])+1),"DMProfileOlder")
		for button in [newer,older]:
			button.custom_minimum_size.x=43
			button.size_flags_horizontal=Control.SIZE_FILL
		newer.tooltip_text="Более новые дни"
		older.tooltip_text="Более ранние дни"
		var compact_history: bool = UISizes.workspace_size(ui).x<760.0
		var history_headers := ["Дата","Оружие","Мин.","K / D"] if compact_history else ["Дата","Оружие","Мин.","K","D","K/D","HS%"]
		var tree := _table(recent,history_headers,"DMProfileHistory",232 if compact_history else 260)
		tree.size_flags_vertical=Control.SIZE_EXPAND_FILL
		studio_tree(tree)
		tree.select_mode=Tree.SELECT_ROW
		tree.set_column_expand_ratio(0,2)
		tree.set_column_expand_ratio(1,2)
		tree.set_column_custom_minimum_width(0,88 if compact_history else 94)
		tree.set_column_custom_minimum_width(1,90 if compact_history else 88)
		if compact_history:
			tree.set_column_custom_minimum_width(2,52)
			tree.set_column_custom_minimum_width(3,62)
		var note := label("",12,STUDIO_MUTE,true)
		recent.add_child(note)
		var history_choices := [7,14,30]
		var dates: Array=detail["dates"]
		var scope := [Compare.viewer(c),id]
		var show_page := func(index: int):
			var limit := int(history_choices[history_limit.selected])
			var current := clampi(index,0,maxi(0,pages.item_count-1))
			page_state["index"]=current
			newer.disabled=current==0
			older.disabled=current+1>=pages.item_count
			if pages.item_count>0: pages.select(current)
			var start := current*limit
			var visible := dates.slice(start,mini(start+limit,dates.size()))
			var anchor := int(visible[0]) if current>0 and not visible.is_empty() else 0
			ui.set_meta("dm_profile_history_anchor",[scope,anchor])
			window["end"]=anchor if anchor>0 else today
			_fill_profile_history(tree,history_days,visible,compact_history,note)
			redraw.call()
		var paginate := func(restore: bool):
			pages.clear()
			var limit := int(history_choices[history_limit.selected])
			var selected_page := 0
			var previous: Variant=ui.get_meta("dm_profile_history_anchor",[])
			if restore and previous is Array and previous.size()==2 and previous[0]==scope and int(previous[1])>0:
				selected_page=maxi(0,floori(float(dates.find(int(previous[1])))/limit))
			for offset in range(0,dates.size(),limit):
				var end_index := mini(offset+limit,dates.size())-1
				pages.add_item("%s – %s"%[Calendar.date_text(int(dates[end_index])),Calendar.date_text(int(dates[offset]))])
			pager.visible=pages.item_count>1
			show_page.call(selected_page)
		pages.item_selected.connect(show_page)
		var today_button := studio_button(chart_footer,"Сегодня",func(): show_page.call(0),"DMProfileToday")
		today_button.custom_minimum_size.x=96
		today_button.size_flags_horizontal=Control.SIZE_FILL
		today_button.tooltip_text="Вернуться к текущей дате и последним тренировкам."
		tree.item_selected.connect(func():
			var item := tree.get_selected()
			if item==null or not item.get_metadata(0) is int: return
			window["end"]=int(item.get_metadata(0))
			redraw.call())
		history_limit.item_selected.connect(func(index: int):
			ui.set_meta("dm_profile_history_period",index)
			paginate.call(false))
		paginate.call(true)
	var cache := {}
	var search_state := {"page":0,"visible":[]}
	var result_pager := row(directory,6)
	result_pager.hide()
	var render_results := func(query: String,requested: int):
		results.clear()
		results.hide()
		results_note.hide()
		result_pager.hide()
		search_state["visible"]=[]
		if query.strip_edges().is_empty(): return
		if not is_same(c,ui.career): return
		var matches := ContactView.visible_options(ui.career,ProfileView.search(ui.career,cache,query))
		results_note.show()
		if matches.is_empty():
			results_note.text="Никнейм не найден. Уточни запрос."
			return
		var per_page := ProfileView.SUGGESTIONS
		var last := floori(float(matches.size()-1)/per_page)
		var current := clampi(requested,0,last)
		var first := current*per_page
		var options := matches.slice(first,mini(matches.size(),first+per_page))
		# A generation or nickname can change without changing roster size.
		# Rebuild only on an actual mismatch, before showing stale suggestions.
		for candidate in options:
			if Compare.current_name(ui.career,candidate)==str(candidate["name"]): continue
			cache.clear()
			matches=ContactView.visible_options(ui.career,ProfileView.search(ui.career,cache,query))
			if matches.is_empty():
				results_note.text="Состав обновился. Уточни запрос."
				return
			last=floori(float(matches.size()-1)/per_page)
			current=clampi(requested,0,last)
			first=current*per_page
			options=matches.slice(first,mini(matches.size(),first+per_page))
			break
		search_state["viewer"]=Compare.viewer(ui.career)
		search_state["visible"]=options
		search_state["page"]=current
		var visible_count := options.size()
		results_note.text="Найдено: %d · показано: %d–%d"%[matches.size(),first+1,first+visible_count]
		result_pager.visible=last>0
		var prev := result_pager.get_node("DMProfilePrevResults") as Button
		var next := result_pager.get_node("DMProfileNextResults") as Button
		prev.disabled=current==0
		next.disabled=current==last
		# Six lightweight suggestions in two rows on a wide workspace. Keep
		# the real ItemList so arrows, Enter and the existing search route work.
		var available: float=maxf(180.0,UISizes.workspace_size(ui).x-50.0)
		results.max_columns=mini(visible_count,clampi(floori(available/425.0),1,3))
		results.fixed_column_width=floori(available/results.max_columns)-16
		for i in range(visible_count):
			results.add_item(str(options[i]["name"]),Art.portrait(str(options[i]["id"])))
			results.set_item_metadata(i,str(options[i]["id"]))
			results.set_item_tooltip(i,"Профиль DM: "+str(options[i]["name"]))
		results.custom_minimum_size.y=ceili(float(visible_count)/results.max_columns)*40+16
		results.show()
	studio_button(result_pager,"‹ Назад",func(): render_results.call(search.text,int(search_state["page"])-1),"DMProfilePrevResults")
	studio_button(result_pager,"Дальше ›",func(): render_results.call(search.text,int(search_state["page"])+1),"DMProfileNextResults")
	var fill := func(query: String): render_results.call(query,0)
	var open_result := func(index: int):
		if index<0 or index>=results.item_count or index>=search_state["visible"].size(): return
		var id := str(results.get_item_metadata(index))
		var option: Dictionary=search_state["visible"][index]
		if not is_same(c,ui.career) or search_state.get("viewer")!=Compare.viewer(ui.career) or id!=str(option["id"]) or Compare.current_name(ui.career,option)!=str(option["name"]) or ContactView.profile(ui.career,id).is_empty():
			cache.clear()
			fill.call(search.text)
			return
		search.clear()
		fill.call("")
		# Use the same route as nickname links; records browser history and
		# plays the platform animation. Defer so the result widget can finish.
		ui.call_deferred("_dm_open_platform_profile",id)
	search.text_changed.connect(fill)
	search.text_submitted.connect(func(_query: String):
		if results.item_count>0: open_result.call(0))
	results.item_selected.connect(open_result)
	# An obsolete saved route must not silently change the target to "you".
	render.call(selected)
