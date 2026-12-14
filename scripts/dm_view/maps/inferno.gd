extends RefCounted

## A hill town with two unequal circuits: a curved orchard lane below
## the church, and the cloisters around a library at the high end of town.
const DISTRICTS := [
	"Фонтан B", "Часовня", "Арка", "Банан", "Мид",
	"Библиотека", "Виноградник", "Второй мид", "Площадь A"
]
const ZONES := [
	Rect2(-35.5,-26,15,14), Rect2(-12.5,-28,13,14), Rect2(8.5,-28,13,14),
	Rect2(-30,-6,12,14), Rect2(-9.5,-7,13,12), Rect2(23,-5,12,12),
	Rect2(-30,16.5,14,13), Rect2(-4,11.5,14,13), Rect2(16.5,14,15,14)
]
const HUBS := [
	Vector2(-28,-19), Vector2(-6,-21), Vector2(15,-21),
	Vector2(-24,1), Vector2(-3,-1), Vector2(29,1),
	Vector2(-23,23), Vector2(3,18), Vector2(24,21)
]
const LANES := [
	[0,1,2.1, Vector2(-16.5,-19), Vector2(-16.5,-21)],
	[0,3,2.05, Vector2(-28,-9), Vector2(-24,-9)],
	[1,2,2.3, Vector2(4,-21)],
	[2,4,2.1, Vector2(15,-10.5), Vector2(-3,-10.5)],
	[2,5,2.25, Vector2(29,-21)],
	[3,4,2.15, Vector2(-13.5,1), Vector2(-13.5,-1)],
	[3,6,2.05, Vector2(-34,1), Vector2(-34,23)],
	[3,7,2.2, Vector2(-24,11.5), Vector2(-11,11.5), Vector2(-11,18)],
	[4,5,2.25, Vector2(8,-1), Vector2(8,4), Vector2(17,4), Vector2(17,1)],
	[4,7,2.1, Vector2(-3,8.25), Vector2(3,8.25)],
	[5,8,2.15, Vector2(29,10.5), Vector2(24,10.5)],
	[6,7,2.2, Vector2(-12.5,23), Vector2(-12.5,29.5), Vector2(3,29.5)],
	[7,8,2.1, Vector2(13.25,18), Vector2(13.25,21)]
]
const STREETS := [
	"Ризница", "Верх банана", "Колоннада", "Длинная", "Портик",
	"Низ банана", "Кипарисы", "Лоза", "Короткая", "Подворотня",
	"Галерея", "Погреба", "Апартаменты"
]
# A shallow fountain occupies the first low footprint. The other
# footprints hold stone planters or stacks, never an unmarked obstacle.
const FOUNTAIN := 0
const PACKS := [
	Vector2(-24,-15.2), Vector2(-32.8,-15.5), Vector2(-23.6,-23.2),
	Vector2(-10,-25.2), Vector2(-2.2,-17.3),
	Vector2(11,-17), Vector2(19,-25.3),
	Vector2(-27.6,-3.4), Vector2(-20.5,5.4),
	Vector2(-7,-4.5), Vector2(1,2.5),
	Vector2(25.5,-2.5), Vector2(32.6,4.3),
	Vector2(-27.3,19.3), Vector2(-18.9,26.8),
	Vector2(-1.3,14.2), Vector2(7.5,21.5),
	Vector2(19.5,24.8), Vector2(28.5,25), Vector2(20,16.7)
]
const TALL := [1,3,6,8,9,12,13,16,17,19]
const CEILINGS := [
	ZONES[5], ZONES[1], Rect2(-5.1,5,10.2,6.5),
	Rect2(10,15.9,6.5,7.2), Rect2(0.5,-23.3,8,4.6)
]
const ORDER := [4,3,7,0,2,1,5,8,6]
