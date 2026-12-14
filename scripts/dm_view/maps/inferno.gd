extends RefCounted

## A compact hill town. The first three courts make a circuit around
## the church; the cloister and two apartment streets close the east loop.
## District indices are stable. All geometry, labels and routes use this plan.
const DISTRICTS := [
	"Фонтан B", "Часовня", "Арка", "Банан", "Мид",
	"Библиотека", "Виноградник", "Второй мид", "Площадь A"
]
const ZONES := [
	Rect2(-31,-23.5,13,13), Rect2(-9.25,-24.75,12.5,11), Rect2(12,-22.75,12,12.5),
	Rect2(-24.25,-5,12.5,12), Rect2(-6.5,-6.25,12.5,12.5), Rect2(11.75,-5,12.5,12),
	Rect2(-26,12.75,12,11.5), Rect2(-7.25,13,13,11), Rect2(11.5,13,13,11)
]
const HUBS := [
	Vector2(-24.5,-17), Vector2(-3,-19.25), Vector2(18,-16.5),
	Vector2(-18,1), Vector2.ZERO, Vector2(18,1),
	Vector2(-20,18.5), Vector2(-1,18.5), Vector2(18,18.5)
]
# Keep sockets away from blind elbows, without closing those paths to traffic.
const UPPER := Vector2(-24.5,-7.75)
const LOWER := Vector2(-20.75,-7.75)
const SACRISTY := Vector2(-15.25,-9.15)
const CHAPEL := Vector2(-5.85,-9.15)
const ARCADE := Vector2(9,-13.75)
const CORNER := Vector2(9,-2.7)
const PORCH := Vector2(15.25,10)
const APOTHECARY := Vector2(2.3,10)
const BENDS := [UPPER, LOWER, SACRISTY, CHAPEL, ARCADE, CORNER, PORCH, APOTHECARY]

# The short diagonals are *inside* their courts. Each doorway is crossed
# orthogonally so its arch, jambs and the navigation aperture coincide.
const LANES := [
	[0,1,2.1, Vector2(-13.625,-17), Vector2(-13.625,-19.25)],
	[0,3,1.9, UPPER, LOWER, Vector2(-20.75,-2.1)],
	[1,2,1.94, Vector2(7.5,-19.25), Vector2(14.6,-19.25)],
	[1,4,2.02, Vector2(0,-16.3), Vector2(0,-10)],
	[2,5,2.1, Vector2(18,-7.625)],
	[3,4,1.98, Vector2(-9,1), Vector2(-9,0)],
	[3,6,2.1, Vector2(-18,9.875), Vector2(-20,9.875)],
	[3,1,1.83, Vector2(-15.25,-2.1), SACRISTY, CHAPEL, Vector2(-5.85,-16.3)],
	[4,5,1.9, Vector2(3,2.7), Vector2(9,2.7), Vector2(15,2.7)],
	[4,7,1.88, Vector2(-3,3.2), Vector2(-3,9.625), Vector2(-3,15.7)],
	[5,8,2.05, Vector2(20.75,4), Vector2(20.75,10), Vector2(20.75,15.7)],
	[6,7,2.2, Vector2(-10.625,18.5)],
	[7,8,2.1, Vector2(8.375,18.5)],
	[4,2,1.85, Vector2(3,-2.7), CORNER, ARCADE, Vector2(14.6,-13.75)],
	[5,7,1.83, Vector2(15.25,4), PORCH, APOTHECARY, Vector2(2.3,15.7)]
]
const STREETS := [
	"Ризница", "Верх банана", "Колоннада", "Проход к часовне", "Портик",
	"Низ банана", "Кипарисы", "Тропа звонаря", "Короткая", "Подворотня",
	"Галерея", "Погреба", "Апартаменты", "Длинная", "Двор аптекаря"
]
# All props use the same square footprints as Layout and the lens volumes
# in Quarter. The fountain stays low and off the through line on both axes.
const FOUNTAIN := 0
const PACKS := [
	Vector2(-26.95,-18.65), Vector2(-29.55,-22), Vector2(-19.55,-21.8), Vector2(-20.4,-12.45),
	Vector2(-7.85,-23.2), Vector2(1.87,-23.2),
	Vector2(22.55,-21.38), Vector2(22.45,-11.8),
	Vector2(-22.72,5.48), Vector2(-13.15,5.38),
	Vector2(-4.8,-4.8), Vector2(0.1,4.95),
	Vector2(13.25,-3.55), Vector2(22.7,-3.55),
	Vector2(-24.5,14.4), Vector2(-15.6,22.55),
	Vector2(-5.65,22.55), Vector2(3.65,22.55),
	Vector2(23.2,17.2), Vector2(21.1,21.5), Vector2(13.55,22.45)
]
const TALL := [1,3,5,6,8,10,13,15,16,18,20]

# Dedicated replacements for selected existing cargo. Width, height and
# depth are shared by the rendered prop, walk/LOS geometry and camera.
const FURNISHINGS := {
	5: [&"chapel_screen",Vector3(2.27,2.42,1.22)],
	12: [&"library_case",Vector3(2.41,0.99,1.32)],
	15: [&"cellar_press",Vector3(2.76,2.39,1.44)],
	19: [&"market_cart",Vector3(2.40,0.98,1.30)]
}

# Room, stable lane IDs at the two entrances, and inset walking arcs.
# These add alternatives without opening a new district or moving a wall.
const INTERIOR_ROUTES := [
	# Боковая обходная дорожка у фонтана
	[0,0,1,Vector2(-22.86,-16.10), Vector2(-23.69,-13.75)],
	# Полоса у глухой стены между верхними дверями банана
	[3,1,7,Vector2(-19.15,-3.08), Vector2(-16.85,-3.13)],
	# Задний проход часовни
	[1,0,2,Vector2(-5.55,-20.42), Vector2(-0.28,-20.42)],
	# Через полосу у стены банана
	[3,1,5,Vector2(-18.27,-1.62), Vector2(-15.53,-0.98)],
	# Вдоль северной стороны мида
	[4,5,8,Vector2(-3.00,-0.56), Vector2(0.93,0.61)],
	# Под навесом рынка к апартаментам
	[8,10,12,Vector2(18.65,16.91), Vector2(15.81,17.22)]
]
const UNDERPASS := Rect2(-4.88,6.25,3.76,6.75)
const APARTMENTS := Rect2(5.75,16.4,5.75,4.2)
const CLOISTER := Rect2(3.25,-21.19,8.75,3.88)
const CEILINGS := [ZONES[5], ZONES[1], UNDERPASS, APARTMENTS, CLOISTER]
# Connected even with the previous population rule. The new thresholds
# open Library and Second Mid together: each occupied tier adds a loop.
const ORDER := [3,1,0,4,5,7,8,2,6]

static func sector_count(players: int) -> int:
	if players >= 18: return 9
	if players >= 15: return 8
	if players >= 13: return 7
	if players >= 10: return 6
	if players >= 8: return 4
	return 3

static func clear_start(p: Vector2) -> bool:
	for bend: Vector2 in BENDS:
		if p.distance_squared_to(bend) < 1.95*1.95: return false
	return true
