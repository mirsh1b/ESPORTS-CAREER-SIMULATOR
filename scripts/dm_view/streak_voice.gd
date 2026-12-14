extends AudioStreamPlayer

# One non-positional voice, independent of the pool of spatial effects.
const FIRST := 5
const CLIPS := [
	preload("res://assets/audio/dm/streak/godlike.mp3"),
	preload("res://assets/audio/dm/streak/monsterkill.mp3"),
	preload("res://assets/audio/dm/streak/unstoppable.mp3"),
	preload("res://assets/audio/dm/streak/wichkedseek.mp3")
]
var _kills := 0
var _pending := 0
var _busy := false
var _audible := false
var _frozen := false

func _ready() -> void:
	bus = &"Master"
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

func _drain() -> void:
	if _pending == 0 or _busy or _frozen or not _audible: return
	if AudioServer.is_bus_mute(0):
		_pending = 0
		return
	# Pending announcements are always a contiguous suffix of this streak.
	# Preserve every kill even when several arrive in a single frame.
	var oldest := _kills - _pending + 1
	_pending -= 1
	stream = CLIPS[mini(oldest-FIRST,CLIPS.size()-1)]
	_busy = true
	play()
