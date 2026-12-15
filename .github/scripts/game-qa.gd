extends SceneTree

# The same menu/slot and real actions as career_boot_fast_test, browser_live_test
# and cybershoke_ui_test. No personal saves, no match injection, no world soak.
const Save = preload("res://scripts/save_manager.gd")
const DM = preload("res://scripts/cybershoke.gd")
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

func _shot(tag: String, control: Control, view: Viewport = null) -> bool:
	await process_frame
	await process_frame
	if graphical: await RenderingServer.frame_post_draw
	if not is_instance_valid(control) or not control.is_visible_in_tree() or current_scene != game:
		return _fail("invisible control: " + tag)
	if not graphical: return true
	if not control.get_global_rect().intersects(root.get_visible_rect()):
		return _fail("control outside the window: " + tag)
	if view == null: view = root
	var image := view.get_texture().get_image()
	if image == null or image.is_empty() or image.get_width() < 200 or image.get_height() < 100:
		return _fail("missing pixels: " + tag)
	var colors := {}
	for y in range(0,image.get_height(),maxi(1,image.get_height()/32)):
		for x in range(0,image.get_width(),maxi(1,image.get_width()/48)):
			var pixel := image.get_pixel(x,y)
			if pixel.a > 0.1: colors[pixel.to_rgba32()] = true
	var path := output.path_join(tag+".png")
	if image.save_png(path) != OK: return _fail("PNG write: "+tag)
	if colors.size() < 16: return _fail("blank capture: "+tag)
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

func _state(c: Dictionary) -> Dictionary:
	var state := {"player":c.get("player_name"),"elo":int(c.get("elo",-1)),"matches":int(c.get("matches",-1)),"day":int(c.get("day",-1))}
	if scenario == "faceit":
		var last: Dictionary = c.get("last_match",{})
		state.merge({"map":last.get("map"),"rounds":last.get("rounds",[]).size(),"ours":int(last.get("our_score",-1)),"theirs":int(last.get("enemy_score",-1))})
	else:
		var dm: Dictionary = c.get("cybershoke",{})
		var session: Dictionary = dm.get("last_session",{})
		state.merge({"map":session.get("map"),"ticks":int(session.get("elapsed_ticks",0)),"sessions":int(dm.get("personal",{}).get("sessions",0)),"k":int(session.get("k",-1)),"d":int(session.get("d",-1))})
	return state

func _checkpoint() -> bool:
	if not await saves.call("flush_queued_saves"): return _fail("writer failed")
	# FACEIT must have queued its own checkpoint. Do not mask a lost result
	# with a second write. DM normally stages only, so request one explicit save.
	if scenario == "cybershoke" and not saves.call("save_career",career):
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
		"reloaded":true,"save_sha256":hash_before,"state":_state(restored),"frames":frames}
	var report := FileAccess.open(output.path_join("result.json"),FileAccess.WRITE)
	if report == null: return _fail("result.json")
	report.store_string(JSON.stringify(result,"\t"))
	report.close()
	return true

func _run() -> void:
	var runner_os := OS.get_environment("RUNNER_OS")
	var hosted := (OS.get_environment("GITHUB_ACTIONS") == "true"
		and OS.get_environment("GITHUB_REPOSITORY_ID") == "1488523740"
		and OS.get_environment("GITHUB_EVENT_NAME") == "workflow_dispatch"
		and OS.get_environment("GITHUB_REF") == "refs/heads/main"
		and OS.get_environment("RUNNER_ENVIRONMENT") == "github-hosted"
		and OS.get_environment("QA_RUNNER") == "github-hosted"
		and runner_os in ["Linux","Windows"] and runner_os == OS.get_name()
		and OS.get_environment("RUNNER_ARCH") == "X64" and OS.has_feature("x86_64"))
	if not hosted or output.is_empty() or not scenario in ["faceit","cybershoke"]:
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
		else: ok = await _cybershoke()
	if ok: ok = await _checkpoint()
	if ok: print("CHECKPOINT: QA ",scenario)
	events.close()
	quit(0 if ok else 1)
