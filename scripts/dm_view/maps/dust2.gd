extends RefCounted

## Original compact DM district. X = east, +Z = south. No overlapping
## floors: ramps, arches and the northern walk-through window all share
## the ground plane used by movement, visibility, labels and radar.
## Architectural references: https://www.counter-strike.net/dust2
## Level design notes: https://www.johnsto.co.uk/design/making-dust2/
const DISTRICTS := [
	"Касба B", "Двор CT", "Терраса A", "Тоннели", "Мид",
	"Шорт", "Площадь T", "Лонг", "Перед лонгом"
]
const ZONES := [
	Rect2(-36,-27,16,14), Rect2(-9,-27,16,12.2), Rect2(20,-27,16,14),
	Rect2(-31,-2,12,12), Rect2(-9,-3,15,13), Rect2(10,-9,8,10),
	Rect2(-10,16,16,12), Rect2(26,-2,10,12), Rect2(10,16,8,12)
]
const HUBS := [
	Vector2(-28,-20.9), Vector2(-1,-20.9), Vector2(28,-20),
	Vector2(-25,4), Vector2(-1,4), Vector2(14,-5),
	Vector2(-3,22), Vector2(31,4), Vector2(14,22)
]

# Endpoints, half width, intermediate bends. Retain the indices of the
# original 12 lanes. All oblique approaches lie INSIDE a plaza: outside
# it, crossing a wall is always perpendicular to the corresponding jamb.
# In particular, both B routes leave at the same cost from either hub.
const LANES := [
	[4,1,2.50, Vector2(-1,-8)],
	[4,3,2.20, Vector2(-13,4), Vector2(-13,1), Vector2(-25,1)],
	[3,0,2.20, Vector2(-25,-8), Vector2(-29,-8), Vector2(-29,-17.5)],
	[1,0,2.40, Vector2(-5.5,-18.25), Vector2(-23.6,-18.25)],
	[4,6,2.30, Vector2(-1,13), Vector2(-3,13)],
	[3,6,2.30, Vector2(-25,22)],
	[4,5,2.20, Vector2(14,4)],
	[5,2,2.10, Vector2(15.73,-6.32), Vector2(23.5,-6.32), Vector2(23.5,-20)],
	[1,2,2.50, Vector2(4.25,-20), Vector2(12,-20), Vector2(12,-23), Vector2(28,-23)],
	[6,8,2.35, Vector2(8,22)],
	[8,7,2.55, Vector2(14,13), Vector2(31,13)],
	[7,2,2.60, Vector2(31,-20)],
	# The north cut and the doors are separate, not a wide shared alley.
	[1,0,1.86, Vector2(-5.5,-23.55), Vector2(-23.6,-23.55)],
	# Two short cross-links: from CT to the head of Short and from the
	# foot of Short into Long. Each forms a loop without another district.
	[1,5,1.90, Vector2(4.35,-17.1), Vector2(4.35,-11.9), Vector2(14,-11.9)],
	[5,7,1.85, Vector2(16.03,-1.62), Vector2(20.86,-1.62), Vector2(20.86,4)]
]
const STREETS := [
	"Двери мида", "Нижний тоннель", "Верхний тоннель", "Двери B",
	"Верх мида", "Подъём к тоннелям", "Кэт", "Выход с шорта",
	"Под A", "Подход к лонгу", "Двери лонга", "Рампа лонга",
	"Окно B", "Спуск к CT", "Мастерские"
]

# The three pairs are actual obstacles. Local +Z faces the named court.
# One rectangle per open leaf, shared by art, visibility and movement.
const DOORS := [
	[0, Vector2(-1,-6.5), Vector2.DOWN],
	[3, Vector2(-15,-18.25), Vector2.RIGHT],
	[10, Vector2(22.5,13), Vector2.LEFT]
]
const LEAF := Vector2(0.61,1.92)
const WINDOW := Vector2(-20,-23.55)
const WINDOW_CT := Vector2(-9,-23.55)
const DESCENT := Vector2(14,-9)
const DESCENT_CT := Vector2(4.35,-14.8)
const WORKSHOPS := Vector2(18,-1.62)
const WORKSHOPS_LONG := Vector2(26,4)
const CUTS := [WINDOW,WINDOW_CT,DESCENT,DESCENT_CT,WORKSHOPS,WORKSHOPS_LONG]

# A cut-out in the centre of the first four slabs lights the tunnel hall.
# The two western corridors bend under separate strips of timber roof.
const CEILINGS := [
	Rect2(-31,-2,12,4), Rect2(-31,5,12,5),
	Rect2(-31,2,3,3), Rect2(-22,2,3,3),
	Rect2(-19,-1.2,8.2,4.4), Rect2(-15.2,3.2,6.2,3.0),
	Rect2(-27.2,-5.8,4.4,3.8), Rect2(-31.2,-10.2,8.4,4.4),
	Rect2(-31.2,-13,4.4,2.8), Rect2(7,-22.5,7.5,5),
	Rect2(-19.84,-25.41,3.35,3.72), Rect2(19.01,2.15,4.7,3.7)
]

# Flat bases, clear of the lane centre lines even with shoulder offsets.
# Two adjacent low squares each for the stationary cars at B and Long.
const CAR_B := 1
const CAR_LONG := 19
const CAR_B_END := 22
const CAR_LONG_END := 23
const PACKS := [
	Vector2(-33,-24.1), Vector2(-33.44,-16.55), Vector2(-24.3,-15.24),
	Vector2(-5.8,-15.88), Vector2(3.8,-24.1),
	Vector2(27.1,-16.3), Vector2(32.4,-24.2), Vector2(33.8,-16.2),
	Vector2(-28.5,0.2), Vector2(-21.7,7.1),
	Vector2(-6.3,-0.4), Vector2(3.2,0.3), Vector2(3.5,7.5), Vector2(-5.4,7.2),
	Vector2(11.5,-7.5),
	Vector2(-6.5,18.5), Vector2(3.8,25.8), Vector2(-4.7,25.4),
	Vector2(27.9,1.0), Vector2(33.56,7.1),
	Vector2(16.5,25.2), Vector2(11.5,18.4),
	Vector2(-31.716,-16.55), Vector2(33.56,5.376)
]
const TALL := [0,2,3,5,6,9,10,12,15,16,18,21]

# Dedicated replacements for selected existing cargo. Width, height and
# depth are shared by the rendered prop, walk/LOS geometry and camera.
const FURNISHINGS := {
	2: [&"limestone_screen",Vector3(2.57,2.38,1.46)],
	4: [&"water_table",Vector3(2.58,0.98,1.38)],
	17: [&"work_table",Vector3(2.43,0.99,1.17)],
	18: [&"workshop_stock",Vector3(1.24,2.38,2.69)]
}

# Room, stable lane IDs at the two entrances, and inset walking arcs.
# These add alternatives without opening a new district or moving a wall.
const INTERIOR_ROUTES := [
	# The lower elbow lies on the upper tunnel's approach. Transfer at
	# that actual junction instead of overshooting to the hall and back.
	[3,1,2],
	# За световым пятном под кровлей нижнего тоннеля
	[3,1,5,Vector2(-26.48,3.38), Vector2(-26.51,6.37)],
	# В обход ящиков от тоннелей к площади T
	[4,1,4,Vector2(-3.03,4.64), Vector2(-2.20,6.85)],
	# Верхний обход CT к A
	[1,12,8,Vector2(-1.60,-22.65), Vector2(1.05,-21.95)],
	# За стороной террасы, не через центр A
	[2,7,11,Vector2(26.25,-21.68), Vector2(28.25,-21.68)],
	# Вдоль западной стены мида
	[4,0,4,Vector2(-2.70,1.36), Vector2(-2.70,5.98)],
	# Между стеной и столом площади T
	[6,5,9,Vector2(-5.72,23.30), Vector2(-0.65,23.16)]
]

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
	# Only filter spawn sockets, not the walk graph. After the network's
	# maximum lateral shift of 0.74 m this retains at least 2.46 m.
	for aperture: Vector2 in CUTS:
		if p.distance_squared_to(aperture) < 3.2*3.2: return false
	return true

# Piecewise-planar ramps between flat rooms. The builder splits its floor
# at exactly these knots, so the mesh and the pose paths agree throughout.
const EAST := [-43.0,-19.0,-10.0,7.0,10.0,18.0,20.0,43.0]
const SOUTH := [-34.0,-13.0,-9.0,10.0,16.0,34.0]

static func grade(p: Vector2) -> float:
	var west := 0.48 * clampf((-10.0-p.x)/9.0,0.0,1.0)
	var cat := 0.54 * clampf((p.x-7.0)/3.0,0.0,1.0)
	var terrace := 0.39 * clampf((p.x-18.0)/2.0,0.0,1.0)
	var north := 0.72 * clampf((-9.0-p.y)/4.0,0.0,1.0)
	var south := 0.35 * clampf((p.y-10.0)/6.0,0.0,1.0)
	return west + cat + terrace + north + south
