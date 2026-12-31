extends CanvasLayer
# Persistent radio overlay. Only the dock and open panel receive pointer input.
const INK := Color("#f4f3f6")
const MUTED := Color("#becce1")
const ACCENT := Color("#56f5c5")
const SURFACE := Color("#111b2b")
const BORDER := Color("#30435e")
const TextReadability = preload("res://scripts/ui_text_readability.gd")
const WIDTH := 480.0

class Cover extends Control:
	var track := 0
	func _draw() -> void:
		var palette := [Color("#56f5c5"),Color("#65b9d1"),Color("#a59aef"),Color("#8fb99d")]
		var tint: Color=palette[track%palette.size()]
		var r:=Rect2(Vector2.ZERO,size)
		draw_rect(r,Color("#24232e"))
		for i in range(7):
			var p:=float(i)/6.0
			draw_arc(size*Vector2(0.52,0.50),size.x*(0.12+p*0.32),-1.6+p*0.5,4.7+p*0.4,48,tint.lerp(Color("#34313c"),p*0.75),1.2,true)
		var points:=PackedVector2Array()
		for i in range(41):
			var x:=float(i)/40.0
			points.append(Vector2(5+x*(size.x-10),size.y*0.5+sin(x*21.0+track*0.7)*sin(PI*x)*size.y*0.16))
		draw_polyline(points,tint,2.0,true)
		draw_circle(size*0.5,2.7,Color("#fff0de"),true,-1.0,true)

var music: Node
var popup: PanelContainer
var toggle: Button
var picker: OptionButton
var volume: HSlider
var playing: Label
var pause: Button
var shuffle: Button
var repeat_button: Button
var metadata: Label
var status_label: Label
var volume_label: Label
var playlist_label: Label
var count_label: Label
var elapsed: Label
var duration: Label
var progress: ProgressBar
var cover: Cover
var ui_theme: Theme
var _mode_active_skin: StyleBoxFlat
var _mode_idle_skin: StyleBoxFlat
var icon_cache := {}
var last_tick := 0.0
var overlay: Control
var dock: HBoxContainer
var dragging := false
var drag_offset := Vector2.ZERO
var _drag_grip: Control
var _return_focus: WeakRef
const EDGE_MARGIN := 8.0
const POPUP_GAP := 8.0

func _style(fill: Color, edge: Color, radius: int=8, pad: int=8) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: s.set_content_margin(side,pad)
	return s

func _make_theme() -> Theme:
	# These mode styles are fixed overrides, not inherited theme values.
	# Recreate them with the radio theme, never while dragging volume.
	_mode_active_skin = _style(Color("#493129"),ACCENT,7,5)
	_mode_idle_skin = _style(Color("#1a2b41"),BORDER,7,5)
	var t:=Theme.new()
	TextReadability.apply_theme(t)
	for type in ["Button","OptionButton"]:
		t.set_stylebox("normal",type,_style(Color("#1a2b41"),BORDER,7,5))
		t.set_stylebox("hover",type,_style(Color("#273f5b"),ACCENT,7,5))
		t.set_stylebox("pressed",type,_style(Color("#493129"),ACCENT,7,5))
		var focus:=_style(Color.TRANSPARENT,ACCENT,7,5)
		focus.draw_center=false
		t.set_stylebox("focus",type,focus)
		for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: t.set_color(key,type,INK)
		for key in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]: t.set_color(key,type,INK)
	t.set_stylebox("panel","PopupMenu",_style(SURFACE,BORDER,7,6))
	t.set_stylebox("hover","PopupMenu",_style(Color("#473128"),ACCENT,4,4))
	t.set_color("font_color","PopupMenu",INK)
	t.set_color("font_hover_color","PopupMenu",INK)
	t.set_constant("v_separation","PopupMenu",7)
	t.set_stylebox("slider","HSlider",_style(Color("#30435e"),Color("#30435e"),3,3))
	t.set_stylebox("grabber_area","HSlider",_style(ACCENT,ACCENT,3,3))
	t.set_stylebox("grabber_area_highlight","HSlider",_style(Color("#ffad85"),ACCENT,3,3))
	return t

func _icon(key: String) -> Texture2D:
	if icon_cache.has(key): return icon_cache[key]
	var shapes: Dictionary={
		"grip":"<path d='M9 5h.01M15 5h.01M9 12h.01M15 12h.01M9 19h.01M15 19h.01' stroke-width='3.2'/>",
		"radio":"<path d='M4 13v-2m4 6V7m4 14V3m4 14V7m4 6v-2'/>",
		"close":"<path d='m6 6 12 12M18 6 6 18'/>",
		"prev":"<path d='M5 5v14'/><path fill='white' d='m19 5-11 7 11 7z'/>",
		"next":"<path d='M19 5v14'/><path fill='white' d='m5 5 11 7-11 7z'/>",
		"play":"<path fill='white' d='m8 5 12 7-12 7z'/>",
		"pause":"<path stroke-width='4' d='M8 5v14m8-14v14'/>",
		"shuffle":"<path d='M3 6h3c4 0 7 12 12 12h3m-4-4 4 4-4 4M3 18h3c2 0 3-2 4-4m4-4c1-2 2-4 4-4h3m-4-4 4 4-4 4'/>",
		"repeat":"<path d='m17 2 4 4-4 4M21 6H7a4 4 0 0 0-4 4m4 12-4-4 4-4M3 18h14a4 4 0 0 0 4-4'/>",
		"volume":"<path d='M3 9h4l5-4v14l-5-4H3zM16 8a6 6 0 0 1 0 8m3-11a10 10 0 0 1 0 14'/>"
	}
	var svg:="<svg xmlns='http://www.w3.org/2000/svg' width='22' height='22' viewBox='0 0 24 24' fill='none' stroke='white' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'>"+str(shapes[key])+"</svg>"
	var img:=Image.new()
	img.load_svg_from_string(svg)
	var tex:=ImageTexture.create_from_image(img)
	icon_cache[key]=tex
	return tex

func _label(parent: Control, caption: String, pixels: int, tint: Color=INK) -> Label:
	var l:=Label.new()
	l.text=caption
	l.add_theme_font_override("font",TextReadability.overlay_font(tint==ACCENT or pixels>=20))
	l.add_theme_font_size_override("font_size",maxi(TextReadability.BODY,pixels))
	l.add_theme_color_override("font_color",tint)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _row(parent: Control, gap: int=8) -> HBoxContainer:
	var r:=HBoxContainer.new()
	r.add_theme_constant_override("separation",gap)
	parent.add_child(r)
	return r

func _spacer(parent: Control) -> void:
	var c:=Control.new()
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)

func _button(parent: Control, key: String, hint: String, action: Callable, width: float=42, height: float=34) -> Button:
	var b:=Button.new()
	b.name="MiniMusic"+key.capitalize()
	b.icon=_icon(key)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size=Vector2(width,height)
	b.tooltip_text=hint
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func setup(service: Node) -> void:
	music=service
	layer=25
	ui_theme=_make_theme()
	overlay=Control.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.theme=ui_theme
	dock=HBoxContainer.new()
	dock.name="MiniMusicDock"
	dock.mouse_filter=Control.MOUSE_FILTER_IGNORE
	dock.add_theme_constant_override("separation",2)
	overlay.add_child(dock)
	_grip(dock,"MiniMusicDockGrip",36)
	toggle=_button(dock,"radio","Радио · F8",_flip,94,36)
	toggle.name="MiniMusicToggle"
	toggle.text="РАДИО"
	toggle.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	popup=PanelContainer.new()
	popup.name="MiniMusicPanel"
	overlay.add_child(popup)
	popup.custom_minimum_size.x=WIDTH
	popup.size=Vector2(WIDTH,311)
	var panel_style:=_style(SURFACE,BORDER,12,12)
	panel_style.shadow_color=Color(0,0,0,0.45)
	panel_style.shadow_size=10
	panel_style.shadow_offset=Vector2(0,4)
	popup.add_theme_stylebox_override("panel",panel_style)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",9)
	popup.add_child(body)
	var header:=_row(body,5)
	_grip(header,"MiniMusicPanelGrip",28)
	_label(header,"ECS  /  РАДИО",14,ACCENT)
	_spacer(header)
	_label(header,"F8",11,MUTED)
	_button(header,"close","Свернуть",_flip,28,28)
	var track_row:=_row(body,12)
	cover=Cover.new()
	cover.custom_minimum_size=Vector2(82,82)
	cover.mouse_filter=Control.MOUSE_FILTER_IGNORE
	track_row.add_child(cover)
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",2)
	track_row.add_child(info)
	status_label=_label(info,"",11,ACCENT)
	playing=_label(info,"",24,INK)
	metadata=_label(info,"",12,MUTED)
	for label in [status_label,playing,metadata]:
		label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	progress=ProgressBar.new()
	progress.name="MiniMusicProgress"
	progress.show_percentage=false
	progress.custom_minimum_size.y=7
	progress.max_value=1.0
	progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
	progress.add_theme_stylebox_override("background",_style(Color("#36323d"),Color("#36323d"),3,0))
	progress.add_theme_stylebox_override("fill",_style(ACCENT,ACCENT,3,0))
	body.add_child(progress)
	var clocks:=_row(body)
	elapsed=_label(clocks,"0:00",11,MUTED)
	_spacer(clocks)
	duration=_label(clocks,"—",11,MUTED)
	var transport:=_row(body,7)
	transport.alignment=BoxContainer.ALIGNMENT_CENTER
	shuffle=_button(transport,"shuffle","Случайный порядок",func(): music.set_play_mode(0 if music.play_mode==1 else 1))
	_button(transport,"prev","Предыдущий трек",func(): music.previous_track())
	pause=_button(transport,"pause","Пауза",func(): music.set_enabled(not music.enabled),52,38)
	pause.add_theme_stylebox_override("normal",_style(Color("#bd482a"),ACCENT,9,5))
	pause.add_theme_stylebox_override("hover",_style(Color("#dd5d38"),ACCENT,9,5))
	_button(transport,"next","Следующий трек",func(): music.next_track())
	repeat_button=_button(transport,"repeat","Повтор трека",func(): music.set_play_mode(0 if music.play_mode==2 else 2))
	var volume_row:=_row(body)
	var glyph:=TextureRect.new()
	glyph.texture=_icon("volume")
	glyph.custom_minimum_size=Vector2(18,18)
	glyph.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.modulate=MUTED
	glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
	volume_row.add_child(glyph)
	volume=HSlider.new()
	volume.name="MiniMusicVolume"
	volume.min_value=0
	volume.max_value=100
	volume.step=1
	volume.custom_minimum_size.y=22
	volume.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	volume_row.add_child(volume)
	volume.value_changed.connect(func(v:float): music.set_music_volume(roundi(v)))
	volume_label=_label(volume_row,"30%",12,MUTED)
	volume_label.custom_minimum_size.x=58
	volume_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var playlist:=_row(body)
	playlist_label=_label(playlist,"ПЛЕЙЛИСТ",11,MUTED)
	_spacer(playlist)
	count_label=_label(playlist,str(music.TRACKS.size())+" ТРЕКА",11,MUTED)
	picker=OptionButton.new()
	picker.name="MiniMusicTrack"
	picker.clip_text=true
	picker.custom_minimum_size.y=40
	picker.get_popup().max_size=Vector2i(880,364)
	picker.add_theme_font_size_override("font_size",17)
	picker.add_theme_font_override("font",TextReadability.overlay_font())
	picker.get_popup().about_to_popup.connect(_position_playlist,CONNECT_DEFERRED)
	for i in range(music.TRACKS.size()):
		var track: Dictionary=music.TRACKS[i]
		picker.add_item("%02d  ·  %s  /  %s"%[i+1,track["title"],track["genre"]])
	body.add_child(picker)
	picker.item_selected.connect(func(i:int): music.select_track(i))
	popup.hide()
	set_process_shortcut_input(false)
	overlay.resized.connect(_layout_overlay,CONNECT_DEFERRED)
	popup.resized.connect(_layout_overlay,CONNECT_DEFERRED)
	dock.resized.connect(_layout_overlay,CONNECT_DEFERRED)
	_layout_overlay.call_deferred()
	set_process(false)
	music.changed.connect(refresh)
	refresh()

# Store a relative position rather than raw pixels so the radio remains
# reachable after changing resolution, fullscreen mode or UI scale.
static func dock_travel(area: Vector2,extent: Vector2) -> Vector2:
	return (area-extent-Vector2.ONE*EDGE_MARGIN*2.0).max(Vector2.ZERO)

static func dock_origin(area: Vector2,extent: Vector2,fraction: Vector2) -> Vector2:
	var margin := (area-extent).max(Vector2.ZERO).min(Vector2.ONE*EDGE_MARGIN)
	return margin+dock_travel(area,extent)*fraction.clamp(Vector2.ZERO,Vector2.ONE)

static func dock_fraction(area: Vector2,extent: Vector2,origin: Vector2) -> Vector2:
	var travel := dock_travel(area,extent)
	var margin := dock_origin(area,extent,Vector2.ZERO)
	var offset := origin-margin
	return Vector2(clampf(offset.x/travel.x,0.0,1.0) if travel.x>0.0 else 0.0,clampf(offset.y/travel.y,0.0,1.0) if travel.y>0.0 else 0.0)

func _grip(parent: Control,node_name: String,height: float) -> void:
	# A drag handle is not a toggle button: consuming the release outside the
	# original rectangle must not leave BaseButton in its pressed state.
	var grip:=PanelContainer.new()
	grip.name=node_name
	grip.custom_minimum_size=Vector2(26,height)
	grip.mouse_default_cursor_shape=Control.CURSOR_MOVE
	grip.mouse_filter=Control.MOUSE_FILTER_STOP
	grip.tooltip_text="Перетащить радио"
	grip.add_theme_stylebox_override("panel",_style(Color("#1a2b41"),BORDER,6,2))
	parent.add_child(grip)
	var glyph:=TextureRect.new()
	glyph.texture=_icon("grip")
	glyph.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
	grip.add_child(glyph)
	grip.visibility_changed.connect(func():
		if grip==_drag_grip and not grip.is_visible_in_tree(): _finish_drag())
	grip.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			drag_offset=overlay.get_local_mouse_position()-dock.position
			_drag_grip=grip
			dragging=true
			grip.accept_event())

func _layout_overlay() -> void:
	if not is_instance_valid(overlay) or not is_instance_valid(dock) or not is_instance_valid(popup): return
	if overlay.size.x<=0.0 or overlay.size.y<=0.0: return
	dock.size=dock.get_combined_minimum_size()
	dock.position=dock_origin(overlay.size,dock.size,music.radio_position)
	if not popup.visible: return
	popup.size=Vector2(WIDTH,311).max(popup.get_combined_minimum_size())
	var available := overlay.size
	var lower := dock.position.y+dock.size.y+POPUP_GAP
	var upper := dock.position.y-popup.size.y-POPUP_GAP
	var y := upper if upper>=EDGE_MARGIN else lower
	# If there is no vertical room, try alongside the dock.
	var x := dock.position.x+dock.size.x-popup.size.x
	if upper<EDGE_MARGIN and lower+popup.size.y>available.y-EDGE_MARGIN:
		y=dock.position.y
		var left := dock.position.x-popup.size.x-POPUP_GAP
		var right := dock.position.x+dock.size.x+POPUP_GAP
		if left>=EDGE_MARGIN: x=left
		elif right+popup.size.x<=available.x-EDGE_MARGIN: x=right
	var max_origin := (available-popup.size-Vector2.ONE*EDGE_MARGIN).max(Vector2.ONE*EDGE_MARGIN)
	popup.position=Vector2(x,y).clamp(Vector2.ONE*EDGE_MARGIN,max_origin)

func _position_playlist() -> void:
	var menu:=picker.get_popup()
	if not menu.visible: return
	var y:=popup.position.y-menu.size.y-POPUP_GAP
	if y<EDGE_MARGIN: y=popup.position.y+popup.size.y+POPUP_GAP
	var limit:=overlay.size-Vector2(menu.size)-Vector2.ONE*EDGE_MARGIN
	menu.position=Vector2i(Vector2(picker.global_position.x,y).clamp(Vector2.ONE*EDGE_MARGIN,limit))
	menu.scroll_to_item(picker.selected)

func _input(event: InputEvent) -> void:
	if not dragging: return
	if event is InputEventMouseMotion:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_finish_drag()
			return
		music.radio_position=dock_fraction(overlay.size,dock.size,overlay.get_local_mouse_position()-drag_offset)
		_layout_overlay()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		_finish_drag()
		get_viewport().set_input_as_handled()

func _finish_drag() -> void:
	if not dragging: return
	dragging=false
	_drag_grip=null
	music.save_preferences()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT: _finish_drag()

# In the career UI the launcher is a real layout-managed toolbar button.
# The expanded panel remains movable; its stored position is unchanged.
func set_embedded(value: bool) -> void:
	if is_instance_valid(dock): dock.visible=not value

func toggle_panel() -> void:
	if is_instance_valid(popup): _flip()

func _flip(keyboard: bool = false) -> void:
	var viewport := get_viewport()
	var focus := viewport.gui_get_focus_owner()
	popup.visible = not popup.visible
	set_process(popup.visible)
	set_process_shortcut_input(popup.visible and keyboard)
	if popup.visible:
		refresh()
		_layout_overlay.call_deferred()
		if keyboard:
			if is_instance_valid(focus) and not popup.is_ancestor_of(focus): _return_focus = weakref(focus)
			pause.grab_focus()
		return
	picker.get_popup().hide()
	var from_radio := is_instance_valid(focus) and popup.is_ancestor_of(focus)
	if is_instance_valid(focus) and (from_radio or focus==toggle): focus.release_focus()
	var previous: Control = _return_focus.get_ref() as Control if _return_focus else null
	_return_focus = null
	# The old page could have been replaced, or the user may have picked
	# another control while the radio was open. Do not steal its focus.
	if not from_radio or is_instance_valid(viewport.gui_get_focus_owner()) or not is_instance_valid(previous): return
	if previous.is_queued_for_deletion() or not previous.is_visible_in_tree() or previous.get_viewport()!=viewport: return
	if not previous.can_process() or previous.get_focus_mode_with_override()==Control.FOCUS_NONE: return
	if previous is BaseButton and previous.disabled: return
	previous.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F8 and is_instance_valid(popup):
		if not popup.visible and _dialog_blocks_radio(): return
		get_viewport().set_input_as_handled()
		_flip(true)

func _shortcut_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo or key.keycode!=KEY_ESCAPE: return
	if key.alt_pressed or key.ctrl_pressed or key.meta_pressed or key.shift_pressed: return
	if not is_instance_valid(popup) or not popup.visible or picker.get_popup().visible: return
	var viewport := get_viewport()
	var focus := viewport.gui_get_focus_owner()
	if not is_instance_valid(focus) or not popup.is_ancestor_of(focus) or _dialog_blocks_radio(): return
	# This runs before the scene's normal unhandled Escape navigation.
	viewport.set_input_as_handled()
	_flip()

func _dialog_blocks_radio() -> bool:
	var window := get_window()
	if not is_instance_valid(window) or not window.has_focus() or get_last_exclusive_window()!=window: return true
	# Real dialogs outrank this overlay. Tooltips do not own input.
	for other: Window in get_viewport().get_embedded_subwindows():
		if other.exclusive or not other.get_flag(Window.FLAG_NO_FOCUS) or not other.get_flag(Window.FLAG_MOUSE_PASSTHROUGH): return true
	var own_id := window.get_window_id()
	for native_id in DisplayServer.get_window_list():
		if native_id != own_id and (not DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,native_id)
				or not DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH,native_id)): return true
	var scene := get_tree().current_scene
	if is_instance_valid(scene):
		for child in scene.get_children():
			if child is CanvasLayer and child.visible and child.has_method("popup_centered"): return true
	return false

func _clock(value:float) -> String:
	var seconds:=maxi(0,int(value))
	return "%d:%02d"%[seconds/60,seconds%60]

func _process(delta: float) -> void:
	last_tick+=delta
	if last_tick<0.20: return
	last_tick=0.0
	_tick()

func _tick() -> void:
	var p: AudioStreamPlayer=music.player
	var total:=p.stream.get_length() if is_instance_valid(p) and p.stream!=null else 0.0
	var position:=clampf(p.get_playback_position(),0.0,total) if total>0.0 else 0.0
	progress.value=position/total if total>0.0 else 0.0
	elapsed.text=_clock(position)
	duration.text=_clock(total) if total>0.0 else "—"

func _selected(b: Button, active: bool) -> void:
	var skin := _mode_active_skin if active else _mode_idle_skin
	var ink := ACCENT if active else MUTED
	if not b.has_theme_stylebox_override(&"normal") or b.get_theme_stylebox(&"normal")!=skin:
		b.add_theme_stylebox_override(&"normal",skin)
	if not b.has_theme_color_override(&"icon_normal_color") or b.get_theme_color(&"icon_normal_color")!=ink:
		b.add_theme_color_override(&"icon_normal_color",ink)

func refresh() -> void:
	# The dock has a fixed caption; current track controls are populated
	# synchronously by _flip when either mouse or F8 opens the panel.
	if not is_instance_valid(popup) or not popup.is_visible_in_tree(): return
	var index:=int(music.track_index)
	var track: Dictionary=music.TRACKS[index]
	picker.select(index)
	playing.text=str(track["title"])
	playing.tooltip_text=playing.text
	metadata.text="%s  ·  %d BPM"%[track["genre"],track["bpm"]]
	metadata.tooltip_text=metadata.text
	status_label.text = str(music.call("playback_caption"))
	playlist_label.text="ПЛЕЙЛИСТ"
	count_label.text="%02d / %02d"%[index+1,music.TRACKS.size()]
	# The control already redraws on resize or show; the only additional
	# drawing input for this procedural cover is the track palette.
	if cover.track!=index:
		cover.track=index
		cover.queue_redraw()
	pause.icon=_icon("pause" if music.enabled else "play")
	pause.tooltip_text="Пауза" if music.enabled else "Воспроизвести"
	_selected(shuffle,music.play_mode==1)
	_selected(repeat_button,music.play_mode==2)
	volume.set_value_no_signal(music.music_volume)
	volume_label.text=str(music.music_volume)+"%"
	volume.tooltip_text=volume_label.text
	_tick()
