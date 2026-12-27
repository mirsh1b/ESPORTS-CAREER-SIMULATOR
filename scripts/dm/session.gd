extends Node

const ClockRates = preload("res://scripts/clock/rates.gd")
const DMProgress = preload("res://scripts/dm_progress.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Views = preload("res://scripts/career_ui/views.gd")
const DMLive = preload("res://scripts/dm_live.gd")
const DMTrail = preload("res://scripts/dm_view/trail.gd")
const DM_MINUTE_TICKS := DMTrail.TICKS_PER_MINUTE
const DM_PACKET_TICKS := DMTrail.WINDOW
const DM_TICK_USEC := 1000000.0/DMTrail.HZ
const DM_COMPRESSED_STEP_SECONDS := 1.2

var ui: Control
var _dm_mark_usec := -1
var _dm_due_usec := 0.0
var roster_mode := false
var _dm_roster_speed := 1.0
var _dm_fast_credit_usec := 0.0


func _init(scene: Control) -> void:
	ui = scene


func leave_pressed() -> void:
	if not ui._dm_clock_button_defocused(): leave()


func leave() -> void:
	capture_elapsed()
	ui.dm_stop = true
	if ui.dm_waiting and ui.clock_controls.dm_clock_active():
		DM.release_queued_seat(ui.career,ui.dm_server)
	ui._refresh_time_controls()


# The host owns the mode for this visit, not a particular viewport instance.
func roster_selected(active: Dictionary) -> bool:
	# A stale/restored observer never counts as a request to watch in 3D.
	if not ui.clock_controls.dm_clock_active() or not active.has("live_ticks"): return true
	return roster_mode or not is_same(active,ui.career.get("cybershoke",{}).get("session",{}))


func switch_view(active: Dictionary,roster: bool) -> bool:
	if not ui._dm_clock_available() or ui.dm_waiting or not active.has("live_ticks"): return false
	if not is_same(active,ui.career.get("cybershoke",{}).get("session",{})): return false
	if roster==roster_mode: return true
	capture_elapsed()
	roster_mode = roster
	_dm_fast_credit_usec = 0.0
	# A visible arena always starts at ×1. Do not silently resume an old
	# fast-forward when reopening the roster with the clock still running.
	ui.dm_speed = _dm_roster_speed if roster and ui.dm_paused and ui.clock_controls.dm_speed_supported(_dm_roster_speed) else 1.0
	ui.clock_playback.clock_control_feedback()
	return true


func saved_roster_speed(active: Dictionary) -> float:
	if not roster_mode or ui.dm_waiting or not ui._dm_clock_available(): return -1.0
	if not active.has("live_ticks") or not is_same(active,ui.career.get("cybershoke",{}).get("session",{})): return -1.0
	return _dm_roster_speed if _dm_roster_speed!=ui.dm_speed and ui.clock_controls.dm_speed_supported(_dm_roster_speed) else -1.0


func restore_roster_speed(active: Dictionary) -> void:
	var preferred := saved_roster_speed(active)
	if preferred>=0.0: ui._clock_speed_pressed(preferred,true)


# Queue only: keep the ordinary compressed calendar until we actually join.
func wait_step(server: int) -> bool:
	var remaining: float = DM_COMPRESSED_STEP_SECONDS*maxf(0.05,ui.match_pacing_scale)
	while remaining>0.0 or ui.dm_paused:
		await ui.get_tree().process_frame
		if ui.dm_stop or ui.close_requested or ui.closing_career or not ui.clock_controls.dm_clock_active() or not DM.owns_queued_seat(ui.career,server):
			return false
		if not ui.dm_paused:
			remaining -= ui.get_process_delta_time()*ui.dm_speed
	return not ui.dm_stop and not ui.close_requested


# Sample at the old rate BEFORE every speed, pause or exit edge. Monotonic
# time also accounts for cooperative world/checkpoint work between frames;
# engine frame delta can be capped on a stall. No tab or renderer owns time.
func capture_elapsed() -> void:
	if _dm_mark_usec<0: return
	var now := Time.get_ticks_usec()
	var elapsed := now-_dm_mark_usec
	_dm_mark_usec = now
	if ui.dm_paused or ui.dm_stop or ui.close_requested or ui.closing_career: return
	var scaled: float = elapsed*ui.dm_speed/maxf(0.05,ui.match_pacing_scale)
	if not roster_mode:
		_dm_due_usec += scaled
	elif ui.dm_speed!=ClockRates.CLOCK_MAX_SPEED:
		# Compressed time is a work allowance, not a second clock or a debt
		# to replay after returning to 3D. Preserve sub-pulse credit only.
		var rate := DM.STEP*60.0/DM_COMPRESSED_STEP_SECONDS
		_dm_fast_credit_usec = minf(_dm_fast_credit_usec,2.0*DM_TICK_USEC)+scaled*rate


# All viewing rates spend the same elapsed-time debt in 100 ms tick
# pairs. Finish each 12-tick packet before starting the next one.
# Neither a slow frame nor a page change can replace overdue simulation.
func run_live(active: Dictionary) -> bool:
	_dm_due_usec = 0.0
	_dm_mark_usec = Time.get_ticks_usec()
	var ok := true
	var ended := DMProgress.target_reached(active)
	while ok and not ended:
		await ui.get_tree().process_frame
		if ui.closing_career or not ui.clock_controls.dm_clock_active(): break
		capture_elapsed()
		var draining: bool = ui.dm_stop or ui.close_requested
		if ui.dm_paused and not draining: continue
		if draining and _dm_due_usec<DM_TICK_USEC: break
		# Leave drains earned real time only. Fast-forward offers several
		# receipts per frame, still through the identical fixed-tick writer.
		var fast := roster_mode and not draining
		var unlimited: bool = fast and ui.dm_speed==ClockRates.CLOCK_MAX_SPEED
		# ×32 needs 320 ticks/s. A single packet per frame would cap
		# playback below ×32 even at 25 FPS. Allow up to two packets'
		# worth of pairs, still bounded by real debt and the frame budget.
		var quick_watch: bool = not roster_mode and ui.dm_speed>4.0
		var deadline := Time.get_ticks_usec()+(8000 if fast or quick_watch else 2000)
		var budget: int = DM_PACKET_TICKS if quick_watch else (3 if ui.dm_speed<=4.0 else 6)
		var panels_dirty := false
		var pending_receipts := 0
		while true:
			var available := _dm_due_usec+(_dm_fast_credit_usec if fast else 0.0)
			if not unlimited and available<DM_TICK_USEC: break
			var cursor := int(active.get("live_ticks",0))
			var ticks := mini(2,DM_PACKET_TICKS-cursor%DM_PACKET_TICKS)
			if not unlimited and available<DM_TICK_USEC*ticks:
				if not draining: break
				ticks = 1 # flush the last elapsed tenth on an explicit exit
			ok = DMLive.live_pulse(ui.career,ticks)
			if not ok: break
			var played := int(active["live_ticks"])
			# Final energy can leave exactly one affordable tick.
			var consumed := played-cursor
			if consumed<=0 or consumed>ticks:
				ok = false
				break
			var cost := DM_TICK_USEC*consumed
			if fast and not unlimited:
				_dm_fast_credit_usec = maxf(0.0,_dm_fast_credit_usec-maxf(0.0,cost-_dm_due_usec))
			_dm_due_usec = maxf(0.0,_dm_due_usec-cost)
			ui.dm_lag_seconds = maxf(0.0,(_dm_due_usec-2.0*DM_TICK_USEC)/1000000.0)
			ended = bool(active.get("spent",false))
			# Crossing a whole session second is independent of 1.2 s score
			# packets, minute settlement and whether the 3D viewport is visible.
			if int(active.elapsed_ticks)%DMTrail.HZ<consumed:
				panels_dirty = true
			if played%DM_PACKET_TICKS==0:
				pending_receipts += 1
				# Deliver well before Ledger.MAX_SLICES; patch the Tree only once
				# per frame. Never carry a pending receipt across a world yield.
				if pending_receipts>=4 or played==DM_MINUTE_TICKS:
					Views.DMUI.sync_arena(ui,played==DM_MINUTE_TICKS)
					pending_receipts = 0
			if played==DM_MINUTE_TICKS:
				panels_dirty = false
				ok = DMLive.live_minute(ui.career)
				if not ok: break
				ui.dm_lobby.remember_dm_setup(active)
				# Exactly one session minute is complete. This cooperative
				# path also refreshes CYBERSHOKE once if it is visible.
				await ui._advance_clock(1,true,[],true)
				if ui.closing_career: break
				# Check the next minute once, never on a frame or HUD refresh.
				ended = ended or DMProgress.target_reached(active) or not DMLive.live_reason(ui.career).is_empty()
				await ui.get_tree().process_frame
				if not ui.closing_career: ui._periodic_checkpoint()
				break
			if ended or (not fast and not quick_watch and played%DM_PACKET_TICKS==0): break
			budget -= 1
			if (not fast and budget<=0) or Time.get_ticks_usec()>=deadline: break
		if panels_dirty:
			var minute := int(ui.career["calendar"]["minute"])
			ui.clock_controls.refresh_global_time_status(minute,false,minute>=Calendar.NIGHT or minute<Calendar.MORNING)
		if pending_receipts>0 or (fast and panels_dirty):
			Views.DMUI.sync_arena(ui)
		if ui.closing_career or not ui.clock_controls.dm_clock_active(): break
	_dm_mark_usec = -1
	_dm_due_usec = 0.0
	ui.dm_lag_seconds = 0.0
	if ui.closing_career or not ui.clock_controls.dm_clock_active(): return false
	var flushed := DMLive.live_flush(ui.career)
	if flushed: Views.DMUI.sync_arena(ui,true,ok and not ui.close_requested)
	return ok and flushed


# An earned final callout may finish on the immediate DM results page, but
# never follows the user into another server, page, activity or visit.
func voice_tail_visible(source: Dictionary,visit: int) -> bool:
	if visit<=0 or not ui.startup_complete or ui.close_requested or ui.closing_career or not is_same(ui.career,source): return false
	if ui.active_page!="CYBERSHOKE" or ui.dm_tab!="SERVERS" or ui.dm_waiting: return false
	var window: Window = ui.get_window()
	if not is_instance_valid(window) or not window.has_focus() or window.mode==Window.MODE_MINIMIZED: return false
	if ui.activity_busy and ui.activity_name!="DEATHMATCH": return false
	var state: Dictionary = ui.career.get("cybershoke",{})
	var active: Dictionary = state.get("session",{})
	if not active.is_empty():
		# dm_server is only the selected scoreboard. The visible arena
		# owns the live visit even if another server was last browsed there.
		return ui.clock_controls.dm_clock_active() and not roster_mode and not ui.dm_paused and int(active.get("live_visit",0))==visit
	var shown: Dictionary = state.get("last_session",{})
	return int(shown.get("live_visit",0))==visit and int(shown.get("server",-1))==ui.dm_server


func enter(pro: bool = false) -> void:
	if not await ui._await_player_boundary(): return
	if ui.clock_step_active:
		if not await ui.clock_idle.await_idle_clock_boundary(): return
	if ui.aim_cups.booking_prompt(DM.STEP,Callable(ui,"_dm_enter").bind(pro)): return
	if not ui.startup_complete or ui.match_busy or ui.activity_busy or ui.planner_running or not DM.reason(ui.career).is_empty():
		return
	DM.sync(ui.career,DM.stamp(ui.career),ui.party_ids)
	if pro:
		if DM.tier(ui.career)!="ELITE":
			return
		var candidate := -1
		for i in range(DM.MAPS.size()):
			if DM.has_pro(ui.career,i) and (candidate<0 or DM.can_join(ui.career,i)):
				candidate = i
				if DM.can_join(ui.career,i):
					break
		if candidate<0:
			ui.dm_notice = "Про-игроков сейчас нет онлайн"
			Views.DMUI.refresh(ui)
			return
		ui.dm_server = candidate
	ui.clock_running = false
	ui.clock_accumulator = 0.0
	ui.activity_busy = true
	ui.activity_name = "DEATHMATCH"
	ui.activity_progress = 0
	ui._leave_party_for_activity()
	ui.dm_stop = false
	# Queueing is an active wait, not a paused session. The normal DM
	# pacing and calendar still own every elapsed minute.
	ui.dm_paused = false
	ui.dm_speed = 1.0
	roster_mode = false
	_dm_roster_speed = 1.0
	_dm_fast_credit_usec = 0.0
	ui.dm_notice = ""
	ui.dm_tab = "SERVERS"
	ui.dm_waiting = not DM.can_join(ui.career,ui.dm_server)
	# activity_busy is acquired before queuing and held through finalization.
	# No other _dm_enter can mint a new request while this one is still alive.
	var waited_for_seat: bool = ui.dm_waiting
	var waiting_server: int = ui.dm_server
	if waited_for_seat:
		if not DM.queue(ui.career,waiting_server): ui.dm_stop = true
	ui._show_page("CYBERSHOKE")
	var wait_minutes := 0
	while ui.dm_waiting and not ui.dm_stop and not ui.close_requested and not ui.closing_career and DM.owns_queued_seat(ui.career,waiting_server):
		if (pro and (DM.tier(ui.career)!="ELITE" or not DM.has_pro(ui.career,ui.dm_server))) or not DM.reason(ui.career).is_empty():
			break
		# No artificial timeout: wait for an actual slot, player cancellation
		# or a real activity restriction. Manual pause/speed remain available.
		if DM.can_join(ui.career,ui.dm_server):
			ui.dm_waiting = false
			break
		if not await wait_step(waiting_server):
			break
		if not DM.owns_queued_seat(ui.career,waiting_server): break
		await ui._advance_clock(DM.STEP,false,[],true)
		wait_minutes += DM.STEP
		ui._periodic_checkpoint()
		ui.dm_notice = ("В очереди %d мин. · %s")%[wait_minutes,DM.tier(ui.career)]
		Views.DMUI.refresh(ui)
		if DM.can_join(ui.career,ui.dm_server):
			ui.dm_waiting = false
	# Canceling the close dialog may clear dm_stop, but must not restore a
	# seat explicitly canceled in this visit. Check before releasing it.
	var ticket_valid: bool = not waited_for_seat or (ui.dm_server==waiting_server and DM.owns_queued_seat(ui.career,waiting_server))
	if waited_for_seat: DM.release_queued_seat(ui.career,waiting_server)
	var joined: bool = ticket_valid and not ui.dm_stop and not ui.close_requested and not ui.closing_career and (not pro or (DM.tier(ui.career)=="ELITE" and DM.has_pro(ui.career,ui.dm_server))) and DM.join(ui.career,ui.dm_server,ui.dm_weapon,ui.dm_style)
	ui.dm_waiting = false
	if joined:
		# Start every real visit on the live roster, including queued and PRO
		# joins. Only a deliberate view switch changes this during the visit.
		roster_mode = true
		_dm_roster_speed = ui.dm_speed
		var active: Dictionary = DM.state(ui.career)["session"]
		var target := int(ui.get_meta("dm_target_minutes",0))
		active["target_minutes"] = target if target in DMProgress.DURATIONS else 0
		ui.dm_notice = ""
		var opened := DMLive.open_live(ui.career)
		ui._show_page("CYBERSHOKE")
		if opened:
			opened = await run_live(active)
		if ui.closing_career: return # emergency snapshot owns the career now
		var why := DMLive.live_reason(ui.career)
		var reached := DMProgress.target_reached(active)
		DM.SessionReport.mark_end(active,opened,why,reached,ui.close_requested,ui.dm_stop)
		var finished := DM.finish(ui.career)
		var home := int(finished.get("server",-1))
		if home>=0 and home<DM.MAPS.size(): ui.dm_server = home
		ui.dm_notice = Views.DMUI._why(ui,why) if not why.is_empty() else (("Лимит времени достигнут") if reached else ("Сессия завершена"))
		if not opened and why.is_empty(): ui.dm_notice = "Сессия прервана: не удалось подтвердить шаг сервера"
	else:
		ui.dm_notice = "Подключение отменено или нет места"
	ui.dm_stop = false
	ui.dm_paused = true
	ui.dm_speed = 1.0
	roster_mode = false
	_dm_roster_speed = 1.0
	_dm_fast_credit_usec = 0.0
	ui.activity_busy = false
	ui.activity_name = ""
	ui.activity_progress = 0
	if not SaveManager.stage_career(ui.career):
		ui.dm_notice += " · " + ("Ошибка сохранения")
	ui._show_page("CYBERSHOKE")


func set_speed(speed: float) -> void:
	capture_elapsed()
	if speed != ui.dm_speed:
		_dm_fast_credit_usec = 0.0
	ui.dm_speed = speed
	if roster_mode and not ui.dm_waiting:
		_dm_roster_speed = speed
