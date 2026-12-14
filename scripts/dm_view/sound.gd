extends Node3D
# CYBERSHOKE 3D only. Positional voices and their local variations never
# reach the server, global RNG or bus effects. Credits: assets/audio/dm/CREDITS.txt.
const StreakVoice = preload("res://scripts/dm_view/streak_voice.gd")
const Timeline = preload("res://scripts/dm_view/timeline.gd")
const CONTACTS := {
	"AK-47":"ak47", "M4A1-S":"m4a1s", "M4A4":"m4a4", "AWP":"awp",
	"Desert Eagle":"deagle", "USP-S":"usps", "Glock-18":"glock18"
}
const ACCENTS := ["AK-47","M4A1-S","M4A4"]
const STONE := ["stone-l1","stone-r1","stone-l2","stone-r2","stone-l3","stone-r3"]
const RATE := 24000
const SOUNDS := {"contact":[0.165,0.78],"fall":[0.237,0.59],"step":[0.107,0.49],"return":[0.26,0.39],"mark":[0.135,0.36]}
const VOICES := 8
const FOOTSTEP_TRIM_DB := -5.0
# PCM and imported resources are immutable after loading. Retain the small
# bank across visits; the 3D players, gains and alternating takes stay local.
# No bank is touched until a stage actually opens.
static var _sample_cache := {}
static var _procedural_cache := {}
var bank := {}
var _single := {}
var _burst := {}
var _steps: Array[AudioStream] = []
var _side := PackedInt32Array([0,0])
var _last_take := PackedInt32Array([-1,-1,-1,-1])
var _voices: Array[AudioStreamPlayer3D] = []
var _priorities: Array[float] = []
var _listener: Node3D
var level := 0.55
var _off := false
var _paused := false
var _step_count := 0
var _step_colour := 93157
var _allow := true
var _announcer: StreakVoice
var _streak_flow: Timeline
var _can_offer_streak: Callable

class SpatialCue:
	var kind: String
	var point: Vector3
	var local: bool
	var gain: float
	var clip: AudioStream

var _frame_cues: Array[SpatialCue] = []
var _frame_cue_count := 0
var _collect_cues := false

func follow_streaks(flow: Timeline,host: Node,confirmed_through: int,audible_now: Callable) -> void:
	_disconnect_streaks()
	if not is_instance_valid(_announcer):
		_announcer = StreakVoice.new()
		# The voice is non-positional. Keep it independent of the SubViewport
		# so an already-earned final line can finish without holding the arena.
		host.add_child(_announcer)
	_streak_flow = flow
	_can_offer_streak = audible_now
	_announcer.reset_chain()
	_announcer.skip_through(confirmed_through)
	flow.local_voice_kill.connect(_offer_streak)
	flow.local_streak_reset.connect(_announcer.reset_chain)
	_sync_streaks()

func _offer_streak(event: int,streak: int) -> void:
	if not is_instance_valid(_announcer): return
	if not _can_offer_streak.is_valid() or not bool(_can_offer_streak.call()):
		_announcer.skip_through(event)
		return
	_announcer.score(event,streak)

func _disconnect_streaks() -> void:
	if _streak_flow and is_instance_valid(_announcer):
		if _streak_flow.local_voice_kill.is_connected(_offer_streak):
			_streak_flow.local_voice_kill.disconnect(_offer_streak)
		if _streak_flow.local_streak_reset.is_connected(_announcer.reset_chain):
			_streak_flow.local_streak_reset.disconnect(_announcer.reset_chain)
	_streak_flow = null
	_can_offer_streak = Callable()

func _exit_tree() -> void:
	_disconnect_streaks()
	if is_instance_valid(_announcer):
		_announcer.mix(0.0,false)
		_announcer.queue_free()
	_announcer = null

func finish_streaks(flow: Timeline,event: int,guard: Callable) -> void:
	if _off or _paused or level<=0.0 or not is_instance_valid(_announcer) or flow!=_streak_flow: return
	if not _announcer.prepare_outro(event): return
	# These are the last verified events, not a new simulation or spatial
	# playback. No old footsteps, weapon sounds or animations are replayed.
	flow.advance(1.0,false)
	if _announcer.keep_outro(guard):
		_disconnect_streaks()
		_announcer = null

func _sync_streaks() -> void:
	if is_instance_valid(_announcer):
		_announcer.mix(0.0 if _off else level,_paused)

func setup(ear: Node3D) -> void:
	_listener = ear
	for kind in SOUNDS:
		bank[kind] = _make(kind)
	# Resolve samples when the 3D stage opens. A partial set still has the old procedural cue.
	for weapon in CONTACTS:
		var file: String = CONTACTS[weapon]
		_single[weapon] = _sample(file,bank["contact"])
		if weapon in ACCENTS:
			_burst[weapon] = _sample(file+"-burst",_single[weapon])
	for stone in STONE:
		_steps.append(_sample(stone,bank["step"]))
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 3.75
		voice.max_distance = 21.0
		voice.max_db = -6
		voice.attenuation_filter_cutoff_hz = 9700
		voice.max_polyphony = 1
		add_child(voice)
		_voices.append(voice)
		_priorities.append(0.0)

func _sample(file: String, fallback: AudioStream) -> AudioStream:
	if not _sample_cache.has(file):
		var path := "res://assets/audio/dm/"+file+".wav"
		var clip: AudioStream
		if ResourceLoader.exists(path): clip = ResourceLoader.load(path) as AudioStream
		_sample_cache[file] = clip if clip!=null else fallback
	return _sample_cache[file]

func _make(kind: String) -> AudioStreamWAV:
	if _procedural_cache.has(kind): return _procedural_cache[kind]
	var length: float = SOUNDS[kind][0]
	var samples := PackedByteArray()
	# This trim belongs only to the procedural fallback. Each stone WAV
	# already includes the same -5 dB at source; never apply it again.
	var trim := db_to_linear(FOOTSTEP_TRIM_DB) if kind=="step" else 1.0
	samples.resize(2*roundi(RATE*length))
	var noise := 93157
	var bass := 0.0
	var last := 0.0
	for i in range(roundi(RATE*length)):
		var t := float(i)/RATE
		noise = (1103515245*noise + 12345) & 0x7fffffff
		var white := noise/1073741824.0 - 1.0
		bass = lerpf(bass,white,0.14)
		var hiss := white-last
		last = white
		var value := 0.0
		match kind:
			"contact":
				value = hiss*0.245*exp(-128*t) + bass*1.52*exp(-27*t) + sin(TAU*(186-615*t)*t)*0.38*exp(-43*t)
				value += sin(TAU*647*t)*exp(-50*t)*0.125
			"fall":
				value = (0.62*sin(TAU*t*(93-128*t))+0.56*bass)*exp(-24*t)
				value += bass*0.723*exp(-42*absf(t-0.09))
			"step":
				value = (0.39*sin(TAU*t*112)+0.91*bass+0.12*hiss)*exp(-42*t) + bass*0.38*exp(-58*absf(t-0.047))
			"mark":
				value = (sin(TAU*1419*t)+0.36*sin(TAU*2125*t))*0.627*exp(-31*t)
			"return":
				value = sin(TAU*t*(399+211*t))*exp(-14*t)*0.44
				if t > 0.065: value += sin(TAU*(t-0.065)*611)*0.35*exp(-18*(t-0.065))
		var envelope := smoothstep(0.0,0.001,t)*(1.0-smoothstep(length*0.85,length,t))
		samples.encode_s16(i*2,roundi(clampf(value*envelope,-0.98,0.98)*32767.0*trim))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.stereo = false
	clip.mix_rate = RATE
	clip.data = samples
	_procedural_cache[kind] = clip
	return clip

func volume(value: float) -> void:
	var was := maxf(level,0.001)
	level = clampf(value,0.0,1.0)
	_sync_streaks()
	for voice in _voices:
		if level <= 0.0: voice.stop()
		elif voice.playing: voice.volume_db += linear_to_db(level/was)

func freeze(paused: bool) -> void:
	if _paused == paused: return
	_paused = paused
	_sync_streaks()
	for voice in _voices:
		voice.stream_paused = paused

func set_active(on: bool,confirmed_through: int=0) -> void:
	if on and _off and is_instance_valid(_announcer):
		_announcer.skip_through(confirmed_through)
	_off = not on
	_sync_streaks()
	if _off:
		for voice in _voices: voice.stop()

func frame(_delta: float, accelerated: bool,wait_for_listener: bool=false) -> void:
	_step_count = 0
	_allow = not accelerated
	_frame_cue_count = 0
	_collect_cues = wait_for_listener and not _off and not _paused and level>0.0

func finish_frame() -> void:
	_collect_cues = false
	if _frame_cue_count==0: return
	if _off or _paused or level<=0.0:
		_frame_cue_count = 0
		return
	for i in _frame_cue_count:
		var sound := _frame_cues[i]
		_play_cue(sound.kind,sound.point,sound.local,sound.gain,sound.clip)
	_frame_cue_count = 0

func step(at: Vector3, local: bool, gain: float) -> void:
	# Projection of a stride already heard by the player's character.
	# Limiting the audio mixer cannot influence awareness or combat.
	if not _allow or (_step_count>=3 and not local): return
	_step_count += 1
	cue("step",at,local,gain)

# One confirmed event, one clip. Use the immutable event slot, not the
# actor's current cosmetic or a setup change queued for the next receipt.
func contact(weapon: String, at: Vector3, local: bool, burst: bool) -> void:
	var clip: AudioStream = _single.get(weapon,bank["contact"])
	if burst: clip = _burst.get(weapon,clip)
	cue("contact",at,local,1.0,clip)

# One faint positional accent only when the corresponding visible trace
# was admitted. It cannot replace a voice for a confirmed contact.
func miss(weapon: String,at: Vector3,local: bool) -> void:
	var clip: AudioStream = _single.get(weapon,bank.get("contact"))
	cue("air_shot",at,local,0.42,clip)

func _footfall(local: bool) -> AudioStream:
	# Keep our alternation independent of nearby voices. Each side picks
	# from three distinct takes, never repeating its previous recording.
	var channel := int(local)
	var side := _side[channel]
	_side[channel] = 1-side
	var slot := 2*channel+side
	var take := (_step_colour>>9)%3
	if take == _last_take[slot]:
		take = (take+1+((_step_colour>>18)&1))%3
	_last_take[slot] = take
	return _steps[2*take+side]

func cue(kind: String, at: Vector3, local: bool, gain: float = 1.0, clip: AudioStream = null) -> void:
	if level <= 0.0 or _paused or _off: return
	if not _allow and (not local or kind not in ["fall","contact"]): return
	if not _collect_cues:
		_play_cue(kind,at,local,gain,clip)
		return
	# Scratch slots grow only to the busiest audible frame. Never carry
	# a spatial cue into another frame or change its event/mixer order.
	if _frame_cue_count==_frame_cues.size(): _frame_cues.append(SpatialCue.new())
	var sound := _frame_cues[_frame_cue_count]
	sound.kind = kind
	sound.point = at
	sound.local = local
	sound.gain = gain
	sound.clip = clip
	_frame_cue_count += 1

func _play_cue(kind: String,at: Vector3,local: bool,gain: float,clip: AudioStream) -> void:
	if not is_instance_valid(_listener): return
	var distance := _listener.position.distance_to(at)
	if distance > 20.0: return
	var priority := (40.0 if local else 20.0) - distance
	if kind=="step": priority *= 0.206
	if kind=="air_shot": priority *= 0.31
	var which := -1
	for i in VOICES:
		if not _voices[i].playing:
			which = i
			break
		if kind!="air_shot" and priority > _priorities[i] and (which < 0 or _priorities[i] < _priorities[which]):
			which = i
	if which < 0: return
	var voice := _voices[which]
	voice.stop()
	_priorities[which] = priority
	voice.position = at
	# Only accepted footfalls vary. Always restore shared voice pitch.
	var pitch := 1.0
	if kind=="step":
		_step_colour = (1103515245*_step_colour+12345) & 0x7fffffff
		clip = _footfall(local)
		pitch += 0.04*(float(_step_colour)/1073741824.0-1.0)
	var instrument := "contact" if kind=="air_shot" else kind
	voice.stream = clip if clip != null else bank[instrument]
	voice.pitch_scale = pitch
	voice.volume_db = linear_to_db(maxf(0.001,level*gain*float(SOUNDS[instrument][1]))) - (2.0 if local else 5.0)
	voice.play()
