extends RefCounted

const ClubNames = preload("res://scripts/game_data.gd")
const Workspace = preload("res://scripts/interface_ui.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const ProfileName = preload("res://scripts/profile_name_badge.gd")

const Stats = preload("res://scripts/pro_stats.gd")
const HLTVDirectory = preload("res://scripts/hltv_scene_ui.gd")
const PersonDossier = preload("res://scripts/identity_pro_dossier.gd")
const ClubReport = preload("res://scripts/identity_club_report.gd")
const Visuals = preload("res://scripts/identity_career_visuals.gd")
const ProfileLayout = preload("res://scripts/profile_layout.gd")
const World = preload("res://scripts/faceit_world.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Portal=preload("res://scripts/hltv_design.gd")
const BG := Color("#202b35")
const PANEL := Color("#293743")
const LINE := Color("#394957")
const BLUE := Color("#91b9e8")
const WHITE := Color("#eef4fa")
const MUTED := Color("#a5b8ca")
const GREEN := Color("#8bd59a")
const RED := Color("#ec9a9a")
const PAGE_SIZE := 12
const HISTORY_SIZE := 20
const BROADCAST_HOME := Color("#247aa5")
const BROADCAST_AWAY := Color("#a18a47")
const BROADCAST_INK := Color("#eef4fa")
const BROADCAST_MUTED := Color("#a5b8ca")
const TAB_ICONS := {"players":"STATS","teams":"ROSTER","events":"TOURNAMENTS","results":"LIVE","roster":"CAREER"}

static func loc(_ui,_en: String,ru: String) -> String:
	return ru

static func panel(ui,parent: Control,title: String = "") -> VBoxContainer:
	var outer := PanelContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_stylebox_override("panel",preload("res://scripts/hltv_design.gd").surface(Color("#172535")))
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(outer)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,14)
	outer.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",10)
	margin.add_child(box)
	if not title.is_empty():
		box.add_child(ui._label(title,14,BLUE,true))
	return box

static func _metric_tile(ui,parent: Control,title: String,value: String,caption: String,callback: Callable,name: String) -> void:
	var card := Button.new()
	card.name=name
	card.text=""
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.custom_minimum_size=Vector2(190,92)
	card.focus_mode=Control.FOCUS_ALL
	card.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	card.tooltip_text=caption+" · Открыть раздел"
	var tile_skin: StyleBoxFlat=ui._make_style(Color("#293743"),Color("#455a70"),8)
	tile_skin.border_width_top=2
	tile_skin.border_width_left=2
	tile_skin.shadow_color=Color("#000000",0.16)
	tile_skin.shadow_size=3
	tile_skin.shadow_offset=Vector2(0,1)
	card.add_theme_stylebox_override("normal",tile_skin)
	card.add_theme_stylebox_override("hover",ui._make_style(Color("#34485b"),BLUE,8))
	card.add_theme_stylebox_override("pressed",ui._make_style(Color("#304253"),BLUE,8))
	card.pressed.connect(callback)
	parent.add_child(card)
	var margin:=MarginContainer.new()
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,12)
	card.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content:=VBoxContainer.new()
	content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation",2)
	margin.add_child(content)
	for item in [ui._label(title,11,MUTED,true),ui._label(value,24,WHITE,true),ui._label(caption,11,MUTED,false)]:
		item.mouse_filter=Control.MOUSE_FILTER_IGNORE
		content.add_child(item)

static func _hero(ui,parent: Control) -> void:
	var hero:=preload("res://scripts/hltv_design.gd").banner(ui,parent,"Статистика","Официальные матчи, история игроков и аналитика команд","PRO_STATS")
	hero.name="HLTVHero"


static func build(ui) -> void:
	var root := panel(ui,ui.page_container)
	root.name = "ProStatisticsPortal"
	_hero(ui,root)
	var opts := {"days":0,"tier":"","map":"","event":"","team":"","min":1,"query":"","sort":"rating","page":0,"view":"players","player":"","match":0,"expanded":false,"player_tab":"overview","back":[],"group":"","group_key":"","history_days":0,"history_map":"","history_outcome":"","history_order":"date","player_name":""}
	# Automatic world-clock refresh must preserve filters, match details and back stack.
	if bool(ui.get("live_page_refreshing")):
		var saved: Variant=ui.get_meta("hltv_statistics_view_state",{})
		if saved is Dictionary: opts.merge(saved,true)
	ui.set_meta("hltv_statistics_view_state",opts)
	var pending_player := str(ui.get_meta("hltv_pending_player",""))
	if ui.has_meta("hltv_pending_player"): ui.remove_meta("hltv_pending_player")
	var pending_match := int(ui.get_meta("hltv_pending_match",-1))
	if ui.has_meta("hltv_pending_match"):
		ui.remove_meta("hltv_pending_match")
		if pending_match>=0:
			opts["view"]="results"
			opts["page"]=0
			opts["back"]=[]
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation",8)
	tabs.add_theme_constant_override("v_separation",8)
	root.add_child(tabs)
	var filter_box := panel(ui,root,"ФИЛЬТРЫ И ПОИСК")
	filter_box.name = "HLTVListFilters"
	var filter_frame := filter_box.get_parent().get_parent() as Control
	filter_frame.name = "HLTVListFiltersFrame"
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation",12)
	filters.add_theme_constant_override("v_separation",8)
	filter_box.add_child(filters)
	var body := VBoxContainer.new()
	body.name = "ProStatisticsResults"
	root.add_child(body)
	body.set_meta("stats_tabs",tabs)
	body.set_meta("filters",filter_frame)
	for item in [["players","ИГРОКИ"],["teams","КОМАНДЫ"],["events","ТУРНИРЫ"],["results","РЕЗУЛЬТАТЫ"],["roster","СОСТАВЫ"]]:
		var tab := _action(ui,str(item[1]),_view.bind(ui,body,opts,str(item[0])),item[0]=="players")
		tab.name = "ProStatsTab_" + str(item[0])
		tab.icon=Art.nav_icon(str(TAB_ICONS.get(str(item[0]),"STATS")),item[0]=="players")
		tab.expand_icon=true
		tab.add_theme_constant_override("icon_max_width",18)
		tab.custom_minimum_size.x=165
		tabs.add_child(tab)
	var archive := HLTVDirectory.filtered(ui)
	var overview := HFlowContainer.new()
	overview.name = "HLTVOverviewMetrics"
	overview.add_theme_constant_override("h_separation",10)
	overview.add_theme_constant_override("v_separation",10)
	root.add_child(overview)
	body.set_meta("metrics",overview)
	root.move_child(overview,2)
	var player_total := HLTVDirectory.player_index(ui).size()
	_metric_tile(ui,overview,"ИГРОКОВ В БАЗЕ",str(player_total),"с официальной статистикой",_view.bind(ui,body,opts,"players"),"HLTVOverviewMetric_players")
	_metric_tile(ui,overview,"КОМАНД",str(HLTVDirectory.archive_groups(ui,"team").size()),"в архиве матчей",_view.bind(ui,body,opts,"teams"),"HLTVOverviewMetric_teams")
	_metric_tile(ui,overview,"ТУРНИРОВ",str(HLTVDirectory.archive_groups(ui,"event").size()),"учтено в карьере",_view.bind(ui,body,opts,"events"),"HLTVOverviewMetric_events")
	_metric_tile(ui,overview,"КАРТ В АРХИВЕ",str(archive.size()),"официальные протоколы",_view.bind(ui,body,opts,"results"),"HLTVOverviewMetric_results")
	var event_values: Array = [""]
	var event_labels: Array = ["Все турниры"]
	for entry in HLTVDirectory.archive_groups(ui,"event"):
		event_values.append(str(entry["name"]))
		event_labels.append(str(entry["name"]))
	_option(ui,filters,body,opts,"event","Турнир",event_labels,event_values)
	var team_values: Array = [""]
	var team_labels: Array = ["Все команды"]
	for entry in HLTVDirectory.archive_groups(ui,"team"):
		team_values.append(str(entry["name"]))
		team_labels.append(ClubNames.club_display_name(str(entry["name"])))
	_option(ui,filters,body,opts,"team","Команда",team_labels,team_values)
	_option(ui,filters,body,opts,"days","Период",["Вся история","30 дней","90 дней","180 дней","365 дней"],[0,30,90,180,365])
	_option(ui,filters,body,opts,"tier","Уровень",["Все","T1","T2","T3"],["","T1","T2","T3"])
	_option(ui,filters,body,opts,"map","Карта",["Все","Mirage","Inferno","Ancient","Nuke","Anubis"],["","MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"])
	_option(ui,filters,body,opts,"min","Мин. карт",["1","5","10","25","50","100","250"],[1,5,10,25,50,100,250])
	var search := LineEdit.new()
	search.name = "HLTVSearch"
	search.placeholder_text = "Поиск игрока"
	search.text=str(opts.get("query",""))
	search.clear_button_enabled=true
	search.custom_minimum_size = Vector2(220,40)
	search.add_theme_font_size_override("font_size",14)
	search.add_theme_stylebox_override("normal",ui._make_style(Color("#182532"),LINE,4))
	search.add_theme_stylebox_override("focus",ui._make_style(Color("#1e3041"),BLUE,4))
	search.add_theme_color_override("font_color",WHITE)
	search.add_theme_color_override("font_placeholder_color",MUTED)
	filters.add_child(search)
	search.text_submitted.connect(_search.bind(ui,body,opts))
	var find_button := _action(ui,"НАЙТИ",func(): _search(search.text,ui,body,opts))
	find_button.custom_minimum_size.x=72
	filters.add_child(find_button)
	if not pending_player.is_empty():
		_enter(ui,body,opts,"player",{"player":pending_player})
	elif pending_match>0:
		_enter(ui,body,opts,"match",{"match":pending_match})
	else:
		_render(ui,body,opts)

static func _action(ui,title: String,callback: Callable,primary: bool = false) -> Button:
	var b: Button = ui._button(title,callback,primary)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = 38
	b.add_theme_font_size_override("font_size",13)
	b.add_theme_stylebox_override("normal",ui._make_style(Color("#236293") if primary else BG,LINE,3))
	b.add_theme_stylebox_override("hover",ui._make_style(Color("#375874"),BLUE,3))
	b.add_theme_color_override("font_color",WHITE)
	b.add_theme_color_override("font_hover_color",WHITE)
	b.add_theme_color_override("font_pressed_color",WHITE)
	b.add_theme_stylebox_override("pressed",ui._make_style(Color("#426584"),BLUE,3))
	return b

static func _option(ui,parent: Control,body: VBoxContainer,opts: Dictionary,key: String,label: String,labels: Array,values: Array) -> void:
	var group := VBoxContainer.new()
	parent.add_child(group)
	group.add_child(ui._label(label,12,MUTED,false))
	var option := OptionButton.new()
	option.name = "ProStatsFilter_" + key
	option.add_theme_stylebox_override("normal",ui._make_style(BG,LINE,3))
	option.add_theme_color_override("font_color",WHITE)
	option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	option.fit_to_longest_item = false
	var filter_widths := {"event":190,"team":180,"days":142,"tier":124,"map":136,"min":112}
	option.custom_minimum_size = Vector2(float(filter_widths.get(key,150)),40)
	option.add_theme_font_size_override("font_size",14)
	for title in labels:
		option.add_item(str(title))
		option.get_popup().set_item_tooltip(option.item_count-1,str(title))
		if key == "team" and option.item_count <= values.size():
			Art.club_option(option,option.item_count-1,str(values[option.item_count-1]))
	group.add_child(option)
	var selected := values.find(opts.get(key))
	option.select(maxi(0,selected))
	option.tooltip_text=option.get_item_text(option.selected)
	option.item_selected.connect(func(index: int): option.tooltip_text=option.get_item_text(index))
	option.item_selected.connect(_filter.bind(ui,body,opts,key,values))

static func _filter(index: int,ui,body: VBoxContainer,opts: Dictionary,key: String,values: Array) -> void:
	if index<0 or index>=values.size(): return
	var offset: int = ui.page_scroll.scroll_vertical if key.begins_with("history_") else 0
	opts[key] = values[index]
	opts["page"] = 0
	_render(ui,body,opts)
	_scroll(ui,offset)

static func _search(value: String,ui,body: VBoxContainer,opts: Dictionary) -> void:
	opts["query"] = value.strip_edges()
	_view(ui,body,opts,"players")

static func _scroll(ui,offset: int) -> void:
	if is_instance_valid(ui.page_scroll):
		ui.page_scroll.set_deferred("scroll_vertical",offset)

static func _view(ui,body: VBoxContainer,opts: Dictionary,view: String) -> void:
	opts["back"] = []
	opts["view"] = view
	opts["page"] = 0
	if view=="roster":
		ui._initialize_career_market()
	_render(ui,body,opts)
	if preload("res://scripts/ui_motion.gd").enabled(ui): preload("res://scripts/ui_motion.gd").reveal(body)
	_scroll(ui,0)

static func _enter(ui,body: VBoxContainer,opts: Dictionary,view: String,changes: Dictionary) -> void:
	var previous := opts.duplicate()
	previous.erase("back")
	previous["scroll"] = ui.page_scroll.scroll_vertical if is_instance_valid(ui.page_scroll) else 0
	var stack: Array = opts["back"]
	stack.append(previous)
	if stack.size()>64: stack.pop_front()
	opts.merge(changes,true)
	opts["view"] = view
	opts["page"] = 0
	_render(ui,body,opts)
	if preload("res://scripts/ui_motion.gd").enabled(ui): preload("res://scripts/ui_motion.gd").reveal(body)
	_scroll(ui,0)

static func _back(ui,body: VBoxContainer,opts: Dictionary) -> void:
	var stack: Array = opts["back"]
	if stack.is_empty():
		_view(ui,body,opts,"players")
		return
	var previous: Dictionary = stack.pop_back()
	var offset := int(previous.get("scroll",0))
	previous.erase("scroll")
	opts.merge(previous,true)
	_render(ui,body,opts)
	_scroll(ui,offset)

static func _back_button(ui,body: VBoxContainer,opts: Dictionary) -> void:
	var b := _action(ui,"‹ НАЗАД",_back.bind(ui,body,opts))
	b.name = "HLTVBack"
	body.add_child(b)

static func _page(ui,body: VBoxContainer,opts: Dictionary,delta: int) -> void:
	opts["page"] = maxi(0,int(opts["page"])+delta)
	_render(ui,body,opts)
	if preload("res://scripts/ui_motion.gd").enabled(ui): preload("res://scripts/ui_motion.gd").reveal(body)
	_scroll(ui,0)

static func _sort(ui,body: VBoxContainer,opts: Dictionary,key: String) -> void:
	opts["sort"] = key
	opts["page"] = 0
	_render(ui,body,opts)

static func _player(ui,body: VBoxContainer,opts: Dictionary,id: String,player_name: String = "") -> void:
	_enter(ui,body,opts,"player",{"player":id,"player_name":player_name,"history_days":0,"history_map":"","history_outcome":"","history_order":"date"})

static func _match(ui,body: VBoxContainer,opts: Dictionary,id: int) -> void:
	_enter(ui,body,opts,"match",{"match":id})

static func _group(ui,body: VBoxContainer,opts: Dictionary,key: String,name: String) -> void:
	_enter(ui,body,opts,"group",{"group":name,"group_key":key})

static func _render(ui,body: VBoxContainer,opts: Dictionary) -> void:
	if not is_instance_valid(body):
		return
	body.set_meta("pro_stats_view",str(opts["view"]))
	body.set_meta("hltv_page",int(opts["page"]))
	body.set_meta("hltv_player",str(opts["player"]))
	var top_view := str(opts["view"])
	var stack: Array = opts["back"]
	if not stack.is_empty(): top_view = str(stack[0]["view"])
	var tabs: HFlowContainer=body.get_meta("stats_tabs")
	for tab in tabs.get_children():
		var tab_key:=str(tab.name).trim_prefix("ProStatsTab_")
		var active := tab_key==top_view
		tab.icon=Art.nav_icon(str(TAB_ICONS.get(tab_key,"STATS")),active)
		preload("res://scripts/hltv_design.gd").tab(tab,active)
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var detail := str(opts["view"]) in ["player","match","group","roster"]
	var filter_frame := body.get_meta("filters") as Control
	if is_instance_valid(filter_frame): filter_frame.visible = not detail
	var overview := body.get_meta("metrics") as Control
	if is_instance_valid(overview): overview.visible = not detail and str(opts["view"]) == "players"
	var maps := HLTVDirectory.filtered(ui) if detail else HLTVDirectory.filtered(ui,int(opts["days"]),str(opts["tier"]),str(opts["map"]),str(opts["event"]),str(opts["team"]))
	var state := Stats.state(ui.career)
	body.add_child(ui._label("Карт в выборке: %d / %d · рейтинг движка (не официальный рейтинг HLTV)" % [maps.size(),state["maps"].size()],12,MUTED,false))
	if int(state["discarded"]) > 0:
		body.add_child(ui._label("Архив хранит последние 6000 официальных карт.",11,MUTED,false))
	if maps.is_empty() and not detail:
		var empty: Label = ui._label("Нет официальных карт по выбранным фильтрам. Измени фильтры или дождись новых матчей. Старые карты без протоколов недоступны.",14,WHITE,false)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(empty)
		return
	match str(opts["view"]):
		"results": _results(ui,body,opts,maps)
		"teams": _groups(ui,body,opts,maps,"team")
		"events": _groups(ui,body,opts,maps,"event")
		"player": _player_view(ui,body,opts,maps)
		"match": _match_view(ui,body,opts,maps)
		"group": _group_view(ui,body,opts,maps)
		"roster": _roster_view(ui,body,opts)
		_: _players(ui,body,opts,maps)

static func _cell(ui,parent: Control,value: String,width: int,color: Color = WHITE) -> void:
	var label: Label = ui._label(value,12,color,false)
	label.custom_minimum_size.x = width
	label.add_theme_font_size_override("font_size",14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text=value
	label.mouse_filter=Control.MOUSE_FILTER_PASS
	parent.add_child(label)

static func _line(ui,parent: Control,alternate: bool = false) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel",ui._make_style(BG if alternate else Color("#293743"),LINE,0))
	parent.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	row.custom_minimum_size.y = 42
	p.add_child(row)
	return row

static func _name(ui,row: Control,id: String,name: String,callback: Callable) -> void:
	var button := _action(ui,name,callback)
	button.name = "HLTVPlayer_"+id
	button.tooltip_text = name+" · "+"Открыть профиль HLTV"
	button.icon = Portal.portrait(ui,id)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width",30)
	button.custom_minimum_size = Vector2(160,28)
	button.add_theme_font_size_override("font_size",15)
	button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	button.add_theme_color_override("font_color",BLUE)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x=180
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation",0)
	row.add_child(identity)
	identity.add_child(button)
	HLTVDirectory.faceit_strip(ui,identity,id,{},false)

static func _pager(ui,body: VBoxContainer,opts: Dictionary,total: int,size: int = PAGE_SIZE) -> void:
	var pages := maxi(1,ceili(float(total)/size))
	var row := HBoxContainer.new()
	body.add_child(row)
	var prev := _action(ui,"‹",_page.bind(ui,body,opts,-1))
	prev.name = "HLTVPrevious"
	prev.disabled = int(opts["page"]) <= 0
	row.add_child(prev)
	row.add_child(ui._label("%d / %d" % [int(opts["page"])+1,pages],12,MUTED,true))
	var next := _action(ui,"›",_page.bind(ui,body,opts,1))
	next.name = "HLTVNext"
	next.disabled = int(opts["page"])+1 >= pages
	row.add_child(next)

static func _toggle_columns(ui,body: VBoxContainer,opts: Dictionary) -> void:
	opts["expanded"] = not bool(opts["expanded"])
	_render(ui,body,opts)

static func _players(ui,body: VBoxContainer,opts: Dictionary,maps: Array) -> void:
	var ranked := HLTVDirectory.ranked_players(ui,maps,opts)
	var host: Control=body
	if not ranked.is_empty() and Workspace.workspace_size(ui).x>=1390:
		var sides:=Portal.split(body,true,2.55)
		host=sides[0]
		var best: Dictionary=ranked[0]
		var side:=Portal.section(ui,sides[1],"Первый в выборке")
		Portal.picture(side,Portal.portrait(ui,str(best.id)),255,0,false)
		var profile:=_action(ui,str(best.name)+"   ↗",_player.bind(ui,body,opts,str(best.id)),true)
		profile.add_theme_font_size_override("font_size",21)
		side.add_child(profile)
		Portal.pair(ui,side,"Карт",str(best.maps))
		Portal.pair(ui,side,"ADR","%.1f"%best.adr)
		Portal.pair(ui,side,"Рейтинг","%.2f"%best.rating,GREEN)
	var table := panel(ui,host)
	var title := HBoxContainer.new()
	table.add_child(title)
	var heading: Label = ui._label("РЕЙТИНГ ИГРОКОВ" + "  ·  " + str(ranked.size()),20,WHITE,true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(heading)
	title.add_child(_action(ui,"Обычная" if bool(opts["expanded"]) else "Подробная",_toggle_columns.bind(ui,body,opts)))
	var specs: Array = [["Карты","maps",48],["K/D","kd",48],["ADR","adr",48],["AVG","avg_kills",48],["RTG","rating",56]]
	if bool(opts["expanded"]):
		specs = [["Карты","maps",48],["K/D","kd",48],["ADR","adr",48],["AVG","avg_kills",48],["KAST","kast",52],["HS%","hs_pct",48],["RTG","rating",56]]
	var header := _line(ui,table)
	var name: Label = ui._label("Игрок / FACEIT",13,BLUE,true)
	name.custom_minimum_size.x = 180
	name.add_theme_font_size_override("font_size",14)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name)
	_cell(ui,header,"Команды",100,BLUE)
	for spec in specs:
		var b := _action(ui,str(spec[0]),_sort.bind(ui,body,opts,str(spec[1])),opts["sort"]==spec[1])
		b.add_theme_font_size_override("font_size",13)
		b.custom_minimum_size = Vector2(int(spec[2])+12,38)
		b.alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.clip_text = true
		header.add_child(b)
	var offset := int(opts["page"])*PAGE_SIZE
	for i in range(offset,mini(ranked.size(),offset+PAGE_SIZE)):
		var p: Dictionary = ranked[i]
		var row := _line(ui,table,i%2==0)
		_name(ui,row,str(p["id"]),str(p["name"]),_player.bind(ui,body,opts,str(p["id"])))
		var teams := HFlowContainer.new()
		teams.custom_minimum_size.x=100
		teams.size_flags_horizontal=Control.SIZE_FILL
		teams.clip_contents=true
		teams.add_theme_constant_override("h_separation",3)
		teams.add_theme_constant_override("v_separation",2)
		row.add_child(teams)
		teams.tooltip_text=" / ".join(ClubNames.club_display_names(p["teams"].keys()))
		for tag in p["teams"].keys():
			var team_button:=_action(ui,"",_group.bind(ui,body,opts,"team",str(tag)))
			team_button.name="HLTVPlayerTeam_"+str(p["id"])+"_"+str(tag)
			team_button.icon=Art.logo(str(tag))
			team_button.expand_icon=true
			team_button.custom_minimum_size=Vector2(26,26)
			team_button.add_theme_constant_override("icon_max_width",22)
			team_button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			team_button.tooltip_text=ClubNames.club_display_name(str(tag))+" · Открыть историю команды"
			TeamBackdrops.button(team_button,str(tag))
			teams.add_child(team_button)
		for spec in specs:
			var key := str(spec[1])
			var value := float(p[key])
			var label := str(int(value)) if key in ["maps","rounds"] else ("%+d" % int(value) if key=="diff" else ("%.1f%%" % value if key in ["kast","hs_pct"] else ("%.1f" % value if key in ["adr","avg_kills"] else "%.2f" % value)))
			var tint := WHITE
			if key == "rating":
				tint = GREEN if value>=1.15 else (RED if value<0.90 else WHITE)
			elif key=="kd":
				tint = GREEN if value>=1.15 else (RED if value<0.85 else WHITE)
			elif key=="diff":
				tint = GREEN if value>=0 else RED
			_cell(ui,row,label,int(spec[2])+12,tint)
	if ranked.is_empty():
		table.add_child(ui._label("Нет игроков по заданным фильтрам.",13,MUTED,false))
	_pager(ui,body,opts,ranked.size())

static func _groups(ui,body: VBoxContainer,opts: Dictionary,maps: Array,key: String) -> void:
	var groups := Stats.groups(maps,key)
	var box := panel(ui,body,"Команды" if key=="team" else "Турниры")
	var offset := int(opts["page"])*PAGE_SIZE
	for i in range(offset,mini(groups.size(),offset+PAGE_SIZE)):
		var p: Dictionary = groups[i]
		var row := _line(ui,TeamBackdrops.surface(box,str(p["name"]),3) if key=="team" else box,i%2==0)
		if key=="team":
			row.add_child(Art.view(Art.logo(str(p["name"])),Vector2(28,28)))
		var link := _action(ui,ClubNames.club_display_name(str(p["name"])) if key=="team" else str(p["name"]),_group.bind(ui,body,opts,key,str(p["name"])))
		link.name = "HLTVGroup_"+key+"_"+str(i)
		link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		link.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if key=="team": TeamBackdrops.button(link,str(p["name"]))
		row.add_child(link)
		_cell(ui,row,"%d %s" % [p["maps"],"карт"],90)
		if key=="team":
			_cell(ui,row,"%.0f%% WR" % (100.0*float(p["wins"])/maxf(1.0,float(p["maps"]))),85)
		_cell(ui,row,"%d %s" % [p["players"].size(),"игроков"],100)
	_pager(ui,body,opts,groups.size())

static func team_cell(ui,parent: Control,body: VBoxContainer,opts: Dictionary,tag: String,right: bool,won: bool) -> void:
	var brand := TeamBackdrops.surface(parent,tag,8)
	var frame := brand.get_parent() as PanelContainer
	frame.custom_minimum_size = Vector2(0,54)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = 1.0
	frame.clip_contents = true
	brand.add_theme_constant_override("separation",0)
	var group := HBoxContainer.new()
	group.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	group.add_theme_constant_override("separation",8)
	group.alignment=BoxContainer.ALIGNMENT_CENTER
	brand.add_child(group)
	var logo := Art.view(Art.logo(tag),Vector2(30,30))
	var link := _action(ui,ClubNames.club_display_name(tag),_group.bind(ui,body,opts,"team",tag))
	link.name="HLTVTeam_"+tag
	link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	link.alignment=HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	link.add_theme_stylebox_override("hover",ui._make_style(Color("#30485d"),BLUE,3))
	link.add_theme_color_override("font_color",WHITE if won else MUTED)
	link.tooltip_text=ClubNames.club_display_name(tag)+" · Открыть историю команды"
	TeamBackdrops.button(link,tag)
	if not right: group.add_child(logo)
	group.add_child(link)
	if right: group.add_child(logo)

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

static func _match_surface(ui,surface: Button,content: Control,body: VBoxContainer,opts: Dictionary,match_id: int,alternate: bool,result_card: bool=false) -> void:
	_pass_mouse_events(content)
	surface.name="HLTVMatch_"+str(match_id)
	surface.mouse_filter=Control.MOUSE_FILTER_STOP
	surface.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	surface.focus_mode=Control.FOCUS_ALL
	surface.tooltip_text="Открыть подробный протокол матча"
	var normal_style: StyleBoxFlat
	if result_card:
		normal_style=ui._make_style(Color("#202b35") if alternate else Color("#293743"),Color("#455a70"),8)
	else:
		normal_style=ui._make_style(BG if alternate else Color("#293743"),LINE,0)
	var hover_style: StyleBoxFlat = ui._make_style(Color("#455a70") if not result_card else Color("#304253"),BLUE,1)
	var pressed_style: StyleBoxFlat = ui._make_style(Color("#34485b"),BLUE,1)
	surface.add_theme_stylebox_override("normal",normal_style)
	surface.add_theme_stylebox_override("hover",hover_style)
	surface.add_theme_stylebox_override("pressed",pressed_style)
	surface.add_theme_stylebox_override("focus",hover_style)
	surface.pressed.connect(_match.bind(ui,body,opts,match_id))

static func _result_width(ui,_body: Control) -> float:
	return clampf(Workspace.workspace_size(ui).x*0.90,320.0,1800.0)

static func _result_compact(width: float) -> bool:
	return width<1080.0

static func _result_host(parent: Control) -> CenterContainer:
	var host := CenterContainer.new()
	host.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(host)
	return host

static func _result_event_link(ui,parent: Control,body: VBoxContainer,opts: Dictionary,m: Dictionary,expand: bool=true) -> Button:
	var tier := str(m.get("tier",""))
	var event_name := str(m.get("event",""))
	var caption := tier+" · "+event_name if not tier.is_empty() else event_name
	var link := _action(ui,caption,_group.bind(ui,body,opts,"event",event_name))
	link.name="HLTVMatchEvent_"+str(m["id"])
	link.add_theme_font_size_override("font_size",12)
	link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	link.add_theme_stylebox_override("hover",ui._make_style(Color("#304253"),BLUE,3))
	link.add_theme_color_override("font_color",MUTED)
	link.add_theme_color_override("font_hover_color",BLUE)
	link.tooltip_text=event_name+" · Открыть историю турнира"
	if expand: link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(link)
	return link

static func _result_match_button(ui,parent: Control,body: VBoxContainer,opts: Dictionary,m: Dictionary) -> void:
	var match_button := _action(ui,"ОТЧЁТ",_match.bind(ui,body,opts,int(m["id"])))
	match_button.name="HLTVMatchButton_"+str(m["id"])
	match_button.tooltip_text="Открыть подробный протокол матча"
	match_button.custom_minimum_size=Vector2(88,44)
	parent.add_child(match_button)

static func _result_card(ui,box: VBoxContainer,body: VBoxContainer,opts: Dictionary,m: Dictionary,index: int,width: float) -> void:
	var host := _result_host(box)
	var compact := _result_compact(width)
	var card := Button.new()
	card.name="HLTVResultCard_"+str(m.get("id",index))
	card.text=""
	card.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	card.custom_minimum_size=Vector2(width,54.0+14.0+(43.0 if compact else 0.0))
	host.add_child(card)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter=Control.MOUSE_FILTER_PASS
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,8)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,7)
	card.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",7)
	margin.add_child(content)
	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation",9)
	team_row.custom_minimum_size.y=54
	content.add_child(team_row)
	team_cell(ui,team_row,body,opts,str(m["a"]),true,int(m["score_a"])>int(m["score_b"]))
	score_cell(ui,team_row,int(m["score_a"]),int(m["score_b"]),true)
	team_cell(ui,team_row,body,opts,str(m["b"]),false,int(m["score_b"])>int(m["score_a"]))
	if compact:
		var meta_row := HBoxContainer.new()
		meta_row.add_theme_constant_override("separation",10)
		meta_row.custom_minimum_size.y=36
		content.add_child(meta_row)
		var map_label: Label=ui._label(str(m["map"]).capitalize(),13,BLUE,true)
		map_label.custom_minimum_size.x=104
		map_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		meta_row.add_child(map_label)
		_result_event_link(ui,meta_row,body,opts,m,true)
		_result_match_button(ui,meta_row,body,opts,m)
	else:
		var meta := VBoxContainer.new()
		meta.custom_minimum_size.x=210
		meta.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		meta.add_theme_constant_override("separation",4)
		var map_label: Label=ui._label(str(m["map"]).capitalize(),15,WHITE,true)
		map_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		meta.add_child(map_label)
		_result_event_link(ui,meta,body,opts,m,true)
		team_row.add_child(meta)
		_result_match_button(ui,team_row,body,opts,m)
	_match_surface(ui,card,margin,body,opts,int(m["id"]),index%2==0,true)

static func _highlight(ui,parent: Control,body: VBoxContainer,opts: Dictionary,m: Dictionary) -> void:
	var side:=Portal.section(ui,parent,"Лидеры карты")
	var banner:=PanelContainer.new()
	banner.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	side.add_child(banner)
	Portal.photo(banner,str(m.map))
	var inset:=MarginContainer.new()
	for edge in ["left","right","top","bottom"]: inset.add_theme_constant_override("margin_"+edge,20)
	banner.add_child(inset)
	var copy:=VBoxContainer.new()
	inset.add_child(copy)
	copy.add_child(ui._label("%s   /   %s"%[m.event,m.map],17,Portal.ORANGE,true))
	var score: Label=ui._label("%s   %d : %d   %s"%[ClubNames.club_display_name(m.a),m.score_a,m.score_b,ClubNames.club_display_name(m.b)],27,WHITE,true)
	score.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(score)
	for player in Stats.rankings([m]).slice(0,5):
		var row:=HBoxContainer.new()
		side.add_child(row)
		Portal.picture(row,Portal.portrait(ui,str(player.id)),48,48)
		var b:=_action(ui,str(player.name),_player.bind(ui,body,opts,str(player.id)))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.clip_text=true
		row.add_child(b)
		row.add_child(ui._label("  %.2f RTG    %.1f ADR"%[player.rating,player.adr],15,GREEN,true))
	side.add_child(_action(ui,"Открыть матч   →",_match.bind(ui,body,opts,int(m.id)),true))

static func _results(ui,body: VBoxContainer,opts: Dictionary,maps: Array) -> void:
	var reversed := maps.duplicate()
	reversed.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a["day"]) > int(b["day"]) if int(a["day"]) != int(b["day"]) else int(a["id"]) > int(b["id"]))
	var host: Control=body
	var width := _result_width(ui,body)
	var offset := int(opts["page"])*PAGE_SIZE
	var available:=Workspace.workspace_size(ui).x
	if available>=1400 and offset<reversed.size():
		var sides:=Portal.split(body,true,1.8)
		host=sides[0]
		width=(available-128)*0.63-42
		_highlight(ui,sides[1],body,opts,reversed[offset])
	var box := panel(ui,host,"ПОСЛЕДНИЕ РЕЗУЛЬТАТЫ КАРТ")
	box.add_theme_constant_override("separation",10)
	var last_day := -1
	for i in range(offset,mini(reversed.size(),offset+PAGE_SIZE)):
		var m: Dictionary = reversed[i]
		if int(m["day"]) != last_day:
			last_day = int(m["day"])
			var date_host := _result_host(box)
			var date_row := HBoxContainer.new()
			date_row.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			date_row.custom_minimum_size.x=width
			date_row.add_theme_constant_override("separation",10)
			date_host.add_child(date_row)
			var date_label: Label=ui._label(Calendar.date_text(last_day),13,BLUE,true)
			date_row.add_child(date_label)
			var rule := HSeparator.new()
			rule.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			rule.modulate=Color(1,1,1,0.28)
			date_row.add_child(rule)
		_result_card(ui,box,body,opts,m,i,width)
	_pager(ui,body,opts,reversed.size())

static func _roster_view(ui,body: VBoxContainer,opts: Dictionary) -> void:
	var roster := Stats.roster(ui.career)
	var box := panel(ui,body,"ТЕКУЩИЕ СОСТАВЫ КЛУБОВ")
	var search := LineEdit.new()
	search.name = "HLTVRosterSearch"
	search.placeholder_text = "Игрок или команда"
	search.text = str(opts.get("roster_query",""))
	box.add_child(search)
	search.text_submitted.connect(func(value: String):
		opts["roster_query"] = value.strip_edges()
		opts["page"] = 0
		_render(ui,body,opts))
	var query := search.text.to_lower()
	var visible_rows: Array = []
	for p in roster:
		if query.is_empty() or str(p["name"]).to_lower().contains(query) or str(p["team"]).to_lower().contains(query) or ClubNames.club_display_name(str(p["team"])).to_lower().contains(query):
			visible_rows.append(p)
	var header := _line(ui,box)
	var label: Label=ui._label("Игрок / FACEIT / команда / роль",13,BLUE,true)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(label)
	for key in ["K/D","ADR","AVG","RTG"]: _cell(ui,header,key,58,BLUE)
	var offset := int(opts["page"])*PAGE_SIZE
	for i in range(offset,mini(offset+PAGE_SIZE,visible_rows.size())):
		var p: Dictionary = visible_rows[i]
		var row := _line(ui,box,i%2==0)
		row.add_child(Art.view(Art.logo(str(p["team"])),Vector2(24,24)))
		_name(ui,row,str(p["id"]),str(p["name"]),_player.bind(ui,body,opts,str(p["id"]),str(p["name"])))
		var club := str(p["team"])
		var link := _action(ui,ClubNames.club_display_name(club)+" ↗",_group.bind(ui,body,opts,"team",club))
		link.custom_minimum_size.x=80
		row.add_child(link)
		_cell(ui,row,str(p["role"]),100)
		var summary: Dictionary=HLTVDirectory.player_index(ui).get(str(p["id"]),{})
		for key in ["kd","adr","avg_kills","rating"]:
			_cell(ui,row,HLTVDirectory.metric(summary,key),58)
	if visible_rows.is_empty(): box.add_child(ui._label("Нет игроков по запросу.",13,MUTED,false))
	_pager(ui,body,opts,visible_rows.size())

static func _club_overview(ui,body: VBoxContainer,opts: Dictionary,box: VBoxContainer,tag: String,maps: Array) -> void:
	var report := ClubReport.build(maps,Stats.roster(ui.career),tag)
	var count := int(report["maps"])
	var wins := int(report["wins"])
	var gold := Color("#d7b87a")
	var violet := Color("#a69ac5")
	var brand := TeamBackdrops.banner(box,tag)
	var banner := Visuals.flow(brand)
	banner.add_child(Art.view(Art.logo(tag),Vector2(76,76)))
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	banner.add_child(identity)
	var team_link:=_action(ui,ClubNames.club_display_name(tag)+"  ↗",_group.bind(ui,body,opts,"team",tag))
	team_link.name="HLTVClubOverviewTeamLink"
	team_link.add_theme_font_size_override("font_size",25)
	team_link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	team_link.add_theme_color_override("font_color",WHITE)
	team_link.tooltip_text=ClubNames.club_display_name(tag)+" · Открыть историю команды"
	TeamBackdrops.button(team_link,tag)
	identity.add_child(team_link)
	Visuals.label(identity,"ПРОФЕССИОНАЛЬНАЯ ИСТОРИЯ КЛУБА",13,TeamBackdrops.accent(tag))
	Visuals.label(identity,"Сохранённые официальные карты · Действующий состав отдельно",12,MUTED)
	var metrics := Visuals.flow(box)
	Visuals.tile(metrics,"Карты",str(count),WHITE)
	Visuals.tile(metrics,"Процент побед","%.1f%%"%(100.0*float(wins)/count) if count>0 else "—",GREEN)
	Visuals.tile(metrics,"Раунды В / П","%d / %d"%[report["rounds_for"],report["rounds_against"]] if count>0 else "—",BLUE)
	Visuals.segments(box,[[wins,GREEN],[report["losses"],RED]])
	Visuals.label(box,"%d побед · %d поражений"%[wins,report["losses"]],13,MUTED)
	var tiers: Dictionary=report["tiers"]
	var tier_flow := Visuals.flow(box)
	for spec in [["TIER 1",tiers["T1"],gold],["TIER 2",tiers["T2"],BLUE],["TIER 3",tiers["T3"],violet]]:
		Visuals.tile(tier_flow,str(spec[0]),str(spec[1]),spec[2],100)
	var other := maxi(0,count-int(tiers["T1"])-int(tiers["T2"])-int(tiers["T3"]))
	Visuals.segments(box,[[tiers["T1"],gold],[tiers["T2"],BLUE],[tiers["T3"],violet],[other,MUTED]])
	if other>0: Visuals.label(box,"Другие карты: %d"%other,12,MUTED)
	Visuals.label(box,"ДЕЙСТВУЮЩИЙ СОСТАВ · %d"%report["roster"].size(),14,BLUE)
	if report["roster"].is_empty():
		Visuals.label(box,"Нет подтверждённого действующего состава.",13,MUTED)
	else:
		var roster := Visuals.flow(box)
		for member in report["roster"]:
			var id := str(member["id"])
			var card := TeamBackdrops.surface(roster,tag,8)
			var frame := card.get_parent() as Control
			frame.custom_minimum_size.x=142
			var portrait := Art.view(Art.avatar(id),Vector2(58,58))
			portrait.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			card.add_child(portrait)
			var link := _action(ui,str(member["name"])+" ↗",_player.bind(ui,body,opts,id,str(member["name"])))
			link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			link.tooltip_text=str(member["name"])
			card.add_child(link)
			Visuals.label(card,str(member["role"]),13,BLUE)
			Visuals.label(card,"%.2f RTG"%float(member["rating"]) if member.has("rating") else "— RTG",20,GREEN if float(member.get("rating",0))>=1.15 else WHITE)
			Visuals.label(card,"%d карт за клуб"%member["maps"],12,MUTED)
			var summary: Dictionary=HLTVDirectory.player_index(ui).get(id,{})
			Visuals.label(card,"K/D %s · ADR %s"%[HLTVDirectory.metric(summary,"kd"),HLTVDirectory.metric(summary,"adr")],12,WHITE)
			Visuals.label(card,"AVG %s · RTG %s"%[HLTVDirectory.metric(summary,"avg_kills"),HLTVDirectory.metric(summary,"rating")],12,WHITE)
	Visuals.label(box,"ПОСЛЕДНИЕ РЕЗУЛЬТАТЫ · 5 КАРТ",14,BLUE)
	if report["recent"].is_empty():
		Visuals.label(box,"Сохранённых официальных результатов пока нет.",13,MUTED)
	else:
		var recent := Visuals.flow(box)
		for entry in report["recent"]:
			var opponent := str(entry["opponent"])
			var won := bool(entry["won"])
			var link := _action(ui,"%s %d:%d\n%s · %s"%[ClubNames.club_display_name(opponent),entry["score_for"],entry["score_against"],str(entry["map"]).capitalize(),"ПОБЕДА" if won else "ПОРАЖЕНИЕ"],_match.bind(ui,body,opts,int(entry["id"])))
			TeamBackdrops.button(link,opponent)
			link.icon=Art.logo(opponent)
			link.expand_icon=true
			link.add_theme_constant_override("icon_max_width",28)
			link.custom_minimum_size=Vector2(152,58)
			link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			link.add_theme_color_override("font_color",GREEN if won else RED)
			link.tooltip_text=Calendar.date_text(int(entry["day"]))+" · "+str(entry["event"])+" · "+ClubNames.club_display_name(opponent)
			recent.add_child(link)

static func _group_view(ui,body: VBoxContainer,opts: Dictionary,_maps: Array) -> void:
	_back_button(ui,body,opts)
	var key := str(opts["group_key"])
	var name := str(opts["group"])
	var group_maps := HLTVDirectory.filtered(ui,0,"","",name if key=="event" else "",name if key=="team" else "")
	var box := panel(ui,body,name if key!="team" else "ОБЗОР КЛУБА")
	if key=="team":
		_club_overview(ui,body,opts,box,name,group_maps)
		box=panel(ui,body,"ИСТОРИЧЕСКАЯ СТАТИСТИКА ИГРОКОВ")
	var ranking := Stats.rankings(group_maps,1,"","rating",name if key=="team" else "")
	box.add_child(ui._label("%d карт · %d игроков" % [group_maps.size(),ranking.size()],14,MUTED,false))
	var columns := _line(ui,box)
	var name_label: Label=ui._label("Игрок",13,BLUE,true)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	columns.add_child(name_label)
	for spec in [["K/D",58],["ADR",58],["AVG",58],["RTG",65],["Карты",60]]: _cell(ui,columns,str(spec[0]),int(spec[1]),BLUE)
	for i in range(mini(12,ranking.size())):
		var p: Dictionary = ranking[i]
		var row := _line(ui,box,i%2==0)
		_name(ui,row,str(p["id"]),str(p["name"]),_player.bind(ui,body,opts,str(p["id"])))
		_cell(ui,row,"%.2f" % float(p["kd"]),58)
		_cell(ui,row,"%.1f" % float(p["adr"]),58)
		_cell(ui,row,"%.1f" % float(p["avg_kills"]),58)
		_cell(ui,row,"%.2f" % float(p["rating"]),65,GREEN if float(p["rating"])>=1.15 else WHITE)
		_cell(ui,row,str(p["maps"]),60)
	if not group_maps.is_empty(): _results(ui,body,opts,group_maps)

# Public competitive evidence independent of account prestige. The historical
# window is the available archive, not a reconstruction of lifetime matches.
static func _person_dossier(ui,parent: Control,data: Dictionary) -> void:
	var card := panel(ui,parent,"ЛИЧНОСТЬ · ПРОФЕССИОНАЛЬНОЕ ДОСЬЕ")
	card.name="HLTVPersonDossier"
	var count := int(data["maps"])
	var verified := int(data["verified_maps"])
	var legacy := int(data["legacy_maps"])
	var gold := Color("#d7b87a")
	var violet := Color("#a69ac5")
	var flow := Visuals.flow(card)
	Visuals.tile(flow,"Официальные карты",str(count),WHITE)
	Visuals.tile(flow,"Средний рейтинг","%.2f"%float(data["rating"]) if count>0 else "—",BLUE)
	Visuals.tile(flow,"Процент побед","%.1f%%"%(100.0*float(data["wins"])/count) if count>0 else "—",GREEN)
	var tiers: Dictionary=data["tiers"]
	Visuals.label(card,"ОПЫТ НА ПРО-СЦЕНЕ",13,MUTED)
	var tier_flow := Visuals.flow(card)
	for spec in [["TIER 1",tiers["T1"],gold],["TIER 2",tiers["T2"],BLUE],["TIER 3",tiers["T3"],violet]]:
		Visuals.tile(tier_flow,str(spec[0]),str(spec[1]),spec[2])
	var other := maxi(0,count-int(tiers["T1"])-int(tiers["T2"])-int(tiers["T3"]))
	Visuals.segments(card,[[tiers["T1"],gold],[tiers["T2"],BLUE],[tiers["T3"],violet],[other,MUTED]])
	if other>0: Visuals.label(card,"Другие / без тира: %d"%other,12,MUTED)
	Visuals.label(card,"НАГРАДЫ КАРЬЕРЫ",13,MUTED)
	var honors: Dictionary=data["honors"]
	var awards := Visuals.flow(card)
	for spec in [["Титулы",honors["titles"]],["MVP",honors["mvps"]],["TOP 20",honors["top20"]],["#1",honors["number_one"]]]:
		Visuals.tile(awards,str(spec[0]),str(spec[1]),gold if int(spec[1])>0 else MUTED)
	Visuals.label(card,"ПРОВЕРКА ИСТОРИИ",13,MUTED)
	Visuals.segments(card,[[verified,GREEN],[legacy,MUTED]])
	Visuals.label(card,"С проверкой состава: %d · Без новой проверки: %d"%[verified,legacy],13,MUTED)
	Visuals.label(card,"Только сохранённые официальные карты. Карьера не зависит от FACEIT-аккаунта и текущего фильтра матчей.",12,MUTED)
	if int(data["discarded"])>0:
		Visuals.label(card,"Карты вне доступного архива здесь не учитываются.",12,MUTED)

static func _player_view(ui,body: VBoxContainer,opts: Dictionary,maps: Array) -> void:
	var id := str(opts["player"])
	_back_button(ui,body,opts)
	var played := Stats.player_maps(maps,id)
	var p := Stats.player_summary(played)
	body.set_meta("hltv_profile_maps",played.size())
	var box := panel(ui,body)
	var overview := Visuals.flow(box)
	overview.add_child(Art.view(Art.avatar(id),Vector2(100,100)))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview.add_child(details)
	var roster_entry := {}
	for member in Stats.roster(ui.career):
		if str(member["id"])==id:
			roster_entry = member
			break
	var nickname := str(roster_entry.get("name",p.get("name",opts.get("player_name",id))))
	if nickname.is_empty(): nickname = id
	var identity := World.profile(ui.career,id)
	ProfileName.add(ui,details,identity,nickname,26,WHITE,200.0,"HLTVProfileName")
	HLTVDirectory.faceit_strip(ui,details,id,{},false)
	var dossier := PersonDossier.build(ui.career,id)
	var membership: Dictionary=dossier.get("membership",{})
	if membership.get("status","")=="ACTIVE":
		var club := str(membership["team"])
		var team_link := _action(ui,ClubNames.club_display_name(club)+" · "+str(membership["role"])+" ↗",_group.bind(ui,body,opts,"team",club),true)
		TeamBackdrops.button(team_link,club)
		team_link.icon=Art.logo(club)
		team_link.expand_icon=true
		team_link.add_theme_constant_override("icon_max_width",28)
		team_link.tooltip_text="Текущая команда"+": "+ClubNames.club_display_name(club)
		details.add_child(team_link)
	elif membership.get("status","")=="CONFLICT":
		var uncertain: Label=ui._label("Текущая команда не подтверждена",13,MUTED,false)
		uncertain.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		details.add_child(uncertain)
	if membership.get("status","")=="NONE":
		Visuals.label(details,"Нет действующего клубного контракта",13,MUTED)
	if not dossier.is_empty(): _person_dossier(ui,box,dossier)
	if played.is_empty():
		details.add_child(ui._label("Официальных карт пока нет.",14,MUTED,false))
		if not identity.is_empty() and not bool(identity.get("is_alias",false)) and not id.begins_with("npc_alt_"):
			ProfileLayout.biography_content(ui,panel(ui,body),identity)
		return
	var latest: Array = played[0]["row"]
	details.add_child(ui._label("Последняя запись: "+Calendar.date_text(int(played[0]["match"]["day"]))+" · "+str(latest[Stats.ROLE]),12,MUTED,false))
	var teams := HFlowContainer.new()
	details.add_child(teams)
	for tag in p["teams"]:
		var team_link := _action(ui,ClubNames.club_display_name(str(tag)),_group.bind(ui,body,opts,"team",str(tag)))
		TeamBackdrops.button(team_link,str(tag))
		team_link.icon = Art.logo(str(tag))
		team_link.expand_icon = true
		team_link.add_theme_constant_override("icon_max_width",20)
		teams.add_child(team_link)
	var performance := panel(ui,box,"СТАТИСТИКА МАТЧЕЙ")
	var metrics := Visuals.flow(performance)
	for spec in [["Карты",str(p["maps"])],["Победы, %","%.1f%%"%(100.0*float(p["wins"])/maxf(1.0,float(p["maps"])))],["Rating","%.2f"%float(p["rating"])],["K/D","%.2f"%float(p["kd"])],["ADR","%.1f"%float(p["adr"])],["AVG kills","%.1f"%float(p["avg_kills"])],["KAST","%.1f%%"%float(p["kast"])],["KPR","%.2f"%float(p["kpr"])],["DPR","%.2f"%float(p["dpr"])],["HS%","%.1f%%"%float(p["hs_pct"])]]:
		Visuals.tile(metrics,str(spec[0]),str(spec[1]),BLUE if str(spec[0])=="Rating" else WHITE,104.0)
	if not identity.is_empty() and not bool(identity.get("is_alias",false)) and not id.begins_with("npc_alt_"):
		ProfileLayout.biography_content(ui,panel(ui,body),identity)
	var form := panel(ui,body,"ФОРМА · ПОСЛЕДНИЕ 10 КАРТ")
	var wins := 0
	var recent := played.slice(0,10)
	for entry in recent:
		wins+=int(Stats.player_won(entry))
	Visuals.label(form,"%d побед / %d поражений"%[wins,recent.size()-wins],14,WHITE)
	Visuals.segments(form,[[wins,GREEN],[recent.size()-wins,RED]])
	var flow := Visuals.flow(form)
	for entry in recent:
		var m: Dictionary = entry["match"]
		var row: Array = entry["row"]
		var won := Stats.player_won(entry)
		var side := int(row[Stats.SIDE])
		var score := "%d:%d"%[m["score_a"] if side==0 else m["score_b"],m["score_b"] if side==0 else m["score_a"]]
		var b := _action(ui,"%s · %s\n%s · %.2f RTG"%[str(m["map"]).capitalize(),score,"ПОБЕДА" if won else "ПОРАЖЕНИЕ",float(row[Stats.RATING])],_match.bind(ui,body,opts,int(m["id"])))
		b.custom_minimum_size=Vector2(132,58)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.tooltip_text = Calendar.date_text(int(m["day"]))+" · "+str(m["map"])+" · "+str(m["event"])
		b.add_theme_color_override("font_color",GREEN if won else RED)
		b.add_theme_font_size_override("font_size",13)
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		flow.add_child(b)
	var history_box := panel(ui,body,"ИСТОРИЯ МАТЧЕЙ")
	history_box.name = "HLTVHistory"
	var filters := HFlowContainer.new()
	history_box.add_child(filters)
	_option(ui,filters,body,opts,"history_days","Период",["Все","30","90","365"],[0,30,90,365])
	var map_values: Array = [""]
	var map_labels: Array = ["Все"]
	for entry in played:
		var map_name := str(entry["match"]["map"])
		if not map_name in map_values:
			map_values.append(map_name)
			map_labels.append(map_name.capitalize())
	_option(ui,filters,body,opts,"history_map","Карта",map_labels,map_values)
	_option(ui,filters,body,opts,"history_outcome","Итог",["Все","Победы","Поражения"],["","win","loss"])
	_option(ui,filters,body,opts,"history_order","Сортировка",["Сначала новые","Лучший рейтинг"],["date","rating"])
	var filtered := Stats.history(played,int(ui.career.get("day",1)),int(opts["history_days"]),str(opts["history_map"]),str(opts["history_outcome"]),str(opts["history_order"]))
	history_box.set_meta("match_count",filtered.size())
	history_box.add_child(ui._label("%d из %d записанных карт" % [filtered.size(),played.size()],12,MUTED,false))
	var header := _line(ui,history_box)
	var name_label: Label = ui._label("МАТЧ / ДАТА",12,BLUE,true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	_cell(ui,header,"В/П",25,BLUE)
	_cell(ui,header,"K/D/A",76,BLUE)
	_cell(ui,header,"RTG",56,BLUE)
	_cell(ui,header,"",65)
	var offset := int(opts["page"])*HISTORY_SIZE
	for i in range(offset,mini(filtered.size(),offset+HISTORY_SIZE)):
		var entry: Dictionary = filtered[i]
		var m: Dictionary = entry["match"]
		var row_data: Array = entry["row"]
		var side := int(row_data[Stats.SIDE])
		var won := Stats.player_won(entry)
		var row_surface := Button.new()
		row_surface.text=""
		row_surface.custom_minimum_size=Vector2(0,42)
		row_surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		history_box.add_child(row_surface)
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.custom_minimum_size.y=42
		row.add_theme_constant_override("separation",8)
		row_surface.add_child(row)
		var opponent := str(m["b"] if side==0 else m["a"])
		row.add_child(Art.view(Art.logo(opponent),Vector2(28,28)))
		var description := VBoxContainer.new()
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(description)
		var title: Label = ui._label("%s  %d:%d  %s" % [ClubNames.club_display_name(str(m["a"] if side==0 else m["b"])),m["score_a"] if side==0 else m["score_b"],m["score_b"] if side==0 else m["score_a"],ClubNames.club_display_name(opponent)],14,WHITE,true)
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		description.add_child(title)
		var sub: Label = ui._label(Calendar.date_text(int(m["day"]))+" · "+str(m["map"]).capitalize()+" · "+str(m["event"]),11,MUTED,false)
		sub.autowrap_mode = TextServer.AUTOWRAP_OFF
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		description.add_child(sub)
		_cell(ui,row,"В" if won else "П",25,GREEN if won else RED)
		_cell(ui,row,"%d/%d/%d" % [row_data[Stats.K],row_data[Stats.D],row_data[Stats.A]],76)
		_cell(ui,row,"%.2f" % float(row_data[Stats.RATING]),56,GREEN if float(row_data[Stats.RATING])>=1.15 else (RED if float(row_data[Stats.RATING])<0.90 else WHITE))
		var open_hint: Label=ui._label("↗",17,BLUE,true)
		open_hint.custom_minimum_size.x=24
		open_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(open_hint)
		_match_surface(ui,row_surface,row,body,opts,int(m["id"]),i%2==0)
	if filtered.is_empty(): history_box.add_child(ui._label("Нет матчей по выбранным фильтрам.",13,MUTED,false))
	_pager(ui,body,opts,filtered.size(),HISTORY_SIZE)

static func _broadcast_cell(ui,parent: Control,value: String,width: int,color: Color=WHITE,header: bool=false) -> void:
	var cell: Label=ui._label(value,10 if header else 12,color,header)
	cell.custom_minimum_size=Vector2(width,28 if header else 34)
	cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	cell.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	cell.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	cell.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	cell.tooltip_text=value.replace("\n"," ")
	cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(cell)

static func _broadcast_team(ui,body: Control,opts: Dictionary,m: Dictionary,side: int) -> void:
	var tag := str(m["a"] if side==0 else m["b"])
	var tint := BROADCAST_HOME if side==0 else BROADCAST_AWAY
	var card := PanelContainer.new()
	card.name="HLTVBroadcastTeamHome" if side==0 else "HLTVBroadcastTeamAway"
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel",ui._make_style(Color("#111b25"),tint,3))
	body.add_child(card)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,6)
	card.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	margin.add_child(stack)
	var team_header := HBoxContainer.new()
	team_header.add_theme_constant_override("separation",7)
	stack.add_child(team_header)
	team_header.add_child(Art.view(Art.logo(tag),Vector2(27,27)))
	var team_name:=_action(ui,ClubNames.club_display_name(tag),_group.bind(ui,body,opts,"team",tag))
	team_name.name="HLTVBroadcastTeamLinkHome" if side==0 else "HLTVBroadcastTeamLinkAway"
	team_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	team_name.alignment=HORIZONTAL_ALIGNMENT_LEFT
	team_name.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	team_name.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	team_name.add_theme_color_override("font_color",BROADCAST_INK)
	team_name.tooltip_text=ClubNames.club_display_name(tag)+" · Открыть историю команды"
	TeamBackdrops.button(team_name,tag)
	team_header.add_child(team_name)
	team_header.add_child(ui._label("КОМАНДА А" if side==0 else "КОМАНДА Б",10,tint,true))
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel",ui._make_style(Color("#22313d"),tint,1))
	stack.add_child(header_panel)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",3)
	header_panel.add_child(heading)
	var player_heading: Label=ui._label("ИГРОК",10,tint,true)
	player_heading.custom_minimum_size.x=150
	player_heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	player_heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	heading.add_child(player_heading)
	for spec in [["OP.\nDUELS",70],["2+\nKILLS",58],["KAST",56],["1vsX",50],["K (HS)",68],["A (F)",60],["D",38],["ADR",58]]:
		_broadcast_cell(ui,heading,str(spec[0]),int(spec[1]),tint,true)
	var team_rows: Array=[]
	for raw in m.get("rows",[]):
		if raw is Array and raw.size()>=11 and int(raw[Stats.SIDE])==side:
			team_rows.append(raw)
	team_rows.sort_custom(func(a: Array,b: Array) -> bool:
		if int(a[Stats.K])!=int(b[Stats.K]): return int(a[Stats.K])>int(b[Stats.K])
		return float(a[Stats.RATING])>float(b[Stats.RATING]))
	for i in range(team_rows.size()):
		var p: Array=team_rows[i]
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel",ui._make_style(Color("#17232d") if i%2==0 else Color("#1c2934"),Color("#344653"),1))
		stack.add_child(row_panel)
		var row_margin := MarginContainer.new()
		row_margin.add_theme_constant_override("margin_left",4)
		row_margin.add_theme_constant_override("margin_right",4)
		row_margin.add_theme_constant_override("margin_top",1)
		row_margin.add_theme_constant_override("margin_bottom",1)
		row_panel.add_child(row_margin)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",3)
		row_margin.add_child(row)
		var player_button: Button=_action(ui,str(p[Stats.NAME]),_player.bind(ui,body,opts,str(p[Stats.ID])))
		player_button.custom_minimum_size=Vector2(150,34)
		player_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		player_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		player_button.clip_text=true
		player_button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		player_button.add_theme_font_size_override("font_size",13)
		player_button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		player_button.add_theme_color_override("font_color",BROADCAST_INK)
		player_button.add_theme_color_override("font_hover_color",tint)
		row.add_child(player_button)
		var duels := "%d:%d" % [int(p[Stats.OPENING_WINS]),int(p[Stats.OPENING_LOSSES])] if p.size()>Stats.OPENING_LOSSES else "—"
		var multi := str(int(p[Stats.MULTI])) if p.size()>Stats.MULTI else "—"
		var kast := "%.0f%%" % (100.0*float(p[Stats.KAST])/maxf(1.0,float(m.get("rounds",0))))
		var clutch := str(int(p[Stats.CLUTCH_WINS])) if p.size()>Stats.CLUTCH_WINS else "—"
		var kills_hs := "%d (%d)" % [int(p[Stats.K]),int(p[Stats.HS])]
		var assists_flash := "%d (%s)" % [int(p[Stats.A]),str(int(p[Stats.FLASH_ASSISTS])) if p.size()>Stats.FLASH_ASSISTS else "—"]
		var adr := "%.1f" % (float(p[Stats.DMG])/maxf(1.0,float(m.get("rounds",0))))
		_broadcast_cell(ui,row,duels,70)
		_broadcast_cell(ui,row,multi,58)
		_broadcast_cell(ui,row,kast,56,GREEN if float(kast.trim_suffix("%"))>=75.0 else BROADCAST_INK)
		_broadcast_cell(ui,row,clutch,50)
		_broadcast_cell(ui,row,kills_hs,68)
		_broadcast_cell(ui,row,assists_flash,60)
		_broadcast_cell(ui,row,str(int(p[Stats.D])),38)
		_broadcast_cell(ui,row,adr,58)

static func _broadcast_killfeed(ui,body: VBoxContainer,opts: Dictionary,m: Dictionary) -> void:
	# Legacy archived maps predate the compact feed; do not imply that they had no kills.
	if not m.has("killfeed"):
		return
	var feed_data: Variant=m.get("killfeed",{})
	if not feed_data is Dictionary:
		return
	var events: Variant=feed_data.get("events",[])
	if not events is Array:
		return
	var round_number := int(feed_data.get("round",m.get("rounds",0)))
	var card := PanelContainer.new()
	card.name="HLTVBroadcastKillfeed"
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel",ui._make_style(Color("#0c151e"),Color("#435465"),3))
	body.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left",7)
	margin.add_theme_constant_override("margin_right",7)
	margin.add_theme_constant_override("margin_top",4)
	margin.add_theme_constant_override("margin_bottom",4)
	card.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",4)
	margin.add_child(stack)
	var heading := HBoxContainer.new()
	stack.add_child(heading)
	var caption: Label=ui._label("ЖУРНАЛ УБИЙСТВ · РАУНД %d" % round_number,10,BROADCAST_MUTED,true)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(caption)
	heading.add_child(ui._label("%d событий" % events.size(),10,BROADCAST_MUTED,false))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",6)
	flow.add_theme_constant_override("v_separation",3)
	stack.add_child(flow)
	var rows_value: Variant=m.get("rows",[])
	var rows: Array=rows_value if rows_value is Array else []
	for raw in events:
		if not raw is Array or raw.size()<5: continue
		var kind := str(raw[0])
		var actor := int(raw[1])
		var target := int(raw[2])
		var flags := int(raw[3])
		if actor<0 or actor>=rows.size() or not rows[actor] is Array: continue
		var actor_row: Array=rows[actor]
		if actor_row.size()<=maxi(Stats.NAME,Stats.SIDE): continue
		var target_row: Array=[]
		if target>=0 and target<rows.size() and rows[target] is Array:
			target_row=rows[target]
		var target_name := str(target_row[Stats.NAME]) if target_row.size()>Stats.NAME else "—"
		var actor_name := str(actor_row[Stats.NAME])
		var tint := BROADCAST_HOME if int(actor_row[Stats.SIDE])==0 else BROADCAST_AWAY
		var glyph := "☠" if kind=="kill" else ("✹" if kind=="flash" else ("✦" if kind=="grenade" else "•"))
		var description:=actor_name+" → "+target_name
		if (flags & 1)!=0: description+=" · HS"
		if (flags & 2)!=0: description+=" · TRADE"
		if not str(raw[4]).is_empty(): description+=" · "+str(raw[4])
		var actor_id:=str(actor_row[Stats.ID]) if actor_row.size()>Stats.ID else ""
		var target_id:=str(target_row[Stats.ID]) if target_row.size()>Stats.ID else ""
		var chip:=PanelContainer.new()
		chip.custom_minimum_size=Vector2(150,32)
		chip.add_theme_stylebox_override("panel",ui._make_style(Color("#202c37"),tint,3))
		chip.tooltip_text=description
		flow.add_child(chip)
		var event_row:=HBoxContainer.new()
		event_row.add_theme_constant_override("separation",2)
		chip.add_child(event_row)
		if not actor_id.is_empty():
			var actor_link:=_action(ui,actor_name,_player.bind(ui,body,opts,actor_id,actor_name))
			actor_link.custom_minimum_size=Vector2(64,28)
			actor_link.add_theme_font_size_override("font_size",10)
			actor_link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			actor_link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			actor_link.add_theme_color_override("font_color",tint)
			actor_link.tooltip_text=actor_name+" · Открыть профиль игрока"
			event_row.add_child(actor_link)
		else:
			var actor_label: Label=ui._label(actor_name,10,tint,true)
			actor_label.custom_minimum_size.x=64
			actor_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			event_row.add_child(actor_label)
		var icon: Label=ui._label(glyph,13,tint,true)
		icon.custom_minimum_size.x=14
		icon.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		event_row.add_child(icon)
		if not target_id.is_empty():
			var target_link:=_action(ui,target_name,_player.bind(ui,body,opts,target_id,target_name))
			target_link.custom_minimum_size=Vector2(64,28)
			target_link.add_theme_font_size_override("font_size",10)
			target_link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			target_link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			target_link.add_theme_color_override("font_color",BROADCAST_INK)
			target_link.tooltip_text=target_name+" · Открыть профиль игрока"
			event_row.add_child(target_link)
		else:
			var target_label: Label=ui._label(target_name,10,BROADCAST_MUTED,false)
			target_label.custom_minimum_size.x=64
			target_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			event_row.add_child(target_label)
	if flow.get_child_count()==0:
		stack.add_child(ui._label("Нет событий убийств в заключительном раунде.",11,BROADCAST_MUTED,false))

static func _match_view(ui,body: VBoxContainer,opts: Dictionary,maps: Array) -> void:
	_back_button(ui,body,opts)
	for m in maps:
		if int(m["id"]) != int(opts["match"]):
			continue
		var box := panel(ui,body)
		box.name="HLTVBroadcastMatch"
		var top := PanelContainer.new()
		var top_style: StyleBoxFlat=ui._make_style(Color("#101c29"),Color("#496b86"),7)
		top_style.border_width_left=3
		top_style.shadow_color=Color("#000000",0.14)
		top_style.shadow_size=3
		top.add_theme_stylebox_override("panel",top_style)
		box.add_child(top)
		var top_margin := MarginContainer.new()
		for edge in ["left","right","top","bottom"]:
			top_margin.add_theme_constant_override("margin_"+edge,8)
		top.add_child(top_margin)
		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation",10)
		top_row.alignment=BoxContainer.ALIGNMENT_CENTER
		top_margin.add_child(top_row)
		var feed_data: Variant=m.get("killfeed",{})
		var round_number := int(feed_data.get("round",m.get("rounds",0))) if feed_data is Dictionary else int(m.get("rounds",0))
		var map_name := str(m.get("map","MIRAGE")).to_upper()
		var map_thumb:=Art.view(Art.map_art(map_name),Vector2(96,58))
		map_thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		top_row.add_child(map_thumb)
		var map_meta:=VBoxContainer.new()
		map_meta.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		map_meta.add_theme_constant_override("separation",2)
		top_row.add_child(map_meta)
		map_meta.add_child(ui._label("КАРТА  /  COUNTER-STRIKE 2",9,BROADCAST_MUTED,true))
		var map_title: Label=ui._label(map_name,18,WHITE,true)
		map_title.autowrap_mode=TextServer.AUTOWRAP_OFF
		map_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		map_meta.add_child(map_title)
		map_meta.add_child(ui._label("РАУНД %02d" % round_number,10,BROADCAST_MUTED,true))
		var score_plate:=PanelContainer.new()
		score_plate.custom_minimum_size=Vector2(112,52)
		score_plate.add_theme_stylebox_override("panel",ui._make_style(Color("#0a1520"),Color("#435465"),6))
		top_row.add_child(score_plate)
		var score_margin:=MarginContainer.new()
		for edge in ["left","right"]:
			score_margin.add_theme_constant_override("margin_"+edge,5)
		score_plate.add_child(score_margin)
		var score_group := HBoxContainer.new()
		score_group.alignment=BoxContainer.ALIGNMENT_CENTER
		score_group.add_theme_constant_override("separation",6)
		score_margin.add_child(score_group)
		score_group.add_child(ui._label(str(int(m.get("score_a",0))),27,BROADCAST_HOME,true))
		score_group.add_child(ui._label(":",22,BROADCAST_MUTED,true))
		score_group.add_child(ui._label(str(int(m.get("score_b",0))),27,BROADCAST_AWAY,true))
		var final_badge:=PanelContainer.new()
		final_badge.add_theme_stylebox_override("panel",ui._make_style(Color("#172a25"),Color("#5b9c78"),5))
		top_row.add_child(final_badge)
		var final_label: Label=ui._label("ФИНАЛ",10,GREEN,true)
		final_label.custom_minimum_size=Vector2(48,22)
		final_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		final_badge.add_child(final_label)
		var meta_row:=HBoxContainer.new()
		meta_row.add_theme_constant_override("separation",8)
		box.add_child(meta_row)
		var event_name:=str(m.get("event","OFFICIAL"))
		var event_link:=_action(ui,event_name,_group.bind(ui,body,opts,"event",event_name))
		event_link.name="HLTVMatchEventLink"
		event_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		event_link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		event_link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		event_link.add_theme_color_override("font_color",BLUE)
		event_link.tooltip_text=event_name+" · Открыть турнир"
		meta_row.add_child(event_link)
		meta_row.add_child(ui._label("%s · %s" % [str(m.get("tier","")),Calendar.date_text(int(m["day"]))],11,MUTED,false))
		_broadcast_team(ui,box,opts,m,0)
		_broadcast_killfeed(ui,box,opts,m)
		_broadcast_team(ui,box,opts,m,1)
		var note: Label = ui._label("K (HS) · убийства (хедшоты)     A (F) · ассисты (флеш-ассисты)     1vsX · выигранные клатчи",10,MUTED,false)
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		box.add_child(note)
		return
	body.add_child(ui._label("Эта карта больше не хранится в архиве.",14,MUTED,false))