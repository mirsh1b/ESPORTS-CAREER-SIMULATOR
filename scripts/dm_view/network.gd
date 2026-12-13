extends RefCounted

# Public paths through the Silk Quarter. Built only for the occupied server,
# never in background combat or in the viewport. No simulation RNG.
const Layout = preload("res://scripts/dm_view/layout.gd")
const PRESS := 0
const ROAM := 1
const WAIT := 2
const LABELS := ["Натиск","Манёвр","Выжидание"]
const HINTS := [
	"Прямые пути к перекрёсткам, короткие остановки.",
	"Разные входы и обходы, смена стороны на развилках.",
	"Неспешные подходы и короткие остановки перед поворотом."
]
const STRIDE := 0.826
static var _shared: Layout
var points := PackedVector2Array()
var links := []
var sections := []
var gates := []
var population := 0
var sockets := []
var districts := []
var _bypass := {}
var _source := {}
var _cost := {}

static func layout() -> Layout:
	if not _shared: _shared = Layout.new()
	return _shared

# The same three profiles are available to everyone. NPCs choose one from
# their existing movement, role and habits, independently of weapon/style.
static func route_for(row: Dictionary, profile: Dictionary) -> int:
	var attrs: Dictionary = profile.get("development",{}).get("attributes",{})
	var intent := clampf((float(attrs.get("movement",60))-60.0)/34.0,-0.75,0.75)
	match str(row.get("playing_style","")):
		"AGGRESSIVE": intent += 1.08
		"POSITIONAL","PRECISION_AWP": intent -= 0.90
		"TACTICIAN","TEAM_SUPPORT": intent -= 0.28
		"RIFLE_PRECISION": intent += 0.15
	match str(row.get("habit","")):
		"RECORD_HUNTER","TILT": intent += 0.58
		"PERFECTIONIST","SNIPER": intent -= 0.47
	if intent>=0.48: return PRESS
	if intent<=-0.48: return WAIT
	return ROAM

func _node(pos: Vector2) -> int:
	points.append(pos)
	links.append([])
	return points.size()-1

func _join(a: int,b: int,lane: int) -> void:
	if a==b or b in links[a]: return
	links[a].append(b)
	links[b].append(a)
	sections.append(Vector3i(a,b,lane))

func _init() -> void:
	var mouths := []
	for p: Vector2 in Layout.HUBS:
		_node(p)
		mouths.append([])
	var plan := layout()
	for k in plan.paths.size():
		var design: Array = Layout.LANES[k]
		var line: Array = plan.paths[k]
		var a: int = design[0]
		for i in range(1,line.size()):
			var b: int = design[1] if i == line.size()-1 else _node(line[i])
			if i==1 or i==line.size()-1:
				# Keep a decision point inside each entrance. Walking
				# between entrances need not pass the room centre.
				var zone: int = a if i==1 else b
				var next: int = b if i==1 else a
				var edge := points[next]
				var mouth := next
				if edge.distance_squared_to(points[zone])>50.0:
					mouth = _node(points[zone].move_toward(edge,5.25))
					_join(mouth,next,k)
				_join(zone,mouth,k)
				mouths[zone].append(mouth)
				_source[mouth] = [k]
			else:
				_join(a,b,k)
			a = b
	for zone in mouths.size():
		_passages(zone,mouths[zone])

func _space(a: Vector2,b: Vector2,room: Rect2) -> bool:
	# Both endpoints stay inside the convex room. Sample only once while
	# constructing the graph, allowing for the shoulders and path offsets.
	if not room.has_point(a) or not room.has_point(b): return false
	var n := maxi(1,ceili(a.distance_to(b)/0.55))
	for j in range(n+1):
		if not layout().walkable(a.lerp(b,float(j)/n),1.25): return false
	return true

func _passages(zone: int, mouths: Array) -> void:
	var room: Rect2 = Layout.ZONES[zone].grow(-1.35)
	for i in mouths.size():
		var a: int = mouths[i]
		var p := points[a]
		for j in range(i+1,mouths.size()):
			var b: int = mouths[j]
			var q := points[b]
			# Connect adjacent doors obliquely rather than marching in
			# single file through the same waypoint. Never cross cover.
			var x := p-points[zone]
			var y := q-points[zone]
			if absf(x.normalized().dot(y.normalized()))>0.6: continue
			var corner := points[zone]+(x+y)*0.84
			if _space(p,corner,room) and _space(corner,q,room):
				var extra := _node(corner)
				_bypass[extra] = true
				_source[extra] = [_source[a][0],_source[b][0]]
				_join(a,extra,-zone-1)
				_join(extra,b,-zone-1)
			elif _space(p,q,room):
				_join(a,b,-zone-1)

func _linked(node: int) -> bool:
	for k in _source.get(node,[]):
		var lane: Array = Layout.LANES[k]
		if not (lane[0] in districts and lane[1] in districts): return false
	return true

func occupy(n: int) -> void:
	# At five, three adjacent neighbourhoods and their two connectors
	# remain in play. A departing crowd never warps survivors or fences
	# them in: outlying streets simply lead back to the remaining area.
	var count := clampi(3+floori(float(n-5)*6.0/15.0),2,9)
	if count == population: return
	population = count
	districts = [3,4,0,7,5,1,6,2,8].slice(0,count)
	gates.clear()
	sockets.clear()
	for i in points.size():
		gates.append([])
	for section: Vector3i in sections:
		if section.z<0:
			if -section.z-1 not in districts: continue
			if not _linked(section.x) or not _linked(section.y): continue
		else:
			var lane: Array = Layout.LANES[section.z]
			if not (lane[0] in districts and lane[1] in districts): continue
		var a := section.x
		var b := section.y
		var p := points[a]
		var q := points[b]
		gates[a].append(b)
		gates[b].append(a)
		var count_here := maxi(1,roundi(p.distance_to(q)/4.3))
		for j in count_here:
			var spot := p.lerp(q,(j+0.5)/count_here)
			if layout().walkable(spot,1.34):
				sockets.append({"p":spot,"a":a,"b":b})
	# Reverse breadth-first transport only for people walking in from a
	# now inactive block; they follow the actual lane, never a shortcut.
	var frontier := []
	var near := {}
	for i in points.size():
		if not gates[i].is_empty():
			frontier.append(i)
			near[i] = true
	while not frontier.is_empty():
		var i: int = frontier.pop_front()
		for j in links[i]:
			if near.has(j): continue
			gates[j].append(i)
			near[j] = true
			frontier.append(j)
	_cost.clear()
	for zone: int in districts:
		_cost[zone] = _prices(zone)

func _prices(zone: int) -> PackedFloat32Array:
	# Rebuild only on changes in district count. The positive weights
	# describe the actual graph, not direct sight or hidden enemies.
	var cost := PackedFloat32Array()
	cost.resize(points.size())
	cost.fill(INF)
	cost[zone] = 0.0
	var todo := [zone]
	var cursor := 0
	while cursor<todo.size():
		var a: int = todo[cursor]
		cursor += 1
		for b: int in links[a]:
			if a not in gates[b]: continue
			var value := cost[a]+points[a].distance_to(points[b])
			if value+0.001>=cost[b]: continue
			cost[b] = value
			todo.append(b)
	return cost

# Stable individual variations, never touching any combat generator.
func _choice(actor, key: int) -> float:
	var x: int = (actor.salt ^ (actor.life*10103) ^ (actor.turn*6841) ^ (key*1229)) & 0x7fffffff
	x = ((x ^ (x>>16))*0x45d9f3b) & 0x7fffffff
	x = ((x ^ (x>>16))*0x45d9f3b) & 0x7fffffff
	return float(x % 65521)/65521.0

func _destination(actor, node: int, quiet: bool) -> int:
	var best := -INF
	var chosen := -1
	for zone: int in districts:
		if zone==node: continue
		var route: float = _cost[zone][node]
		if route==INF: continue
		var score := 12.0*_choice(actor,zone+730)-0.58*route
		if zone==actor.destination: score -= 15.0
		if zone==actor.previous: score -= 11.0
		if quiet or actor.profile==PRESS: score += 1.85*layout().passages[zone].size()
		if score>best:
			best = score
			chosen = zone
	return chosen

func place(actor, peers: Array) -> void:
	# Compare only the actual roster, even on a nearly empty server. Pick
	# a clear route to run along; prefer a bend between a new spawn and
	# anybody already nearby. All IDs, including the user, use this path.
	var best := -INF
	var initial: Dictionary = sockets[0]
	var seed: int = actor.salt + actor.life*31
	var range_goal := 26.0 if actor.life==0 else lerpf(14.8,20.0,_choice(actor,21))
	for j in sockets.size():
		var s: Dictionary = sockets[(seed+j)%sockets.size()]
		var spot: Vector2 = s.p
		var nearest := 1e5
		var neighbour := Vector2.ZERO
		for other in peers:
			if actor == other or other.life == 0: continue
			var d: float = spot.distance_squared_to(other.pos)
			if d<nearest:
				nearest = d
				neighbour = other.pos
		if nearest<4.84: continue
		# Newcomers spread across the map. A respawn prefers a different
		# street with room to move, not the farthest empty corner.
		var score := minf(range_goal,sqrt(nearest)) - 0.023*j
		if score <= best: continue
		if nearest < 159.0 and layout().clear(spot,neighbour):
			score -= 5.2
		if actor.life>0 and spot.distance_squared_to(actor.pos)<72.0: score -= 4.0
		if score>best:
			best = score
			initial = s
			if best>=range_goal-0.01: break
	actor.life += 1
	var reverse: bool = posmod(seed,2)==0
	actor.offset = (0.36+0.38*_choice(actor,109))*(1.0 if _choice(actor,9)>0.26 else -1.0)
	actor.origin = initial.b if reverse else initial.a
	actor.goal = initial.a if reverse else initial.b
	var tangent := points[actor.origin].direction_to(points[actor.goal])
	var normal := tangent.orthogonal()
	actor.pos = initial.p + normal*actor.offset
	actor.yaw = tangent.angle()
	actor.course = actor.yaw
	actor.goal_offset = actor.offset
	actor.velocity = Vector2.ZERO
	actor.hold = 0.0
	actor.waited = 0.0
	actor.stall = 0.0
	actor.previous = -1
	actor.destination = -1
	actor.recent.clear()
	actor.sight_ticks = 0
	actor.close_ticks = 0
	actor.sight_joined = -1
	actor.sight_life = -1
	actor.volume = 0.0
	actor.reroute = 6.7+_choice(actor,29)*2.1
	actor.foot = false
	actor.distance = 0.0
	actor.focus = ""
	actor.alert = 0.0
	actor.lock = 0.0
	actor.down = 0.0
	actor.idle = false

func _turn(actor,peers: Array) -> void:
	var here: int = actor.goal
	var from: int = actor.origin
	actor.turn += 1
	var options: Array = gates[here]
	if options.is_empty(): return
	var old: int = actor.destination
	var empty: bool = actor.waited>actor.reroute and options.size()>1
	if here==old or not _cost.has(old) or empty:
		var goal := _destination(actor,here,empty)
		if goal>=0:
			actor.previous = old
			actor.destination = goal
			actor.reroute = actor.waited+6.6+_choice(actor,87)*2.65
	var chosen: int = options.front()
	var least := INF
	var direct := INF
	if _cost.has(actor.destination):
		var prices: PackedFloat32Array = _cost[actor.destination]
		var preferred := -1
		for candidate: int in options:
			var length := points[here].distance_to(points[candidate])
			var through := length+prices[candidate]
			if through<direct:
				direct = through
				preferred = candidate
			# Do not choose an absurd detour at the far end of a
			# corridor. Other, comparably short paths get a real choice.
			if through>prices[here]+5.0: continue
			var penalty := 1.8 if actor.profile==PRESS else 4.1
			var cost := through + _choice(actor,candidate)*penalty
			if candidate==from: cost += 12.0
			if candidate in actor.recent: cost += 6.0
			if _bypass.has(candidate) and actor.profile!=PRESS: cost -= 1.86
			# Only react to a person already close at this junction. No
			# information about remote traffic or the next recorded result.
			for other in peers:
				if actor==other or other.down>0.0 or actor.pos.distance_squared_to(other.pos)>8.41: continue
				if other.velocity.length_squared()<0.1: continue
				var heading := points[here].direction_to(points[candidate])
				if heading.dot(other.velocity.normalized())<0.7: continue
				if layout().clear(actor.pos,other.pos): cost += 3.8
			if cost<least:
				least = cost
				chosen = candidate
		if least==INF and preferred>=0: chosen = preferred
	actor.recent.append(here)
	if actor.recent.size()>5: actor.recent.pop_front()
	var incoming := points[from].direction_to(points[here])
	var outgoing := points[here].direction_to(points[chosen])
	var bend := incoming.dot(outgoing)<0.80
	actor.origin = here
	actor.goal = chosen
	# Change lanes at actual corners; the current position never jumps.
	if bend or _choice(actor,77)<0.18:
		var side := 1.0 if _choice(actor,13)>0.34 else -1.0
		actor.goal_offset = side*(0.30+0.47*_choice(actor,9))
	if not bend or actor.lock>0 or actor.alert>0 or empty: return
	var chance := 0.13 if actor.profile==PRESS else (0.32 if actor.profile==ROAM else 0.61)
	if _choice(actor,16)<chance:
		var duration := 0.17 if actor.profile==PRESS else (0.43 if actor.profile==ROAM else 0.73)
		actor.hold = duration*(0.73+_choice(actor,45)*0.46)

func walk(actor, peers: Array, dt: float) -> void:
	actor.waited += dt
	actor.hold = maxf(0.0,actor.hold-dt)
	actor.offset = move_toward(actor.offset,actor.goal_offset,1.36*dt)
	var link := points[actor.origin].direction_to(points[actor.goal])
	var target: Vector2 = points[actor.goal]+link.orthogonal()*actor.offset
	if target.distance_squared_to(actor.pos)<0.56 or points[actor.goal].distance_squared_to(actor.pos)<0.26:
		_turn(actor,peers)
		link = points[actor.origin].direction_to(points[actor.goal])
		target = points[actor.goal]+link.orthogonal()*actor.offset
	var direction: Vector2 = actor.pos.direction_to(target)
	var turn: float = angle_difference(actor.course,direction.angle())
	actor.course = rotate_toward(actor.course,direction.angle(),dt*5.04)
	var perpendicular := direction.orthogonal()
	var bias := 0.0
	var separation := 1.0
	for other in peers:
		if actor==other or other.life==0 or other.down>0.0: continue
		var difference: Vector2 = actor.pos-other.pos
		var d := difference.length_squared()
		if d>=4.0: continue
		var side := difference.dot(perpendicular)
		var behind := difference.dot(direction)<0.0
		if behind and absf(side)<0.68: separation = minf(separation,0.42+0.14*d)
		if absf(side)<0.04: side = 0.04 if actor.salt>other.salt else -0.04
		bias += signf(side)*(4.0-d)*(0.32 if behind else 0.09)
	var steer := (direction+perpendicular*clampf(bias,-1.2,1.2)).normalized()
	var pace: float = actor.speed*(1.07 if actor.profile==PRESS else (0.90 if actor.profile==WAIT else 1.0))
	pace *= separation*lerpf(1.0,0.31,smoothstep(0.49,2.01,absf(turn)))
	if actor.lock>0.0 or actor.hold>0.0:
		pace = 0.0
	elif not actor.focus.is_empty():
		pace *= 0.47
	elif actor.alert>0.0:
		pace *= 0.74
	# Brake into a bend or a sighting. On a near U-turn do not continue
	# running backwards at full speed while the torso is still turning.
	if absf(turn)>1.59: pace = 0.0
	var drive: Vector2 = actor.velocity.move_toward(steer*pace,dt*(16.0 if pace<0.7 else 11.8))
	var next: Vector2 = actor.pos+drive*dt
	if not layout().walkable(next,0.65):
		# Slide towards the centre of this SAME validated edge. No
		# position resets, and no movement through cover/closed walls.
		var projection := Geometry2D.get_closest_point_to_segment(actor.pos,points[actor.origin],points[actor.goal])
		var centre := projection.move_toward(points[actor.goal],0.72)
		next = actor.pos.move_toward(centre,pace*dt)
		if not layout().walkable(next,0.49): next = actor.pos
	if actor.pos.distance_squared_to(next)<0.0001 and pace>1:
		actor.stall += dt
		if actor.stall>0.34:
			actor.offset = 0.0
			actor.goal_offset = 0.0
	else: actor.stall = 0.0
	actor.velocity = (next-actor.pos)/dt
	actor.distance += actor.pos.distance_to(next)
	actor.pos = next
	if actor.distance>=STRIDE:
		actor.distance -= STRIDE
		actor.foot = true

func audible_bend(listener,other,max_distance: float) -> Vector2:
	# Only sound at one shared bend, or the mouth of a single connecting
	# leg. Return the acoustic entrance, not a hidden character's position.
	var nearest := max_distance
	var anchor := Vector2.INF
	for a in [listener.origin,listener.goal]:
		var here: Vector2 = points[a]
		var first: float = listener.pos.distance_to(here)
		if first>=nearest: continue
		for b in [other.origin,other.goal]:
			if a!=b and not b in links[a]: continue
			var there: Vector2 = points[b]
			var total: float = first+here.distance_to(there)+there.distance_to(other.pos)
			if total<nearest and layout().clear(listener.pos,here) and layout().clear(there,other.pos):
				nearest = total
				anchor = here
	return anchor
