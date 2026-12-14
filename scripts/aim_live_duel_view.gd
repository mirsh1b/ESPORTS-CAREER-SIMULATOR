extends Control
## Thin adapter for AIM HUB. The controller owns the session and result;
## the arena only consumes copies of already settled events.
signal flat_mode_changed(enabled: bool)
signal result_visible

const ArenaStage = preload("res://scripts/aim_arena/stage.gd")
const Playback = preload("res://scripts/aim_arena/playback.gd")
const FlatArena = preload("res://scripts/aim_arena/flat.gd")
const Impact = preload("res://scripts/aim_arena/impact.gd")
const Airshot = preload("res://scripts/airshot_overlay.gd")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const BLUE := Color("#53d7ff")
const RED := Color("#ff6076")
const WHITE := Color("#edf5ff")
const MUTED := Color("#a5bdd6")
const GOLD := Color("#ffb05b")
const DARK := Color(0.026, 0.051, 0.091, 0.92)
const WEAPON_CLASSES := ["RIFLE", "PISTOL", "AWP"]
const LOW_DENSITY := 0.62

enum Quality { AUTO, FULL, LITE, FLAT }
# A session preference, not part of a character, career or match result.
static var _preference: int = Quality.AUTO
static var _effects_preference: int = Impact.Setting.FULL
var _effects := Impact.new()
var _selector: OptionButton
var _effects_menu: OptionButton
var arena_texture: Texture2D
var player_name := "ИГРОК"
var opponent_name := "СОПЕРНИК"
var score: Array = [0, 0]
var event_data: Dictionary = {}
var animation_elapsed := 0.0
var shown_round := 0

var _mode := "RIFLE"
var _map := ""
var _stage: ArenaStage
var _frame := Playback.new()
var _flat := FlatArena.new()

class AirPath:
	var world := PackedVector3Array()
	var flat := PackedVector2Array()

var _air_paths := {}

var _on_screen := false
var _hidden_at := 0
var _use_3d := true
var _density := 1.0
var _slow_frames := 0
var _labels: Array[String] = ["ИГРОК", "СОПЕРНИК"]
var _feed: Array[String] = ["ИГРОК", "СОПЕРНИК"]


static func effects_preference() -> int:
	return _effects_preference


static func effective_damage(target_hp: int, damage_per_shot: int, landed_shots: int) -> int:
	return Playback.effective_damage(target_hp, damage_per_shot, landed_shots)


static func effective_hit_damage(target_hp: int, damage_per_shot: int, landed_shots: int) -> int:
	return Playback.effective_hit_damage(target_hp, damage_per_shot, landed_shots)


static func weapon_class_label(event: Dictionary) -> String:
	var weapon := str(event.get("weapon", "")).strip_edges().to_upper()
	if weapon in WEAPON_CLASSES:
		return weapon
	var mode := str(event.get("mode", "RIFLE")).strip_edges().to_upper()
	return mode if mode in WEAPON_CLASSES else "RIFLE"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 126)
	set_process(false)
	_use_3d = DisplayServer.get_name() != "headless" and not get_viewport().disable_3d
	if _use_3d:
		_quality_menu()
		_prepare_effects()
		if _effects_preference == Impact.Setting.FULL:
			Impact.prepare()
		_apply_quality(_preference)
	else:
		flat_mode_changed.emit(true)
	resized.connect(_refresh_surface, CONNECT_DEFERRED)
	visibility_changed.connect(_refresh_surface)
	get_viewport().size_changed.connect(_refresh_surface, CONNECT_DEFERRED)
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			ancestor.get_v_scroll_bar().value_changed.connect(_refresh_surface.unbind(1))
			ancestor.get_h_scroll_bar().value_changed.connect(_refresh_surface.unbind(1))
		ancestor = ancestor.get_parent()
	_refresh_surface.call_deferred()


func _quality_menu() -> void:
	_selector = OptionButton.new()
	_selector.name = "AimArenaQuality"
	_selector.tooltip_text = "Качество арены. В режиме «Авто» детализация снижается, если кадры не успевают за дуэлью."
	for label in ["Авто", "3D", "Лёгкое 3D", "2D"]:
		_selector.add_item(label)
	_style_menu(_selector)
	_selector.item_selected.connect(_change_quality)
	add_child(_selector)
	_selector.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_selector.offset_left = 6
	_selector.offset_right = 242
	_selector.offset_top = -28
	_selector.offset_bottom = 18


func _style_menu(menu: OptionButton) -> void:
	# Match the supersampled score text and leave the arena unobstructed.
	menu.add_theme_font_override("font", BOLD)
	menu.add_theme_font_size_override("font_size", 21)
	menu.add_theme_color_override("font_color", WHITE)
	menu.add_theme_color_override("font_hover_color", GOLD)
	menu.add_theme_constant_override("arrow_margin", 12)
	for state in ["normal", "hover", "pressed"]:
		var panel := StyleBoxFlat.new()
		panel.bg_color = DARK if state == "normal" else Color("#22324a")
		panel.set_corner_radius_all(8)
		panel.content_margin_left = 14
		panel.content_margin_right = 14
		menu.add_theme_stylebox_override(state, panel)
	menu.scale = Vector2(0.5, 0.5)
	menu.fit_to_longest_item = false
	menu.focus_mode = Control.FOCUS_NONE


func _prepare_effects() -> void:
	_effects_menu = OptionButton.new()
	_style_menu(_effects_menu)
	_effects_menu.name = "AimArenaEffects"
	_effects_menu.tooltip_text = "Для дуэлей AIM HUB и 3D-арены CYBERSHOKE. Минимум: вспышка без брызг и следов. Выкл: без крови."
	for label in ["Кровь · Все эффекты", "Кровь · Минимум", "Кровь · Выкл"]:
		_effects_menu.add_item(label)
	add_child(_effects_menu)
	_effects_menu.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_effects_menu.offset_left = -158
	_effects_menu.offset_right = 146
	_effects_menu.offset_top = -28
	_effects_menu.offset_bottom = 18
	_effects_menu.item_selected.connect(_change_effects)
	_effects_menu.select(_effects_preference)


func _change_effects(index: int) -> void:
	_effects_preference = clampi(index, Impact.Setting.FULL, Impact.Setting.OFF)
	_effects_menu.select(_effects_preference)
	_effects.reset()
	queue_redraw()


func _change_quality(index: int) -> void:
	_preference = index
	_apply_quality(index)
	_refresh_surface()


func _apply_quality(index: int) -> void:
	var was_3d := _use_3d
	_use_3d = index != Quality.FLAT
	var light := index == Quality.LITE or (index == Quality.AUTO and _software_renderer())
	_density = LOW_DENSITY if light else 1.0
	_slow_frames = 0
	if not _use_3d and _stage:
		_stage.pause_drawing()
		_stage.queue_free()
		_stage = null
	var detail := "Лёгкое 3D" if light else ("3D" if _use_3d else "2D")
	_selector.set_item_text(0, ("Авто · " + detail) if _preference == Quality.AUTO else "Авто")
	_selector.select(_preference)
	if was_3d != _use_3d:
		_air_paths.clear()
		_frame.skip_airshots_through(animation_elapsed)
		flat_mode_changed.emit(not _use_3d)


func _software_renderer() -> bool:
	# Compatibility renderers can report an unknown device type for
	# CPU rasterization. Keep 3D, but start without MSAA on these drivers.
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU:
		return true
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	for implementation in ["llvmpipe", "softpipe", "swiftshader", "software rasterizer", "microsoft basic render"]:
		if implementation in adapter:
			return true
	return false


func configure(texture: Texture2D, own_name: String, enemy_name: String, mode := "", map_name := "") -> void:
	if not mode.is_empty():
		_mode = mode
		_map = map_name
		_frame.mode = mode
	arena_texture = texture
	player_name = own_name if not own_name.is_empty() else "ИГРОК"
	opponent_name = enemy_name if not enemy_name.is_empty() else "СОПЕРНИК"
	_fit_names()
	queue_redraw()


func set_score(value: Array) -> void:
	if value.size() >= 2:
		score = [int(value[0]), int(value[1])]
	queue_redraw()


func round_pending() -> bool:
	return _frame.winner in [0, 1] and _frame.landed < _frame.shots


func visible_score() -> Array:
	var copy := score.duplicate()
	if round_pending():
		copy[_frame.winner] = maxi(0, int(copy[_frame.winner]) - 1)
	return copy


func play_event(value: Dictionary, settled := false) -> void:
	var next_round := int(value.get("round", 0))
	if next_round <= shown_round:
		if next_round == shown_round and settled and round_pending():
			animation_elapsed = _duration()
			_frame.skip_airshots_through(animation_elapsed)
			_frame.sample(animation_elapsed)
			if _on_screen:
				set_process(false)
				_paint_pose()
		return
	_effects.reset()
	_air_paths.clear()
	shown_round = next_round
	event_data = value.duplicate(true)
	_frame.begin(event_data, weapon_class_label(event_data))
	animation_elapsed = _duration() if settled else 0.0
	if settled: _frame.skip_airshots_through(animation_elapsed)
	if _on_screen:
		set_process(not settled)
		_paint_pose()
	else:
		_hidden_at = Time.get_ticks_msec()


func _visible_area() -> bool:
	if not is_visible_in_tree() or size.x < 2.0 or size.y < 2.0:
		return false
	var bounds := get_global_rect().intersection(get_viewport_rect())
	var ancestor := get_parent()
	while ancestor != null and bounds.has_area():
		if ancestor is Control and ancestor.clip_contents:
			bounds = bounds.intersection(ancestor.get_global_rect())
		ancestor = ancestor.get_parent()
	return bounds.has_area()


func _refresh_surface() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if not _visible_area():
		if _on_screen:
			_hidden_at = Time.get_ticks_msec()
			_air_paths.clear()
		_on_screen = false
		set_process(false)
		if _stage:
			_stage.pause_drawing()
		return
	if not _on_screen and _hidden_at > 0:
		animation_elapsed = minf(_duration(), animation_elapsed + (Time.get_ticks_msec() - _hidden_at) * 0.001)
		_frame.skip_airshots_through(animation_elapsed)
	_on_screen = true
	_fit_names()
	if _use_3d:
		if not _stage:
			_stage = ArenaStage.new()
			_stage.set_map(_mode, _map)
			add_child(_stage)
		_fit_stage()
	set_process(animation_elapsed < _duration())
	_paint_pose()


func _fit_stage() -> void:
	# The CanvasItems viewport is 2133×1200 at standard UI scale, even
	# on a 1280×720 window. Budget for displayed pixels, not layout units.
	var canvas := size * get_global_transform_with_canvas().get_scale().abs()
	var scale_to_window := Vector2(get_window().size) / get_viewport_rect().size.max(Vector2.ONE)
	_stage.fit(canvas * scale_to_window, _density)


func _duration() -> float:
	return Playback.WARMUP if shown_round == 0 else Playback.DURATION


func _process(delta: float) -> void:
	if not _on_screen:
		return
	# Don't let a single resource upload or a clock tick trigger a downgrade.
	if _stage and _preference == Quality.AUTO:
		if delta > (0.058 if _density == 1.0 else 0.097):
			_slow_frames += 1
		else:
			_slow_frames = maxi(_slow_frames - 2, 0)
		if _slow_frames >= 10:
			_slow_frames = 0
			if _density == 1.0:
				_apply_quality(Quality.LITE)
				_fit_stage()
			else:
				_apply_quality(Quality.FLAT)
	animation_elapsed = minf(animation_elapsed + delta, _duration())
	if delta>0.10: _frame.skip_airshots_through(animation_elapsed)
	_paint_pose()
	if animation_elapsed >= _duration():
		set_process(false)


func _paint_pose() -> void:
	var pending := round_pending()
	_frame.sample(animation_elapsed)
	if pending and not round_pending():
		result_visible.emit()
	if _stage:
		_stage.pose(_frame)
	queue_redraw()


func _draw() -> void:
	if size.x < 2 or size.y < 2:
		return
	if _stage:
		draw_texture_rect(_stage.backdrop.get_texture(), Rect2(Vector2.ZERO, size), false)
		var anchor := _stage.projected(1 - _frame.winner, false) if _frame.winner in [0,1] else Vector2.ZERO
		_effects.record(_frame, anchor, _effects_preference)
		_effects.backdrop(self, _frame)
		# A brief reset between clips hides the return from a kneeling pose.
		var ready := smoothstep(0.0, 0.095, animation_elapsed) if shown_round > 1 else 1.0
		_stage.draw_players(self, ready)
	else:
		_flat.draw(self, arena_texture, _frame, BLUE, RED)
		var anchor := _flat.hits[1 - _frame.winner] / size if _frame.winner in [0,1] else Vector2.ZERO
		_effects.record(_frame, anchor, _effects_preference)
	if _frame.winner in [0, 1]:
		_effects.foreground(self, _frame, not _stage or _density < 1.0)
		_impact()
	_scoreboard()
	_caption()


func _color(id: int) -> Color:
	return BLUE if id == 0 else RED


func _fit_names() -> void:
	var panel_width := size.x * 0.5 - 204.0
	var feed_width := _card_width() * 0.5 - 20
	_labels[0] = _short_name("ВЫ  /  " + player_name, panel_width, 14)
	_labels[1] = _short_name(opponent_name, panel_width, 14)
	_feed[0] = _short_name(player_name, feed_width, 12)
	_feed[1] = _short_name(opponent_name, feed_width, 12)


func _short_name(full: String, width: float, px: int) -> String:
	if width < px:
		return ""
	if BOLD.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, px * 2).x <= width * 2:
		return full
	var low := 0
	var high := full.length()
	while high > low + 1:
		var mid := floori((low + high) * 0.5)
		if BOLD.get_string_size(full.left(mid) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px * 2).x <= width * 2:
			low = mid
		else:
			high = mid
	return full.left(low) + "…"


func _scoreboard() -> void:
	var cx := size.x * 0.5
	var left := int(_frame.swapped)
	var active := _frame.winner in [0, 1]
	# Score tiles belong to a colored player panel, not a second ambiguous
	# "A:B" string when the ends switch. The session's [you, opponent] stays intact.
	var counts := visible_score()
	var width := cx - 102.0
	for i in 2:
		var id := left if i == 0 else 1 - left
		var tint := _color(id)
		var hp := _frame.target_hp
		if active and id != _frame.winner:
			hp = maxi(0, hp - _frame.damage)
		var x := 0.0 if i == 0 else size.x
		var s := 1.0 if i == 0 else -1.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + s * (width + 51), 0),
				Vector2(x + s * (width + 38), 37), Vector2(x, 37)]), DARK)
		draw_rect(Rect2(minf(x, x + s * 4), 0, 4, 37), tint)
		var bar_x := 14.0 if i == 0 else size.x - width + 10
		var bar_w := maxf(4, width - 24)
		var direction := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var name_x := bar_x if i == 0 else bar_x + 78
		_text(_labels[id], Vector2(name_x, 20), 14, WHITE, bar_w - 78, direction)
		_text("%d HP" % hp, Vector2(bar_x if i == 1 else bar_x + bar_w - 74, 20), 14,
				tint if hp > 0 else MUTED, 74, HORIZONTAL_ALIGNMENT_LEFT if i == 1 else HORIZONTAL_ALIGNMENT_RIGHT)
		var fill := bar_w * float(hp) / _frame.target_hp
		draw_rect(Rect2(bar_x, 26, bar_w, 4), Color("#273549"))
		draw_rect(Rect2(bar_x if i == 0 else bar_x + bar_w - fill, 26, fill, 4), tint)
		for j in range(1, 10):
			draw_rect(Rect2(bar_x + bar_w * j * 0.1, 26, 1.5, 4), DARK)
		var edge := x + s * width
		draw_colored_polygon(PackedVector2Array([Vector2(edge, 0), Vector2(edge + s * 51, 0),
				Vector2(edge + s * 38, 37), Vector2(edge, 37)]), tint)
		_text(str(counts[id]), Vector2(edge if i == 0 else edge - 43, 27), 23, Color("#0c131f"), 43)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 48, 0), Vector2(cx + 48, 0),
			Vector2(cx + 61, 37), Vector2(cx - 61, 37)]), DARK)
	draw_rect(Rect2(cx - 61, 36, 122, 1.0), GOLD)
	var label := "РАУНД %02d" % shown_round if active else "РАЗМИНКА"
	_text(label, Vector2(cx - 54, 23), 12, WHITE, 108)


func _card_width() -> float:
	return minf(size.x * 0.33, 302.0)


func _caption() -> void:
	var w := size.x
	var h := size.y
	var cx := w * 0.5
	var message := "БОЙЦЫ ГОТОВЫ"
	var complete := _frame.landed == _frame.shots and _frame.damage >= _frame.target_hp
	if _frame.winner in [0, 1]:
		message = "ВИЗУАЛИЗАЦИЯ   ·   " + _frame.mode + "    ·    1 × 1"
		if _frame.landed > 0:
			var zone := "ГОЛОВА" if _frame.zone == "HEAD" else ("НОГИ" if _frame.zone == "LEGS" else "КОРПУС")
			message = "%s   ·   %s   ·   ПОПАДАНИЯ: %d   ·   УРОН: %d" % [
					_frame.mode, zone, _frame.landed, _frame.damage]
		if shown_round == 13:
			draw_rect(Rect2(cx - 60, 37, 120, 17), DARK)
			_text("СМЕНА СТОРОН", Vector2(cx - 60, 49), 10, GOLD, 120)
	var width := minf(w - 12, BOLD.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x * 0.5 + 44)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - width * 0.5, h), Vector2(cx - width * 0.5 + 9, h - 21),
			Vector2(cx + width * 0.5 - 9, h - 21), Vector2(cx + width * 0.5, h)]), DARK)
	_text(message, Vector2(cx - width * 0.5, h - 7), 10, WHITE, width)
	if complete:
		_result_card()


func _result_card() -> void:
	var id := _frame.winner
	var tint := _color(id)
	var title := "РАУНД ВЫИГРАН" if id == 0 else "РАУНД ПРОИГРАН"
	if maxi(score[0], score[1]) >= 13:
		title = "ПОБЕДА В МАТЧЕ" if id == 0 else "ПОРАЖЕНИЕ В МАТЧЕ"
	var reveal := smoothstep(0.0, 0.084, animation_elapsed - _frame.last_impact)
	var cx := size.x * 0.5
	var w := _card_width()
	var x := cx - w * 0.5
	var y := size.y * 0.59 - 24.0 + 7.0 * (1.0 - reveal)
	var panel := PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + 38),
			Vector2(x + w - 10, y + 48), Vector2(x + 10, y + 48), Vector2(x, y + 38)])
	draw_colored_polygon(panel, Color(DARK, 0.96 * reveal))
	draw_rect(Rect2(cx - reveal * w * 0.5, y, w * reveal, 2), Color(tint, reveal))
	_text(title, Vector2(x, y + 18), 11, Color(tint, reveal), w)
	var feed_width := w * 0.5 - 20
	_text(_feed[id], Vector2(x + 8, y + 37), 12, Color(WHITE, reveal), feed_width, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(_feed[1 - id], Vector2(cx + 12, y + 37), 12, Color(MUTED, reveal), feed_width, HORIZONTAL_ALIGNMENT_LEFT)
	for offset in [-5.0, 0.0]:
		draw_polyline(PackedVector2Array([Vector2(cx + offset, y + 29), Vector2(cx + 4 + offset, y + 33),
				Vector2(cx + offset, y + 37)]), Color(tint, reveal), 1.7, true)


func _text(value: String, pos: Vector2, px: int, tint: Color, width: float, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if width > 1:
		# Supersample text inside the scaled arena independently from the 3D texture.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.5, 0.5))
		draw_string(BOLD, (pos * 2.0).round(), value, align, width * 2, px * 2, tint)
		draw_set_transform(Vector2.ZERO)


# Freeze a decorative line at the muzzle pose that actually appeared.
# The same world points are projected again if the camera or aspect changes.
func _capture_air_path(shooter: int,bend: float) -> AirPath:
	var other := 1-shooter
	var sign_x := 1.0 if (shooter==0)!=_frame.swapped else -1.0
	var source := _stage.projected(shooter,true)*size if _stage else _flat.tips[shooter]
	var far_muzzle := _stage.projected(other,true)*size if _stage else _flat.tips[other]
	var gap := (far_muzzle.x-source.x)*sign_x
	var reach := minf(gap-maxf(9.0,size.y*0.047),(size.x*(0.5+sign_x*0.103)-source.x)*sign_x)
	if gap<36.0 or reach<22.0: return null
	var end := Vector2(source.x+sign_x*reach,clampf(source.y+size.y*0.124*bend,10.0,size.y-10.0))
	var bounds := Rect2(Vector2.ZERO,size)
	if not bounds.grow(-4.0).has_point(source) or not bounds.has_point(end): return null
	var path := AirPath.new()
	if _stage:
		path.world = _stage.airshot_world_points(shooter,end/size)
		if path.world.size()!=2: return null
	else:
		path.flat = PackedVector2Array([source/size,end/size])
	return path


func _airshots() -> void:
	var bounds := Rect2(Vector2.ZERO,size)
	for i in _frame.airshots.size():
		var mark: Vector3 = _frame.airshots[i]
		var phase := _frame.airshot_phase(mark)
		if phase<0.0 or phase>=1.0: continue
		var shooter := int(mark.x)
		if not _air_paths.has(i): _air_paths[i] = _capture_air_path(shooter,mark.z)
		var path: AirPath = _air_paths[i]
		# An off-panel shot is consumed too, rather than appearing later.
		if not path: continue
		var source := Vector2.ZERO
		var end := Vector2.ZERO
		if _stage:
			if path.world.size()!=2 or _stage.camera.is_position_behind(path.world[0]) or _stage.camera.is_position_behind(path.world[1]): continue
			source = _stage.projected_point(shooter,path.world[0])*size
			end = _stage.projected_point(shooter,path.world[1])*size
		elif path.flat.size()==2:
			source = path.flat[0]*size
			end = path.flat[1]*size
		else:
			continue
		var sign_x := 1.0 if (shooter==0)!=_frame.swapped else -1.0
		var far_muzzle := _stage.projected(1-shooter,true)*size if _stage else _flat.tips[1-shooter]
		if (far_muzzle.x-end.x)*sign_x<maxf(8.0,size.y*0.044): continue
		Airshot.draw(self,bounds,source,end,phase,0.75+0.13*absf(mark.z))


func _impact() -> void:
	var id := _frame.winner
	var left := (id == 0) != _frame.swapped
	var sign_x := 1.0 if left else -1.0
	var tip: Vector2
	var hit: Vector2
	if _stage:
		tip = _stage.projected(id, true) * size
		hit = _stage.projected(1 - id, false) * size
	else:
		tip = _flat.tips[id]
		hit = _flat.hits[1 - id]
	_airshots()
	for j in _frame.shots:
		var age := animation_elapsed - _frame.first - _frame.interval * j
		if age < 0 or age > Playback.TRAVEL + 0.055:
			continue
		var fade := 1.0 - smoothstep(Playback.TRAVEL, Playback.TRAVEL + 0.055, age)
		var start := tip.lerp(hit, 1.0 - fade)
		var end := tip.lerp(hit, minf(1.0, age / Playback.TRAVEL))
		draw_line(start, end, Color(GOLD, 0.18 * fade), 4.0, true)
		draw_line(start, end, Color(GOLD, 0.80 * fade), 1.22, true)
		draw_line(start, end, Color(WHITE, fade), 0.62, true)
		draw_circle(end, 2.1, Color(WHITE, fade))
		var shine := 1.0 - smoothstep(0.0, Playback.TRAVEL, age)
		draw_circle(tip, 10 * shine, Color(GOLD, 0.13 * shine))
		draw_circle(tip, 4 * shine, Color(GOLD, 0.31 * shine))
		var tail := Vector2(sign_x,0.0)
		var spike := PackedVector2Array([tip,tip+tail*3+Vector2.UP*7*shine,tip+tail*4+Vector2.UP,tip+tail*15*shine,tip+tail*4+Vector2.DOWN*2,tip+Vector2.DOWN*6*shine])
		if shine > 0.31: draw_colored_polygon(spike, Color(GOLD,0.88 * shine))
		draw_circle(tip, 3 * shine, Color(WHITE, shine))
	if _frame.landed == 0:
		return
	var past := animation_elapsed - _frame.last_impact
	if past >= 0.205:
		return
	var alpha := 1.0 - smoothstep(0.024, 0.185, past)
	draw_circle(hit, 6 * alpha, Color(GOLD, 0.13 * alpha))
	draw_circle(hit, 2 * alpha, Color(WHITE, 0.81 * alpha))
	for k in 4:
		var ray := Vector2.RIGHT.rotated(TAU * k / 4.0 + PI*0.25)
		var inner := 2.6 + past * 31
		draw_line(hit + ray * inner, hit + ray * (inner + 4.6*alpha), Color(GOLD, 0.9*alpha), 1.03, true)
	var x := hit.x + sign_x * 59
	var y := maxf(54, hit.y - 6 - past * 67)
	draw_rect(Rect2(x - 31, y - 14, 62, 19), Color(DARK, alpha * 0.8))
	_text("−%d HP" % _frame.latest_damage, Vector2(x - 31, y), 12, Color(GOLD, alpha), 62)
