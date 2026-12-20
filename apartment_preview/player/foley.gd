## Original mono sound effects. A small spatial voice pool allows a chair
## scrape, cuff movement and footsteps to overlap without cutting one another.
extends Node3D
const DIRECTORY := "res://apartment_preview/player/audio/"
const GAIN_DB := {
	"step_wood":-12.0, "step_wood_b":-12.5, "step_tile":-13.0,
	"step_lino":-12.5, "step_lino_b":-13.0, "bath_fold":-14.0,
	"curtain":-16.5, "power":-12.5,
	"window_open":-14.5, "window_close":-14.0, "case_slide":-16.0,
	"case_land":-15.5, "case_clip":-14.0, "panel_lay":-15.0,
	"step_tile_b":-13.0, "step_rug":-14.0, "step_rug_b":-14.0,
	"key":-14.5, "mouse":-16.5, "cloth":-17.5, "seat":-14.,
	"chair":-14., "bed":-14., "blanket":-16., "pillow":-19.,
	"touch":-18., "hinge":-17.5, "fridge_tray":-23., "fridge_open":-11.5, "fridge_close":-11.5,
	"bottle":-15.5, "can":-16., "crown":-11.5, "tab":-11., "drink":-14.5
}

var _bank:Dictionary = {}
var _voices:Array[AudioStreamPlayer3D] = []
var _index := 0
var _foot := 0

func _ready() -> void:
	for id in GAIN_DB:
		var file := DIRECTORY+str(id)+".wav"
		var stream:AudioStreamWAV
		if ResourceLoader.exists(file):
			stream = load(file) as AudioStreamWAV
		elif FileAccess.file_exists(file):
			stream = AudioStreamWAV.load_from_file(file)
		if stream:
			_bank[id] = stream
	for i in 9:
		var speaker := AudioStreamPlayer3D.new()
		speaker.name = "Emitter%d" % (i+1)
		speaker.unit_size = 1.15
		speaker.max_distance = 9.
		speaker.panning_strength = .69
		speaker.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		speaker.max_db = -4.
		speaker.top_level = true
		add_child(speaker)
		_voices.append(speaker)

func cue(id:String,where:Vector3,gain:float=0.,pitch:float=1.,held:bool=false) -> void:
	if not _bank.has(id):
		return
	var speaker := _voices[_index]
	_index = (_index+1)%_voices.size()
	speaker.stop()
	# The body of a carried sound (opening, swallow, sleeve) moves with
	# the player. A hinge, chair or footfall stays at its point of impact.
	# Restore this on every reuse: all nine voices share the same pool.
	speaker.top_level = not held
	speaker.global_position = where
	speaker.stream = _bank[id]
	speaker.pitch_scale = pitch
	speaker.volume_db = float(GAIN_DB[id])+gain
	speaker.play()

var tier_spec:Dictionary={}

func _tier_surface(feet:Vector3)->String:
	var at:=Vector2(feet.x,feet.z)
	var role:=["room","kitchen","hall","bath"]
	var authored:Array=tier_spec.get("surfaces",[])
	var rugs:Array=tier_spec.get("rugs",[])
	for rug:Rect2 in rugs:
		if rug.has_point(at):
			return "step_rug"
	for r in mini(4,authored.size()):
		var bounds:Rect2=tier_spec.get(role[r],Rect2())
		if bounds.has_point(at):
			match authored[r]:
				"tiles","stone": return "step_tile"
				"linoleum": return "step_lino"
				_: return "step_wood"
	return "step_wood"

func step(feet:Vector3,speed:float,side:float) -> void:
	var sound := "step_wood"
	var local_rug := Basis(Vector3.UP,.017)*(feet-Vector3(2.277,0.,2.905))
	var on_carpet := absf(local_rug.x) < .870 and absf(local_rug.z) < 1.305
	var bath_mat := Rect2(5.41,4.24,.70,.43).has_point(Vector2(feet.x,feet.z))
	var entry_mat := Rect2(4.18,4.79,.85,.58).has_point(Vector2(feet.x,feet.z))
	if String(tier_spec.get("id","starter"))!="starter":
		sound=_tier_surface(feet)
	elif on_carpet or bath_mat or entry_mat:
		sound = "step_rug"
	elif feet.x >= 5.23 and feet.z >= 3.19:
		sound = "step_tile"
	elif feet.x >= 3.95:
		sound = "step_lino"
	if side < 0:
		sound += "_b"
	var pitch := 1.+.037*sin(float(_foot)*1.76)+.018*side
	var volume := clampf((speed-1.42)*4.2,-4.,3.)
	cue(sound,feet,volume,pitch)
	_foot += 1

func _exit_tree() -> void:
	for emitter in _voices:
		if is_instance_valid(emitter):
			emitter.stop()
			emitter.stream = null
	_voices.clear()
	_bank.clear()
