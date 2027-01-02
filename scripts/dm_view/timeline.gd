extends RefCounted

signal local_kill
signal local_voice_kill(event_id: int, streak: int)
signal local_streak_reset

# A moving prefix of already verified server results and their route frames.
# An impact, the totals and the feed share one reveal inside the verified slice.
# Delivery may contain multiple short slices split at a roster/sample boundary.
const Ledger = preload("res://scripts/dm_view/ledger.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const Travel = preload("res://scripts/dm_view/travel_curve.gd")
const Beat = preload("res://scripts/dm_view/beat.gd")
const BurstPose = preload("res://scripts/dm_view/burst_pose.gd")
const HISTORY := 5
const QUICK_GAP := 3 * Trail.HZ
var _slice_start := 0
var _revealed_tick := 0
var _runs := {}
var _highlights := {}
var _quick_valid := false
var _quick_tick := 0
var _quick_actor: Variant
var people := {}
var pose := {}
var attention := {}
# Unsettled body turn from a confirmed, unexpected threat, not eyesight.
var responding := {}
var footsteps := []
var feed := []
var order := []
var personal := {}
var last_contact := {}
var serial := 0
var folded := 0
var stamp := 0
var gap := false
var joined: Array = []
var left: Array = []
var revision := 0
var discontinuity := 0
var phase := 1.0
var _slices := []
var _tail := []
var _end_pose := {}
var levels := {}
var _end_levels := {}
var _end_sight := {}
var _ticks := 0
var _cursor := 0
var _event_index := 0
var _completed := 0
var _played := 0.0
var _beat: Beat
var _audio_ticks := PackedInt32Array()
var _first_sample := true
var _travel: Travel
# Per-slice metadata used only by the synchronous presentation pass.
# Neither the confirmed feed nor callers of preparing() borrow these rows.
var _frame_pairs := {}
var _queue := []
var _overshoot := 0.0
var _defer_tail := false

func open(roster: Array, current: Dictionary, sight: Dictionary={}, floor_y: Dictionary={}) -> void:
	_first_sample = true
	_runs.clear()
	_highlights.clear()
	_forget_summary()
	_roster(roster)
	_adopt_view(current,sight,floor_y)
	joined.clear()
	left.clear()

func _adopt_view(current: Dictionary, sight: Dictionary, floor_y: Dictionary) -> void:
	_frame_pairs.clear()
	pose = current
	attention = sight
	levels = floor_y
	responding.clear()

func _store_tail(roster: Array,current: Dictionary,sight: Dictionary, floor_y: Dictionary) -> void:
	_tail = roster
	_end_pose = current
	_end_sight = sight
	_end_levels = floor_y

func _roster(roster: Array) -> void:
	var fresh := {}
	for row in roster:
		var id: String = row.id
		fresh[id] = row.duplicate()
		if not people.has(id) or row.joined != people[id].joined:
			joined.append(str(row.name))
			last_contact.erase(id)
	for id in people:
		if not fresh.has(id) or fresh[id].joined != people[id].joined:
			if id == "you": local_streak_reset.emit()
			left.append(str(people[id].name))
			last_contact.erase(id)
			_runs.erase(id)
			_highlights.erase(id)
			_forget_summary()
	people = fresh
	_rank()
	revision += 1

# A receipt boundary can have the same ordering even when counters moved.
# Prove a strict permutation from the current rows, not their last revision:
# deferred final contacts may have changed a row before this roster arrived.
func _still_ordered() -> bool:
	if order.size()!=people.size() or order.size()<2: return false
	var previous := ""
	var last_k := 0
	var last_d := 0
	for key in order:
		if typeof(key)!=TYPE_STRING or key.is_empty(): return false
		var row: Variant = people.get(key)
		if not row is Dictionary or not row.get("k") is int or not row.get("d") is int: return false
		var kills: int = row.k
		var deaths: int = row.d
		if not previous.is_empty():
			if kills>last_k: return false
			if kills==last_k:
				if deaths<last_d: return false
				if deaths==last_d and not (previous<key): return false
		previous = key
		last_k = kills
		last_d = deaths
	return true

func _rank() -> void:
	if _still_ordered():
		order = order.duplicate()
		return
	order = people.keys()
	order.sort_custom(func(a:String,b:String) -> bool:
		var x: Dictionary = people[a]
		var y: Dictionary = people[b]
		if x.k != y.k: return x.k > y.k
		if x.d != y.d: return x.d < y.d
		return a < b)

func _begin(s: Ledger.Receipt) -> void:
	_frame_pairs.clear()
	# sequence is the LAST server tick, even on a shortened receipt.
	_slice_start = s.path.sequence - (s.path.frames.size()-1)
	_roster(s.roster)
	for i in s.path.profiles.size():
		people[s.roster[i].id]["route_profile"] = s.path.profiles[i]
	_beat = Beat.new(s)
	_first_sample = true
	_audio_ticks.clear()
	for i in range(1,s.path.frames.size()):
		if not s.path.frames[i].audio.is_empty(): _audio_ticks.append(i)
	_travel = null

func receive(delivery: Dictionary, roster: Array, current: Dictionary, sight: Dictionary={}, floor_y: Dictionary={}) -> void:
	# A fixed receipt can land just *before* this frame's final advance.
	# Let the old slice show its final impact rather than silently eating
	# every event at tick 12. No unbounded queue on a suspended renderer.
	var next_slice: bool = not delivery.slices.is_empty() or delivery.gap
	if not next_slice and not _queue.is_empty():
		_queue.back().roster = roster
		_queue.back().current = current
		_queue.back().sight = sight
		_queue.back().levels = floor_y
		return
	if not next_slice and _defer_tail:
		_store_tail(roster,current,sight,floor_y)
		return
	if next_slice and (phase<1.0 or _defer_tail or not _queue.is_empty()):
		if not delivery.gap and _queue.size()<3:
			_queue.append({"delivery":delivery,"roster":roster,"current":current,"sight":sight,"levels":floor_y})
			return
		advance(1.0,false)
	_install(delivery,roster,current,sight,floor_y)

func _take() -> void:
	var item: Dictionary = _queue.pop_front()
	_install(item.delivery,item.roster,item.current,item.sight,item.levels)

func _install(delivery: Dictionary, roster: Array, current: Dictionary, sight: Dictionary, floor_y: Dictionary) -> void:
	var receipts: Array = delivery.slices
	if receipts.is_empty() and not delivery.gap:
		# A sort or loadout refresh is not a new clock step.
		if phase < 1.0:
			_store_tail(roster,current,sight,floor_y)
		else:
			_roster(roster)
			_adopt_view(current,sight,floor_y)
		return
	if phase < 1.0:
		discontinuity += 1
		_advance(1.0,false)
	folded += int(delivery.skipped)
	gap = bool(delivery.gap)
	if gap:
		local_streak_reset.emit()
		discontinuity += 1
		last_contact.clear()
		_runs.clear()
		_highlights.clear()
		_forget_summary()
		feed.clear()
		personal.clear()
	if receipts.is_empty():
		_roster(roster)
		_adopt_view(current,sight,floor_y)
		return
	_ticks = 0
	for s: Ledger.Receipt in receipts:
		_ticks += s.path.frames.size()-1
	_cursor = 0
	_played = 0
	_completed = 0
	_event_index = 0
	phase = 0.0
	_store_tail(roster,current,sight,floor_y)
	_slices = receipts
	_begin(_slices.front())
	serial = maxi(serial,int(_slices.front().first)-1)
	_sample(_slices.front(),0.0)

func _event(s: Ledger.Receipt, i: int) -> Dictionary:
	var code := s.codes[i]
	var a: Dictionary = s.roster[code >> 6]
	var b: Dictionary = s.roster[(code >> 1) & 31]
	# DM records a headshot flag, not limb HP. The default non-HS pose
	# and the visual override in _apply never enter the ledger or stats.
	var zone := "HEAD" if (code&1) else ("LEGS" if posmod(s.first+i+str(b.id).hash(),4)==0 else "BODY")
	return {"id":s.first+i,"zone":zone,"a":a.id,"b":b.id,"by":a.name,"victim":b.name,"head":bool(code & 1),
		"weapon":a.weapon,"stamp":s.stamp,"a_join":a.joined,"b_join":b.joined,
		"cut_pose":_beat.marks[i].cut,"response":_beat.marks[i].response}

# A confirmed event permits a short preparatory pose, not a second result.
# No target or winner is exposed in the HUD before the event; the visible
# gesture must fit after the actual sight/hearing cue and inside this slice.
func preparing() -> Array:
	var result := []
	_fill_preparations(result,false)
	return result

# Internal only. Borrowed rows are consumed by Space.present and MissAccent
# before the next presentation; refresh the complete dynamic part each call.
func _fill_preparations(result: Array,borrow: bool) -> void:
	result.clear()
	if _cursor>=_slices.size() or phase>=1: return
	var s: Ledger.Receipt = _slices[_cursor]
	var offset := phase*_ticks-_completed
	for i in range(_event_index,s.codes.size()):
		var mark := _beat.marks[i]
		var until := (mark.reveal-offset)/Trail.HZ
		if until>0.817: break
		if not mark.cut and until>0 and offset>=mark.first:
			var event: Dictionary
			if borrow and _frame_pairs.has(i):
				event = _frame_pairs[i]
			else:
				event = _event(s,i)
				if borrow: _frame_pairs[i] = event
			var span := maxf(0.001,mark.reveal-mark.first)
			event.until = until
			event.window = span/Trail.HZ
			event.turn = _beat.turning(mark,offset)
			event.life_a = mark.life_a
			event.life_b = mark.life_b
			result.append(event)

# Only verified, revealed results count. The window is between consecutive
# wins, measured from server contacts, never animation time or the audio streak.
func _remember_win(event: Dictionary, tick: int) -> void:
	_runs.erase(event.b)
	var run: Dictionary = _runs.get(event.a,{})
	if (run.is_empty() or run.joined!=event.a_join or run.life!=event.life_a
			or tick<=int(run.tick) or tick-int(run.tick)>QUICK_GAP):
		_runs[event.a] = {"joined":event.a_join,"life":event.life_a,"first":tick,"tick":tick,"count":1}
		return
	run.tick = tick
	run.count += 1
	# At most one past highlight per participant. Death ends the run immediately,
	# but does not erase the fact from a frame containing several reveals.
	_forget_summary()
	_highlights[event.a] = {"actor":event.a,"by":event.by,"id":event.id,
		"first":run.first,"tick":tick,"count":run.count}

func quick_count(event: Dictionary) -> int:
	var row: Variant = _highlights.get(event.a)
	if row==null or row.get("id",-1)!=event.id or _revealed_tick-int(row.tick)>QUICK_GAP: return 0
	return int(row.count)

func _forget_summary() -> void:
	_quick_valid = false
	_quick_actor = null

func quick_chain() -> Dictionary:
	# Several rendered frames can share one confirmed tick. Keep only the
	# selected key, invalidated on every highlight mutation and visit reset.
	if _quick_valid and _quick_tick==_revealed_tick:
		return _highlights[_quick_actor] if _quick_actor!=null else {}
	var best := {}
	_quick_actor = null
	for id in _highlights:
		var row: Dictionary = _highlights[id]
		if _revealed_tick-int(row.tick)>QUICK_GAP: continue
		if id=="you":
			best = row
			_quick_actor = id
			break
		# Simultaneous ties: keep the older event in the summary, since
		# the later one is still at the top of even the short feed.
		if (best.is_empty() or row.count>best.count or (row.count==best.count
				and (row.tick>best.tick or (row.tick==best.tick and row.id<best.id)))):
			best = row
			_quick_actor = id
	_quick_tick = _revealed_tick
	_quick_valid = true
	return best

func _apply(s: Ledger.Receipt, i: int) -> Dictionary:
	var event := _event(s,i)
	# Only after reveal. Four body variants per one low variant before
	# the close/occluded fallback. Never write these to the receipt.
	if not event.head and event.zone in ["BODY","LEGS"] and BurstPose.supports(event.weapon):
		event.burst = true
		event.zone = "LEGS" if posmod(int(event.id)+str(event.b).hash(),5)==0 else "BODY"
	event.life_a = _beat.marks[i].life_a
	event.life_b = _beat.marks[i].life_b
	event.down_span = _beat.marks[i].down_span
	var a: String = event.a
	var b: String = event.b
	people[a].k += 1
	people[a].hs += int(event.head)
	people[b].d += 1
	serial = event.id
	last_contact[a] = serial
	last_contact[b] = serial
	_remember_win(event,_slice_start+s.path.fired_at[i])
	if a == "you" or b == "you":
		personal = event
		# Emit once at reveal, before fast playback can fold the visual contacts.
		if b == "you": local_streak_reset.emit()
		else:
			local_kill.emit()
			if i==s.local_voice_index: local_voice_kill.emit(int(event.id),s.local_voice_streak)
	feed.push_front(event)
	if feed.size() > HISTORY: feed.pop_back()
	return event

func _sample(s: Ledger.Receipt, position: float) -> void:
	var frames := s.path.frames
	# Receipt membership is fixed until _begin(). Every pose, state flag
	# and attention value is still overwritten at the original sample rate.
	if _first_sample:
		# The previous frame may belong to a resolved-snapshot consumer.
		# Build live replay dictionaries once per slice, not once per tick.
		pose = {}
		levels = {}
		attention = {}
		_first_sample = false
	responding.clear()
	var tick := clampi(floori(position),0,frames.size()-1)
	var before: Trail.Frame = frames[tick]
	var after: Trail.Frame = frames[mini(tick+1,frames.size()-1)]
	var offset := position-tick
	var between := offset>0.00002 and offset<0.99998 and tick+1<frames.size()
	for i in s.roster.size():
		var id: String = s.roster[i].id
		var mark := _beat.roles[i]
		var a := before.pose[i]
		var b := after.pose[i]
		var flags := before.states[i]
		var point := a
		if i<before.levels.size(): levels[id] = before.levels[i]
		# A new life starts at its own spawn frame. Never blend across a
		# respawn, a wall or a roster swap.
		if flags>>Trail.GENERATION == after.states[i]>>Trail.GENERATION:
			var slide := offset
			var pivot := offset
			# Keep integral samples (including the reveal epsilon) exact.
			# Preserve the original precision on the camera anchor and
			# everyone with an event in this receipt, including the approach.
			if not mark and id!="you" and between:
				if not _travel: _travel = Travel.new(s,_beat)
				var shift := _travel.correction(i,tick,offset)
				slide += shift.x
				pivot += shift.y
			point = a.lerp(b,slide)
			if i<before.levels.size() and i<after.levels.size():
				levels[id] = lerpf(before.levels[i],after.levels[i],slide)
			point.y = lerp_angle(a.y,b.y,pivot)
		var seen := before.attention[i]
		if mark and position>=mark.tick:
			if position<mark.reveal: flags &= ~Trail.DOWN
			if mark.a==i and mark.response and position<=mark.reveal:
				# A reply is a reaction to the committed threat, not a
				# claim that the shooter had already seen it behind them.
				seen = ""
				flags &= ~Trail.FOCUS
				if not mark.cut:
					point.y = lerp_angle(mark.yaw,mark.facing,_beat.turning(mark,position))
					responding[id] = true
					if position<mark.reveal: flags |= Trail.ALERT
		attention[id] = seen
		pose[id] = Vector4(point.x,point.y,point.z,flags)

func _settle_tail() -> void:
	_roster(_tail)
	_tail = []
	_adopt_view(_end_pose,_end_sight,_end_levels)
	_end_pose = {}
	_end_sight = {}
	_end_levels = {}
	_defer_tail = false

func advance(step: float, animate: bool = true) -> Array:
	footsteps.clear()
	if step<=0.0: return []
	if _defer_tail:
		if not animate: discontinuity += 1
		_settle_tail()
	if not animate and step>=1.0:
		if phase<1.0 or not _queue.is_empty(): discontinuity += 1
		_advance(1.0,false)
		while not _queue.is_empty():
			_take()
			_advance(1.0,false)
		_overshoot = 0.0
		return []
	if phase>=1.0 and not _queue.is_empty(): _take()
	if phase>=1.0:
		_overshoot = 0.0
		return []
	var budget := step*Trail.WINDOW+_overshoot
	var remaining := (1.0-phase)*_ticks
	var spend := minf(remaining,budget)
	# Smooth a large reaction when affordable at ×2–×4. If the graphics
	# queue fills up, precise catch-up takes priority over an extra pose.
	if animate and spend>0.6 and _overshoot<4.2 and _queue.size()<2 and _beat:
		var start := phase*_ticks-_completed
		spend = minf(spend,_beat.bridge(start,start+spend)-start)
	_overshoot = maxf(0.0,budget-spend)
	return _advance(spend/maxi(1,_ticks),animate)

func _advance(step: float, animate: bool) -> Array:
	var candidates := []
	if phase >= 1.0 or step <= 0.0: return candidates
	phase = minf(1.0,phase+step)
	if phase>0.999999: phase = 1.0
	var progress := minf(_ticks,phase*_ticks+0.00001)
	while _cursor<_slices.size():
		var s: Ledger.Receipt = _slices[_cursor]
		var count := s.path.frames.size()-1
		var reached := minf(progress-_completed,count)
		var tick := floori(reached)
		_revealed_tick = _slice_start+tick
		if animate and not _audio_ticks.is_empty():
			var first_audio := floori(_played)+1
			for i in _audio_ticks:
				if i<first_audio: continue
				if i>tick: break
				footsteps.append_array(s.path.frames[i].audio)
		_played = reached
		while _event_index<s.codes.size() and _beat.marks[_event_index].reveal<=reached:
			candidates.append(_apply(s,_event_index))
			_frame_pairs.erase(_event_index)
			_event_index += 1
		# A complete non-animated fold adopts the authoritative tail below.
		# Do not calculate poses or sight that no presentation can consume.
		if animate or phase<1.0: _sample(s,reached)
		if tick<count: break
		if animate and not candidates.is_empty() and _cursor+1<_slices.size():
			# A split caused by actual arrivals/departures may share a
			# delivery. Render the last contact before replacing its IDs.
			_overshoot += maxf(0.0,progress-_completed-count)
			phase = float(_completed+count)/_ticks
			break
		_completed += count
		stamp = s.stamp
		_cursor += 1
		_event_index = 0
		_played = 0
		if _cursor<_slices.size():
			_begin(_slices[_cursor])
	if phase >= 1.0:
		# A contact on the final tick must still have its own people,
		# positions and outfits in Space.present, even on a loadout edge.
		if animate and not candidates.is_empty():
			_defer_tail = true
			_rank()
		else:
			_settle_tail()
		_slices.clear()
		_frame_pairs.clear()
		_beat = null
		_travel = null
	elif not candidates.is_empty():
		_rank()
	if candidates.is_empty(): return candidates
	var shown := []
	for event in candidates:
		if animate and last_contact.get(event.a,-1)==event.id and last_contact.get(event.b,-1)==event.id:
			shown.append(event)
	folded += candidates.size()-shown.size()
	return shown
