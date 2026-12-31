extends RefCounted

const TableText = preload("res://scripts/ui_text_readability.gd")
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

static func _picker(ui, parent: Control, options: Array, current: String, on_change: Callable) -> OptionButton:
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(130, 30)
	picker.add_theme_font_size_override("font_size", 14)
	for option in options:
		picker.add_item(ui._t(str(option)))
	picker.select(maxi(0, options.find(current)))
	picker.item_selected.connect(func(index: int): on_change.call(str(options[index])))
	parent.add_child(picker)
	return picker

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
			var player_width := 236 if table.has_meta("scoreboard") else 151
			var profile: Button = ui._profile_button(profile_id, str(values[i]), 24, player_width)
			ClubBadge.attach(ui,profile,str(table.get_meta("recorded_club","")),ClubBadge.INLINE_SIZE,true)
			if table.has_meta("scoreboard"):
				profile.add_theme_font_override("font",TableText.overlay_font())
			profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_player_cell(ui, table, profile, flagged, float(player_width), smurf, prospect, elo, rank,grief_text,grief_tooltip)
			continue
		var label: Label = ui._label(str(values[i]), 11 if heading else 12, MUTED if heading else color, true)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.y = 21
		if table.has_meta("scoreboard"):
			label.add_theme_font_override("font",TableText.overlay_font(heading))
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

# Presentation only: lifetime counters and archived samples are kept separate.
const StatDesign=preload("res://scripts/faceit_social_design.gd")
const STAT_ORANGE:=Color("#ff9457")
const STAT_GREEN:=Color("#79d5a5")
const STAT_RED:=Color("#f18a91")
const STAT_BLUE:=Color("#91bff1")
const STAT_GOLD:=Color("#e9c47a")
const STAT_MUTED:=Color("#a1aab8")
const STAT_INK:=Color("#edf0f5")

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
