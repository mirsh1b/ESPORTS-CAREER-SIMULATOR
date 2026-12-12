extends RefCounted

# A round's *recorded* side is ours, not the winner's. Never derive the end
# condition from a kill count, a plant, the current side or the final score.
const Broadcast = preload("res://scripts/matchroom_broadcast.gd")
const CAPTIONS := {
	"ELIMINATION": "Устранение команды",
	"TIME EXPIRED": "Время вышло",
	"BOMB EXPLODED": "Взрыв бомбы",
	"DEFUSE": "Обезвреживание"
}
const MUTED := Color("#a2a4a8")

static func read(entry: Dictionary) -> Dictionary:
	var team := ["YOU","OPPONENT"].find(entry.get("winner"))
	var side := str(entry.get("side",""))
	var reason := str(entry.get("reason","")).strip_edges()
	var recorded_side := ""
	if team >= 0 and side in ["CT","T"]:
		recorded_side = Broadcast.side_caption(team,side=="CT")
	# Older detailed results stored the exact terminal event, or just a
	# decorated note. Free text and intermediate events are not evidence.
	if reason.is_empty() or recorded_side.is_empty():
		for event in entry.get("events",[]):
			if not event is Dictionary or event.get("kind") != "round_end": continue
			var parts := str(event.get("text","")).split(" win · ",true,1)
			if parts.size() != 2 or parts[0] not in ["CT","T"]: continue
			if reason.is_empty(): reason = parts[1].strip_edges()
			if recorded_side.is_empty(): recorded_side = parts[0]
			break
	if reason.is_empty():
		reason = str(entry.get("note","")).trim_prefix("CLUTCH · ").trim_prefix("ECO UPSET · ").strip_edges()
	var caption := str(CAPTIONS.get(reason,"Причина не указана"))
	var tint := MUTED
	if team >= 0 and CAPTIONS.has(reason):
		if recorded_side == "T": tint = Broadcast.HOME
		if recorded_side == "CT": tint = Broadcast.AWAY
	return {"team":team,"side":recorded_side,"reason":reason,"caption":caption,"tint":tint}

# Original 24-unit emblems. Use the same geometry for the legend, both sides
# of the timeline and the selected event. No external textures or emoji fonts.
static func draw(canvas: CanvasItem, reason: String, center: Vector2, width: float, ink: Color, cutout: Color) -> void:
	canvas.draw_set_transform(center,0,Vector2.ONE*width/24.0)
	match reason:
		"ELIMINATION":
			canvas.draw_circle(Vector2(0,-1.7),9.2,ink,true,-1,true)
			canvas.draw_rect(Rect2(-5.3,3,10.6,6),ink)
			for x in [-3.6,3.6]:
				canvas.draw_circle(Vector2(x,-1),2.55,cutout,true,-1,true)
			for x in [-1.7,1.7]:
				canvas.draw_line(Vector2(x,6),Vector2(x,10),cutout,1.5,true)
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(0,1),Vector2(-1.5,4),Vector2(1.5,4)]),cutout)
		"TIME EXPIRED":
			canvas.draw_arc(Vector2(0,1.5),8.1,0,TAU,32,ink,2.4,true)
			canvas.draw_line(Vector2(-3.3,-10),Vector2(3.3,-10),ink,2.6,true)
			canvas.draw_line(Vector2(0,-10),Vector2(0,-7),ink,2.4,true)
			canvas.draw_line(Vector2(5,-5),Vector2(7.7,-7.7),ink,2.5,true)
			canvas.draw_polyline(PackedVector2Array([Vector2(0,-4),Vector2(0,1.5),Vector2(3.9,3.8)]),ink,2.2,true)
		"BOMB EXPLODED":
			var burst := PackedVector2Array()
			for i in range(20):
				var r := (12.0 if i%4==0 else 9.5) if i%2==0 else 5.2
				burst.append(Vector2.UP.rotated(i*TAU/20.0)*r)
			canvas.draw_colored_polygon(burst,ink)
			canvas.draw_polyline(burst + PackedVector2Array([burst[0]]),ink,0.8,true)
		"DEFUSE":
			# A shield with a check mark, distinct even without team colors.
			var shield := PackedVector2Array([Vector2(0,-10),Vector2(8.7,-7),Vector2(8,1),Vector2(6,5.5),Vector2(0,10),Vector2(-6,5.5),Vector2(-8,1),Vector2(-8.7,-7)])
			canvas.draw_colored_polygon(shield,ink)
			canvas.draw_polyline(shield + PackedVector2Array([shield[0]]),ink,1,true)
			canvas.draw_polyline(PackedVector2Array([Vector2(-4.7,-0.5),Vector2(-1.4,2.8),Vector2(4.9,-4)]),cutout,2.5,true)
		_:
			canvas.draw_arc(Vector2.ZERO,5.5,0,TAU,24,MUTED,2.0,true)
	canvas.draw_set_transform(Vector2.ZERO)
