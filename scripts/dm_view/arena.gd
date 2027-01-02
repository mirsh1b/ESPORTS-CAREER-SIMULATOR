extends VBoxContainer

signal stage_created(view)

const Trail = preload("res://scripts/dm_view/trail.gd")
const Route = preload("res://scripts/dm_view/cadence.gd")
const Ledger = preload("res://scripts/dm_view/ledger.gd")
const Stage = preload("res://scripts/dm_view/stage.gd")
const Flow = preload("res://scripts/dm_view/timeline.gd")
const Hud = preload("res://scripts/dm_view/hud.gd")
const Scoreboard = preload("res://scripts/dm_view/scoreboard.gd")
const SpeedStrip = preload("res://scripts/dm_view/speed_strip.gd")
const UISizes = preload("res://scripts/interface_ui.gd")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const INK := Color("#071515")
const TEXT := Color("#eff8f6")
const TEAL := Color("#4df5ce")
const RED := Color("#ffa076")
const BOARD_MINIMUM := Vector2(320.0,155.0)
const BOARD_HINT := "Удерживайте TAB, чтобы посмотреть счёт. Щелчок закрепляет табло без паузы."
const DEFAULT_VOLUME := 0.53

static var _volume := DEFAULT_VOLUME
static var _last_audible_volume := DEFAULT_VOLUME
static var _muted := false
static var _quality := 0
var qualify: Callable
var training_live: Callable
# The practice studio reuses this view, but not the career DM announcer.
var streak_audio_enabled := false
var trace := Ledger.new()
var flow := Flow.new()
var stage: Stage
var hud := Hud.new()
var picture := TextureRect.new()
var display := Control.new()
var _host: WeakRef
var _toolbar := HFlowContainer.new()
var _session: Dictionary
var _snapshot := []
var _standard := []
var _live := false
var _watching := false
var _dirty := true
var _watch_button: Button
var _table_button: Button
var _restore_speed: Button
var _score_button: Button
var _board := Scoreboard.new()
var _speed_strip := SpeedStrip.new()
var _tab_down := false
var _board_reveal_pending := false
var _sound: Button
var _slider: HSlider
var _volume_dragging := false
var _modes: OptionButton
var _route: OptionButton
var _drawable := true
var _leave: Button
var _workspace: WeakRef
var _height_fit_queued := false
var _window_focused := false

func setup(ui, session: Dictionary, rows: Array, map_label: String, standard: Array, available: Vector2,workspace: ScrollContainer=null) -> void:
	_host = weakref(ui)
	var window: Window = get_window()
	_window_focused = is_instance_valid(window) and window.has_focus()
	_session = session
	_standard = standard
	_snapshot = Ledger.snapshot(rows)
	if qualify.is_valid(): qualify.call(_snapshot)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",7)
	_toolbar.add_theme_constant_override("h_separation",9)
	_toolbar.add_theme_constant_override("v_separation",5)
	add_child(_toolbar)
	_watch_button = _button("Арена 3D",_select.bind(true))
	_table_button = _button("Состав и тренировка",_select.bind(false))
	if ui.has_method("_dm_switch_view"):
		_toolbar.move_child(_table_button,0)
		_table_button.tooltip_text = "Скрыть арену без выхода с сервера. На ходу состав откроется на ×1, а прежнюю скорость можно вернуть отдельной кнопкой. На паузе скорость вернётся, но время не пойдёт."
		_watch_button.tooltip_text = "Открыть текущую игру в 3D на ×1. Пауза сохранится."
		if ui.has_method("_dm_saved_roster_speed"):
			_restore_speed = _button("",Callable(ui,"_dm_restore_roster_speed").bind(_session))
			_restore_speed.name = "DMRestoreRosterSpeed"
			_restore_speed.tooltip_text = "Вернуть выбранную скорость состава без снятия паузы"
			_restore_speed.hide()
			_toolbar.move_child(_restore_speed,1)
	_score_button = _button("TAB   ·   Табло",_toggle_board)
	_score_button.name = "DMShowScoreboard"
	_score_button.custom_minimum_size.x = 168
	_score_button.tooltip_text = BOARD_HINT
	_score_button.mouse_exited.connect(_clear_board_room_hint)
	_speed_strip.setup(ui)
	_speed_strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_toolbar.add_child(_speed_strip)
	_sound = _button("",_toggle_sound)
	_sound.tooltip_text = ("Только звук текущей арены\n\n"
		+ "«Gunshots!» — dklon, CC BY 3.0\n"
		+ "https://opengameart.org/content/gunshots-0\n"
		+ "https://creativecommons.org/licenses/by/3.0/\n"
		+ "Нарезка, затухание, монтаж, сведение в моно,\n"
		+ "изменение уровня и частоты дискретизации.\n\n"
		+ "Другие звуки (CC0): kurt, rubberduck, iamoneabe.\n"
		+ "Шаги (CC0): Fantozzi, нарезка qubodup.\n\n"
		+ "Диктор: от пяти ваших фрагов подряд. Только в 3D.")
	_slider = HSlider.new()
	_slider.custom_minimum_size = Vector2(104,29)
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.max_value = 100
	_slider.value = _volume*100
	_slider.tooltip_text = "Громкость арены"
	_slider.value_changed.connect(_change_volume)
	_slider.drag_started.connect(func(): _volume_dragging = true)
	_slider.drag_ended.connect(_finish_volume_drag)
	_slider.visibility_changed.connect(func():
		if not _slider.is_visible_in_tree(): _finish_volume_drag())
	_toolbar.add_child(_slider)
	_modes = OptionButton.new()
	for option in ["Качество: авто","Высокое","Экономное"]:
		_modes.add_item(option)
	_modes.select(_quality)
	_modes.item_selected.connect(_change_quality)
	_modes.custom_minimum_size = Vector2(188,43)
	_modes.tooltip_text = "Авто снижает разрешение при высокой нагрузке, но не убирает игроков."
	_style(_modes,false)
	_toolbar.add_child(_modes)
	_route = OptionButton.new()
	_route.name = "DMRoute"
	for i in Route.PROFILES.size():
		_route.add_item("Маршрут: "+Route.PROFILES[i])
		_route.get_popup().set_item_tooltip(i,Route.DESCRIPTIONS[i])
	_route.custom_minimum_size = Vector2(234,43)
	_route.select(Route.route(_session))
	_route.item_selected.connect(_change_route)
	_style(_route,false)
	_toolbar.add_child(_route)
	_route_state()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toolbar.add_child(spacer)
	var leave_handler := "_dm_leave_pressed" if ui.has_method("_dm_leave_pressed") else "_dm_leave"
	_leave = _button("Покинуть сервер",Callable(ui,leave_handler))
	_leave.name = "DMArenaLeave"
	_leave.add_theme_color_override("font_color",RED)
	display.name = "DMCourtyard"
	# Clicking the picture returns TAB to the arena after browser controls
	# like radio keep focus. The picture is not itself a TAB-navigation stop.
	display.focus_mode = Control.FOCUS_CLICK
	# Preserve wheel scrolling. The camera never captures the mouse.
	display.mouse_filter = Control.MOUSE_FILTER_PASS
	display.custom_minimum_size.y = _arena_height(available.y)
	display.clip_contents = true
	add_child(display)
	display.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.offset_top = Hud.TOP
	picture.offset_bottom = -Hud.FOOT
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.resized.connect(_fit)
	display.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.server = map_label
	display.add_child(_board)
	if is_instance_valid(workspace):
		_workspace = weakref(workspace)
		workspace.resized.connect(_queue_workspace_height)
		# Canvas-items can retain the same logical size after a native window
		# resize. Coalesce its physical density change with the container fit.
		if is_instance_valid(window): window.size_changed.connect(_queue_workspace_height)
	visibility_changed.connect(_visibility)
	# Reflow can rebuild the page mid-visit; it is not a user speed command.
	_select(not (ui.has_method("_dm_roster_selected") and ui._dm_roster_selected(_session)),false)

func _button(title: String, target: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size.y = 43
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(target)
	_style(b,false)
	_toolbar.add_child(b)
	return b

func _skin(bg: Color, edge: Color) -> StyleBoxFlat:
	var tile := StyleBoxFlat.new()
	tile.bg_color = bg
	tile.border_color = edge
	tile.set_border_width_all(1)
	tile.set_corner_radius_all(6)
	tile.content_margin_left = 14
	tile.content_margin_right = 14
	return tile

func _style(b: Button, active: bool) -> void:
	b.add_theme_stylebox_override("normal",_skin(Color("#12483d") if active else Color("#10272a"),TEAL if active else Color("#27494c")))
	b.add_theme_stylebox_override("hover",_skin(Color("#174036"),TEAL))
	b.add_theme_stylebox_override("pressed",_skin(Color("#175a46"),TEAL))
	b.add_theme_stylebox_override("focus",_skin(Color.TRANSPARENT,Color("#a8e7ff")))
	b.add_theme_font_override("font",BOLD)
	b.add_theme_font_size_override("font_size",17)
	b.add_theme_color_override("font_color",TEAL if active else TEXT)
	b.add_theme_color_override("font_hover_color",TEAL)

func _select(live: bool, command: bool = true) -> void:
	if command:
		var ui = _host.get_ref()
		if not is_instance_valid(ui) or is_queued_for_deletion(): return
		if ui.has_method("_dm_clock_button_defocused") and ui._dm_clock_button_defocused(): return
		if ui.has_method("_dm_switch_view") and not ui._dm_switch_view(_session,not live): return
	_live = live
	_style(_watch_button,live)
	_style(_table_button,not live)
	for node in _standard:
		if is_instance_valid(node): node.visible = not live
	for item in [_score_button,_speed_strip,_sound,_slider,_modes,_leave,display]: item.visible = live
	var creating := live and not is_instance_valid(stage)
	if creating:
		stage = Stage.new(Route.plan_for(_session))
		add_child(stage)
		hud.stage = stage
		picture.texture = stage.get_texture()
		stage.quality(_quality)
		_sync_sound()
		stage_created.emit(self)
	_visibility(creating)
	refresh_roster_speed()
	if not live and training_live.is_valid(): training_live.call()

func refresh_roster_speed() -> void:
	if not is_instance_valid(_restore_speed) or is_queued_for_deletion(): return
	var preferred: float = -1.0
	var ui = _host.get_ref()
	if not _live and is_instance_valid(ui): preferred = ui._dm_saved_roster_speed(_session)
	if preferred>=0.0:
		var caption := "Вернуть ×MAX" if preferred==0.0 else "Вернуть ×%d"%int(preferred)
		if _restore_speed.text!=caption: _restore_speed.text = caption
	if _restore_speed.visible!=(preferred>=0.0): _restore_speed.visible = preferred>=0.0

func _visibility(creating: bool = false) -> void:
	var on := is_visible_in_tree()
	# Receipts describe the same visit in both views. Keep reading them on
	# the roster, without constructing a SubViewport, world or audio bank.
	if on and not _watching:
		flow = Flow.new()
		var current := Route.display(_session)
		flow.open(_snapshot,current.pose,current.sight,current.levels)
		hud.flow = flow
		hud.clear_unseen_cues()
		trace.open(_session)
	elif not on and _watching:
		trace.close()
	var was_drawable := _drawable
	_drawable = on and _live and is_instance_valid(stage)
	set_process(_drawable)
	set_process_input(_drawable)
	if not _drawable:
		hud.clear_misses()
		_cancel_gestures()
	if is_instance_valid(stage):
		stage.audio.set_active(_drawable,trace.confirmed_through())
		if not _drawable:
			stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if was_drawable: stage.park_view()
		if on and (creating or not _watching):
			var ui = _host.get_ref()
			if streak_audio_enabled and is_instance_valid(ui):
				stage.audio.follow_streaks(flow,ui,trace.confirmed_through(),_streak_in_view)
			stage.crowd.reset()
		if _drawable: _fit()
	if on and not _live:
		_catch_up_unseen()
	_watching = on
	_dirty = true

func _catch_up_unseen() -> void:
	# The roster and parked viewport use the same confirmed results. Do
	# not relabel hidden arrivals, departures or kills as fresh on return.
	flow.advance(1.0,false)
	hud.clear_unseen_cues()

func _streak_in_view() -> bool:
	if not streak_audio_enabled or not _live or not _watching or _muted or _volume<=0.0: return false
	if not is_instance_valid(stage) or not is_visible_in_tree() or not _in_view(): return false
	var host = _host.get_ref()
	return is_instance_valid(host) and not bool(host.dm_paused)

func finish_voice(active: Dictionary) -> void:
	if not is_same(active,_session) or not _streak_in_view(): return
	var host = _host.get_ref()
	var event := trace.terminal_voice(int(active.get("elapsed_ticks",-1)))
	if event<=0 or not host.has_method("_dm_voice_tail_visible"): return
	var guard := Callable(host,"_dm_voice_tail_visible").bind(host.career,int(active.get("live_visit",0)))
	stage.audio.finish_streaks(flow,event,guard)

func _exit_tree() -> void:
	_cancel_gestures()
	trace.close()
	if is_instance_valid(stage): stage.audio.set_active(false)
	# A target, exhaustion or Leave ends the session immediately. Its final
	# committed slice need not wait for a frame. Pass just the last verified
	# personal result to the next page, outside the serialized session.
	if not _session.has("map") or int(_session.get("live_visit",0))<=0 or not _host: return
	var host = _host.get_ref()
	if not is_instance_valid(host): return
	flow.advance(1.0,false)
	if flow.personal.is_empty() or not flow.people.has("you") or flow.gap: return
	var record := {}
	for key in ["server","start","minutes","day","k","d","hs","live_visit","elapsed_ticks"]:
		record[key] = _session.get(key)
	for key in ["k","d","hs"]:
		if flow.people["you"][key] != record[key]: return
	record.event = flow.personal
	host.set_meta("dm_last_observed_contact",record)

static func take_summary(host, summary: Dictionary) -> String:
	if not host.has_meta("dm_last_observed_contact"): return ""
	# Refreshing the same completed session is not a new result. Keep one
	# transient contact until the actual visit changes, not just one render.
	if int(summary.get("live_visit",0))<=0:
		host.remove_meta("dm_last_observed_contact")
		return ""
	var result: Dictionary = host.get_meta("dm_last_observed_contact")
	for key in ["server","start","minutes","day","k","d","hs","live_visit","elapsed_ticks"]:
		if summary.get(key)!=result.get(key):
			host.remove_meta("dm_last_observed_contact")
			return ""
	var e: Dictionary = result.event
	var detail: String = ("ваш фраг · "+e.victim) if e.a == "you" else ("вас убил "+e.by)
	return "Последняя встреча: "+detail+" · "+e.weapon+(" · HS" if e.head else "")

static func _arena_height(available: float) -> float:
	return maxf(413.0,available-161.0)

func _queue_workspace_height() -> void:
	if _height_fit_queued: return
	_height_fit_queued = true
	_fit_workspace_height.call_deferred()

func _fit_workspace_height() -> void:
	_height_fit_queued = false
	if not is_inside_tree() or is_queued_for_deletion() or not _workspace: return
	var scroll := _workspace.get_ref() as ScrollContainer
	var ui = _host.get_ref()
	if not is_instance_valid(scroll) or not is_instance_valid(ui) or ui.page_scroll!=scroll: return
	var height := _arena_height(UISizes.workspace_size(ui).y)
	if not is_equal_approx(display.custom_minimum_size.y,height):
		# picture.resized measures the real final bounds after layout.
		display.custom_minimum_size.y = height
	else:
		_fit()

func _fit() -> void:
	if not _drawable or not is_instance_valid(stage) or not _live or not _in_view(): return
	var density: float = get_screen_transform().get_scale().x
	if stage.fit(picture.size,maxf(0.1,density)): _dirty = true

func _change_route(index: int) -> void:
	Route.request(_session,index)
	_route_state()

func _route_state() -> void:
	var index := Route.route(_session)
	var pending := Route.pending(_session)
	var detail := "Со следующего шага. " if pending else ""
	var caption: String = "Маршрут: "+Route.PROFILES[index]+("  •" if pending else "")
	var tooltip: String = detail + Route.DESCRIPTIONS[index] + " Меняет только передвижение, не силу стрельбы."
	if _route.tooltip_text!=tooltip:
		_route.tooltip_text = tooltip
		_route.add_theme_color_override("font_color",Color("#ffdf88") if pending else TEXT)
	if _route.text!=caption: _route.text = caption

func _change_quality(index: int) -> void:
	_quality = index
	if is_instance_valid(stage):
		stage.quality(index,_drawable and _live and _in_view())
	_dirty = true

func _toggle_sound() -> void:
	_finish_volume_drag()
	_muted = not _muted
	if not _muted and _volume <= 0.0:
		_slider.set_value_no_signal(_last_audible_volume*100)
		_volume = _slider.value/100.0
	_sync_sound()

func _change_volume(value: float) -> void:
	_volume = float(value)/100.0
	_muted = _volume <= 0.0
	if not _volume_dragging and not _muted: _last_audible_volume = _volume
	_sync_sound()

func _finish_volume_drag(_value_changed: bool = false) -> void:
	if not _volume_dragging: return
	_volume_dragging = false
	# Dragging through % values towards zero is not selecting those
	# values. Keep the last actually selected audible level in that case.
	if _volume>0.0: _last_audible_volume = _volume

func _sync_sound() -> void:
	_sound.text = "Без звука" if _muted else "Звук  %d%%"%roundi(_volume*100)
	_sound.custom_minimum_size.x = 139
	if is_instance_valid(stage): stage.audio.volume(0.0 if _muted else _volume)

func sync(active: Dictionary, rows: Array) -> void:
	if not is_same(_session,active): return
	_snapshot = Ledger.snapshot(rows)
	if qualify.is_valid(): qualify.call(_snapshot)
	_route_state()
	if not _watching: return
	var delivery := trace.read()
	# Qualify the current roster above. Past poses folded off-screen
	# cannot display an intermediate badge.
	var watched: bool = _live and _in_view()
	if watched and qualify.is_valid():
		for receipt in delivery.slices: qualify.call(receipt.roster)
	var current := Route.display(_session)
	flow.receive(delivery,_snapshot,current.pose,current.sight,current.levels)
	if not watched: _catch_up_unseen()
	_dirty = true

func _visible_rect(surface: Control) -> Rect2:
	var window := get_window()
	if window and window.mode==Window.MODE_MINIMIZED: return Rect2()
	var rect := surface.get_global_rect().intersection(get_viewport_rect())
	var ancestor := surface.get_parent()
	while ancestor is Control:
		var parent := ancestor as Control
		if parent.clip_contents or parent is ScrollContainer:
			rect = rect.intersection(parent.get_global_rect())
			if not rect.has_area(): return Rect2()
		ancestor = parent.get_parent()
	return rect

func _in_view() -> bool:
	return _visible_rect(picture).has_area()

func _can_use_arena(keyboard: bool, starting := false) -> bool:
	if not _live or not _watching or _session.is_empty() or not is_visible_in_tree() or not is_instance_valid(stage): return false
	var ui = _host.get_ref()
	if not is_instance_valid(ui) or ui.active_page!="CYBERSHOKE" or ui.dm_tab!="SERVERS" or not ui._dm_clock_available(): return false
	var window := get_window()
	var viewport := get_viewport()
	if not is_instance_valid(window) or not window.has_focus() or viewport.gui_is_dragging(): return false
	if _modes.get_popup().visible or _route.get_popup().visible: return false
	var focus := viewport.gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or focus is SpinBox: return false
	# A closed arena picker or the volume slider may keep focus. Leave
	# it there, but give TAB back to the arena. Never steal an open menu
	# (checked above) or a foreign editor's keyboard navigation.
	if keyboard and is_instance_valid(focus):
		if focus is MenuButton or (focus is OptionButton and focus!=_route and focus!=_modes): return false
		if not focus is BaseButton and focus!=_slider and focus!=display: return false
		if not is_ancestor_of(focus) and not ui.clock_toggle_buttons.has(focus) and not ui.clock_speed_buttons.has(focus): return false
	var soundtrack = get_node_or_null("/root/Soundtrack")
	var radio = soundtrack.mini_player if is_instance_valid(soundtrack) else null
	if is_instance_valid(radio) and is_instance_valid(radio.popup) and radio.popup.is_visible_in_tree(): return false
	if starting:
		# Also cover the instant before a newly opened modal gets focus.
		for child in ui.get_children():
			if child is CanvasLayer and child.visible and child.has_method("popup_centered"): return false
		# Inspect active windows, not every control, actor and mesh in the
		# scene. Godot tooltips are popup windows too, but never own input.
		if get_last_exclusive_window()!=window: return false
		for popup: Window in viewport.get_embedded_subwindows():
			if _blocks_gesture(popup): return false
		# A forced native dialog is outside the embedded list. Preserve the
		# old check when the display server has another native window (or
		# when embedding is explicitly disabled), also before focus moves.
		if not viewport.gui_embed_subwindows or DisplayServer.get_window_list().size()>1:
			for found in ui.find_children("*","Window",true,false):
				var popup := found as Window
				if is_instance_valid(popup) and not popup.is_embedded() and _blocks_gesture(popup): return false
	return true

func _blocks_gesture(popup: Window) -> bool:
	if not popup.visible: return false
	return popup.exclusive or not popup.get_flag(Window.FLAG_NO_FOCUS) or not popup.get_flag(Window.FLAG_MOUSE_PASSTHROUGH)

func _pointer_over_display() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered==display or hovered==picture or hovered==hud or hovered==_board

func _sync_orbit_notice() -> void:
	var active := is_instance_valid(stage) and stage.orbit_active()
	if active!=hud.orbit_active:
		hud.orbit_active = active
		hud.queue_redraw()

func _cancel_orbit() -> void:
	if is_instance_valid(stage): stage.cancel_orbit()
	_sync_orbit_notice()

func _dismiss_board() -> void:
	_tab_down = false
	if not _board.visible: return
	_board.dismiss()
	hud.show()
	hud.queue_redraw()
	_score_button.text = "TAB   ·   Табло"
	_style(_score_button,false)

func _cancel_gestures() -> void:
	_dismiss_board()
	_cancel_orbit()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_window_focused = false
		_finish_volume_drag()
		if is_instance_valid(stage): stage.park_quality_sample()
		_cancel_gestures()
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		var window: Window = get_window()
		_window_focused = is_instance_valid(window) and window.has_focus()
	elif what==NOTIFICATION_WM_MOUSE_EXIT:
		_cancel_orbit()

func _update_board() -> void:
	# Respect the browser's real clip, including a partially scrolled page.
	var rect := display.get_global_transform().affine_inverse()*_visible_rect(display)
	if rect.size.x<BOARD_MINIMUM.x or rect.size.y<BOARD_MINIMUM.y:
		_dismiss_board()
		return
	if _board.position!=rect.position: _board.position = rect.position
	if _board.size!=rect.size: _board.size = rect.size
	_board.present(flow,hud.server,hud.elapsed_seconds,hud.goal,hud.paused,_tab_down,hud.lag_seconds)

func _show_board(held: bool) -> void:
	_tab_down = held
	_update_board()
	if not _board.visible: return
	_cancel_orbit()
	hud.hide()
	_score_button.tooltip_text = BOARD_HINT
	_score_button.text = "TAB   ·   Закрыть"
	_style(_score_button,true)

func _toggle_board() -> void:
	if _board.visible:
		_dismiss_board()
		return
	if _board_reveal_pending or not _can_use_arena(false,true): return
	_show_board(false)
	if _board.visible: return
	var scroll: ScrollContainer = _workspace.get_ref() as ScrollContainer if _workspace else null
	if not is_instance_valid(scroll) or not scroll.is_ancestor_of(display):
		_board_needs_room()
		return
	var room := display.get_global_transform().affine_inverse()*_visible_rect(scroll)
	if room.size.x<BOARD_MINIMUM.x or room.size.y<BOARD_MINIMUM.y or display.size.x<BOARD_MINIMUM.x:
		_board_needs_room()
		return
	# Only this deliberate button press can scroll to expose the arena.
	# Holding TAB still uses the currently visible clip, without scrolling.
	var before := Vector2i(scroll.scroll_horizontal,scroll.scroll_vertical)
	scroll.ensure_control_visible(display)
	if before==Vector2i(scroll.scroll_horizontal,scroll.scroll_vertical):
		_board_needs_room()
		return
	_board_reveal_pending = true
	_open_board_after_layout.call_deferred(_session)

func _open_board_after_layout(active: Dictionary) -> void:
	_board_reveal_pending = false
	if is_queued_for_deletion() or _board.visible or not is_same(active,_session) or not _can_use_arena(false,true): return
	var ui = _host.get_ref()
	if ui.has_method("_dm_roster_selected") and ui._dm_roster_selected(active): return
	_show_board(false)
	if not _board.visible: _board_needs_room()

func _board_needs_room() -> void:
	_score_button.text = "Мало места"
	_score_button.tooltip_text = "Табло не помещается. Прокрутите к арене или увеличьте окно."

func _clear_board_room_hint() -> void:
	if _board.visible or _score_button.tooltip_text==BOARD_HINT: return
	_score_button.text = "TAB   ·   Табло"
	_score_button.tooltip_text = BOARD_HINT

func _input(event: InputEvent) -> void:
	if not _live or not _watching or not is_instance_valid(stage): return
	if event is InputEventKey and event.keycode==KEY_TAB:
		# Release always wins, even if a popup or modifier intervened.
		if not event.pressed:
			if _tab_down:
				_dismiss_board()
				get_viewport().set_input_as_handled()
			return
		if event.echo:
			if _tab_down: get_viewport().set_input_as_handled()
			return
		if event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed: return
		if _can_use_arena(true,true) and _in_view():
			_show_board(true)
			if _board.visible: get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouse: return
	if _board.visible:
		if event is InputEventMouseButton and event.pressed and _board.get_global_rect().has_point(event.position) and _pointer_over_display():
			if event.button_index==MOUSE_BUTTON_LEFT and not _tab_down:
				_dismiss_board()
				get_viewport().set_input_as_handled()
			elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				if _board.scroll_lines(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1):
					get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_RIGHT: return
	elif not (event is InputEventMouseMotion and stage.orbit_active()):
		return
	var bounds := _visible_rect(picture)
	var owned := stage.orbit_active()
	var button := event as InputEventMouseButton
	var starting: bool = not owned and button!=null and button.pressed
	var blocked := not _can_use_arena(false,starting)
	if not owned:
		blocked = blocked or not bounds.has_point(event.position) or not _pointer_over_display()
	if stage.orbit_input(event,bounds,blocked,picture.size):
		# Keep the local orbit, but let GUI controls see left-button motion
		# so a deliberate drag away cancels their captured click on release.
		var motion := event as InputEventMouseMotion
		if not motion or (motion.button_mask & MOUSE_BUTTON_MASK_LEFT)==0:
			get_viewport().set_input_as_handled()
	_sync_orbit_notice()

func _process(delta: float) -> void:
	if not _watching or not _live or not is_instance_valid(stage): return
	var ui = _host.get_ref()
	if not is_instance_valid(ui) or _session.is_empty():
		stage.audio.set_active(false)
		_cancel_gestures()
		return
	var paused := bool(ui.dm_paused)
	var speed := float(ui.dm_speed)
	var available := _in_view()
	if available != _drawable:
		_drawable = available
		if not available: hud.clear_misses()
		stage.audio.set_active(available,trace.confirmed_through())
		if available:
			_fit()
		else:
			stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_cancel_gestures()
			stage.park_view()
		_dirty = true
	if not available:
		if _board.visible or stage.orbit_active(): _cancel_gestures()
		if not paused: _catch_up_unseen()
		else: hud.clear_unseen_cues()
		return
	# The picture may leave and re-enter the clip between two frames.
	# Apply a parked quality choice before the first visible paused frame too.
	if stage.quality_fit_pending: _fit()
	if _board.visible and ((_tab_down and not Input.is_key_pressed(KEY_TAB)) or not _can_use_arena(true)):
		_dismiss_board()
	if stage.orbit_active():
		if not _can_use_arena(false): _cancel_orbit()
		elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): stage.release_orbit()
	stage.audio.freeze(paused)
	if paused and not _dirty and hud.paused and hud.speed == speed:
		if stage.orbit_paused(delta): hud.queue_redraw()
		_sync_orbit_notice()
		if _board.visible: _update_board()
		return
	hud.paused = paused
	hud.speed = speed
	hud.minutes = int(_session.get("minutes",0))
	hud.elapsed_seconds = Scoreboard.session_seconds(_session)
	var lag := float(ui.dm_lag_seconds)
	hud.lag_seconds = roundi(lag) if lag>0.5 and not paused else 0
	hud.goal = int(_session.get("target_minutes",0))
	# Convert the master rate to the fixed presentation unit. Only the
	# coordinator can advance game time, and only receipts can add events.
	var tempo := speed / maxf(0.05,float(ui.match_pacing_scale))
	var step := 0.0 if paused else delta*tempo
	var packets := step*Trail.HZ/float(Trail.WINDOW)
	# At ×16/×32, still show confirmed contacts when the frame fits in a
	# single packet. A full-packet stall uses the existing exact catch-up.
	var animate := packets<1.0 if speed>4.0 else (tempo<=8.0 and step<0.5)
	var contacts := flow.advance(packets,animate)
	var dt := minf(0.25,step)
	# A paused reflow can still turn the camera in wall time. Motion,
	# contacts and HUD clocks get dt=0, sound stays frozen and auto sampling is off.
	stage.follow(flow,contacts,dt,delta,tempo>2.5,_window_focused and not paused)
	hud.sample_misses(dt,animate and not paused and not _board.visible)
	_sync_orbit_notice()
	if _board.visible: _update_board()
	hud.notice_clock -= dt
	hud.sample_ear(dt)
	hud.update_notices()
	hud.queue_redraw()
	_dirty = false
