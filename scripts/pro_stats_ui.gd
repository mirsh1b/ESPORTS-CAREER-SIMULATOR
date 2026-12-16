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

static func build(ui) -> void:
	var root := VBoxContainer.new()
	root.name="ProStatisticsPortal"
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",0)
	ui.page_container.add_child(root)
	var board:=LiveSheet.new()
	board.name="HLTVStatistics"
	board.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_child(board)
	var inset:=MarginContainer.new()
	inset.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for side in ["left","right"]: inset.add_theme_constant_override("margin_"+side,52)
	inset.add_theme_constant_override("margin_bottom",36)
	root.add_child(inset)
	var body:=VBoxContainer.new()
	body.name="ProStatisticsResults"
	body.add_theme_constant_override("separation",14)
	inset.add_child(body)
	body.set_meta("board",board)
	var opts := {"days":0,"tier":"","map":"","event":"","team":"","min":1,"query":"","sort":"rating","page":0,"view":"players","player":"","match":0,"expanded":false,"player_tab":"overview","back":[],"group":"","group_key":"","cup_key":"","history_days":0,"history_map":"","history_outcome":"","history_order":"date","player_name":"","series":"","meetings_club":"","meetings_tier":"","meetings_days":0}
	# Automatic world-clock refresh must preserve filters, match details and back stack.
	if bool(ui.get("live_page_refreshing")):
		var saved: Variant=ui.get_meta("hltv_statistics_view_state",{})
		if saved is Dictionary: opts.merge(saved,true)
	ui.set_meta("hltv_statistics_view_state",opts)
	var pending_series: Dictionary=ui.get_meta("hltv_pending_series_route",{})
	if ui.has_meta("hltv_pending_series_route"): ui.remove_meta("hltv_pending_series_route")
	var from_club: Dictionary=ui.get_meta("hltv_pending_club_stats",{})
	if ui.has_meta("hltv_pending_club_stats"): ui.remove_meta("hltv_pending_club_stats")
	var pending_player := str(ui.get_meta("hltv_pending_player",""))
	if ui.has_meta("hltv_pending_player"): ui.remove_meta("hltv_pending_player")
	var pending_match := int(ui.get_meta("hltv_pending_match",-1))
	if ui.has_meta("hltv_pending_match"):
		ui.remove_meta("hltv_pending_match")
		if pending_match>=0:
			opts["view"]="results"
			opts["page"]=0
			opts["back"]=[]
	board.action.connect(_sheet_action.bind(ui,body,opts))
	if not pending_player.is_empty():
		_enter(ui,body,opts,"player",{"player":pending_player})
	elif pending_match>0:
		_enter(ui,body,opts,"match",{"match":pending_match})
		if ui.has_meta("hltv_meeting_origin"):
			opts.back[0]["meeting_return"]=ui.get_meta("hltv_meeting_origin")
			ui.remove_meta("hltv_meeting_origin")
	elif not pending_series.is_empty():
		opts.view="results"
		opts.back=[]
		if not str(pending_series.get("key","")).is_empty():
			_series(ui,body,opts,str(pending_series.key))
		else:
			_meetings(ui,body,opts,str(pending_series.get("tag","")))
		opts.back[0]["meeting_return"]=pending_series
	elif not str(from_club.get("club","")).is_empty():
		# A fresh entry from the club page owns one return point. Keep it
		# in the normal stack so local navigation and refresh cannot replay it.
		opts.view="teams"
		opts.back=[]
		if not str(from_club.get("series","")).is_empty():
			_series(ui,body,opts,str(from_club.series))
		elif bool(from_club.get("meetings",false)):
			_meetings(ui,body,opts,str(from_club.club))
		elif int(from_club.get("serial",0))>0:
			_match(ui,body,opts,int(from_club.serial))
		elif not str(from_club.get("player","")).is_empty():
			_player(ui,body,opts,str(from_club.player))
		else:
			_group(ui,body,opts,"team",str(from_club.club))
		opts.back[0]["club_return"]=from_club
	else:
		_render(ui,body,opts)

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

# One controller handles local selection, sorted lists and the legacy back stack.
# Only the presentation state lives in opts. No career/save schema changes.
static func _sheet_action(kind:String,d:Dictionary,ui,body:VBoxContainer,opts:Dictionary)->void:
	var v:=str(opts.view)
	var key:=str(d.get("key",""))
	match kind:
		"tab": _view(ui,body,opts,key);return
		"page": _page(ui,body,opts,int(d.delta));return
		"player": _player(ui,body,opts,str(d.id),str(d.name));return
		"cup_back": _back(ui,body,opts);return
		"cup_edition":
			if v!="group" or opts.group_key!="event":return
			opts.cup_key=str(d.cup_key)
			opts.page=0
			_render(ui,body,opts)
			_scroll(ui,0)
			return
		"group":
			if v=="group" and str(opts.group)==str(d.name) and str(opts.group_key)==key:
				if key=="team":ui._open_club_page(str(d.name))
				return
			var edition:=str(d.get("cup_key",""))
			if key=="event" and v=="match":
				# The protocol header knows the title, not the edition.
				var board:=body.get_meta("board") as LiveSheet
				edition=str(board.cup_index.by_map.get(int(opts["match"]),CupIndex.ALL))
			_group(ui,body,opts,key,str(d.name),edition)
			return
		"match": _queue_map_link(ui,body,opts,int(d.id),str(d.get("focus","")),bool(d.get("series_peer",false)));return
		"series":
			if not key.is_empty():_series(ui,body,opts,key,str(d.get("focus","")))
			return
		"selection":
			opts["selection_"+v]=str(d.value)
			_render(ui,body,opts)
			return
		"columns":
			opts.expanded=not bool(opts.expanded)
			if not opts.expanded and str(opts.sort) in ["hs_pct","kast"]:
				opts.sort="rating"
				opts.ascending=false
			_render(ui,body,opts)
			return
		"sort":
			var field:="sort" if v=="players" else "sort_"+v
			var asc:="ascending" if v=="players" else "ascending_"+v
			opts[asc]=not bool(opts.get(asc,false)) if str(opts.get(field,""))==key else false
			opts[field]=key
		"filter":
			opts[key]=d.value
		"reset":
			if v=="roster":
				opts.roster_query=""
				opts.roster_club=""
				opts.roster_role=""
			else:
				opts.merge({"days":0,"tier":"","map":"","event":"","team":"","min":1,"query":"","teams_query":"","events_query":"","results_query":""},true)
		_: return
	opts["selection_"+v]=""
	opts.page=0
	_render(ui,body,opts)
	_scroll(ui,0)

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
	if preload("res://scripts/ui_motion.gd").enabled(ui): preload("res://scripts/ui_motion.gd").reveal(body.get_meta("board"))
	_scroll(ui,0)

static func _enter(ui,body: VBoxContainer,opts: Dictionary,view: String,changes: Dictionary,source_focus: String="") -> void:
	var previous := opts.duplicate()
	previous.erase("back")
	previous["scroll"] = ui.page_scroll.scroll_vertical if is_instance_valid(ui.page_scroll) else 0
	if not source_focus.is_empty():previous["return_focus"]=source_focus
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
	if stack.back().has("meeting_return"):
		var origin:Dictionary=stack.back().meeting_return
		if str(origin.get("page",""))=="TOURNAMENTS":
			ui._open_career_page("TOURNAMENTS")
			load("res://scripts/tournament_ui.gd").restore_result.call_deferred(ui,origin)
			return
		ui.section_preferences.PRO_SCENE=origin.tier
		var route:="SCENE" if origin.page=="SCENE" else "CLUBS"
		ui._open_career_page(route)
		_scroll(ui,int(origin.get("scroll",0)))
		_restore_focus.call_deferred(ui,route,str(origin.get("focus","")))
		return
	if stack.back().has("club_return"):
		var source: Dictionary=stack.back().club_return
		ui._open_club_page(str(source.club),int(source.get("tab",0)))
		_scroll(ui,int(source.get("scroll",0)))
		_restore_focus.call_deferred(ui,"CLUBS",str(source.get("focus","")))
		return
	var previous: Dictionary = stack.pop_back()
	var offset := int(previous.get("scroll",0))
	var focus:=str(previous.get("return_focus",""))
	previous.erase("scroll")
	previous.erase("return_focus")
	opts.merge(previous,true)
	_render(ui,body,opts)
	_scroll(ui,offset)
	_restore_focus.call_deferred(ui,"PRO_STATS",focus)

static func _restore_focus(ui,route:String,node_name:String)->void:
	if node_name.is_empty() or not is_instance_valid(ui) or not ui.is_inside_tree():return
	var tree:SceneTree=ui.get_tree()
	for _attempt in range(3):
		if not is_instance_valid(ui) or ui.active_page!=route or not is_instance_valid(ui.page_container):return
		var target:=ui.page_container.find_child(node_name,true,false) as Button
		if is_instance_valid(target) and not target.disabled and target.is_visible_in_tree():
			target.grab_focus()
			return
		await tree.process_frame

static func _back_button(ui,body: VBoxContainer,opts: Dictionary) -> void:
	var b := _action(ui,"‹   Назад",_back.bind(ui,body,opts))
	b.custom_minimum_size=Vector2(146,46)
	b.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	b.name = "HLTVBack"
	body.add_child(b)

static func _page(ui,body: VBoxContainer,opts: Dictionary,delta: int) -> void:
	opts["page"] = maxi(0,int(opts["page"])+delta)
	opts["selection_"+str(opts.view)]=""
	_render(ui,body,opts)
	if preload("res://scripts/ui_motion.gd").enabled(ui): preload("res://scripts/ui_motion.gd").reveal(body if body.get_parent().visible else body.get_meta("board"))
	_scroll(ui,0)

static func _player(ui,body: VBoxContainer,opts: Dictionary,id: String,player_name: String = "") -> void:
	var days:=int(opts.get("days",0)) if opts.view=="players" else 0
	_enter(ui,body,opts,"player",{"player":id,"player_name":player_name,"history_days":days,"history_map":"","history_outcome":"","history_order":"date"})

static func _queue_map_link(ui,body: VBoxContainer,opts: Dictionary,id: int,focus:String="",series_peer:bool=false) -> void:
	if id<=0 or body.has_meta("hltv_pending_map_link"): return
	# Detaching the pressed row destroys its mouse/focus target. Finish this
	# input packet before replacing the sheet and coalesce duplicate activation.
	body.set_meta("hltv_pending_map_link",true)
	_open_queued_map.call_deferred(ui,body,opts,id,int(body.get_meta("hltv_render_epoch",0)),focus,series_peer)

static func _open_queued_map(ui,body: VBoxContainer,opts: Dictionary,id: int,epoch: int,focus:String,series_peer:bool) -> void:
	if not is_instance_valid(ui) or not is_instance_valid(body) or not body.is_inside_tree() or body.is_queued_for_deletion(): return
	body.remove_meta("hltv_pending_map_link")
	if epoch!=int(body.get_meta("hltv_render_epoch",0)): return
	var stack:Array=opts.back
	if series_peer and opts.view=="match" and not stack.is_empty() and stack.back().view=="series":
		# Sibling tabs keep a single map level; Back still restores the
		# aggregate and focuses the exact last map tab.
		stack.back()["return_focus"]=focus
		opts["match"]=id
		_render(ui,body,opts)
		_scroll(ui,0)
		return
	_match(ui,body,opts,id,focus)

static func _match(ui,body: VBoxContainer,opts: Dictionary,id: int,source_focus:String="") -> void:
	_enter(ui,body,opts,"match",{"match":id},source_focus)

static func _series(ui,body:VBoxContainer,opts:Dictionary,key:String,source_focus:String="")->void:
	_enter(ui,body,opts,"series",{"series":key},source_focus)

static func _meetings(ui,body:VBoxContainer,opts:Dictionary,tag:String)->void:
	_enter(ui,body,opts,"meetings",{"meetings_club":tag,"meetings_tier":"","meetings_days":0})

static func _group(ui,body: VBoxContainer,opts: Dictionary,key: String,name: String,cup_key: String = "") -> void:
	_enter(ui,body,opts,"group",{"group":name,"group_key":key,"cup_key":cup_key})

static func _render(ui,body: VBoxContainer,opts: Dictionary) -> void:
	if not is_instance_valid(body):
		return
	body.set_meta("hltv_render_epoch",int(body.get_meta("hltv_render_epoch",0))+1)
	body.set_meta("pro_stats_view",str(opts["view"]))
	body.set_meta("hltv_page",int(opts["page"]))
	body.set_meta("hltv_player",str(opts["player"]))
	var top_view := str(opts["view"])
	var stack: Array = opts["back"]
	if not stack.is_empty(): top_view = str(stack[0]["view"])
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var detail:=str(opts.view) in ["player","match","group","series","meetings"]
	body.get_parent().visible=detail
	var board:=body.get_meta("board") as LiveSheet
	var maps:Array
	if detail or opts.view=="roster":
		# These views only read the validated snapshot. Only the results
		# list itself takes a fresh array before changing the order.
		maps=HLTVDirectory.archive_cache(ui).valid
	else:
		maps=HLTVDirectory.filtered(ui,int(opts.days),str(opts.tier),str(opts.map),str(opts.event),str(opts.team))
	board.show_view(ui,opts,maps,top_view,detail,PAGE_SIZE)
	body.add_theme_constant_override("separation",7 if board.cup_mode else 14)
	body.set_meta("hltv_page",int(opts.page))
	if not detail: return
	if int(Stats.state(ui.career).discarded)>0:
		body.add_child(ui._label("Архив хранит последние %d официальных карт."%Stats.MAX_MAPS,16,MUTED,false))
	match str(opts.view):
		"player": _player_view(ui,body,opts)
		"match": _match_view(ui,body,opts)
		"group": _group_view(ui,body,opts,maps)
		"series","meetings": _series_page(ui,body,opts)

static func _series_page(ui,body:VBoxContainer,opts:Dictionary)->void:
	_back_button(ui,body,opts)
	var board:=body.get_meta("board") as LiveSheet
	var archive:=HLTVDirectory.archive_cache(ui)
	var registry:=SeriesIndex.catalog(ui.career,archive,board.cup_index)
	var router:=_sheet_action.bind(ui,body,opts)
	if opts.view=="series":
		var row:Dictionary=registry.by_key.get(str(opts.series),{})
		var edition_ok:bool=board.cup_index.by_key.has(str(row.get("cup_key","")))
		SeriesSheet.build_report(ui,body,row,SeriesIndex.playable_maps(registry,row),router,edition_ok)
	else:
		var tag:=str(opts.meetings_club)
		SeriesSheet.build_history(body,tag,SeriesIndex.for_club(registry,tag),int(ui.career.get("day",1)),opts,router)
		body.set_meta("hltv_page",int(opts.page))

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
	var board:=body.get_meta("board") as LiveSheet
	var link := _action(ui,caption,_group.bind(ui,body,opts,"event",event_name,str(board.event_route(m).cup_key)))
	link.name="HLTVMatchEvent_"+str(m["id"])
	link.add_theme_font_size_override("font_size",12)
	link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	link.add_theme_stylebox_override("hover",ui._make_style(Color("#304253"),BLUE,3))
	link.add_theme_color_override("font_color",MapMeta.tint(m))
	link.add_theme_color_override("font_hover_color",WHITE)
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
		var map_label: Label=ui._label(str(m["map"]).capitalize()+"  ·  "+MapMeta.time_text(m),13,BLUE,true)
		map_label.custom_minimum_size.x=154
		map_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		meta_row.add_child(map_label)
		_result_event_link(ui,meta_row,body,opts,m,true)
		_result_match_button(ui,meta_row,body,opts,m)
	else:
		var meta := VBoxContainer.new()
		meta.custom_minimum_size.x=210
		meta.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		meta.add_theme_constant_override("separation",4)
		var map_label: Label=ui._label(str(m["map"]).capitalize()+"  ·  "+MapMeta.time_text(m),15,WHITE,true)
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
	copy.add_child(ui._label("%s   /   %s"%[m.event,m.map],17,MapMeta.tint(m),true))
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

# Edition selection is a navigation value, not a save field. Keep a combined
# view available for the old title-wide map and player statistics.
static func _cup_view(ui,body:VBoxContainer,opts:Dictionary,title:String)->void:
	var board:=body.get_meta("board") as LiveSheet
	var index:Dictionary=board.cup_index
	var choices:Array=[]
	for entry in index.groups:
		if str(entry.name)==title:choices.append(entry)
	if choices.is_empty():
		_back_button(ui,body,opts)
		body.add_child(ui._label("В архиве не осталось протоколов этого турнира.",16,MUTED,true))
		return
	var key:=str(opts.get("cup_key",""))
	var selected:Dictionary=choices[0] if key.is_empty() and choices.size()==1 else index.by_key.get(key,{})
	if selected.is_empty() or str(selected.name)!=title:
		var all:Array=[]
		for group in choices:all.append_array(group.records)
		if all.is_empty():
			selected=choices[0]
		else:
			selected=Stats.groups(all,"event")[0]
			selected.records=all
			selected.cup_key=CupIndex.ALL
			selected.cup={}
	opts.cup_key=selected.cup_key
	var bracket:=CupBracket.new()
	bracket.name="HLTVCupBracket"
	body.add_child(bracket)
	bracket.setup(selected,choices,_sheet_action.bind(ui,body,opts))
	var records:Array=selected.records
	if records.is_empty():
		var info:="Пока нет завершённых карт." if not selected.cup.finished else "Турнир завершён без сыгранных карт."
		body.add_child(ui._label(info,16,MUTED,false))
		return
	_results(ui,body,opts,records)
	var ranking:=Stats.rankings(records,1,"","rating")
	var box:=panel(ui,body,"",true)
	box.add_child(ui._label("Игроки  /  %d    ·    Карты  /  %d"%[ranking.size(),records.size()],16,BLUE,true))
	LiveSheet.Grid.historical(board,box,ranking)

static func _results(ui,body: VBoxContainer,opts: Dictionary,maps: Array) -> void:
	var reversed := maps.duplicate()
	MapMeta.Order.sort_latest(reversed)
	if opts.get("group_key")=="event" and not reversed.is_empty():
		var recent:=CupMaps.new()
		recent.name="HLTVCupMaps"
		body.add_child(recent)
		recent.setup(ui,reversed,int(opts.page),_sheet_action.bind(ui,body,opts))
		opts.page=recent.page
		body.set_meta("hltv_page",recent.page)
		return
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
		if MapMeta.end_day(m) != last_day:
			last_day = MapMeta.end_day(m)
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

static func _jump(ui,body: VBoxContainer,section: String) -> void:
	if not is_instance_valid(ui.page_scroll): return
	var target:=body.find_child(section,true,false) as Control
	if is_instance_valid(target):
		var scroll:ScrollContainer=ui.page_scroll
		scroll.scroll_vertical+=roundi(target.global_position.y-scroll.global_position.y)-16

static func _profile_nav(ui,body: VBoxContainer,opts: Dictionary,links: Array) -> void:
	var nav:=ProfileSheet.row(body,10)
	var back:=ProfileSheet.button(nav,"‹   Назад",_back.bind(ui,body,opts))
	back.custom_minimum_size=Vector2(140,44)
	back.name="HLTVBack"
	for entry in links:
		var b:=ProfileSheet.button(nav,str(entry[0]),_jump.bind(ui,body,str(entry[1])))
		b.name="JumpTo"+str(entry[1])
		var normal:=SheetKit.skin(BG,LINE,7)
		normal.content_margin_left=20
		normal.content_margin_right=20
		b.add_theme_stylebox_override("normal",normal)

static func _club_overview(ui,body: VBoxContainer,opts: Dictionary,tag: String,maps: Array) -> void:
	var report:=ClubReport.build(maps,Stats.roster(ui.career),tag)
	var count:=int(report.maps)
	var reserve:=Stats.ClubMaps.reserve(HLTVDirectory.archive_cache(ui),int(ui.career.get("day",1)))
	var recent:=ProfileSheet.club_form(maps+reserve,tag,Stats.ClubMaps.LIMIT)
	var numbers:=[
		["Карты",str(count),WHITE],
		["Победы","%.1f%%"%(100.0*float(report.wins)/count) if count else "—",GREEN],
		["Победы / поражения","%d / %d"%[report.wins,report.losses],WHITE],
		["Раунды В / П","%d / %d"%[report.rounds_for,report.rounds_against] if count else "—",BLUE],
	]
	var identity:=ProfileSheet.hero(ui,body,Art.logo(tag),recent,numbers)
	var name:=ClubNames.club_display_name(tag)
	var link:=ProfileSheet.button(identity,name+"   ↗",Callable(ui,"_open_club_page").bind(tag),name+" · Открыть клуб",38)
	link.name="HLTVClubOverviewTeamLink"
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	link.add_theme_color_override("font_color",WHITE)
	ProfileSheet.text(identity,"Общий архив     /     "+ProfileSheet.tier_caption(report.tiers),17,Color("#c1d5e9"))
	var sides:=Portal.split(body,Workspace.workspace_size(ui).x>=1740,1.39)
	var player:=func(id: String,nickname: String): _player(ui,body,opts,id,nickname)
	var open:=func(serial: int): _match(ui,body,opts,serial)
	ProfileSheet.roster(ui,sides[0],tag,report.roster,player)
	ProfileSheet.club_recent(sides[1],recent,open,tag,opts)

static func _group_view(ui,body: VBoxContainer,opts: Dictionary,_maps: Array) -> void:
	var key:=str(opts.group_key)
	var name:=str(opts.group)
	var group_maps:Array=HLTVDirectory.filtered(ui,0,"","","",name) if key=="team" else []
	var box:VBoxContainer
	if key=="team":
		var links:=[["Состав","HLTVCurrentLineup"],["История игроков","HLTVClubHistory"]]
		if not group_maps.is_empty(): links.append(["Все результаты","HLTVClubResults"])
		_profile_nav(ui,body,opts,links)
		_club_overview(ui,body,opts,name,group_maps)
		box=ProfileSheet.card(body)
		box.name="HLTVClubHistory"
		ProfileSheet.title(box,"Игроки клуба за всё время","list","По всем сохранённым официальным картам")
	else:
		_cup_view(ui,body,opts,name)
		return
	var ranking:=Stats.rankings(group_maps,1,"","rating",name if key=="team" else "")
	box.add_child(ui._label("%d карт · %d игроков"%[group_maps.size(),ranking.size()],14,MUTED,false))
	LiveSheet.Grid.historical(body.get_meta("board"),box,ranking)
	if not group_maps.is_empty():
		if key=="team":
			var anchor:=Control.new()
			anchor.name="HLTVClubResults"
			body.add_child(anchor)
		_results(ui,body,opts,group_maps)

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

static func _change_period(days:int,span:Vector2i,ui,body:VBoxContainer,opts:Dictionary)->void:
	opts.history_days=days
	opts.history_start=span.x
	opts.history_end=span.y
	opts.page=0
	_render(ui,body,opts)
	_scroll(ui,0)

static func _player_view(ui,body: VBoxContainer,opts: Dictionary) -> void:
	var id:=str(opts.player)
	var today:=int(ui.career.get("day",1))
	var dossier:=PersonDossier.career_context(ui.career,id)
	var timeline:=Period.timeline(HLTVDirectory.archive_cache(ui),id)
	var span:=Period.bounds(opts,today,0 if timeline.is_empty() else MapMeta.end_day(timeline[0].match))
	var played:=Period.window(timeline,span,dossier)
	var p:=Stats.player_summary(played)
	body.set_meta("hltv_profile_interval",span)
	body.set_meta("hltv_profile_maps",played.size())
	var identity:=World.profile(ui.career,id)
	var has_bio:=not identity.is_empty() and not bool(identity.get("is_alias",false)) and not id.begins_with("npc_alt_")
	var sections:=[["Статистика","HLTVPersonDossier"]]
	if not played.is_empty(): sections.append(["История карт","HLTVHistory"])
	if has_bio: sections.append(["Об игроке","PlayerBiographyCard"])
	_profile_nav(ui,body,opts,sections)
	Period.controls(body,opts,today,span,played.size(),_change_period.bind(ui,body,opts))
	var nickname:=str(identity.get("name",p.get("name",opts.get("player_name",id))))
	if nickname.is_empty() and not timeline.is_empty(): nickname=str(timeline[0].row[Stats.NAME])
	if nickname.is_empty(): nickname=id
	var membership:Dictionary=dossier.get("membership",{})
	var recent:=ProfileSheet.player_form(played)
	var numbers:=[
		["Карты",str(played.size()),WHITE],
		["K/D",HLTVDirectory.metric(p,"kd"),WHITE],
		["ADR",HLTVDirectory.metric(p,"adr"),WHITE],
		["Рейтинг",HLTVDirectory.metric(p,"rating"),BLUE if not p.is_empty() else MUTED],
	]
	var details:=ProfileSheet.hero(ui,body,Portal.portrait(ui,id),recent,numbers,true)
	var nick:=ProfileName.add(ui,details,identity,nickname,38,WHITE,370,"HLTVProfileName",false)
	nick.add_theme_font_override("font",SheetKit.BOLD)
	nick.add_theme_font_size_override("font_size",38)
	nick.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	nick.custom_minimum_size.x=clampf(nick.get_theme_font("font").get_string_size(nickname,HORIZONTAL_ALIGNMENT_LEFT,-1,38).x+51,80,440)
	var links:=HFlowContainer.new()
	links.add_theme_constant_override("h_separation",12)
	details.add_child(links)
	HLTVDirectory.faceit_strip(ui,links,id,{},false)
	var elo_link:=links.get_child(0) as Button
	elo_link.custom_minimum_size=Vector2(160,40)
	elo_link.add_theme_constant_override("icon_max_width",31)
	elo_link.add_theme_font_size_override("font_size",18)
	var roles:=RoleLabels.describe(ui.career,id,membership)
	if roles.main in RoleDisplay.ROLES:
		ProfileSheet.text(links,"Основная: "+RoleDisplay.title(roles.main,true),17,roles.ink,true).size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if membership.get("status","")=="ACTIVE":
		var club:=str(membership.team)
		var caption:=ClubNames.club_display_name(club)
		if roles.slot in RoleDisplay.ROLES and roles.slot!=roles.main:
			caption+="   ·   В клубе: "+RoleDisplay.title(roles.slot,true)
		caption+="   ›"
		var team_link:=ProfileSheet.button(links,caption,_group.bind(ui,body,opts,"team",club))
		team_link.name="HLTVCurrentTeam"
		team_link.tooltip_text+="\n"+str(roles.hint)
		team_link.icon=Art.logo(club)
		team_link.expand_icon=true
		team_link.add_theme_constant_override("icon_max_width",27)
		team_link.custom_minimum_size.y=40
	elif membership.get("status","") in ["CONFLICT","UNKNOWN"]:
		ProfileSheet.text(links,"Клуб не подтверждён",17,MUTED)
	elif membership.get("status","")=="NONE":
		ProfileSheet.text(links,"Без действующего контракта",17,MUTED)
	if not played.is_empty():
		var latest:Array=played[0].row
		var recorded:=RoleDisplay.recorded({"role":latest[Stats.ROLE]})
		var previous:=RoleDisplay.title(recorded,true) if recorded in RoleDisplay.ROLES else "Роль не сохранена"
		ProfileSheet.text(details,"Последняя карта   /   "+MapMeta.date_time(played[0].match)+"   ·   "+previous,16,Color("#c1d5e9"))
	var sides:=Portal.split(body,Workspace.workspace_size(ui).x>=1570,1.14)
	var dossier_box:=_person_dossier(sides[0],dossier,p,span)
	var open:=func(serial: int): _match(ui,body,opts,serial)
	ProfileSheet.recent(sides[1],recent,open,"За выбранный период нет официальных карт.")
	if not played.is_empty():
		var teams:=HFlowContainer.new()
		teams.add_theme_constant_override("h_separation",12)
		teams.add_theme_constant_override("v_separation",8)
		ProfileSheet.rule(dossier_box)
		dossier_box.add_child(teams)
		ProfileSheet.text(teams,"Команды за период",17,MUTED,true).size_flags_vertical=Control.SIZE_SHRINK_CENTER
		for tag in p.teams:
			var team_link:=ProfileSheet.button(teams,ClubNames.club_display_name(str(tag)),_group.bind(ui,body,opts,"team",str(tag)))
			team_link.icon=Art.logo(str(tag))
			team_link.expand_icon=true
			team_link.add_theme_constant_override("icon_max_width",24)
	if has_bio: ProfileLayout.biography_content(ui,panel(ui,body),identity)
	if played.is_empty(): return
	var history_box:=ProfileSheet.card(body)
	ProfileSheet.title(history_box,"История карт","list",Period.interval(span))
	history_box.name = "HLTVHistory"
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation",15)
	history_box.add_child(filters)
	var period_link:=ProfileSheet.button(filters,"Изменить период  ↑",_jump.bind(ui,body,"HLTVProfilePeriod"))
	period_link.name="HLTVHistoryPeriodLink"
	period_link.size_flags_vertical=Control.SIZE_SHRINK_END
	var map_values: Array = [""]
	var map_labels: Array = ["Все"]
	for entry in played:
		var map_name := str(entry["match"]["map"])
		if not map_name in map_values:
			map_values.append(map_name)
			map_labels.append(map_name.capitalize())
	if opts.history_map not in map_values: opts.history_map=""
	_option(ui,filters,body,opts,"history_map","Карта",map_labels,map_values)
	_option(ui,filters,body,opts,"history_outcome","Итог",["Все","Победы","Поражения"],["","win","loss"])
	_option(ui,filters,body,opts,"history_order","Сортировка",["Сначала новые","Лучший рейтинг"],["date","rating"])
	var filtered := Stats.history(played,today,0,str(opts["history_map"]),str(opts["history_outcome"]),str(opts["history_order"]))
	history_box.set_meta("match_count",filtered.size())
	history_box.add_child(ui._label("%d из %d записанных карт" % [filtered.size(),played.size()],15,MUTED,false))
	var header:=ProfileSheet.row(history_box,12)
	ProfileSheet.history_row(header)
	var offset:=int(opts.page)*HISTORY_SIZE
	for i in range(offset,mini(filtered.size(),offset+HISTORY_SIZE)):
		var entry:Dictionary=filtered[i]
		var m:Dictionary=entry.match
		var surface:=Button.new()
		surface.custom_minimum_size=Vector2(0,53)
		surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		history_box.add_child(surface)
		var row:=ProfileSheet.row(surface,12)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ProfileSheet.history_row(row,entry)
		_match_surface(ui,surface,row,body,opts,int(m.id),i%2==0)
		surface.add_theme_stylebox_override("normal",SheetKit.skin(BG if i%2==0 else PANEL,SheetKit.CLEAR,5))
		surface.tooltip_text="%s  ·  %s  ·  %s\nОткрыть протокол карты"%[MapMeta.date_time(m),m.event,str(m.map).capitalize()]
	if filtered.is_empty(): history_box.add_child(ui._label("Нет матчей по выбранным фильтрам.",13,MUTED,false))
	_pager(ui,body,opts,filtered.size(),HISTORY_SIZE)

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
	if round_number<=0: return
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
	var caption: Label=ui._label("Журнал событий · Раунд %d" % round_number,16,BROADCAST_MUTED,true)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(caption)
	heading.add_child(ui._label("%d событий" % events.size(),15,BROADCAST_MUTED,false))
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

static func _match_view(ui,body: VBoxContainer,opts: Dictionary) -> void:
	_back_button(ui,body,opts)
	var id:=int(opts["match"])
	var board:=body.get_meta("board") as LiveSheet
	var report: Dictionary=board.cup_index.get("by_serial",{}).get(id,{})
	# The report, not any global aggregate, can also read a club-only map.
	# Do not validate that reserve or concatenate both archives for a hit.
	if report.is_empty():
		var reserve:=Stats.ClubMaps.reserve(HLTVDirectory.archive_cache(ui),int(ui.career.get("day",1)))
		for m in reserve:
			if int(m["id"])==id:
				report=m
				break
	if report.is_empty():
		body.add_child(ui._label("Эта карта больше не хранится в архиве.",14,MUTED,false))
		return
	var stack:Array=opts.back
	if not stack.is_empty() and stack.back().view=="series":
		var registry:=SeriesIndex.catalog(ui.career,HLTVDirectory.archive_cache(ui),board.cup_index)
		var series:Dictionary=registry.by_key.get(str(stack.back().get("series","")),{})
		if not series.is_empty():
			for tile:Dictionary in series.games:
				if int(tile.id)==id:
					SeriesSheet.build_tabs(body,series,_sheet_action.bind(ui,body,opts),id)
					break
	var box := panel(ui,body)
	box.name="HLTVBroadcastMatch"
	box.set_meta("official_map_serial",id)
	box.set_meta("official_map_rounds",int(report.rounds))
	var sheet:=MatchSheet.new()
	box.add_child(sheet)
	sheet.setup(ui,report,_sheet_action.bind(ui,body,opts))
	_broadcast_killfeed(ui,box,opts,report)
