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
var _clips := {}
var _kills := 0
var _pending := 0
var _busy := false
var _audible := false
var _frozen := false
var _limiter := AudioEffectHardLimiter.new()
var _voice_bus := ""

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
	_pending = 0
	_busy = false
	stop()

func reset_chain() -> void:
	_kills = 0
	_silence()

func score() -> void:
	_kills += 1
	if _kills < FIRST or not _audible: return
	if AudioServer.is_bus_mute(0):
		_silence()
		return
	_pending += 1
	_drain()

func _on_finished() -> void:
	_busy = false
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

func _drain() -> void:
	if _pending == 0 or _busy or _frozen or not _audible: return
	if AudioServer.is_bus_mute(0):
		_pending = 0
		return
	# Pending announcements are always a contiguous suffix of this streak.
	# Preserve every kill even when several arrive in a single frame.
	while _pending > 0:
		var oldest := _kills - _pending + 1
		_pending -= 1
		var index := mini(oldest-FIRST,CLIP_PATHS.size()-1)
		var clip := _clip(index)
		if clip == null: continue
		# Use the queued kill, not the current streak. mix() keeps the slider independent.
		_limiter.pre_gain_db = linear_to_db(VOICE_GAINS[index])
		stream = clip
		play()
		if playing:
			_busy = true
			return
