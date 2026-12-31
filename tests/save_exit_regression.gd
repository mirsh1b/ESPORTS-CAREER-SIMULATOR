extends SceneTree
const Clock = preload("res://scripts/career_calendar.gd")
const Data = preload("res://scripts/game_data.gd")
const Choice = preload("res://scripts/role_choice.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")
const Save = preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	call_deferred("_run")

func _check_failed_checkpoint() -> void:
	var save := Save.new()
	var folder := "user://qa_retry_%d" % Time.get_ticks_usec()
	var blocker := FileAccess.open(folder,FileAccess.WRITE)
	assert(blocker!=null)
	blocker.store_string("not a directory")
	blocker.close()
	save.save_path = folder.path_join("career.json")
	var c := {"player_name":"RetryQA","elo":650,"day":1,"history":"NPC history".repeat(110000)}
	assert(save.queue_autosave(c))
	assert(not save._finish_autosave(true),"A failed write must be reported")
	assert(save.has_save_failure())
	assert(not save.queue_autosave(c),"Respect retry backoff")
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))==OK)
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	# Advance the retry deadline without sleeping in CI.
	save._failed_saves[save.save_path]=Time.get_ticks_msec()-1
	c["day"]=2
	assert(save.retry_due() and save.queue_autosave(c))
	c["day"]=3
	assert(save._finish_autosave(true))
	assert(not save.has_save_failure())
	assert(int(save._read(save.save_path)["day"])==2,"Retry must own a snapshot of the latest career")
	assert(save.save_career(c))
	assert(int(save._read(save.save_path)["day"])==3)
	assert(not FileAccess.file_exists(save.save_path+".bak"))
	save.free()
	print("PASS: failed checkpoint, retry backoff, snapshot isolation and newest final save")

func _check_exit_modal() -> void:
	var modal := (load("res://scripts/exit_dialog.gd") as Script).new() as CanvasLayer
	root.add_child(modal)
	modal.call("popup_centered")
	modal.call("set_saving",false)
	await process_frame
	var stay := modal.find_child("ExitStay",true,false) as Button
	var wait_button := modal.find_child("ExitWait",true,false) as Button
	var emergency := modal.find_child("ExitEmergency",true,false) as Button
	assert(stay.is_visible_in_tree() and not stay.disabled)
	assert(wait_button.is_visible_in_tree() and not wait_button.disabled)
	assert(emergency.is_visible_in_tree() and not emergency.disabled)
	assert(not root.gui_disable_input)
	stay.pressed.emit()
	assert(bool(modal.get("_stay_after")) and modal.visible)
	wait_button.pressed.emit()
	assert(not bool(modal.get("_stay_after")) and modal.visible)
	emergency.pressed.emit()
	assert(bool(modal.get("_force_armed")) and modal.visible)
	wait_button.pressed.emit()
	assert(not bool(modal.get("_force_armed")))
	modal.call("set_saving",true)
	assert(not stay.is_visible_in_tree() and emergency.is_visible_in_tree() and not emergency.disabled)
	modal.queue_free()
	await process_frame

func _run() -> void:
	await _check_exit_modal()
	_check_failed_checkpoint()
	var saves := root.get_node("SaveManager")
	var path := "user://qa_close_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	var fresh := Data.fresh_career()
	Choice.choose(fresh,"RIFLER")
	fresh["player_name"] = "CloseQA"
	fresh["day"] = 7
	Clock.state(fresh)["minute"] = 600
	assert(saves.call("save_career",fresh))
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	current_scene = game
	await process_frame
	var boot_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=boot_deadline:
			push_error("Career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
	assert(game.get("startup_complete"))
	var apartment:=CanvasLayer.new()
	apartment.name="ApartmentLayer"
	game.add_child(apartment)
	var view:=SubViewport.new()
	view.name="ApartmentWorld"
	apartment.add_child(view)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	game.call_deferred("_set_stay_after_exit_save",true)
	assert(not await game.call("prepare_close"))
	assert(not paused and view.render_target_update_mode==SubViewport.UPDATE_ALWAYS)
	print("PASS: stay after save restores apartment rendering")
	var live: Dictionary = game.get("career")
	Clock.state(live)["minute"] = 609
	Queue.begin_human(live,[],609)
	Queue.reserve_human(live,{"ours":[{"id":"you"},{"id":"npc_0001"}],"theirs":[{"id":"npc_0002"}]},true)
	game.set("match_busy",true)
	game.set("room_open",true)
	game.set("role_selecting",true)
	game.set("pending_lobby",{"ours":[{"id":"you"}],"theirs":[]})
	var old_matches: int = int(live.get("matches",0))
	root.get_node("Soundtrack").call("request_quit")
	assert(view.render_target_update_mode==SubViewport.UPDATE_DISABLED)
	var close_deadline := Time.get_ticks_msec()+120000
	while (not paused or not root.gui_disable_input) and Time.get_ticks_msec()<close_deadline:
		await process_frame
	assert(paused,"Final checkpoint did not complete")
	assert(not game.get("match_busy") and not game.get("room_open") and not game.get("role_selecting"),"Closing must release an unstarted match")
	assert(Queue.state(live)["human"].is_empty())
	assert(int(live.get("matches",0))==old_matches)
	var disk: Dictionary = saves.call("_read",path)
	assert(int(disk["calendar"]["minute"])==609 and int(disk.get("matches",0))==old_matches)
	assert(root.gui_disable_input and paused,"No input or gameplay may mutate the final snapshot during audio teardown")
	print("PASS: unstarted match released, latest career saved, input frozen before exit")
	# Soundtrack.request_quit must exit normally even with the tree paused.
