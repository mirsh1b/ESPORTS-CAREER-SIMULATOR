## Original mechanics, with sources fixed to the real cabinet. The latch,
## plunger, hinge and pads do not share falsely simultaneous sound cues.
extends Node3D
signal cue_played(id:String,at:Vector3,time:float)

const SOURCE:={
	"finger":-26., "seal_lift":-15., "seal_seat":-14.,
	"micro_click":-32., "stop_open":-26., "tray_settle":-29.,
	"hinge_drag":-24.
}
const MASK_FINGER:=1
const MASK_PIN:=2
const MASK_SEAL:=4
const MASK_STOP:=8
const MASK_TRAY:=16
static var _samples:Dictionary={}
var _events:=0
var _source_mode:=""
var _last:=0.
var _aperture:=0.
var _pin:=false
var _move:AudioStreamPlayer3D
var _voices:Array[AudioStreamPlayer3D]=[]
var _cursor:=0
var _gain:=-70.
var _settle:=INF

func _ready():
	for key:String in SOURCE:
		if _samples.has(key):
			continue
		var path:="res://apartment_preview/kitchen/audio/"+key+".wav"
		var stream:AudioStreamWAV
		if ResourceLoader.exists(path):
			stream=load(path)
		elif FileAccess.file_exists(path):
			stream=AudioStreamWAV.load_from_file(path)
		if stream:
			if key=="hinge_drag":
				stream=stream.duplicate()
				stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
				stream.loop_begin=0
				stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
			_samples[key]=stream
	for index in 4:
		_voices.append(_voice("Cabinet%d"%index))
	_move=_voice("HingeDrag")

func _voice(label:String)->AudioStreamPlayer3D:
	var speaker:=AudioStreamPlayer3D.new()
	speaker.name=label
	speaker.unit_size=.85
	speaker.max_distance=5.
	speaker.max_db= -10.
	speaker.panning_strength=.72
	speaker.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(speaker)
	return speaker

func available()->bool:
	# Leave the player's legacy audio available if the package is missing
	# a resource; do not run two partially initialized tracks at once.
	return _samples.size()==SOURCE.size() and is_instance_valid(_move)

func begin(mode:String,aperture:float,pin:bool):
	if not available():
		return
	_source_mode=mode
	_last=0.
	_aperture=aperture
	_events=0
	_pin=pin
	_settle=INF
	_gain=-70.

func end_motion():
	_source_mode=""
	_gain=-70.
	_move.stop()

func cancel():
	end_motion()
	for voice in _voices:
		voice.stop()

func _cue(key:String,bit:int,at:Vector3,t:float,allow:bool,db:float=0.):
	if _events&bit:
		return
	_events|=bit
	if not allow or not _samples.has(key):
		return
	var voice:=_voices[_cursor]
	_cursor=(_cursor+1)%_voices.size()
	voice.stop()
	voice.global_position=at
	voice.stream=_samples[key]
	voice.volume_db=float(SOURCE[key])+db
	voice.play()
	cue_played.emit(key,at,t)

func tick(t:float,aperture:float,pin:bool,held:bool,fridge):
	if _source_mode.is_empty() or t<=_last+.0000001:
		return
	var delta:=t-_last
	var live:=delta<=.126
	var opens:=_source_mode=="open"
	var spring:=_source_mode=="spring"
	if held and not spring:
		_cue("finger",MASK_FINGER,fridge.handle_global(),t,live,-1. if opens else -2.)
	# Both thresholds can be crossed in one low-rate step; the
	# order is still the actual switch and gasket order along the arc.
	if not opens and pin!=_pin:
		_cue("micro_click",MASK_PIN,fridge.plunger.global_position,t,live)
	if opens:
		if aperture>=.0013:
			_cue("seal_lift",MASK_SEAL,fridge.base.to_global(Vector3(-.278,.925,.263)),t,live)
		if pin!=_pin:
			_cue("micro_click",MASK_PIN,fridge.plunger.global_position,t,live)
		if aperture>=.998:
			_cue("stop_open",MASK_STOP,fridge.door.to_global(Vector3(0.,.144,0.)),t,live)
			if not is_finite(_settle):
				_settle=t
	else:
		if aperture<=.0085:
			_cue("seal_seat",MASK_SEAL,fridge.base.to_global(Vector3(-.292,.94,.265)),t,live,-2.8 if spring else 0.)
			if not is_finite(_settle):
				_settle=t
	_pin=pin
	if t>=_settle+(.043 if opens else .047):
		_cue("tray_settle",MASK_TRAY,fridge.trays.to_global(Vector3(.015,.717,.148)),t,live,-3. if spring else 0.)
	var speed:=absf(aperture-_aperture)/delta
	var drag:=smoothstep(.056,.427,speed)*(.84+.16*sin(18.9*aperture+3.1*aperture*aperture))
	var level:=lerpf(-70.,float(SOURCE.hinge_drag),pow(drag,.32))
	_gain=lerpf(_gain,level,1.-exp(-delta*(55. if level>_gain else 39.)))
	if live and _samples.has("hinge_drag") and _gain> -53.:
		_move.global_position=fridge.door.to_global(Vector3(0.,.136,0.))
		_move.volume_db=_gain
		_move.pitch_scale=.88+.16*smoothstep(.087,1.94,speed)+(.084 if spring else 0.)
		if not _move.playing:
			_move.stream=_samples.hinge_drag
			_move.play()
	elif _move.playing:
		_move.stop()
	_aperture=aperture
	_last=t

func _exit_tree():
	cancel()
	for voice in _voices:
		voice.stream=null
	_move.stream=null
