extends RefCounted

## A compact DM district with the desert arena's two outer loops, a
## central cut and a raised eastern terrace. Original dimensions in metres.
## Visual references: https://www.counter-strike.net/dust2
## Route reference: https://www.johnsto.co.uk/design/making-dust2/
## X = east, +Z = south. No overlapping floors: the walk graph is planar.
const DISTRICTS := [
	"Касба B", "Двор CT", "Терраса A", "Тоннели", "Мид",
	"Шорт", "Площадь T", "Лонг", "Перед лонгом"
]
const ZONES := [
	Rect2(-36,-27,16,14), Rect2(-9,-26,16,12), Rect2(20,-27,16,14),
	Rect2(-31,-2,12,12), Rect2(-9,-3,15,13), Rect2(10,-9,8,8),
	Rect2(-10,16,16,12), Rect2(26,-2,10,12), Rect2(10,16,8,12)
]
const HUBS := [
	Vector2(-28,-20), Vector2(-1,-20), Vector2(28,-20),
	Vector2(-25,4), Vector2(-1,4), Vector2(14,-5),
	Vector2(-3,22), Vector2(31,4), Vector2(14,22)
]

# Endpoints, half width, intermediate bends. Adjacent squares connect
# through the same mouths that generate the walls and the small HUD map.
const LANES := [
	[4,1,2.50, Vector2(-1,-8)],
	[4,3,2.20, Vector2(-13,4), Vector2(-13,1), Vector2(-25,1)],
	[3,0,2.20, Vector2(-25,-8), Vector2(-29,-8), Vector2(-29,-20)],
	[1,0,2.40, Vector2(-15,-20)],
	[4,6,2.30, Vector2(-1,13), Vector2(-3,13)],
	[3,6,2.30, Vector2(-25,22)],
	[4,5,2.20, Vector2(14,4)],
	[5,2,2.20, Vector2(23.5,-5), Vector2(23.5,-20)],
	[1,2,2.50, Vector2(12,-20), Vector2(12,-23), Vector2(28,-23)],
	[6,8,2.35, Vector2(8,22)],
	[8,7,2.55, Vector2(14,13), Vector2(31,13)],
	[7,2,2.60, Vector2(31,-20)]
]
const STREETS := [
	"Двери мида", "Нижний тоннель", "Верхний тоннель", "Двери B",
	"Верх мида", "Подъём к тоннелям", "Кэт", "Выход с шорта",
	"Под A", "Подход к лонгу", "Двери лонга", "Рампа лонга"
]

# The three pairs are actual obstacles. Local +Z faces the named court.
# One rectangle per open leaf, shared by art, visibility and movement.
const DOORS := [
	[0, Vector2(-1,-6.5), Vector2.DOWN],
	[3, Vector2(-15,-20), Vector2.RIGHT],
	[10, Vector2(22.5,13), Vector2.LEFT]
]
const LEAF := Vector2(0.61,1.92)

# A cut-out in the centre of the first four slabs lights the tunnel hall.
# The two western corridors bend under separate strips of timber roof.
const CEILINGS := [
	Rect2(-31,-2,12,4), Rect2(-31,5,12,5),
	Rect2(-31,2,3,3), Rect2(-22,2,3,3),
	Rect2(-19,-1.2,8.2,4.4), Rect2(-15.2,3.2,6.2,3.0),
	Rect2(-27.2,-5.8,4.4,3.8), Rect2(-31.2,-10.2,8.4,4.4),
	Rect2(-31.2,-13,4.4,2.8), Rect2(7,-22.5,7.5,5)
]

# Flat bases, clear of the lane centre lines even with shoulder offsets.
const PACKS := [
	Vector2(-33,-24.1), Vector2(-24.4,-24.4), Vector2(-24.3,-16.3),
	Vector2(-5.8,-23.9), Vector2(4.3,-16.7),
	Vector2(27.1,-16.3), Vector2(32.4,-24.2), Vector2(33.8,-16.2),
	Vector2(-28.5,0.2), Vector2(-21.7,7.1),
	Vector2(-6.3,-0.4), Vector2(3.2,0.3), Vector2(3.5,7.5), Vector2(-5.4,7.2),
	Vector2(11.5,-7.5),
	Vector2(-6.5,18.5), Vector2(3.8,25.8), Vector2(-4.7,25.4),
	Vector2(27.9,1.0), Vector2(34,7.1),
	Vector2(16.5,25.2), Vector2(11.5,18.4)
]
const TALL := [0,2,3,5,6,9,10,12,15,16,18,21]

# Always open complete circuits, not a dead end: T / tunnels / mid, then
# the western B loop, the CT / short / A loop, and finally the full long.
const ORDER := [4,3,6,0,1,5,2,8,7]

static func sector_count(players: int) -> int:
	if players >= 13: return 9
	if players >= 9: return 7
	if players >= 6: return 5
	return 3

static func leaf_centre(door: Array, side: int) -> Vector2:
	var half: float = LANES[door[0]][2]
	var normal: Vector2 = door[2]
	return door[1] + normal.orthogonal() * (side * (half-LEAF.x*0.5))

static func leaf_rect(door: Array, side: int) -> Rect2:
	var normal: Vector2 = door[2]
	var size := normal.orthogonal().abs()*LEAF.x + normal.abs()*LEAF.y
	return Rect2(leaf_centre(door,side)-size*0.5,size)

static func clear_start(p: Vector2) -> bool:
	for door: Array in DOORS:
		if p.distance_squared_to(door[1]) < 3.1*3.1: return false
	return true

# Piecewise-planar ramps between flat rooms. The builder splits its floor
# at exactly these knots, so the mesh and the pose paths agree throughout.
const EAST := [-43.0,-19.0,-10.0,7.0,10.0,18.0,20.0,43.0]
const SOUTH := [-34.0,-13.0,-9.0,10.0,16.0,34.0]

static func grade(p: Vector2) -> float:
	var west := 0.48 * clampf((-10.0-p.x)/9.0,0.0,1.0)
	var cat := 0.42 * clampf((p.x-7.0)/3.0,0.0,1.0)
	var terrace := 0.34 * clampf((p.x-18.0)/2.0,0.0,1.0)
	var north := 0.50 * clampf((-9.0-p.y)/4.0,0.0,1.0)
	var south := 0.35 * clampf((p.y-10.0)/6.0,0.0,1.0)
	return west + cat + terrace + north + south
