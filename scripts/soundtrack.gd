extends Node

# Single persistent music player. No gameplay state or career save dependencies.
signal changed
const SETTINGS_PATH := "user://next_round_music.cfg"
const Chill = preload("res://scripts/chill_soundtrack.gd")
const MiniPlayer = preload("res://scripts/music_mini_player.gd")
const CLASSIC_TRACKS := [
	{"title":"Neon Queue","genre":"EDM / Electro","bpm":128,"path":"res://assets/music/01_neon_queue.wav"},
	{"title":"Overtime","genre":"Drum & Bass","bpm":174,"path":"res://assets/music/02_overtime.wav"},
	{"title":"Clutch Protocol","genre":"Phonk-inspired","bpm":146,"path":"res://assets/music/03_clutch_protocol.wav"},
	{"title":"Midnight Ladder","genre":"Synthwave","bpm":112,"path":"res://assets/music/04_midnight_ladder.wav"},
	{"title":"No Mercy","genre":"Trap / Bass","bpm":150,"path":"res://assets/music/05_no_mercy.wav"},
	{"title":"Blue Hour","genre":"Chillwave","bpm":124,"path":"res://assets/music/06_blue_hour.wav"},
	{"title":"Match Found","genre":"EDM / Electro","bpm":132,"path":"res://assets/music/07_match_found.wav"},
	{"title":"Ace Run","genre":"Drum & Bass","bpm":168,"path":"res://assets/music/08_ace_run.wav"},
	{"title":"Blacksite","genre":"Dark Phonk","bpm":138,"path":"res://assets/music/09_blacksite.wav"},
	{"title":"Final Round","genre":"Bass / Electro","bpm":142,"path":"res://assets/music/10_final_round.wav"}
]
static var TRACKS: Array = CLASSIC_TRACKS + Chill.catalog()
const ORDER := 0
const SHUFFLE := 1
const REPEAT := 2

var settings_path := SETTINGS_PATH
var track_index := 0
var music_volume := 30
var enabled := true
var play_mode := ORDER
var radio_position := Vector2.ONE
var allow_audio := true
var audio_available := true
var player: AudioStreamPlayer
var persist_timer: Timer
var _closing := false
var _quit_in_progress := false
var render_thread: Thread
var _render_cancel_mutex := Mutex.new()
var _render_cancelled := false
var render_index := -1
var mini_player: CanvasLayer
var cached_index := -1
var cached_stream: AudioStreamWAV

func _ready() -> void:
	if "--ftl-benchmark" in OS.get_cmdline_user_args(): return
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	player = AudioStreamPlayer.new()
	player.name = "BackgroundMusic"
	add_child(player)
	player.finished.connect(_on_finished)
	persist_timer = Timer.new()
	persist_timer.one_shot = true
	persist_timer.wait_time = 0.3
	persist_timer.timeout.connect(save_preferences)
	add_child(persist_timer)
	allow_audio = allow_audio and DisplayServer.get_name() != "headless"
	load_preferences()
	_apply_volume()
	if enabled and allow_audio:
		_start_track_and_refresh.call_deferred()
	if allow_audio:
		mini_player=MiniPlayer.new()
		add_child(mini_player)
		mini_player.setup(self)
	changed.emit()

func toggle_radio() -> void:
	if is_instance_valid(mini_player): mini_player.call("toggle_panel")

func set_radio_embedded(value: bool) -> void:
	if is_instance_valid(mini_player): mini_player.call("set_embedded",value)

func load_preferences() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		track_index = clampi(int(cfg.get_value("music","track",0)),0,TRACKS.size()-1)
		music_volume = clampi(int(cfg.get_value("music","volume",30)),0,100)
		enabled = bool(cfg.get_value("music","enabled",true))
		play_mode = clampi(int(cfg.get_value("music","mode",ORDER)),ORDER,REPEAT)
		var stored: Variant=cfg.get_value("music","radio_position",Vector2.ONE)
		if stored is Vector2 and stored.is_finite(): radio_position=stored.clamp(Vector2.ZERO,Vector2.ONE)

func save_preferences() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("music","track",track_index)
	cfg.set_value("music","volume",music_volume)
	cfg.set_value("music","enabled",enabled)
	cfg.set_value("music","mode",play_mode)
	cfg.set_value("music","radio_position",radio_position)
	var ok := cfg.save(settings_path) == OK
	if not ok:
		push_warning("Music preferences could not be saved.")
	return ok

func _render_should_stop() -> bool:
	_render_cancel_mutex.lock()
	var result := _render_cancelled
	_render_cancel_mutex.unlock()
	return result

func _cancel_render() -> void:
	_render_cancel_mutex.lock()
	_render_cancelled = true
	_render_cancel_mutex.unlock()

# Stop playback before joining only the cancelled audio worker.
func shutdown() -> void:
	if _closing: return
	_closing = true
	_cancel_render()
	if is_instance_valid(player):
		player.stop()
		player.stream = null
	# Audio stops immediately. Joining a cancelled render must not freeze
	# the modal or its explicit force-close path.
	set_process(false)
	while render_thread!=null and render_thread.is_alive():
		await get_tree().process_frame
	if render_thread!=null:
		render_thread.wait_to_finish()
		render_thread=null
	cached_stream=null
	if is_instance_valid(persist_timer) and not persist_timer.is_stopped():
		persist_timer.stop()
	save_preferences()

# OS close and in-game Exit use the same save/flush/shutdown path.
func request_quit() -> void:
	if _closing or _quit_in_progress: return
	var tree := get_tree()
	var scene := tree.current_scene
	# Guard before the cooperative save starts, not after it.
	_quit_in_progress = true
	if is_instance_valid(scene) and scene.has_method("prepare_close"):
		var accepted: bool = bool(await scene.call("prepare_close"))
		if not accepted:
			_quit_in_progress = false
			return
	if is_instance_valid(scene) and scene.has_method("show_close_finalizing"):
		scene.call("show_close_finalizing")
	tree.paused = true
	await shutdown()
	tree.root.gui_disable_input = true
	await tree.create_timer(0.05).timeout
	tree.quit()

# Emergency exit deliberately bypasses prepare_close(): that path waits for
# active work to settle and can therefore trap the player in a broken activity.
# Freeze gameplay, let the updated status render, cooperatively commit the
# best available checkpoint, then perform the same audio-safe teardown.
func request_emergency_quit() -> void:
	if _closing or _quit_in_progress: return
	_quit_in_progress = true
	var tree := get_tree()
	var scene := tree.current_scene
	if is_instance_valid(scene) and scene.has_method("begin_emergency_close"):
		scene.call("begin_emergency_close")
	# The exit CanvasLayer processes even while paused; leave its controls live.
	await tree.process_frame
	tree.paused = true
	var report: Dictionary = {}
	if is_instance_valid(scene) and scene.has_method("finish_emergency_close"):
		var result: Variant = await scene.call("finish_emergency_close")
		if result is Dictionary:
			report = result
	if not bool(report.get("saved",false)):
		if bool(report.get("recoverable",false)):
			push_warning("Emergency exit: current checkpoint failed; the last verified career save remains recoverable.")
		else:
			push_error("Emergency exit: no verified career checkpoint is available.")
	await shutdown()
	tree.root.gui_disable_input = true
	await tree.create_timer(0.1).timeout
	tree.quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()

func _exit_tree() -> void:
	_cancel_render()
	if render_thread!=null:
		render_thread.wait_to_finish()
		render_thread=null
	if is_instance_valid(persist_timer) and not persist_timer.is_stopped():
		save_preferences()

func _apply_volume() -> void:
	if is_instance_valid(player):
		player.volume_db = -80.0 if music_volume==0 else linear_to_db(float(music_volume)/100.0)

func set_music_volume(value: int) -> void:
	music_volume = clampi(value,0,100)
	_apply_volume()
	if is_instance_valid(persist_timer):
		persist_timer.start()
	changed.emit()

func set_enabled(value: bool) -> void:
	enabled = value
	if is_instance_valid(player) and allow_audio:
		if enabled:
			if player.stream != null and player.stream_paused:
				player.stream_paused = false
			elif player.playing:
				pass
			else:
				_start_track()
		else:
			player.stream_paused = true
	save_preferences()
	changed.emit()

func set_play_mode(value: int) -> void:
	play_mode = clampi(value,ORDER,REPEAT)
	save_preferences()
	changed.emit()

func select_track(index: int) -> void:
	if index<0 or index>=TRACKS.size():
		return
	track_index = index
	audio_available = true
	if is_instance_valid(player):
		player.stop()
		player.stream = null
		player.stream_paused = false
	if enabled and allow_audio:
		_start_track()
	save_preferences()
	changed.emit()

func next_track() -> void:
	var index := (track_index+1)%TRACKS.size()
	if play_mode==SHUFFLE and TRACKS.size()>1:
		index = (track_index+randi_range(1,TRACKS.size()-1))%TRACKS.size()
	select_track(index)

func previous_track() -> void:
	select_track(posmod(track_index-1,TRACKS.size()))

func _on_finished() -> void:
	if _closing or not enabled:
		return
	if play_mode==REPEAT:
		_start_track_and_refresh()
	else:
		next_track()

# Selecting a track and hearing it are separate states. A different
# generated track may still be occupying the only render worker.
func playback_caption() -> String:
	if not audio_available: return "НЕДОСТУПЕН"
	if not enabled: return "ПАУЗА"
	if is_instance_valid(player) and player.stream!=null:
		if player.stream_paused: return "ПАУЗА"
		return "СЕЙЧАС ИГРАЕТ" if player.playing else "ВЫБРАН"
	if render_thread!=null and TRACKS[track_index].has("original"):
		return "ПОДГОТОВКА…" if render_index==track_index else "ЖДЁТ ПОДГОТОВКИ"
	return "ВЫБРАН"

func _start_track_and_refresh() -> void:
	_start_track()
	changed.emit()

func _start_track() -> void:
	if _closing or not allow_audio or not enabled or not is_instance_valid(player):
		return
	if TRACKS[track_index].has("original"):
		if cached_index==track_index and cached_stream!=null:
			_play_stream(cached_stream)
		elif render_thread==null:
			render_index=track_index
			render_thread=Thread.new()
			if render_thread.start(Chill.render.bind(int(TRACKS[track_index]["original"]),Callable(self,"_render_should_stop")),Thread.PRIORITY_LOW)!=OK:
				render_thread=null
				audio_available=false
		return
	# Imported WAV streams are loaded on demand, not all held in memory.
	var path: String = TRACKS[track_index]["path"]
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = ResourceLoader.load(path,"AudioStream") as AudioStream
	audio_available = stream != null
	if stream == null:
		push_warning("Music track unavailable: "+path)
		return
	_play_stream(stream)

func _process(_delta: float) -> void:
	if render_thread==null or render_thread.is_alive(): return
	var data: PackedByteArray=render_thread.wait_to_finish()
	render_thread=null
	var completed:=render_index
	if _closing or data.is_empty(): return
	if completed==track_index:
		cached_index=completed
		cached_stream=Chill.stream(data)
		if enabled and not _closing: _play_stream(cached_stream)
		changed.emit()
	elif enabled and is_instance_valid(player) and player.stream==null and TRACKS[track_index].has("original"):
		# An older render may finish after the selected cached track has
		# already started. Do not restart that playing or paused stream.
		_start_track_and_refresh()

func _play_stream(stream: AudioStream) -> void:
	var wav := stream as AudioStreamWAV
	if wav != null:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	player.stream = stream
	player.stream_paused = false
	_apply_volume()
	player.play()
