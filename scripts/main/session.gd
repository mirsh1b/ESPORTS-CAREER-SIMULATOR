extends Node

const State = preload("res://scripts/main/state.gd")

var scene: State
var _log_writer: Thread
var _log_lines: Array[String]=[]


func _init(parent_scene: State) -> void:
	scene = parent_scene
	set_process(false)

# A slow console or log file must not extend the frame being measured.
# Only a detached batch of strings crosses threads, never the scene.
static func _write_stalls(lines: Array[String]) -> void:
	for line in lines: print(line)

func _process(_delta: float) -> void:
	if _log_writer!=null:
		if _log_writer.is_alive(): return
		_log_writer.wait_to_finish()
		_log_writer=null
	if _log_lines.is_empty():
		set_process(false)
		return
	var lines:=_log_lines
	_log_lines=[]
	_log_writer=Thread.new()
	if _log_writer.start(_write_stalls.bind(lines),Thread.PRIORITY_LOW)!=OK:
		_log_writer=null
		_write_stalls(lines)

func _exit_tree() -> void:
	if _log_writer!=null:
		_log_writer.wait_to_finish()
		_log_writer=null
	_write_stalls(_log_lines)
	_log_lines.clear()
	set_process(false)

func _on_save_finished(path: String, _success: bool) -> void:
	if path == SaveManager.save_path and scene.startup_complete and not scene.closing_career:
		scene._refresh_time_controls()

func _note_ui_stall(stage: String, started: int) -> void:
	var elapsed:=Time.get_ticks_usec()-started
	if elapsed<35000: return
	var now:=Time.get_ticks_msec()
	if now-int(scene._ui_stall_last_log.get(stage,-5000))<5000: return
	scene._ui_stall_last_log[stage]=now
	var paused := not scene.clock_running
	if scene.clock_controls.dm_clock_active() and not scene.dm_waiting:
		var state: Variant = scene.career.get("cybershoke")
		var visit: Variant = state.get("session") if state is Dictionary else null
		# A confirmed visit owns its pause separately from the world clock.
		# open_live creates the cursor; finish removes it before archiving.
		if visit is Dictionary and visit.get("live_ticks") is int:
			paused = scene.dm_paused
	_log_lines.append("[FTL frame] %s %.1f ms | page=%s | paused=%s"%[stage,float(elapsed)/1000.0,scene.active_page,str(paused)])
	set_process(true)

func _sample_runtime_memory() -> bool:
	if not is_instance_valid(scene.memory_watch) or scene.career.is_empty(): return false
	if not scene.memory_watch.wants_sample(int(scene.career.get("day",1))): return false
	var started:=Time.get_ticks_usec()
	var bytes:=0
	var entries:=0
	for metric in [State.VisualAssets.cache_metrics(),State.VisualKit.cache_metrics(),State.MemoryNativeIcons.cache_metrics(),State.MemoryBrowserArt.cache_metrics(),State.MemoryPortraits.cache_metrics(),State.MemoryDMArt.cache_metrics()]:
		bytes+=int(metric.get("estimated_bytes",0))
		entries+=int(metric.get("entries",0))
	scene.memory_watch.observe(scene.career,SaveManager.active_slot,scene.active_page,bytes,entries,State.Chronicle.cache_metrics())
	_note_ui_stall("memory_probe",started)
	return true

func get_autosave_interval_minutes() -> int:
	return scene.autosave_interval_minutes

func set_autosave_interval_minutes(minutes: int) -> void:
	if not State.GameSettings.valid_autosave_interval(minutes) or minutes==scene.autosave_interval_minutes or scene.closing_career or scene.close_requested: return
	if State.GameSettings.save_autosave_interval_minutes(minutes,scene.settings_path)!=OK:
		push_warning("Не удалось сохранить интервал автосохранения.")
		return
	_update_autosave_deadline(minutes)

func _update_autosave_deadline(minutes: int) -> void:
	if minutes==scene.autosave_interval_minutes: return
	scene.autosave_interval_minutes=minutes
	# A preference change starts one fresh wall-clock window, never a save
	# or backlog replay. Already owned writes/explicit exits keep their path.
	if scene.startup_complete and scene.next_autosave_ms>0:
		scene.next_autosave_ms=State.GameSettings.autosave_next_after(Time.get_ticks_msec(),scene.autosave_interval_minutes)

# Only this path admits gameplay checkpoints. Its callers are settled
# boundaries: the idle main loop and completed planner/DM steps.
func _periodic_checkpoint(before_capture: Callable = Callable()) -> bool:
	if not scene.startup_complete or scene.career.is_empty() or scene.closing_career or scene.close_requested or scene._close_save_failed or scene.get_tree().paused or scene.clock_step_active or scene._player_boundary_pending:
		return false
	if Engine.get_process_frames() <= scene._autosave_after_frame: return false
	# Never combine diagnostic sampling and a save snapshot in the same frame.
	if _sample_runtime_memory(): return true
	var now := Time.get_ticks_msec()
	if scene.next_autosave_ms <= 0 or now < scene.next_autosave_ms:
		return false
	# The deadline is absolute real time. Defer without copying while unsafe;
	# once admitted, even a failed attempt consumes this interval.
	if SaveManager.autosave_deferred(scene.career): return false
	scene.next_autosave_ms=State.GameSettings.autosave_next_after(now,scene.autosave_interval_minutes)
	if before_capture.is_valid(): before_capture.call()
	var started:=Time.get_ticks_usec()
	var queued:=SaveManager.queue_autosave(scene.career)
	_note_ui_stall("autosave_snapshot",started)
	if queued and is_instance_valid(scene.browser_shell):
		scene.browser_shell.flush_memory()
	return true

func _close_activity_label() -> String:
	if scene.match_busy:
		if scene.room_open: return "МАТЧ FACEIT · В ПРОЦЕССЕ"
		if not scene.pending_lobby.is_empty(): return "ПОДТВЕРЖДЕНИЕ МАТЧА"
		return "ПОИСК МАТЧА FACEIT"
	if scene.planner_running: return "ПЛАНИРОВЩИК КАРЬЕРЫ"
	if scene.clock_step_active: return "ШАГ ИГРОВОГО ВРЕМЕНИ"
	if scene.activity_busy and not scene.activity_name.is_empty(): return scene._t(scene.activity_name)
	return "ТЕКУЩАЯ АКТИВНОСТЬ"

func _show_exit_dialog() -> void:
	if is_instance_valid(scene.menu_return_confirmation):
		scene.menu_return_confirmation.hide()
		scene.menu_return_confirmation.queue_free()
	if not is_instance_valid(scene.exit_dialog):
		scene.exit_dialog = State.ExitDialogUI.new()
		scene.exit_dialog.name = "ExitDialog"
		scene.exit_dialog.connect("stay_requested",Callable(scene,"_cancel_pending_close"))
		scene.exit_dialog.connect("wait_requested",Callable(scene,"_wait_for_close"))
		scene.exit_dialog.connect("emergency_exit_requested",Callable(scene,"_request_emergency_exit"))
		scene.exit_dialog.connect("stay_after_save_changed",Callable(scene,"_set_stay_after_exit_save"))
		scene.exit_dialog.connect("force_exit_requested",Callable(scene,"_request_force_exit"))
		scene.add_child(scene.exit_dialog)
	scene.exit_dialog.call("set_activity_label",_close_activity_label())
	if not scene.exit_dialog.visible:
		scene.exit_dialog.call("popup_centered")

func _wait_for_close() -> void:
	if scene._close_save_failed:
		scene._close_save_failed = false
		Soundtrack.call_deferred("request_quit")

func _cancel_pending_close() -> void:
	if scene.closing_career or (not scene.close_requested and not scene._close_save_failed):
		return
	scene.dm_session.capture_elapsed()
	scene.close_requested = false
	scene._close_save_failed = false
	scene.planner_cancel = false
	scene.dm_stop = false
	if scene.close_restore_valid:
		scene.clock_running = scene.close_restore_clock_running
		scene.clock_accumulator = scene.close_restore_clock_accumulator
		if scene._playing_room(): scene.room_paused = scene.close_restore_room_paused
	scene.close_restore_valid = false
	if is_instance_valid(scene.exit_dialog): scene.exit_dialog.hide()
	scene._refresh_time_controls()

func _set_stay_after_exit_save(value: bool) -> void:
	if scene.closing_career: scene._stay_after_exit_save=value

func _request_force_exit() -> void:
	if not scene.closing_career or not is_instance_valid(scene.exit_dialog) or not scene.exit_dialog.visible: return
	# Only a second explicit click in the modal reaches this path. Never try
	# to join a potentially stalled writer and never remove recovery files.
	if OS.kill(OS.get_process_id())!=OK:
		scene.exit_dialog.call("set_force_failure")

func show_close_finalizing() -> void:
	if is_instance_valid(scene.exit_dialog):
		scene.exit_dialog.call("set_save_result",{"saved":true,"recoverable":true})

func _request_emergency_exit() -> void:
	Soundtrack.call("request_emergency_quit")

func prepare_close() -> bool:
	if scene._return_checkpoint_ready: return true
	if scene._returning_to_menu:
		scene._quit_after_return = true
		return false
	if scene.closing_career: return false
	if not scene.startup_complete or scene.career.is_empty(): return true
	var studio := scene.get_node_or_null("DrillStudio")
	if is_instance_valid(studio) and studio.has_method("close_for_exit"):
		# The editor applies synchronously to the live career. Release its
		# pause before this normal exit takes ownership of the final write.
		studio.call("close_for_exit")
	scene._close_save_failed = false
	# Searches and unstarted role selection can be cancelled safely.
	# Do not rebuild a page just before saving and quitting.
	if scene.match_busy and (not scene.room_open or scene.role_selecting):
		scene._cancel_search(false)
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.clock_step_active:
		if not scene.close_requested:
			scene.close_restore_clock_running = scene.clock_running
			scene.close_restore_clock_accumulator = scene.clock_accumulator
			scene.close_restore_room_paused = scene.room_paused
			scene.close_restore_valid = true
		scene.clock_running = false
		scene.clock_accumulator = 0.0
		scene.dm_session.capture_elapsed()
		scene.close_requested = true
		if scene.planner_running:
			scene.planner_cancel = true
		if scene.activity_name == "DEATHMATCH":
			scene.dm_stop = true
		if scene._playing_room():
			scene.room_paused = false
		_show_exit_dialog()
		return false
	if not scene.close_restore_valid:
		scene.close_restore_clock_running = scene.clock_running
		scene.close_restore_clock_accumulator = scene.clock_accumulator
		scene.close_restore_room_paused = scene.room_paused
		scene.close_restore_valid = true
	scene.clock_running = false
	scene.clock_accumulator = 0.0
	scene.close_requested = false
	scene._stay_after_exit_save = false
	scene.closing_career = true
	# Use the existing single-writer queue for the final verified snapshot.
	# The career is frozen, but the renderer keeps running during compression.
	var tree := scene.get_tree()
	var previous_input := tree.root.gui_disable_input
	_show_exit_dialog()
	scene.exit_dialog.call("set_saving",false)
	# Stop ordinary page timers and gameplay before the first capture slice.
	# The exit CanvasLayer processes when paused, including Stay and force-exit.
	var previous_pause:=tree.paused
	var previous_tint:=scene.modulate
	tree.paused=true
	# Cull the settled workspace without hiding controls or disturbing focus.
	# The independent exit layer stays live even on a large match page.
	scene.modulate.a=0.0
	# The apartment has a separate canvas and an always-updating 3D viewport.
	# Keep its last frame while the exit dialog and save slices are running.
	var layer:=scene.get_node_or_null("ApartmentLayer")
	var room:=layer.find_child("ApartmentWorld",true,false) as SubViewport if layer else null
	var updates:=room.render_target_update_mode if room else SubViewport.UPDATE_DISABLED
	if room: room.render_target_update_mode=SubViewport.UPDATE_DISABLED
	await tree.process_frame
	var saved:=false
	if await SaveManager.queue_settled_save(scene.career,Callable(scene.exit_dialog,"set_write_stage") if is_instance_valid(scene.exit_dialog) else Callable()):
		var progress:=Callable()
		if is_instance_valid(scene.exit_dialog):
			scene.exit_dialog.call("set_writing")
			progress=Callable(scene.exit_dialog,"set_write_stage")
		saved=await SaveManager.flush_queued_saves(progress)
	if not saved or scene._stay_after_exit_save:
		if is_instance_valid(room): room.render_target_update_mode=updates
		scene.modulate=previous_tint
		tree.paused=previous_pause
	if saved and is_instance_valid(scene.browser_shell):
		scene.browser_shell.flush_memory()
	if scene._stay_after_exit_save:
		scene._stay_after_exit_save = false
		scene.closing_career = false
		scene.close_requested = false
		scene._close_save_failed = false
		if scene.close_restore_valid:
			scene.clock_running = scene.close_restore_clock_running
			scene.clock_accumulator = scene.close_restore_clock_accumulator
			if scene._playing_room(): scene.room_paused = scene.close_restore_room_paused
		scene.close_restore_valid = false
		scene.planner_cancel = false
		scene.dm_stop = false
		tree.root.gui_disable_input = previous_input
		if is_instance_valid(scene.exit_dialog): scene.exit_dialog.hide()
		scene._refresh_time_controls()
		if not saved: State.CareerModal.notice(scene,"Ошибка сохранения","Карьера осталась открытой. Новая контрольная точка не подтверждена.",true)
		return false
	if saved: return true
	tree.root.gui_disable_input = previous_input
	scene.closing_career = false
	scene._close_save_failed = true
	_show_exit_dialog()
	scene.exit_dialog.call("set_save_failure")
	return false

func begin_emergency_close() -> void:
	if not scene.startup_complete or scene.career.is_empty():
		return
	# Freeze new work. This explicitly requested exit abandons unfinished
	# gameplay, not any already-started atomic file replacement.
	if scene.match_busy and (not scene.room_open or scene.role_selecting):
		scene._cancel_search(false)
	scene.clock_running = false
	scene.clock_accumulator = 0.0
	scene.close_requested = true
	if scene.planner_running:
		scene.planner_cancel = true
	if scene.activity_name == "DEATHMATCH":
		scene.dm_stop = true
	if scene._playing_room():
		scene.room_paused = true
	scene.closing_career = true
	scene._stay_after_exit_save = false
	_show_exit_dialog()
	scene.exit_dialog.call("set_saving")

func finish_emergency_close() -> void:
	# Do not snapshot the unfinished live career. Allow an already-started
	# checkpoint to complete using the original atomic writer.
	await SaveManager.flush_queued_saves()

# Exit is a deliberate action in Settings, not a navigation shortcut.
func _confirm_return_to_menu() -> void:
	if scene.closing_career or scene.close_requested or scene._close_save_failed: return
	if scene.active_page!="MENU" or scene.faceit_workspace or scene.match_busy or scene.activity_busy or scene.planner_running or scene.clock_step_active: return
	_confirm_session_end(false)

func _confirm_quit_game() -> void:
	if scene.closing_career or scene.close_requested or scene._close_save_failed or scene.active_page!="MENU": return
	_confirm_session_end(true)

func _confirm_session_end(quit_game: bool) -> void:
	if is_instance_valid(scene.menu_return_confirmation): return
	var dialog := State.CareerModal.new()
	dialog.fit_content=true
	scene.menu_return_confirmation=dialog
	dialog.name="CareerExitConfirmation"
	dialog.eyebrow_text="КАРЬЕРА / ЗАВЕРШЕНИЕ СЕССИИ"
	dialog.heading_text="Закрыть игру?" if quit_game else "Вернуться в главное меню?"
	dialog.message_text="Игра безопасно завершит текущую сессию и проверит запись карьеры. Если сохранение не удастся, появится сообщение об ошибке." if quit_game else "Сохраним карьеру и откроем главное меню. Все остальные карьеры останутся на диске."
	dialog.accept_text="Сохранить и закрыть" if quit_game else "Сохранить и выйти"
	dialog.cancel_text="Остаться в игре"
	dialog.confirmed.connect(func():
		dialog.queue_free()
		if quit_game: Soundtrack.call("request_quit")
		else: _return_to_menu())
	dialog.canceled.connect(dialog.queue_free)
	scene.add_child(dialog)
	dialog.popup_centered()

func _return_to_menu() -> void:
	if scene.closing_career or scene.close_requested or scene._close_save_failed: return
	if scene.activity_busy or scene.planner_running or scene.clock_step_active:
		State.CareerModal.notice(scene,"Активность не завершена","Сначала заверши текущую активность, затем возвращайся в главное меню.")
		return
	if scene.match_busy:
		State.CareerModal.notice(scene,"Матч ещё идёт","Сначала заверши матч или отклони найденную игру.")
		return
	# Freeze the settled session and use the same verified writer as OS close.
	var tree := scene.get_tree()
	var previous_input := tree.root.gui_disable_input
	var previous_clock := scene.clock_running
	var previous_accumulator := scene.clock_accumulator
	scene._returning_to_menu = true
	scene._stay_after_exit_save = false
	scene.closing_career = true
	scene.clock_running = false
	scene.clock_accumulator = 0.0
	_show_exit_dialog()
	scene.exit_dialog.call("set_saving",false,true)
	# The modal owns input while the career is frozen. A viewport-wide lock
	# would also block the exit/recovery buttons.
	# Match OS close: capture the settled world in slices instead of cloning
	# the entire mutable career for a live social-event save.
	var previous_pause:=tree.paused
	var previous_tint:=scene.modulate
	tree.paused=true
	scene.modulate.a=0.0
	await tree.process_frame
	var saved := false
	if await SaveManager.queue_settled_save(scene.career,Callable(scene.exit_dialog,"set_write_stage") if is_instance_valid(scene.exit_dialog) else Callable()):
		var progress:=Callable()
		if is_instance_valid(scene.exit_dialog):
			scene.exit_dialog.call("set_writing")
			progress=Callable(scene.exit_dialog,"set_write_stage")
		saved = await SaveManager.flush_queued_saves(progress)
	# Menu shares this SceneTree. Restore on success, failure and Stay.
	scene.modulate=previous_tint
	tree.paused=previous_pause
	if saved and is_instance_valid(scene.browser_shell):
		scene.browser_shell.flush_memory()
	if scene._stay_after_exit_save:
		scene._stay_after_exit_save = false
		scene._returning_to_menu = false
		scene._quit_after_return = false
		scene.closing_career = false
		scene.clock_running = previous_clock
		scene.clock_accumulator = previous_accumulator
		tree.root.gui_disable_input = previous_input
		if is_instance_valid(scene.exit_dialog): scene.exit_dialog.hide()
		scene._refresh_time_controls()
		if not saved: State.CareerModal.notice(scene,"Ошибка сохранения","Карьера осталась открытой. Новая контрольная точка не подтверждена.",true)
		return
	if saved and scene._quit_after_return:
		scene._return_checkpoint_ready = true
		scene._returning_to_menu = false
		Soundtrack.call("request_quit")
		return
	if saved:
		var changed := tree.change_scene_to_file("res://scenes/menu.tscn")
		if changed == OK:
			tree.root.gui_disable_input = previous_input
			return
	scene._returning_to_menu = false
	scene._quit_after_return = false
	scene.closing_career = false
	scene.clock_running = previous_clock
	scene.clock_accumulator = previous_accumulator
	tree.root.gui_disable_input = previous_input
	if is_instance_valid(scene.exit_dialog): scene.exit_dialog.hide()
	State.CareerModal.notice(scene,"Ошибка возврата в меню" if saved else "Ошибка сохранения","Карьера сохранена, но меню не открылось." if saved else "Не удалось подтвердить новую запись. Последняя проверенная копия не удаляется. Попробуй ещё раз.",true)
	scene._refresh_time_controls()
