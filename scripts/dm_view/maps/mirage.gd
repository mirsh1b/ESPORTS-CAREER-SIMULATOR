extends RefCounted

## A compact riad. The west side curls around the market; the short route
## crosses the central plaza, with a second return through the apartments.
## Every turn is a real corner in the floor mesh, not a link through a wall.
const DISTRICTS := [
	"Площадь B", "Апартаменты", "Крыши", "Рынок", "Мид",
	"Рампа", "Сад", "Площадь A", "Дворец"
]
const ZONES := [
	Rect2(-35,-21,16,14), Rect2(-12,-28,14,12), Rect2(14,-23,14,12),
	Rect2(-34,0.5,14,13), Rect2(-8,-7,16,14), Rect2(16,-3,16,12),
	Rect2(-23,17,14,12), Rect2(-1,14,15,14), Rect2(21,17,14,12)
]
const HUBS := [
	Vector2(-27,-14), Vector2(-5,-22), Vector2(21,-17),
	Vector2(-27,7), Vector2(0,0), Vector2(24,3),
	Vector2(-16,23), Vector2(6,21), Vector2(28,23)
]
# Start, end, half-width, intermediate bends in metres. The three
# crossings of Mid leave by different sides, independent of the ramp.
const LANES := [
	[0,1,2.1, Vector2(-27,-28), Vector2(-16,-28), Vector2(-16,-22)],
	[0,4,2.3, Vector2(-15.5,-14), Vector2(-15.5,0)],
	[0,3,2.4, Vector2(-27,-3)],
	[1,2,2.2, Vector2(8,-22), Vector2(8,-17)],
	[1,4,2.1, Vector2(-5,-11), Vector2(0,-11)],
	[2,5,2.15, Vector2(21,-7), Vector2(24,-7)],
	[3,6,2.35, Vector2(-27,23)],
	[4,5,2.5, Vector2(12,0), Vector2(12,3)],
	[4,7,2.2, Vector2(0,10.5), Vector2(6,10.5)],
	[5,8,2.2, Vector2(24,13), Vector2(28,13)],
	[6,7,2.35, Vector2(-5,23), Vector2(-5,21)],
	[7,8,2.3, Vector2(17.5,21), Vector2(17.5,23)]
]
const STREETS := [
	"Ковры", "Короткая", "Рыночная арка", "Переулок", "Подземка",
	"Верхняя улица", "Пальмы", "Верх мида", "Коннектор", "Балкон",
	"Билетная касса", "Дворцовая арка"
]
# Keep the axis of every entrance and every bend clear. An offset on a
# corner still has both shoulders, even with a full-width cargo stack.
const PACKS := [
	Vector2(-32,-18.5), Vector2(-22,-18.5), Vector2(-31.5,-10),
	Vector2(-9.4,-25.5), Vector2(-1,-18.7),
	Vector2(16.5,-20.4), Vector2(25.5,-13.7),
	Vector2(-31,3.4), Vector2(-23,10.7),
	Vector2(-4.6,4.1), Vector2(5.1,-3.9),
	Vector2(19.8,-0.4), Vector2(28.8,6.5),
	Vector2(-20.1,19.5), Vector2(-12.2,26.4),
	Vector2(1.3,25.3), Vector2(10.9,17.1), Vector2(11,25.3),
	Vector2(23.8,19.5), Vector2(32.4,26.2)
]
const TALL := [0,2,3,6,7,9,12,14,15,17,18]
const CEILINGS := [
	ZONES[1], ZONES[8], Rect2(-7.1,-16,9.2,9), Rect2(-34,0.5,14,13),
	Rect2(21.8,9,8.4,8)
]
# Even a small session opens a loop before the two outer wings.
const ORDER := [4,0,1,5,2,7,8,3,6]
