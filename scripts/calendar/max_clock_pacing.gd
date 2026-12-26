extends RefCounted

# Godot normally sleeps after every SceneTree iteration to enforce max_fps.
# During MAX let those iterations service input, calendar slices and worker
# completions. Only submit a draw when the user's presentation deadline is due.
# No second writer ever touches the career or the scene tree.
var _limit := 0
var _next_draw_us := 0
var _saved_sleep_us := -1
const MAX_IDLE_US := 1000

func update(running: bool, maximum: bool=false) -> void:
	if not running:
		stop()
		return
	# When the window cannot draw, Godot can sleep even without an FPS
	# limit. Service pending joins and calendar slices on a shorter timer
	# during MAX only. Do not enable low power mode or change the draw rate.
	if maximum and OS.low_processor_usage_mode_sleep_usec>MAX_IDLE_US:
		_saved_sleep_us=OS.low_processor_usage_mode_sleep_usec
		OS.low_processor_usage_mode_sleep_usec=MAX_IDLE_US
	elif not maximum:
		_restore_sleep()
	if _limit==0:
		if Engine.max_fps<=0 or not RenderingServer.render_loop_enabled: return
		_limit=Engine.max_fps
		Engine.max_fps=0
		_next_draw_us=0
	elif Engine.max_fps>0:
		# A settings change made during a skip supersedes the saved limit.
		_limit=Engine.max_fps
		Engine.max_fps=0
		_next_draw_us=0
	var now:=Time.get_ticks_usec()
	var due:=now>=_next_draw_us
	if RenderingServer.render_loop_enabled!=due:
		RenderingServer.render_loop_enabled=due
	if due:
		var interval:=maxi(1,roundi(1000000.0/_limit))
		# Keep fractional-frame lateness, but don't queue missed draws.
		_next_draw_us=(_next_draw_us if now-_next_draw_us<interval else now)+interval

func _restore_sleep() -> void:
	if _saved_sleep_us<0: return
	if OS.low_processor_usage_mode_sleep_usec==MAX_IDLE_US:
		OS.low_processor_usage_mode_sleep_usec=_saved_sleep_us
	_saved_sleep_us=-1

func stop() -> void:
	_restore_sleep()
	if _limit==0: return
	RenderingServer.render_loop_enabled=true
	if Engine.max_fps==0: Engine.max_fps=_limit
	_limit=0
