extends Node3D
## Quiet diegetic loops. These signals were synthesized expressly for this study;
## the street recedes away from the glass and the fan stays with the old tower.
const DIR := "res://apartment_preview/art/sound/"
var key: AudioStreamPlayer3D
var tower: AudioStreamPlayer3D
var spin: Tween
var pc_on := false
var street := {}
const STREET_LEVEL := {"room": -22., "kitchen": -23.}

func _ready() -> void:
	var yard := _stream("yard",true)
	var fan := _stream("fan",true)
	var outside := _voice("Passing street",Vector3(2.45,2.,-.32),yard,STREET_LEVEL.room,5.25)
	var outside_kitchen := _voice("Street by the sink",Vector3(5.634,2.,-.32),yard,STREET_LEVEL.kitchen,4.32)
	street = {"room":outside,"kitchen":outside_kitchen}
	for zone:String in street:
		set_window(zone,.0,.0)
	# The tower stands on the old plinth below the window side of the
	# table, not by the drawer unit on the opposite side.
	tower = _voice("Sleeve bearing",Vector3(.40,.2755,.509),fan,-25.,4.2)
	outside.play()
	outside_kitchen.play(4.32)
	tower.volume_db = -62.
	key = _voice("Bakelite click",Vector3.ZERO,_stream("rocker",false),-14.,5.6)
	key.unit_size = .85

func _stream(stem: String, loop: bool) -> AudioStreamWAV:
	var file := DIR+stem+".wav"
	var stream: AudioStreamWAV
	if ResourceLoader.exists(file):
		stream = (load(file) as AudioStreamWAV).duplicate() as AudioStreamWAV
	elif FileAccess.file_exists(file):
		stream = AudioStreamWAV.load_from_file(file)
	if stream and loop:
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.mix_rate*stream.get_length())
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream

func _voice(label: String,p: Vector3,stream: AudioStreamWAV,db: float,radius: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.name = label
	source.stream = stream
	source.position = p
	source.volume_db = db
	source.unit_size = 1.03
	source.max_db = db+3.
	source.max_distance = radius
	source.panning_strength = .54
	source.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(source)
	return source

func switch_click(p: Vector3, on: bool) -> void:
	key.stop()
	key.global_position = p
	key.pitch_scale = 1.06 if on else .95
	key.play()

func set_window(zone: String, aperture: float, fabric: float) -> void:
	if not street.has(zone) or not is_finite(aperture) or not is_finite(fabric):
		return
	var voice: AudioStreamPlayer3D = street[zone]
	# Gain and high-frequency roll-off follow the moving sash directly.
	# Keep both loops running in phase; no mixer bus or master gain changes.
	var opening := clampf(aperture,.0,1.)
	var felt := clampf(fabric,.0,1.)
	var level := float(STREET_LEVEL[zone]) + opening*8.6 - felt*(1.9+.9*opening)
	voice.volume_db = level
	voice.max_db = level+3.
	voice.attenuation_filter_cutoff_hz = lerpf(1750.,9100.,opening)*(1.-.33*felt)
	voice.attenuation_filter_db = lerpf(-18.,-7.5,opening)-3.5*felt

func position_fan(center: Vector3) -> void:
	if tower and center.is_finite():
		tower.global_position = center

func set_running(powered: bool) -> void:
	if powered == pc_on:
		return
	pc_on = powered
	if is_instance_valid(spin) and spin.is_valid():
		spin.kill()
	spin = create_tween().set_parallel(true)
	if powered:
		if not tower.playing:
			tower.pitch_scale = .57
			tower.volume_db = -62.
			tower.play()
		spin.tween_property(tower,"pitch_scale",1.034,.68).set_trans(Tween.TRANS_SINE)
		spin.tween_property(tower,"volume_db",-23.5,.48).set_trans(Tween.TRANS_SINE)
		spin.tween_property(tower,"pitch_scale",1.,.51).set_delay(.68)
		spin.tween_property(tower,"volume_db",-25.,.66).set_delay(.48)
	else:
		spin.tween_property(tower,"pitch_scale",.49,.81).set_trans(Tween.TRANS_SINE)
		spin.tween_property(tower,"volume_db",-64.,.83).set_trans(Tween.TRANS_SINE)
		spin.chain().tween_callback(tower.stop)
