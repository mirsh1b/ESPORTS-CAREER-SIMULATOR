extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const ResultBadge=preload("res://scripts/match_result_badge.gd")
const RankedGrief=preload("res://scripts/ranked_grief.gd")
const Editorial = preload("res://scripts/profile_editorial.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const NPCParties = preload("res://scripts/npc_parties.gd")
const MatchParties = preload("res://scripts/match_party_snapshot.gd")

const Stats = preload("res://scripts/career_stats.gd")
const GameData = preload("res://scripts/game_data.gd")
const RecentStats = preload("res://scripts/faceit_recent_stats.gd")
const StatisticsView = preload("res://scripts/faceit_statistics_view.gd")
const StatisticsAccounts = preload("res://scripts/faceit_accounts.gd")
const RatingPanel = preload("res://scripts/rating_performance_ui.gd")
const Layout = preload("res://scripts/interface_ui.gd")
const Design = preload("res://scripts/cyber_design.gd")
const Schema = preload("res://scripts/save_schema.gd")
const EloGraph = preload("res://scripts/elo_graph.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const World = preload("res://scripts/faceit_world.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const WARNING := Color("#f4bd63")
const GREEN := Color(0.76, 0.96, 0.28)
const WHITE := Color(0.91, 0.94, 0.97)
const MUTED := Color(0.60, 0.65, 0.71)
const RED := Color(0.96, 0.31, 0.34)
const LADDER_PAGE_SIZE := 10
const LADDER_WIDTHS := [58,224,70,80,85,80,76,66,70,72,86]

static func _picker(ui, parent: Control, options: Array, current: String, on_change: Callable) -> void:
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(130, 30)
	picker.add_theme_font_size_override("font_size", 14)
	for option in options:
		picker.add_item(ui._t(str(option)))
	picker.select(maxi(0, options.find(current)))
	picker.item_selected.connect(func(index: int): on_change.call(str(options[index])))
	parent.add_child(picker)

static func _row(parent: Control, gap: int = 12) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

static func _grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	if columns>=9:
		var pager := preload("res://scripts/column_pager.gd").new()
		pager.name = "WideDataTable"
		parent.add_child(pager)
		pager.setup(grid)
	else:
		parent.add_child(grid)
	return grid

static func _player_cell(ui, table: GridContainer, profile: Button, flagged: bool, width: float, smurf: bool = false, prospect: String = "", elo: int = -1, rank: int = 0,grief_text: String="",grief_tooltip: String="") -> void:
	if not flagged and not smurf and prospect.is_empty() and grief_text.is_empty():
		LevelBadge.attach(table,profile,elo,ui.ui_language=="ru",width,20.0,rank)
		return
	var stack := VBoxContainer.new()
	stack.custom_minimum_size.x = width
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 2)
	table.add_child(stack)
	LevelBadge.attach(stack,profile,elo,ui.ui_language=="ru",width,20.0,rank)
	if not prospect.is_empty():
		var badge: Label = ui._label(Attributes.prospect_label(prospect,ui.ui_language),11,Attributes.prospect_color(prospect),true)
		badge.name = "TalentBadge"
		badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		badge.tooltip_text = Attributes.prospect_hint(prospect,ui.ui_language)
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		stack.add_child(badge)
	if not grief_text.is_empty():
		var marker: Label=ui._label(grief_text,10,Color("#ff6666"),true)
		marker.name="ConfirmedGriefBadge"
		marker.autowrap_mode=TextServer.AUTOWRAP_OFF
		marker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		marker.tooltip_text=grief_tooltip
		marker.mouse_filter=Control.MOUSE_FILTER_PASS
		stack.add_child(marker)
	if not flagged and not smurf:
		return
	var warning: Label = ui._label(World.ACCOUNT_BUYER_LABEL if flagged else "Возможный смурф", 9, WARNING, true)
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.tooltip_text = ui._t("High Elo, low recent performance. Not proof." if flagged else "Unusually strong recent results for this account. Not proof.")
	warning.mouse_filter = Control.MOUSE_FILTER_PASS
	stack.add_child(warning)

const MatchDetails = preload("res://scripts/profile_match_details_ui.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")

static func _cells(ui, table: GridContainer, values: Array, color: Color = WHITE, heading: bool = false, profile_id: String = "", flagged: bool = false, smurf: bool = false, prospect: String = "", elo: int = -1, rank: int = 0, match_entry: Dictionary = {},grief_text: String="",grief_tooltip: String="") -> void:
	for i in range(values.size()):
		if i==0 and not match_entry.is_empty():
			var timed:=MatchDetails.timed_entry(ui.career,"you",match_entry)
			var caption:=str(values[i])+" ›\n"+MatchDate.interval(timed,ui.ui_language=="ru")
			var party: Dictionary=timed.get("_history_party",{})
			if not party.is_empty(): caption+=" · "+MatchParties.short_label(party,ui.ui_language=="ru")
			var b: Button = ui._button(caption,Callable(MatchDetails.open).bind(ui,{"id":"you","name":ui.career.get("player_name","You")},timed),false)
			b.custom_minimum_size.y = 56
			b.add_theme_font_size_override("font_size",12)
			b.tooltip_text=MatchDate.description(timed,ui.ui_language=="ru")
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			table.add_child(b)
			continue
		if not profile_id.is_empty() and not heading and table.columns == 11 and i == 0:
			var profile: Button = ui._profile_button(profile_id, str(values[i]), 24, 151)
			ClubBadge.attach(ui,profile,str(table.get_meta("recorded_club","")),ClubBadge.INLINE_SIZE,true)
			profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_player_cell(ui, table, profile, flagged, 151.0, smurf, prospect, elo, rank,grief_text,grief_tooltip)
			continue
		var label: Label = ui._label(str(values[i]), 11 if heading else 12, MUTED if heading else color, true)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.y = 21
		if table.columns == 11:
			var widths: Array = LADDER_WIDTHS if table.has_meta("ladder") else [151, 82, 38, 38, 38, 48, 58, 55, 60, 48, 65]
			var column := table.get_child_count() % table.columns
			label.custom_minimum_size.x = float(widths[column])
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			label.tooltip_text = str(values[i])
			label.mouse_filter = Control.MOUSE_FILTER_PASS
			if column >= (3 if table.has_meta("ladder") else 2):
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if table.columns>=9:
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			if heading:
				label.tooltip_text = label.text
				label.mouse_filter = Control.MOUSE_FILTER_PASS
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if table.has_meta("map_breakdown"):
			var index:=table.get_child_count()
			var band:=StyleBoxFlat.new()
			band.bg_color=Color("#282a2e") if heading else (Color("#191b20") if (index/table.columns)%2 else Color("#202227"))
			band.content_margin_left=12
			band.content_margin_right=12
			label.custom_minimum_size.y=34 if heading else 42
			label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if index%table.columns==0 else HORIZONTAL_ALIGNMENT_RIGHT
			label.add_theme_stylebox_override("normal",band)
		if table.has_meta("ladder"):
			var col := table.get_child_count()%table.columns
			# Distribute remaining space across metrics rather than the nickname.
			label.size_flags_horizontal = Control.SIZE_FILL if col==1 else Control.SIZE_EXPAND_FILL
			label.size_flags_vertical = Control.SIZE_FILL
			label.custom_minimum_size.y = 34 if heading else 46
			label.add_theme_font_size_override("font_size",14 if heading else 15)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if col in [0,2] else HORIZONTAL_ALIGNMENT_LEFT if col==1 else HORIZONTAL_ALIGNMENT_RIGHT
			var row_index := floori(float(table.get_child_count())/float(table.columns))
			var tint := color
			if not heading:
				if col==0 and str(values[i]).begins_with("#"): tint=Editorial.rank_tint(str(values[i]).trim_prefix("#").to_int())
				elif col==3: tint=Editorial.ORANGE
				elif col==4: tint=Editorial.numeric_tint(str(values[i]),MUTED)
				elif col==10 and str(values[i]).is_valid_float(): tint=Editorial.WIN if float(values[i])>=1.15 else Editorial.LOSS if float(values[i])<0.85 else color
			var line := StyleBoxFlat.new()
			line.bg_color=Color("#26282c") if heading else Color("#1a1b1f") if row_index%2==0 else Color("#202126")
			line.border_color=Color("#36383e")
			line.border_width_bottom=1
			line.set_content_margin_all(4)
			label.add_theme_stylebox_override("normal",line)
			label.add_theme_color_override("font_color",tint if not heading else Color("#b5b8c2"))
		table.add_child(label)

static func _metric(ui, parent: Control, name: String, value: String, note: String) -> void:
	if not ui.faceit_workspace:
		ui._add_stat_card(parent,name,value,note)
		return
	var card: VBoxContainer=ui._card(parent,name,"",0)
	var accent:=Color("#ff9251") if name in ["ELO","YOUR ELO","PEAK ELO","GLOBAL RANK","LEADER ELO"] else Color("#8bc9ec")
	var frame:=card.get_parent().get_parent() as PanelContainer
	if parent.has_meta("record_grid"):
		var padding:=card.get_parent() as MarginContainer
		padding.add_theme_constant_override("margin_top",4)
		padding.add_theme_constant_override("margin_bottom",4)
		card.add_theme_constant_override("separation",3)
	frame.add_theme_stylebox_override("panel",ui._make_style(Color("#19232f"),Color("#344354"),4))
	var bar:=ColorRect.new()
	bar.color=accent.darkened(0.2)
	bar.custom_minimum_size.y=2
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_child(bar)
	card.move_child(bar,0)
	card.add_child(ui._label(value,27,accent,true))
	var caption: Label=ui._label(note,11,MUTED,false)
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card.add_child(caption)

static func _ladder_button(ui,parent: Control,title: String,callback: Callable,key: String,width: float,accent: bool=false) -> Button:
	var button: Button=ui._button(title,callback,accent)
	button.name=key
	button.custom_minimum_size=Vector2(width,34)
	button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(button)
	Layout.fit_flow_button(button)
	return button

static func _ladder_sort(ui,mode: String,toggle: bool=false) -> void:
	ui.ladder_sort_ascending=not ui.ladder_sort_ascending if toggle and ui.ladder_sort==mode else false
	ui.ladder_sort=mode
	ui.ladder_page=0
	ui._show_page("LADDER")

static func _ladder_header(ui,table: GridContainer) -> void:
	var titles: Array=["Место","Игрок","LVL","ELO","Сезон","Матчи","WR %","K/D","HS %","ADR","Рейтинг"] if ui.ui_language=="ru" else ["Rank","Player","LVL","ELO","Season","Matches","WR %","K/D","HS %","ADR","Rating"]
	var modes := ["ELO","","LEVEL","ELO","SEASON ELO","MATCHES","WIN RATE","K/D","HS %","ADR","RATING"]
	for i in range(titles.size()):
		var mode := str(modes[i])
		if mode.is_empty():
			_cells(ui,table,[titles[i]],MUTED,true)
			continue
		var selected: bool=ui.ladder_sort==mode and i!=0
		var title := str(titles[i])
		if selected: title+=" ↑" if ui.ladder_sort_ascending else " ↓"
		var button: Button=ui._button(title,func(): _ladder_sort(ui,mode,true),false)
		button.name="LadderSortHeader%d"%i
		button.custom_minimum_size=Vector2(float(LADDER_WIDTHS[i]),34)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.size_flags_vertical=Control.SIZE_FILL
		button.add_theme_font_size_override("font_size",13)
		button.tooltip_text=("Сортировать: " if ui.ui_language=="ru" else "Sort: ")+str(titles[i])
		var skin := StyleBoxFlat.new()
		skin.bg_color=Color("#382a22") if selected else Color("#26282c")
		skin.border_color=Color("#ee793d") if selected else Color("#36383e")
		skin.border_width_bottom=2 if selected else 1
		skin.set_content_margin_all(4)
		skin.set_meta("lobby_surface",true)
		button.add_theme_stylebox_override("normal",skin)
		button.add_theme_color_override("font_color",Color("#ff985d") if selected else Color("#c4c7cf"))
		table.add_child(button)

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

# Presentation only: lifetime counters and archived samples are kept separate.
const StatDesign=preload("res://scripts/faceit_social_design.gd")
const STAT_ORANGE:=Color("#ff9457")
const STAT_GREEN:=Color("#79d5a5")
const STAT_RED:=Color("#f18a91")
const STAT_BLUE:=Color("#91bff1")
const STAT_GOLD:=Color("#e9c47a")
const STAT_MUTED:=Color("#a1aab8")
const STAT_INK:=Color("#edf0f5")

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

static func build_stats(ui) -> void:
	var career: Dictionary = ui.career
	var totals := Stats.safe_stats(career.get("stats_totals", {}))
	var n := int(totals["matches"])
	var rounds := int(totals["rounds"])
	var kills := int(totals["kills"])
	var deaths := int(totals["deaths"])
	var assists := int(totals["assists"])
	var played := int(career["matches"])
	var wins := int(career["wins"])
	if not ui.faceit_workspace:
		ui._add_page_header("CAREER / PERFORMANCE LAB","Know your game.",ui._t("Personal performance comes from simulated round events. Detailed data covers %d of %d career matches; legacy results are not invented.")%[n,played])
	var tabs: Array=[["SUMMARY","Обзор","Overview"],["DETAILS","Показатели","Performance"],["RECORDS","Рекорды","Records"],["MAPS","Карты","Maps"]]
	if ui.faceit_workspace: tabs.insert(1,["ELO_TREND","Динамика ELO","ELO trend"])
	else: tabs.append(["ARCHIVE","Матчи","Matches"])
	tabs.append(["LAST","Последний матч","Last match"])
	ui._section_bar("PERSONAL_STATS",tabs,"SUMMARY")
	var summary: VBoxContainer=ui._section_content("SUMMARY")
	var detail: VBoxContainer=ui._section_content("DETAILS")
	var records: VBoxContainer=ui._section_content("RECORDS")
	var map_page: VBoxContainer=ui._section_content("MAPS")
	var archive_page: VBoxContainer=ui._section_content("ARCHIVE") if not ui.faceit_workspace else null
	var last_page: VBoxContainer=ui._section_content("LAST")
	if ui.faceit_workspace:
		var trend: VBoxContainer = ui._card(ui._section_content("ELO_TREND"), "ELO HISTORY", "LAST 50 TRACKED MATCHES", 0)
		var graph := EloGraph.new()
		graph.language = ui.ui_language
		trend.add_child(graph)
		graph.set_values(career.get("match_archive", []))
		graph.custom_minimum_size.y=258 if graph.values.size()>=2 else 90
	if ui.faceit_workspace:
		_faceit_stats_overview(ui,summary,career,totals)
	else:
		var overview := _grid(summary, 4 if Design.width(ui)>=740.0 else 2)
		_metric(ui, overview, "ELO", str(int(career["elo"])), "Current ladder rating")
		_metric(ui, overview, "PEAK ELO", str(maxi(int(career["elo"]), int(career.get("peak_elo", 650)))), "Highest recorded")
		_metric(ui, overview, "MATCHES", str(played), "%dW / %dL" % [wins, int(career["losses"])])
		var known_results:=wins+int(career["losses"])
		_metric(ui, overview, "WIN RATE", Stats.percent(wins, known_results), "Known results: %d / %d" % [known_results,played])
		_metric(ui, overview, "CAREER RATING", Stats.ratio(float(totals["rating_sum"]), n), "Все версии рейтинга")
		_metric(ui, overview, "K/D", Stats.ratio(kills, deaths), "Kills per death")
		_metric(ui, overview, "ADR", Stats.ratio(float(totals["damage"]), rounds), "Simulated damage / round")
		_metric(ui, overview, "HEADSHOTS", Stats.percent(float(totals["headshots"]), kills), "Share of kills")
	var cards := _grid(detail, 4 if Design.width(ui)>=740.0 else 2)
	_metric(ui, cards, "KILLS", str(kills), "Personal eliminations")
	_metric(ui, cards, "DEATHS", str(deaths), "Personal deaths")
	_metric(ui, cards, "ASSISTS", str(assists), "Team support")
	_metric(ui, cards, "KAS", Stats.percent(float(totals["kas"]), rounds), "Kill, assist or survival")
	_metric(ui, cards, "KPR", Stats.ratio(kills, rounds), "Kills per round")
	_metric(ui, cards, "DPR", Stats.ratio(deaths, rounds), "Deaths per round")
	_metric(ui, cards, "APR", Stats.ratio(assists, rounds), "Assists per round")
	_metric(ui, cards, "MULTI-KILLS", str(int(totals["multi"])), "2+ kills in a round")
	cards = _grid(records, 4 if Design.width(ui)>=740.0 else 2)
	cards.set_meta("record_grid",true)
	_metric(ui, cards, "CT WIN RATE", Stats.side_percent(totals,"ct"), "Round wins on CT")
	_metric(ui, cards, "T WIN RATE", Stats.side_percent(totals,"t"), "Round wins on T")
	_metric(ui, cards, "ROUND WIN RATE", Stats.percent(float(totals["round_wins"]), rounds), "Учтено раундов · %d" % rounds)
	_metric(ui, cards, "MVP AWARDS", str(int(totals["mvps"])), "Top match rating")
	_metric(ui, cards, "BEST KILLS", str(int(totals["best_kills"])), "Single match record")
	_metric(ui, cards, "BEST RATING", "%.2f" % float(totals["best_rating"]) if n > 0 else "—", "Все версии рейтинга")
	_metric(ui, cards, "OVERTIMES", str(int(totals["overtimes"])), "Матчи с дополнительными раундами")
	_metric(ui, cards, "CURRENT STREAK", "%+d" % int(career["streak"]), "Consecutive wins / losses")
	var by_rating := Stats.RatingV2.rating_records(totals)
	for version in ["1","2"]:
		var r: Dictionary=by_rating.get(version,{})
		var samples:=int(r.get("matches",0))
		_metric(ui,cards,"RATING "+version+".0 · СРЕДНИЙ",Stats.ratio(float(r.get("rating_sum",0.0)),samples),"Учтено карт · %d"%samples)
		_metric(ui,cards,"RATING "+version+".0 · ЛУЧШИЙ","%.2f"%float(r.get("best_rating",0.0)) if samples>0 else "—","Рекорд на одной карте")
	var by_format := Stats.format_records(totals)
	for format in ["MR12","MR15"]:
		var record: Dictionary = by_format.get(format,{})
		var played_format := int(record.get("matches",0))
		_metric(ui,cards,format+" · РЕКОРД УБИЙСТВ",str(int(record.get("best_kills",0))) if played_format>0 else "—","Учтено карт · %d" % played_format)
		_metric(ui,cards,format+" · ЛУЧШИЙ РЕЙТИНГ","%.2f" % float(record.get("best_rating",0.0)) if played_format>0 else "—","Учтено карт · %d" % played_format)
	var map_card: VBoxContainer = ui._card(map_page, "MAP PERFORMANCE", "TRACKED MATCHES BY MAP", 0)
	var map_table := _grid(map_card, 9)
	map_table.set_meta("map_breakdown",true)
	map_table.add_theme_constant_override("h_separation",0)
	map_table.add_theme_constant_override("v_separation",2)
	_cells(ui, map_table, ["MAP", "PLAYED", "W", "WIN %", "K/D", "ADR", "RATING", "CT %", "T %"], MUTED, true)
	var maps: Dictionary = career.get("map_stats", {})
	for map_name in Stats.MAPS:
		var d := Stats.safe_stats(maps.get(map_name, {}))
		_cells(ui, map_table, [map_name, str(int(d["matches"])), str(int(d["wins"])), Stats.percent(d["wins"], d["matches"]), Stats.ratio(d["kills"], d["deaths"]), Stats.ratio(d["damage"], d["rounds"]), Stats.ratio(d["rating_sum"], d["matches"]), Stats.side_percent(d,"ct"), Stats.side_percent(d,"t")])
	if archive_page!=null: build_match_archive(ui,archive_page)
	build_scoreboard(ui, last_page, career.get("last_match", {}))
	var missing_board:=last_page.get_child_count()==0
	if missing_board:
		ui._card(last_page,"Нет полной таблицы последнего матча","Здесь появится статистика всех десяти игроков после матча с сохранённым отчётом.",0)
	ui._finish_sections("SUMMARY")
	if ui.faceit_workspace:
		var sections: Array[Control]=[detail,records,map_page,ui.page_sections["ELO_TREND"]]
		if missing_board: sections.append(last_page)
		_recent_context(ui,sections)

# One shared set of real match links for the shorter statistics tabs. Avoid
# rebuilding the archive on each switch or adding anything to a full report.
static func _recent_context(ui,sections: Array[Control]) -> void:
	var context:=HFlowContainer.new()
	context.name="StatsRecentContext"
	context.add_theme_constant_override("h_separation",10)
	context.add_theme_constant_override("v_separation",10)
	ui.page_container.add_child(context)
	var refresh:=func():
		if not is_instance_valid(context) or not context.is_inside_tree(): return
		context.visible=sections.any(func(section: Control): return is_instance_valid(section) and section.visible)
		if not context.visible or context.get_child_count()>0: return
		var history: Variant=ui.career.get("faceit_history",[])
		if not history is Array or history.is_empty():
			preload("res://scripts/faceit_profile_hud.gd").first_match(ui,context,false)
			return
		var profile:={"id":"you","name":StatisticsAccounts.nickname(ui.career),"history":history,"matches":ui.career.get("matches",0)}
		var left:=VBoxContainer.new()
		var right:=VBoxContainer.new()
		for col in [left,right]:
			col.custom_minimum_size.x=600
			col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			context.add_child(col)
		var resolved: Dictionary={}
		const Portal=preload("res://scripts/faceit_portal.gd")
		var chart:=Portal.ProfileHUD.performance(ui,left,profile,resolved)
		Portal._history_list(ui,right,profile,true,chart,resolved)
		Layout.stabilize_layout(context)
	for section in sections: section.visibility_changed.connect(refresh)
	refresh.call()

# FACEIT has an independent, data-first archive. The career stats route retains
# its existing table and pagination. All values and detail links are saved evidence.
const ArchiveArt = preload("res://scripts/visual_assets.gd")
const ArchivePages = preload("res://scripts/virtual_history_page.gd")
const ARCHIVE_INK := Color("#f0f0f0")
const ARCHIVE_MUTED := Color("#aaaaaa")
const ARCHIVE_WIN := Color("#75d7a1")
const ARCHIVE_LOSS := Color("#f08085")
const ARCHIVE_ORANGE := Color("#ff803d")
const ARCHIVE_BLUE := Color("#9fc9f0")
const ARCHIVE_GOLD := Color("#e4c078")

static func _archive_text(ui,parent: Control,value: String,px: int=13,tint: Color=ARCHIVE_INK,strong: bool=false,width: float=0.0,center: bool=false,wrap: bool=false) -> Label:
	var label: Label=ui._label(value,px,tint,strong)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tint)
	label.custom_minimum_size.x=width
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING if wrap else TextServer.OVERRUN_TRIM_ELLIPSIS
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

static func _archive_stack(parent: Control,width: float=0.0,expand: bool=false) -> VBoxContainer:
	var stack:=VBoxContainer.new()
	stack.custom_minimum_size.x=width
	stack.add_theme_constant_override("separation",2)
	stack.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if expand: stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(stack)
	return stack

static func _archive_skin(fill: Color,edge: Color,radius: int=6,padding: int=8) -> StyleBoxFlat:
	var skin:=StyleBoxFlat.new()
	skin.bg_color=fill
	skin.border_color=edge
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(radius)
	skin.set_content_margin_all(padding)
	return skin

static func _archive_panel(parent: Control,fill: Color=Color("#1c1c1c"),padding: int=10) -> VBoxContainer:
	var frame:=PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",_archive_skin(fill,Color("#343434"),7,padding))
	parent.add_child(frame)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	frame.add_child(body)
	return body

static func _archive_metric(ui,parent: Control,title: String,value: String,note: String,tint: Color,elo: int=-1) -> void:
	var box:=_archive_panel(parent,Color("#202020"),7)
	box.add_theme_constant_override("separation",2)
	_archive_text(ui,box,title,11,ARCHIVE_MUTED,true)
	var main:=_row(box,7)
	if elo>=100: main.add_child(LevelBadge.make(elo,ui.ui_language=="ru",32.0))
	_archive_text(ui,main,value,25,tint,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_archive_text(ui,box,note,11,ARCHIVE_MUTED,false,0.0,false,true)

# A lightweight, resize-driven ELO sparkline. Reads only saved post-match ELO;
# no interpolation of missing games and no simulation or per-frame updates.
class ArchiveTrend extends Control:
	var values: Array[float]=[]
	func _ready() -> void:
		custom_minimum_size=Vector2(0,32)
		size_flags_horizontal=Control.SIZE_EXPAND_FILL
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		if values.size()<2 or size.x<12.0 or size.y<12.0: return
		var low:=float(values.min())
		var high:=float(values.max())
		var span:=maxf(20.0,high-low)
		var center: float=(high+low)*0.5
		var area:=Rect2(Vector2(5,5),Vector2(size.x-10,size.y-10))
		for y in [0.0,0.5,1.0]:
			var py:=area.position.y+area.size.y*float(y)
			draw_line(Vector2(area.position.x,py),Vector2(area.end.x,py),Color("#353535"),1)
		var points:=PackedVector2Array()
		for i in range(values.size()):
			var x:=area.position.x+area.size.x*float(i)/float(values.size()-1)
			var py:=area.position.y+area.size.y*clampf(0.5-(values[i]-center)/span,0.0,1.0)
			points.append(Vector2(x,py))
		var tint:=Color("#ff803d")
		for i in range(1,points.size()):
			var a:=points[i-1]
			var b:=points[i]
			if a.y<area.end.y-0.1 and b.y<area.end.y-0.1:
				draw_colored_polygon(PackedVector2Array([a,b,Vector2(b.x,area.end.y),Vector2(a.x,area.end.y)]),Color(1.0,0.44,0.18,0.07))
		draw_polyline(points,tint,2.0,true)
		draw_circle(points[points.size()-1],3.5,tint,true)

static func _archive_control(control: Control) -> void:
	var normal:=_archive_skin(Color("#252525"),Color("#404040"),5,8)
	var hover:=_archive_skin(Color("#303030"),Color("#865137"),5,8)
	var selected:=_archive_skin(Color("#35271f"),ARCHIVE_ORANGE,5,8)
	var focus:=_archive_skin(Color.TRANSPARENT,ARCHIVE_ORANGE,5,0)
	control.add_theme_stylebox_override("normal",normal)
	control.add_theme_stylebox_override("focus",focus)
	if control is BaseButton:
		control.add_theme_stylebox_override("hover",hover)
		control.add_theme_stylebox_override("pressed",selected)
		control.add_theme_stylebox_override("hover_pressed",selected)
		control.add_theme_stylebox_override("disabled",_archive_skin(Color("#1b1b1b"),Color("#303030"),5,8))
		control.add_theme_color_override("font_disabled_color",Color("#747474"))
		control.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	control.add_theme_color_override("font_color",ARCHIVE_INK)
	control.add_theme_font_size_override("font_size",13)

static func _archive_chip(ui,parent: Control,value: String,tint: Color) -> void:
	var frame:=PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_FILL
	frame.add_theme_stylebox_override("panel",_archive_skin(Color("#222222").lerp(tint,0.10),tint.darkened(0.58),4,3))
	parent.add_child(frame)
	_archive_text(ui,frame,value,11,tint,true,0.0,true)

static func _archive_form(ui,parent: Control,archive: Array,wide: bool,ru: bool) -> void:
	var band: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	band.add_theme_constant_override("separation",8)
	parent.add_child(band)
	var form:=_archive_panel(band,Color("#1d1d1d"),7)
	form.add_theme_constant_override("separation",4)
	var count:=mini(10,archive.size())
	var wins:=0
	var elo_change:=0
	for i in range(archive.size()-count,archive.size()):
		wins+=int(bool(archive[i]["won"]))
		elo_change+=int(archive[i]["delta"])
	var heading:=_row(form,6)
	_archive_text(ui,heading,("ПОСЛЕДНИЕ %d МАТЧЕЙ" if ru else "LAST %d MATCHES")%count,12,ARCHIVE_MUTED,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_archive_text(ui,heading,"%+d ELO"%elo_change,16,ARCHIVE_WIN if elo_change>0 else ARCHIVE_LOSS if elo_change<0 else ARCHIVE_MUTED,true)
	var recent:=_row(form,4)
	for i in range(archive.size()-count,archive.size()):
		var won:=bool(archive[i]["won"])
		var tint:=ARCHIVE_WIN if won else ARCHIVE_LOSS
		var chip:=PanelContainer.new()
		chip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel",_archive_skin(Color("#222222").lerp(tint,0.12),tint.darkened(0.52),4,3))
		recent.add_child(chip)
		_archive_text(ui,chip,"W" if won else "L",12,tint,true,0.0,true)
	var labels:=_row(form,8)
	_archive_text(ui,labels,"%d W"%wins,11,ARCHIVE_WIN,true)
	_archive_text(ui,labels,"%d L"%(count-wins),11,ARCHIVE_LOSS,true)
	_archive_text(ui,labels,"Старые → новые" if ru else "Oldest → newest",11,ARCHIVE_MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var chart:=_archive_panel(band,Color("#1d1d1d"),7)
	chart.add_theme_constant_override("separation",2)
	var chart_count:=mini(30,archive.size())
	var title:=_row(chart,6)
	_archive_text(ui,title,("ДИНАМИКА ELO · %d" if ru else "ELO TREND · %d")%chart_count,12,ARCHIVE_MUTED,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var graph:=ArchiveTrend.new()
	for i in range(archive.size()-chart_count,archive.size()):
		graph.values.append(float(archive[i]["elo"]))
	var latest:=int(graph.values[graph.values.size()-1])
	_archive_text(ui,title,str(latest)+" ELO",16,ARCHIVE_ORANGE,true)
	if graph.values.size()>1:
		chart.add_child(graph)
		_archive_text(ui,chart,("Мин. %d  ·  Макс. %d" if ru else "Low %d  ·  High %d")%[int(graph.values.min()),int(graph.values.max())],11,ARCHIVE_MUTED)
	else:
		graph.free()
		_archive_text(ui,chart,"Нужно минимум два матча" if ru else "At least two matches needed",12,ARCHIVE_MUTED,false,0.0,false,true)

static func _archive_option(parent: Control,options: Array) -> OptionButton:
	var option:=OptionButton.new()
	option.fit_to_longest_item=false
	option.custom_minimum_size=Vector2(0,38)
	option.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_archive_control(option)
	for value in options: option.add_item(str(value))
	option.select(0)
	parent.add_child(option)
	return option

# The header and all match rows use the same ten slots. Their geometry depends
# only on available width, never on a label, thumbnail or optional party mark.
class ArchiveColumns extends Container:
	const WIDTHS = [170.0, 210.0, 184.0, 112.0, 100.0, 66.0, 78.0, 94.0, 76.0, 20.0]
	const GAP = 8.0
	func _notification(what: int) -> void:
		if what != NOTIFICATION_SORT_CHILDREN: return
		var available := maxf(0.0, size.x-GAP*float(WIDTHS.size()-1))
		var base := 0.0
		for width in WIDTHS: base += float(width)
		var ratio := minf(1.0,available/base)
		var spare := maxf(0.0,available-base)
		var x := 0.0
		for i in range(mini(get_child_count(),WIDTHS.size())):
			var width := float(WIDTHS[i])*ratio
			if i==1: width += spare*0.65
			if i==2: width += spare*0.35
			var child := get_child(i) as Control
			if child != null:
				fit_child_in_rect(child,Rect2(roundf(x),0.0,roundf(x+width)-roundf(x),size.y))
			x += width+GAP

static func _archive_columns(parent: Control,height: float) -> ArchiveColumns:
	var grid := ArchiveColumns.new()
	grid.custom_minimum_size.y=height
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(grid)
	for i in range(ArchiveColumns.WIDTHS.size()):
		var cell := Control.new()
		cell.name="Column%d"%i
		cell.clip_contents=true
		cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
		grid.add_child(cell)
	return grid

static func _archive_cell(ui,grid: ArchiveColumns,column: int,value: String,px: int,tint: Color,strong: bool=false,center: bool=false,top: float=0.0,bottom: float=1.0,left: float=0.0) -> Label:
	var cell := grid.get_child(column) as Control
	var label := _archive_text(ui,cell,value,px,tint,strong,0.0,center)
	label.clip_text=true
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.anchor_top=top
	label.anchor_bottom=bottom
	label.offset_left=left
	label.offset_top=0.0
	label.offset_right=0.0
	label.offset_bottom=0.0
	return label

static func _archive_head(ui,parent: Control,ru: bool) -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",_archive_skin(Color("#262626"),Color("#343434"),5,0))
	parent.add_child(frame)
	var margin := MarginContainer.new()
	for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,12)
	frame.add_child(margin)
	var grid := _archive_columns(margin,32.0)
	var headings := ["КАРТА / МАТЧ","СОПЕРНИК","ДАТА / ВРЕМЯ","РЕЗУЛЬТАТ","K / D / A","ADR","РЕЙТИНГ","ELO / Δ","ПАТИ",""] if ru else ["MAP / MATCH","OPPONENT","DATE / TIME","RESULT","K / D / A","ADR","RATING","ELO / Δ","PARTY",""]
	for i in range(headings.size()):
		_archive_cell(ui,grid,i,str(headings[i]),12,ARCHIVE_MUTED,false,i>=3)

static func _archive_wide_row(ui,parent: Control,item: Dictionary,timed: Dictionary,index: int,ru: bool,map_name: String) -> void:
	var profile: Dictionary={"id":"you","name":ui.career.get("player_name","You")}
	var hit: Button=ui._button("",func(): MatchDetails.open(ui,profile,timed),false)
	hit.custom_minimum_size=Vector2(0,62)
	hit.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	parent.add_child(hit)
	var grid := _archive_columns(hit,0.0)
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.offset_left=12.0
	grid.offset_right=-12.0
	grid.offset_top=5.0
	grid.offset_bottom=-5.0
	var map_cell := grid.get_child(0) as Control
	var image := ArchiveArt.view(ArchiveArt.map_art(map_name) if map_name in ArchiveArt.MAPS else null,Vector2(0,0))
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map_cell.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	image.offset_left=0.0
	image.offset_right=64.0
	image.offset_top=-20.0
	image.offset_bottom=20.0
	_archive_cell(ui,grid,0,map_name,14,ARCHIVE_INK,true,false,0.0,0.56,72.0)
	_archive_cell(ui,grid,0,"#%d"%int(item["number"]),12,ARCHIVE_MUTED,false,false,0.56,1.0,72.0)
	_archive_cell(ui,grid,1,str(item["opponent"]),15,ARCHIVE_INK,true)
	var time_lines := MatchDate.display_lines(timed,ru).split("\n",true,1)
	_archive_cell(ui,grid,2,time_lines[0],13,ARCHIVE_INK,false,false,0.0,0.52)
	_archive_cell(ui,grid,2,time_lines[1] if time_lines.size()>1 else "—",12,ARCHIVE_MUTED,false,false,0.52,1.0)
	var won := bool(item["won"])
	var tint := ARCHIVE_WIN if won else ARCHIVE_LOSS
	_archive_cell(ui,grid,3,str(item["score"]),23,ARCHIVE_INK,true,true,0.0,0.58)
	_archive_cell(ui,grid,3,("ПОБЕДА" if won else "ПОРАЖЕНИЕ") if ru else ("WIN" if won else "LOSS"),12,tint,true,true,0.58,1.0)
	_archive_cell(ui,grid,4,"%d / %d / %d"%[int(item["kills"]),int(item["deaths"]),int(item["assists"])],15,ARCHIVE_INK,true,true)
	_archive_cell(ui,grid,5,"%.1f"%float(item["adr"]),14,ARCHIVE_BLUE,true,true)
	var rating := float(item["rating"])
	var rating_tint := ARCHIVE_WIN if rating>=1.15 else ARCHIVE_LOSS if rating<0.85 else ARCHIVE_GOLD
	_archive_cell(ui,grid,6,"%.2f"%rating,15,rating_tint,true,true)
	var delta := int(item["delta"])
	var delta_tint := ARCHIVE_WIN if delta>0 else ARCHIVE_LOSS if delta<0 else ARCHIVE_MUTED
	_archive_cell(ui,grid,7,str(item["elo"]),17,ARCHIVE_INK,true,true,0.0,0.58)
	_archive_cell(ui,grid,7,"%+d"%delta,12,delta_tint,true,true,0.58,1.0)
	var party: Dictionary=timed.get("_history_party",{})
	_archive_cell(ui,grid,8,MatchParties.short_label(party,ru) if not party.is_empty() else "—",12,party.get("color",ARCHIVE_MUTED),false,true)
	_archive_cell(ui,grid,9,"›",20,ARCHIVE_ORANGE,true,true)
	_archive_row_style(hit,index,tint)
	hit.tooltip_text=("Открыть статистику матча" if ru else "Open match statistics")+"\n"+map_name+" · "+str(item["opponent"])+"\n"+MatchDate.description(timed,ru)+"\n"+MatchParties.tooltip(party,ru)

static func _archive_row_style(hit: Button,index: int,tint: Color) -> void:
	hit.name="FaceitArchiveMatch%d"%index
	for mode in ["normal","hover","pressed","hover_pressed"]:
		var active: bool=mode!="normal"
		var fill:=Color("#292929") if active else (Color("#202020") if index%2==0 else Color("#1b1b1b"))
		var skin:=_archive_skin(fill,ARCHIVE_ORANGE if active else Color("#353535").lerp(tint,0.44),6,0)
		skin.border_width_left=3
		hit.add_theme_stylebox_override(mode,skin)
	hit.add_theme_stylebox_override("focus",_archive_skin(Color.TRANSPARENT,ARCHIVE_ORANGE,6,0))

static func _archive_score(ui,parent: Control,item: Dictionary,ru: bool,width: float) -> void:
	var score:=_archive_stack(parent,width)
	var tint:=ARCHIVE_WIN if bool(item["won"]) else ARCHIVE_LOSS
	_archive_text(ui,score,str(item["score"]),25,ARCHIVE_INK,true,0.0,true)
	_archive_chip(ui,score,("ПОБЕДА" if item["won"] else "ПОРАЖЕНИЕ") if ru else ("WIN" if item["won"] else "LOSS"),tint)

static func _archive_stat(ui,parent: Control,caption: String,value: String,width: float,tint: Color=ARCHIVE_INK,compact: bool=false) -> void:
	var box:=_archive_stack(parent,width,compact)
	if compact: _archive_text(ui,box,caption,10,ARCHIVE_MUTED,true,0.0,true)
	_archive_text(ui,box,value,15,tint,true,0.0,true)

static func _archive_elo(ui,parent: Control,item: Dictionary,ru: bool,compact: bool) -> void:
	var box:=_archive_stack(parent,58.0 if compact else 100.0,compact)
	var elo:=int(item["elo"])
	var delta:=int(item["delta"])
	var tint:=ARCHIVE_WIN if delta>0 else ARCHIVE_LOSS if delta<0 else ARCHIVE_MUTED
	_archive_text(ui,box,str(elo)+(" ELO" if compact else ""),15,ARCHIVE_INK,true,0.0,true)
	_archive_chip(ui,box,"%+d ELO"%delta if not compact else "%+d"%delta,tint)

static func _archive_match_row(ui,parent: Control,item: Dictionary,index: int,wide: bool,ru: bool) -> void:
	var timed:=MatchDetails.timed_entry(ui.career,"you",item)
	var map_name:=str(item["map"]).strip_edges().to_upper()
	if wide:
		_archive_wide_row(ui,parent,item,timed,index,ru,map_name)
		return
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	var main: Control=row
	if not wide: main=_archive_stack(row,0.0,true)
	var identity:=HBoxContainer.new()
	identity.add_theme_constant_override("separation",6)
	if wide:
		identity.custom_minimum_size.x=172
	else:
		identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	main.add_child(identity)
	var image:=ArchiveArt.view(ArchiveArt.map_art(map_name) if map_name in ArchiveArt.MAPS else null,Vector2(82,48) if wide else Vector2(70,46))
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	identity.add_child(image)
	var map_info:=_archive_stack(identity,0.0,true)
	_archive_text(ui,map_info,map_name,16,ARCHIVE_INK,true)
	_archive_text(ui,map_info,"#%d"%int(item["number"]),11,ARCHIVE_MUTED)
	var opponent: VBoxContainer
	if wide:
		opponent=_archive_stack(row,158,true)
	else:
		opponent=map_info
	_archive_text(ui,opponent,str(item["opponent"]),14,ARCHIVE_INK,true)
	if wide:
		_archive_text(ui,opponent,MatchDate.display_lines(timed,ru),11,ARCHIVE_MUTED,false,0.0,false,true)
		_archive_score(ui,row,item,ru,104)
	else:
		_archive_score(ui,identity,item,ru,86)
		_archive_text(ui,main,MatchDate.display_lines(timed,ru),11,ARCHIVE_MUTED,false,0.0,false,true)
	var metrics: Control=row
	if not wide:
		metrics=_row(main,4)
		metrics.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var rating:=float(item["rating"])
	var rating_tint:=ARCHIVE_WIN if rating>=1.15 else ARCHIVE_LOSS if rating<0.85 else ARCHIVE_GOLD
	_archive_stat(ui,metrics,"K / D / A","%d / %d / %d"%[int(item["kills"]),int(item["deaths"]),int(item["assists"])],88 if wide else 65,ARCHIVE_INK,not wide)
	_archive_stat(ui,metrics,"ADR","%.1f"%float(item["adr"]),54 if wide else 43,ARCHIVE_BLUE,not wide)
	_archive_stat(ui,metrics,"RATING","%.2f"%rating,64 if wide else 48,rating_tint,not wide)
	_archive_elo(ui,metrics,item,ru,not wide)
	MatchDetails.wrap(ui,parent,row,{"id":"you","name":ui.career.get("player_name","You")},timed,index,70.0 if wide else 116.0)
	var hit:=parent.get_child(parent.get_child_count()-1) as Button
	_archive_row_style(hit,index,ARCHIVE_WIN if bool(item["won"]) else ARCHIVE_LOSS)
	hit.tooltip_text+= "\n"+map_name+" · "+str(item["opponent"])


static func _faceit_match_archive(ui,parent: Control,archive: Array) -> int:
	var ru: bool=ui.ui_language=="ru"
	var wide:=Design.width(ui)>=1030.0
	var root:=VBoxContainer.new()
	root.name="FaceitMatchArchive"
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",5)
	parent.add_child(root)
	var wins:=0
	var rating_sum:=0.0
	for entry in archive:
		wins+=int(bool(entry["won"]))
		rating_sum+=float(entry["rating"])
	var summary:=GridContainer.new()
	summary.columns=4 if wide else 2
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	summary.add_theme_constant_override("h_separation",8)
	summary.add_theme_constant_override("v_separation",8)
	root.add_child(summary)
	var total:=archive.size()
	var elo:=int(ui.career.get("elo",650))
	_archive_metric(ui,summary,"МАТЧИ" if ru else "MATCHES",str(total),"В детальном архиве" if ru else "Detailed archive",ARCHIVE_INK)
	_archive_metric(ui,summary,"ВИНРЕЙТ" if ru else "WIN RATE","%.0f%%"%(100.0*wins/total) if total>0 else "—","%d W / %d L"%[wins,total-wins],ARCHIVE_WIN)
	_archive_metric(ui,summary,"СР. РЕЙТИНГ" if ru else "AVG RATING","%.2f"%(rating_sum/total) if total>0 else "—","По архиву" if ru else "Archive only",ARCHIVE_GOLD)
	_archive_metric(ui,summary,"ТЕКУЩИЙ ELO" if ru else "CURRENT ELO",str(elo),"Уровень %d"%LevelBadge.level(elo) if ru else "Level %d"%LevelBadge.level(elo),ARCHIVE_ORANGE,elo)
	if not archive.is_empty(): _archive_form(ui,root,archive,wide,ru)
	var panel:=_archive_panel(root,Color("#1a1a1a"),8)
	panel.add_theme_constant_override("separation",5)
	if archive.is_empty():
		var legacy: Array=ui.career.get("faceit_history",[])
		_archive_text(ui,panel,("Детальные матчи пока недоступны" if ru else "No detailed matches yet") if not legacy.is_empty() else ("Сыграй первый матч" if ru else "Play your first match"),20,ARCHIVE_INK,true)
		_archive_text(ui,panel,("Старые результаты доступны ниже." if ru else "Older results are available below.") if not legacy.is_empty() else ("Здесь появятся результаты, рейтинг и статистика." if ru else "Results, rating and statistics will appear here."),13,ARCHIVE_MUTED,false,0.0,false,true)
		if legacy.is_empty():
			var play: Button=ui._button("К матчмейкингу" if ru else "Go to matchmaking",Callable(ui,"_faceit_open_play"),true)
			play.disabled=ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running
			panel.add_child(play)
		return 0
	var title:=_row(panel,8)
	_archive_text(ui,title,"Все матчи" if ru else "All matches",18,ARCHIVE_INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var status:=_archive_text(ui,title,"",12,ARCHIVE_MUTED,false,0.0,false)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var filters: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	filters.add_theme_constant_override("separation",6)
	panel.add_child(filters)
	var search:=LineEdit.new()
	search.name="ArchiveSearch"
	search.placeholder_text="Поиск карты, соперника или #матча" if ru else "Search map, opponent or #match"
	search.custom_minimum_size=Vector2(0,38)
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.clear_button_enabled=true
	_archive_control(search)
	filters.add_child(search)
	var selectors:=GridContainer.new()
	selectors.columns=4 if wide else 2
	selectors.add_theme_constant_override("h_separation",6)
	selectors.add_theme_constant_override("v_separation",6)
	selectors.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(selectors)
	var map_names: Array[String]=[]
	for item in archive:
		var map_name:=str(item["map"]).strip_edges().to_upper()
		if not map_names.has(map_name): map_names.append(map_name)
	map_names.sort()
	var map_options: Array=["Все карты" if ru else "All maps"]
	map_options.append_array(map_names)
	var maps:=_archive_option(selectors,map_options)
	maps.name="ArchiveMapFilter"
	var result:=_archive_option(selectors,["Все исходы","Победы","Поражения"] if ru else ["All results","Wins","Losses"])
	result.name="ArchiveResultFilter"
	var sort:=_archive_option(selectors,["Сначала новые","Сначала старые","Рейтинг ↓","ADR ↓","Δ ELO ↓"] if ru else ["Newest first","Oldest first","Rating ↓","ADR ↓","ELO gain ↓"])
	sort.name="ArchiveSort"
	var reset_button:=Button.new()
	reset_button.name="ArchiveReset"
	reset_button.text="Сброс" if ru else "Reset"
	reset_button.custom_minimum_size=Vector2(64,38)
	_archive_control(reset_button)
	selectors.add_child(reset_button)
	var list:=VBoxContainer.new()
	list.add_theme_constant_override("separation",5)
	panel.add_child(list)
	var state: Dictionary={"page":maxi(0,int(ui.stats_page))}
	var rebuild:=func(reset: bool):
		if not is_instance_valid(list): return
		if reset:
			state["page"]=0
			ui.stats_page=0
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		var matches: Array[int]=[]
		var needle:=search.text.strip_edges().to_lower()
		for i in range(total-1,-1,-1):
			var item: Dictionary=archive[i]
			if maps.selected>0 and str(item["map"]).strip_edges().to_upper()!=map_names[maps.selected-1]: continue
			if result.selected==1 and not bool(item["won"]): continue
			if result.selected==2 and bool(item["won"]): continue
			if not needle.is_empty() and not (str(item["opponent"]).to_lower().contains(needle) or ("#%d"%int(item["number"])).contains(needle) or str(item["map"]).to_lower().contains(needle)): continue
			matches.append(i)
		if sort.selected==1:
			matches.reverse()
		elif sort.selected>=2:
			var field: String=["rating","adr","delta"][sort.selected-2]
			matches.sort_custom(func(a: int,b: int) -> bool:
				var av:=float(archive[a][field])
				var bv:=float(archive[b][field])
				return a>b if av==bv else av>bv)
		status.text=("НАЙДЕНО %d ИЗ %d" if ru else "%d OF %d")%[matches.size(),total]
		status.tooltip_text="Нажми на строку, чтобы открыть матч" if ru else "Select a row to open the match"
		if matches.is_empty():
			_archive_text(ui,list,"Нет матчей по выбранным фильтрам" if ru else "No matches for these filters",16,ARCHIVE_MUTED,true,0.0,false,true)
			return
		if wide: _archive_head(ui,list,ru)
		var pager:=ArchivePages.new()
		list.add_child(pager)
		var page_size:=7 if wide else 5
		pager.setup(matches.size(),page_size,func(body: VBoxContainer,first: int,last: int):
			for position in range(first,last):
				var i: int=matches[position]
				_archive_match_row(ui,body,archive[i],i,wide,ru))
		if int(state["page"])>0: pager.select_page(int(state["page"]))
		for button in [pager.previous,pager.next]:
			_archive_control(button)
			button.custom_minimum_size=Vector2(42,34)
		state["page"]=pager.page
		ui.stats_page=pager.page
		var remember:=func():
			state["page"]=pager.page
			ui.stats_page=pager.page
		pager.previous.pressed.connect(remember)
		pager.next.pressed.connect(remember)
	search.text_changed.connect(func(_value: String): rebuild.call(true))
	for option in [maps,result,sort]:
		option.item_selected.connect(func(_index: int): rebuild.call(true))
	reset_button.pressed.connect(func():
		search.text=""
		maps.select(0)
		result.select(0)
		sort.select(0)
		rebuild.call(true))
	rebuild.call(false)
	return total

# Shared entry point; only the FACEIT presentation is replaced.
static func build_match_archive(ui,parent: Control,return_page: String="STATS") -> int:
	var archive := Schema.detailed_archive(ui.career.get("match_archive", []))
	if return_page=="FACEIT": return _faceit_match_archive(ui,parent,archive)
	var history_card: VBoxContainer = ui._card(parent, "MATCH ARCHIVE", "LAST 200 DETAILED MATCHES / NEWEST FIRST", 0)
	var history_table := _grid(history_card, 10)
	_cells(ui, history_table, ["MATCH", "MAP", "OPPONENT", "RESULT", "SCORE", "K / D / A", "ADR", "RATING", "ELO", "CHANGE"], MUTED, true)
	var page_size := 7 if ui.get_viewport_rect().size.y<820.0 else (10 if ui.get_viewport_rect().size.y<1000.0 else 12)
	var pages := maxi(1, ceili(float(archive.size()) / float(page_size)))
	ui.stats_page = clampi(int(ui.stats_page), 0, pages-1)
	var first := archive.size() - 1 - int(ui.stats_page) * page_size
	for i in range(first, maxi(-1, first-page_size), -1):
		var item: Dictionary = archive[i]
		_cells(ui, history_table, ["#%d" % int(item["number"]), item["map"], item["opponent"], "WIN" if item["won"] else "LOSS", item["score"], "%d / %d / %d" % [int(item["kills"]), int(item["deaths"]), int(item["assists"])], "%.1f" % float(item["adr"]), "%.2f" % float(item["rating"]), str(int(item["elo"])), "%+d" % int(item["delta"])], GREEN if item["won"] else RED,false,"",false,false,"",-1,0,item)
	if archive.is_empty():
		history_card.add_child(ui._label("Play a match to unlock detailed statistics.", 14, MUTED, false))
	var nav := _row(history_card)
	var prev: Button = ui._button("PREVIOUS", func():
		ui.stats_page -= 1
		ui._show_page(return_page), false)
	prev.disabled = int(ui.stats_page) == 0
	nav.add_child(prev)
	nav.add_child(ui._label(ui._t("PAGE %d / %d") % [int(ui.stats_page)+1, pages], 12, MUTED, true))
	var next: Button = ui._button("NEXT", func():
		ui.stats_page += 1
		ui._show_page(return_page), false)
	next.disabled = int(ui.stats_page) >= pages-1
	nav.add_child(next)
	return archive.size()

static func scoreboard_value(p: Dictionary, key: String, rounds: int) -> float:
	match key:
		"K/D":
			return float(p["kills"]) / float(p["deaths"]) if int(p["deaths"]) > 0 else -1.0
		"ADR":
			return float(p["damage"]) / maxf(1.0, rounds)
		"HS %":
			return 100.0 * float(p["headshots"]) / float(p["kills"]) if int(p["kills"]) > 0 else -1.0
		"KAS %":
			return 100.0 * float(p["kas"]) / maxf(1.0, rounds)
		_:
			return float(p.get(key.to_lower(), 0.0))

static func sorted_team(players: Array, team_id: int, key: String, ascending: bool, rounds: int) -> Array:
	var team: Array = players.filter(func(p: Dictionary) -> bool: return int(p["team"]) == team_id)
	team.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var av := scoreboard_value(a, key, rounds)
		var bv := scoreboard_value(b, key, rounds)
		if av < 0.0 or bv < 0.0:
			if av != bv:
				return av >= 0.0
		if av != bv:
			return av < bv if ascending else av > bv
		if int(a["kills"]) != int(b["kills"]):
			return int(a["kills"]) > int(b["kills"])
		if int(a.get("damage", 0)) != int(b.get("damage", 0)):
			return int(a.get("damage", 0)) > int(b.get("damage", 0))
		if int(a["deaths"]) != int(b["deaths"]):
			return int(a["deaths"]) < int(b["deaths"])
		if int(a.get("assists", 0)) != int(b.get("assists", 0)):
			return int(a.get("assists", 0)) > int(b.get("assists", 0))
		return str(a["id"]) < str(b["id"]))
	return team

static func build_scoreboard(ui, parent: Control, result: Dictionary) -> void:
	var players: Array = result.get("scoreboard", [])
	if players.size() != 10:
		return
	for row in players:
		if not Schema.valid_scoreboard_row(row):
			return
	var rounds: Array = result.get("rounds", [])
	var mvp_index := RatingPanel.match_mvp_index(result,players.size(),rounds.size())
	var mvp_id := str(players[mvp_index]["id"]) if mvp_index >= 0 and mvp_index < players.size() else ""
	var version:=RatingPanel.version(result)
	var card: VBoxContainer = ui._card(parent, "MATCH SCOREBOARD", "%s  ·  %d ROUNDS  ·  RATING %s" % [result.get("map", ""), rounds.size(),str(version)+".0" if version>0 else "—"], 0)
	var parties:=MatchParties.index(result,players,ui.ui_language=="ru")
	var own: Dictionary = players[0]
	var parts:=RatingPanel.evidence(own,rounds.size())
	RatingPanel.build(card,own,parts,rounds.size(),ui.ui_language=="ru",mvp_index==0)
	var controls := _row(card)
	controls.add_child(ui._label("SORT BY", 11, MUTED, true))
	_picker(ui, controls, ["RATING", "KILLS", "DEATHS", "ASSISTS", "K/D", "ADR", "HS %", "KAS %", "MULTI"], ui.scoreboard_sort, func(value: String):
		ui.scoreboard_sort = value
		ui.scoreboard_ascending = false
		ui._show_page(ui.active_page))
	controls.add_child(ui._button("ASCENDING" if ui.scoreboard_ascending else "DESCENDING", func():
		ui.scoreboard_ascending = not ui.scoreboard_ascending
		ui._show_page(ui.active_page), false))
	for team_id in range(2):
		var score: int = int(result["our_score"] if team_id == 0 else result["enemy_score"])
		var team_title := "YOUR TEAM" if team_id == 0 else str(result.get("opponent", "OPPONENT"))
		var opponent_score:=int(result["enemy_score"] if team_id==0 else result["our_score"])
		var heading:=_row(card)
		var heading_text: Label=ui._label(ui._t("%s  ·  %d ROUNDS WON")%[team_title,score],14,ResultBadge.tint(ResultBadge.outcome(score,opponent_score)),true)
		heading_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		heading.add_child(heading_text)
		ResultBadge.make(heading,score,opponent_score,ui.ui_language=="ru")
		var table := _grid(card, 11)
		table.add_theme_constant_override("h_separation", 8)
		_cells(ui, table, ["PLAYER", "ROLE", "K", "D", "A", "K/D", "ADR", "HS %", "KAS %", "2K+", "RATING"], MUTED, true)
		for p in sorted_team(players, team_id, ui.scoreboard_sort, ui.scoreboard_ascending, rounds.size()):
			var snapshot := LevelBadge.snapshot(result.get("lobby",{}),str(p["id"]))
			table.set_meta("recorded_club",ClubBadge.recorded(p,result.get("lobby",{})))
			var display_name := MatchParties.prefix(parties.get(str(p["id"]),{})) + str(p["name"]) + (" ★" if str(p["id"]) == mvp_id else "") + (" (YOU)" if p["id"] == "you" else "")
			_cells(ui, table, [display_name, p["role"], str(int(p["kills"])), str(int(p["deaths"])), str(int(p["assists"])), Stats.ratio(p["kills"], p["deaths"]), "%.1f" % scoreboard_value(p, "ADR", rounds.size()), Stats.percent(p["headshots"], p["kills"]), Stats.percent(p["kas"], rounds.size()), str(int(p["multi"])), "%.2f" % float(p["rating"])], GREEN if p["id"] == "you" else WHITE, false, str(p["id"]), bool(p.get("potential_account_buyer", false)), bool(p.get("potential_smurf", false)), Attributes.match_prospect(result.get("lobby",{}),str(p["id"])), int(snapshot.get("elo",-1)), int(snapshot.get("rank",0)),{},RankedGrief.label(p,ui.ui_language=="ru"),RankedGrief.tooltip(p,ui.ui_language=="ru"))
	card.add_child(ui._label("★ MVP · KAS: kill, assist or survival · 2K+: multi-kill rounds · —: no denominator", 10, MUTED, false))
