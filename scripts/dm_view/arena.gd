extends VBoxContainer

const Route = preload("res://scripts/dm_view/cadence.gd")
const Ledger = preload("res://scripts/dm_view/ledger.gd")
const Stage = preload("res://scripts/dm_view/stage.gd")
const Flow = preload("res://scripts/dm_view/timeline.gd")
const Hud = preload("res://scripts/dm_view/hud.gd")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const INK := Color("#071515")
const TEXT := Color("#eff8f6")
const TEAL := Color("#4df5ce")
const RED := Color("#ffa076")

static var _volume := 0.53
static var _muted := false
static var _quality := 0
var qualify: Callable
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
var _sound: Button
var _slider: HSlider
var _modes: OptionButton
var _route: OptionButton
var _drawable := true
var _leave: Button

func setup(ui, session: Dictionary, rows: Array, map_label: String, standard: Array, available: Vector2) -> void:
	_host = weakref(ui)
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
	_sound = _button("",_toggle_sound)
	_sound.tooltip_text = "Только звук текущей арены"
	_slider = HSlider.new()
	_slider.custom_minimum_size = Vector2(124,29)
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.max_value = 100
	_slider.value = _volume*100
	_slider.tooltip_text = "Громкость арены"
	_slider.value_changed.connect(_change_volume)
	_toolbar.add_child(_slider)
	_modes = OptionButton.new()
	for option in ["Качество: авто","Высокое","Экономное"]:
		_modes.add_item(option)
	_modes.select(_quality)
	_modes.item_selected.connect(_change_quality)
	_modes.custom_minimum_size = Vector2(226,43)
	_modes.tooltip_text = "Авто снижает разрешение при высокой нагрузке, но не убирает игроков."
	_style(_modes,false)
	_toolbar.add_child(_modes)
	_route = OptionButton.new()
	_route.name = "DMRoute"
	for i in Route.PROFILES.size():
		_route.add_item("Маршрут: "+Route.PROFILES[i])
		_route.get_popup().set_item_tooltip(i,Route.DESCRIPTIONS[i])
	_route.custom_minimum_size = Vector2(260,43)
	_route.select(Route.route(_session))
	_route.item_selected.connect(_change_route)
	_style(_route,false)
	_toolbar.add_child(_route)
	_route_state()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toolbar.add_child(spacer)
	_leave = _button("Покинуть сервер",Callable(ui,"_dm_leave"))
	_leave.name = "DMArenaLeave"
	_leave.add_theme_color_override("font_color",RED)
	display.name = "DMCourtyard"
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.custom_minimum_size.y = maxf(413.0,available.y-161.0)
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
	visibility_changed.connect(_visibility)
	_select(true)

func _button(title: String, target: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size.y = 43
	b.pressed.connect(target)
	_style(b,false)
	_toolbar.add_child(b)
	return b

func _skin(bg: Color, edge: Color) -> StyleBoxFlat:
	var tile := StyleBoxFlat.new()
	tile.bg_color = bg
	tile.border_color = edge
	tile.set_border_width_all(1)
	tile.set_corner_radius_all(7)
	tile.content_margin_left = 20
	tile.content_margin_right = 20
	return tile

func _style(b: Button, active: bool) -> void:
	b.add_theme_stylebox_override("normal",_skin(Color("#12483d") if active else Color("#102824"),TEAL if active else Color("#285047")))
	b.add_theme_stylebox_override("hover",_skin(Color("#174036"),TEAL))
	b.add_theme_stylebox_override("pressed",_skin(Color("#175a46"),TEAL))
	b.add_theme_font_override("font",BOLD)
	b.add_theme_font_size_override("font_size",17)
	b.add_theme_color_override("font_color",TEAL if active else TEXT)
	b.add_theme_color_override("font_hover_color",TEAL)

func _select(live: bool) -> void:
	_live = live
	_style(_watch_button,live)
	_style(_table_button,not live)
	for node in _standard:
		if is_instance_valid(node): node.visible = not live
	for item in [_sound,_slider,_modes,_leave,display]: item.visible = live
	if not stage and live:
		stage = Stage.new()
		add_child(stage)
		hud.stage = stage
		picture.texture = stage.get_texture()
		stage.quality(_quality)
		_sync_sound()
	_visibility()
	_fit()

func _visibility() -> void:
	if not is_instance_valid(stage): return
	var on := is_visible_in_tree()
	set_process(on and _live)
	_drawable = on and _live
	stage.audio.set_active(_drawable)
	if not on or not _live:
		stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if on and not _watching:
		flow = Flow.new()
		flow.open(_snapshot,Route.view(_session))
		hud.flow = flow
		hud.notice = ""
		hud.notice_clock = 0.0
		hud.ear_clock = 0.0
		trace.open(_session)
		stage.crowd.reset()
	elif not on and _watching:
		trace.close()
	if on and not _live:
		# The roster tab is a view of the same active server. It displays
		# committed totals directly, so settle any unfinished presentation.
		flow.advance(1.0,false)
	_watching = on
	_dirty = true

func _exit_tree() -> void:
	trace.close()
	if is_instance_valid(stage): stage.audio.set_active(false)
	# A target, exhaustion or Leave ends the session immediately. Its final
	# committed slice need not wait for a frame. Pass just the last verified
	# personal result to the next page, outside the serialized session.
	if not _session.has("map") or not _host: return
	var host = _host.get_ref()
	if not is_instance_valid(host): return
	flow.advance(1.0,false)
	if flow.personal.is_empty() or not flow.people.has("you") or flow.gap: return
	var record := {}
	for key in ["server","start","minutes","day","k","d","hs"]:
		record[key] = _session.get(key)
	for key in ["k","d","hs"]:
		if flow.people["you"][key] != record[key]: return
	record.event = flow.personal
	host.set_meta("dm_last_observed_contact",record)

static func take_summary(host, summary: Dictionary) -> String:
	if not host.has_meta("dm_last_observed_contact"): return ""
	var result: Dictionary = host.get_meta("dm_last_observed_contact")
	host.remove_meta("dm_last_observed_contact")
	for key in ["server","start","minutes","day","k","d","hs"]:
		if summary.get(key) != result.get(key): return ""
	var e: Dictionary = result.event
	var detail: String = ("ваш фраг · "+e.victim) if e.a == "you" else ("вас убил "+e.by)
	return "Последняя встреча: "+detail+" · "+e.weapon+(" · HS" if e.head else "")

func _fit() -> void:
	if not stage or not _live or not is_visible_in_tree(): return
	var density := get_screen_transform().get_scale().x
	stage.fit(picture.size,maxf(0.1,density))
	_dirty = true

func _change_route(index: int) -> void:
	Route.request(_session,index)
	_route_state()

func _route_state() -> void:
	var index := Route.route(_session)
	var pending := Route.pending(_session)
	var detail := "Со следующего шага. " if pending else ""
	_route.tooltip_text = detail + Route.DESCRIPTIONS[index] + " Меняет только передвижение, не силу стрельбы."
	_route.add_theme_color_override("font_color",Color("#ffdf88") if pending else TEXT)
	_route.text = "Маршрут: "+Route.PROFILES[index]+("  •" if pending else "")

func _change_quality(index: int) -> void:
	_quality = index
	stage.quality(index)
	_dirty = true

func _toggle_sound() -> void:
	_muted = not _muted
	if not _muted and _volume <= 0.0:
		_slider.value = 53
	_sync_sound()

func _change_volume(value: float) -> void:
	_volume = float(value)/100.0
	_muted = _volume <= 0.0
	_sync_sound()

func _sync_sound() -> void:
	_sound.text = "Без звука" if _muted else "Звук  %d%%"%roundi(_volume*100)
	_sound.custom_minimum_size.x = 159
	stage.audio.volume(0.0 if _muted else _volume)

func sync(active: Dictionary, rows: Array) -> void:
	if not is_same(_session,active): return
	_snapshot = Ledger.snapshot(rows)
	if qualify.is_valid(): qualify.call(_snapshot)
	_route_state()
	if not _watching: return
	var delivery := trace.read()
	if qualify.is_valid():
		for receipt in delivery.slices: qualify.call(receipt.roster)
	flow.receive(delivery,_snapshot,Route.view(_session))
	if not _live:
		flow.advance(1.0,false)
		flow.joined.clear()
		flow.left.clear()
	_dirty = true

func _in_view() -> bool:
	var window := get_window()
	if window and window.mode==Window.MODE_MINIMIZED: return false
	var rect := picture.get_global_rect()
	var ancestor := picture.get_parent()
	while ancestor is Control:
		var parent := ancestor as Control
		if parent.clip_contents:
			rect = rect.intersection(parent.get_global_rect())
			if not rect.has_area(): return false
		ancestor = parent.get_parent()
	return rect.has_area()

func _process(delta: float) -> void:
	if not _watching: return
	var ui = _host.get_ref()
	if not is_instance_valid(ui) or _session.is_empty(): return
	var paused := bool(ui.dm_paused)
	var speed := float(ui.dm_speed)
	var available := _in_view()
	if available != _drawable:
		_drawable = available
		stage.audio.set_active(available)
		if not available: stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_dirty = true
	if not available:
		if not paused: flow.advance(1.0,false)
		return
	stage.audio.freeze(paused)
	if paused and not _dirty and hud.paused and hud.speed == speed: return
	hud.paused = paused
	hud.speed = speed
	hud.minutes = int(_session.get("minutes",0))
	hud.goal = int(_session.get("target_minutes",0))
	# Match _dm_wait_step exactly. No timers, no writing to the clock, no
	# new combat; speed and pause have a single owner in the main UI.
	var tempo := speed / maxf(0.05,float(ui.match_pacing_scale))
	var step := 0.0 if paused else delta*tempo
	var contacts := flow.advance(step/1.2,tempo<=8.0 and step<0.35)
	var dt := minf(0.109,step)
	stage.follow(flow,contacts,dt,0.0 if paused else delta,tempo>2.5)
	hud.notice_clock -= dt
	hud.sample_ear(dt)
	hud.update_notices()
	hud.queue_redraw()
	_dirty = false
