extends RefCounted


const ClubNames = preload("res://scripts/game_data.gd")
const Workspace = preload("res://scripts/interface_ui.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const RoleLabels=preload("res://scripts/hltv_teams/role_labels.gd")
const ProfileName = preload("res://scripts/profile_name_badge.gd")

const Stats = preload("res://scripts/pro_stats.gd")
const HLTVDirectory = preload("res://scripts/hltv_scene_ui.gd")
const PersonDossier = preload("res://scripts/identity_pro_dossier.gd")
const ClubReport = preload("res://scripts/identity_club_report.gd")
const Period = preload("res://scripts/hltv_statistics/profile_period.gd")
const ProfileSheet = preload("res://scripts/hltv_statistics/profile_sheet.gd")
const ProfileLayout = preload("res://scripts/profile_layout.gd")
const World = preload("res://scripts/faceit_world.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Portal=preload("res://scripts/hltv_design.gd")
const LiveSheet = preload("res://scripts/hltv_statistics/workspace.gd")
const SheetKit = preload("res://scripts/hltv_teams/kit.gd")
const BG := SheetKit.DARK
const PANEL := SheetKit.CARD
const LINE := SheetKit.LINE
const BLUE := SheetKit.SKY
const WHITE := SheetKit.WHITE
const MUTED := SheetKit.MUTED
const GREEN := SheetKit.GREEN
const RED := SheetKit.RED
const PAGE_SIZE := 12
const HISTORY_SIZE := 20
const MatchSheet = preload("res://scripts/hltv_statistics/match_sheet.gd")
const SeriesIndex = preload("res://scripts/hltv_statistics/series_index.gd")
const SeriesSheet = preload("res://scripts/hltv_statistics/series_sheet.gd")
const CupBracket = preload("res://scripts/hltv_statistics/cup_bracket.gd")
const CupIndex = preload("res://scripts/hltv_statistics/cup_index.gd")
const CupMaps = preload("res://scripts/hltv_statistics/cup_maps.gd")
const MapMeta = preload("res://scripts/hltv_statistics/map_meta.gd")
const BROADCAST_HOME := SheetKit.SKY
const BROADCAST_AWAY := SheetKit.GOLD
const BROADCAST_INK := Color("#eef4fa")
const BROADCAST_MUTED := Color("#a5b8ca")

static func loc(_ui,_en: String,ru: String) -> String:
	return ru

static func panel(ui,parent: Control,title: String = "",compact: bool = false) -> VBoxContainer:
	var outer := PanelContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_stylebox_override("panel",SheetKit.skin(PANEL,LINE,14))
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(outer)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,8 if compact else 14)
	outer.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",4 if compact else 10)
	margin.add_child(box)
	if not title.is_empty():
		box.add_child(ui._label(title,18,BLUE,true))
	return box

static func _action(ui,title: String,callback: Callable,primary: bool = false) -> Button:
	var b: Button = ui._button(title,callback,primary)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = 42
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_stylebox_override("normal",SheetKit.skin(SheetKit.SELECTED if primary else BG,LINE,7))
	b.add_theme_stylebox_override("hover",SheetKit.skin(SheetKit.HIGH,BLUE,7))
	b.add_theme_color_override("font_color",WHITE)
	b.add_theme_color_override("font_hover_color",WHITE)
	b.add_theme_color_override("font_pressed_color",WHITE)
	b.add_theme_stylebox_override("pressed",SheetKit.skin(SheetKit.SELECTED,BLUE,7))
	return b

static func _scroll(ui,offset: int) -> void:
	if is_instance_valid(ui.page_scroll):
		ui.page_scroll.set_deferred("scroll_vertical",offset)

static func _cell(ui,parent: Control,value: String,width: int,color: Color = WHITE) -> void:
	var label: Label = ui._label(value,15,color,false)
	label.custom_minimum_size.x = width
	label.add_theme_font_size_override("font_size",14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text=value
	label.mouse_filter=Control.MOUSE_FILTER_PASS
	parent.add_child(label)

static func _line(ui,parent: Control,alternate: bool = false) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel",ui._make_style(BG if alternate else Color("#142132"),LINE,0))
	parent.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	row.custom_minimum_size.y = 42
	p.add_child(row)
	return row

static func score_cell(ui,parent: Control,a: int,b: int,large: bool=false) -> void:
	var plate := PanelContainer.new()
	plate.custom_minimum_size=Vector2(94,54)
	var edge := Color("#547d69") if a>b else (Color("#80545d") if b>a else LINE)
	plate.add_theme_stylebox_override("panel",ui._make_style(Color("#111b27"),edge,7))
	parent.add_child(plate)
	var margin := MarginContainer.new()
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,7)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,5)
	plate.add_child(margin)
	var scores := HBoxContainer.new()
	scores.alignment=BoxContainer.ALIGNMENT_CENTER
	scores.add_theme_constant_override("separation",5)
	margin.add_child(scores)
	for index in range(3):
		var value := str(a) if index==0 else (str(b) if index==2 else ":")
		var tint := GREEN if (index==0 and a>b) or (index==2 and b>a) else (MUTED if index==1 else WHITE)
		var number: Label = ui._label(value,24 if large else 21,tint,true)
		number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		number.custom_minimum_size.x=25 if index!=1 else 8
		scores.add_child(number)

static func _pass_mouse_events(node: Node) -> void:
	# Nested buttons (team links) own their clicks; only decorative content
	# should bubble to the enclosing match surface.
	if node is BaseButton: return
	if node is Control:
		(node as Control).mouse_filter=Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		_pass_mouse_events(child)

static func _person_dossier(parent: Control,data: Dictionary,p: Dictionary,span: Vector2i) -> VBoxContainer:
	var card:=ProfileSheet.card(parent)
	card.name="HLTVPersonDossier"
	ProfileSheet.title(card,"Статистика игрока","grid","Официальные карты  /  "+Period.interval(span))
	ProfileSheet.rule(card)
	if p.is_empty():
		ProfileSheet.text(card,"За выбранный период нет официальных карт.",19,MUTED)
	else:
		var table:=GridContainer.new()
		table.columns=3
		table.add_theme_constant_override("h_separation",40)
		table.add_theme_constant_override("v_separation",17)
		card.add_child(table)
		for cell in [["Убийства",str(p.kills)],["Смерти",str(p.deaths)],["Ассисты",str(p.assists)],
				["KPR","%.2f"%p.kpr],["DPR","%.2f"%p.dpr],["AVG","%.1f"%p.avg_kills],
				["HS","%.1f%%"%p.hs_pct],["KAST","%.1f%%"%p.kast],["Победы","%.1f%%"%(100.0*float(p.wins)/int(p.maps))]]:
			var line:=ProfileSheet.row(table,10)
			ProfileSheet.text(line,cell[0],18,MUTED,false,-1)
			ProfileSheet.text(line,cell[1],22,WHITE,true)
	if data.is_empty(): return card
	ProfileSheet.rule(card)
	ProfileSheet.title(card,"Достижения","cup","За карьеру")
	var honors:Dictionary=data.honors
	var medals:=ProfileSheet.row(card,18)
	for spec in [["Титулы",honors.titles],["MVP",honors.mvps],["Топ-20",honors.top20],["№ 1",honors.number_one]]:
		var stat:=ProfileSheet.row(medals,3,false)
		ProfileSheet.text(stat,spec[0],16,MUTED,false,-1)
		ProfileSheet.text(stat,str(spec[1]),26,SheetKit.GOLD if int(spec[1])>0 else SheetKit.INK,true,-1)
	ProfileSheet.rule(card)
	var tiers:=ProfileSheet.row(card,20)
	ProfileSheet.text(tiers,"Карты за период по уровням",18,MUTED,false,-1)
	for pair in [["T1",SheetKit.GOLD],["T2",BLUE],["T3",MapMeta.COLORS.T3]]:
		ProfileSheet.text(tiers,pair[0]+"   "+str(data.tiers[pair[0]]),18,pair[1],true)
	var other:=int(data.maps)-int(data.tiers.T1)-int(data.tiers.T2)-int(data.tiers.T3)
	if other>0: ProfileSheet.text(tiers,"Прочие   "+str(other),18,MUTED,true)
	var note:="Карты с проверкой состава: %d    /    Из старого архива: %d"%[data.verified_maps,data.legacy_maps]
	ProfileSheet.text(card,note,15,MUTED,false,-1)
	return card
