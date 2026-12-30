extends SceneTree

const Profiles=preload("res://scripts/profile_layout.gd")
const Chronicle=preload("res://scripts/npc_career_history_ui.gd")
const Live=preload("res://scripts/pro_live_match_ui.gd")
const MarketUI=preload("res://scripts/club_market_ui.gd")
const News=preload("res://scripts/personal_news.gd")
const Attributes=preload("res://scripts/player_attributes.gd")
const Rules=preload("res://scripts/faceit_rules.gd")

# Real UI components with a minimal host. No menu, save, game clock or simulation.
class Host extends Control:
	var ui_language: String="ru"
	var match_busy: bool=false
	var activity_busy: bool=false
	var planner_running: bool=false
	var role_selecting: bool=false
	var room_open: bool=false
	var dm_waiting: bool=false
	var career: Dictionary={"day":30,"pro_career":{"contract":{}},"faceit_players":[],
		"faceit_scouting_v1":{"npc_poor":{"progress":100.0,"last_day":30}}}

	func _label(value: String,px: int,ink: Color,_strong: bool) -> Label:
		var item:=Label.new()
		item.text=value
		item.add_theme_font_size_override("font_size",px)
		item.add_theme_color_override("font_color",ink)
		return item

	func _make_style(fill: Color,border: Color,radius: int) -> StyleBoxFlat:
		var output:=StyleBoxFlat.new()
		output.bg_color=fill
		output.border_color=border
		output.set_corner_radius_all(radius)
		return output

	func _card(parent: Control,title: String,subtitle: String,_variant: int) -> VBoxContainer:
		var frame:=VBoxContainer.new()
		parent.add_child(frame)
		frame.add_child(_label(title+"  "+subtitle,14,Color.WHITE,false))
		return frame

	func _button(value: String,action: Callable,_primary: bool) -> Button:
		var button:=Button.new()
		button.text=value
		button.pressed.connect(action)
		return button

	func _profile_button(id: String,nickname: String,_px: int,_arg: int,_page: String="",_badge: bool=false,_context: Dictionary={}) -> Button:
		var button:=Button.new()
		button.text=nickname
		button.set_meta("profile_id",id)
		return button

	func _open_club_page(_tag: String) -> void:
		pass

func _initialize() -> void:
	call_deferred("_main")

func _require(assertion: bool,message: String) -> bool:
	if not assertion:
		printerr("FAIL public OVR UI: "+message)
		quit(1)
	return assertion

func _player(id: String,nick: String,elo: int,raw_ovr: float) -> Dictionary:
	return {"id":id,"name":nick,"elo":elo,"skill":raw_ovr,"matches":10,"career_life":{"club":"NVP"},
		"career_chronicle":{"samples":[5,elo-25,719,17,elo-10,783]}}

func _all_text(root_node: Node) -> String:
	var spans:=PackedStringArray()
	if root_node is Label: spans.append((root_node as Label).text)
	elif root_node is Button: spans.append((root_node as Button).text)
	if root_node is Control: spans.append((root_node as Control).tooltip_text)
	for node in root_node.get_children(): spans.append(_all_text(node))
	return "\n".join(spans)

func _main() -> void:
	var ui:=Host.new()
	root.add_child(ui)
	var box:=VBoxContainer.new()
	ui.add_child(box)
	var own:=_player("you","Owner",1600,81.0)
	var other:=_player("npc_poor","High hidden OVR",900,99.9)
	var visible_attrs:={}
	for part in Attributes.MECHANICS+Attributes.MENTAL: visible_attrs[part]=81.0
	var development: Dictionary={"attributes":visible_attrs}
	if not _require(Rules.scouting_progress(ui.career,"npc_poor")==100.0,"Fixture has exact full knowledge"): return
	Profiles._own_ovr(ui,box,other,development)
	if not _require(box.find_child("ProfileOwnOvr",true,false)==null,"Public hero cannot disclose exact OVR even at 100% knowledge"): return
	Profiles._own_ovr(ui,box,own,development)
	var own_label:=box.find_child("ProfileOwnOvr",true,false) as Label
	if not _require(is_instance_valid(own_label) and own_label.text=="81.0 OVR","Own profile keeps its OVR"): return
	var target:=_player("npc_view","Selected",1800,40.0)
	var higher:=_player("npc_a","A",3000,25.0)
	var tie:=_player("npc_b","B",3000,79.0)
	var peers:=[other,higher,tie,_player("npc_c","C",2250,38.0),_player("npc_d","D",2100,48.0),_player("npc_e","E",1200,92.0)]
	Profiles.compare(ui,box,target,peers,6)
	var compare:=box.find_child("ProfileComparison",true,false) as VBoxContainer
	if not _require(is_instance_valid(compare),"Comparison still reachable"): return
	var actual: Array=[]
	for row in compare.get_children():
		if row is HBoxContainer: actual.append(str(row.get_child(0).get_meta("profile_id","")))
	if not _require(actual==["npc_a","npc_b","npc_c","npc_d","npc_view"],"Teammate selection, rank and ties use public ELO, not hidden skill"): return
	if not _require("3000 ELO" in _all_text(compare) and "Публичный рейтинг аккаунта FACEIT" in _all_text(compare) and not "OVR" in _all_text(compare),"Comparison labels and tooltips expose only public ELO"): return

	var npc_chronicle_host:=VBoxContainer.new()
	var own_chronicle_host:=VBoxContainer.new()
	box.add_child(npc_chronicle_host)
	box.add_child(own_chronicle_host)
	var npc_history:=Chronicle.build(ui,npc_chronicle_host,other)
	var personal_history:=Chronicle.build(ui,own_chronicle_host,own)
	if not _require(npc_history["samples"][0].size()==2 and npc_chronicle_host.find_child("CareerEloGraph",true,false)!=null,"Public chronicle keeps ELO and discards OVR from the graph model"): return
	if not _require(npc_chronicle_host.find_child("CareerOvrGraph",true,false)==null and not "OVR" in _all_text(npc_chronicle_host),"No historical NPC OVR label, delta or tooltip"): return
	if not _require(personal_history["samples"][0].size()==3 and own_chronicle_host.find_child("CareerOvrGraph",true,false)!=null and "OVR" in _all_text(own_chronicle_host),"Own historical OVR is unchanged"): return

	var match_ui:=VBoxContainer.new()
	box.add_child(match_ui)
	ui.career["faceit_players"]=[other]
	var scoreboard: Array=[
		{"id":"npc_poor","name":"Other","role":"ENTRY","ovr":99,"kills":1},
		{"id":"you","name":"Owner","role":"SUPPORT","ovr":81,"kills":2}]
	Live._team_card(ui,match_ui,{"team_meta":{"0":{"tag":"NVP","name":"Spirit"}},"scoreboard":scoreboard,"rounds":[{}]}, {},0,"LIVE",{"clutches":[0,0]},true)
	var other_button:=match_ui.find_child("ProLivePlayer_npc_poor",true,false) as Button
	var own_button:=match_ui.find_child("ProLivePlayer_you",true,false) as Button
	if not _require(is_instance_valid(other_button) and is_instance_valid(own_button),"Live row links preserved"): return
	if not _require(other_button.is_greater_than(own_button) and scoreboard[0].id=="npc_poor","Live rows sort by kills without reordering match data"): return
	var other_row:=other_button.get_parent().get_parent()
	var badge:=other_row.find_child("FaceitLevelBadge",true,false)
	if not _require("900 ELO" in _all_text(other_row) and badge!=null and badge.get_meta("level")==Rules.level(900),"Live FACEIT level and ELO follow player"): return
	var board: Array=[]
	for kills in [1,4,0,3,1,0,0,0,1,2]: board.append({"kills":kills})
	board[4].damage=188
	if not _require(Live._team_order(board,0)==[1,3,4,0,2] and Live._team_order(board,1)==[9,8,5,6,7],"Both teams sort independently with damage breaking ties"): return
	var compact:=VBoxContainer.new()
	ui.add_child(compact)
	compact.size.x=713
	ui.career["elo"]=2450
	Live._team_card(ui,compact,{"scoreboard":scoreboard,"rounds":[{}],"mvp_index":0}, {},0,"FINAL",{"clutches":[0,1]},true,true)
	await process_frame
	await process_frame
	if not _require(compact.size.x<=713 and "2450 ELO" in _all_text(compact) and "900 ELO" in _all_text(compact),"Compact final card fits and shows both ratings"): return
	ui.career["faceit_players"]=[]
	if not _require("ЭНТРИ" in _all_text(other_button.get_parent().get_parent()) and not "OVR" in _all_text(other_button.get_parent().get_parent()),"Other live player retains role, not OVR/tooltip"): return
	if not _require("ПОДДЕРЖКА  ·  OVR 81" in _all_text(own_button.get_parent().get_parent()),"Own live rating intact"): return

	var other_low:=other.duplicate(true)
	other_low["skill"]=12.0
	var market_a:=MarketUI._roster_player_summary("npc_poor",other,22.0)
	var market_b:=MarketUI._roster_player_summary("npc_poor",other_low,22.0)
	var own_market:=MarketUI._roster_player_summary("you",own,22.0)
	if not _require(market_a==market_b and not market_a.has("ovr") and not str(market_a["tip"]).contains("рейтинг"),"Hidden market OVR leaks neither as text nor color/tooltip"): return
	if not _require(own_market.has("ovr"),"Own roster rating is available"): return
	var roster: Array=[{"id":"npc_poor","skill":99.0},{"id":"npc_a","skill":12.0},{"id":"npc_b","skill":1.0}]
	roster.sort_custom(MarketUI._roster_by_lineup.bind({"npc_b":true},{"npc_a":"A","npc_b":"B","npc_poor":"Z"}))
	if not _require(str(roster[0]["id"])=="npc_b" and str(roster[1]["id"])=="npc_a","Roster groups by starter membership and public name, not hidden skill"): return

	var npc_news:=VBoxContainer.new()
	var own_news:=VBoxContainer.new()
	box.add_child(npc_news)
	box.add_child(own_news)
	var data: Dictionary={"ovr":99.9,"elo":2422}
	News._preview_metrics(ui,npc_news,{"source":"NPC_POST","id":"npc_poor","data":data})
	News._preview_metrics(ui,own_news,{"source":"NPC_POST","id":"you","data":data})
	if not _require("2422" in _all_text(npc_news) and not "99.9" in _all_text(npc_news) and not "OVR" in _all_text(npc_news) and "OVR" in _all_text(own_news),"News keeps legitimate ELO and own OVR only"): return
	ui.queue_free()
	await process_frame
	print("PASS public OVR UI: own retained, full-scout public hero hidden, public ELO order, chronicle, live, market and news")
	quit()
