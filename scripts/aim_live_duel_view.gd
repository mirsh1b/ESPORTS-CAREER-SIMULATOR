extends Control

const BACKDROP := Color("#101a29")
const BLUE := Color("#67c8ee")
const RED := Color("#ff7383")
const WHITE := Color("#edf3fb")
const MUTED := Color("#a5b1c5")
const IMPACT := Color("#ffd17a")
const ANIMATION_LENGTH := 1.20
const TARGET_HP := 100
const SHOT_START := 0.12
const SHOT_INTERVAL := 0.12
const SHOT_TRAVEL := 0.075
const FALL_DURATION := 0.34
const WEAPON_CLASSES := ["RIFLE","PISTOL","AWP"]

static func effective_damage(target_hp: int, damage_per_shot: int, landed_shots: int) -> int:
	return mini(maxi(0,target_hp),maxi(0,damage_per_shot)*maxi(0,landed_shots))

static func effective_hit_damage(target_hp: int, damage_per_shot: int, landed_shots: int) -> int:
	if landed_shots <= 0:
		return 0
	var damage_before_last := maxi(0,landed_shots-1)*maxi(0,damage_per_shot)
	return mini(maxi(0,damage_per_shot),maxi(0,target_hp-damage_before_last))

static func weapon_class_label(event_data: Dictionary) -> String:
	var weapon := str(event_data.get("weapon","")).strip_edges().to_upper()
	if weapon in WEAPON_CLASSES:
		return weapon
	var mode := str(event_data.get("mode","RIFLE")).strip_edges().to_upper()
	return mode if mode in WEAPON_CLASSES else "RIFLE"

var arena_texture: Texture2D
var player_name := "ИГРОК"
var opponent_name := "СОПЕРНИК"
var score: Array = [0, 0]
var event_data: Dictionary = {}
var animation_elapsed := ANIMATION_LENGTH
var shown_round := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 126)
	resized.connect(queue_redraw)
	set_process(false)

func configure(texture: Texture2D, own_name: String, enemy_name: String) -> void:
	arena_texture = texture
	player_name = own_name if not own_name.is_empty() else "ИГРОК"
	opponent_name = enemy_name if not enemy_name.is_empty() else "СОПЕРНИК"
	queue_redraw()

func set_score(value: Array) -> void:
	if value.size() >= 2:
		score = [int(value[0]), int(value[1])]
	queue_redraw()

func play_event(value: Dictionary) -> void:
	var next_round := int(value.get("round", 0))
	if next_round <= shown_round:
		return
	shown_round = next_round
	event_data = value.duplicate(true)
	animation_elapsed = 0.0
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	animation_elapsed = minf(animation_elapsed + delta, ANIMATION_LENGTH)
	queue_redraw()
	if animation_elapsed >= ANIMATION_LENGTH:
		set_process(false)

func _draw() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)
	if arena_texture != null:
		draw_texture_rect(arena_texture, Rect2(Vector2.ZERO, size), false, Color(0.55, 0.65, 0.82, 0.30))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.045, 0.075, 0.70))
	for i in range(1, 9):
		var x := w * float(i) / 9.0
		draw_line(Vector2(x, 0), Vector2(x, h), Color(0.52, 0.68, 0.86, 0.055), 1.0, true)
	var floor_y := h * 0.80
	draw_line(Vector2(0, floor_y), Vector2(w, floor_y), Color(0.56, 0.69, 0.86, 0.24), 1.0, true)
	for i in range(7):
		var floor_x := w * float(i) / 6.0
		draw_line(Vector2(w * 0.5, h * 0.45), Vector2(floor_x, h), Color(0.55, 0.68, 0.84, 0.09), 1.0, true)

	var center := Vector2(w * 0.5, h * 0.64)
	draw_arc(center, 16.0, 0.0, TAU, 48, Color(0.94, 0.59, 0.30, 0.17), 1.2, true)
	draw_arc(center, 27.0, 0.0, TAU, 48, Color(0.94, 0.59, 0.30, 0.09), 1.0, true)
	draw_line(center - Vector2(34, 0), center + Vector2(34, 0), Color(0.94, 0.59, 0.30, 0.14), 1.0, true)

	_draw_text(player_name.to_upper(), Vector2(16, 18), 11, BLUE, HORIZONTAL_ALIGNMENT_LEFT, w * 0.29)
	_draw_text(opponent_name.to_upper(), Vector2(w - 16, 18), 11, RED, HORIZONTAL_ALIGNMENT_RIGHT, w * 0.29)
	var round_text := "ОЖИДАНИЕ ПЕРВОГО РАУНДА"
	if not event_data.is_empty():
		round_text = "РАУНД %02d" % int(event_data.get("round", shown_round))
	_draw_text(round_text, Vector2(w * 0.5, 15), 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER, w * 0.30)
	_draw_text("%d : %d" % [int(score[0]), int(score[1])], Vector2(w * 0.5, 39), 25, WHITE, HORIZONTAL_ALIGNMENT_CENTER, 140)

	var left_base := Vector2(w * 0.17, h * 0.64)
	var right_base := Vector2(w * 0.83, h * 0.64)
	var has_event := not event_data.is_empty()
	var winner := int(event_data.get("winner", -1)) if has_event else -1
	var loser := int(event_data.get("loser", 1 - winner)) if has_event else -1
	var shots := maxi(1, int(event_data.get("shots", 1))) if has_event else 1
	var target_hp := maxi(1, int(event_data.get("target_hp", TARGET_HP))) if has_event else TARGET_HP
	var damage_per_shot := maxi(1, int(event_data.get("damage_per_shot", ceili(float(target_hp) / float(shots))))) if has_event else 1
	var landed_shots := 0
	var last_impact_time := SHOT_START
	for shot_index in range(shots):
		var impact_time := SHOT_START + float(shot_index) * SHOT_INTERVAL + SHOT_TRAVEL
		if has_event and animation_elapsed >= impact_time:
			landed_shots += 1
			last_impact_time = impact_time
	var applied_damage := effective_damage(target_hp, damage_per_shot, landed_shots)
	var victim_health := clampf(1.0 - float(applied_damage) / float(target_hp), 0.0, 1.0)
	var latest_hit_damage := effective_hit_damage(target_hp, damage_per_shot, landed_shots)
	var fall_start := maxf(0.34, last_impact_time + 0.06) if has_event else ANIMATION_LENGTH
	var fall := clampf((animation_elapsed - fall_start) / FALL_DURATION, 0.0, 1.0) if has_event and landed_shots >= shots else 0.0
	_draw_actor(left_base, BLUE, 1.0, has_event and loser == 0, fall)
	_draw_actor(right_base, RED, -1.0, has_event and loser == 1, fall)

	var left_health := 1.0
	var right_health := 1.0
	if has_event:
		if loser == 0:
			left_health = victim_health
		elif loser == 1:
			right_health = victim_health
	_draw_health_bar(left_base.x, 34.0, left_health, BLUE)
	_draw_health_bar(right_base.x, 34.0, right_health, RED)

	if not has_event or winner not in [0, 1]:
		_draw_text("РАЗМИНКА  ·  БОЙЦЫ ГОТОВЫ", center + Vector2(0, 30), 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER, w * 0.38)
		return

	var shooter := left_base if winner == 0 else right_base
	var victim := right_base if winner == 0 else left_base
	var direction := 1.0 if winner == 0 else -1.0
	var zone := str(event_data.get("zone", "BODY"))
	var hit_offset := Vector2(0, -23) if zone == "HEAD" else (Vector2(0, 1) if zone == "BODY" else Vector2(0, 27))
	var hit_point := victim + hit_offset
	var muzzle := shooter + Vector2(direction * 23.0, -10.0)
	for shot_index in range(shots):
		var shot_time := SHOT_START + float(shot_index) * SHOT_INTERVAL
		if animation_elapsed >= shot_time and animation_elapsed < shot_time + SHOT_TRAVEL:
			var shot_progress := clampf((animation_elapsed - shot_time) / SHOT_TRAVEL, 0.0, 1.0)
			var bullet_tip := muzzle.lerp(hit_point, shot_progress)
			draw_line(muzzle, bullet_tip, Color(1.0, 0.82, 0.48, 0.94), 2.2, true)
			draw_circle(bullet_tip, 2.4, Color(1.0, 0.94, 0.72, 0.96))
			var flash := 1.0 - shot_progress
			draw_circle(muzzle, 3.0 + flash * 4.0, Color(1.0, 0.68, 0.30, flash * 0.62))

	if landed_shots > 0:
		var impact_fade := clampf(1.0 - (animation_elapsed - last_impact_time) / 0.24, 0.0, 1.0)
		var ring_radius := 4.0 + (animation_elapsed - last_impact_time) * 34.0
		draw_arc(hit_point, ring_radius, 0.0, TAU, 32, Color(1.0, 0.72, 0.34, impact_fade * 0.62), 1.4, true)
		for ray_index in range(8):
			var ray := Vector2.RIGHT.rotated(TAU * float(ray_index) / 8.0)
			draw_line(hit_point + ray * 3.0, hit_point + ray * (8.0 + 5.0 * impact_fade), Color(1.0, 0.70, 0.31, impact_fade), 1.8, true)
		draw_circle(hit_point, 3.0 + 3.0 * impact_fade, Color(1.0, 0.91, 0.66, impact_fade))
		if animation_elapsed - last_impact_time < 0.24:
			_draw_text("-%d HP" % latest_hit_damage, hit_point + Vector2(0, -12.0 - float(landed_shots - 1) * 5.0), 10, IMPACT, HORIZONTAL_ALIGNMENT_CENTER, 72)

	var zone_label := "В ГОЛОВУ" if zone == "HEAD" else ("В КОРПУС" if zone == "BODY" else "ПО НОГАМ")
	var kill_label := "ХЕДШОТ" if zone == "HEAD" else ("ПОПАДАНИЕ В КОРПУС" if zone == "BODY" else "ПОПАДАНИЕ ПО НОГАМ")
	if animation_elapsed >= 0.38:
		var banner_width := minf(w * 0.36, 300.0)
		var banner := Rect2(Vector2((w - banner_width) * 0.5, h * 0.42), Vector2(banner_width, 21))
		draw_rect(banner, Color(0.035, 0.055, 0.085, 0.88))
		draw_rect(Rect2(banner.position, Vector2(2, banner.size.y)), IMPACT)
		_draw_text(kill_label, Vector2(w * 0.5, banner.position.y + 15), 11, IMPACT, HORIZONTAL_ALIGNMENT_CENTER, banner_width - 12)

	var killer := str(event_data.get("killer", player_name if winner == 0 else opponent_name))
	var killed := str(event_data.get("victim", opponent_name if winner == 0 else player_name))
	var weapon := weapon_class_label(event_data)
	var total_damage := effective_damage(target_hp, damage_per_shot, shots)
	var reaction := int(event_data.get("reaction_ms", 0))
	var detail := "%s  ·  %d × %d = %d УРОН  ·  %d МС" % [zone_label, damage_per_shot, shots, total_damage, reaction]
	_draw_text(detail, Vector2(w * 0.5, h - 30), 9, IMPACT, HORIZONTAL_ALIGNMENT_CENTER, w * 0.52)
	var feed_width := minf(w * 0.70, 620.0)
	var feed_rect := Rect2(Vector2((w - feed_width) * 0.5, h - 25.0), Vector2(feed_width, 20.0))
	draw_rect(feed_rect, Color(0.025, 0.045, 0.075, 0.94))
	draw_rect(Rect2(feed_rect.position, Vector2(2, feed_rect.size.y)), RED if winner == 1 else BLUE)
	_draw_text("%s  [%s]  %s" % [killer, weapon, killed], Vector2(w * 0.5, h - 11.0), 10, WHITE, HORIZONTAL_ALIGNMENT_CENTER, feed_width - 12.0)

func _draw_actor(base: Vector2, tint: Color, facing: float, fallen: bool, fall_amount: float) -> void:
	var tilt := -facing * 1.25 * fall_amount if fallen else 0.0
	var axis := Vector2(sin(tilt), cos(tilt))
	var lateral := Vector2(axis.y, -axis.x)
	var head := base - axis * 23.0
	var shoulders := base - axis * 6.0
	var hips := base + axis * 14.0
	var opacity := lerpf(1.0, 0.76, fall_amount) if fallen else 1.0
	var ink := Color(tint.r, tint.g, tint.b, opacity)
	var shade := Color(tint.r * 0.48, tint.g * 0.48, tint.b * 0.48, opacity)
	draw_circle(base + Vector2(0, 30), 18.0, Color(tint.r, tint.g, tint.b, 0.11))

	var armor := PackedVector2Array([
		shoulders - lateral * 10.0 - axis * 2.0,
		shoulders + lateral * 10.0 - axis * 2.0,
		hips + lateral * 8.0,
		hips - lateral * 8.0
	])
	draw_colored_polygon(armor, ink)
	draw_line(shoulders - lateral * 11.0, shoulders + lateral * 11.0, Color(0.88, 0.94, 1.0, opacity * 0.52), 2.0, true)
	draw_line(shoulders - lateral * 13.0, shoulders - lateral * 15.0 + axis * 8.0, ink, 6.5, true)
	draw_line(shoulders + lateral * 13.0, shoulders + lateral * 15.0 + axis * 8.0, ink, 6.5, true)
	draw_line(shoulders - lateral * 15.0 + axis * 8.0, shoulders - lateral * 9.0 + axis * 12.0, ink, 5.0, true)
	draw_line(shoulders + lateral * 15.0 + axis * 8.0, shoulders + lateral * 8.0 + axis * 12.0, ink, 5.0, true)
	draw_rect(Rect2(hips - lateral * 4.0 - axis * 1.0, Vector2(8.0, 4.0)), shade)

	var left_knee := hips + axis * 15.0 - lateral * 7.0
	var right_knee := hips + axis * 15.0 + lateral * 7.0
	draw_line(hips - lateral * 4.0, left_knee, ink, 6.0, true)
	draw_line(hips + lateral * 4.0, right_knee, ink, 6.0, true)
	draw_line(left_knee, left_knee + axis * 8.0 - lateral * 2.0, shade, 7.0, true)
	draw_line(right_knee, right_knee + axis * 8.0 + lateral * 2.0, shade, 7.0, true)

	draw_circle(head, 8.0, ink)
	draw_arc(head, 8.8, PI, TAU, 24, Color(0.92, 0.96, 1.0, opacity * 0.82), 1.6, true)
	draw_line(head + Vector2(facing * 1.0, 1.0), head + Vector2(facing * 7.0, 1.0), shade, 2.0, true)

	var gun_start := shoulders + Vector2(facing * 5.0, -3.0)
	var gun_end := gun_start + Vector2(facing * 25.0, -1.0)
	draw_line(gun_start, gun_end, Color(0.83, 0.88, 0.95, opacity), 4.0, true)
	draw_line(gun_end, gun_end + Vector2(facing * 7.0, 0.0), Color(0.94, 0.96, 1.0, opacity), 2.0, true)
	draw_rect(Rect2(gun_start - Vector2(2.0, 1.0), Vector2(7.0, 4.0)), Color(0.63, 0.70, 0.80, opacity))

func _draw_health_bar(center_x: float, y: float, amount: float, tint: Color) -> void:
	var width := 76.0
	var rect := Rect2(center_x - width * 0.5, y, width, 4.0)
	draw_rect(rect, Color(0.035, 0.055, 0.085, 0.88))
	draw_rect(Rect2(rect.position, Vector2(width * clampf(amount, 0.0, 1.0), rect.size.y)), tint)

func _draw_text(value: String, position: Vector2, font_size: int, tint: Color, alignment: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	# Callers supply the text anchor. Godot aligns inside a box whose
	# origin is always the left edge, even for centered or right-hand text.
	var origin := position
	if width > 0.0:
		if alignment == HORIZONTAL_ALIGNMENT_CENTER:
			origin.x -= width * 0.5
		elif alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			origin.x -= width
	draw_string(font, origin, value, alignment, width, font_size, tint)
