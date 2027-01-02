extends RefCounted
const SimBatch = preload("res://scripts/simulation_batches.gd")

# Session-local movement, attention and contact schedule. DMCombatKernel
# owns the result and samples once per accepted offer through its frozen
# packet resolver. Neither the active tab nor the renderer participates.
const Layout = preload("res://scripts/dm_view/layout.gd")
const Network = preload("res://scripts/dm_view/network.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const PROFILES := Network.LABELS
const DESCRIPTIONS := Network.HINTS
const DT := 1.0/Trail.HZ
const SIGHT := 15.6
const AUDIBLE := 11.6
const BENT := 7.3
const FACE := 0.884
const AIMED := 0.945
const AWARE := 0.415
const RETAIN := 0.31
const LISTEN := 0.67
const COMMITTED := 0.31
const MASK := 0.37
const RETURN := 0.85
const NEAR := 6.2
const BRAKE := 0.81
const MIN_RECOVERY := 1.5
const AIM_SAMPLES := 2
# Do not wait out the search timer after both participants have sustained
# real attention and aim. The minimum recovery, LOS and response stay.
const MUTUAL_SIGHT_SAMPLES := 5
const MUTUAL_AIM_SAMPLES := 3

class Member:
	var uid: String
	var ground_y := 0.0
	var airborne := false
	var takeoff := Vector2.ZERO
	var starts: Array[Vector2] = []
	var visits: Array[int] = []
	var stride_factor := 1.0
	var progress_left := INF
	var jam := 0.0
	var leg_time := 0.0
	var joined: int
	var slot := -1
	var salt: int
	var origin := 0
	var goal := 0
	var turn := 0
	var speed := 0.0
	var profile := Network.ROAM
	var assigned := false
	var velocity := Vector2.ZERO
	var recent: Array[int] = []
	var destination := -1
	var previous := -1
	var reroute := 7.0
	var waited := 0.0
	var hold := 0.0
	var stall := 0.0
	var retry := 0
	var recover_for := 0.0
	var spacing := 1.0
	var shift := 0.0
	var strafe_side := 0.0
	var reverse_tick := 0
	var goal_offset := 0.0
	var offset := 0.0
	var yaw := 0.0
	var course := 0.0
	var pos := Vector2.ZERO
	var before := Vector2.ZERO
	var distance := 0.0
	var delay := 0.0
	var alert := 0.0
	var lock := 0.0
	var mask := 0.0
	var focus := ""
	var cue := Vector2.ZERO
	var volume := 0.0
	var life := 0
	var foot := false
	var idle := false
	var down := 0.0
	var meetings := 0
	var pace := 1.0
	# Evidence belongs to one visible rival, one visit and one life. The
	# recovery floor belongs to us and survives a respawn or slice split.
	var sight_ticks := 0
	var close_ticks := 0
	var aim_ticks := 0
	var sight_joined := -1
	var sight_life := -1
	var ready_turn := 0

static var _active: Dictionary
static var _street
var network: Network
var members := {}
var walkers := []
var _turn := 0
var _contacts := 0
var _pending: Trail
var _score_contact: Callable
var _last_resolved := {}
var _seed := 0
var _requested := Network.ROAM

# Session-local command, committed only at the next slice. Presentation
# settings and table/arena visibility never influence this selection.
static func route(session: Dictionary) -> int:
	if not is_same(_active,session) or not _street: return Network.ROAM
	return int(_street._requested)

static func request(session: Dictionary,index: int) -> void:
	if not is_same(_active,session) or not _street: return
	if index<0 or index>=PROFILES.size(): return
	_street._requested = index

static func pending(session: Dictionary) -> bool:
	if not is_same(_active,session) or not _street: return false
	var actor: Member = _street.members.get("you")
	return actor != null and actor.profile != _street._requested

func _init(map_id: String = Layout.Maps.DUST) -> void:
	network = Network.new(map_id)

static func plan_for(session: Dictionary) -> Layout:
	if is_same(_active,session) and _street: return _street.network.plan
	return Network.layout(Layout.Maps.session_id(session))

static func start(session: Dictionary,rows: Array,stamp: int) -> void:
	_active = session
	_street = new(Layout.Maps.session_id(session))
	_street._seed = stamp
	_street._align(rows,[])

static func stop(session: Dictionary) -> void:
	if not is_same(_active,session): return
	_active = {}
	_street = null

static func roster(session: Dictionary,rows: Array) -> void:
	if is_same(_active,session) and _street and not _street._pending: _street._align(rows,[])

static func view(session: Dictionary) -> Dictionary:
	return display(session).pose

static func display(session: Dictionary) -> Dictionary:
	# Return pose and real open sightings from the same resolved moment.
	# During a pending packet do not expose its speculative movement or
	# attention. Each consumer owns its small, value-only dictionaries.
	var pose := {}
	var levels := {}
	var sight := {}
	if not is_same(_active,session) or not _street: return {"pose":pose,"sight":sight,"levels":levels}
	if _street._pending:
		var snapshot: Dictionary = _street._last_resolved
		return {"pose":snapshot.pose.duplicate(),"sight":snapshot.sight.duplicate(),"levels":snapshot.levels.duplicate()}
	for p: Member in _street.walkers:
		var flags := p.life<<Trail.GENERATION
		if p.down>0.0:
			flags |= Trail.DOWN
		else:
			var other: Member = _street.members.get(p.focus)
			var visible_target: bool = other!=null and other.down<=0.0 and _street._same_sighting(p,other)
			if p.focus.is_empty() or visible_target:
				if p.alert>0.0: flags |= Trail.ALERT
				if visible_target:
					if p.lock>0.0: flags |= Trail.FOCUS
					sight[p.uid] = other.uid
		if _street.network.plan.atlas: levels[p.uid] = p.ground_y
		pose[p.uid] = Vector4(p.pos.x,p.yaw,p.pos.y,flags)
	return {"pose":pose,"sight":sight,"levels":levels}

# The driver may distribute a fixed 12-tick receipt across several frames.
# A frame, speed change or TAB switch is **not** an encounter boundary.
# Only a real session stop can seal a short final receipt.
static func prepare_live(session: Dictionary,rows: Array,weights: Array,ticks: int,end: int,profiles: Dictionary,score_contact: Callable) -> Trail:
	if ticks<1 or ticks>Trail.WINDOW or not score_contact.is_valid(): return null
	if not is_same(_active,session) or not _street:
		start(session,rows,end-1)
	if _street._pending: return null
	_street._align(rows,weights)
	_street._apply(rows,profiles)
	_street._last_resolved = display(session)
	var path := Trail.new()
	path.first = _street._contacts+1
	path.pre_scored = true
	_street._score_contact = score_contact
	for p: Member in _street.walkers: path.profiles.append(p.profile)
	path.frames.append(_street._frame([]))
	_street._pending = path
	_street._record(path,ticks)
	return path

static func extend_live(session: Dictionary,path: Trail,ticks: int) -> bool:
	if not is_same(_active,session) or not _street or path!=_street._pending: return false
	if path.closed or ticks<1 or path.frames.size()-1+ticks>Trail.WINDOW: return false
	_street._record(path,ticks)
	return true

# Exit, time depletion and roster changes may end a short packet. Commit
# each reserved event once, but never invent the missing reply animation.
static func close_packet(session: Dictionary, path: Trail) -> bool:
	if not is_same(_active,session) or not _street or path!=_street._pending or path.closed: return false
	_street._complete_contacts(path,path.frames.size()-1,true)
	path.closed = true
	_street._score_contact = Callable()
	return path.valid_results(_street.walkers.size())


static func settle(session: Dictionary,path: Trail) -> void:
	if not is_same(_active,session) or not _street or path!=_street._pending or not path.closed: return
	# Commit presentation ordinals only after the authoritative score writer.
	_street._contacts += path.codes.size()
	_street._pending = null
	_street._last_resolved = {}

func _align(rows: Array,weights: Array) -> void:
	network.occupy(rows.size())
	var fresh := {}
	walkers.clear()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var id := str(row.id)
		var joined := int(row.get("joined_at",-1))
		var p: Member = members.get(id)
		if not p or joined != p.joined:
			p = Member.new()
			p.uid = id
			p.joined = joined
			p.salt = ("%d/%d/%s"%[_seed,joined,id]).hash() & 0x7fffffff
			p.offset = 0.49+float(p.salt%9)*0.041
			p.speed = 3.742+float(p.salt%13)*0.065
			p.delay = 2.45 + (p.salt%12)*0.1
		p.slot = i
		p.pace = float(weights[i]) if i<weights.size() else 1.0
		p.idle = false
		fresh[id] = p
		walkers.append(p)
	members = fresh
	for p: Member in walkers:
		if p.life==0: network.place(p,walkers)
		var other: Member = members.get(p.focus)
		if not other or not _same_sighting(p,other) or other.down>0.0:
			_clear_sighting(p)

func _apply(rows: Array,profiles: Dictionary) -> void:
	for i in walkers.size():
		var p: Member = walkers[i]
		var mode := p.profile
		if p.uid=="you":
			mode = _requested
		elif not p.assigned:
			mode = Network.route_for(rows[i],profiles.get(p.uid,{}))
		else:
			continue
		p.assigned = true
		if mode==p.profile: continue
		# Current lane, life, sight, combat timing and stats stay intact.
		# Re-evaluate the destination when the next junction is reached.
		p.profile = mode
		p.destination = -1

func _record(path: Trail,ticks: int) -> void:
	for step in ticks:
		var tick := path.frames.size()
		_turn += 1
		path.sequence = _turn
		for actor: Member in walkers: actor.before = actor.pos
		var traffic:=not network.plan.atlas and SimBatch.enabled and walkers.size()>=8 and walkers.size()<=20
		if traffic: network.begin_walk(walkers)
		for p: Member in walkers:
			p.foot = false
			if p.idle: continue
			p.delay = maxf(0,p.delay-DT)
			p.mask = maxf(0,p.mask-DT)
			p.alert = maxf(0,p.alert-DT)
			p.lock = maxf(0,p.lock-DT)
			if p.down>0.0:
				p.down = maxf(0,p.down-DT)
				if p.down<=0.0: network.place(p,walkers)
			else:
				network.walk(p,walkers,DT)
			if traffic: network.update_walk(p)
		if traffic: network.end_walk()
		var audio := []
		var rays := _attention(audio)
		_choose(path,tick,rays)
		path.frames.append(_frame(audio))
		# Save the true firing-frame position/orientation before applying the
		# result. The surviving actor resumes on the next simulation tick.
		_complete_contacts(path,tick)

func _same_sighting(p: Member, other: Member) -> bool:
	return p.focus==other.uid and p.sight_joined==other.joined and p.sight_life==other.life

func _clear_sighting(p: Member) -> void:
	p.focus = ""
	p.sight_ticks = 0
	p.close_ticks = 0
	p.aim_ticks = 0
	p.sight_joined = -1
	p.sight_life = -1
	p.lock = 0.0
	p.spacing = 1.0
	p.shift = 0.0

# Snapshot only inputs unchanged by another observer's _react(). Hearing
# around corners still uses the real route graph in original observer order.
func _perception() -> PackedFloat64Array:
	var data:=PackedFloat64Array([SIGHT*SIGHT,RETAIN,AUDIBLE*AUDIBLE,AIM_SAMPLES,NEAR*NEAR,AWARE,FACE,BENT*BENT])
	data.resize(8+10*walkers.size())
	var at:=8
	for p: Member in walkers:
		var forward:=Vector2.from_angle(p.yaw)
		var retained: Member=members.get(p.focus)
		var held:=p.mask<=0.0 and retained!=null and retained.down<=0.0 and _same_sighting(p,retained)
		data[at]=p.pos.x
		data[at+1]=p.pos.y
		data[at+2]=forward.x
		data[at+3]=forward.y
		data[at+4]=int(p.idle)+2*int(p.down>0.0)+4*int(p.foot)
		data[at+5]=retained.slot if held else -1
		data[at+6]=p.mask
		data[at+7]=p.lock
		data[at+8]=p.aim_ticks
		at+=10
	return SimBatch.run([data,network.plan.ray_packet()],[SimBatch.ATTENTION])

func _apply_perception(result: PackedFloat64Array,audio: Array) -> Dictionary:
	var n:=walkers.size()
	var nearby: Dictionary={}
	for k in range(2*n,result.size(),2):
		nearby[int(result[k])]=int(result[k+1])
	for i in n:
		var p: Member=walkers[i]
		if p.idle or p.down>0.0: continue
		var seen: Member=walkers[int(result[i])] if result[i]>=0 else null
		p.volume=maxf(0.0,p.volume-DT/LISTEN)
		var local:=p.uid=="you"
		if local and p.foot: audio.append([p.uid,p.pos,1.0])
		var loudest:=0.0
		var direction:=Vector2.ZERO
		var heard:=int(result[n+i])
		while heard:
			var j:=0
			while (heard & (1<<j))==0: j+=1
			heard&=heard-1
			var other: Member=walkers[j]
			var point:=other.pos
			var gain:=1.0-0.8*sqrt((other.pos-p.pos).length_squared())/AUDIBLE
			if nearby[mini(i,j)*32+maxi(i,j)]<0:
				point=network.audible_bend(p,other,BENT)
				if not point.is_finite(): continue
				gain*=0.37
			if gain>loudest:
				loudest=gain
				direction=point
			if local: audio.append([other.uid,point,gain])
		_react(p,seen,loudest,direction)
	return nearby

# Native flat-map packets have no floor id. Use the same height-aware
# ray for retention, acquisition and the authoritative contact check.
func _visible(a: Member,b: Member) -> bool:
	if network.plan.atlas: return network.plan.atlas.sight(a.pos,a.ground_y,b.pos,b.ground_y)
	return network.plan.clear(a.pos,b.pos)

func _attention(audio: Array) -> Dictionary:
	if not network.plan.atlas and SimBatch.enabled and walkers.size()>=2:
		var result:=_perception()
		if result.size()>=2*walkers.size(): return _apply_perception(result,audio)
	# A footfall is an actual stride sample. Direct, unmasked nearby steps
	# are perceived without a coin flip. Occluded steps travel a short
	# distance around a reachable bend and point to that bend only.
	# Keep the original first-check order for pair perception. The sign
	# records clearance, the magnitude is the observer slot plus one.
	var nearby := {}
	for i in walkers.size():
		var p: Member = walkers[i]
		if p.idle or p.down>0.0: continue
		var forward := Vector2.from_angle(p.yaw)
		var best := INF
		var seen: Member = null
		var loudest := 0.0
		var direction := Vector2.ZERO
		# A finite brake is not a reason to give up a clear target. Keep the
		# same visit/life until there is actual loss of sight, or a nearer
		# threat is seen before aim has settled. A pending result does not
		# make that rival invisible or allow a second claim in the slice.
		var retained: Member = members.get(p.focus)
		var held := p.mask<=0.0 and retained!=null and retained.down<=0.0 and _same_sighting(p,retained)
		var stored_range := INF
		if held:
			var line := retained.pos-p.pos
			stored_range = line.length_squared()
			held = stored_range<=SIGHT*SIGHT and forward.dot(line.normalized())>RETAIN
		if held:
			var pair_key := mini(i,retained.slot)*32+maxi(i,retained.slot)
			var cached: int = nearby.get(pair_key,0)
			if cached==0:
				cached = (i+1) if _visible(p,retained) else -(i+1)
				nearby[pair_key] = cached
			held = cached>0
		if held: seen = retained
		var busy := p.mask>0.0 or (held and p.lock>0.0)
		p.volume = maxf(0.0,p.volume-DT/LISTEN)
		var local := p.uid=="you" # presentation copy only
		if local and p.foot: audio.append([p.uid,p.pos,1.0])
		# A mask or held brake already forbids both new sights and hears.
		# Keep the real retained ray, elapsed lock and turning below.
		var observations := 0 if busy else walkers.size()
		for j in observations:
			if i==j: continue
			var other: Member = walkers[j]
			if other.down>0.0: continue
			var v := other.pos-p.pos
			var squared := v.length_squared()
			if squared>SIGHT*SIGHT: continue
			var hear := other.foot and squared<=AUDIBLE*AUDIBLE and not busy
			# Hysteresis covers a sidestep near the edge of view, not a
			# blind sector. A wall always breaks the sighting immediately.
			var look := p.mask<=0.0 and not other.idle
			if held:
				# Only a genuinely closer threat in front may interrupt an
				# unfinished look. Once ready, finish the observed contact.
				look = look and other!=retained and p.lock<=0.0 and p.aim_ticks<AIM_SAMPLES and squared<=NEAR*NEAR and squared<stored_range*0.36
			var facing := 0.0
			if look:
				facing = forward.dot(v.normalized())
				look = facing>AWARE and (not held or facing>=FACE)
			if not look and not hear: continue
			var key := mini(i,j)*32+maxi(i,j)
			var cached: int = nearby.get(key,0)
			if cached==0:
				cached = (i+1) if _visible(p,other) else -(i+1)
				nearby[key] = cached
			var clear := cached>0
			if clear and look:
				var rank := squared*(1.15-0.15*facing)
				if rank<best:
					best = rank
					seen = other
			if not hear: continue
			var point := other.pos
			var gain := 1.0-0.8*sqrt(squared)/AUDIBLE
			if not clear:
				if squared>BENT*BENT: continue
				point = network.audible_bend(p,other,BENT)
				if not point.is_finite(): continue
				gain *= 0.37
			if gain>loudest:
				loudest = gain
				direction = point
			if local: audio.append([other.uid,point,gain])
		_react(p,seen,loudest,direction)
	return nearby

func _react(p: Member,seen: Member,loudest: float,direction: Vector2) -> void:
	if seen:
		var same := _same_sighting(p,seen)
		if not same:
			p.lock = 0.0
			p.aim_ticks = 0
		p.sight_ticks = p.sight_ticks+1 if same else 1
		p.sight_joined = seen.joined
		p.sight_life = seen.life
		p.focus = seen.uid
		p.cue = seen.pos
		p.alert = 0.41
		p.volume = 0.0
		var distance := p.pos.distance_to(seen.pos)
		p.close_ticks = (p.close_ticks+1 if same else 1) if distance<=NEAR else 0
		# Close the gap at an angle and meet the other character instead of
		# running straight through them. This is a finite brake, not a stun:
		# keep looking while moving, ease back onto the route if unpaired.
		if p.sight_ticks==1:
			p.lock = COMMITTED if distance>NEAR and distance<10.5 else 0.0
		if p.close_ticks==1 and p.sight_ticks<17: p.lock = BRAKE
		var approach := smoothstep(2.4,11.5,distance)
		var release := smoothstep(11.0,23.0,p.sight_ticks)
		p.spacing = lerpf(0.10+0.69*approach,0.82,release)
		var side := 1.0 if (p.salt+p.life+p.meetings)%2==0 else -1.0
		p.shift = side*(1.0-approach)*(1.0-release)*smoothstep(2.0,5.0,p.sight_ticks)
		if network.plan.atlas:
			if not same:
				p.strafe_side = network.sidestep(p,p.pos.direction_to(seen.pos))
				p.reverse_tick = 6+posmod(p.salt+p.life*7+p.meetings,6)
			var width := 0.48 if p.profile==Network.PRESS else (1.05 if p.profile==Network.ROAM else 0.77)
			var slide := smoothstep(1.0,4.0,p.sight_ticks)*(1.0-release)
			if p.profile!=Network.PRESS:
				slide *= 1.0-2.0*smoothstep(p.reverse_tick-1.0,p.reverse_tick+1.0,p.sight_ticks)
			p.shift = p.strafe_side*width*slide*(1.0-0.65*approach)
	else:
		# Alert can still turn toward the last point or a sound. Neither
		# is evidence of current visibility or grounds for a contact.
		_clear_sighting(p)
		if loudest>0.0 and (p.alert<=0 or loudest>=p.volume*0.7):
			p.cue = direction
			p.alert = LISTEN
			p.volume = loudest
	var bearing := p.course
	if p.alert>0.0 and p.pos.distance_squared_to(p.cue)>0.01:
		bearing = (p.cue-p.pos).angle()
	var turn_rate := 5.34 if p.alert>0.0 else 3.77
	p.yaw = rotate_toward(p.yaw,bearing,DT*turn_rate)
	var aligned := seen!=null and Vector2.from_angle(p.yaw).dot(p.pos.direction_to(seen.pos))>=AIMED
	p.aim_ticks = p.aim_ticks+1 if aligned else 0


func _available(p: Member) -> bool:
	return not p.idle and not p.airborne and p.down<=0.0 and p.mask<=0.0 and _turn>=p.ready_turn

func _set_up(p: Member, early: bool) -> bool:
	# The first observation has zero elapsed ticks. At 10 Hz allow 0.2–0.3 s
	# to react. Preserve the existing close early-contact path.
	if early: return p.close_ticks-1 >= ceili(0.4*Trail.HZ)+p.salt%3
	return p.sight_ticks-1 >= ceili(0.2*Trail.HZ)+p.salt%2


func _mutual_ready(p: Member, q: Member) -> bool:
	if p.aim_ticks<AIM_SAMPLES or q.aim_ticks<AIM_SAMPLES: return false
	if not _set_up(p,false) or not _set_up(q,false): return false
	if p.delay<=0.0 and q.delay<=0.0: return true
	if _set_up(p,true) and _set_up(q,true): return true
	return mini(p.sight_ticks,q.sight_ticks)>=MUTUAL_SIGHT_SAMPLES and mini(p.aim_ticks,q.aim_ticks)>=MUTUAL_AIM_SAMPLES

func _choose(path: Trail,tick: int,rays: Dictionary) -> void:
	# A mutual sighting has first claim even beyond the near-brake range.
	# In an overlap, favour the already aimed contact over whichever
	# one-sided visitor a rotating roster slot happens to visit first.
	var n := walkers.size()
	var offers: Array[Vector4i] = []
	for j in n:
		var p: Member = walkers[(_turn+j)%n]
		if p.focus.is_empty() or p.aim_ticks<AIM_SAMPLES or not _available(p): continue
		var q: Member = members.get(p.focus)
		if not q or not _available(q) or not _same_sighting(p,q): continue
		var mutual := _same_sighting(q,p)
		if mutual:
			if not _mutual_ready(p,q): continue
		elif p.delay>0.0 or q.delay>0.0 or not _set_up(p,false):
			continue
		# Positions and the map are unchanged since _attention. Reuse an
		# already clear ray only in this exact direction; boundary clipping
		# is directional, so a reverse or missing sample runs the old test.
		var key := mini(p.slot,q.slot)*32+maxi(p.slot,q.slot)
		var clear_from_here: bool = int(rays.get(key,0))==p.slot+1
		if not clear_from_here and not _visible(p,q): continue
		var response_ticks := 0
		if not mutual:
			# A reply must fit before this offer owns either participant or
			# influences the queue. Equality fits on the final packet tick.
			var angle := absf(angle_difference(q.yaw,(p.pos-q.pos).angle()))
			response_ticks = Trail.reply_ticks(angle)
			if tick+response_ticks>Trail.WINDOW: continue
		var held := mini(p.aim_ticks,q.aim_ticks) if mutual else p.aim_ticks
		# Keep the rotated traversal order as the deterministic tie-breaker.
		offers.append(Vector4i(j,q.slot,response_ticks,held))
	if offers.is_empty(): return
	if offers.size()>1:
		offers.sort_custom(func(a: Vector4i,b: Vector4i) -> bool:
			# z==0 denotes mutual sight; a shorter turn must not outrank
			# the older aim among two feasible one-sided contacts.
			if (a.z==0)!=(b.z==0): return a.z==0
			if a.w!=b.w: return a.w>b.w
			return a.x<b.x)
	# Prefer a ready contact that does not take a rival away from a
	# viable contact of their own. In A→B→C, B gets the first chance
	# with C; if there is a closed cycle, use the oldest real aim.
	var outgoing := PackedInt32Array()
	outgoing.resize(n)
	outgoing.fill(-1)
	for offer in offers:
		outgoing[(_turn+offer.x)%n] = offer.y
	var taken := 0
	while true:
		var oldest := -1
		var ready := -1
		for i in offers.size():
			var offer := offers[i]
			var source := (_turn+offer.x)%n
			if (taken&((1<<source)|(1<<offer.y)))!=0: continue
			if oldest<0: oldest = i
			var target := outgoing[offer.y]
			if offer.z==0 or target<0 or (taken&(1<<target))!=0:
				ready = i
				break
		if ready<0: ready = oldest
		if ready<0: break
		var offer := offers[ready]
		var p: Member = walkers[(_turn+offer.x)%n]
		var q: Member = walkers[offer.y]
		taken |= (1<<p.slot)|(1<<q.slot)
		p.idle = true
		q.idle = true
		var outcome: int = _score_contact.call(p.slot,q.slot)
		path.append_pair(p.slot,q.slot,tick,offer.z,outcome)

func _frame(heard: Array) -> Trail.Frame:
	var f := Trail.Frame.new()
	for p: Member in walkers:
		f.pose.append(Vector3(p.pos.x,p.yaw,p.pos.y))
		if network.plan.atlas: f.levels.append(p.ground_y)
		var state := p.life<<Trail.GENERATION
		if p.down>0.0: state |= Trail.DOWN
		if p.foot: state |= Trail.STEP
		if p.lock>0.0: state |= Trail.FOCUS
		if p.alert>0.0: state |= Trail.ALERT
		f.states.append(state)
		f.attention.append(p.focus)
	f.audio = heard
	return f

func _complete_contacts(path: Trail, tick: int, force: bool = false) -> void:
	# Firing time is ordered even with two simultaneous, disjoint fights.
	# Hold a surprise reply only for its actual reply window, not the rest
	# of the packet. One writer still owns all career counters.
	while path.fired_at.size()<path.codes.size():
		var i := path.fired_at.size()
		if path.due_at[i]>tick and not force: break
		var code := path.codes[i]
		var winner: Member = walkers[code>>6]
		var loser_index := (code>>1)&31
		var loser: Member = walkers[loser_index]
		var frame: Trail.Frame = path.frames[tick]
		frame.states[loser_index] |= Trail.DOWN
		path.fired_at.append(tick)
		path.return_at.append(tick+ceili(RETURN/DT))
		winner.yaw = (loser.pos-winner.pos).angle()
		loser.down = RETURN
		var density := clampf((walkers.size()-4)/16.0,0.0,1.0)
		for p: Member in [winner,loser]:
			p.meetings += 1
			p.waited = 0.0
			p.reroute = 6.7+float(posmod(p.salt+13*p.meetings,17))*0.13
			p.velocity = Vector2.ZERO
			p.hold = 0.0
			var jitter := posmod(p.salt+13*p.meetings,17)*0.074
			p.delay = (lerpf(3.12,2.52,density)+jitter)/clampf(sqrt(p.pace),0.73,1.21)
			p.ready_turn = _turn+ceili(MIN_RECOVERY*Trail.HZ)
			_clear_sighting(p)
			p.idle = false
			p.alert = 0.0
			p.mask = MASK
