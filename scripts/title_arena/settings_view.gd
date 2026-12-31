extends "res://scripts/title_arena/surface.gd"
## Shared settings screen. Hosts own navigation and persistence.
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const Toggle = preload("res://scripts/title_arena/switch.gd")
const Volume = preload("res://scripts/title_arena/slider.gd")
const Cover = preload("res://scripts/title_arena/artwork.gd")
const AutosavePreferencesUI = preload("res://scripts/autosave_preferences_ui.gd")
const LEFT:=134
const RIGHT:=1132
const W:=867
const OPTIONS_W:=353
signal action_requested(kind:String,slot:int)
signal commit_requested(values:Dictionary)
signal defaults_requested
signal radio_requested(kind:String,value:int)
var display_options:OptionButton
var resolution_options:OptionButton
var fps_options:OptionButton
var autosave_options:OptionButton
var vsync_toggle:CheckButton
var animation_toggle:CheckButton
var volume_slider:HSlider
var music_switch:CheckButton
var music_volume:HSlider
var picker:OptionButton
var play_mode:OptionButton
var transport:Button
var transport_icon:Control
var music_status:Label
var status:Label
var percent:Label
var resolution_hint:Label
var choices:Array
var tracks:Array
var current_music:Dictionary
var nav:Array[Control]=[]

func build_live(values:Dictionary) -> void:
	var options:=[]
	for resolution in preload("res://scripts/game_settings.gd").RESOLUTIONS:
		options.append("%d × %d"%[resolution.x,resolution.y])
	var radio:=get_node_or_null("/root/Soundtrack")
	radio_requested.connect(_change_music)
	build(values,options,preload("res://scripts/soundtrack.gd").TRACKS,_music_state(radio))
	if radio: radio.changed.connect(_refresh_arena_music)

func _music_state(radio:Node) -> Dictionary:
	if not is_instance_valid(radio): return {}
	return {"enabled":radio.enabled,"index":radio.track_index,"mode":radio.play_mode,"volume":radio.music_volume,"available":radio.audio_available,"playback_caption":radio.call("playback_caption")}

func _refresh_arena_music() -> void:
	if not is_inside_tree(): return
	var radio:=get_node_or_null("/root/Soundtrack")
	if radio: refresh_music(_music_state(radio))

func _change_music(method:String,value:int) -> void:
	var radio:=get_node_or_null("/root/Soundtrack")
	if not radio: return
	match method:
		"select_track": radio.select_track(value)
		"previous_track": radio.previous_track()
		"next_track": radio.next_track()
		"set_enabled": radio.set_enabled(bool(value))
		"set_music_volume": radio.set_music_volume(value)
		"set_play_mode": radio.set_play_mode(value)

func build(values:Dictionary,resolutions:Array,track_list:Array,music:Dictionary) -> void:
	begin(true)
	choices=resolutions
	tracks=track_list
	var tag := hbox(14)
	pos(tag,LEFT+4,62,860,36)
	tag.add_child(preload("res://scripts/game_brand.gd").view(Vector2(40,40)))
	tag.add_child(label("ДЛЯ ВСЕХ КАРЬЕР",18,SUB,BOLD,HORIZONTAL_ALIGNMENT_LEFT,3))
	pos(label("Настройки",65,PAPER,BOLD),LEFT,95,740,96)
	var actions:=_header_actions()
	rule(205)
	for x in [LEFT,RIGHT]:
		var card := Panel.new()
		card.mouse_filter=MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel",box(Color("#111b2bec"),EDGE,12))
		pos(card,x-34,226,W+68,766)
		rule(226,x,96,ACCENT)
	_heading(LEFT,260,"Экран","monitor")
	_text(LEFT,331,"Режим окна")
	display_options = _choice("MenuDisplayMode","Режим окна",["Оконный","Развёрнутый","Полноэкранный"],values.mode,LEFT+W-OPTIONS_W,331)
	display_options.item_selected.connect(_display_changed)
	rule(409,LEFT,W)
	_text(LEFT,427,"Разрешение")
	resolution_hint=label("Только в оконном режиме",17,SUB)
	pos(resolution_hint,LEFT,473,480,28)
	resolution_options = _choice("MenuResolution","Разрешение окна",choices,values.resolution,LEFT+W-OPTIONS_W,435)
	_display_changed(values.mode)
	rule(514,LEFT,W)
	_text(LEFT,531,"Ограничение FPS")
	fps_options=_choice("MenuFpsLimit","Ограничение FPS",preload("res://scripts/game_settings.gd").fps_labels(),values.fps,LEFT+W-OPTIONS_W,531)
	rule(609,LEFT,W)
	_text(LEFT,627,"Вертикальная синхронизация")
	vsync_toggle=_toggle("MenuVSync","Вертикальная синхронизация",values.vsync,LEFT+W-72,627)
	_heading(LEFT,704,"Интерфейс","layers")
	_text(LEFT,762,"Анимации страниц")
	animation_toggle=_toggle("MenuAnimations","Анимации страниц",values.animations,LEFT+W-72,762)
	rule(829,LEFT,W)
	_text(LEFT,835,"Масштаб интерфейса")
	pos(label(InterfaceUI.SCALE_LABELS[0],22,SUB,BOLD,HORIZONTAL_ALIGNMENT_RIGHT),LEFT+W-240,835,237,59)
	rule(901,LEFT,W)
	_text(LEFT,909,AutosavePreferencesUI.TITLE)
	pos(label(AutosavePreferencesUI.SHORT_HINT,17,SUB),LEFT,953,480,28)
	var selected := AutosavePreferencesUI.index_for(int(values.get(AutosavePreferencesUI.KEY,AutosavePreferencesUI.DEFAULT_MINUTES)))
	autosave_options=_choice("MenuAutosaveInterval",AutosavePreferencesUI.TITLE,AutosavePreferencesUI.labels(),selected,LEFT+W-OPTIONS_W,914)
	AutosavePreferencesUI.prepare(autosave_options)
	AutosavePreferencesUI.title_tooltip(autosave_options)
	autosave_options.disabled=not values.has(AutosavePreferencesUI.KEY)
	_heading(RIGHT,260,"Звук","sound")
	volume_slider=_volume("MenuMasterVolume","Общая громкость",RIGHT,336,values.volume)
	_heading(RIGHT,457,"Саундтрек","music")
	if tracks.is_empty() or music.is_empty():
		pos(label("Музыкальный плеер недоступен",22,SUB),RIGHT,540,W,70)
	else: _music(music)
	rule(1007)
	var go_back:=hbox(11)
	pos(go_back,LEFT,1052,269,64)
	chip(go_back,"Esc")
	go_back.add_child(label(_back_caption(),20,SUB))
	status=label("Музыка меняется сразу. Остальные параметры нужно сохранить.",19,SUB)
	pos(status,LEFT+215,1043,808,82)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var restore:=small_action("MenuRestoreDefaults","Сбросить настройки","reset",defaults_requested.emit)
	pos(restore,RIGHT+111,1045,330,77)
	var save:=small_action("MenuApplySettings","Применить и сохранить","check",_commit,true)
	pos(save,RIGHT+462,1045,405,77)
	nav.append_array([restore,save])
	nav.append_array(actions)
	for i in nav.size():
		var next:=nav[(i+1)%nav.size()]
		nav[i].focus_next=nav[i].get_path_to(next)
		nav[i].focus_previous=nav[i].get_path_to(nav[posmod(i-1,nav.size())])
	_refresh_tab_order()
	request_initial_focus(display_options)

func _back_caption() -> String:
	return "В меню"

func _header_actions() -> Array[Control]:
	var go_home:=small_action("MenuBack","В главное меню","back",action_requested.emit.bind("HOME",0))
	pos(go_home,RIGHT-45,100,258,64)
	var saves:=small_action("MenuSaves","Сохранения","save",action_requested.emit.bind("SLOTS",0),false,true)
	pos(saves,RIGHT+237,100,260,64)
	var about:=small_action("MenuAbout","Об игре","info",action_requested.emit.bind("ABOUT",0),false,true)
	pos(about,RIGHT+517,100,169,64)
	var quit:=small_action("MenuQuit","Выйти","exit",action_requested.emit.bind("QUIT",0),false,true)
	pos(quit,RIGHT+712,100,155,64)
	return [go_home,saves,about,quit]

func _heading(x:int,y:int,text:String,kind:String) -> void:
	var r := hbox(18)
	pos(r,x,y,W,51)
	r.add_child(Glyph.new(kind,ACCENT,34))
	r.add_child(label(text,32,PAPER,BOLD))
	if kind=="music" and not tracks.is_empty():
		gap(r,0,0,true)
		var tune := radio_button("Мини-плеер",action_requested.emit.bind("RADIO",0))
		r.add_child(tune)
		nav.append(tune)

func _text(x:int,y:int,text:String) -> void:
	pos(label(text,23,PAPER),x,y,512,59)

func _choice(id:String,title:String,options:Array,initial:int,x:int,y:int,w:int=OPTIONS_W) -> OptionButton:
	var op := OptionButton.new()
	op.name=id
	op.accessibility_name=title
	op.fit_to_longest_item=false
	op.clip_text=true
	op.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	op.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	op.focus_mode=FOCUS_ALL
	op.add_theme_font_override("font",BOLD)
	op.add_theme_font_size_override("font_size",21)
	op.add_theme_constant_override("arrow_margin",18)
	for key in ["font_color","font_focus_color","font_hover_color","font_hover_pressed_color","font_pressed_color"]:
		op.add_theme_color_override(key,PAPER)
	for key in ["icon_normal_color","icon_focus_color","icon_hover_color","icon_pressed_color","icon_hover_pressed_color","icon_disabled_color"]:
		op.add_theme_color_override(key,Color.WHITE)
	op.add_theme_constant_override("modulate_arrow",0)
	var arrow:=Image.new()
	arrow.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='18' height='18' viewBox='0 0 18 18'><path d='M4 7l5 5 5-5' fill='none' stroke='#afc2d6' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'/></svg>")
	op.add_theme_icon_override("arrow",ImageTexture.create_from_image(arrow))
	op.add_theme_color_override("font_disabled_color",Color("#94a6bb"))
	op.add_theme_stylebox_override("normal",box(Color("#0d1626"),Color("#3a4b64"),8,1,19))
	op.add_theme_stylebox_override("hover",box(Color("#1e3048"),Color("#5c7696"),8,1,19))
	op.add_theme_stylebox_override("pressed",box(Color("#202d3f"),ACCENT,8,1,19))
	op.add_theme_stylebox_override("focus",outline())
	op.add_theme_stylebox_override("disabled",box(Color("#101924"),Color("#253349"),8,1,19))
	var opts:=op.get_popup()
	opts.add_theme_font_override("font",REG)
	opts.add_theme_font_size_override("font_size",20)
	opts.add_theme_constant_override("v_separation",15)
	opts.add_theme_stylebox_override("panel",box(Color("#111b2c"),EDGE,8,1,12))
	opts.add_theme_stylebox_override("hover",box(Color("#33455c"),CLEAR,5))
	opts.max_size=Vector2i(1000,396 if id=="TrackPicker" else 552)
	for opt in options: op.add_item(str(opt))
	op.select(initial)
	op.tooltip_text=op.get_item_text(initial)
	op.item_selected.connect(func(idx:int)->void: op.tooltip_text=op.get_item_text(idx))
	pos(op,x,y,w,59)
	nav.append(op)
	return op

func _toggle(id:String,title:String,value:bool,x:int,y:int) -> CheckButton:
	var c:=Toggle.new()
	c.name=id
	c.accessibility_name=title
	c.button_pressed=value
	pos(c,x,y,76,59)
	nav.append(c)
	return c

func _volume(id:String,title:String,x:int,y:int,amount:int) -> HSlider:
	pos(label(title,23),x,y,W-120,39)
	var pct:=label("%d%%"%amount,22,ACCENT,BOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	pos(pct,x+W-112,y,112,39)
	var slider:=Volume.new()
	slider.name=id
	slider.accessibility_name=title
	slider.value=amount
	slider.value_changed.connect(func(v:float)->void:pct.text="%d%%"%roundi(v))
	pos(slider,x-4,y+43,W+8,43)
	nav.append(slider)
	if id=="MusicVolume": percent=pct
	return slider

func _display_changed(mode:int) -> void:
	resolution_options.disabled = mode!=0
	resolution_hint.visible=mode!=0
	resolution_options.tooltip_text = "Разрешение окна\nСначала выбери оконный режим." if mode!=0 else "Разрешение окна"
	_refresh_tab_order()

func _refresh_tab_order() -> void:
	if not is_instance_valid(fps_options): return
	var target:OptionButton=fps_options if resolution_options.disabled else resolution_options
	display_options.focus_next=display_options.get_path_to(target)
	fps_options.focus_previous=fps_options.get_path_to(display_options if resolution_options.disabled else resolution_options)

func _commit() -> void:
	commit_requested.emit({"mode":display_options.selected,"resolution":resolution_options.selected,"fps":fps_options.selected,
		"vsync":vsync_toggle.button_pressed,"animations":animation_toggle.button_pressed,"volume":roundi(volume_slider.value),
		AutosavePreferencesUI.KEY:AutosavePreferencesUI.selected_minutes(autosave_options)})

func _music(music:Dictionary) -> void:
	var art_frame:=Panel.new()
	art_frame.add_theme_stylebox_override("panel",box(Color("#111c2dea"),Color("#354760"),12))
	pos(art_frame,RIGHT,531,W,210)
	pos(Cover.new(),RIGHT+18,549,174,174)
	music_status=label("",17,ACCENT,BOLD)
	pos(music_status,RIGHT+215,542,631,34)
	var track_choices:=[]
	for i in tracks.size():
		var tr:Dictionary=tracks[i]
		track_choices.append("%02d.  %s   ·   %s   ·   %s BPM"%[i+1,tr.title,tr.genre,tr.bpm])
	picker=_choice("TrackPicker","Выбрать трек",track_choices,music.index,RIGHT+214,583,630)
	picker.item_selected.connect(func(idx:int)->void:radio_requested.emit("select_track",idx))
	var prev:=_player_button("MusicPrevious","Предыдущий трек","prev",RIGHT+214,658,false)
	prev.pressed.connect(func()->void: radio_requested.emit("previous_track",0))
	transport=_player_button("MusicPlayPause","Пауза","pause",RIGHT+288,658,true)
	transport_icon=transport.get_child(0)
	transport.pressed.connect(func()->void: radio_requested.emit("set_enabled",int(not current_music.enabled)))
	var next:=_player_button("MusicNext","Следующий трек","next",RIGHT+362,658,false)
	next.pressed.connect(func()->void: radio_requested.emit("next_track",0))
	play_mode=_choice("MusicMode","Порядок воспроизведения",["По порядку","Случайно","Повтор трека"],music.mode,RIGHT+466,658,378)
	play_mode.item_selected.connect(func(idx:int)->void:radio_requested.emit("set_play_mode",idx))
	_text(RIGHT,763,"Фоновая музыка")
	music_switch=_toggle("MusicEnabled","Фоновая музыка",music.enabled,RIGHT+W-72,763)
	music_switch.toggled.connect(func(enabled:bool)->void:radio_requested.emit("set_enabled",int(enabled)))
	rule(842,RIGHT,W)
	music_volume=_volume("MusicVolume","Громкость музыки",RIGHT,872,music.volume)
	music_volume.value_changed.connect(func(v:float)->void:radio_requested.emit("set_music_volume",roundi(v)))
	refresh_music(music)

func _player_button(id:String,title:String,glyph:String,x:int,y:int,primary:bool) -> Button:
	var c:=button(id,Callable(),title,primary)
	c.tooltip_text=title
	pos(c,x,y,60,59)
	var icon:=Glyph.new(glyph,INK if primary else PAPER,24)
	c.add_child(icon)
	icon.position=Vector2(18,17)
	icon.size=Vector2(24,24)
	nav.append(c)
	return c

func refresh_music(music:Dictionary) -> void:
	if not is_instance_valid(picker): return
	current_music=music
	picker.select(music.index)
	picker.tooltip_text=picker.get_item_text(music.index)
	play_mode.select(music.mode)
	play_mode.tooltip_text=play_mode.get_item_text(music.mode)
	music_volume.set_value_no_signal(music.volume)
	music_volume.queue_redraw()
	percent.text="%d%%"%music.volume
	music_switch.set_pressed_no_signal(music.enabled)
	music_switch.queue_redraw()
	transport_icon.kind="pause" if music.enabled else "play"
	transport_icon.queue_redraw()
	transport.tooltip_text="Пауза" if music.enabled else "Продолжить"
	transport.accessibility_name=transport.tooltip_text
	var state := str(music.get("playback_caption","ВЫБРАН" if music.enabled else "ПАУЗА"))
	music_status.text="%s   /   %02d ИЗ %02d"%[state,music.index+1,tracks.size()] if music.get("available",true) else "Трек недоступен. Выбери другой."
