extends "res://scripts/aim_hub_ui/kit.gd"

const Bracket = preload("res://scripts/aim_hub_ui/bracket.gd")
const CupCards = preload("res://scripts/aim_hub_ui/cup_cards.gd")
const Cups = preload("res://scripts/aim_hub_ui/cups.gd")
const Duels = preload("res://scripts/aim_hub_ui/duels.gd")
const Fixtures = preload("res://scripts/aim_hub_ui/fixtures.gd")
const History = preload("res://scripts/aim_hub_ui/history.gd")
const Home = preload("res://scripts/aim_hub_ui/home.gd")
const Profile = preload("res://scripts/aim_hub_ui/profile.gd")

const ArenaMark = Home.ArenaMark
const HeroPattern = Home.HeroPattern
const ArenaBrand = Home.ArenaBrand
const RoundShareChart = Profile.RoundShareChart
const CupEmblem = CupCards.CupEmblem
const CupTreeCanvas = Bracket.CupTreeCanvas
const CupMiniMap = Bracket.CupMiniMap
const CupScrollBudget = Bracket.CupScrollBudget
const DuelMomentum = History.DuelMomentum

static func build(ui) -> void:
	Aim.sync_cups(ui.career)
	var s := Aim.state(ui.career)
	var cal := Calendar.state(ui.career)
	var busy: bool = ui.activity_busy or ui.match_busy
	var size := UISizes.workspace_size(ui)
	var compact := size.x<1050.0
	var root := column(ui.page_container,6)
	root.name = "AimHubWebsite"
	root.theme = platform_theme()
	var browser := Home.brand_bar(root,"Арена дуэлей 1 на 1",compact,true)
	avatar(browser,ui,"you",34 if compact else 38)
	var profile := column(browser,0)
	profile.size_flags_horizontal = Control.SIZE_SHRINK_END
	profile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	profile.custom_minimum_size.x = 142 if compact else 188
	var who := profile_link(ui,profile,"you",str(ui.career.get("player_name","Игрок")),16,WHITE)
	who.add_theme_font_override("font",BOLD)
	var elo_label := strong_label("AIM Elo  %d"%int(s["elo"]),14,ORANGE)
	elo_label.name = "AimHeroElo"
	profile.add_child(elo_label)
	Home._divider(browser,true)
	var energy := label("Энергия %d/100"%int(cal["energy"]),15,WHITE)
	energy.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	energy.clip_text = false
	energy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	energy.name = "AimEnergy"
	browser.add_child(energy)
	var close := action(browser,"←  Назад",Callable(ui,"_aim_close"),false,false,36)
	close.name = "AimBrowserClose"
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.custom_minimum_size.x = 106
	close.disabled = busy
	var page := column(root,9)
	var nav := PanelContainer.new()
	nav.add_theme_stylebox_override("panel",_flat(PANEL,9,5,3))
	page.add_child(nav)
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation",4)
	tabs.add_theme_constant_override("v_separation",4)
	nav.add_child(tabs)
	var icons := {"DUELS":"AIM","CUPS":"TOURNAMENTS","HISTORY":"STATS","LADDER":"LADDER","MONTHLY":"CALENDAR","PROFILES":"ROSTER"}
	for tab in TABS + ["TRAINING"]:
		var develops: bool = tab=="TRAINING"
		var caption := "Тренировки и навыки" if develops else Home._tab_name(ui,tab)
		var callback := Callable(ui,"_open_career_page").bind("TRAINING") if develops else Callable(ui,"_aim_switch_tab").bind(tab)
		var b := action(tabs,caption,callback,false,false,34)
		b.name = "AimDevelopment" if develops else "AimTab"+tab
		b.icon = Assets.nav_icon(str(icons.get(tab,"TRAINING")))
		style_tab(b,ui.aim_tab==tab)
		b.custom_minimum_size.x = ceilf(BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,UISizes.TextReadability.CONTROL_TEXT).x)+60.0
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.disabled = busy

	if ui.activity_busy and ui.activity_name=="AIM_DUEL":
		if ui.aim_tab=="CUPS": Home._live_cup(ui,page,s)
		else: Home._live_duel(ui,page)
		return
	if ui.aim_tab=="PROFILES":
		Profile._platform_profile(ui,page)
		return
	ui._build_duel_challenges(page)
	match ui.aim_tab:
		"CUPS": Cups._cups(ui, page, s)
		"HISTORY":
			var archive := column(page,9)
			archive.name = "AimHistoryBody"
			History._history(ui,archive,s)
		"LADDER": _ladder(ui, page, s)
		"MONTHLY": MonthlyUI.build(ui,page)
		_: Duels._duels(ui, page, s, cal)

static func _ladder(ui, page: Control, s: Dictionary) -> void:
	preload("res://scripts/aim_ladder_ui.gd").new().build(ui, page, s)

# A small fixed-width rank plaque, shared by lifetime and seasonal boards.
static func rank_style(rank_label: Label,rank: int,tint: Color,own: bool=false) -> void:
	if rank<1 or (rank>5 and not own): return
	rank_label.add_theme_font_size_override("font_size",14)
	var plate := surface(Color("#19202b").lerp(tint,0.15),tint.darkened(0.42),0)
	plate.set_corner_radius_all(5)
	plate.border_width_bottom=2
	rank_label.add_theme_stylebox_override("normal",plate)

static func _tab_name(ui, tab: String) -> String:
	return Home._tab_name(ui, tab)

static func subviews(ui,parent: Control,key: String,titles: Array) -> Array:
	return Home.subviews(ui, parent, key, titles)

static func mark(parent: Control, extent: Vector2, tint: Color = ORANGE, glyph: String = "TARGET") -> void:
	Home.mark(parent, extent, tint, glyph)

static func _divider(parent: Control, tall: bool = false) -> void:
	Home._divider(parent, tall)

static func brand_bar(parent: Control, subtitle: String, compact: bool = false, dense: bool = false) -> HBoxContainer:
	return Home.brand_bar(parent, subtitle, compact, dense)

static func _live_cup(ui,page: Control,s: Dictionary) -> void:
	Home._live_cup(ui, page, s)

static func _live_duel(ui,parent: Control,cup_hero: HBoxContainer=null) -> void:
	Home._live_duel(ui, parent, cup_hero)

static func refresh_live_duel(ui) -> void:
	Home.refresh_live_duel(ui)

static func profile_round_share(entry: Dictionary) -> Variant:
	return Profile.profile_round_share(entry)

static func _platform_profile(ui, page: Control) -> void:
	Profile._platform_profile(ui, page)

static func refresh_duel_queue(ui) -> void:
	Duels.refresh_duel_queue(ui)

static func _duels(ui, page: Control, s: Dictionary, cal: Dictionary) -> void:
	Duels._duels(ui, page, s, cal)

static func cup_pairs(cup: Dictionary) -> Array:
	return CupCards.cup_pairs(cup)

static func player_path(cup: Dictionary,stages: Array) -> Array:
	return Bracket.player_path(cup, stages)

static func _cup_aim_record(career:Dictionary,id:String) -> Dictionary:
	return Bracket._cup_aim_record(career, id)

static func _cup_entrant_card(ui,parent:Control,id:String,seed:int) -> VBoxContainer:
	return Bracket._cup_entrant_card(ui, parent, id, seed)

static func _bracket(ui,parent:Control,cup:Dictionary) -> void:
	Fixtures._bracket(ui, parent, cup)

static func _sync_bracket(ui,bracket:Control,cup:Dictionary,stages:Array,selection:int=-1) -> void:
	Fixtures._sync_bracket(ui, bracket, cup, stages, selection)

static func _cups(ui,page:Control,_s:Dictionary) -> void:
	Cups._cups(ui, page, _s)

static func cup_host(ui) -> Control:
	return Cups.cup_host(ui)

static func refresh_cups(ui) -> bool:
	return Cups.refresh_cups(ui)

static func warm_history_portraits(ui,opponent: String) -> void:
	await History.warm_history_portraits(ui, opponent)

static func refresh_history(ui) -> bool:
	return History.refresh_history(ui)

static func _history(ui, page: Control, s: Dictionary) -> void:
	History._history(ui, page, s)

static func open_calendar_duel(ui,last: Dictionary) -> void:
	History.open_calendar_duel(ui, last)

static func round_report(result: Dictionary) -> Dictionary:
	return History.round_report(result)
