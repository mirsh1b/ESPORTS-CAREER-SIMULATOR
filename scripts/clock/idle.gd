extends Node

const ClockRates = preload("res://scripts/clock/rates.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const DM = preload("res://scripts/cybershoke.gd")
const IdleDisplayEnvelope = preload("res://scripts/idle_display_envelope.gd")
const MAX_BATCH_STEPS := 4
const MAX_BATCH_US := 4000
const IDLE_DISPLAY_BATCH := 3 # Display budget, never used to advance the career.

var ui: Control
var apartment_clock := false
# Read-only display cursor for committed idle time. Never saved or fed into game logic.
var _minute_shown := -1
var _minute_committed := -1
var _minute_start_us := 0
var _minute_next_us := 0
var _minute_spacing_us := 0
var _minute_sample_stamp := -1
var _minute_nominal_us := -1
var _minute_sample_frame := 0
var _minute_regular_us := 0
var _minute_window_us := 0
var _last_us := 0


func _init(scene: Control) -> void:
	ui = scene


func _ready() -> void:
	process_priority=-1
	_last_us=Time.get_ticks_usec()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_DISABLED,NOTIFICATION_EXIT_TREE]:
		_last_us=0

# Independent of the HUD process. Keep the FPS cap between finite deadlines,
# but service active worker joins and MAX steps between actual draws.
func _process(_delta: float) -> void:
	var now:=Time.get_ticks_usec()
	var elapsed:=float(now-_last_us)/1000000.0 if _last_us>0 else 0.0
	_last_us=now
	var maximum: bool=ui._max_clock_running()
	ui._max_pacing.update(maximum or ui.clock_step_active,maximum)
	tick(elapsed)

func paint(delta: float) -> void:
	if not ui.startup_complete or ui.career.is_empty():
		return
	if ui.closing_career or ui._close_save_failed:
		return
	# MAX can pump several worker completions between visible frames.
	# Do not consume confirmed minutes on iterations that cannot draw.
	if _minute_shown>=0 and (ui.clock_speed!=ClockRates.CLOCK_MAX_SPEED or RenderingServer.render_loop_enabled):
		draw_idle_minute()
	if ui._player_boundary_pending and not ui.close_requested: return
	if ui.activity_busy and ui.activity_name=="END DAY / SLEEP":
		ui.clock_morning.animate_morning_clock(delta)

func tick(delta: float) -> void:
	var quantum := 3
	if not _admit_step(delta,quantum): return
	if ui.clock_speed!=ClockRates.CLOCK_MAX_SPEED:
		run_clock_step(quantum,true)
		return
	# Share only spare time in this frame. A yielded step already hands
	# control back to the pump, which will admit the next transaction.
	var frame:=Engine.get_process_frames()
	var deadline:=Time.get_ticks_usec()+MAX_BATCH_US
	var career: Dictionary=ui.career
	for index in range(MAX_BATCH_STEPS):
		if index>0:
			if not is_inside_tree() or not can_process() or Engine.get_process_frames()!=frame: return
			if Time.get_ticks_usec()>=deadline or not is_same(career,ui.career): return
			if not ui.clock_running or ui.activity_busy or not ui._max_clock_running(): return
			if not _admit_step(0.0,quantum): return
		var stamp: int=ui._live_page_stamp()
		await run_clock_step(quantum,true)
		if not is_instance_valid(ui) or ui._live_page_stamp()!=stamp+quantum: return
		if posmod(stamp,1440)+quantum>=1440: return


func _admit_step(delta: float,quantum: int) -> bool:
	if not ui.startup_complete or ui.career.is_empty() or ui.closing_career or ui._close_save_failed: return false
	if ui._player_boundary_pending and not ui.close_requested: return false
	# Let the input state paint before starting a new step, autosave snapshot
	# or live-page rebuild. No simulation event is skipped; the accumulator
	# still belongs to the selected speed.
	if ui.clock_playback.clock_input_recent() and not ui.close_requested:
		return false
	# Count elapsed time before any return for a busy step, checkpoint or page.
	var other_activity: bool=ui.match_busy or ui.activity_busy or ui.planner_running
	var available:=not (other_activity or is_instance_valid(ui.role_choice_window) or ui.has_node("RestOptions"))
	var interval:=0.0
	if ui.clock_running and available and not ui.close_requested:
		# One real second per game minute at home. Keep the same ordered
		# calendar steps and never bank time while waiting for a decision.
		interval=float(quantum) if apartment_clock else ClockRates.step_interval(quantum,ui.clock_playback.normalize_ordinary_clock())
		if interval>0.0 and not (apartment_clock and ui.clock_step_active):
			ui.clock_accumulator=minf(ui.clock_accumulator+delta,interval*2.0)
	# Do not checkpoint or exit while a cooperative calendar mutation is in flight.
	if not other_activity and not ui.clock_step_active:
		if ui.close_requested:
			# Re-enter the shared OS-close path only once the active work settled.
			ui.get_node("/root/Soundtrack").call("request_quit")
			return false
		# Snapshot creation and a full page rebuild must not share a frame.
		var trace: bool=ui.clock_advance._profile_max and ui.clock_speed==ClockRates.CLOCK_MAX_SPEED and ui.clock_running
		var started:=Time.get_ticks_usec() if trace else 0
		var checkpoint: bool=ui._periodic_checkpoint()
		if trace:
			var metrics: Dictionary=ui.clock_advance.max_between_steps
			metrics["checkpoint_poll_us"]=int(metrics.get("checkpoint_poll_us",0))+Time.get_ticks_usec()-started
			if checkpoint: metrics["checkpoint_frames"]=int(metrics.get("checkpoint_frames",0))+1
		if checkpoint: return false
		ui.clock_advance.flush_max_hud()
	if not available or ui.clock_step_active:
		return false
	# A pending refresh must also drain when time is paused immediately after
	# a settlement, or after the player closes a filter/input popup.
	if not ui.clock_running:
		ui._flush_live_page_refresh()
		return false
	# MAX has a zero interval. Each iteration admits one ordered transaction.
	var trace_page: bool=ui.clock_advance._profile_max and ui.clock_speed==ClockRates.CLOCK_MAX_SPEED
	var page_start:=Time.get_ticks_usec() if trace_page else 0
	var refreshed: bool=ui._flush_live_page_refresh()
	if trace_page:
		var metrics: Dictionary=ui.clock_advance.max_between_steps
		metrics["page_us"]=int(metrics.get("page_us",0))+Time.get_ticks_usec()-page_start
		if refreshed: metrics["page_refreshes"]=int(metrics.get("page_refreshes",0))+1
	if refreshed: return false
	if ui.clock_accumulator < interval:
		return false
	ui.clock_accumulator -= interval
	return true


# Player requests stop the idle clock at its next committed boundary.
# Never begin another reservation or charge energy while an older step owns
# the calendar. No busy waiting or cancellation of a partly settled match.
func await_idle_clock_boundary() -> bool:
	ui.clock_running=false
	while ui.clock_step_active and not ui.close_requested and not ui.closing_career:
		await ui.get_tree().process_frame
	return not ui.close_requested and not ui.closing_career and not ui.career.is_empty()


# Player activity waits for the current ordered calendar transaction only.
# Stop future background steps before granting an action its admission turn.
func await_player_boundary() -> bool:
	if not ui.startup_complete or ui.closing_career or ui.close_requested or ui._close_save_failed or ui._player_boundary_pending:
		return false
	if ui.match_busy or ui.activity_busy or ui.planner_running: return false
	if not ui.clock_step_active: return true
	ui._player_boundary_pending = true
	ui.clock_running = false
	ui.clock_accumulator = 0.0
	while ui.clock_step_active and not ui.closing_career and not ui.close_requested:
		await ui.get_tree().process_frame
	ui._player_boundary_pending = false
	return ui.is_inside_tree() and not ui.closing_career and not ui.close_requested and not ui._close_save_failed and not ui.match_busy and not ui.activity_busy and not ui.planner_running


# Only presentation consumes this cursor. The calendar is the sole time owner.
# Segment callbacks never cause another transaction, save, timer or UI rebuild.
func idle_minutes_active() -> bool:
	return _minute_shown>=0 and ui.clock_running and not (ui.match_busy or ui.activity_busy or ui.planner_running or ui.close_requested or ui._player_boundary_pending or is_instance_valid(ui.role_choice_window) or is_instance_valid(ui.get_node_or_null("RestOptions")))


# While an atomic step is settling the calendar may already contain the
# next minute (or 23:59 during rollover). Neither that provisional value
# nor the interpolated minute is a valid pause position.
func visible_idle_stamp() -> int:
	if idle_minutes_active(): return _minute_shown
	if ui.clock_step_active: return _minute_committed
	return -1


func display_calendar_minute(stamp: int) -> void:
	var day := floori(float(stamp)/1440.0)+1
	var minute := posmod(stamp,1440)
	var caption: String = ui.clock_controls.clock_display_date(day)+"  "+Calendar.clock_text(minute)
	if ui.calendar_status_label.text!=caption: ui.calendar_status_label.text=caption
	ui._calendar_dashboard_time_rail(minute)


func begin_idle_minutes() -> void:
	var start: int = ui._live_page_stamp()
	var fresh := _minute_shown<0 or _minute_committed!=start
	if fresh:
		_minute_shown=IdleDisplayEnvelope.accept_commit(_minute_shown,start)
		_minute_committed=start
		_minute_next_us=0
	var nominal := 1000000 if apartment_clock else roundi(1000000.0*ClockRates.step_interval(1,ui.clock_speed))
	if not fresh and _minute_nominal_us==nominal: return
	# A speed switch changes the pacing wait, not the cost of the same work.
	# Retain the measured work and the minutes already earned on this run.
	if fresh or _minute_nominal_us<0:
		_minute_regular_us=0
		_minute_window_us=0
		_minute_spacing_us=nominal
	else:
		if _minute_regular_us>0: _minute_regular_us=nominal+maxi(0,_minute_regular_us-_minute_nominal_us)
		if _minute_window_us>0: _minute_window_us=nominal+maxi(0,_minute_window_us-_minute_nominal_us)
		_minute_spacing_us=nominal+maxi(0,_minute_spacing_us-_minute_nominal_us)
	var now := Time.get_ticks_usec()
	_minute_nominal_us=nominal
	_minute_sample_stamp=start
	_minute_sample_frame=Engine.get_frames_drawn()
	_minute_start_us=now-IDLE_DISPLAY_BATCH*nominal
	_minute_next_us=mini(_minute_next_us,now+_minute_spacing_us)


func idle_segment_committed(stamp: int) -> void:
	var advanced := stamp-_minute_committed
	_minute_committed=stamp
	if not idle_minutes_active(): return
	if advanced<0 or advanced>IDLE_DISPLAY_BATCH:
		# A forced forward settlement is neither a visible jump nor a
		# sample of this clock's regular speed (including finite ×32).
		_minute_shown=IdleDisplayEnvelope.accept_commit(_minute_shown,stamp)
		_minute_next_us=0
		if advanced<0: _minute_nominal_us=-1
		_minute_sample_stamp=stamp
		_minute_sample_frame=Engine.get_frames_drawn()
		_minute_start_us=Time.get_ticks_usec()
		return
	# A split transaction presents its minutes as one settled batch.
	var minutes := stamp-_minute_sample_stamp
	if minutes<IDLE_DISPLAY_BATCH: return
	var now := Time.get_ticks_usec()
	var drawn := Engine.get_frames_drawn()
	var frames := drawn-_minute_sample_frame
	var cold := _minute_regular_us==0
	var observed := maxi(1,roundi(float(now-_minute_start_us)/minutes))
	_minute_start_us=now
	_minute_sample_stamp=stamp
	_minute_sample_frame=drawn
	# Roster windows regularly take longer. Spread the *previously settled*
	# minutes over that work instead of replaying the stall on the next step.
	var position := posmod(stamp,DM.WINDOW)
	var before_window := position+IDLE_DISPLAY_BATCH>=DM.WINDOW
	var nominal := _minute_nominal_us
	if position<minutes:
		_minute_window_us=observed if _minute_window_us==0 else roundi(0.5*(_minute_window_us+observed))
		if _minute_regular_us==0:
			_minute_regular_us=nominal+roundi(0.4*maxi(0,observed-nominal))
	elif _minute_regular_us==0:
		_minute_regular_us=observed
	else:
		var sample := clampf(observed,0.5*_minute_regular_us,3.0*_minute_regular_us)
		_minute_regular_us=roundi(lerpf(_minute_regular_us,sample,0.6))
	var pending := stamp-_minute_shown
	if nominal==0:
		_minute_spacing_us=IdleDisplayEnvelope.max_spacing(_minute_regular_us,_minute_window_us,before_window,pending,IDLE_DISPLAY_BATCH,DM.WINDOW)
		# Preserve the existing deadline during quick steps. Starting a new
		# three-minute step must not postpone an already due minute.
		if before_window and pending>0 and pending<=IdleDisplayEnvelope.MAX_QUEUE:
			_minute_next_us=now+_minute_spacing_us
		else:
			_minute_next_us=mini(_minute_next_us,now+_minute_spacing_us)
		return
	_minute_spacing_us=_minute_regular_us
	if before_window:
		var estimate := _minute_window_us if _minute_window_us>0 else _minute_regular_us+2*maxi(0,_minute_regular_us-nominal)
		_minute_spacing_us=clampi(estimate,_minute_regular_us,3*_minute_regular_us)
	# If frames themselves are scarce, spend each one on a visible minute.
	# On the first sample, frames do not include the wait before this step.
	if not before_window and frames<=minutes and not cold:
		_minute_spacing_us=0
	_minute_spacing_us=mini(_minute_spacing_us,1000000)
	if pending>=IDLE_DISPLAY_BATCH:
		_minute_next_us=mini(_minute_next_us,now+roundi(0.25*_minute_spacing_us))
	elif before_window and pending>0:
		# An event already revealed part of this batch. Centre the remainder
		# inside the expected wait rather than exhausting it on the first frame.
		var remaining := roundi(float(_minute_spacing_us)*IDLE_DISPLAY_BATCH/(pending+1))
		_minute_next_us=now+mini(remaining,1000000)


func draw_idle_minute() -> void:
	if not idle_minutes_active():
		_minute_shown=-1
		return
	var pending := _minute_committed-_minute_shown
	if pending<=0: return
	var now := Time.get_ticks_usec()
	var limit:=IdleDisplayEnvelope.MAX_QUEUE if ui.clock_speed==ClockRates.CLOCK_MAX_SPEED else IDLE_DISPLAY_BATCH
	if pending<=limit and now<_minute_next_us: return
	# Carry sub-frame lateness. A genuinely late commit starts a new cadence;
	# it must not produce a burst of overdue numbers on successive frames.
	var late := now-_minute_next_us
	var carry := late if late>0 and late<0.5*_minute_spacing_us else 0
	var spacing := _minute_spacing_us if pending<=limit else roundi(float(_minute_spacing_us)*limit/pending)
	_minute_next_us=now+spacing-carry
	# This is a bounded presentation step, not a limit on the next
	# authority transaction or on the exact position shown after Pause.
	_minute_shown=IdleDisplayEnvelope.next_paint(_minute_shown,_minute_committed,limit)

	var day := floori(float(_minute_shown)/1440.0)+1
	var minute := posmod(_minute_shown,1440)
	ui.clock_controls.refresh_global_time_status(minute,false,minute>=Calendar.NIGHT or minute<Calendar.MORNING,day)
	if ui.active_page=="CALENDAR" and is_instance_valid(ui.calendar_status_label):
		display_calendar_minute(_minute_shown)


func run_clock_step(minutes: int,smooth: bool=false) -> void:
	if ui.clock_step_active or ui._player_boundary_pending or ui.closing_career or ui.career.is_empty(): return
	ui.clock_step_active=true
	ui.clock_playback.normalize_ordinary_clock()
	begin_idle_minutes()
	await ui._advance_clock(minutes,false,[],smooth,true,Callable(),Callable(),true)
	ui.clock_step_active=false
	ui._npc_party_tick()
	# The pending-step caption must clear even if no further tick is scheduled.
	if not ui.clock_running:
		ui.clock_advance.flush_max_hud()
		ui._refresh_time_controls()


func finish_display_if_idle() -> void:
	if _minute_shown < 0 or idle_minutes_active():
		return
	_minute_shown = -1
	if ui.active_page == "CALENDAR" and is_instance_valid(ui.calendar_status_label):
		var snap := visible_idle_stamp()
		display_calendar_minute(snap if snap >= 0 else ui._live_page_stamp())
