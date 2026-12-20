extends RefCounted
const SimBatch = preload("res://scripts/simulation_batches.gd")

# Public paths on the connected server. Built only for the occupied server,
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

class Socket:
	var p: Vector2
	var a: int
	var b: int
	var normal: Vector2
	var shoulder: bool

class Circuit:
	var districts: Array
	var gates: Array
	var sockets: Array[Socket]
	var prices: Dictionary

var plan: Layout
var points := PackedVector2Array()
var links := []
var sections := []
var gates := []
var population := 0
var sockets: Array[Socket] = []
var districts := []
var _bypass := {}
var _source := {}
var _cost := {}
# Local to this visit and fixed geometry. Never store spawn selections,
# actors, clocks, waypoints in progress or any match state here.
var _circuits := {}

static func layout(map_id: String = Layout.Maps.DUST) -> Layout:
	if not _shared or _shared.map_id != map_id: _shared = Layout.new(map_id)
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

func _init(map_id: String = Layout.Maps.DUST) -> void:
	plan = layout(map_id)
	var mouths := []
	var by_lane := []
	for p: Vector2 in plan.hubs:
		_node(p)
		mouths.append([])
		by_lane.append({})
	for k in plan.paths.size():
		var design: Array = plan.lanes[k]
		var line: Array = plan.paths[k]
		var a: int = design[0]
		for i in range(1,line.size()):
			var b: int = design[1] if i == line.size()-1 else _node(line[i])
			if i==1 or i==line.size()-1:
				var zone: int = a if i==1 else b
				var next: int = b if i==1 else a
				var edge := points[next]
				var inset := _approach(zone,edge)
				var mouth := next
				if inset.distance_squared_to(edge)>0.0225 and inset.distance_squared_to(points[zone])>0.36:
					mouth = _node(inset)
					_join(mouth,next,k)
				_join(zone,mouth,k)
				mouths[zone].append(mouth)
				by_lane[zone][k] = mouth
				_source[mouth] = [k]
			else:
				_join(a,b,k)
			a = b
	for zone in mouths.size():
		_passages(zone,mouths[zone],by_lane[zone])

func _approach(zone: int, edge: Vector2) -> Vector2:
	# Several short legs end past the plaza wall even though they are
	# under 7 m long. Give those doors an interior junction too. Cut the
	# original segment instead of clamping x/y off the route.
	var inner: Rect2 = plan.zones[zone].grow(-1.462)
	var centre := points[zone]
	var distance := centre.distance_to(edge)
	if distance <= sqrt(50.0) and inner.has_point(edge): return edge
	var axis := centre.direction_to(edge)
	var length := minf(5.25,distance)
	for side in 2:
		if absf(axis[side]) < 0.00001: continue
		var wall := inner.end[side] if axis[side]>0.0 else inner.position[side]
		length = minf(length,(wall-centre[side])/axis[side])
	return centre+axis*maxf(0.0,length)

func _space(a: Vector2,b: Vector2,room: Rect2) -> bool:
	# A segment between endpoints inside the same inset floor is also
	# inside that floor. Test all of it against the real cover, including
	# the room needed for a body and its largest sideways offset.
	return room.has_point(a) and room.has_point(b) and plan.room_link(a,b,1.35)

func _passages(zone: int, mouths: Array, by_lane: Dictionary) -> void:
	var room: Rect2 = plan.zones[zone].grow(-1.35)
	var made := _insets(zone,room,by_lane)
	for i in mouths.size():
		var a: int = mouths[i]
		var p := points[a]
		for j in range(i+1,mouths.size()):
			var b: int = mouths[j]
			if made.has(Vector2i(mini(a,b),maxi(a,b))): continue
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

func _insets(zone: int, room: Rect2, entrances: Dictionary) -> Dictionary:
	var done := {}
	for design: Array in plan.interior_routes:
		if int(design[0]) != zone: continue
		var first: int = design[1]
		var last: int = design[2]
		var a := int(entrances.get(first,-1))
		var b := int(entrances.get(last,-1))
		if a < 0 or b < 0 or a == b: continue
		var path := PackedVector2Array([points[a]])
		for i in range(3,design.size()): path.append(design[i])
		path.append(points[b])
		var safe := true
		for i in range(1,path.size()):
			if path[i-1].distance_squared_to(path[i]) < 0.36 or not _space(path[i-1],path[i],room):
				safe = false
				break
		if not safe: continue
		var previous := a
		for i in range(1,path.size()-1):
			var point := _node(path[i])
			_bypass[point] = true
			_source[point] = [first,last]
			_join(previous,point,-zone-1)
			previous = point
		_join(previous,b,-zone-1)
		done[Vector2i(mini(a,b),maxi(a,b))] = true
	return done

func _linked(node: int) -> bool:
	for k in _source.get(node,[]):
		var lane: Array = plan.lanes[k]
		if not (lane[0] in districts and lane[1] in districts): return false
	return true

func occupy(n: int) -> void:
	# Each map opens connected circuits for the current population.
	# A departing crowd never warps survivors or fences
	# them in: outlying streets simply lead back to the remaining area.
	var count := clampi(3+floori(float(n-5)*6.0/15.0),2,9)
	if plan.map_id == Layout.Maps.DUST: count = Layout.Dust.sector_count(n)
	if plan.map_id == Layout.Maps.MIRAGE: count = Layout.Mirage.sector_count(n)
	if plan.map_id == Layout.Maps.INFERNO: count = Layout.Inferno.sector_count(n)
	if count == population: return
	population = count
	var cached: Circuit = _circuits.get(count)
	if cached:
		districts = cached.districts
		gates = cached.gates
		sockets = cached.sockets
		_cost = cached.prices
		return
	districts = plan.order.slice(0,count)
	gates = []
	sockets = []
	var preferred := {}
	var spare: Array[Socket] = []
	var spare_points := {}
	for i in points.size():
		gates.append([])
	for section: Vector3i in sections:
		if section.z<0:
			if -section.z-1 not in districts: continue
			if not _linked(section.x) or not _linked(section.y): continue
		else:
			var lane: Array = plan.lanes[section.z]
			if not (lane[0] in districts and lane[1] in districts): continue
		var a := section.x
		var b := section.y
		var p := points[a]
		var q := points[b]
		gates[a].append(b)
		gates[b].append(a)
		var length := p.distance_to(q)
		if length < 1.4: continue
		var count_here := maxi(1,roundi(length/4.3))
		var normal := p.direction_to(q).orthogonal()
		for j in count_here:
			var spot := p.lerp(q,(j+0.5)/count_here)
			if length >= 2.8 and plan.spawn_clear(spot,0.74) and plan.walkable(spot,1.34):
				_socket(sockets,preferred,spot,a,b,normal,true)
			elif plan.spawn_clear(spot) and plan.walkable(spot,0.74):
				_socket(spare,spare_points,spot,a,b,normal,false)
	# Only use the centred reserve on a short circuit with fewer street
	# sockets. It is still real floor, outside the sills and blind turns.
	if sockets.size() < 4*count:
		for choice: Socket in spare:
			_socket(sockets,preferred,choice.p,choice.a,choice.b,choice.normal,false)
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
	# For every district the same directed gates permit a walk back from
	# each predecessor. Keep links[a]'s order, and read each exact distance
	# once. Double storage preserves distance_to's script value before
	# the original relaxations write their intermediate costs as Float32.
	var price_offsets := PackedInt32Array()
	var price_targets := PackedInt32Array()
	var price_steps := PackedFloat64Array()
	price_offsets.resize(points.size()+1)
	for a in points.size():
		price_offsets[a] = price_targets.size()
		for b: int in links[a]:
			if a not in gates[b]: continue
			price_targets.append(b)
			price_steps.append(points[a].distance_to(points[b]))
	price_offsets[points.size()] = price_targets.size()
	_cost = {}
	for zone: int in districts:
		_cost[zone] = _prices(zone,price_offsets,price_targets,price_steps)
	# After this point route choice only reads the circuit. If roster
	# size crosses this threshold again, reuse its exact socket order.
	var circuit := Circuit.new()
	circuit.districts = districts
	circuit.gates = gates
	circuit.sockets = sockets
	circuit.prices = _cost
	_circuits[count] = circuit

func _socket(list: Array[Socket], used: Dictionary, p: Vector2, a: int, b: int, normal: Vector2, shoulder: bool) -> void:
	# Several branches can sample the same metre of a courtyard. Keep
	# one arrival there rather than weighting by the number of segments.
	var key := Vector2i(floori(p.x/1.26),floori(p.y/1.26))
	for y in range(-1,2):
		for x in range(-1,2):
			var near := key+Vector2i(x,y)
			if not used.has(near): continue
			var other: Vector2 = used[near]
			if p.distance_squared_to(other) < 1.44: return
	if used.has(key): return
	used[key] = p
	var row := Socket.new()
	row.p = p
	row.a = a
	row.b = b
	row.normal = normal
	row.shoulder = shoulder
	list.append(row)

func _prices(zone: int, offsets: PackedInt32Array, targets: PackedInt32Array, distances: PackedFloat64Array) -> PackedFloat32Array:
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
		for edge in range(offsets[a],offsets[a+1]):
			var b: int = targets[edge]
			var value := cost[a]+distances[edge]
			if value+0.001>=cost[b]: continue
			cost[b] = value
			todo.append(b)
	return cost

# Stable individual variations, never touching any combat generator.
func _choice(actor, key: int, future_lives := 0) -> float:
	var x: int = (actor.salt ^ ((actor.life+future_lives)*10103) ^ (actor.turn*6841) ^ (key*1229)) & 0x7fffffff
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
		# Prefer real junctions, not streets closed by a small population.
		if quiet or actor.profile==PRESS: score += 1.85*gates[zone].size()
		if score>best:
			best = score
			chosen = zone
	return chosen

const SPAWN_SIGHT := 16.0
const SPAWN_CHOICES := 12
const SPAWN_ROOM := 2.2

func place(actor, peers: Array) -> void:
	if sockets.is_empty(): return
	# Spread arrivals across the occupied streets. Rank the actual
	# shoulder, keep a gap from all live players, and prefer corners that
	# screen the start from every nearby line of sight.
	var live := PackedVector2Array()
	for other in peers:
		if actor != other and other.life>0 and other.down<=0.0: live.append(other.pos)
	var seed: int = actor.salt + actor.life*31
	var reverse := posmod(seed,2)==0
	var shift := (0.36+0.38*_choice(actor,109,1))*(1.0 if _choice(actor,9,1)>0.26 else -1.0)
	var offset := -shift if reverse else shift
	var range_goal := 26.0 if actor.life==0 else lerpf(14.8,20.0,_choice(actor,21))
	var fallback := posmod(seed,sockets.size())
	var furthest := -1.0
	var ranked := PackedVector4Array()
	for j in sockets.size():
		var i := posmod(seed+j,sockets.size())
		var s := sockets[i]
		var spot := s.p + s.normal*offset if s.shoulder else s.p
		var nearest := INF
		var traffic := 0.0
		for p: Vector2 in live:
			var d := spot.distance_squared_to(p)
			nearest = minf(nearest,d)
			if d<31.36: traffic += (1.0-d/31.36)*0.82
		if nearest>furthest:
			furthest = nearest
			fallback = i
		if nearest<SPAWN_ROOM*SPAWN_ROOM: continue
		var base := minf(range_goal,sqrt(nearest))-0.023*j-traffic
		if not s.shoulder: base -= 0.65
		if actor.life>0 and spot.distance_squared_to(actor.pos)<72.0: base -= 4.0
		if ranked.size()==SPAWN_CHOICES and base<=ranked[ranked.size()-1].z: continue
		var entry := Vector4(spot.x,spot.y,base,i)
		var at := ranked.size()
		while at>0 and base>ranked[at-1].z: at -= 1
		if at==ranked.size(): ranked.append(entry)
		else: ranked.insert(at,entry)
		if ranked.size()>SPAWN_CHOICES: ranked.resize(SPAWN_CHOICES)
	var best := -INF
	var initial := sockets[fallback]
	# Bound ray checks to plausible candidates. Score exposure to all
	# nearby live players, not only the nearest wall-hidden one.
	for row: Vector4 in ranked:
		var score := row.z
		if score <= best: break
		var spot := Vector2(row.x,row.y)
		for p: Vector2 in live:
			var distance := spot.distance_squared_to(p)
			if distance>=SPAWN_SIGHT*SPAWN_SIGHT or not plan.clear(spot,p): continue
			score -= 2.2+0.41*(SPAWN_SIGHT-sqrt(distance))
			if score <= best: break
		if score>best:
			best = score
			initial = sockets[int(row.w)]
	actor.life += 1
	actor.offset = shift if initial.shoulder else 0.0
	actor.origin = initial.b if reverse else initial.a
	actor.goal = initial.a if reverse else initial.b
	var tangent := points[actor.origin].direction_to(points[actor.goal])
	var normal := tangent.orthogonal()
	actor.pos = initial.p + normal*actor.offset
	actor.before = actor.pos
	actor.yaw = tangent.angle()
	actor.course = actor.yaw
	actor.goal_offset = actor.offset
	actor.velocity = Vector2.ZERO
	actor.hold = 0.0
	actor.waited = 0.0
	actor.stall = 0.0
	actor.recover_for = 0.0
	actor.retry = 0
	actor.spacing = 1.0
	actor.shift = 0.0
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
		# Both endpoints of each directed sight check stay fixed for
		# this choice. Keep its result only for this order of peers.
		var checked := 0
		var open := 0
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
			var heading := Vector2.ZERO
			var heading_ready := false
			for i in peers.size():
				var other = peers[i]
				if actor==other or other.down>0.0 or actor.pos.distance_squared_to(other.pos)>8.41: continue
				if other.velocity.length_squared()<0.1: continue
				if not heading_ready:
					heading = points[here].direction_to(points[candidate])
					heading_ready = true
				if heading.dot(other.velocity.normalized())<0.7: continue
				if i>=63:
					if plan.clear(actor.pos,other.pos): cost += 3.8
					continue
				var peer_bit := 1 << i
				if (checked & peer_bit)==0:
					checked |= peer_bit
					if plan.clear(actor.pos,other.pos): open |= peer_bit
				if (open & peer_bit)!=0: cost += 3.8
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
	actor.stall = 0.0
	actor.retry = 0
	actor.recover_for = 0.0
	# Change lanes at actual corners; the current position never jumps.
	if bend or _choice(actor,77)<0.18:
		var side := 1.0 if _choice(actor,13)>0.34 else -1.0
		actor.goal_offset = side*(0.30+0.47*_choice(actor,9))
	if not bend or actor.lock>0 or actor.alert>0 or empty: return
	var chance := 0.13 if actor.profile==PRESS else (0.32 if actor.profile==ROAM else 0.61)
	if _choice(actor,16)<chance:
		var duration := 0.17 if actor.profile==PRESS else (0.43 if actor.profile==ROAM else 0.73)
		actor.hold = duration*(0.73+_choice(actor,45)*0.46)

# Correct a blocked line with a small walkable move. Prefer the projection
# on this graph edge, then the open shoulder. Never snap to a waypoint or
# use an off-graph shortcut to a character on the other side of a wall.
func _rejoin(actor,link: Vector2,step: float) -> Vector2:
	var here: Vector2 = actor.pos
	var centre := Geometry2D.get_closest_point_to_segment(here,points[actor.origin],points[actor.goal])
	var inset := centre.move_toward(points[actor.goal],0.72)
	var aim := here.direction_to(inset)
	var side := 1.0 if (actor.salt+actor.retry)%2==0 else -1.0
	for delta: Vector2 in [aim,here.direction_to(centre),link,aim.rotated(0.82*side),aim.rotated(-0.82*side)]:
		if delta.length_squared()<0.1: continue
		var point := here+delta*step
		if plan.walkable(point,CLEARANCE): return point
	return here

# Never cross bodies in the middle of a step. An already advanced neighbour
# contributes its whole motion, not just its end point. A pending neighbour
# is stationary here and will check this same relative segment on its turn.
const ROOM := 0.79
const CLEARANCE := 0.57

var _traffic:=PackedFloat64Array()

func begin_walk(peers: Array) -> void:
	_traffic.resize(6+peers.size()*8)
	_traffic[5]=ROOM*ROOM
	for actor in peers: update_walk(actor)

func update_walk(actor) -> void:
	var at:=6+int(actor.slot)*8
	var forward:=Vector2.from_angle(actor.course)
	_traffic[at]=actor.pos.x
	_traffic[at+1]=actor.pos.y
	_traffic[at+2]=actor.before.x
	_traffic[at+3]=actor.before.y
	_traffic[at+4]=int(actor.life!=0 and actor.down<=0)
	_traffic[at+5]=actor.salt
	_traffic[at+6]=forward.x
	_traffic[at+7]=forward.y

func end_walk() -> void:
	_traffic.clear()

func _permitted(actor,point: Vector2,peers: Array) -> bool:
	if not _traffic.is_empty():
		_traffic[0]=actor.slot
		_traffic[1]=point.x
		_traffic[2]=point.y
		var check:=SimBatch.run([_traffic],[SimBatch.COLLISION])
		if check.size()==1: return check[0]==1
	for other in peers:
		if actor==other or other.life==0 or other.down>0: continue
		var start: Vector2 = actor.before-other.before
		if start.length_squared()>4.41: continue
		var finish: Vector2 = point-other.pos
		var change := finish-start
		var l := change.length_squared()
		var t := clampf(-start.dot(change)/l,0.0,1.0) if l>0.000001 else 0.0
		# Legacy overlaps can still separate; no step may deepen one.
		if (start+change*t).length_squared()+0.00001 < minf(ROOM*ROOM,start.length_squared()):
			return false
	return true

func _pass(actor,point: Vector2,peers: Array,side: Vector2) -> Vector2:
	if _permitted(actor,point,peers): return point
	var here: Vector2 = actor.pos
	var shift := here.distance_to(point)
	# Opposing headings use the same local passing side, thus different
	# sides of the street. Following traffic slows instead of overtaking
	# through somebody else's torso. Never move a planted foot at rest.
	if shift>0.005:
		for scale: float in [0.83,-0.65]:
			var end := here+side*scale*shift
			if plan.walkable(end,CLEARANCE) and _permitted(actor,end,peers): return end
		for fraction: float in [0.65,0.28]:
			var short := here.lerp(point,fraction)
			if _permitted(actor,short,peers) and plan.walkable(short,CLEARANCE): return short
	return here

func walk(actor, peers: Array, dt: float) -> void:
	actor.waited += dt
	actor.hold = maxf(0.0,actor.hold-dt)
	actor.recover_for = maxf(0.0,actor.recover_for-dt)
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
	var steering:=PackedFloat64Array()
	if not _traffic.is_empty():
		_traffic[0]=actor.slot
		_traffic[1]=direction.x
		_traffic[2]=direction.y
		_traffic[3]=perpendicular.x
		_traffic[4]=perpendicular.y
		steering=SimBatch.run([_traffic,plan.ray_packet()],[SimBatch.STEER])
	if steering.size()==2:
		bias=steering[0]
		separation=steering[1]
	else:
		for other in peers:
			if actor==other or other.life==0 or other.down>0.0: continue
			var difference: Vector2 = actor.pos-other.pos
			var d := difference.length_squared()
			if d>=4.0 or not plan.clear(actor.pos,other.pos): continue
			var side := difference.dot(perpendicular)
			var behind := difference.dot(direction)<0.0
			if behind and absf(side)<0.68: separation = minf(separation,0.42+0.14*d)
			if absf(side)<0.04:
				var opposite := direction.dot(Vector2.from_angle(other.course))<0.0
				side = 0.04 if opposite or actor.salt>other.salt else -0.04
			bias += signf(side)*(4.0-d)*(0.32 if behind else 0.09)
	var steer := (direction+perpendicular*clampf(bias,-1.2,1.2)).normalized()
	var pace: float = actor.speed*(1.07 if actor.profile==PRESS else (0.90 if actor.profile==WAIT else 1.0))
	pace *= separation*lerpf(1.0,0.31,smoothstep(0.49,2.01,absf(turn)))
	if not actor.focus.is_empty():
		# Use the last perceived cue, not another actor's hidden position.
		# Keep forward travel bounded during acquisition, with a slight arc
		# before returning to the route. Stop only for the finite lock.
		var to_cue: Vector2 = actor.cue-actor.pos
		var side := to_cue.normalized().orthogonal()*float(actor.shift)
		steer = (steer+side*1.35).normalized()
		pace *= actor.spacing
		if actor.lock>0:
			pace = 0.0
		elif to_cue.length_squared()<5.76 and steer.dot(to_cue)>0.0:
			steer = (steer.slide(to_cue.normalized())+side*0.68).normalized()
			if steer.length_squared()<0.1: steer = perpendicular
		var lateral: Vector2 = actor.pos+steer*maxf(0.8,dt*pace)
		if not plan.walkable(lateral,CLEARANCE): steer = direction
	elif actor.hold>0.0: pace = 0.0
	elif actor.alert>0.0:
		pace *= 0.74
	# Brake into a bend or a sighting. On a near U-turn do not continue
	# running backwards at full speed while the torso is still turning.
	if absf(turn)>1.59: pace = 0.0
	var drive: Vector2 = actor.velocity.move_toward(steer*pace,dt*(16.0 if pace<0.7 else 11.8))
	var next: Vector2 = actor.pos+drive*dt
	var recovering: bool = actor.recover_for>0.0 and actor.focus.is_empty()
	if recovering or not plan.walkable(next,CLEARANCE):
		next = _rejoin(actor,link,minf(dt*pace,drive.length()*dt))
	# Also detect circling against a wall while still taking small steps.
	# A hold, turn, sighting or crowd pause is deliberate, not a jam.
	next = _pass(actor,next,peers,perpendicular)
	var gained: float = actor.pos.distance_to(target)-next.distance_to(target)
	if pace>1.0 and absf(turn)<0.84 and actor.focus.is_empty() and gained<0.035:
		actor.stall += dt
		if actor.stall>=0.45:
			actor.offset = 0.0
			actor.goal_offset = 0.0
			actor.stall = 0.0
			actor.recover_for = 0.45
			actor.retry += 1
			if actor.retry>=3:
				# Walk back along the physical edge and request another
				# route at the junction, including after a roster shrink.
				var blocked: int = actor.goal
				actor.goal = actor.origin
				actor.origin = blocked
				actor.destination = -1
				actor.recent.append(blocked)
				if actor.recent.size()>5: actor.recent.pop_front()
				actor.retry = 0
	else:
		actor.stall = 0.0
		if gained>0.14: actor.retry = 0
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
			if total<nearest and plan.clear(listener.pos,here) and plan.clear(there,other.pos):
				nearest = total
				anchor = here
	return anchor
