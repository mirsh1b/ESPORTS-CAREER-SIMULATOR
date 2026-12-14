extends RefCounted
## Low-power path: no 3D worlds, generated meshes or SubViewports.
## Draw two vector silhouettes over the existing lightweight arena art.
const Playback = preload("res://scripts/aim_arena/playback.gd")
const SUIT := Color("#172538")
const VISOR := Color("#091420")
const WHITE := Color("#e1f4ff")

var tips: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var hits: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]


func draw(ui: Control, art: Texture2D, frame: Playback, blue: Color, red: Color) -> void:
	var rect := Rect2(Vector2.ZERO, ui.size)
	ui.draw_rect(rect, Color("#101a29"))
	if art:
		ui.draw_texture_rect(art, rect, false, Color(0.65, 0.75, 0.88, 0.83))
	for id in 2:
		var side := 1.0 if (id == 0) != frame.swapped else -1.0
		var base := ui.size * Vector2(0.5 - 0.26 * side, 0.836)
		var scale := Vector2(side, 1) * minf(ui.size.y / 214.0, ui.size.x / 550.0)
		ui.draw_set_transform(base, 0, scale)
		_draw_athlete(ui, frame, blue if id == 0 else red, id)
		tips[id] = base + tips[id] * scale
		hits[id] = base + hits[id] * scale
	ui.draw_set_transform(Vector2.ZERO)


func _draw_athlete(ui: Control, frame: Playback, team: Color, id: int) -> void:
	var shadow := team.darkened(0.54)
	var paint := team.darkened(0.17)
	var own := frame.winner == id
	var fall := 0.0 if own else frame.drop
	var hit := frame.flinch if own else frame.stagger
	var burst := maxf(frame.pulse,frame.miss_pose) if own else frame.reply_pose
	var rest := maxf(frame.relax, fall)
	var shift := 5 * frame.approach - 7 * hit - 3 * burst
	var hip := Vector2(shift - 13 * fall, -62 + 33 * fall + 3 * frame.approach)
	var shoulder := hip + Vector2(4 + 17 * fall - 5 * hit, -31 + 10 * fall + sin(frame.time * 4.5 + id))
	var head := shoulder + Vector2(6 + 8 * fall, -19 + 6 * fall)
	ui.draw_line(Vector2(-36, 0), Vector2(37, 0), Color(0, 0, 0, 0.35), 5)
	for i in 2:
		var foot := Vector2(23 if i == 0 else -23 - 13 * fall, -4)
		var knee := hip.lerp(foot, 0.5) + Vector2(8, -3 if i == 0 else 0)
		if i == 1:
			knee = knee.lerp(Vector2(1, -6), fall)
		elif frame.zone == "LEGS":
			hits[id] = knee
		ui.draw_line(hip, knee, SUIT, 15, true)
		ui.draw_line(knee, foot, shadow, 11, true)
		ui.draw_line(knee.lerp(foot, 0.35), foot, SUIT, 11, true)
		ui.draw_circle(knee, 6, paint)
		ui.draw_line(foot - Vector2(5, 0), foot + Vector2(11, 0), VISOR, 8, true)
		ui.draw_line(foot, foot + Vector2(8, 0), team, 1.5)
	var hand := shoulder + Vector2(34 - 7 * burst - 15 * fall, 2 + 15 * rest - 4 * burst)
	var elbow := shoulder + Vector2(15 - 8 * burst, 15 + rest * 6)
	var tip := hand + Vector2(23, 8 * rest - 4 * burst)
	ui.draw_line(shoulder, hand, shadow, 9, true)
	ui.draw_line(hip, shoulder, SUIT, 23, true)
	ui.draw_line(hip, shoulder, shadow, 14, true)
	ui.draw_line(shoulder + Vector2(-14, 5), shoulder + Vector2(12, 4), paint, 20, true)
	ui.draw_line(hip - Vector2(12, 0), hip + Vector2(12, 0), VISOR, 6)
	ui.draw_circle(head, 12, paint)
	ui.draw_line(head + Vector2(-6, 3), head + Vector2(12, 2), VISOR, 10, true)
	ui.draw_line(head + Vector2(-1, 0), head + Vector2(12, 0), WHITE, 2, true)
	ui.draw_circle(head + Vector2(-7, 3), 4, shadow)
	ui.draw_line(hand - Vector2(11, 3), tip, VISOR, 10, true)
	ui.draw_line(hand - Vector2(4, 4), tip - Vector2(0, 2), team, 2, true)
	ui.draw_line(shoulder, elbow, SUIT, 13, true)
	ui.draw_circle(shoulder, 9, paint)
	ui.draw_line(shoulder + Vector2(-4, 1), shoulder + Vector2(2, -3), WHITE, 2, true)
	ui.draw_line(elbow, hand, shadow, 10, true)
	ui.draw_circle(hand, 5, team)
	tips[id] = tip
	if frame.zone != "LEGS":
		hits[id] = head if frame.zone == "HEAD" else shoulder + Vector2(5, 8)
