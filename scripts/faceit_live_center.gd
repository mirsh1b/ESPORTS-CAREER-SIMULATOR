extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const MatchParties = preload("res://scripts/match_party_snapshot.gd")
const LiveView = preload("res://scripts/faceit_live_view.gd")
const BroadcastView = preload("res://scripts/faceit_live_broadcast.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")

const ViewportFit = preload("res://scripts/ui_viewport_fit.gd")
const MatchChatUI = preload("res://scripts/faceit_match_chat_ui.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const RankedGrief=preload("res://scripts/ranked_grief.gd")

const RoundChart = preload("res://scripts/faceit_live_chart.gd")
const Cards = preload("res://scripts/faceit_live_card.gd")
const TeamName = preload("res://scripts/faceit_team_name.gd")
const Portal = preload("res://scripts/faceit_portal.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const Age = preload("res://scripts/player_age_ui.gd")
const World = preload("res://scripts/faceit_world.gd")
const ProfileLiveMatch = preload("res://scripts/profile_live_match.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Studio = preload("res://scripts/studio_art.gd")
const ORANGE := Color("#ff5500")
const BLUE := Color("#85b9f1")
const WHITE := Color("#eef1f5")
const MUTED := Color("#a3abb6")
const GREEN := Color("#79d99b")
const RED := Color("#ef8b8b")
const PANEL_BG := Color("#191b1e")
const PANEL_LINE := Color("#303238")
const ROW_BG := Color("#202226")
const ROW_ALT := Color("#191b1e")
const DARK := Color("#101112")

static func loc(ui, ru: String, en: String) -> String:
	return ru if ui.ui_language=="ru" else en

static func row(parent: Control, gap: int = 6, horizontal: bool = true) -> BoxContainer:
	var r: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
	r.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	r.add_theme_constant_override("separation",gap)
	parent.add_child(r)
	return r

static func flow(parent: Control) -> HFlowContainer:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation",5)
	r.add_theme_constant_override("v_separation",4)
	parent.add_child(r)
	return r

static func text(ui,parent: Control,value: String,px: int=13,color: Color=WHITE,strong: bool=false) -> Label:
	var l := Portal.line(ui,parent,value,px,color,strong)
	l.text=value
	return l

static func fixed(ui,parent: Control,value: String,w: float,px: int=12,color: Color=WHITE,strong: bool=false) -> Label:
	var l := text(ui,parent,value,px,color,strong)
	l.custom_minimum_size.x=w
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return l

static func control_skin(control: Control,selected: bool=false) -> void:
	var normal := Cards.surface(Color("#38281f") if selected else Color("#23262d"),ORANGE if selected else PANEL_LINE,7)
	normal.set_content_margin_all(7)
	if selected: normal.border_width_bottom=2
	control.add_theme_stylebox_override("normal",normal)
	var hover := Cards.surface(Color("#413026") if selected else Color("#303540"),ORANGE,7)
	hover.set_content_margin_all(7)
	control.add_theme_stylebox_override("hover",hover)
	control.add_theme_stylebox_override("pressed",hover)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		control.add_theme_color_override(state,ORANGE if selected else WHITE)

static func chip(ui,parent: Control,caption: String,tint: Color) -> Label:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var skin := Cards.surface(DARK.lerp(tint,0.12),DARK.lerp(tint,0.48),5)
	skin.content_margin_left=6
	skin.content_margin_right=6
	skin.content_margin_top=2
	skin.content_margin_bottom=2
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	var value := text(ui,frame,caption,11,tint,true)
	value.autowrap_mode=TextServer.AUTOWRAP_OFF
	return value

static func action(ui,parent: Control,caption: String,callback: Callable,selected: bool=false) -> Button:
	var b := Portal.orange_button(ui,caption,callback,selected)
	b.custom_minimum_size=Vector2(28,30)
	control_skin(b,selected)
	parent.add_child(b)
	# HBox buttons also need natural text width, not just flow buttons.
	UI.fit_flow_button(b)
	return b

static func filter_games(ui) -> Array:
	var c: Dictionary=ui.career
	var games: Array=ui.live_world.all_games(c) if ui.live_filter=="ALL" else ui.live_world.feed(c,ui.live_filter)
	var map_name := str(ui.get_meta("live_map_filter","ALL"))
	var range_elo := int(ui.get_meta("live_elo_filter",0))
	var out: Array=[]
	for g in games:
		var l: Dictionary=g["lobby"]
		if l.get("ours",[]).is_empty() or l.get("theirs",[]).is_empty(): continue
		if map_name!="ALL" and str(l["map"])!=map_name: continue
		if range_elo>0 and absf((float(l["our_avg"])+float(l["enemy_avg"]))*0.5-float(c["elo"]))>range_elo: continue
		out.append(g)
	return out

static func view_snapshot(ui, games: Array, selected: Dictionary) -> Dictionary:
	var state: Dictionary=ui.live_world.state(ui.career)
	var page := clampi(int(ui.get_meta("live_list_page",0)),0,maxi(0,ceili(float(games.size())/4.0)-1))
	var visible := games.slice(page*4,page*4+4)
	var ids: Array=[]
	for g in visible: ids.append(str(g["id"]))
	var context: Array=[ui.live_filter,ui.live_watch,ui.get_meta("live_map_filter","ALL"),ui.get_meta("live_elo_filter",0),ui.career.get("day",1),ui.career.get("elo",650),state["following"],state["active"].size(),ui.ui_language,ui.match_busy,ui.activity_busy,ui.planner_running,ids,ProfileLiveMatch.pinned(ui),bool(selected.get("finished",false))]
	return {"structure":hash([context,games.size(),page,str(selected.get("id",""))]),"revision":Cards.visible_revision(games,page,selected,context),"visible":visible}


# Reuse filters, the match strip and its clickable cards while rounds advance.
# Only the selected match's detailed panel is rebuilt when its own score changes.
static func refresh_rounds(ui,root: Control,snapshot: Dictionary,selected: Dictionary) -> bool:
	var view := root.find_child("LiveNativeView",true,false) as LiveView
	if view==null: return false
	var waiting := false
	var entries: Array=[]
	for g in snapshot["visible"]:
		var card := view.find_child("FaceitWatch_"+str(g["id"]),true,false) as Button
		if card==null: return false
		var summary: Dictionary=ui.live_world.score_summary(g)
		var data := card_data(ui,g,summary)
		entries.append(data)
		if summary.is_empty(): waiting=true
		if card.get_meta("live_card_revision",[])!=data["revision"] or summary.is_empty():
			view.update_card(card,data)
	view.games=entries
	if view.detail_box.get_meta("live_round_revision",[])!=Cards.revision(selected) or bool(view.external_selected.get("waiting",false)):
		configure_detail(ui,view,selected)
		view.rebuild_detail()
		if bool(view.external_selected.get("waiting",false)): waiting=true
	root.set_meta("revision",-1 if waiting else snapshot["revision"])
	return true

static func redraw_details(ui,_details: Control,selected: Dictionary) -> void:
	var view := ui.page_container.find_child("LiveNativeView",true,false) as LiveView
	if view==null or str(view.external_selected.get("id",""))!=str(selected.get("id","")): return
	var y: int=ui.page_scroll.scroll_vertical
	configure_detail(ui,view,selected)
	view.rebuild_detail()
	ui.page_scroll.set_deferred("scroll_vertical",y)

static func inspected_round(ui,game: Dictionary,rounds: Array) -> Dictionary:
	if rounds.is_empty(): return {}
	var requested := 0
	if str(ui.get_meta("live_inspected_match",""))==str(game["id"]):
		requested=int(ui.get_meta("live_inspected_round",0))
	if requested>0:
		for r in rounds:
			if int(r.get("number",0))==requested: return r
	return rounds.back()


# Auto-follow uses the next round's side; pinned history uses the selected round's recorded side.
static func _summary_team_zero_is_ct(game: Dictionary,summary: Dictionary) -> bool:
	if bool(game.get("finished",false)):
		var recorded_side:=str(summary.get("last_side",""))
		if recorded_side=="CT": return true
		if recorded_side=="T": return false
	return MatchFormat.ct_side(bool(summary.get("starts_ct",false)),int(summary.get("round_count",0)),MatchFormat.version_of(summary))

static func _team_zero_is_ct(ui,game: Dictionary,result: Dictionary,recorded_round: Dictionary={},prefer_recorded: bool=false) -> bool:
	if prefer_recorded:
		var recorded_side := str(recorded_round.get("side",""))
		if recorded_side=="CT": return true
		if recorded_side=="T": return false
	var rounds: Array=result.get("rounds",[])
	return MatchFormat.ct_side(ui.live_world.match_starts_ct(game),rounds.size(),MatchFormat.version_of(result))


static func inspect_round(ui,details: Control,game: Dictionary,number: int) -> void:
	ui.set_meta("live_inspected_match",str(game["id"]))
	ui.set_meta("live_inspected_round",number)
	if number>0: ui.set_meta("LiveDetailView",1)
	redraw_details(ui,details,game)


# A local visual treatment: do not recolour other FACEIT pages.
static func live_panel(ui,parent: Control,heading: String="",accent: Color=PANEL_LINE) -> VBoxContainer:
	var content := Portal.panel(ui,parent,heading)
	var frame := content.get_parent().get_parent() as PanelContainer
	var skin := Cards.surface(PANEL_BG,PANEL_LINE,5)
	skin.set_meta("lobby_surface",true)
	if accent!=PANEL_LINE:
		skin.border_color=accent
		skin.border_width_top=2
	frame.add_theme_stylebox_override("panel",skin)
	content.add_theme_constant_override("separation",8)
	return content

static func compact_panel(panel: VBoxContainer) -> void:
	var margin := panel.get_parent() as MarginContainer
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,12)
	panel.add_theme_constant_override("separation",8)


static func build(ui) -> void:
	var root := VBoxContainer.new()
	root.name="FaceitLiveCenter"
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",10)
	ui.page_container.add_child(root)
	populate(ui,root)

static func _feed_request(ui) -> Array:
	var c: Dictionary=ui.career
	var pin:=ProfileLiveMatch.pinned(ui)
	var account: Variant=c.get("faceit_accounts")
	var live: Variant=c.get("live_faceit")
	var followed: Variant=live.get("following") if ui.live_filter=="FOLLOWING" and live is Dictionary else null
	return [ui.active_page,ui.profile_id,account.get("active") if account is Dictionary else "",
		ui.live_filter,ui.get_meta("live_map_filter","ALL"),ui.get_meta("live_elo_filter",0),c.get("elo"),
		ui.live_watch,pin.get("id"),pin.get("ticket"),ui.get_meta("live_list_page",0),
		followed.duplicate() if followed is Array else null]


static func refresh(ui,force: bool=false) -> bool:
	var root := ui.page_container.find_child("FaceitLiveCenter",true,false) as VBoxContainer
	if root==null: return false
	var games := filter_games(ui)
	var selected := ProfileLiveMatch.select(ui,games)
	var snapshot := view_snapshot(ui,games,selected)
	if not force and int(root.get_meta("revision",-1))==int(snapshot["revision"]): return true
	for node in root.find_children("Live*Filter","OptionButton",true,false):
		if not force and node.get_popup().visible: return true
	var y: int=ui.page_scroll.scroll_vertical
	var same_structure:=int(root.get_meta("structure",-1))==int(snapshot["structure"])
	if not force and same_structure and refresh_rounds(ui,root,snapshot,selected):
		ui.page_scroll.set_deferred("scroll_vertical",y)
		return true
	# A changed structure (including a new day) already settled this read-only
	# feed. Teardown is synchronous; keep the old reread for manual refresh,
	# partial card repair and FRIENDS, which can process social requests.
	var reuse_feed: bool=not force and not same_structure and ui.live_filter in ["ALL","RECENT","TOP ELO","PROFESSIONALS","FOLLOWING"]
	var source: Dictionary=ui.career
	var request:=_feed_request(ui) if reuse_feed else []
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	var ready: Variant=games if reuse_feed and is_same(source,ui.career) and request==_feed_request(ui) else null
	populate(ui,root,ready)
	ui.page_scroll.set_deferred("scroll_vertical",y)
	return true

static func set_filter(ui,key: String,value: Variant) -> void:
	if ui.has_meta(key) and ui.get_meta(key)==value: return
	ProfileLiveMatch.clear_pin(ui)
	ui.set_meta(key,value)
	ui.live_watch=""
	ui.set_meta("live_list_page",0)
	refresh(ui,true)
	reset_strip_scroll(ui)
	ui.browser_shell.observe()

static func reset_strip_scroll(ui) -> void:
	var strip := ui.page_container.find_child("LiveMatchStrip",true,false) as ScrollContainer
	if strip!=null: strip.set_deferred("scroll_horizontal",0)

static func reset_filters(ui) -> void:
	ProfileLiveMatch.clear_pin(ui)
	ui.live_filter="ALL"
	ui.live_watch=""
	ui.set_meta("live_map_filter","ALL")
	ui.set_meta("live_elo_filter",0)
	ui.set_meta("live_list_page",0)
	refresh(ui,true)
	reset_strip_scroll(ui)
	ui.browser_shell.observe()

static func set_page(ui,page: int) -> void:
	ui.set_meta("live_list_page",page)
	refresh(ui,true)
	reset_strip_scroll(ui)

# The feed and account permissions remain in the existing controller.
# Adapt four summaries and a single selected match, never all full replays.
static func card_data(ui,g: Dictionary,summary: Dictionary) -> Dictionary:
	var lobby: Dictionary=g["lobby"]
	var ct := _summary_team_zero_is_ct(g,summary) if not summary.is_empty() else false
	return {"id":str(g["id"]),"map":str(lobby["map"]),"map_texture":Art.map_art(str(lobby["map"])),
		"a":TeamName.nickname(lobby.get("ours",[])),"b":TeamName.nickname(lobby.get("theirs",[])),
		"sa":summary.get("our_score","—"),"sb":summary.get("enemy_score","—"),"round_count":int(g.get("rounds",0)),
		"ea":roundi(float(lobby["our_avg"])),"eb":roundi(float(lobby["enemy_avg"])),
		"elo":roundi((float(lobby["our_avg"])+float(lobby["enemy_avg"]))*0.5),"a_ct":ct,
		"finished":bool(g.get("finished",false)),"waiting":summary.is_empty(),"date":MatchDate.label(lobby.get("match_start",-1),true),
		"compact_date":MatchDate.compact(lobby.get("match_start",-1)),"revision":[Cards.revision(g),summary.is_empty()]}

static func populate(ui,root: Control,ready_feed: Variant=null) -> void:
	var games: Array=ready_feed if ready_feed is Array else filter_games(ui)
	var selected := ProfileLiveMatch.select(ui,games)
	var pin := ProfileLiveMatch.pinned(ui)
	ui.live_watch=str(selected.get("id",pin.get("id","")))
	var snapshot := view_snapshot(ui,games,selected)
	root.set_meta("revision",snapshot["revision"])
	root.set_meta("structure",snapshot["structure"])
	ProfileLiveMatch.add_banner(ui,root,selected)
	# The wide broadcast uses the same validated feed, room pin, actions and revisions.
	# Very narrow legacy windows retain the stacked view.
	var view: LiveView = BroadcastView.new() if ui.page_scroll.size.x >= 970.0 else LiveView.new()
	view.name="LiveNativeView"
	view.external=true
	view.layout_source=ui.page_scroll
	view.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	view.external_total=games.size()
	view.external_live=ui.live_world.state(ui.career)["active"].size()
	view.external_pin=not pin.is_empty()
	view.external_busy=ui.match_busy or ui.activity_busy or ui.planner_running
	view.page=clampi(int(ui.get_meta("live_list_page",0)),0,maxi(0,ceili(games.size()/4.0)-1))
	ui.set_meta("live_list_page",view.page)
	var filters := ["ALL","FRIENDS","PROFESSIONALS","TOP ELO","FOLLOWING","RECENT"]
	view.filter=maxi(0,filters.find(ui.live_filter))
	var map_filter := str(ui.get_meta("live_map_filter","ALL"))
	view.map_filter="" if map_filter=="ALL" else map_filter
	view.elo_filter=int(ui.get_meta("live_elo_filter",0))
	view.tab=clampi(int(ui.get_meta("LiveDetailView",0)),0,4 if view is BroadcastView else 3)
	view.chosen=ui.live_watch
	for g in snapshot["visible"]:
		var summary: Dictionary=ui.live_world.score_summary(g)
		view.games.append(card_data(ui,g,summary))
		if summary.is_empty(): root.set_meta("revision",-1)
	view.callbacks={
		"filter":func(i: int): ui._set_live_filter(filters[i]),
		"map":func(value: String): set_filter(ui,"live_map_filter",value),
		"elo":func(value: int): set_filter(ui,"live_elo_filter",value),
		"reset":reset_filters.bind(ui),
		"page":func(index: int): set_page(ui,index),
		"match":Callable(ui,"_watch_live"),
		"tab":func(i: int): ui.set_meta("LiveDetailView",i)}
	configure_detail(ui,view,selected)
	root.add_child(view)
	view.detail_box.set_meta("live_round_revision",Cards.revision(selected))
	if bool(view.external_selected.get("waiting",false)): root.set_meta("revision",-1)

static func configure_detail(ui,view: Control,selected: Dictionary) -> void:
	view.external_selected={}
	view.roster_builder=Callable()
	view.round_builder=Callable()
	view.contacts_builder=Callable()
	view.chat_builder=Callable()
	view.graph_builder=Callable()
	view.notice_builder=Callable()
	view.callbacks.erase("round")
	if view is BroadcastView:
		view.metric = "CASH" if ui.get_meta("live_chart_mode","SCORE")=="CASH" else "SCORE"
		view.callbacks["metric"] = func(mode: String): ui.set_meta("live_chart_mode",mode)
		view.callbacks["profile"] = func(id: String): ui._open_context_profile(id,"FACEIT")
		for action_key in ["star","club"]:
			view.callbacks.erase(action_key)
	view.tab=clampi(int(ui.get_meta("LiveDetailView",0)),0,4 if view is BroadcastView else 3)
	view.selected_round=0
	view.following=true
	if not selected.is_empty():
		var summary: Dictionary=ui.live_world.score_summary(selected)
		var result: Dictionary=ui.live_world.match_result(selected)
		var data := card_data(ui,selected,summary)
		view.external_selected=data
		if result.is_empty():
			data["waiting"]=true

		else:
			var lobby: Dictionary=selected["lobby"]
			var rounds: Array=result.get("rounds",[])
			var inspected := inspected_round(ui,selected,rounds)
			var pinned := str(ui.get_meta("live_inspected_match",""))==str(selected["id"]) and int(ui.get_meta("live_inspected_round",0))>0
			var ct := _team_zero_is_ct(ui,selected,result,inspected,pinned or bool(selected.get("finished",false)))
			data["a_ct"]=ct
			data["waiting"]=false
			data["sa"]=result["our_score"]
			data["sb"]=result["enemy_score"]
			data["format"]="BO1 · "+MatchFormat.label(MatchFormat.version_of(result))
			var timeline: Array=[]
			for r in rounds:
				var winner := 0 if str(r.get("winner",""))=="YOU" else 1
				var record_side := str(r.get("side",""))
				var row_ct := record_side=="CT" if record_side in ["CT","T"] else MatchFormat.ct_side(ui.live_world.match_starts_ct(selected),int(r["number"])-1,MatchFormat.version_of(result))
				var winner_ct := row_ct==(winner==0)
				timeline.append({"number":int(r["number"]),"winner":winner,"winner_ct":winner_ct,"our_score":int(r["our_score"]),"enemy_score":int(r["enemy_score"])})
			data["rounds"]=timeline
			if view is BroadcastView:
				_broadcast_data(ui, view, lobby, result, data)
			for side in range(2):
				var lead := TeamName.leader(lobby.get("ours" if side==0 else "theirs",[]))
				data["leader_a" if side==0 else "leader_b"]={"avatar":Art.account_avatar(ui.career,str(lead.get("id","")))} if not lead.is_empty() else {}
			view.selected_round=int(inspected.get("number",0)) if pinned else 0
			view.following=not pinned
			view.callbacks["round"]=func(number: int):
				ui.set_meta("live_inspected_match",str(selected["id"]))
				ui.set_meta("live_inspected_round",number)
				if number>0: ui.set_meta("LiveDetailView",1)
				elif ui.get_meta("LiveDetailView",0)==1: ui.set_meta("LiveDetailView",0)
				redraw_details(ui,null,selected)
			view.notice_builder=Callable(ui,"_add_match_friend_notice")
			view.roster_builder=func(parent: Control,side: int): roster(ui,parent,lobby,result,side,ct)
			view.round_builder=func(parent: Control): build_round_details(ui,parent,selected,result,inspected)
			view.contacts_builder=func(parent: Control): build_contacts(ui,parent,result)
			view.chat_builder=func(parent: Control): MatchChatUI.build(ui,parent,result,not bool(selected.get("finished",false)),true)
			view.graph_builder=func(parent: Control):
				var chart_panel := live_panel(ui,parent,"ГРАФИК МАТЧА")
				compact_panel(chart_panel)
				if parent is HBoxContainer:
					var frame := chart_panel.get_parent().get_parent() as Control
					frame.custom_minimum_size.x=295
					frame.size_flags_stretch_ratio=0.65
				analytics(ui,chart_panel,parent,selected,rounds,inspected,ct)

	if is_instance_valid(view.detail_box): view.detail_box.set_meta("live_round_revision",Cards.revision(selected))

# Only the selected room reaches this path. Never expose the private roster or
# team chat to the canvas. Resolve subscriptions against the frozen match ID.
static func _broadcast_data(ui, view: BroadcastView, lobby: Dictionary, result: Dictionary, data: Dictionary) -> void:
	var recorded: Array = result.get("rounds", [])
	data["half"] = MatchFormat.half(MatchFormat.version_of(result))
	data["round_count"] = recorded.size()
	for i in recorded.size():
		if recorded[i].has("team_budgets"):
			data["rounds"][i]["team_budgets"] = recorded[i]["team_budgets"]
	data["chat"] = []
	for message in MatchChatUI.Chat.visible(result, true):
		var sender := str(message.get("speaker_id", ""))
		if sender != "you" and (MatchChatUI.Rules.is_muted(ui.career, sender) or MatchChatUI.Rules.is_blocked(ui.career, sender)):
			continue
		var number := int(message.get("round", 0))
		var at := "Раунд %d" % number if number > 0 else "Разминка"
		data["chat"].append([at, "%s: %s" % [message.get("name", ""), message.get("ru", "")]])
	var board: Array = result.get("scoreboard", [])
	var parties := MatchParties.index({"lobby": lobby}, board, true)
	var followed: Array = ui.live_world.state(ui.career)["following"]
	data["players_a"] = []
	data["players_b"] = []
	for row_data in board:
		var id := str(row_data.get("id",""))
		var side := int(row_data.get("team",-1))
		if side not in [0,1] or id.is_empty():
			continue
		var party: Dictionary = parties.get(id,{})
		var elo := int(row_data.get("elo_before", Badge.snapshot(lobby,id).get("elo",0)))
		var rounds := int(row_data.get("rounds",0))
		var role := RoleDisplay.recorded(row_data)
		var uid: String = ui.live_world.match_follow_uid(lobby,id)
		var subscribed := not uid.is_empty() and uid in followed
		var can_follow: bool = not uid.is_empty() and not ui.match_busy and not ui.activity_busy and (subscribed or followed.size() < 40)
		var tip := "Перестать следить за аккаунтом" if subscribed else "Следить за аккаунтом"
		if uid.is_empty(): tip = "Нет подтверждённого ID аккаунта"
		elif not subscribed and followed.size() >= 40: tip = "В избранном уже 40 аккаунтов"
		var info := PackedStringArray([str(row_data.get("name","")),RoleDisplay.hint(role,true)])
		var meta := "%d ELO" % elo if elo > 0 else "—"
		# Never reveal an operator behind an alias or an old account slot.
		if id == "you" or (not id.begins_with("npc_alt_") and not uid.is_empty() and uid == ui.live_world.current_follow_uid(ui.career,id)):
			var person := World.profile(ui.career,id)
			if id == "you" or (not bool(person.get("is_alias",false)) and load("res://scripts/link_faceit_connections.gd").visible(ui.career,person)):
				meta = Age.append_caption(meta, person, int(ui.career.get("day",1)), ui.ui_language)
		info.append(meta)
		if int(party.get("number",0)) > 0: info.append(MatchParties.tooltip(party,true))
		var warning := RankedGrief.label(row_data,true)
		if not warning.is_empty(): info.append(RankedGrief.tooltip(row_data,true))
		var club := ClubBadge.recorded(row_data,lobby)
		var p := {
			"id":id, "name":str(row_data.get("name","")), "avatar":Art.account_avatar(ui.career,id),
			"role":role, "elo":elo, "hint":"\n".join(info), "warning":warning,
			"party":int(party.get("number",0)), "party_color":party.get("color",PANEL_LINE),
			"club":club, "club_badge":Art.logo(club) if not club.is_empty() else null,
			"club_title":ClubBadge.title(club)+" · На момент матча" if not club.is_empty() else "",
			"club_allowed": not (view.external_busy or ui.room_open or ui.role_selecting or ui.dm_waiting),
			"subscribed":subscribed, "can_follow":can_follow, "follow_hint":tip,
			"kda":"%d/%d/%d" % [row_data.get("kills",0),row_data.get("deaths",0),row_data.get("assists",0)],
			"adr":"%.0f" % (float(row_data.get("damage",0))/rounds) if rounds > 0 else "—",
			"rating":float(row_data.get("rating",0)) if rounds > 0 else -1.0,
		}
		data["players_a" if side==0 else "players_b"].append(p)
	view.callbacks["star"] = Callable(ui,"_toggle_live_follow").bind(lobby)
	view.callbacks["club"] = Callable(ui,"_open_club_page")


static func set_chart_mode(ui,details: Control,g: Dictionary,mode: String) -> void:
	if str(ui.get_meta("live_chart_mode","SCORE"))==mode: return
	ui.set_meta("live_chart_mode",mode)
	redraw_details(ui,details,g)


static func analytics(ui,parent: Control,details: Control,g: Dictionary,rounds: Array,inspected: Dictionary,our_ct: bool=false) -> void:
	var mode := str(ui.get_meta("live_chart_mode","SCORE"))
	if mode not in ["SCORE","CASH"]: mode="SCORE"
	var tabs := row(parent,5)
	var score_tab := action(ui,tabs,loc(ui,"Счёт","Score"),set_chart_mode.bind(ui,details,g,"SCORE"),mode=="SCORE")
	score_tab.name="LiveChartScore"
	var cash_tab := action(ui,tabs,loc(ui,"Экономика","Economy"),set_chart_mode.bind(ui,details,g,"CASH"),mode=="CASH")
	cash_tab.name="LiveChartCash"
	var chart := RoundChart.new()
	chart.name="LiveRoundChart"
	chart.configure(rounds,mode,int(inspected.get("number",0)),ui.ui_language=="ru",our_ct)
	chart.round_selected.connect(func(number: int): inspect_round(ui,details,g,number))
	parent.add_child(chart)
	var key := flow(parent)
	var lobby: Dictionary=g["lobby"]
	chip(ui,key,TeamName.nickname(lobby.get("ours",[]))+" · "+("CT" if our_ct else "T"),Cards.side_tint(our_ct,0))
	chip(ui,key,TeamName.nickname(lobby.get("theirs",[]))+" · "+("T" if our_ct else "CT"),Cards.side_tint(our_ct,1))
	var note := loc(ui,"Деньги перед закупкой · нажми на график","Cash before buy · click chart") if mode=="CASH" else loc(ui,"Счёт по раундам · нажми на график","Score by round · click chart")
	text(ui,parent,note,11,MUTED)


static func build_round_details(ui,parent: Control,g: Dictionary,result: Dictionary,inspected: Dictionary) -> void:
	var lobby: Dictionary=g["lobby"]
	var rounds: Array=result.get("rounds",[])
	var round_layout := row(parent,8,ui.page_scroll.size.x>=1180.0)
	var round_panel := live_panel(ui,round_layout,loc(ui,"РАЗБОР РАУНДА","ROUND DETAILS"))
	compact_panel(round_panel)
	if not inspected.is_empty():
		var last := inspected
		var round_title := text(ui,round_panel,loc(ui,"Раунд %d · %s","Round %d · %s")%[int(last["number"]),UI.event_text(str(last.get("note","")),ui.ui_language)],15,WHITE,true)
		round_title.name="LiveInspectedRoundTitle"
		text(ui,round_panel,loc(ui,"Счёт после раунда: %d : %d","Score after round: %d : %d")%[int(last["our_score"]),int(last["enemy_score"])],13,WHITE,true)
		var round_side := str(last.get("side",""))
		var site := str(last.get("site",""))
		if round_side in ["CT","T"]:
			var round_our_ct := round_side=="CT"
			text(ui,round_panel,loc(ui,"Стороны: %s / %s","Sides: %s / %s")%[round_side,"T" if round_our_ct else "CT"],12,Cards.side_tint(round_our_ct,0))
		if site in ["A","B"]:
			text(ui,round_panel,loc(ui,"Цель атаки: %s","Attack target: %s")%site,12,MUTED)
		var alive: Array=last.get("alive_counts",[])
		if alive.size()==2:
			text(ui,round_panel,loc(ui,"Выжили: %d / %d","Survivors: %d / %d")%[int(alive[0]),int(alive[1])],12,MUTED)
		var budgets: Array=last.get("team_budgets",[])
		if budgets.size()==2:
			text(ui,round_panel,loc(ui,"Деньги до закупки: $%d / $%d","Cash before buy: $%d / $%d")%[int(budgets[0].get("cash",0)),int(budgets[1].get("cash",0))],12,MUTED)
		for i in range(rounds.size()-1,maxi(-1,rounds.size()-5),-1):
			var r: Dictionary=rounds[i]
			var recorded_side:=str(r.get("side",""))
			var winner_tint:=Cards.side_tint(recorded_side=="CT",0 if r["winner"]=="YOU" else 1) if recorded_side in ["CT","T"] else MUTED
			text(ui,round_panel,"R%02d   %d:%d   %s"%[int(r["number"]),int(r["our_score"]),int(r["enemy_score"]),UI.event_text(str(r.get("note","")),ui.ui_language)],12,winner_tint)
	else: text(ui,round_panel,loc(ui,"События появятся после первого раунда.","Events appear after the first round."),12,MUTED)
	var image := TextureRect.new()
	image.texture=Art.map_art(str(lobby["map"]))
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.custom_minimum_size.y=104
	image.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	round_panel.add_child(image)
	text(ui,round_panel,loc(ui,"Иллюстрация карты · %s","Map illustration · %s")%str(lobby["map"]),11,MUTED)
	var events_parent: Control=round_layout
	var events := live_panel(ui,events_parent,loc(ui,"СОБЫТИЯ РАУНДА %d","ROUND %d EVENTS")%int(inspected.get("number",0)) if not inspected.is_empty() else loc(ui,"СОБЫТИЯ РАУНДА","ROUND EVENTS"))
	if not inspected.is_empty():
		var log: Array=inspected.get("events",[])
		for e in log.slice(maxi(0,log.size()-8)):
			text(ui,events,UI.event_text(str(e.get("text","")),ui.ui_language),12,MUTED)
	else: text(ui,events,loc(ui,"Ожидание первого раунда","Waiting for first round"),12,MUTED)


static func build_contacts(ui,parent: Control,result: Dictionary) -> void:
	var contacts := live_panel(ui,parent,"ИГРОКИ МАТЧА")
	var contact_list := flow(contacts)
	contact_list.name="LiveContactActions"
	contact_list.visible=bool(ui.get_meta("live_contacts_open",true))
	var open_contacts := action(ui,contacts,loc(ui,"Действия с игроками ▾","Player actions ▾"),func():
		contact_list.visible=not contact_list.visible
		ui.set_meta("live_contacts_open",contact_list.visible))
	open_contacts.name="LivePlayerActionsToggle"
	contacts.move_child(open_contacts,0)
	for p in result["scoreboard"]:
		var player := row(contact_list,1,false)
		player.custom_minimum_size.x=180
		var player_name: Button=ui._profile_button(str(p["id"]),str(p["name"]),28,120,"FACEIT")
		player_name.clip_text=true
		player.add_child(player_name)
		var stats := text(ui,player,"%d / %d / %d  ·  RTG %s"%[int(p.get("kills",0)),int(p.get("deaths",0)),int(p.get("assists",0)),"%.2f"%float(p.get("rating",0)) if int(p.get("rounds",0))>0 else "—"],12,MUTED)
		stats.autowrap_mode=TextServer.AUTOWRAP_OFF
		ui._add_match_friend_action(player,str(p["id"]))
		var friend_button := player.find_child("MatchFriend_*",false,false) as Button
		if friend_button!=null: UI.fit_flow_button(friend_button)


static func roster(ui,parent: Control,lobby: Dictionary,result: Dictionary,side: int,our_ct: bool) -> void:
	var tint := Cards.side_tint(our_ct,side)
	var card := live_panel(ui,parent,"",tint)
	compact_panel(card)
	card.name="LiveRoster%d"%side
	card.add_theme_constant_override("separation",5)
	var heading := row(card,8)
	var team_name := text(ui,heading,TeamName.label(lobby.get("ours" if side==0 else "theirs",[])),17,tint,true)
	team_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	team_name.autowrap_mode=TextServer.AUTOWRAP_OFF
	team_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var team_is_ct := our_ct if side==0 else not our_ct
	var side_caption := loc(ui,"CT · ЗАЩИТА","CT · DEFENSE") if team_is_ct else loc(ui,"T · АТАКА","T · ATTACK")
	var side_label := text(ui,heading,side_caption,10,tint,true)
	side_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var header_frame := MarginContainer.new()
	for edge in ["left","right"]: header_frame.add_theme_constant_override("margin_"+edge,5)
	card.add_child(header_frame)
	var headings := row(header_frame,6)
	var player_heading := text(ui,headings,loc(ui,"ИГРОК / ELO","PLAYER / ELO"),11,MUTED)
	player_heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	player_heading.autowrap_mode=TextServer.AUTOWRAP_OFF
	fixed(ui,headings,"K/D/A",68,12,MUTED)
	fixed(ui,headings,"ADR",42,12,MUTED)
	fixed(ui,headings,"RTG",48,12,MUTED)
	fixed(ui,headings,"★",26,11,MUTED)
	var party_info:=MatchParties.index({"lobby":lobby},result["scoreboard"],ui.ui_language=="ru")
	var players: Array=[]
	for p in result["scoreboard"]:
		if int(p["team"])==side: players.append(p)
	players.sort_custom(func(a: Dictionary,b: Dictionary): return int(a["kills"])>int(b["kills"]) if int(a["kills"])!=int(b["kills"]) else int(a["deaths"])<int(b["deaths"]))
	for p in players:
		var id := str(p["id"])
		var snap := Badge.snapshot(lobby,id)
		var elo := int(p.get("elo_before",snap.get("elo",0)))
		var player_frame := PanelContainer.new()
		player_frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var party: Dictionary=party_info.get(id,{})
		var grouped := int(party.get("number",0))>0
		var party_tint: Color=party.get("color",PANEL_LINE) if grouped else PANEL_LINE
		var player_skin := Cards.surface(ROW_BG if players.find(p)%2==0 else ROW_ALT,Color("#292b2e"),3)
		player_skin.set_meta("lobby_surface",true)
		if grouped:
			player_skin.border_color=DARK.lerp(party_tint,0.55)
			player_skin.border_width_left=3
		player_skin.set_content_margin_all(5)
		player_frame.add_theme_stylebox_override("panel",player_skin)
		card.add_child(player_frame)
		var entry := row(player_frame,6)
		entry.custom_minimum_size.y=36
		var identity_group := row(entry,6)
		identity_group.custom_minimum_size.x=124
		if elo>0:
			identity_group.add_child(Badge.make(elo,ui.ui_language=="ru",22))
		else:
			var badge_space := Control.new()
			badge_space.custom_minimum_size.x=22
			identity_group.add_child(badge_space)
		var identity := row(identity_group,1,false)
		var mark:=RankedGrief.label(p,ui.ui_language=="ru")
		var nick: Button=ui._profile_button(id,("⚠ " if not mark.is_empty() else "")+str(p["name"]),28,72)
		if not mark.is_empty():
			nick.add_theme_color_override("font_color",RED)
			nick.tooltip_text=RankedGrief.tooltip(p,ui.ui_language=="ru")
		MatchParties.decorate(nick,party,ui.ui_language=="ru")
		if grouped and mark.is_empty(): nick.add_theme_color_override("font_color",WHITE)
		if not mark.is_empty(): nick.add_theme_color_override("font_color",RED)
		nick.custom_minimum_size.y=28
		nick.add_theme_font_size_override("font_size",14)
		nick.clip_text=true
		nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		nick.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		nick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		identity.add_child(nick)
		ClubBadge.attach_recorded(ui,nick,p,lobby)
		var person := World.profile(ui.career,id)
		var meta := ("%d ELO"%elo) if elo>0 else "—"
		# LIVE is a public account surface. Never show an operator's age
		# for an alias or an undisclosed primary account.
		var same_account: bool=not ui.live_world.match_follow_uid(lobby,id).is_empty() and ui.live_world.match_follow_uid(lobby,id)==ui.live_world.current_follow_uid(ui.career,id)
		if id=="you" or (same_account and not id.begins_with("npc_alt_") and not bool(person.get("is_alias",false)) and load("res://scripts/link_faceit_connections.gd").visible(ui.career,person)):
			meta=Age.append_caption(meta,person,int(ui.career.get("day",1)),ui.ui_language)
		var role := RoleDisplay.recorded(p)
		var secondary := flow(identity)
		secondary.add_theme_constant_override("h_separation",5)
		if grouped:
			var party_label := chip(ui,secondary,"P%d"%int(party["number"]),party_tint)
			party_label.tooltip_text=MatchParties.tooltip(party,ui.ui_language=="ru")
			(party_label.get_parent() as Control).tooltip_text=party_label.tooltip_text
		var role_label := text(ui,secondary,role,11,RoleDisplay.ink(role),true)
		role_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		role_label.tooltip_text=RoleDisplay.hint(role,ui.ui_language=="ru")
		var sub := text(ui,identity,meta,11,MUTED)
		sub.autowrap_mode=TextServer.AUTOWRAP_OFF
		sub.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if not mark.is_empty():
			var warning:=text(ui,identity,mark,10,RED,true)
			warning.name="LiveConfirmedGrief"
			warning.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			warning.tooltip_text=RankedGrief.tooltip(p,ui.ui_language=="ru")
			warning.mouse_filter=Control.MOUSE_FILTER_PASS
		fixed(ui,entry,"%d/%d/%d"%[int(p["kills"]),int(p["deaths"]),int(p["assists"])],68,15)
		fixed(ui,entry,"%.0f"%(float(p.get("damage",0))/float(p["rounds"])) if int(p.get("rounds",0))>0 else "—",42,15)
		var rating := float(p["rating"])
		fixed(ui,entry,"%.2f"%rating if int(p.get("rounds",0))>0 else "—",48,15,MUTED if int(p.get("rounds",0))==0 else (GREEN if rating>=1.0 else RED))
		var follow_uid: String=ui.live_world.match_follow_uid(lobby,id)
		var followed: bool=ui.live_world.is_following(ui.career,id,lobby)
		var follow := action(ui,entry,"★" if followed else "☆",Callable(ui,"_toggle_live_follow").bind(id,lobby),false)
		follow.name="LiveFollow_"+id
		follow.custom_minimum_size=Vector2(26,28)
		# Do not let a larger star glyph shift the statistic columns.
		follow.add_theme_font_size_override("font_size",13)
		for state in ["normal","hover","pressed"]:
			var style := follow.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			if style!=null:
				style.set_content_margin_all(3)
				style.set_meta("lobby_surface",true)
				follow.add_theme_stylebox_override(state,style)
		follow.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if followed: follow.add_theme_color_override("font_color",Color("#f6cf73"))
		follow.tooltip_text=loc(ui,"Перестать следить за аккаунтом","Unfollow account") if followed else loc(ui,"Следить за аккаунтом","Follow account")
		follow.disabled=follow_uid.is_empty() or ui.match_busy or ui.activity_busy or (not followed and ui.live_world.state(ui.career)["following"].size()>=40)
		if follow_uid.is_empty(): follow.tooltip_text=loc(ui,"В старом матче нет подтверждённого ID аккаунта","Legacy match has no verified account ID")
