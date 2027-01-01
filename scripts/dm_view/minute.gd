extends RefCounted

# Coordinator-local ledger for a single connected DM session. These references,
# routes and RNGs must never become part of a save. Only counters and durations
# that have actually been earned are published to the career by CYBERSHOKE.
const Trail = preload("res://scripts/dm_view/trail.gd")
const Route = preload("res://scripts/dm_view/cadence.gd")
const Cadence = preload("res://scripts/dm_background_cadence.gd")
const Kernel = preload("res://scripts/dm_combat_kernel.gd")
const Receipt = preload("res://scripts/dm_view/ledger.gd")
# Empty receipts are never passed to the mutable combat kernel.
const QUIET_COUNTS := [0,0,0]
var flush_pending: Callable
var session: Dictionary
var index: int
var start: int
var serial: int
var inputs := {}
var profiles := {}
var roster := []
var base := 0.0
var packet := {}
var totals := {}
var ranking := {}
var covered := {}
var visits := {}
var practiced := {}
var occupancy := 0
var ticks := 0
var _rate_tail := 0
var _pending_pairs := 0
var _arena_pairs := 0
var _scored_pairs := 0
var _shares := {}

var _streak_join := -2
var _streak_kills := 0
var _form_window := -1
var _form_samples: Dictionary = {}

# Current visit only. Each slot can appear in at most one pair per packet.
class Share:
	var raw := Vector3i.ZERO
	var scored := Vector3i.ZERO
	var joined: int

	func _init(stamp: int) -> void:
		joined = stamp

	func deficit(scored_pairs: int,arena_pairs: int) -> Vector3i:
		return raw*scored_pairs-scored*arena_pairs

func _init(active: Dictionary,server: int,begin: int,visit: int) -> void:
	session = active
	index = server
	start = begin
	serial = visit

func matches(active: Dictionary) -> bool:
	return is_same(session,active) and int(active.get("server",-1))==index

# Shared across the three servers only during this active visit. Never saved,
# detached to a worker, or reused after loading a career or leaving the server.
func window_samples(window: int) -> Dictionary:
	if _form_window!=window:
		_form_window = window
		_form_samples.clear()
	return _form_samples

func contains(rows: Array) -> bool:
	if rows.size()!=roster.size(): return false
	for i in rows.size():
		if not is_same(rows[i],roster[i]): return false
	return true

func invalidate() -> void:
	inputs = {}
	profiles = {}
	roster = []
	base = 0.0

func resume(rows: Array,steps: int) -> bool:
	if not contains(rows): return false
	return _resume_checked(rows,steps)

# A synchronous owner may reuse its immediately preceding contains check.
# Other callers, including the independent practice arena, use resume().
func _resume_checked(rows: Array,steps: int) -> bool:
	if not packet.is_empty():
		return Route.extend_live(session,packet.journey,steps)
	return _open_packet(steps)


func begin(prepared: Dictionary,rows: Array,steps: int) -> bool:
	var original: Dictionary = prepared.get("packet",{})
	if original.is_empty(): return false
	# Powers, profile projections and weights are frozen within one simulated
	# minute. Roster and equipment changes invalidate them before the next packet.
	roster = rows.duplicate(false)
	profiles = prepared.profiles
	base = float(prepared.base_power)
	for key in ["fluctuating","prefix","weights","total_weight"]:
		inputs[key] = original[key]
	if _open_packet(steps): return true
	invalidate()
	return false


func _open_packet(steps: int) -> bool:
	# Same seed as the old seal-time roller. The fixed, committed prefix,
	# not a frame, renderer or speed, identifies a packet.
	var rng_seed := ("dm-live/%d/%d/%d/%d"%[index,serial,start,ticks]).hash()
	var roll := Kernel.paced_roll(roster,inputs.fluctuating,rng_seed)
	var score_contact := func(a: int,b: int) -> int: return Kernel.paced_contact(a,b,roll)
	var path := Route.prepare_live(session,roster,inputs.weights,steps,start+1,profiles,score_contact)
	if not path: return false
	packet = {"journey":path}
	return true


func seal() -> bool:
	var path: Trail = packet.journey
	if not Route.close_packet(session,path): return false
	var contacts := path.pairs.size()
	var counts := {}
	for row in roster: counts[row.id] = [0,0,0] if contacts>0 else QUIET_COUNTS
	packet["events"] = contacts
	packet["counts"] = counts
	packet["slice_pairs"] = {}
	packet["ranking"] = {}
	if contacts>0:
		# The real draws have already happened on the route clock.
		packet["rows"] = roster
		packet["connected"] = true
		packet["encounters"] = session.encounters
		packet.merge(inputs)
	var ticket := Receipt.reserve(session,roster,start,0,path)
	if ticket:
		Receipt.gestures(ticket,profiles)
		packet["receipt"] = ticket
	return true

func _share(slot: int) -> Share:
	var row: Dictionary = roster[slot]
	var joined := int(row.get("joined_at",-1))
	var current: Share = _shares.get(row.id)
	if not current or current.joined!=joined:
		current = Share.new(joined)
		_shares[row.id] = current
	return current

# Only career visits use this scale. The full receipt, streaks and RNG
# stay untouched. Spend fractional background time once per sealed packet.
func arena_only_slots(server: Dictionary) -> int:
	var path: Trail = packet.journey
	var elapsed := path.frames.size()-1
	var rate := Cadence.rate_per_minute(roster.size(),float(inputs.total_weight))
	var scaled := rate*elapsed+_rate_tail
	_rate_tail = scaled%Trail.TICKS_PER_MINUTE
	var units := Cadence.remainder(server)+floori(float(scaled)/Trail.TICKS_PER_MINUTE)
	server[Cadence.FRACTION] = units%Cadence.SCALE
	_pending_pairs += floori(float(units)/Cadence.SCALE)
	var n := path.pairs.size()
	var take := mini(n,_pending_pairs)
	_pending_pairs -= take
	if n==0: return 0
	_arena_pairs += n
	_scored_pairs += take
	# Preserve each participant's share of the actual score. Prefer whole
	# duels that reduce the combined rounding error in kills and deaths.
	# Break ties with headshot/body-shot balance, then packet order. The
	# validated disjoint pairs mean selecting one cannot affect another.
	var order: Array[int] = []
	var priority: Array[Vector2i] = []
	for i in n:
		var code := path.codes[i]
		var winner := _share(code>>6)
		var loser := _share((code>>1)&31)
		winner.raw += Vector3i(1,0,code&1)
		loser.raw.y += 1
		var win := winner.deficit(_scored_pairs,_arena_pairs)
		var loss := loser.deficit(_scored_pairs,_arena_pairs)
		var score := Vector2i(win.x+loss.y,win.z if code&1 else win.x-win.z)
		var at := 0
		while at<order.size() and priority[order[at]]>=score: at+=1
		priority.append(score)
		order.insert(at,i)
	var excluded := 0
	for j in n:
		var code := path.codes[order[j]]
		var a := code>>6
		var b := (code>>1)&31
		if j<take:
			_share(a).scored += Vector3i(1,0,code&1)
			_share(b).scored.y += 1
		else:
			excluded |= (1<<a) | (1<<b)
	return excluded

func account(arena_only: int=0) -> void:
	# The kernel has already produced the only results for these participants.
	# Time, raw streaks and practice include even non-scoring contacts.
	var path: Trail = packet.journey
	var elapsed := path.frames.size()-1
	occupancy = roster.size() if ticks==0 else mini(occupancy,roster.size())
	ticks += elapsed
	var local_found := false
	for i in roster.size():
		var row: Dictionary = roster[i]
		var id: String = row.id
		var visit := int(row.get("joined_at",-1))
		if visits.get(id,-2)!=visit:
			visits[id] = visit
			covered[id] = 0
			totals[id] = [0,0,0]
			ranking[id] = [0.0,0.0]
		covered[id] += elapsed
		var count: Array = packet.counts[id]
		if (arena_only & (1<<i))==0:
			for k in 3: totals[id][k] += int(count[k])
			if packet.ranking.has(id):
				for k in 2: ranking[id][k] += float(packet.ranking[id][k])
		if id!="you": continue
		local_found = true
		_account_streak(path,i,visit,count)
		var pick: String = str(row.weapon)+"/"+str(row.style)
		if not practiced.has(pick):
			practiced[pick] = {"weapon":row.weapon,"style":row.style,"ticks":0}
		practiced[pick].ticks += elapsed
	if not local_found:
		_streak_join = -2
		_streak_kills = 0

# Runtime only: the chain belongs to this real visit, even with no viewer or
# between minute rollovers. The combat kernel has already filled these codes.
func _account_streak(path: Trail,index: int,joined: int,count: Array) -> void:
	if _streak_join!=joined:
		_streak_join = joined
		_streak_kills = 0
	var wins := int(count[0])
	var deaths := int(count[1])
	if wins==0 and deaths==0: return
	var stem := _streak_kills
	var win_index := -1
	var seen_wins := 0
	var seen_deaths := 0
	for i in path.codes.size():
		var code := path.codes[i]
		if code<0:
			_streak_kills = 0
			return
		if ((code>>1)&31)==index:
			stem = 0
			win_index = -1
			seen_deaths += 1
		elif (code>>6)==index:
			stem += 1
			win_index = i
			seen_wins += 1
	if seen_wins!=wins or seen_deaths!=deaths:
		_streak_kills = 0
		return
	_streak_kills = stem
	# A validated presentation receipt permits only one contact per person.
	# Label that exact event without letting the renderer infer from TAB totals.
	var observation: Receipt.Receipt = packet.get("receipt")
	if observation and seen_wins==1 and seen_deaths==0:
		observation.local_voice_index = win_index
		observation.local_voice_streak = stem

func setup() -> Dictionary:
	# Attribute the integer minute in legacy weapon tables to the setup used
	# for most of it. Exact per-setup ticks and kills are tracked separately.
	var choice := {}
	for item: Dictionary in practiced.values():
		if int(item.ticks)>int(choice.get("ticks",-1)): choice = item
	return choice

func full(id: String) -> bool:
	return int(covered.get(id,0))==Trail.TICKS_PER_MINUTE

func settle() -> Dictionary:
	return {"profiles":profiles,"base_power":base,"packet":{"rows":roster,"connected":true,
		"posted":true,"encounters":session.encounters,"slice_pairs":{},"ranking":ranking,"counts":totals}}

func next() -> void:
	# Do not bank missing encounters from an idle minute for a future roster.
	_pending_pairs = 0
	invalidate()
	start += 1
	occupancy = 0
	ticks = 0
	totals = {}
	covered = {}
	visits = {}
	ranking = {}
	practiced = {}
