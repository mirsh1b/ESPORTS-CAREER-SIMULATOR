extends RefCounted

# Existing CYBERSHOKE district, now assigned to Dust II. World X/Z. Public squares and
# roofed rooms are joined by bent alleys. The same edges drive architecture,
# camera collision, path planning, occlusion and the small floor plan.
const DISTRICTS := ["Мастерская","Караванный двор","Колодец","Рынок","Галерея","Погрузка","Сад","Башня","Красильня"]
const ZONES := [
	Rect2(-46,-33,22,18),Rect2(-13,-33,22,18),Rect2(20,-29,22,19),
	Rect2(-42,-6,21,16),Rect2(-9,-7,20,17),Rect2(23,-1,22,16),
	Rect2(-38,19,23,16),Rect2(-8,18,20,17),Rect2(20,22,20,13)
]
const HUBS := [
	Vector2(-34,-22),Vector2(-2,-22),Vector2(30,-19),
	Vector2(-31,1),Vector2(1,1),Vector2(34,7),
	Vector2(-26,26),Vector2(2,26),Vector2(30,27)
]
# From, to, half width, intermediate bends. Walkable loops, not a series
# of disconnected stages. A zero-height XZ projection is enough for sight.
const LANES := [
	[0,1,2.4,Vector2(-18,-22),Vector2(-18,-27),Vector2(-2,-27)],
	[1,2,2.5,Vector2(14,-22),Vector2(14,-15),Vector2(30,-15)],
	[3,4,2.4,Vector2(-16,1),Vector2(-16,-3),Vector2(1,-3)],
	[4,5,2.8,Vector2(16,1),Vector2(16,7)],
	[6,7,2.3,Vector2(-12,26),Vector2(-12,22),Vector2(2,22)],
	[7,8,2.3,Vector2(16,26),Vector2(16,29),Vector2(30,29)],
	[0,3,2.7,Vector2(-34,-11),Vector2(-27,-11),Vector2(-27,1)],
	[1,4,2.4,Vector2(-2,-11),Vector2(5,-11),Vector2(5,1)],
	[2,5,2.4,Vector2(30,-5),Vector2(37,-5),Vector2(37,7)],
	[3,6,2.5,Vector2(-31,14),Vector2(-22,14),Vector2(-22,26)],
	[4,7,2.6,Vector2(1,14),Vector2(8,14),Vector2(8,26)],
	[5,8,2.5,Vector2(34,19),Vector2(26,19),Vector2(26,27)]
]
const PACKS := [
	Vector2(-41,-27),Vector2(-29,-29),Vector2(-40,-18),Vector2(-9,-29),Vector2(4,-18),
	Vector2(25,-24),Vector2(37,-15),Vector2(36,-22),Vector2(-38,-2),Vector2(-35,6),
	Vector2(-24,6),Vector2(-5,-5.7),Vector2(-4,6),Vector2(7,6),Vector2(27,3),
	Vector2(41,11),Vector2(29,12),Vector2(-34,23),Vector2(-31,31),Vector2(-19,30),
	Vector2(-4,31),Vector2(7,31),Vector2(-5,19.5),Vector2(22,32),Vector2(34,31)
]
const TALL := [0,2,3,5,7,8,10,12,14,15,17,19,21,23]
const CEILINGS := [
	Rect2(-46,-33,22,18),Rect2(-9,-7,20,17),
	Rect2(-36.8,-15.1,12.6,9.2),Rect2(11,-1.92,12,11.84),
	Rect2(23.42,14.95,13.16,7.12)
]
const ORDER := [3,4,0,7,5,1,6,2,8]
