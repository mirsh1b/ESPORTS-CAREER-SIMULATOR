extends AudioStreamPlayer

# One non-positional voice, independent of the pool of spatial effects.
const FIRST := 5
const VOICE_GAINS := [1.5, 2.0, 2.5, 3.0]
const CLIP_PATHS := [
	"res://assets/audio/dm/streak/godlike.mp3",
	"res://assets/audio/dm/streak/monsterkill.mp3",
	"res://assets/audio/dm/streak/unstoppable.mp3",
	"res://assets/audio/dm/streak/wichkedseek.mp3"
]
static var _clips := {} # Loaded only when a qualified line is actually needed.
var _pending: Array = []
var _playing_event := 0
var _heard_through := 0
var _audible := false
var _frozen := false
var _limiter := AudioEffectHardLimiter.new()
var _voice_bus := ""
var _outro_event := 0
var _outro := false
var _guard: Callable

func _enter_tree() -> void:
	# Only this announcer reaches the limiter. Never change Master or spatial SFX.
	_voice_bus = "DMStreak_%d" % get_instance_id()
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	if AudioServer.bus_count <= index: return
	AudioServer.set_bus_name(index, _voice_bus)
	AudioServer.set_bus_send(index, &"Master")
	_limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(index, _limiter)
	bus = StringName(_voice_bus)

func _exit_tree() -> void:
	reset_chain()
	var index := AudioServer.get_bus_index(_voice_bus)
	bus = &"Master"
	if index > 0: AudioServer.remove_bus(index)

func _ready() -> void:
	max_polyphony = 1
	set_process(false)
	finished.connect(_on_finished)

func mix(level: float, paused: bool) -> void:
	_frozen = paused
	_audible = level > 0.0
	if not _audible:
		_silence()
		return
	volume_db = linear_to_db(level) - 3.0
	stream_paused = paused
	_drain()

func _silence() -> void:
	_pending.clear()
	_playing_event = 0
	stop()

func skip_through(event: int) -> void:
	_heard_through = maxi(_heard_through,event)

func reset_chain() -> void:
	# The live ledger has already reset the count on death. Only stop
	# leftover audio here; the next receipt always carries the actual series.
	_silence()

func score(event: int,streak: int) -> void:
	if event<=_heard_through: return
	_heard_through = event
	if streak<FIRST or not _audible or (_outro_event>0 and _outro_event!=event): return
	if AudioServer.is_bus_mute(0):
		_silence()
		return
	_pending.append([event,streak])
	_drain()

func prepare_outro(event: int) -> bool:
	if event<=0 or _outro_event>0 or _frozen or not _audible or AudioServer.is_bus_mute(0): return false
	_outro_event = event
	# Do not replay a backlog after leaving the server. At most the one
	# qualifying cue from the final confirmed packet may survive.
	for i in range(_pending.size()-1,-1,-1):
		if int(_pending[i][0])!=event: _pending.remove_at(i)
	return true

func keep_outro(guard: Callable) -> bool:
	if _outro_event<=0 or not guard.is_valid() or not bool(guard.call()): return false
	if _playing_event!=_outro_event or not playing:
		stop()
		_playing_event = 0
		_drain(true)
	if _playing_event!=_outro_event or not playing: return false
	_guard = guard
	_outro = true
	set_process(true)
	return true

func _process(_delta: float) -> void:
	if AudioServer.is_bus_mute(0) or not _guard.is_valid() or not bool(_guard.call()):
		_silence()
		set_process(false)
		queue_free()

func _on_finished() -> void:
	_playing_event = 0
	if _outro:
		set_process(false)
		queue_free()
	else:
		_drain()

func _clip(index: int) -> AudioStreamMP3:
	# A missing optional cue must not prevent the arena or the next cue from loading.
	if not _clips.has(index):
		var path: String = CLIP_PATHS[index]
		var clip: AudioStreamMP3
		if ResourceLoader.exists(path):
			clip = ResourceLoader.load(path) as AudioStreamMP3
		if clip != null and clip.loop:
			clip = clip.duplicate() as AudioStreamMP3
			clip.loop = false
		_clips[index] = clip
	return _clips[index]

func _drain(terminal: bool=false) -> void:
	if _pending.is_empty() or _playing_event>0 or _frozen or not _audible: return
	if _outro_event>0 and not terminal: return
	if AudioServer.is_bus_mute(0):
		_pending.clear()
		return
	while not _pending.is_empty():
		var cue: Array = _pending.pop_front()
		var index := mini(int(cue[1])-FIRST,CLIP_PATHS.size()-1)
		var clip := _clip(index)
		if clip == null: continue
		# Use the queued kill, not the current streak. mix() keeps the slider independent.
		_limiter.pre_gain_db = linear_to_db(VOICE_GAINS[index])
		stream = clip
		play()
		if playing:
			_playing_event = int(cue[0])
			return
