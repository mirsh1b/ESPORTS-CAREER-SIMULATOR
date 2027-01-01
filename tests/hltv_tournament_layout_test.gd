extends SceneTree
# Isolated controls and real route callbacks. No save manager or game loop.
const Desk=preload("res://scripts/tournament_ui.gd")
const View=preload("res://scripts/hltv_tournament_studio.gd")
const Design=preload("res://scripts/cyber_design.gd")

class Host:
	extends Control
	var active_page:="TOURNAMENTS"
	var ui_language:="ru"
	var preferences_path:="user://layout_%d"%Time.get_ticks_usec()
	var career:={"day":33,"pro_career":{"contract":{},"amateur":{"name":"Север","roster":[]}}}
	var match_busy:=false
	var activity_busy:=false
	var planner_running:=false
	var role_selecting:=false
	var room_open:=false
	var dm_waiting:=false
	var page_scroll:=ScrollContainer.new()
	var page_container:=VBoxContainer.new()
	var destination:=""
	func _label(value: String,_size: int,_color: Color,_bold: bool) -> Label:
		var label:=Label.new()
		label.text=value
		return label
	func _button(value: String,cb: Callable,_primary: bool) -> Button:
		var b:=Button.new()
		b.text=value
		b.pressed.connect(cb)
		return b
	func _show_page(value): destination=value
	func _open_club_page(value): destination=value
	func _open_career_page(value): destination=value
	func _set_social_tab(value): destination=value
	func _tournament_day(): push_error("Unexpected day advancement")

var host:=Host.new()
var checks:=0
var okay:=true

func _initialize():
	_run.call_deferred()

func _require(condition: bool,reason: String):
	checks+=1
	if not condition:
		okay=false
		push_error(reason)

func _node(key: String) -> Control:
	return host.find_child(key.validate_node_name(),true,false) as Control

func _click(key: String):
	var button:=_node(key) as Button
	var found:=is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled
	_require(found,key)
	if found: button.pressed.emit()

func _layout(label: String):
	for i in 6: await process_frame
	var page:=host.page_container
	_require(page.size.x<=host.page_scroll.size.x,label+" width "+str(page.size))
	for child in page.find_children("*","Button",true,false):
		if not child.is_visible_in_tree() or not (child.name.begins_with("Game_") or child.name.begins_with("Select_")): continue
		var content: Control=child.get_child(0)
		_require(child.size.x>=content.size.x and child.size.y>=content.size.y,label+" "+child.name+" "+str(content.size)+" / "+str(child.size))
	print("HLTV ",label," size=",page.size," min=",page.get_combined_minimum_size().x)

func _run():
	root.add_child(host)
	host.add_child(preload("res://scripts/ui_text_readability.gd").new())
	host.theme=Design.page_theme(host.active_page)
	host.add_child(host.page_scroll)
	host.page_scroll.add_child(host.page_container)
	host.page_container.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	host.page_scroll.size=Vector2(1940,930)
	var event:={"id":"preview","tier":"T1","name":"Premier Cup","start":30,"edition":7,"prize":120000,"teams":["NVP","AUR","VRS001","VRS005","VRS006","VRX","VRS008","VRS007"],"matches":[],"table":{},"finished":false,"days":[30,31,33],"end":33,"format":"PLAYOFF_8"}
	var previous:={"name":"Тестовый кубок с очень длинным названием","start":31,"final_offset":1,"final_bo":3,"champion":0,"teams":[{"name":"Север"},{"name":"Lime"},{"name":"Nord"},{"name":"East"}],"finalists":[0,3],"results":[{"round":0,"a":0,"b":1,"score":"13:9","kind":"PLAYED","maps":[{"map":"NUKE","score":"13:9","scoreboard":[{"team":0,"name":"Alpha"},{"team":1,"name":"Bravo"}]}]}]}
	var amateur:={"event":{},"archive":[previous]}
	event.invite_ranks={"NVP":1,"AUR":2,"VRS001":3,"VRS005":4}
	event.direct=event.invite_ranks.keys()
	event.qualifier_day=29
	var s:={"player_titles":2,"player_prize":850,"next_start":38,"last_day":32,"events":[event],"archive":[]}
	var outlook:={"tournaments":{"pro_calendar":{"version":1,"first_anchor":45},"next_start":45,"events":[]}}
	s["ui_cup_calendar"]=Desk.Cups.calendar_preview(outlook,6)
	var gsl:=Desk.Cups.Schedule.circuit_draft(129,9,"T1")
	s.ui_cup_calendar.append(gsl)
	var before:=s.duplicate(true)
	host.career["link_channels"]={"registered":true}
	host.career["tournaments"]=s
	host.set_meta("hltv_tours_mode",1)
	Desk.hub(host,s,amateur)
	var studio:=_node("TournamentStudio") as View
	if not is_instance_valid(studio) or not is_instance_valid(_node("TournamentSearch")):
		push_error("Missing studio")
		quit(1)
		return
	var future:=studio.events.filter(func(e): return e.tier=="AM" and e.origin=="preview")
	_require(future.size()==3,"Three mix events")
	var target: Dictionary=future.back()
	for width in [1940,1220,960]:
		root.size=Vector2i(2560,1440) if width==1940 else (Vector2i(1920,1080) if width==1220 else Vector2i(1280,720))
		host.page_scroll.size.x=width
		_click("TournamentMode1")
		await _layout("catalog")
		var rows:=_node("TournamentCatalogList")
		var detail:=_node("TournamentSelection")
		_require((detail.position.x>rows.position.x)==(width>=1300),"Catalog layout")
		_click("TournamentCatalogMore")
		_click("CatalogPrevious")
		var tier:=_node("TierFilter") as OptionButton
		tier.item_selected.emit(1)
		_require(_node("Select_T1:7:30")==null,"Only mix events")
		tier.item_selected.emit(0)
		var search:=_node("TournamentSearch") as LineEdit
		search.text_changed.emit("нет совпадений")
		_click("ResetFilters")
		_click("Filter_done")
		_click("Select_OPEN:0:31")
		_click("OpenBracket")
		_click("Game_OPEN:0:31-open-0")
		await _layout("mix bracket")
		_click("StudioMap_OPEN:0:31-open-0_0")
		var stats:=host.get_node_or_null("OpenCircuitScore") as Window
		_require(is_instance_valid(stats) and stats.visible,"Open map scoreboard")
		if is_instance_valid(stats): stats.close_requested.emit()
		_click("BracketResults")
		await _layout("archived match")
		_click("StudioOpenArchiveBack")
		_click("TournamentMode1")
		_click("Filter_all")
		_click("Select_"+target.id)
		await _layout("selected mix")
		_click("CatalogLink")
		_require(host.has_meta("LinkGroupRoom") and host.destination=="GROUPS","Mix chat route")
		_click("CatalogRegistration")
		_require(host.destination=="CAREER" and host.get_meta("contracts_amateur_section","")=="CUP","Registration route")
		host.match_busy=true
		_click("OpenSchedule")
		_require(int(host.get_meta("TournamentWorkspace",0))==0,"Busy navigation guard")
		host.match_busy=false
		_click("OpenSchedule")
		await _layout("mix schedule")
		_require(host.get_meta("tournament_event_key","")==target.id and _node("OpenCircuitEventDesk")!=null,"Exact mix date")
		_click("TournamentStage_4")
		_require(host.get_meta("tournament_stage",-1)==3,"Final day")
		_click("TournamentMode1")
		_click("Select_T1:7:30")
		await _layout("selected pro")
		_click("OpenBracket")
		await _layout("playoff")
		var tiles:=_node("TournamentRounds").find_children("Game_*","Button",true,false)
		_require(tiles.size()==7,"Full playoff")
		if not tiles.is_empty():
			_click(tiles[0].name)
			_require(_node("BracketDetail")!=null,"Selected match")
		var picker:=_node("TournamentBracketArchivePicker") as OptionButton
		_require(is_instance_valid(picker),"Event picker")
		if is_instance_valid(picker):
			var gsl_index:=studio.events.find_custom(func(e): return e.source==gsl)
			_require(gsl_index>=0,"GSL preview")
			picker.item_selected.emit(gsl_index+1)
			await _layout("GSL groups")
			var groups:=_node("TournamentGroups") as GridContainer
			_require(is_instance_valid(groups),"GSL grid")
			if is_instance_valid(groups):
				_require(groups.columns==(4 if width==1940 else 2),"Responsive GSL columns")
				var cards:=groups.find_children("Game_*","Button",true,false)
				_require(cards.size()==20,"All group matches")
				var gap:=groups.get_theme_constant("h_separation")
				var expected:=floorf((groups.size.x+gap)/groups.columns)-gap
				print("GSL columns=",groups.columns," grid=",groups.size.x," card=",groups.get_child(0).size.x)
				for card in cards:
					_require(absf(card.size.x-expected)<=1,"Group card width %s / %s"%[card.size.x,expected])
			picker=_node("TournamentBracketArchivePicker") as OptionButton
			picker.item_selected.emit(studio.events.find(target)+1)
			_require(studio.current_id==target.id,"Bracket selection")
			_click("StudioBracketEdition_T1:7:30")
		_click("BracketSchedule")
		await _layout("pro schedule")
		_require(_node("Playoff8Bracket")!=null,"Playoff schedule")
		_click("TournamentMode2")
		await _layout("feature")
		_click("FeatureBracket")
		_require(_node("Playoff8Bracket")!=null,"Feature schedule")
		_click("TournamentMode3")
		_require(_node("TournamentMonth").columns==7,"Monday to Sunday")
		_click("TournamentMonthNext")
		_require(studio.selected_day==63,"February starts on day 63")
		_click("TournamentDate_73")
		_require(_node("DateMatch_pro-cup/v1/73/t3/qf/1")!=null,"Future playoff in next month")
		_click("TournamentToday")
		_click("TournamentDate_35")
		await _layout("calendar")
		_require(studio.selected_day==35,"Calendar selection")
		var calendar_match:=host.find_child("DateMatch_*",true,false) as Button
		_require(is_instance_valid(calendar_match),"Match on selected day")
		if is_instance_valid(calendar_match):
			_click(calendar_match.name)
			_require(_node("OpenCircuitEventDesk")!=null,"Calendar to schedule")
		_click("TournamentMode5")
		_click("TournamentDivision_AM")
		await _layout("divisions")
		if width==1940: _require(host.page_container.size.y<=930,"Divisions fit above the fold")
		_require(_node("DivisionEditions")!=null,"Division has a draw picker")
		_click("TierSchedule")
		_require(_node("OpenCircuitEventDesk")!=null,"Division schedule")
		_click("TournamentPage2")
		await _layout("results")
		_click("TournamentTier_2_1")
		_require(_node("TournamentArchiveRows")!=null,"Archive")
	_require(s==before and int(host.career.day)==33,"No tournament changes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Desk._studio_config(host)))
	print("HLTV_LAYOUT ", "PASS" if okay else "FAIL", " checks=",checks)
	quit(0 if okay else 1)
