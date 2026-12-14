extends RefCounted

## Mirage • an original compact, three-terrace medina. North is -Z.
## The two courts are connected via the sunken plaza or the west arcades.
## Every turn below is a real opening cut into the same walls the lens sees.
const DISTRICTS := [
	"Площадь B", "Апартаменты", "Верх мида", "Рынок", "Мид",
	"Рампа", "Окно", "Площадь A", "Дворец"
]
const ZONES := [
	Rect2(-30.5,-15,14,10), Rect2(-12,-29,12,10), Rect2(5.25,-27.5,14,9),
	Rect2(-29.5,-0.75,12,8.25), Rect2(-10.5,-9.5,16,13.5), Rect2(11.5,-5,12.5,10.5),
	Rect2(-14,11,10,12), Rect2(0,11,14,12), Rect2(19,11,11,12)
]
const HUBS := [
	Vector2(-23.5,-10), Vector2(-6,-24), Vector2(12.25,-22.25),
	Vector2(-23.5,3.375), Vector2(-2.5,-2.5), Vector2(17.5,0.25),
	Vector2(-9,17), Vector2(7,17), Vector2(24.5,17)
]
# Start, end, half-width, intermediate turns. Eight outside legs, then
# Short, underpass, top, dyers, connector, window, market and the split
# at ramp. The off-axis segments are entirely inside their courtyards.
const LANES := [
	[0,1,2.1, Vector2(-23.5,-24)],
	[1,2,2.05, Vector2(2.5,-24), Vector2(2.5,-22.25)],
	[2,5,2.1, Vector2(22.5,-22.25), Vector2(22.5,-11.75), Vector2(17.5,-11.75)],
	[5,8,2.1, Vector2(21,2.4), Vector2(21,8.25), Vector2(24.5,8.25)],
	[8,7,2.3, Vector2(16.5,17)],
	[7,6,2.3, Vector2(-2,17)],
	[6,3,2.15, Vector2(-20.5,17), Vector2(-20.5,11.8), Vector2(-23.5,11.8)],
	[3,0,2.3, Vector2(-23.5,-3)],
	[4,0,2.05, Vector2(-8,-5.1), Vector2(-13.5,-5.1), Vector2(-13.5,-10)],
	[4,1,2.15, Vector2(-2.5,-13), Vector2(-6,-13)],
	[4,2,2.1, Vector2(3,-5.1), Vector2(8.25,-5.1), Vector2(8.25,-21)],
	[4,5,2.15, Vector2(3,0.25)],
	[4,7,2.1, Vector2(0.5,1.65), Vector2(0.5,7.5), Vector2(3.25,7.5), Vector2(3.25,14.4)],
	[4,6,2.05, Vector2(-6.5,1.6), Vector2(-6.5,7.5), Vector2(-9,7.5)],
	[4,3,2.05, Vector2(-8,0.25), Vector2(-13.5,0.25), Vector2(-13.5,3.375)],
	[5,7,2.1, Vector2(14,2.4), Vector2(14,8.25), Vector2(10,8.25), Vector2(10,14)]
]
const STREETS := [
	"Ковры", "Верхняя галерея", "Кедровый ряд", "Балкон",
	"Дворцовая арка", "Касса", "Пальмовая аллея", "Рыночная арка",
	"Шорт", "Подземка", "Спуск в мид", "Красильный ряд",
	"Коннектор", "Проход к окну", "Лавки", "Выход на A"
]
# All cargo sits on the level parts of the terraces, with room for
# shoulders on both sides of the actual lane, not just at the hub.
const PACKS := [
	Vector2(-27.9,-12.5), Vector2(-19.1,-13), Vector2(-27.4,-7.2),
	Vector2(-9.5,-26.4), Vector2(-2.8,-21.4),
	Vector2(8.5,-25.1), Vector2(16.7,-24.6), Vector2(16.4,-19.94),
	Vector2(-27.3,1.0), Vector2(-20.0,5.75),
	Vector2(-5.3,-7.6), Vector2(0.5,-7.6),
	Vector2(14,-2.68), Vector2(21.3,-2.9),
	Vector2(-12.2,13.7), Vector2(-5.9,19.65),
	Vector2(2.25,20.55), Vector2(3.98,20.55), Vector2(11.25,20.2),
	Vector2(21.25,13.4), Vector2(27.5,19.7)
]
const TALL := [0,2,3,6,8,10,13,14,16,18,19]

# Dedicated replacements for selected existing cargo. Width, height and
# depth are shared by the rendered prop, walk/LOS geometry and camera.
const FURNISHINGS := {
	4: [&"textile_table",Vector3(2.46,0.97,1.20)],
	8: [&"market_divider",Vector3(1.32,2.39,2.67)],
	11: [&"glazed_basin",Vector3(2.45,0.98,1.29)],
	20: [&"palace_seat",Vector3(2.66,0.99,1.16)]
}

# Room, stable lane IDs at the two entrances, and inset walking arcs.
# These add alternatives without opening a new district or moving a wall.
const INTERIOR_ROUTES := [
	# За рамой окна между мидом и рынком
	[6,6,13,Vector2(-9.78,16.48), Vector2(-9.44,14.55)],
	# Боковой вход на B с рынка и шорта
	[0,7,8,Vector2(-21.54,-7.04), Vector2(-19.56,-8.67)],
	# Восточная кромка B
	[0,0,7,Vector2(-21.95,-11.27), Vector2(-21.95,-8.70)],
	# Проход за прилавком рынка
	[3,7,6,Vector2(-24.75,2.38), Vector2(-24.82,4.24)],
	# Северная сторона мида
	[4,8,10,Vector2(-3.29,-4.90), Vector2(0.65,-4.90)],
	# Под северными стенами A
	[7,4,5,Vector2(10.44,15.80), Vector2(4.25,15.77)]
]
const CEILINGS := [
	ZONES[1], ZONES[3], ZONES[8], Rect2(-8.15,-19,4.3,8.15),
	Rect2(-14,11,10,5.1)
]
# Add inhabited circuits, not one-way branches. Even the shortest
# rotation runs both ways through B, Short and the market.
const ORDER := [4,0,3,6,7,5,1,8,2]

# One more district than the original plan at each population band:
# 3/4/5/6/7/8/9 at 1/5/8/10/13/15/18 players. Each step opens at
# least two connected doors and keeps the footprint below the old one.
static func sector_count(players: int) -> int:
	return clampi(4+floori(float(players-5)*6.0/15.0),3,9)

# Sockets still come from Network. Keep them out of the sharp outer
# corners and doorway thresholds, independently of other participants.
const TURNS := [
	LANES[0][3], LANES[1][3], LANES[1][4],
	LANES[2][3], LANES[2][4], LANES[2][5], LANES[3][4], LANES[3][5],
	LANES[6][3], LANES[6][4], LANES[6][5], LANES[8][4], LANES[8][5],
	LANES[9][3], LANES[9][4], LANES[10][4],
	LANES[12][4], LANES[12][5], LANES[13][4], LANES[13][5],
	LANES[14][4], LANES[14][5], LANES[15][4], LANES[15][5]
]

static func clear_start(p: Vector2) -> bool:
	for turn: Vector2 in TURNS:
		if p.distance_squared_to(turn) < 2.15*2.15: return false
	for plot: Rect2 in ZONES:
		if plot.grow(0.7).has_point(p) and not plot.grow(-0.7).has_point(p): return false
	return true

# Level doorways, inclines in the passages. The same knots are the mesh
# seams, foot heights and exact surface tangents for the projected marks.
const NORTH := Vector2(-18.0,-15.5)
const SOUTH := Vector2(8.0,10.5)
const NORTH_RISE := 0.41
const SOUTH_RISE := 0.48

static func grade(p: Vector2) -> float:
	if p.y < NORTH.y:
		return NORTH_RISE * clampf((NORTH.y-p.y)/(NORTH.y-NORTH.x),0.0,1.0)
	return SOUTH_RISE * clampf((p.y-SOUTH.x)/(SOUTH.y-SOUTH.x),0.0,1.0)

static func normal(p: Vector2) -> Vector3:
	if p.y > NORTH.x and p.y < NORTH.y:
		return Vector3(0,1,NORTH_RISE/(NORTH.y-NORTH.x)).normalized()
	if p.y > SOUTH.x and p.y < SOUTH.y:
		return Vector3(0,1,-SOUTH_RISE/(SOUTH.y-SOUTH.x)).normalized()
	return Vector3.UP
