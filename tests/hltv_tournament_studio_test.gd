extends SceneTree
# Short isolated UI projection regression. No calendar advancement or matches.
const Clock = preload("res://scripts/career_calendar.gd")
const Data = preload("res://scripts/game_data.gd")
const Choice = preload("res://scripts/role_choice.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Schedule = preload("res://scripts/pro_cup_schedule.gd")
const Desk = preload("res://scripts/tournament_ui.gd")
const View = preload("res://scripts/hltv_tournament_studio.gd")
const Model = preload("res://scripts/hltv_tournament_studio_model.gd")

var checks := 0
var okay := true

func _initialize() -> void:
	call_deferred("_run")

func _require(result: bool, label: String) -> void:
	checks+=1
	if result: return
	okay=false
	push_error("TOURNAMENT STUDIO: "+label)

func _click(game: Control, name: String) -> void:
	var button:=game.find_child(name.validate_node_name(),true,false) as Button
	_require(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled,name)
	if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled: button.pressed.emit()

func _fixture(c: Dictionary) -> void:
	c.day=65
	Clock.state(c).minute=19*60+42
	var s:=Cups.state(c)
	s.edition=4
	s.next_start=67
	var event:=Schedule.draft(62,4,"T2")
	event.name="Masters Cup"
	event.start=62
	event.end=65
	event.qualifier_day=61
	event.days=[62,63,65]
	event.teams=["BB","FUT","NIP","EYE","SAW","M80","GL","GM"]
	event.status="PLAYOFF"
	var n := 0
	for slot in Cups.playoff_slots(event):
		n+=1
		if slot.stage!="QF": continue
		var m: Dictionary=slot.duplicate()
		m.a_maps=1
		m.b_maps=0
		m.winner=slot.a
		m.maps=[{"map":"NUKE" if n==3 else "MIRAGE","a":13,"b":9}]
		event.matches.append(m)
	var slots:=Cups.playoff_slots(event)
	for i in [4,5]:
		var m: Dictionary=slots[i].duplicate()
		m.a_maps=1
		m.b_maps=0
		m.winner=m.a
		m.maps=[{"map":"ANCIENT","a":13,"b":9}]
		event.matches.append(m)
	var final: Dictionary=Cups.playoff_slots(event).back()
	s.pending_series=[{"a":final.a,"b":final.b,"slot_id":final.id,"edition":4,"tier":"T2","day":65,"wins_a":1,"wins_b":1,"maps":[{"map":"MIRAGE","a":13,"b":10},{"map":"ANCIENT","a":10,"b":13}],"result":{"unpublished":100}}]
	var future:=Schedule.draft(66,4,"T1")
	future.name="Premier Cup"
	future.start=66
	future.end=69
	future.qualifier_day=65
	future.days=[66,67,69]
	future.status="SCHEDULED"
	future.teams=["FURIA","VIT","SPIRIT","NAVI","MOUZ","FAZE","G2","LEG"]
	var preview:=Schedule.draft(72,5,"T3")
	preview.name="Challenger Cup"
	preview.start=72
	preview.end=75
	preview.qualifier_day=71
	preview.days=[72,73,75]
	preview.status="SCHEDULED"
	s.events=[event,future,preview]
	var archive:=Schedule.draft(59,4,"T3")
	archive.name="Challenger Cup"
	archive.start=59
	archive.end=62
	archive.qualifier_day=58
	archive.days=[59,60,62]
	archive.status="FINISHED"
	archive.finished=true
	archive.teams=["MONTE","B8","HOTU","ENCE","FUT","SAW","M80","GL"]
	archive.champion="MONTE"
	archive.mvp={"name":"noway","rating":1.74}
	s.archive=[archive,{"id":"legacy/2","tier":"T1","name":"Premier Cup","edition":3,"start":50,"teams":["NAVI","SPIRIT","G2"],"matches":[{"a":"NAVI","b":"SPIRIT","day":53,"a_maps":2,"b_maps":1,"winner":"NAVI","final":true,"maps":[{"map":"NUKE","a":13,"b":9}]}],"champion":"NAVI","prize":120000,"finished":true}]
	c.tournaments=s

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	var output:=""
	var wanted:=Vector2i(1280,720) if "--720" in args else Vector2i(1920,1080)
	for arg in args:
		if arg.begins_with("--capture-dir="): output=arg.trim_prefix("--capture-dir=")
	var saves:=root.get_node("SaveManager")
	var path:="user://tournament_studio_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var career:=Data.fresh_career()
	Choice.choose(career,"RIFLER")
	career["player_name"]="TournamentQA"
	career["day"]=7
	Clock.state(career)["minute"]=600
	_require(saves.call("save_career",career),"synthetic save")
	var scene:=load("res://scenes/main.tscn") as PackedScene
	var game:=scene.instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.mode=Window.MODE_WINDOWED
	root.size=wanted
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+75000
	while not bool(game.get("startup_complete")) and not bool(game.get("startup_finished")) and Time.get_ticks_msec()<deadline:
		await process_frame
	if not bool(game.get("startup_complete")):
		push_error("Synthetic career did not boot: "+str(game.get("startup_stage")))
		quit(1)
		return
	game.set("clock_running",false)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED
	root.size=wanted
	_fixture(game.get("career"))
	var sparse:={"start":81,"teams":[{"name":"Первая"},{},{"name":"Третья"},{"name":"Четвёртая"}],"results":[{"round":0,"a":2,"b":3,"kind":"FORFEIT","score":"13:0"}]}
	var projected:=Model.row(sparse,"OPEN","active","Open Circuit Cup",150,88,81)
	var amateur:=Model.open_rows(sparse,projected,false)
	_require(amateur[1].a=="~Третья" and amateur[1].b=="~Четвёртая" and amateur[1].sa=="—","sparse bracket receipts and technical results")
	game.call("_open_career_page","SCENE")
	await process_frame
	_click(game,"HLTVNav_TOURNAMENTS")
	await process_frame
	var snapshot: Dictionary=game.get("career").tournaments.duplicate(true)
	var selector:=["TournamentSearch","FeatureLive","TournamentDate_65","TournamentBracketEditions","TournamentDivision_T3"]
	for i in range(1,6):
		if i>1:
			game.set_meta("hltv_tours_entry","T2:4:62")
			game.set_meta("hltv_tours_match","")
			game.call("_open_career_page","TOURNAMENTS")
			await process_frame
		_click(game,"TournamentMode%d"%i)
		for j in range(4): await process_frame
		var marker:=game.find_child(str(selector[i-1]),true,false)
		var studio:=game.find_child("TournamentStudio",true,false) as View
		_require(is_instance_valid(marker) and marker.is_visible_in_tree() and studio.variant==i,"visible mode %d"%i)
		_require(not JSON.stringify(studio.events).contains("unpublished"),"no pending result exposed %d"%i)
		if not output.is_empty() and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			_require(not img.is_empty() and img.get_size()==wanted,"native resolution %d"%i)
			_require(img.save_png(output.path_join("tournament-%d.png"%i))==OK,"native capture %d"%i)
		match i:
			1:
				var search:=marker as LineEdit
				search.text_changed.emit("Запись отсутствует")
				_require(game.find_child("ResetFilters",true,false)!=null,"empty search state")
				_click(game,"ResetFilters")
				_click(game,"Filter_done")
				_require(game.find_child("Select_T1:3:50".validate_node_name(),true,false)!=null,"historical edition")
				_click(game,"Filter_all")
			2:
				_click(game,"FeatureBracket")
				await process_frame
				_require(int(game.get_meta("TournamentWorkspace",-1))==1 and game.find_child("Playoff8Bracket",true,false)!=null,"featured exact bracket route")
			3:
				_click(game,"TournamentDate_66")
				_require(game.get_meta("hltv_tours_calendar_day",0)==66,"calendar picks real date")
				var date_button:=game.find_child("DateMatch_*",true,false)
				_require(is_instance_valid(date_button),"scheduled series available")
				if is_instance_valid(date_button):
					_click(game,str(date_button.name))
					_require(int(game.get_meta("TournamentWorkspace",-1))==1,"calendar schedule route")
			4:
				var archive_key:="StudioBracketEdition_T1:3:50".validate_node_name()
				if game.find_child(archive_key,true,false)!=null:
					_click(game,archive_key)
				else:
					var pick:=game.find_child("TournamentBracketArchivePicker",true,false) as OptionButton
					_require(is_instance_valid(pick),"bracket archive picker")
					if is_instance_valid(pick):
						for option in range(pick.item_count):
							if "Выпуск 3" in pick.get_item_text(option):
								pick.item_selected.emit(option)
								break
				_require(game.find_child("BracketDetail",true,false)!=null,"legacy bracket")
				_click(game,"BracketResults")
				await process_frame
				var dialog:=game.get_node_or_null("TournamentResultDialog") as Window
				_require(is_instance_valid(dialog),"exact archived edition modal")
				if is_instance_valid(dialog): dialog.close_requested.emit()
				await process_frame
			5:
				_click(game,"TournamentDivision_AM")
				_require(str(game.get_meta("hltv_tours_entry","")).begins_with("OPEN:"),"amateur division row")
				_click(game,"TierSchedule")
				_require(game.find_child("OpenCircuitEventDesk",true,false)!=null,"amateur registration route")
	_click(game,"TournamentMode5")
	_click(game,"TournamentPage2")
	_require(game.find_child("CyberCupArchive",true,false)!=null,"existing results tab")
	game.call("_open_career_page","OVERVIEW")
	game.call("_open_career_page","TOURNAMENTS")
	_require(Desk._studio_mode(game)==5,"selection across navigation")
	game.remove_meta("hltv_tours_mode")
	_require(Desk._studio_mode(game)==5,"selection read from interface preference")
	_require(game.get("career").tournaments==snapshot,"all actions left tournament model unchanged")
	print("TOURNAMENT_STUDIO ", "PASS" if okay else "FAIL", " checks=",checks," width=",wanted.x," height=",wanted.y)
	quit(0 if okay else 1)
