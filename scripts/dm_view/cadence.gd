extends RefCounted

# Session-local movement, attention and pairing only. Outcomes still belong
# to DMCombatKernel. No Node, audio receiver, active tab, real-time clock,
# render setting or random draw is consulted. Movement continues in table mode.
const Network = preload("res://scripts/dm_view/network.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const PROFILES := Network.LABELS
const DESCRIPTIONS := Network.HINTS
const DT := 1.0/Trail.HZ
const SIGHT := 15.6
const AUDIBLE := 11.6
const BENT := 7.3
const FACE := 0.884
const AWARE := 0.415
const LISTEN := 0.67
const COMMITTED := 0.31
const MASK := 0.37
const RETURN := 0.85
const NEAR := 6.2
const BRAKE := 0.81
const MIN_RECOVERY := 1.5

class Member:
	var uid: String
	var joined: int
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
	var goal_offset := 0.0
	var offset := 0.0
	var yaw := 0.0
	var course := 0.0
	var pos := Vector2.ZERO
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
	var sight_joined := -1
	var sight_life := -1
	var ready_turn := 0

static var _active: Dictionary
static var _street
var network := Network.new()
var members := {}
var walkers := []
var _turn := 0
var _contacts := 0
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

static func start(session: Dictionary,rows: Array,stamp: int) -> void:
	_active = session
	_street = new()
	_street._seed = stamp
	_street._align(rows,[])

static func stop(session: Dictionary) -> void:
	if not is_same(_active,session): return
	_active = {}
	_street = null

static func roster(session: Dictionary,rows: Array) -> void:
	if is_same(_active,session) and _street: _street._align(rows,[])

static func view(session: Dictionary) -> Dictionary:
	# Return a copy of the last resolved position; never create a route
	# simply because a user opened the page, or write UI state to a save.
	var result := {}
	if not is_same(_active,session) or not _street: return result
	for p: Member in _street.walkers:
		result[p.uid] = Vector4(p.pos.x,p.yaw,p.pos.y,(p.life<<Trail.GENERATION) | int(p.down>0))
	return result

static func prepare(session: Dictionary,rows: Array,weights: Array,minutes: int,end: int,profiles: Dictionary = {}) -> Trail:
	if not is_same(_active,session) or not _street:
		start(session,rows,end-minutes)
	_street._align(rows,weights)
	_street._apply(rows,profiles)
	return _street._record(minutes)

static func settle(session: Dictionary,path: Trail) -> void:
	if is_same(_active,session) and _street: _street._accept(path)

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
		p.pace = float(weights[i]) if i<weights.size() else 1.0
		p.idle = false
		fresh[id] = p
		walkers.append(p)
	members = fresh
	for p: Member in walkers:
		if p.life==0: network.place(p,walkers)
		if not members.has(p.focus):
			p.focus = ""
			p.lock = 0.0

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

func _record(minutes: int) -> Trail:
	var path := Trail.new()
	path.first = _contacts+1
	path.frames.append(_frame([]))
	for tick in range(1,minutes*Trail.TICKS_PER_MINUTE+1):
		_turn += 1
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
		var audio := []
		_attention(audio)
		_choose(path,tick)
		path.frames.append(_frame(audio))
	return path

func _same_sighting(p: Member, other: Member) -> bool:
	return p.focus==other.uid and p.sight_joined==other.joined and p.sight_life==other.life

func _attention(audio: Array) -> void:
	# A footfall is an actual stride sample. Direct, unmasked nearby steps
	# are perceived without a coin flip. Occluded steps travel a short
	# distance around a reachable bend and point to that bend only.
	var nearby := {}
	for i in walkers.size():
		var p: Member = walkers[i]
		if p.idle or p.down>0.0: continue
		var forward := Vector2.from_angle(p.yaw)
		var best := INF
		var seen: Member = null
		var loudest := 0.0
		var direction := Vector2.ZERO
		var busy := p.mask>0.0 or p.lock>0.0
		p.volume = maxf(0.0,p.volume-DT/LISTEN)
		var local := p.uid=="you" # presentation copy only
		if local and p.foot: audio.append([p.uid,p.pos,1.0])
		for j in walkers.size():
			if i==j: continue
			var other: Member = walkers[j]
			if other.down>0.0: continue
			var v := other.pos-p.pos
			var squared := v.length_squared()
			if squared>SIGHT*SIGHT: continue
			var hear := other.foot and squared<=AUDIBLE*AUDIBLE and not busy
			# During a committed motion do not swivel to a third party.
			# Reacquire from the next real observation, not a stored target.
			var attentive := p.mask<=0.0 and (p.lock<=0.0 or _same_sighting(p,other))
			var look := attentive and not other.idle and forward.dot(v.normalized())>AWARE
			if not look and not hear: continue
			var key := mini(i,j)*32+maxi(i,j)
			if not nearby.has(key): nearby[key] = Network.layout().clear(p.pos,other.pos)
			var clear: bool = nearby[key]
			if clear and look:
				var rank := squared
				if _same_sighting(p,other):
					# Finish a short setup, but only with continuous sight.
					# After an unanswered stop, prefer another nearby rival.
					if p.lock>0.0: rank = -1.0
					elif p.close_ticks>0 and (p.delay>0.0 or other.delay>0.0): rank = maxf(rank,NEAR*NEAR)
					else: rank *= 0.68
				if rank<best:
					best = rank
					seen = other
					# A retained lock masks footsteps and outranks every
					# other candidate. No more rays are needed for p.
					if best<0.0: break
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
		if seen:
			var same := _same_sighting(p,seen)
			if not same: p.lock = 0.0
			p.sight_ticks = p.sight_ticks+1 if same else 1
			p.sight_joined = seen.joined
			p.sight_life = seen.life
			p.focus = seen.uid
			p.cue = seen.pos
			p.alert = 0.41
			p.volume = 0.0
			if p.pos.distance_squared_to(seen.pos)<=NEAR*NEAR:
				p.close_ticks = p.close_ticks+1 if same else 1
				# Brake on entry, not every frame: a non-reciprocal
				# sighting cannot pin a runner indefinitely.
				if p.close_ticks==1: p.lock = BRAKE
			else:
				p.close_ticks = 0
				if p.delay<=COMMITTED and seen.delay<=COMMITTED: p.lock = COMMITTED
		else:
			# Alert can still turn toward the last point or a sound. Neither
			# is evidence of current visibility or grounds for a contact.
			p.lock = 0.0
			p.focus = ""
			p.sight_ticks = 0
			p.close_ticks = 0
			if loudest>0.0 and (p.alert<=0 or loudest>=p.volume*0.7):
				p.cue = direction
				p.alert = LISTEN
				p.volume = loudest
		var bearing := p.course
		if p.alert>0.0 and p.pos.distance_squared_to(p.cue)>0.01:
			bearing = (p.cue-p.pos).angle()
		var turn_rate := 5.34 if p.alert>0.0 else 3.77
		p.yaw = rotate_toward(p.yaw,bearing,DT*turn_rate)

func _available(p: Member) -> bool:
	return not p.idle and p.down<=0.0 and p.mask<=0.0 and _turn>=p.ready_turn

func _set_up(p: Member, early: bool) -> bool:
	# The first observation has zero elapsed ticks. At 10 Hz allow 0.2–0.3 s
	# to react, or 0.4–0.6 s of *near* evidence to shorten a search delay.
	if early: return p.close_ticks-1 >= ceili(0.4*Trail.HZ)+p.salt%3
	return p.sight_ticks-1 >= ceili(0.2*Trail.HZ)+p.salt%2

func _choose(path: Trail,tick: int) -> void:
	# Claim mutual close approaches first. Keep rotating priority within
	# each pass; a contested runner can be assigned at most once per slice.
	var n := walkers.size()
	for priority in 2:
		for j in n:
			var i := (_turn+j)%n
			var p: Member = walkers[i]
			if p.focus.is_empty() or not _available(p): continue
			var q: Member = members.get(p.focus)
			if not q or not _available(q): continue
			var mutual := p.close_ticks>0 and q.close_ticks>0 and q.focus==p.uid
			if mutual != (priority==0): continue
			var early := p.delay>0.0 or q.delay>0.0
			if early and not mutual: continue
			if not _set_up(p,early) or (mutual and not _set_up(q,early)): continue
			# Verify facing after the actual turn and confirm the registered
			# direction is clear even at the edge of a corner.
			var line := p.pos.direction_to(q.pos)
			if Vector2.from_angle(p.yaw).dot(line)<FACE: continue
			if mutual and Vector2.from_angle(q.yaw).dot(-line)<FACE: continue
			if not Network.layout().clear(p.pos,q.pos): continue
			p.idle = true
			q.idle = true
			path.append_pair(i,walkers.find(q),tick)

func _frame(heard: Array) -> Trail.Frame:
	var f := Trail.Frame.new()
	for p: Member in walkers:
		f.pose.append(Vector3(p.pos.x,p.yaw,p.pos.y))
		var state := p.life<<Trail.GENERATION
		if p.down>0.0: state |= Trail.DOWN
		if p.foot: state |= Trail.STEP
		if p.lock>0.0: state |= Trail.FOCUS
		if p.alert>0.0: state |= Trail.ALERT
		f.states.append(state)
	f.audio = heard
	return f

func _accept(path: Trail) -> void:
	# Presentation ordinals survive closing the viewport. Never consume a
	# number twice when a row refresh happens without a new server step.
	_contacts += path.codes.size()
	var density := clampf((walkers.size()-4)/16.0,0.0,1.0)
	for i in path.codes.size():
		var code := path.codes[i]
		if code<0: continue
		var winner: Member = walkers[code>>6]
		var index := (code>>1)&31
		var loser: Member = walkers[index]
		# The loser cannot run, hear or be chosen while down. Keep the
		# actual body through the rest of the slice; re-enter at a real
		# route point in the next one, not when a renderer feels ready.
		var tail_ticks := path.frames.size()-1-path.at[i]
		var tail := tail_ticks*DT
		loser.down = maxf(DT,RETURN-tail)
		for j in range(path.at[i],path.frames.size()):
			var f: Trail.Frame = path.frames[j]
			f.states[index] |= Trail.DOWN
		for p: Member in [winner,loser]:
			p.meetings += 1
			p.waited = 0.0
			p.reroute = 6.7 + float(posmod(p.salt+13*p.meetings,17))*0.13
			p.velocity = Vector2.ZERO
			p.hold = 0.0
			# Contact spacing, not hit probabilities. Use the existing
			# style/tempo/tiredness weights for both player and NPCs.
			var jitter := posmod(p.salt+13*p.meetings,17)*0.074
			var seconds := (lerpf(3.12,2.52,density)+jitter)/clampf(sqrt(p.pace),0.73,1.21)
			p.delay = maxf(1.0,seconds-tail)
			# Unlike search spacing, this floor cannot be skipped by a close
			# contact. Count from the actual event, not end of the slice.
			p.ready_turn = _turn-tail_ticks+ceili(MIN_RECOVERY*Trail.HZ)
			p.sight_ticks = 0
			p.close_ticks = 0
			p.focus = ""
			p.lock = 0.0
			p.idle = false
			p.alert = 0.0
			p.mask = maxf(0,MASK-tail)
