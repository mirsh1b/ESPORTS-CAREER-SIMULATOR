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

const LadderOrder=preload("res://scripts/roster_lookup.gd")
const Leaders=preload("res://scripts/stats_ui/ladder_leaders.gd")

# Keep only the best visible accounts, in the same ELO/ID order as the
# full ladder. Do not reorder or hold references to the career roster.
static func first_page(entries: Array,own_elo: int) -> Dictionary:
	var top: Array=[]
	var mine:={"id":"you","elo":own_elo}
	var signed_in:=false
	var rank:=1
	for p in entries:
		if p.id=="you": signed_in=true
		elif LadderOrder.precedes(p,mine): rank+=1
		if top.size()==LADDER_PAGE_SIZE and not LadderOrder.precedes(p,top.back()): continue
		top.insert(top.bsearch_custom(p,LadderOrder.precedes),p)
		if top.size()>LADDER_PAGE_SIZE: top.pop_back()
	return {"top":top,"own_rank":rank if signed_in else 0}

static func build_ladder(ui) -> void:
	var direct: bool=ui.ladder_sort=="ELO" and not ui.ladder_sort_ascending and ui.ladder_filter=="ALL" and ui.ladder_search.is_empty()
	var indices: Array[int]=[]
	var restored: bool=ui.get("startup_complete")==true
	if restored and direct and ui.ladder_page==0:
		var entries:=World.account_entries(ui.career)
		var page:=first_page(entries,int(ui.career.get("elo",650)))
		Leaders.build(ui,page.top,indices,{},true,page.own_rank,entries.size())
		return
	# Later pages, filters and alternative orders need the full global ranks.
	var rankings: Array=World.account_ladder(ui.career) if restored else Stats.ranking_profiles(ui.career)
	var own_rank:=0
	for i in range(rankings.size()):
		if rankings[i]["id"]=="you":
			own_rank=i+1
			break
	var season_ranks: Dictionary={}
	if not direct: indices=_ladder_indices(ui,rankings,season_ranks)
	Leaders.build(ui,rankings,indices,season_ranks,direct,own_rank,rankings.size())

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
