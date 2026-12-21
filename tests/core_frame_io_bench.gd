extends SceneTree
const Clock = preload("res://scripts/career_calendar.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Market = preload("res://scripts/club_market.gd")
const Save = preload("res://scripts/save_manager.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const World = preload("res://scripts/faceit_world.gd")
const Data = preload("res://scripts/game_data.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var c: Dictionary
	if args.is_empty():
		c = Data.fresh_career()
		World.ensure_world(c)
	else:
		c = FileAccess.open(args[0],FileAccess.READ).get_var()
	Clock.state(c)["minute"] = 1080
	print("POPULATION ",c["faceit_players"].size())
	var statuses := PackedStringArray()
	var t := Time.get_ticks_usec()
	for day in [1,2,7,28,90]:
		for minute in range(0,1440,60):
			for p in c["faceit_players"]:
				statuses.append(Activity.routine_status(c,p,day,minute))
	print("SCHEDULE_US ",Time.get_ticks_usec()-t)
	print("SCHEDULE_HASH ","|".join(statuses).sha256_text())
	t = Time.get_ticks_usec()
	for minute in range(1080,1200,15):
		Queue.refresh(c,1,minute)
	print("QUEUE_US ",Time.get_ticks_usec()-t)
	print("QUEUE_HASH ",var_to_str(Queue.state(c)).sha256_text())
	var s := Market.state(c)
	for club in s["clubs"].values():
		for deal in club["roster"]: deal["end"] = 1
	c["day"] = 8
	Chronicle.clear_index()
	t = Time.get_ticks_usec()
	Market.advance(c,8)
	print("MARKET_US ",Time.get_ticks_usec()-t)
	print("STATE_HASH ",var_to_str(c).sha256_text())
	var save := Save.new()
	var path := "user://core_frame_io_%d.json"%Time.get_ticks_usec()
	save.save_path = path
	var times: Array[int] = []
	for i in range(3):
		c["probe_revision"] = i
		t = Time.get_ticks_usec()
		if not save.queue_autosave(c):
			push_error("Unable to enqueue save")
			quit(1)
			return
		print("SNAPSHOT_US ",Time.get_ticks_usec()-t)
		if not save._finish_autosave(true):
			push_error("Unable to write save")
			quit(1)
			return
		times.append(Time.get_ticks_usec()-t)
	print("SAVE_TOTAL_US ",times)
	print("SAVE_BYTES ",FileAccess.open(path,FileAccess.READ).get_length())
	assert(int(save._read(path)["probe_revision"])==2 and not FileAccess.file_exists(path+".bak"))
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	save.free()
	print("PASS benchmark")
	quit()
