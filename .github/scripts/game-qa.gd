extends SceneTree

# The same menu/slot and real actions as career_boot_fast_test, browser_live_test
# and cybershoke_ui_test. No personal saves or world soak. History uses a synthetic visual fixture.
const Save = preload("res://scripts/save_manager.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Dates=preload("res://scripts/career_dates.gd")
const GameSettings=preload("res://scripts/game_settings.gd")
const FOLDER := "user://nr_game_qa"
const PLAYER := "AgentQA"

var scenario := OS.get_environment("QA_CASE")
var output := OS.get_environment("NR_QA_OUT").replace("\\","/")
var graphical := false
var saves: Node
var game: Node
var career: Dictionary
var frames := {}
var events: FileAccess
var video_pid := -1
var video_start := -1
var compact_verified := false

func _initialize() -> void:
	call_deferred("_run")

func _event(stage: String, data: Dictionary = {}) -> void:
	var now := Time.get_ticks_msec()
	var row := {"ms":now,"event":stage,"data":data}
	if video_start >= 0: row["since_record_request_ms"] = now - video_start
	var line := JSON.stringify(row)
	events.store_line(line)
	events.flush()
	print("QA: ",line)

func _fail(reason: String) -> bool:
	_event("failure",{"reason":reason})
	printerr("FAIL: ",reason)
	return false

func _wait(ready: Callable, seconds: int) -> bool:
	var deadline := Time.get_ticks_msec() + seconds * 1000
	while not ready.call():
		if Time.get_ticks_msec() >= deadline: return false
		await process_frame
	return true

func _capture_issue(tag: String,reason: String,required: bool) -> bool:
	if required: return _fail(reason)
	_event("optional_capture_unverified",{"tag":tag,"reason":reason})
	return false

func _shot(tag: String, control: Control, view: Viewport = null, required: bool = true) -> bool:
	await process_frame
	await process_frame
	if graphical: await RenderingServer.frame_post_draw
	if not is_instance_valid(control) or not control.is_visible_in_tree() or current_scene != game:
		return _capture_issue(tag,"invisible control: " + tag,required)
	if not graphical: return true
	if not control.get_global_rect().intersects(root.get_visible_rect()):
		return _capture_issue(tag,"control outside the window: " + tag,required)
	if view == null: view = root
	var image := view.get_texture().get_image()
	if image == null or image.is_empty() or image.get_width() < 200 or image.get_height() < 100:
		return _capture_issue(tag,"missing pixels: " + tag,required)
	var colors := {}
	for y in range(0,image.get_height(),maxi(1,image.get_height()/32)):
		for x in range(0,image.get_width(),maxi(1,image.get_width()/48)):
			var pixel := image.get_pixel(x,y)
			if pixel.a > 0.1: colors[pixel.to_rgba32()] = true
	var path := output.path_join(tag+".png")
	if image.save_png(path) != OK: return _capture_issue(tag,"PNG write: "+tag,required)
	if colors.size() < 16: return _capture_issue(tag,"blank capture: "+tag,required)
	frames[tag] = {"size":[image.get_width(),image.get_height()],"colors":colors.size(),
		"node":str(control.get_path()),"sha256":FileAccess.get_sha256(path)}
	_event("frame",{"tag":tag})
	return true

func _record() -> void:
	# A missing encoder still leaves the native PNGs for diagnosis. The driver
	# requires a decodable movie for graphical PASS, never a fake placeholder.
	var encoder := OS.get_environment("NR_QA_FFMPEG")
	if not graphical: return
	if encoder.is_empty():
		_event("capture_unavailable",{"reason":"ffmpeg"})
		return
	var window := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
	if window <= 0 or root.size != Vector2i(1920,1080):
		_event("capture_unavailable",{"reason":"no X11 window or wrong size","window_size":str(root.size)})
		return
	video_start = Time.get_ticks_msec()
	_event("record",{"seconds":24,"fps":15})
	video_pid = OS.create_process(encoder,PackedStringArray([
		"-nostdin","-hide_banner","-loglevel","error","-f","x11grab","-draw_mouse","0",
		"-framerate","15","-window_id",str(window),"-i",OS.get_environment("DISPLAY"),
		"-t","24","-an","-vf","scale=1280:720:flags=fast_bilinear","-c:v","libx264",
		"-r","15","-pix_fmt","yuv420p","-preset","ultrafast","-crf","21","-threads","2","-g","30",
		"-movflags","+frag_keyframe+empty_moov",output.path_join("play.mp4")]))

func _finish_video() -> bool:
	if video_pid <= 0: return true
	var ended := await _wait(func(): return not OS.is_process_running(video_pid),32)
	if not ended: return _fail("recorder timeout")
	_event("record_end_observed")
	return true

# X11 can deliver the restore-size event after switching out of maximized
# mode. Set the test window only after that mode is observed, then verify both
# Godot's Window and the native surface have the requested pixel geometry.
func _qa_window(wanted: Vector2i) -> bool:
	if not graphical: return true
	# Xvfb can report a non-windowed mode without a WM even while the actual
	# native surface and Godot root match the requested physical pixels.
	# Treat geometry, not the mode enum, as the visual QA requirement.
	if DisplayServer.window_get_size()==wanted and root.size==wanted:
		_event("window_geometry",{"requested":str(wanted),"native":str(DisplayServer.window_get_size()),"root":str(root.size),"logical":str(root.get_visible_rect().size),"mode":DisplayServer.window_get_mode()})
		return true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS,true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	await _wait(func(): return DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,3)
	await process_frame
	await process_frame
	DisplayServer.window_set_size(wanted)
	DisplayServer.window_set_position(Vector2i.ZERO)
	await _wait(func(): return DisplayServer.window_get_size()==wanted and root.size==wanted,8)
	await process_frame
	await process_frame
	_event("window_geometry",{"requested":str(wanted),"native":str(DisplayServer.window_get_size()),"root":str(root.size),"logical":str(root.get_visible_rect().size),"mode":DisplayServer.window_get_mode()})
	return root.size==wanted and DisplayServer.window_get_size()==wanted

func _boot() -> bool:
	saves = root.get_node("SaveManager")
	saves.set("slot_directory",FOLDER)
	saves.set("legacy_path",FOLDER.path_join("absent.json"))
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER)) != OK:
		return _fail("slot directory")
	var path: String = saves.call("slot_path",1)
	if FileAccess.file_exists(path): return _fail("slot must be empty")
	# A day-12 fixture exercises the legacy restore path without generating
	# multiple days of prehistory. The verified export is the engine's save.
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return _fail("fixture")
	file.store_string(JSON.stringify({"player_name":PLAYER,"elo":1550,"day":12,
		"preferred_role":"ENTRY","role_choice_confirmed":true,"calendar":{"minute":1140,"energy":100}}))
	file.close()
	_event("new_test_slot",{"slot":1,"day":12})
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate()
	# Only the isolated visual fixture opts into an explicit windowed preset,
	# rather than relying on a window manager to honor maximization in Xvfb.
	if scenario in ["history","stats","leaderboards"]:
		var display:=GameSettings.defaults()
		display["mode"]=0
		display["resolution"]=2
		if not GameSettings.save_settings(display,FOLDER.path_join("settings.cfg")): return _fail("visual fixture display preferences")
	menu.set("settings_path",FOLDER.path_join("settings.cfg"))
	menu.set("preferences_path",FOLDER.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene = menu
	if not await _wait(func(): return menu.get("menu_boot_complete") == true,30):
		return _fail("menu timeout")
	_event("menu")
	menu.call("_open_slot",1)
	if not await _wait(func(): return current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn" and current_scene.get("startup_complete") == true,120):
		return _fail("menu to career timeout")
	game = current_scene
	game.set("clock_running",false)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	career = game.get("career")
	if career.get("player_name") != PLAYER or int(career.get("elo",0)) != 1550:
		return _fail("wrong career")
	if scenario in ["history","stats","leaderboards"]:
		# Even if X11 rejects the requested size, capture the real workspace
		# below before reporting a geometry failure. Never label it Full HD.
		await _qa_window(Vector2i(1920,1080))
	else:
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1920,1080)
		if graphical: root.position = Vector2i.ZERO
	Engine.max_fps = 30
	await process_frame
	_event("career",{"renderer":RenderingServer.get_current_rendering_method(),"window":str(root.size),"logical":str(root.get_visible_rect().size)})
	return true

func _faceit() -> bool:
	var before := int(career.get("matches",0))
	game.set("match_pacing_scale",0.08)
	game.call("_open_career_page","FACEIT")
	await process_frame
	if game.get("faceit_login_required"):
		var login := game.find_child("FaceitLogin_main",true,false) as Button
		if login == null or login.disabled: return _fail("missing local FACEIT action")
		login.pressed.emit()
		await process_frame
	if game.get("faceit_login_required"): return _fail("local FACEIT profile")
	_event("queue")
	game.call("_run_match")
	if not await _wait(func(): return not game.get("pending_lobby").is_empty(),45):
		return _fail("no lobby")
	game.call("_accept_match")
	if not game.get("role_selecting"): return _fail("roles not open")
	var confirm := game.find_child("ConfirmMatchRoles",true,false) as Button
	if not await _shot("roles",confirm): return false
	_record()
	confirm.pressed.emit()
	var deadline := Time.get_ticks_msec() + 150000
	var last_round := -1
	var live_seen := false
	while game.get("match_busy"):
		if Time.get_ticks_msec() >= deadline: return _fail("match did not settle")
		if game.get("incident_waiting"): game.call("_choose_incident","CALM")
		var n := int(game.get("room_round"))
		if n != last_round:
			last_round = n
			var result: Dictionary = game.get("room_result")
			_event("round",{"n":n,"ours":result.get("our_score"),"theirs":result.get("enemy_score")})
		if not live_seen and n > 0:
			game.call("_select_page_section","BOARD")
			if not await _shot("live",game.find_child("FaceitLiveBoard",true,false) as Control): return false
			live_seen = true
		await process_frame
	var final: Dictionary = career.get("last_match",{})
	if not live_seen or paused or int(career["matches"]) != before+1 or final.get("scoreboard",[]).size() != 10 or game.get("room_result").has("_settlement_error"):
		return _fail("match was not credited exactly once")
	if final.get("rounds",[]).is_empty() or int(final["our_score"])+int(final["enemy_score"]) != final["rounds"].size():
		return _fail("invalid round count")
	_event("settled",_state(career))
	game.call("_select_page_section","BOARD")
	if not await _shot("final",game.find_child("FaceitLiveBoard",true,false) as Control): return false
	return await _finish_video()

func _cybershoke() -> bool:
	var before := int(DM.personal(career)["sessions"])
	game.call("_open_career_page","CYBERSHOKE")
	await process_frame
	var index := 0
	for i in range(DM.MAPS.size()):
		if DM.can_join(career,i) and DM.state(career)["servers"][i]["rows"].size() >= 2:
			index = i
			break
	game.call("_dm_select",index)
	game.call("_dm_enter",false)
	if not await _wait(func(): return DM.state(career)["session"].has("live_ticks"),60):
		return _fail("no live DM session")
	var active: Dictionary = DM.state(career)["session"]
	_event("joined",{"map":DM.Maps.session_id(active)})
	if not await _shot("roster",game.find_child("DMScoreboard",true,false) as Control): return false
	var start := int(active["elapsed_ticks"])
	if graphical:
		var arena := game.find_child("DMObservation",true,false) as Control
		if arena == null: return _fail("arena unavailable")
		var watch := arena.get("_watch_button") as Button
		if watch == null or not watch.is_visible_in_tree() or watch.disabled: return _fail("no 3D control")
		watch.pressed.emit()
		if not await _wait(func(): return int(active.get("elapsed_ticks",0)) >= start+36,30):
			return _fail("stopped DM clock")
		var stage := arena.get("stage") as SubViewport
		var picture := arena.get("picture") as TextureRect
		if stage == null or stage.get_camera_3d() == null or picture.texture != stage.get_texture():
			return _fail("no linked 3D camera")
		var world := stage.get("_world") as Node
		if world == null or world.scene_file_path != "res://scenes/dm/"+DM.Maps.session_id(active)+".tscn":
			return _fail("wrong 3D map")
		_event("arena",{"scene":world.scene_file_path,"tick":int(active["elapsed_ticks"])})
		_record()
		if not await _shot("arena",picture): return false
		if not await _shot("camera",picture,stage): return false
		if not await _finish_video(): return false
	if not await _wait(func(): return int(active.get("elapsed_ticks",0)) >= start+60,30):
		return _fail("DM did not advance")
	_event("leave",{"tick":int(active["elapsed_ticks"])})
	game.call("_dm_leave")
	if not await _wait(func(): return not game.get("activity_busy"),45):
		return _fail("DM did not settle")
	if not DM.state(career)["session"].is_empty() or int(DM.personal(career)["sessions"]) != before+1:
		return _fail("DM not credited exactly once")
	_event("settled",_state(career))
	return true

# All sample names and entries belong to this isolated test, never a player's career.
func _history_fixture() -> void:
	var rows: Array=[]
	var elo_values: Array=[2526,2506,2465,2485,2475,2455,2445,2424,2424,2404,2424,2404,2363,2343,2373,2363,2383,2353,2322,2302,2322,2291,2250]
	for i in 193:
		var won:=i<98 or i==190
		rows.append({"number":354+i,"map":"MIRAGE" if i%2==0 else "INFERNO","opponent":"team_qa_%d"%(354+i),"won":won,"score":"16:7" if won else "7:16","kills":15,"deaths":13,"assists":5,"adr":77.2,"rating":1.098,"elo":int(elo_values[i-170]) if i>=170 else 2500,"delta":23 if won else -23})
	var records: Array=[
		["MIRAGE","team_qa_swift",26,6,1034,69,16,7,23,10,5,95.2,1.42,2277,29,true],
		["INFERNO","team_qa_jade",26,6,1125,78,10,16,17,22,6,65.7,0.87,2249,-28,false],
		["MIRAGE","team_qa_rising",26,6,1289,87,13,16,13,22,5,42.2,0.65,2231,-18,false],
		["MIRAGE","team_qa_sunset",27,6,869,63,5,16,10,19,0,40.8,0.55,2217,-14,true],
		["INFERNO","team_qa_azur",27,6,960,75,9,16,15,16,9,73.6,1.0,2191,-26,true],
		["INFERNO","team_qa_banana46",27,6,1320,57,3,16,13,18,4,65.6,0.88,2168,-23,true],
		["MIRAGE","team_qa.longplayer",6,7,1003,66,6,16,11,19,5,52.9,0.72,2146,-22,false]
	]
	for i in records.size():
		var m: Array=records[i]
		var day:=Dates.day_from_date(Vector3i(2027,int(m[3]),int(m[2])))
		var start: int=(day-1)*1440+int(m[4])
		var board: Array=[]
		for j in 10:
			board.append({"id":"you" if j==0 else "qa_%d"%j,"name":"AgentQA" if j==0 else "QA player %d"%j,"role":"ENTRY","team":0 if j<5 else 1,"kills":int(m[8]) if j==0 else 13+j,"deaths":int(m[9]) if j==0 else 10+j,"assists":int(m[10]) if j==0 else 5,"damage":roundi(float(m[11])*(int(m[6])+int(m[7]))) if j==0 else 1200,"headshots":5,"multi":0,"kas":70,"rating":float(m[12]) if j==0 else 1.0})
		var card: Dictionary={"map":m[0],"our_score":int(m[6]),"enemy_score":int(m[7]),"scoreboard":board,"started_at":start,"finished_at":start+int(m[5]),"party_groups":[["you","qa_1"]] if m[15] else [],"party_groups_complete":true}
		rows.append({"number":547+i,"map":m[0],"opponent":m[1],"score":"%d:%d"%[m[6],m[7]],"won":int(m[6])>int(m[7]),"day":day,"started_at":start,"finished_at":start+int(m[5]),"kills":int(m[8]),"deaths":int(m[9]),"assists":int(m[10]),"adr":float(m[11]),"rating":float(m[12]),"elo":int(m[13]),"delta":int(m[14]),"profile_match_id":"qa_%d"%(547+i),"news_match":card})
	career.merge({"elo":2146,"matches":200,"wins":100,"losses":100,"match_archive":rows},true)

func _history_has(index: int) -> bool:
	return game.find_child("FaceitArchiveMatch%d"%index,true,false)!=null

func _history_counter(value: String) -> bool:
	var counter:=game.find_child("ListPageCounter",true,false) as Label
	return counter!=null and counter.text==value

func _history() -> bool:
	game.call("_open_career_page","FACEIT")
	await process_frame
	if game.get("faceit_login_required"):
		var login:=game.find_child("FaceitLogin_main",true,false) as Button
		if login==null or login.disabled: return _fail("history login unavailable")
		login.pressed.emit()
		await process_frame
	if game.get("faceit_login_required"): return _fail("history local FACEIT session")
	_history_fixture()
	game.set("stats_page",0)
	game.call("_set_faceit_tab","MATCHES")
	if not await _wait(func(): return game.find_child("FaceitMatchArchive",true,false)!=null,12): return _fail("history archive unavailable")
	_event("history_fixture",{"count":200,"synthetic":true,"simulated_matches":0})
	if not await _shot("history",game.find_child("FaceitMatchArchive",true,false) as Control): return false
	if root.size!=Vector2i(1920,1080): return _fail("Full HD window rejected: "+str(root.size))
	if not _history_counter("1 / 29"): return _fail("history page count")
	for i in range(193,200):
		if not _history_has(i): return _fail("first archive page missing row %d"%i)
	var search:=game.find_child("ArchiveSearch",true,false) as LineEdit
	var reset:=game.find_child("ArchiveReset",true,false) as Button
	var maps:=game.find_child("ArchiveMapFilter",true,false) as OptionButton
	var outcome:=game.find_child("ArchiveResultFilter",true,false) as OptionButton
	var order:=game.find_child("ArchiveSort",true,false) as OptionButton
	if search==null or reset==null or maps==null or outcome==null or order==null: return _fail("archive filters missing")
	search.text="#553"
	search.text_changed.emit(search.text)
	if not _history_counter("1 / 1") or not _history_has(199) or _history_has(198): return _fail("archive search")
	if not await _shot("history-filter",game.find_child("FaceitMatchArchive",true,false) as Control): return false
	reset.pressed.emit()
	maps.select(1)
	maps.item_selected.emit(1)
	if _history_has(199) or not _history_has(198): return _fail("archive map filter")
	reset.pressed.emit()
	outcome.select(1)
	outcome.item_selected.emit(1)
	if _history_has(199) or not _history_has(193): return _fail("archive result filter")
	reset.pressed.emit()
	order.select(1)
	order.item_selected.emit(1)
	if not _history_has(0) or _history_has(199): return _fail("archive sort")
	reset.pressed.emit()
	(game.find_child("ListNext",true,false) as Button).pressed.emit()
	if not _history_counter("2 / 29") or not _history_has(192) or _history_has(199): return _fail("archive next")
	(game.find_child("ListPrevious",true,false) as Button).pressed.emit()
	if not _history_counter("1 / 29") or not _history_has(199): return _fail("archive previous")
	if not await _qa_window(Vector2i(1280,720)): return _fail("compact window rejected")
	if not await _wait(func(): return _history_counter("1 / 40"),12): return _fail("archive reflow")
	if not await _shot("history-compact",game.find_child("FaceitMatchArchive",true,false) as Control): return false
	if not await _qa_window(Vector2i(1920,1080)): return _fail("restored Full HD window rejected")
	if not await _wait(func(): return _history_counter("1 / 29"),12): return _fail("archive restore resolution")
	(game.find_child("FaceitArchiveMatch199",true,false) as Button).pressed.emit()
	if not await _wait(func(): return game.find_child("ArchiveMatchHeader",true,false)!=null,10): return _fail("archive detail")
	var context: Dictionary=game.get_meta("faceit_archive_view",{})
	if int(context.get("entry",{}).get("number",0))!=553: return _fail("wrong archive detail")
	if not await _shot("history-detail",game.find_child("ArchiveMatchHeader",true,false) as Control): return false
	(game.find_child("ArchiveBack",true,false) as Button).pressed.emit()
	if not await _wait(func(): return _history_has(199),10): return _fail("archive detail back")
	_event("history_interactions",{"search":true,"map":true,"result":true,"sort":true,"pagination":true,"resize":true,"detail":true,"back":true})
	return true

func _state(c: Dictionary) -> Dictionary:
	var state := {"player":c.get("player_name"),"elo":int(c.get("elo",-1)),"matches":int(c.get("matches",-1)),"day":int(c.get("day",-1))}
	if scenario == "faceit":
		var last: Dictionary = c.get("last_match",{})
		state.merge({"map":last.get("map"),"rounds":last.get("rounds",[]).size(),"ours":int(last.get("our_score",-1)),"theirs":int(last.get("enemy_score",-1))})
	elif scenario=="leaderboards":
		state.merge({"fixture":"leaderboards","season":int(c.get("faceit_season",{}).get("number",0))})
	elif scenario in ["history","stats"]:
		var rows: Array=c.get("match_archive",[])
		state.merge({"fixture":true,"archive_count":rows.size(),"last_number":int(rows[-1].get("number",0)) if not rows.is_empty() else 0})
	else:
		var dm: Dictionary = c.get("cybershoke",{})
		var session: Dictionary = dm.get("last_session",{})
		state.merge({"map":session.get("map"),"ticks":int(session.get("elapsed_ticks",0)),"sessions":int(dm.get("personal",{}).get("sessions",0)),"k":int(session.get("k",-1)),"d":int(session.get("d",-1))})
	return state

func _checkpoint() -> bool:
	if not await saves.call("flush_queued_saves"): return _fail("writer failed")
	# FACEIT must have queued its own checkpoint. Do not mask a lost result
	# with a second write. DM normally stages only, so request one explicit save.
	if scenario in ["cybershoke","history","stats","leaderboards"] and not saves.call("save_career",career):
		return _fail("save failed")
	var path := output.path_join("career_1.json")
	var source := ProjectSettings.globalize_path(str(saves.call("slot_path",1)))
	if DirAccess.copy_absolute(source,path) != OK: return _fail("export save")
	var hash_before := FileAccess.get_sha256(path)
	if hash_before.is_empty() or hash_before != FileAccess.get_sha256(source):
		return _fail("incomplete checkpoint copy")
	_event("checkpoint",{"sha256":hash_before})
	# A new reader and an isolated copy: no former primary, backup or tmp to fall back to.
	var reader := Save.new()
	reader.slot_directory = "user://nr_qa_reload"
	reader.legacy_path = reader.slot_directory.path_join("absent.json")
	var clone := ProjectSettings.globalize_path(reader.slot_path(1))
	if DirAccess.make_dir_absolute(clone.get_base_dir()) != OK or DirAccess.copy_absolute(path,clone) != OK:
		reader.free()
		return _fail("isolated save copy")
	if FileAccess.get_sha256(clone) != hash_before:
		reader.free()
		return _fail("reload copy changed")
	var restored: Dictionary = reader.load_career() if reader.open_slot(1) else {}
	reader.free()
	if restored.is_empty() or _state(restored) != _state(career):
		return _fail("result changed after disk reload")
	_event("reloaded",_state(restored))
	var result := {"scenario":scenario,"scene":game.scene_file_path,"graphical":graphical,
		"reloaded":true,"save_sha256":hash_before,"state":_state(restored),"frames":frames,"compact_verified":compact_verified}
	var report := FileAccess.open(output.path_join("result.json"),FileAccess.WRITE)
	if report == null: return _fail("result.json")
	report.store_string(JSON.stringify(result,"\t"))
	report.close()
	return true

func _run() -> void:
	var runner_os := OS.get_environment("RUNNER_OS")
	var hosted := (OS.get_environment("GITHUB_ACTIONS") == "true"
		and OS.get_environment("GITHUB_REPOSITORY_ID") == "1488523740"
		and (OS.get_environment("GITHUB_EVENT_NAME") == "workflow_dispatch" or (OS.get_environment("GITHUB_EVENT_NAME")=="push" and scenario in ["history","stats","leaderboards"] and runner_os=="Linux"))
		and OS.get_environment("GITHUB_REF") == "refs/heads/main"
		and OS.get_environment("RUNNER_ENVIRONMENT") == "github-hosted"
		and OS.get_environment("QA_RUNNER") == "github-hosted"
		and runner_os in ["Linux","Windows"] and runner_os == OS.get_name()
		and OS.get_environment("RUNNER_ARCH") == "X64" and OS.has_feature("x86_64"))
	if not hosted or output.is_empty() or not scenario in ["faceit","cybershoke","history","stats","leaderboards"]:
		quit(1)
		return
	events = FileAccess.open(output.path_join("events.jsonl"),FileAccess.WRITE)
	if events == null:
		quit(1)
		return
	graphical = OS.get_environment("RUNNER_OS") == "Linux"
	_event("start",{"case":scenario,"display":DisplayServer.get_name()})
	if (graphical and (DisplayServer.get_name() != "X11" or RenderingServer.get_current_rendering_method() != "gl_compatibility")) or (not graphical and DisplayServer.get_name() != "headless"):
		_fail("unexpected rendering backend")
		quit(1)
		return
	var ok := await _boot()
	if ok:
		if scenario == "faceit": ok = await _faceit()
		elif scenario == "history": ok = await _history()
		elif scenario == "stats": ok = await load("res://tests/nr_game_qa_stats.gd").run(self)
		elif scenario == "leaderboards":
			var season_fixture:Script=load("res://tests/nr_game_qa_season.gd")
			var rating_fixture:Script=load("res://tests/nr_game_qa_rating.gd")
			var season_ok:bool=await season_fixture.exercise(self,game,career)
			# Preserve both routes' actual diagnostic pixels even if one of
			# the two layout gates fails. The combined run still fails.
			var full_hd:=await _qa_window(Vector2i(1920,1080))
			var rating_ok:bool=await rating_fixture.exercise(self)
			compact_verified=await season_fixture.compact(self,game) if season_ok and rating_ok else false
			_event("leaderboards_compact",{"verified":compact_verified,"desktop_required":true})
			ok=season_ok and full_hd and rating_ok
		else: ok = await _cybershoke()
	if ok: ok = await _checkpoint()
	if ok: print("CHECKPOINT: QA ",scenario)
	events.close()
	quit(0 if ok else 1)
