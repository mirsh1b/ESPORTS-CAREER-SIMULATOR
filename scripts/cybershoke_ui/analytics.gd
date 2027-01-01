extends "res://scripts/cybershoke_ui/kit.gd"

static func _group_name(ui,key: String) -> String:
	var ru: String = {"AGGRESSIVE":"Агрессивные","SNIPER":"Снайперы (AWP)","PASSIVE":"Позиционные / пассивные","PRO":"Профессионалы","PEER":"Близкий ELO (±200)"}.get(key,key)
	var en: String = {"AGGRESSIVE":"Aggressive","SNIPER":"Snipers (AWP)","PASSIVE":"Positional / passive","PRO":"Professionals","PEER":"Similar Elo (±200)"}.get(key,key)
	return localize(ui,ru,en)

static func _analysis_month_title(key: String) -> String:
	var parts: PackedStringArray = key.split("-")
	if parts.size()!=2: return key
	var names := ["Январь","Февраль","Март","Апрель","Май","Июнь","Июль","Август","Сентябрь","Октябрь","Ноябрь","Декабрь"]
	var month := clampi(int(parts[1]),1,12)
	return "%s %s" % [names[month-1],parts[0]]

static func _analysis_period_picker(ui,parent: Control,selected: String,months: Array) -> OptionButton:
	var picker := OptionButton.new()
	picker.name="DMMatchupPeriod"
	studio_picker(picker,238)
	picker.size_flags_horizontal=Control.SIZE_FILL
	picker.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	picker.add_theme_font_size_override("font_size",16)
	picker.add_item("Все время")
	picker.set_item_metadata(0,"ALL")
	var selected_index := 0
	for raw_key in months:
		var key := str(raw_key)
		picker.add_item(_analysis_month_title(key))
		var index := picker.item_count-1
		picker.set_item_metadata(index,key)
		if key==selected: selected_index=index
	if months.is_empty():
		picker.add_item("Месяцы появятся позже")
		picker.set_item_metadata(1,"")
		picker.set_item_disabled(1,true)
		picker.tooltip_text="В старых сохранениях общий итог сохранён без дат отдельных дуэлей. Точная помесячная разбивка начнётся с новых матчей."
	else:
		picker.tooltip_text="Выбери всю историю или отдельный календарный месяц."
	picker.select(selected_index)
	picker.item_selected.connect(func(index: int) -> void:
		var next_period := str(picker.get_item_metadata(index))
		if next_period.is_empty(): return
		ui.set_meta("dm_matchup_period",next_period)
		ui.call("_dm_tab","ANALYTICS")
	)
	parent.add_child(picker)
	return picker

static func _build_duel_analytics(ui,root: Control,ledger: Dictionary) -> void:
	var width: float = UISizes.workspace_size(ui).x
	var months := DuelStats.month_keys(ledger)
	var period_key := str(ui.get_meta("dm_matchup_period","ALL"))
	if period_key!="ALL" and not months.has(period_key):
		period_key="ALL"
		ui.set_meta("dm_matchup_period","ALL")
	var totals := RivalView.analysis(DuelStats.period(ledger,period_key))
	var lifetime := totals if period_key=="ALL" else RivalView.analysis(DuelStats.period(ledger,"ALL"))
	var all: Array = totals.get("ALL",[0,0])
	var duel_count := int(all[0])+int(all[1])
	var lifetime_pair: Array = lifetime.get("ALL",[0,0])
	var lifetime_count := int(lifetime_pair[0])+int(lifetime_pair[1])
	var monthly_pair := [0,0]
	for month_key_value in months:
		var month_all := RivalView.pair(DuelStats.period(ledger,str(month_key_value)).get("ALL"))
		if month_all.is_empty(): continue
		monthly_pair[0]+=int(month_all[0])
		monthly_pair[1]+=int(month_all[1])
	var monthly_count := int(monthly_pair[0])+int(monthly_pair[1])
	var legacy_duels := maxi(0,lifetime_count-monthly_count)
	var win_rate := 100.0*float(all[0])/maxi(1,duel_count)
	var win_rate_text := "—"
	if duel_count>0:
		win_rate_text="%.1f%%"%win_rate
	var kd_text := DMScores.ratio(int(all[0]),int(all[1]))
	var period_caption := "Вся сохранённая история" if period_key=="ALL" else _analysis_month_title(period_key)

	var hero := studio_panel(root)
	var overview := studio_layout(ui,hero)
	var intro := stack(overview,5)
	Studio.title(intro,"Разбор дуэлей","Эффективность против разных соперников")
	if overview is HBoxContainer: intro.size_flags_stretch_ratio=1.45
	Studio.metric(overview,"Дуэли",DuelStats.format_count(duel_count) if totals.has("ALL") else "—",WHITE,24)
	Studio.metric(overview,"Победы / поражения","%d / %d"%[int(all[0]),int(all[1])] if totals.has("ALL") else "—",WHITE,24)
	Studio.metric(overview,"Доля побед",win_rate_text,GREEN,24)
	Studio.metric(overview,"K/D",kd_text,ICE,24)
	_analysis_period_picker(ui,overview,period_key,months)

	var layout := studio_layout(ui,root)
	var box := studio_panel(layout)
	box.name="DMOpponentAnalysis"
	if layout is HBoxContainer: box.get_parent().size_flags_stretch_ratio=0.8
	Studio.title(box,"Группы соперников",period_caption+" · ELO и стиль на момент дуэли")
	if legacy_duels>0:
		var note := "%s дуэлей без дат входят в общий итог."%DuelStats.format_count(legacy_duels) if period_key=="ALL" else "Дуэли без дат доступны только в общем итоге."
		box.add_child(label(note,15,Studio.GOLD,true))
	if months.is_empty() and lifetime_count>0:
		box.add_child(label("Месячная статистика появится после новых DM-сессий.",15,MUTED,true))
	var rec := DuelStats.recommendation(totals) if duel_count>0 else ""
	if duel_count<=0:
		Studio.empty(box,ui,"DMDuelsEmpty","Дуэлей пока нет","Заверши тренировку или выбери другой период.")
		Studio.copy(box,"Как появится разбор",18,WHITE,true)
		Studio.copy(box,"После тренировки увидишь долю побед и K/D против каждой группы. Для рекомендации нужно не меньше 60 дуэлей в группе.",16,MUTED,false,true)
	else:
		for key in DuelStats.GROUPS:
			var pair: Array=totals.get(key,[0,0])
			var n := int(pair[0])+int(pair[1])
			var category_rate := 100.0*float(pair[0])/maxi(1,n)
			var tint := MUTED if n<60 else (GREEN if int(pair[0])>=int(pair[1]) else Studio.GOLD)
			var category := Studio.tile(box,ALT,11,Studio.GOLD if key==rec else EDGE)
			var heading := row(category)
			var group := server_strong(_group_name(ui,key),18,WHITE,true)
			group.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			heading.add_child(group)
			Studio.copy(heading,"%.1f%%"%category_rate if n>0 else "—",22,tint,true)
			var line := row(category)
			var message := "%d побед   ·   %d поражений   ·   K/D %s"%[int(pair[0]),int(pair[1]),DMScores.ratio(int(pair[0]),int(pair[1]))] if n>0 else "Нет записанных дуэлей"
			Studio.copy(line,message,15,MUTED,false,true)
			Studio.copy(line,"%d из 60 дуэлей"%n if n<60 else "%s дуэлей"%DuelStats.format_count(n),15,tint,true)
			var progress := studio_bar(category,category_rate/100.0,tint)
			progress.tooltip_text="Доля выигранных дуэлей: %.1f%%"%category_rate if n>0 else "Нет измерений"
		box.add_child(label("Группы пересекаются. Для сравнения нужно хотя бы 60 дуэлей в группе.",15,MUTED,true))
		if rec.is_empty():
			var observed := false
			for key in DuelStats.GROUPS:
				var recorded: Array=totals.get(key,[0,0])
				if int(recorded[0])+int(recorded[1])>=60: observed=true
			var message := "В группах с достаточной выборкой нет доли побед ниже 45%." if observed else "Данных для рекомендации пока недостаточно."
			box.add_child(label(message,16,MUTED,true))
		else:
			var hint := Studio.tile(box,Color("#302719"),11,Color("#584326"))
			Studio.copy(hint,"Обрати внимание: "+_group_name(ui,rec),18,Studio.GOLD,true,true)
			Studio.copy(hint,"Сравни следующую тренировку с этим периодом: отличаются ли доля побед и K/D?",15,WHITE,false,true)

	var rivals := RivalView.prepare(ui.career,ledger.get("rivalries"))
	var ids := rivals.keys()
	var saved: Dictionary=ui.get_meta("dm_rival_filters",{})
	var viewer := Compare.viewer(ui.career)
	if saved.get("viewer",[])!=viewer: saved={"viewer":viewer}
	ui.set_meta("dm_rival_filters",saved)
	var sorted := {}
	var rival_box := studio_panel(layout)
	rival_box.name="DMRivalries"
	var rival_heading := row(rival_box,8)
	Studio.title(rival_heading,"Личные противостояния","За всё сохранённое время. Выбранный месяц на этот раздел не влияет.")
	rival_heading.tooltip_text="Показаны доступные соперники. История без совпадающего публичного ника не привязывается к новому профилю."
	var amount := Studio.copy(rival_heading,"Соперников: %d"%ids.size(),16,ICE,true)
	Studio.copy(rival_box,"От двух встреч. Встреча — от %d дуэлей с одним игроком за тренировку. В личный счёт входят и более короткие сессии."%DuelStats.MIN_DUELS,14,MUTED,false,true)
	if ids.is_empty():
		# No candidate can become visible until the next page refresh.
		# Avoid constructing the hidden comparison, portraits and search.
		Studio.empty(rival_box,ui,"DMRivalEmpty","Нет повторных встреч","Здесь увидишь счёт личных встреч и последние результаты против одного игрока.",false)
		Studio.copy(rival_box,"Где найти игроков",18,WHITE,true)
		var entry := row(rival_box)
		Studio.copy(entry,"Уже знаешь ник? В профилях DM можно посмотреть историю игрока до следующей встречи.",16,MUTED,false,true)
		var directory := studio_button(entry,"Профили DM  ›",Callable(ui,"_dm_tab").bind("PROFILES"),"DMRivalDirectory")
		directory.size_flags_horizontal=Control.SIZE_FILL
		directory.custom_minimum_size.x=168
		directory.disabled=ui.activity_busy or ui.match_busy
		return
	var search := studio_field(LineEdit.new())
	search.name="DMRivalSearch"
	search.text=str(saved.get("query",""))
	search.placeholder_text="Найти соперника по нику"
	search.clear_button_enabled=true
	search.custom_minimum_size.y=43
	search.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	search.add_theme_font_size_override("font_size",16)
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.add_theme_stylebox_override("normal",style(BG,EDGE,8))
	var filters: BoxContainer = HBoxContainer.new() if width>=640 else VBoxContainer.new()
	filters.add_theme_constant_override("separation",7)
	rival_box.add_child(filters)
	filters.add_child(search)
	var picker := studio_picker(OptionButton.new())
	picker.name="DMRivalPicker"
	picker.clip_text=true
	picker.custom_minimum_size.y=43
	picker.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	picker.add_theme_font_size_override("font_size",16)
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	picker.add_theme_stylebox_override("normal",style(BG,EDGE,8))
	picker.add_theme_stylebox_override("hover",style(Color("#1b353b"),STUDIO_ICE,8))
	filters.add_child(picker)
	picker.size_flags_stretch_ratio=1.5
	var sort_picker := studio_picker(OptionButton.new(),190)
	sort_picker.name="DMRivalSort"
	sort_picker.add_item("Больше дуэлей")
	sort_picker.add_item("Больше встреч")
	sort_picker.add_item("Недавно встречались")
	sort_picker.add_item("По нику")
	sort_picker.select(clampi(int(saved.get("sort",0)),0,sort_picker.item_count-1))
	sort_picker.custom_minimum_size=Vector2(232,43) if width>=640 else Vector2(0,43)
	sort_picker.add_theme_font_size_override("font_size",16)
	sort_picker.size_flags_horizontal=Control.SIZE_FILL
	sort_picker.tooltip_text="Порядок списка соперников. По умолчанию — общее число дуэлей."
	filters.add_child(sort_picker)
	var pages := studio_picker(OptionButton.new(),154)
	pages.name="DMRivalPage"
	pages.clip_text=true
	pages.size_flags_horizontal=Control.SIZE_SHRINK_END
	pages.tooltip_text="Страницы сохранённых противостояний"
	pages.hide()
	rival_box.add_child(pages)
	var empty := Studio.empty(rival_box,ui,"DMRivalEmpty","Соперник не найден","Проверь ник или очисти строку поиска.",false)
	var results := stack(rival_box,8)
	var duel_card := studio_panel(results,ALT,EDGE,14)
	var matchup := row(duel_card,10)
	matchup.alignment=BoxContainer.ALIGNMENT_CENTER
	var compact_matchup: bool = width<520
	var avatar_dimension := 54 if compact_matchup else 112
	# Only the active account's rating is displayed. Reading the full
	# FACEIT profile here would also normalize social and training data.
	var own_elo := int(ui.career.get("elo",650))
	var own_side := stack(matchup,4)
	own_side.alignment=BoxContainer.ALIGNMENT_CENTER
	own_side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var own_avatar := studio_portrait(own_side,ui.career,"you",avatar_dimension)
	own_avatar.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var own_caption := server_strong(str(ui.career.get("player_name","Ты")),18,GREEN)
	own_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	own_side.add_child(own_caption)
	var own_rating := row(own_side,3)
	own_rating.alignment=BoxContainer.ALIGNMENT_CENTER
	if own_elo>0:
		var own_badge: TextureRect=LevelBadge.make(own_elo,true,24,0,24)
		own_badge.name="DMRivalOwnFaceitBadge"
		own_rating.add_child(own_badge)
	var own_elo_label := label("%d ELO"%own_elo if own_elo>0 else "ELO —",15,STUDIO_MINT,true)
	own_elo_label.name="DMRivalOwnElo"
	own_rating.add_child(own_elo_label)
	var center := stack(matchup,4)
	center.alignment=BoxContainer.ALIGNMENT_CENTER
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.custom_minimum_size.x=0 if compact_matchup else 150
	var center_tag := server_strong("ЛИЧНЫЕ ВСТРЕЧИ",14,STUDIO_MUTE)
	center_tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(center_tag)
	var score := server_strong("— : —",28 if compact_matchup else 41,WHITE,true)
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(score)
	var kd_label := server_strong("",20,GREEN)
	kd_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(kd_label)
	var enemy_side := stack(matchup,4)
	enemy_side.alignment=BoxContainer.ALIGNMENT_CENTER
	enemy_side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var enemy := TextureRect.new()
	enemy.name="DMRivalAvatar"
	enemy.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	enemy.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	enemy.custom_minimum_size=Vector2(avatar_dimension,avatar_dimension)
	enemy.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	enemy_side.add_child(enemy)
	var enemy_caption := server_strong("Соперник",18,ICE)
	enemy_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	enemy_side.add_child(enemy_caption)
	var enemy_rating := row(enemy_side,3)
	enemy_rating.alignment=BoxContainer.ALIGNMENT_CENTER
	# This ledger records no historical FACEIT score or account identity.
	# Do not replace it with the current owner's ELO or account avatar.
	var enemy_elo_label := label("ELO —",15,ICE,true)
	enemy_elo_label.name="DMRivalElo"
	enemy_elo_label.tooltip_text="Рейтинг ELO на момент встречи не сохранился."
	enemy_rating.add_child(enemy_elo_label)
	var trend := label("",16,WHITE,true)
	trend.name="DMRivalTrend"
	duel_card.add_child(trend)
	var detail := server_strong("",17,STUDIO_MUTE,true)
	detail.name="DMRivalDelta"
	duel_card.add_child(detail)
	var share := ProgressBar.new()
	share.name="DMRivalWinShare"
	share.max_value=100
	share.step=0.0
	share.show_percentage=false
	share.custom_minimum_size.y=10
	share.add_theme_stylebox_override("background",style(Color("#202e36"),Color("#202e36"),0))
	share.add_theme_stylebox_override("fill",style(STUDIO_MINT,STUDIO_MINT,0))
	duel_card.add_child(share)
	var recent_heading := Studio.copy(results,"Последние зачётные встречи",18,WHITE,true,true)
	var recent_table := _table(results,["Дата","K","D","K/D"],"DMRivalRecent",230)
	studio_tree(recent_table)
	recent_table.add_theme_constant_override("v_separation",4)
	var same_viewer := func() -> bool:
		return is_same(ui.career.get("cybershoke"),ledger) and Compare.viewer(ui.career)==viewer
	var stale := func():
		results.hide()
		picker.clear()
		picker.disabled=true
		pages.hide()
		empty.show()
		amount.text="Обнови поиск"
		enemy.texture=null
		enemy_caption.text="—"
		enemy_caption.tooltip_text=""
		saved.erase("id")
	var open_profile := func():
		if picker.selected<0 or not same_viewer.call():
			stale.call()
			return
		var id := str(picker.get_item_metadata(picker.selected))
		var record: Dictionary=rivals.get(id,{})
		if not record.get("available",false): return
		var person := ContactView.profile(ui.career,id)
		if person.is_empty() or str(person["name"]).strip_edges()!=record["name"]:
			stale.call()
			return
		ui._dm_open_platform_profile(id)
	var profile_button := studio_button(results,"Профиль соперника  ›",open_profile,"DMRivalProfile",true)
	profile_button.custom_minimum_size.y=44
	profile_button.add_theme_font_size_override("font_size",17)
	var render := func(i: int):
		if i<0 or i>=picker.item_count: return
		var id := str(picker.get_item_metadata(i))
		var r: Dictionary = rivals[id]
		saved["id"]=id
		var available := bool(r["available"])
		own_avatar.show()
		enemy.visible=available
		enemy.texture=Art.portrait(id) if available else null
		enemy_caption.text=str(r["name"])
		enemy_caption.tooltip_text=enemy_caption.text
		score.text="%d : %d"%[int(r["k"]),int(r["d"])]
		kd_label.text=DMScores.ratio(int(r["k"]),int(r["d"]))+" K/D"
		kd_label.tooltip_text="Без смертей K/D не считается." if int(r["d"])==0 else ""
		_stable_ink(kd_label,MUTED if int(r["d"])==0 else (STUDIO_MINT if int(r["k"])>=int(r["d"]) else Color("#f0a77f")))
		var encounters := int(r["k"])+int(r["d"])
		share.value=100.0*float(r["k"])/maxi(1,encounters)
		var last_date := Calendar.date_text(int(r["last_day"])) if int(r["last_day"])>0 else "—"
		trend.text="Встреч: %d · Дуэлей: %d · Победы: %.1f%% · Последняя сессия: %s"%[int(r["meetings"]),encounters,share.value,last_date]
		profile_button.disabled=not available
		SharedSkin.set_button_hint(profile_button,"Публичный ник в этой записи не подтверждён. Сохранился только результат." if not available else "")
		recent_table.clear()
		var recent_root := recent_table.create_item()
		var recent_rows: Array=r.get("recent",[])
		recent_heading.text="Последние зачётные встречи" if not recent_rows.is_empty() else "Детали встреч не сохранились"
		recent_table.visible=not recent_rows.is_empty()
		for j in range(recent_rows.size()-1,maxi(-1,recent_rows.size()-6),-1):
			var sample: Array=recent_rows[j]
			var item := recent_table.create_item(recent_root)
			var cells := [Calendar.date_text(int(sample[2])),str(int(sample[0])),str(int(sample[1])),DMScores.ratio(int(sample[0]),int(sample[1]))]
			for col in range(cells.size()): _cell(item,col,cells[col])
		detail.add_theme_color_override("font_color",MUTED)
		if int(r["meetings"])>=10 and r["early"].size()==5 and recent_rows.size()==5:
			var first := DuelStats.sample_sum(r["early"])
			var recent := DuelStats.sample_sum(r["recent"])
			var before := float(first[0])/maxi(1,int(first[0])+int(first[1]))
			var after := float(recent[0])/maxi(1,int(recent[0])+int(recent[1]))
			detail.text="Первые 5 / последние 5: K/D %s → %s   ·   Победы %.1f%% → %.1f%%"%[DMScores.ratio(int(first[0]),int(first[1])),DMScores.ratio(int(recent[0]),int(recent[1])),before*100.0,after*100.0]
			if not is_equal_approx(before,after):
				detail.add_theme_color_override("font_color",Color("#74e3cf") if after>before else Color("#e8a579"))
		else:
			detail.text="Динамика: после 10 встреч" if int(r["meetings"])<10 else "Для сравнения не хватает данных о первых или последних пяти встречах."
	var fill := func(query: String,requested: int):
		var sort_mode := sort_picker.selected
		if not sorted.has(sort_mode): sorted[sort_mode]=RivalView.sorted_ids(rivals,sort_mode)
		if not same_viewer.call():
			stale.call()
			return
		var visible := RivalView.visible_ids(ui.career,rivals,sorted[sort_mode])
		var matches := RivalView.search(visible,rivals,query)
		saved["query"]=query
		saved["sort"]=sort_mode
		var count := matches.size()
		var page_count := ceili(float(count)/RivalView.PAGE)
		var page := clampi(requested,0,maxi(0,page_count-1))
		var selected_index := 0
		if requested<0:
			var position := matches.find(str(saved.get("id","")))
			if position>=0:
				page=floori(float(position)/RivalView.PAGE)
				selected_index=position%RivalView.PAGE
		pages.clear()
		pages.visible=page_count>1
		if pages.visible:
			for n in range(page_count):
				pages.add_item("%d–%d / %d"%[n*RivalView.PAGE+1,mini(count,(n+1)*RivalView.PAGE),count])
			pages.select(page)
		amount.text="Соперников: %d"%count if count==visible.size() else "Найдено: %d / %d"%[count,visible.size()]
		picker.clear()
		var first_index := page*RivalView.PAGE
		for i in range(first_index,mini(count,first_index+RivalView.PAGE)):
			var id := str(matches[i])
			var r: Dictionary=rivals[id]
			picker.add_item(str(r["caption"]))
			var item_index := picker.item_count-1
			picker.set_item_metadata(item_index,id)
			picker.set_item_tooltip(item_index,str(r["caption"]))
		picker.disabled=picker.item_count==0
		sort_picker.disabled=visible.is_empty()
		filters.visible=not visible.is_empty()
		empty.visible=picker.item_count==0
		results.visible=picker.item_count>0
		if picker.item_count>0:
			picker.select(selected_index if selected_index>=0 else 0)
			render.call(picker.selected)
		else:
			enemy_caption.text="—"
			score.text="—"
			kd_label.text=""
			enemy.texture=null
			enemy_caption.tooltip_text=""
			own_avatar.hide()
			enemy.hide()
			trend.text="Попробуйте другой никнейм."
			detail.text=""
			share.value=0
			recent_table.clear()
			profile_button.disabled=true
	search.text_changed.connect(func(query: String): fill.call(query,-1))
	sort_picker.item_selected.connect(func(_index: int): fill.call(search.text,-1))
	pages.item_selected.connect(func(index: int): fill.call(search.text,index))
	picker.item_selected.connect(func(i: int):
		if i<0 or i>=picker.item_count: return
		var chosen := str(picker.get_item_metadata(i))
		if not same_viewer.call() or RivalView.visible_ids(ui.career,rivals,[chosen]).is_empty():
			stale.call()
			return
		render.call(i))
	fill.call(search.text,-1)
