extends SceneTree

const Clock = preload("res://scripts/career_calendar.gd")
const Live = preload("res://scripts/live_faceit.gd")
const Report = preload("res://tests/daily_test_report.gd")
const Choice = preload("res://scripts/role_choice.gd")
const Checkpoint = preload("res://scripts/identity_checkpoint.gd")
const PROBE := "RestSpeedProbe"

func _initialize() -> void:
	call_deferred("_run")

func require(ok: bool, message: String) -> bool:
	if not ok:
		printerr("FAIL: REST ", message)
		quit(1)
	return ok

func stamp(c: Dictionary) -> int:
	return (int(c["day"]) - 1) * 1440 + int(c["calendar"]["minute"])

func button(owner: Node, name: String) -> Button:
	var value := owner.find_child(name,true,false) as Button
	return value if is_instance_valid(value) and value.is_visible_in_tree() and not value.disabled and not value.is_queued_for_deletion() else null

func press(owner: Node, name: String) -> bool:
	var target := button(owner,name)
	if target == null: return false
	target.pressed.emit()
	return true

func open_rest(game: Control) -> Window:
	if game.get("active_page") != "CALENDAR":
		if not press(game,"BrowserCalendarShortcut"): return null
		await process_frame
	if button(game,"CalendarManualRest") == null and button(game,"CalendarRest") == null:
		if not press(game,"PageSection_TODAY"): return null
		await process_frame
	if not press(game,"CalendarRest") and not press(game,"CalendarManualRest"): return null
	return game.get_node_or_null("RestOptions") as Window

func perform_rest(game: Control, minutes: int, speed: int, phase: String) -> int:
	var dialog := await open_rest(game)
	if dialog == null: return -1
	var duration := dialog.find_child("RestDuration",true,false) as HSlider
	var exact := dialog.find_child("RestExactMinutes",true,false) as SpinBox
	var speeds := dialog.find_child("RestSpeed",true,false) as HBoxContainer
	if duration == null or exact == null or speeds == null: return -1
	# Headless has no DRAW notification to synchronize a SpinBox's text
	# after a programmatic slider change. Enter the actual text and apply
	# it exactly as the production Confirm callback does.
	var entry := exact.get_line_edit()
	entry.text = str(minutes)
	exact.apply()
	if exact.value != float(minutes) or duration.value != float(minutes) or not press(speeds,"RestSpeed_%d" % speed) or int(speeds.get_meta("selected_speed",-1)) != speed:
		print("REST_SELECTION ",JSON.stringify({"phase":phase,"requested":minutes,"exact":exact.value,"slider":duration.value,"text":entry.text,"mode":speed}))
		return -1
	var c: Dictionary = game.get("career")
	var day := int(c["day"])
	var before := stamp(c)
	var before_sleep := int(Clock.state(c)["last_sleep_minutes"])
	var before_awake := int(Clock.state(c)["awake_minutes"])
	var started := Time.get_ticks_usec()
	var deadline := Time.get_ticks_msec() + 45000
	entry.text = str(minutes)
	var pressed := press(dialog,"RestConfirm")
	var actual_selection := int(duration.value)
	print("REST_SELECTION ",JSON.stringify({"phase":phase,"requested":minutes,"selected":actual_selection,"mode":int(game.get("rest_speed")),"entered":bool(game.get("activity_busy")),"start":before}))
	if not pressed or not bool(game.get("activity_busy")) or actual_selection != minutes or int(game.get("rest_speed")) != speed: return -1
	while Time.get_ticks_msec() < deadline:
		if not Checkpoint.blocked(c):
			if int(c["day"]) > day:
				Report.day(1,1,{"phase":phase,"committed":stamp(c),"speed":speed})
				day = int(c["day"])
			if not bool(game.get("activity_busy")):
				var elapsed := Time.get_ticks_usec() - started
				var state := Clock.state(c)
				print("REST_SETTLED ",JSON.stringify({"phase":phase,"requested":minutes,"selected":actual_selection,"mode":speed,"start":before,"finish":stamp(c),"elapsed_us":elapsed,"sleep_before":before_sleep,"sleep_after":int(state["last_sleep_minutes"]),"awake_before":before_awake,"awake_after":int(state["awake_minutes"])}))
				return elapsed
		await process_frame
	return -1

# Godot's JSON decoder returns numeric tokens as floats. The journal
# contract is the exact finite integer day, not the in-memory Variant tag.
# Compare every other key/value and row order exactly.
func canonical_journal(raw: Variant) -> Variant:
	if not raw is Array: return null
	var rows: Array = []
	for entry in raw:
		if not entry is Dictionary: return null
		var day: Variant = entry.get("day")
		if not (day is int or day is float): return null
		var number := float(day)
		if not is_finite(number) or number < 1.0 or number > 9007199254740991.0 or floorf(number) != number: return null
		var row: Dictionary = entry.duplicate(true)
		row["day"] = int(day)
		rows.append(row)
	return rows

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://rest_validation_%d" % Time.get_ticks_usec()
	if not require(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) == OK,"isolated synthetic folder"): return
	var path := folder.path_join("career.json")
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("never_import.json"))
	saves.set("save_path",path)
	var seed_file := FileAccess.open(path,FileAccess.WRITE)
	if not require(seed_file != null,"synthetic file"): return
	seed_file.store_string(JSON.stringify({"player_name":PROBE,"elo":1550,"day":12}))
	seed_file.close()
	seed(714735201)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",folder.path_join("settings.cfg"))
	root.add_child(game)
	current_scene = game
	var deadline := Time.get_ticks_msec() + 80000
	while not bool(game.get("startup_complete")) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not require(bool(game.get("startup_complete")),"career startup completed on a valid synthetic save"): return
	var c: Dictionary = game.get("career")
	game.call("_calendar_rest")
	if not require(c.get("player_name") == PROBE and Choice.needs_choice(c) and game.get_node_or_null("RestOptions") == null,"required role must block rest"): return
	await process_frame
	var role := game.get_node_or_null("PlayerRoleChoice") as Window
	if not require(role != null and press(role,"PlayerRoleConfirm"),"confirm required role"): return
	await process_frame
	await process_frame
	if not require(not Choice.needs_choice(c),"role persisted"): return
	if DisplayServer.get_name() != "headless":
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
	var dialog := await open_rest(game)
	if not require(dialog != null and dialog.visible,"visible calendar rest action opens one dialog"): return
	var selector := dialog.find_child("RestSpeed",true,false) as HBoxContainer
	var duration := dialog.find_child("RestDuration",true,false) as HSlider
	var exact := dialog.find_child("RestExactMinutes",true,false) as SpinBox
	if not require(selector != null and duration != null and exact != null and int(selector.get_meta("selected_speed",-1)) == 0,"current MAX default"): return
	for speed in [0,1,2,4]:
		if not require(button(selector,"RestSpeed_%d" % speed) != null,"visible speed %d" % speed): return
	if not require(duration.min_value == 15 and duration.max_value == 240 and duration.step == 1 and duration.value == 60 and exact.value == 60,"current 15–240-minute duration"): return
	duration.value = 61
	if not require(exact.value == 61,"slider and exact minutes agree"): return
	exact.value = 30
	if not require(duration.value == 30 and press(selector,"RestSpeed_2"),"exact minutes and speed can be changed"): return
	await process_frame
	if DisplayServer.get_name() != "headless":
		var confirm := button(dialog,"RestConfirm")
		if not require(dialog.find_child("RestOptionsScroll",true,false) != null and confirm != null and confirm.get_global_rect().end.y <= float(dialog.size.y)+1.0,"scrolling dialog keeps confirmation visible"): return
		var args := OS.get_cmdline_user_args()
		if not args.is_empty():
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if not require(image != null and image.save_png(args[0]) == OK,"requested native screenshot"): return
	game.set("clock_running",true)
	game.call("_calendar_rest")
	var before_cancel := c.duplicate(true)
	game.call("_process",10.0)
	if not require(game.get_node_or_null("RestOptions") == dialog and c == before_cancel and press(dialog,"RestCancel") and bool(game.get("clock_running")),"one dialog freezes time; Cancel leaves time running"): return
	game.set("clock_running",false)
	await process_frame
	if not require(c == before_cancel and game.get_node_or_null("RestOptions") == null and int(game.get("rest_speed")) == 0,"Cancel must not change progress or saved speed"): return
	Clock.state(c)["energy"] = 30
	var initial := c.duplicate(true)
	for invalid in [0,14,241,300]:
		await game.call("_calendar_rest_for",invalid,0)
		if not require(c == initial,"invalid rest duration %d" % invalid): return
	await game.call("_calendar_rest_for",60,99)
	if not require(c == initial,"invalid rest speed"): return
	Clock.state(c)["minute"] = Clock.NIGHT
	var before_night := stamp(c)
	var awake_before := int(Clock.state(c)["awake_minutes"])
	var slept_before := int(Clock.state(c)["last_sleep_minutes"])
	if not require(press(game,"GlobalTimeToggle") and bool(game.get("clock_running")) and press(game,"GlobalTimeToggle") and not bool(game.get("clock_running")),"real pause/resume at night"): return
	var overnight := await perform_rest(game,120,0,"midnight")
	if not require(overnight >= 0 and stamp(c) == before_night+120 and int(Clock.state(c)["last_sleep_minutes"]) == slept_before and int(Clock.state(c)["awake_minutes"]) >= awake_before,"midnight rest is not sleep"): return
	if not require(press(game,"GlobalTimeToggle") and bool(game.get("clock_running")) and press(game,"GlobalTimeToggle") and not bool(game.get("clock_running")),"real pause/resume after midnight"): return
	var reference: Dictionary = {}
	for speed in [1,2,4,0]:
		game.set("career",initial.duplicate(true))
		game.set("live_world",Live.new())
		seed(12345)
		var elapsed := await perform_rest(game,60,speed,"four_speeds")
		c = game.get("career")
		var s := Clock.state(c)
		print("REST_PROBE speed=",speed," us=",elapsed," minute=",s["minute"]," energy=",s["energy"])
		if not require(elapsed >= 0 and stamp(c) == stamp(initial)+60 and int(s["energy"]) == 48 and int(s["matches_since_break"]) == 0 and s["history"][0]["activity"] == "REST","same clock, recovery and journal at speed %d" % speed): return
		if reference.is_empty(): reference = c.duplicate(true)
		elif not require(c == reference,"rest pacing changed complete career state"): return
	dialog = await open_rest(game)
	if not require(dialog != null and int(dialog.find_child("RestSpeed",true,false).get_meta("selected_speed",-1)) == 0 and press(dialog,"RestCancel"),"last MAX mode stays selected"): return
	await process_frame
	game.set("career",initial.duplicate(true))
	game.set("live_world",Live.new())
	seed(12345)
	var extended := await perform_rest(game,240,0,"four_hours")
	c = game.get("career")
	if not require(extended >= 0 and stamp(c) == stamp(initial)+240 and int(Clock.state(c)["energy"]) == 100,"four-hour cap and recovery"): return
	var queued: bool = saves.call("queue_autosave",c)
	var flushed: bool = await saves.call("flush_queued_saves") if queued else false
	if not require(flushed,"save and flush settled rest"): return
	var primary_sha := FileAccess.get_sha256(path)
	var restored: Dictionary = saves.load_career()
	if not require(not restored.is_empty(),"actual persisted restore"): return
	var expected_history: Array = Clock.state(c)["history"]
	var saved_calendar := Clock.state(restored)
	var restored_history: Array = saved_calendar["history"]
	var expected_rows: Variant = canonical_journal(expected_history)
	var restored_rows: Variant = canonical_journal(restored_history)
	var journal_equal: bool = expected_rows is Array and restored_rows is Array and expected_rows == restored_rows
	print("REST_RELOAD ",JSON.stringify({"primary_sha256":primary_sha,"expected_stamp":stamp(c),"actual_stamp":stamp(restored),"energy":int(saved_calendar["energy"]),"awake":int(saved_calendar["awake_minutes"]),"sleep":int(saved_calendar["last_sleep_minutes"]),"expected_day_type":typeof(expected_history[0].get("day")) if not expected_history.is_empty() else TYPE_NIL,"restored_day_type":typeof(restored_history[0].get("day")) if not restored_history.is_empty() else TYPE_NIL,"journal_equal":journal_equal,"rows":restored_rows}))
	if not require(primary_sha.length() == 64 and restored.get("player_name") == PROBE and stamp(restored) == stamp(c) and int(saved_calendar["energy"]) == 100 and journal_equal,"restored clock, energy and complete rest journal"): return
	print("PASS: four speeds, full state equality, invalid inputs, dialog freeze, Cancel, night boundary, four-hour rest and save flush")
	var sound := root.get_node_or_null("Soundtrack")
	if not require(sound != null and sound.has_method("request_quit"),"ordinary safe exit"): return
	sound.call_deferred("request_quit")
