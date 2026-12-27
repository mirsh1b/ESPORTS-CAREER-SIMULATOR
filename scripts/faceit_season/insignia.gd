extends Control
## Faceted season insignia. The three podium places share one silhouette and
## differ by metal, numeral and the number of wing tiers.
const NUMERAL := preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
var place: int
var metal: Color

func _init(rank: int, tint: Color) -> void:
	place = rank
	metal = tint
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var shadow := metal.darkened(0.61)
	var light := metal.lightened(0.52)
	var dark := Color("#12151c")
	draw_set_transform(size * 0.5, 0, size / 80.0)
	for side in [-1, 1]:
		draw_set_transform(size * 0.5, 0, size / 80.0 * Vector2(side, 1))
		for tier in range(4-place):
			var x := 39 - tier*4
			var y := -16 + tier*10
			draw_polygon(PackedVector2Array([Vector2(17,y+2),Vector2(x,y-4),
				Vector2(x-5,y+4),Vector2(17,y+9)]),PackedColorArray([shadow,light,metal,shadow]))
		# Bevels meet along a central ridge, with the key light from the left.
		var top := light if side<0 else metal
		draw_polygon(PackedVector2Array([Vector2(0,-29),Vector2(23,-20),Vector2(20,11),
			Vector2(0,30)]),PackedColorArray([light,top,shadow,metal]))
		draw_polygon(PackedVector2Array([Vector2(20,11),Vector2(0,30),Vector2(0,21)]),
			PackedColorArray([metal,light,shadow]))
		draw_polygon(PackedVector2Array([Vector2(0,-24),Vector2(18,-16),Vector2(16,9),
			Vector2(0,23)]),PackedColorArray([dark,metal.darkened(0.74),dark,dark]))
		draw_polyline(PackedVector2Array([Vector2(0,-29),Vector2(23,-20),Vector2(20,11),
			Vector2(0,30)]),Color(top,0.8),1,true)
		draw_line(Vector2(0,-22),Vector2(16,-15),Color(top,0.55),1,true)
	draw_set_transform(size * 0.5, 0, size / 80.0)
	if place==1:
		draw_colored_polygon(PackedVector2Array([Vector2(-13,-29),Vector2(-17,-37),
			Vector2(-6,-33),Vector2(0,-40),Vector2(6,-33),Vector2(17,-37),Vector2(13,-29),
			Vector2(0,-32)]),metal)
	draw_string(NUMERAL,Vector2(-21,10),str(place),HORIZONTAL_ALIGNMENT_CENTER,40,37,light)
