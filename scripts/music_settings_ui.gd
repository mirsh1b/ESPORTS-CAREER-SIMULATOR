extends VBoxContainer

const MusicCatalog = preload("res://scripts/soundtrack.gd")

# Same live player controls in both menus. The autoload survives scene transitions.
var language := "ru"
var music: Node
var picker: OptionButton
var volume: HSlider
var volume_label: Label
var now_playing: Label
var toggle: Button
var mode: OptionButton
var music_switch: CheckButton

func _word(_en: String, ru: String) -> String:
	return ru

func _ready() -> void:
	name = "MusicSettings"
	add_theme_constant_override("separation",8)
	music = get_node_or_null("/root/Soundtrack")
	var title := Label.new()
	title.text = "САУНДТРЕК"
	title.add_theme_font_size_override("font_size",19)
	title.add_theme_color_override("font_color",Color("#ff792d"))
	add_child(title)
	if not is_instance_valid(music):
		var unavailable := Label.new()
		unavailable.text = "Музыкальный плеер недоступен"
		add_child(unavailable)
		return
	now_playing = Label.new()
	now_playing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	now_playing.add_theme_font_size_override("font_size",16)
	add_child(now_playing)
	picker = OptionButton.new()
	picker.name = "TrackPicker"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.clip_text=true
	var tracks: Array = MusicCatalog.TRACKS
	for i in range(tracks.size()):
		var track: Dictionary = tracks[i]
		picker.add_item("%02d. %s · %s · %d BPM" % [i+1,track["title"],track["genre"],track["bpm"]])
	picker.item_selected.connect(_select)
	add_child(picker)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",6)
	add_child(row)
	_button(row,"‹ ПРЕД.",_previous)
	toggle = _button(row,"",_toggle)
	_button(row,"СЛЕД. ›",_next)
	mode = OptionButton.new()
	mode.add_item("По порядку")
	mode.add_item("Случайно")
	mode.add_item("Повтор трека")
	mode.item_selected.connect(_mode_changed)
	row.add_child(mode)
	music_switch = CheckButton.new()
	music_switch.text = "Фоновая музыка"
	music_switch.toggled.connect(_enabled_changed)
	add_child(music_switch)
	volume_label = Label.new()
	add_child(volume_label)
	volume = HSlider.new()
	volume.name = "MusicVolume"
	volume.min_value = 0
	volume.max_value = 100
	volume.step = 1
	volume.custom_minimum_size.y = 25
	volume.value_changed.connect(_volume_changed)
	add_child(volume)
	var note := Label.new()
	note.text = "%d оригинальных инструментальных треков · F8 открывает мини-плеер прямо в игре." % MusicCatalog.TRACKS.size()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color",Color("#a3a8b1"))
	add_child(note)
	music.connect("changed",_refresh)
	_refresh()

func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 32
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _refresh() -> void:
	if not is_instance_valid(music) or not is_instance_valid(picker):
		return
	var index := int(music.get("track_index"))
	var playing := bool(music.get("enabled"))
	if index>=0 and index<picker.item_count:
		picker.select(index)
		now_playing.text = str(music.call("playback_caption"))+" · "+picker.get_item_text(index)
	if not bool(music.get("audio_available")):
		now_playing.text = "Трек недоступен. Выбери другой."
	toggle.text = "ПАУЗА" if playing else "ВОСПРОИЗВЕСТИ"
	music_switch.set_pressed_no_signal(playing)
	mode.select(int(music.get("play_mode")))
	volume.set_value_no_signal(float(music.get("music_volume")))
	volume_label.text = "Громкость музыки · %d%%" % int(music.get("music_volume"))

func _select(index: int) -> void:
	music.call("select_track",index)

func _previous() -> void:
	music.call("previous_track")

func _next() -> void:
	music.call("next_track")

func _toggle() -> void:
	music.call("set_enabled",not bool(music.get("enabled")))

func _enabled_changed(value: bool) -> void:
	music.call("set_enabled",value)

func _mode_changed(index: int) -> void:
	music.call("set_play_mode",index)

func _volume_changed(value: float) -> void:
	music.call("set_music_volume",roundi(value))
