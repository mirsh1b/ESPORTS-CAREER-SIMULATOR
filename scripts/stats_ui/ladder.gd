extends "res://scripts/stats_ui/kit.gd"

static func _ladder_go(ui,page: int,pages: int) -> void:
	if ui.active_page!="LADDER": return
	ui.ladder_page=clampi(page,0,pages-1)
	ui._show_page("LADDER")

static func _ladder_navigation(ui,parent: Control,pages: int,total: int,own_rank: int,suffix: String) -> void:
	var ru: bool=ui.ui_language=="ru"
	var row := HFlowContainer.new()
	row.name="LadderNavigation"+suffix
	row.add_theme_constant_override("h_separation",7)
	row.add_theme_constant_override("v_separation",5)
	parent.add_child(row)
	var index := int(ui.ladder_page)
	var first := _ladder_button(ui,row,"«",func(): _ladder_go(ui,0,pages),"LadderFirst"+suffix,38)
	first.tooltip_text="Первая страница" if ru else "First page"
	first.disabled=index==0
	var prev := _ladder_button(ui,row,"‹ Назад" if ru else "‹ Previous",func(): _ladder_go(ui,index-1,pages),"LadderPrevious"+suffix,94)
	prev.disabled=index==0
	var start := index*LADDER_PAGE_SIZE+1 if total>0 else 0
	var end := mini((index+1)*LADDER_PAGE_SIZE,total)
	var counter: Label=ui._label(("Стр. %d / %d · %d–%d из %d" if ru else "Page %d / %d · %d–%d of %d")%[index+1,pages,start,end,total],13,WHITE,true)
	counter.name="LadderPageCounter"+suffix
	counter.autowrap_mode=TextServer.AUTOWRAP_OFF
	counter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(counter)
	var next := _ladder_button(ui,row,"Далее ›" if ru else "Next ›",func(): _ladder_go(ui,index+1,pages),"LadderNext"+suffix,94,true)
	next.disabled=index>=pages-1
	var last := _ladder_button(ui,row,"»",func(): _ladder_go(ui,pages-1,pages),"LadderLast"+suffix,38)
	last.tooltip_text="Последняя страница" if ru else "Last page"
	last.disabled=index>=pages-1
	var jump := SpinBox.new()
	jump.name="LadderPageJump"+suffix
	jump.min_value=1
	jump.max_value=pages
	jump.step=1
	jump.value=index+1
	jump.custom_minimum_size=Vector2(94,34)
	jump.tooltip_text="Номер страницы" if ru else "Page number"
	row.add_child(jump)
	_ladder_button(ui,row,"Перейти" if ru else "Go",func(): _ladder_go(ui,int(jump.value)-1,pages),"LadderGo"+suffix,85)
	var mine := _ladder_button(ui,row,"Моё место" if ru else "My position",func():
		ui.ladder_filter="ALL"
		ui.ladder_search=""
		ui.ladder_sort="ELO"
		ui.ladder_sort_ascending=false
		ui.ladder_page=maxi(0,floori(float(own_rank-1)/LADDER_PAGE_SIZE))
		ui._show_page("LADDER"),"LadderMyPosition"+suffix,110)
	mine.disabled=own_rank<=0

# Keep only the original global rank (zero based) and the selected sort key.
# The same ranked profiles back the page, the season rank and the filters.
static func _ladder_indices(ui, rankings: Array, season_ranks: Dictionary) -> Array[int]:
	var mode: String=ui.ladder_sort
	var ascending: bool=ui.ladder_sort_ascending
	var filter_by: String=ui.ladder_filter
	var term: String=ui.ladder_search.to_lower()
	var metric: String={"WIN RATE":"winrate","K/D":"kd","HS %":"hs","AVG KILLS":"avg_kills","ADR":"adr","RATING":"rating"}.get(mode,"")
	var detailed := mode not in ["ELO","LEVEL","SEASON ELO","MATCHES"]
	var sorting := mode!="ELO" or ascending
	var indices: Array[int]=[]
	var keys := PackedFloat64Array()
	if sorting: keys.resize(rankings.size())
	if mode=="SEASON ELO":
		# A filtered page still displays the global season rank.
		var season_order: Array[int]=[]
		var gains := PackedInt64Array()
		gains.resize(rankings.size())
		for i in range(rankings.size()):
			season_order.append(i)
			gains[i]=Rules.season_gain(ui.career,rankings[i])
			keys[i]=float(gains[i])
		season_order.sort_custom(func(a: int,b: int) -> bool:
			return gains[a]>gains[b] if gains[a]!=gains[b] else a<b)
		for i in range(season_order.size()):
			season_ranks[rankings[season_order[i]]["id"]]=i+1
	for i in range(rankings.size()):
		var profile: Dictionary=rankings[i]
		if not term.is_empty() and not str(profile["name"]).to_lower().contains(term): continue
		var elo := int(profile["elo"])
		if filter_by!="ALL" and GameData.tier_for_elo(elo)!=filter_by:
			var level := Rules.label(elo)
			if level!=filter_by and not (filter_by=="LVL 10" and level=="ELITE"): continue
		indices.append(i)
		if not sorting or mode=="SEASON ELO": continue
		if mode=="LEVEL": keys[i]=float(LevelBadge.level(elo))
		elif mode=="MATCHES": keys[i]=float(int(profile["matches"]))
		elif not metric.is_empty(): keys[i]=RecentStats.ladder_key(profile,metric)
		else: keys[i]=float(elo)
	if sorting:
		indices.sort_custom(func(a: int,b: int) -> bool:
			var av: float=keys[a]
			var bv: float=keys[b]
			if detailed and (av<0.0)!=(bv<0.0): return av>=0.0
			return (av<bv if ascending else av>bv) if av!=bv else a<b)
	return indices

static func build_ladder(ui) -> void:
	var career: Dictionary = ui.career
	var club_context:=ClubBadge.ui_context(career)
	# Global order already resolves Elo ties. Build full display rows only
	# for the visible page, including filtered and alternative orders.
	var direct: bool=ui.ladder_sort=="ELO" and not ui.ladder_sort_ascending and ui.ladder_filter=="ALL" and ui.ladder_search.is_empty()
	var rankings: Array = Stats.ranking_profiles(career)
	var own_rank := 0
	for i in range(rankings.size()):
		if rankings[i]["id"] == "you":
			own_rank = i+1
			break
	var title: Label=ui._label("EU  /  "+("ОБЩИЙ РЕЙТИНГ" if ui.ui_language=="ru" else "GLOBAL RANKINGS"),22,Color("#ff9251"),true)
	ui.page_container.add_child(title)
	var overview := _grid(ui.page_container, 4 if Design.width(ui)>=740.0 else 2)
	_metric(ui, overview, "GLOBAL RANK", ("#%d" % own_rank if own_rank>0 else "—"), ui._t("of %d players") % rankings.size())
	_metric(ui, overview, "YOUR ELO", str(int(career["elo"])), "Live rating")
	_metric(ui, overview, "TOP %", Stats.percent(own_rank, rankings.size()) if own_rank>0 else "—", "ELO rank percentile")
	_metric(ui, overview, "LEADER ELO", str(int(rankings[0]["elo"])) if not rankings.is_empty() else "—", str(rankings[0]["name"]) if not rankings.is_empty() else "—")
	var card: VBoxContainer = ui._card(ui.page_container, "PLAYER RANKINGS", "EU · Матчи за карьеру · WR / K/D / HS / ADR / рейтинг за последние 20 матчей" if ui.ui_language=="ru" else "EU · Career matches · WR / K/D / HS / ADR / rating: last 20 matches", 0)
	var controls := HFlowContainer.new()
	controls.add_theme_constant_override("h_separation",8)
	controls.add_theme_constant_override("v_separation",6)
	card.add_child(controls)
	controls.add_child(ui._label("ФИЛЬТР" if ui.ui_language=="ru" else "FILTER",11,MUTED,true))
	_picker(ui, controls, ["ALL", "ROOKIE", "SEMI-PRO", "T3", "T2", "T1", "LVL 1", "LVL 2", "LVL 3", "LVL 4", "LVL 5", "LVL 6", "LVL 7", "LVL 8", "LVL 9", "LVL 10", "ELITE"], ui.ladder_filter, func(value: String):
		ui.ladder_filter = value
		ui.ladder_page = 0
		ui._show_page("LADDER"))
	controls.add_child(ui._label("СОРТИРОВКА" if ui.ui_language=="ru" else "SORT",11,MUTED,true))
	_picker(ui,controls,["ELO","LEVEL","SEASON ELO","MATCHES","WIN RATE","K/D","HS %","ADR","RATING","AVG KILLS"],ui.ladder_sort,func(value: String): _ladder_sort(ui,value))
	_ladder_button(ui,controls,("По возрастанию ↑" if ui.ladder_sort_ascending else "По убыванию ↓") if ui.ui_language=="ru" else ("Ascending ↑" if ui.ladder_sort_ascending else "Descending ↓"),func(): _ladder_sort(ui,ui.ladder_sort,true),"LadderSortDirection",160)
	var search_controls := _row(card,8)
	var search := LineEdit.new()
	search.name = "FaceitLadderSearch"
	search.placeholder_text = ui._t("Find player")
	search.text = ui.ladder_search
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.custom_minimum_size = Vector2(145, 30)
	search.add_theme_font_size_override("font_size", 14)
	search_controls.add_child(search)
	var apply := func():
		ui.ladder_search = search.text.strip_edges()
		ui.ladder_page = 0
		ui._show_page("LADDER")
	search.text_submitted.connect(func(_value: String): apply.call())
	var search_button: Button = ui._button("SEARCH", apply, false)
	search_button.name = "FaceitLadderApply"
	search_button.custom_minimum_size.x=96
	search_controls.add_child(search_button)
	var reset_button: Button = ui._button("RESET", func():
		ui.ladder_search = ""
		ui.ladder_filter = "ALL"
		ui.ladder_sort = "ELO"
		ui.ladder_sort_ascending=false
		ui.ladder_page = 0
		ui._show_page("LADDER"), false)
	reset_button.name = "FaceitLadderReset"
	reset_button.custom_minimum_size.x=92
	search_controls.add_child(reset_button)
	_ladder_button(ui,controls,"FACEIT SEASON TOP 20",Callable(ui,"_show_page").bind("FACEIT_SEASON"),"LadderSeasonTop",155)
	var season_ranks := {}
	var indices: Array[int]=[]
	if not direct: indices=_ladder_indices(ui,rankings,season_ranks)
	var total := rankings.size() if direct else indices.size()
	var page_size := LADDER_PAGE_SIZE
	var pages := maxi(1, ceili(float(total) / float(page_size)))
	ui.ladder_page = clampi(int(ui.ladder_page), 0, pages - 1)
	_ladder_navigation(ui,card,pages,total,own_rank,"Top")
	var table := _grid(card, 11)
	table.set_meta("ladder", true)
	table.add_theme_constant_override("h_separation", 2)
	table.add_theme_constant_override("v_separation", 2)
	_ladder_header(ui,table)
	var offset := int(ui.ladder_page) * page_size
	for i in range(offset, mini(offset + page_size, total)):
		var source_index: int=i if direct else indices[i]
		var entry: Dictionary=Stats.ranking_row(career,rankings[source_index],source_index+1)
		var played := int(entry["matches"])
		var has_stats := int(entry["count"]) > 0
		var color := GREEN if entry["id"] == "you" else WHITE
		_cells(ui, table, ["#%d" % int(season_ranks[entry["id"]] if ui.ladder_sort == "SEASON ELO" else entry["rank"])], color)
		var player_button: Button = ui._profile_button(str(entry["id"]), str(entry["name"]) + (ui._t(" (YOU)") if entry["id"] == "you" else ""), 30,120,"",false,club_context)
		ClubBadge.attach_current(ui,player_button,str(entry["id"]),false,ClubBadge.INLINE_SIZE,club_context)
		player_button.custom_minimum_size = Vector2(190,32)
		player_button.add_theme_font_size_override("font_size",16)
		player_button.clip_text = true
		var row_tint := Editorial.SELF if entry["id"]=="you" else Editorial.rank_tint(int(entry["rank"]))
		player_button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		player_button.add_theme_color_override("font_color",row_tint if entry["id"]=="you" else WHITE)
		player_button.add_theme_stylebox_override("hover",Editorial.row_skin(row_tint,i,true))
		var person := World.profile(career,str(entry["id"]))
		var age := AgeUI.caption(person,int(career.get("day",1)),ui.ui_language)
		player_button.tooltip_text = AgeUI.append_caption(str(entry["name"]),person,int(career.get("day",1)),ui.ui_language)
		_player_cell(ui, table, player_button, bool(entry.get("potential_account_buyer", false)), float(LADDER_WIDTHS[1]), bool(entry.get("potential_smurf", false)), "", int(entry["elo"]), int(entry["rank"]))
		# Keep age and role on one baseline under the clickable nickname.
		var preferred := RoleDisplay.preferred(career if entry["id"]=="you" else person)
		var cell := table.get_child(table.get_child_count()-1) as Control
		var wrapper := VBoxContainer.new()
		wrapper.name="LadderPlayerIdentity"
		wrapper.custom_minimum_size.x=float(LADDER_WIDTHS[1])
		wrapper.size_flags_horizontal=Control.SIZE_FILL
		wrapper.add_theme_constant_override("separation",2)
		table.remove_child(cell)
		table.add_child(wrapper)
		wrapper.add_child(cell)
		var meta := HBoxContainer.new()
		meta.add_theme_constant_override("separation",8)
		wrapper.add_child(meta)
		if not age.is_empty():
			var age_label: Label=ui._label(age,12,MUTED,false)
			age_label.name="LadderPlayerAge"
			age_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			age_label.tooltip_text=AgeUI.hint(person,int(career.get("day",1)),ui.ui_language)
			meta.add_child(age_label)
		if preferred!="—":
			var role_label: Label=ui._label(preferred,12,RoleDisplay.ink(preferred),true)
			role_label.name="LadderPlayerRole"
			role_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			role_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			role_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			role_label.tooltip_text=RoleDisplay.hint(preferred,ui.ui_language=="ru",false)
			meta.add_child(role_label)
		_cells(ui, table, [str(LevelBadge.level(int(entry["elo"]))), str(int(entry["elo"])), "%+d" % int(entry["season_gain"]), str(played), "%.0f%%" % float(entry["winrate"]) if has_stats else "—", ("%.2f" % float(entry["kd"])) if bool(entry.get("kd_available",false)) else "—", "%.0f%%" % float(entry["hs"]) if has_stats else "—", "%.1f" % float(entry["adr"]) if float(entry["adr"]) >= 0.0 else "—", "%.2f" % float(entry["rating"]) if float(entry["rating"]) >= 0.0 else "—"], color)
		var kd_cell := table.get_child(table.get_child_count()-4) as Label
		if kd_cell!=null:
			kd_cell.tooltip_text=("Последние %d матчей: %d K / %d D" if ui.ui_language=="ru" else "Last %d matches: %d K / %d D")%[int(entry["count"]),int(entry["kills"]),int(entry["deaths"])]
			if int(entry["count"])<int(entry["sample_size"]): kd_cell.tooltip_text+="\n"+("Пропущены неполные записи." if ui.ui_language=="ru" else "Incomplete records excluded.")
			if int(entry["pre_count"])>0:
				var live_kd := "%.2f"%float(entry["live_kd"]) if bool(entry["live_kd_available"]) else "—"
				var pre_kd := "%.2f"%float(entry["pre_kd"]) if bool(entry["pre_kd_available"]) else "—"
				kd_cell.tooltip_text+="\n"+(("После старта: %d матчей · K/D %s\nПредыстория: %d матчей · K/D %s" if ui.ui_language=="ru" else "Since career start: %d matches · K/D %s\nPrehistory: %d matches · K/D %s")%[int(entry["live_count"]),live_kd,int(entry["pre_count"]),pre_kd])
	if total==0:
		card.add_child(ui._label("No matching players.", 14, MUTED, false))
	_ladder_navigation(ui,card,pages,total,own_rank,"Bottom")

static func _stat_label(ui,parent: Control,value: String,px: int=13,tint: Color=STAT_INK,strong: bool=false) -> Label:
	var label:=StatDesign.caption(ui,value,px,tint,strong)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	parent.add_child(label)
	return label

static func _stat_panel(ui,parent: Control,title: String) -> VBoxContainer:
	var body:=StatDesign.surface(parent,Color("#1a1e25"),Color("#333b47"),12,9)
	body.add_theme_constant_override("separation",7)
	if not title.is_empty(): _stat_label(ui,body,title,16,STAT_INK,true)
	return body

static func _stat_tile(ui,parent: Control,title: String,value: String,note: String,tint: Color,elo: int=-1) -> void:
	var body:=StatDesign.surface(parent,Color("#232a34"),Color("#343e4a"),9,6)
	body.add_theme_constant_override("separation",2)
	_stat_label(ui,body,title,12,STAT_MUTED,true)
	var line:=_row(body,5)
	if elo>=100: line.add_child(LevelBadge.make(elo,ui.ui_language=="ru",31.0))
	_stat_label(ui,line,value,25,tint,true)
	var hint:=_stat_label(ui,body,note,11,STAT_MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

static func _stat_pair(ui,parent: Control,title: String,value: String,tint: Color=STAT_INK) -> void:
	var row:=_row(parent,6)
	_stat_label(ui,row,title,13,STAT_MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_stat_label(ui,row,value,14,tint,true)

static func _stat_bar(parent: Control,value: float,tint: Color) -> void:
	var bar:=ProgressBar.new()
	bar.max_value=100
	bar.value=clampf(value,0,100)
	bar.show_percentage=false
	bar.custom_minimum_size.y=7
	bar.add_theme_stylebox_override("background",StatDesign.skin(Color("#353e4a"),Color("#353e4a"),0,0))
	bar.add_theme_stylebox_override("fill",StatDesign.skin(tint,tint,0,0))
	parent.add_child(bar)

static func _stat_band(parent: Control,wide: bool) -> BoxContainer:
	var band: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	band.add_theme_constant_override("separation",8)
	parent.add_child(band)
	return band

# The approved native view is also used by mockups/faceit_statistics/preview.tscn.
# The adapter reads the active account's saved counters; it never creates stats.
static func _faceit_stats_overview(ui,parent: Control,career: Dictionary,t: Dictionary) -> void:
	var played:=int(career["matches"])
	var wins:=int(career["wins"])
	var losses:=int(career["losses"])
	var known:=wins+losses
	var n:=int(t["matches"])
	var rounds:=int(t["rounds"])
	var kills:=int(t["kills"])
	var deaths:=int(t["deaths"])
	var elo:=int(career["elo"])
	var peak:=maxi(elo,int(career.get("peak_elo",elo)))
	var archive:=Schema.detailed_archive(career.get("match_archive",[]))
	var trend: Array=[]
	for entry in archive:
		var value:=float(entry["elo"])
		if is_finite(value): trend.append(value)
	var recent: Array=archive.slice(maxi(0,archive.size()-10))
	var deltas: Array=[]
	var outcomes: Array=[]
	var hints: Array=[]
	var change:=0
	var recent_wins:=0
	var rating_sum:=0.0
	var recent_kills:=0
	var recent_deaths:=0
	for entry in recent:
		var won:=bool(entry["won"])
		var delta:=int(entry["delta"])
		deltas.append(delta)
		outcomes.append(won)
		change+=delta
		recent_wins+=int(won)
		rating_sum+=float(entry["rating"])
		recent_kills+=int(entry["kills"])
		recent_deaths+=int(entry["deaths"])
		hints.append(str(entry["map"])+" · "+str(entry["score"]))
	var maps: Array=[]
	var map_data: Dictionary=career.get("map_stats",{})
	for map_name in Stats.MAPS:
		var bucket:=Stats.safe_stats(map_data.get(map_name,{}))
		var games:=int(bucket["matches"])
		if games<=0: continue
		maps.append([map_name,games,Stats.percent(bucket["wins"],games),Stats.ratio(bucket["kills"],bucket["deaths"]),ArchiveArt.map_art(map_name)])
	var count:=recent.size()
	var streak:=int(career.get("streak",0))
	var account_id:=StatisticsAccounts.active_id(career)
	var nickname:=StatisticsAccounts.nickname(career)
	var view:=StatisticsView.new()
	view.name="FaceitStatisticsDashboard"
	view.embedded=true
	view.available_width=Design.width(ui)
	view.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	view.set_data({
		"name":nickname,"elo":elo,"level":LevelBadge.level(elo),"level_texture":LevelBadge.texture(elo),
		"peak":peak,"to_peak":peak-elo,"peak_progress":100.0*float(elo)/maxf(1.0,float(peak)),
		"metrics":[["МАТЧИ",str(played),"%d W / %d L"%[wins,losses]],["ВИНРЕЙТ",Stats.percent(wins,known),"%d известных исходов"%known],["RATING",Stats.ratio(float(t["rating_sum"]),n),"Все версии рейтинга"],["K/D",Stats.ratio(kills,deaths),"%d K / %d D"%[kills,deaths]],["ADR",Stats.ratio(float(t["damage"]),rounds),"Урон за раунд"],["HS%",Stats.percent(float(t["headshots"]),kills),"Доля хедшотов"]],
		"trend":trend,"recent":deltas,"recent_won":outcomes,"recent_hints":hints,
		"wins":wins,"losses":losses,"known_results":known,"winrate":100.0*float(wins)/known if known>0 else 0.0,
		"form":"%s Rating · %s K/D"%[Stats.ratio(rating_sum,count),Stats.ratio(recent_kills,recent_deaths)] if count>0 else "—",
		"recent_wr":Stats.percent(recent_wins,count),"change":"%+d"%change if count>0 else "—",
		"change_value":change,"streak":"%d %s"%[absi(streak),"W" if streak>0 else "L"] if streak!=0 else "—",
		"maps":maps,"records":[["Макс. убийств",str(int(t["best_kills"])) if n>0 else "—"],["Лучший рейтинг","%.2f"%float(t["best_rating"]) if n>0 else "—"],["MVP",str(int(t["mvps"]))],["Раунды",str(rounds)],["KAS",Stats.percent(float(t["kas"]),rounds)],["CT · WR",Stats.side_percent(t,"ct")],["T · WR",Stats.side_percent(t,"t")]],
		"coverage":"Подробные данные: %d / %d матчей · отсутствующие результаты не восстанавливаются."%[n,played]})
	view.section_requested.connect(func(section: String):
		var routes: Dictionary={"Обзор":"SUMMARY","Динамика ELO":"ELO_TREND","Показатели":"DETAILS","Рекорды":"RECORDS","Карты":"MAPS","Последний матч":"LAST"}
		if routes.has(section): ui._select_page_section(str(routes[section])))
	view.match_requested.connect(func(index: int):
		if index<0 or index>=recent.size() or StatisticsAccounts.active_id(ui.career)!=account_id or not StatisticsAccounts.signed_in(ui.career): return
		var timed:=MatchDetails.timed_entry(ui.career,"you",recent[index])
		MatchDetails.open(ui,{"id":"you","name":nickname},timed))
	parent.add_child(view)
