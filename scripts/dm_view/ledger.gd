extends RefCounted

# A receipt for an already committed slice, not a second simulation. The receiver
# belongs to the foreground page, never to the career, a profile or the save.
# Only the connected server on the coordinator can get a receipt. Detached
# waves require no active player session; the native shortcut is NPC-only too.
const Trail = preload("res://scripts/dm_view/trail.gd")
const MAX_CONTACTS := 4096
const MAX_SLICES := 8
const EMPTY_FIELDS := {}
const SCORE_FIELDS := ["k","d","hs"]
static var _receiver: WeakRef
var _session: Dictionary
var _pending: Array = []
var _size := 0
var _next := 1
var _last_stamp := -1
var _skipped := 0
var _gap := false
var _voice_tick := -1
var _voice_event := 0

class Receipt:
	var roster: Array
	var codes: PackedInt32Array
	var path: Trail
	var stamp: int
	var minutes: int
	var first: int
	var observer_id: int
	var local_voice_index := -1
	var local_voice_streak := 0

func open(active: Dictionary) -> void:
	_session = active
	_receiver = weakref(self)

func close() -> void:
	if _receiver != null and _receiver.get_ref() == self:
		_receiver = null
	_session = {}
	_pending.clear()
	_size = 0

static func _pose_skill(value: Variant) -> float:
	if not (value is int or value is float) or not is_finite(float(value)): return 0.5
	# Preserve some contrast below 30 and above 90 instead of making every
	# beginner or every elite share the very same expression.
	var rating := clampf(float(value),0.0,100.0)
	if rating<30.0: return 0.06*rating/30.0
	if rating>90.0: return 0.94+0.06*(rating-90.0)/10.0
	return 0.06+0.88*(rating-30.0)/60.0

static func snapshot(rows: Array) -> Array:
	var roster: Array = []
	for row in rows:
		var entry := {"id":str(row["id"]), "name":str(row["name"]), "weapon":str(row["weapon"]),
			"style":str(row.get("style","BALANCED")), "elo":int(row.get("elo",-1)), "slot":int(row.get("slot",-1)), "pro":bool(row.get("pro",false)),
			"joined":int(row.get("joined_at",-1)), "k":int(row["k"]), "d":int(row["d"]), "hs":int(row["hs"])}
		# This slice's attribute blend for the chosen loadout and style.
		# Not success rate, total power, or a claim about a favourite item.
		if row.has("mechanics"): entry["affinity"] = _pose_skill(row["mechanics"])
		roster.append(entry)
	return roster

# Copy value-only pose controls from profiles normalized by _refresh_power
# in this same slice. No profile references, ELO proxies or extra ensure()
# calls: turning off the viewport cannot mutate development or combat.
static func gestures(receipt: Receipt, profiles: Dictionary) -> void:
	for row in receipt.roster:
		var profile: Dictionary = profiles.get(row.id,EMPTY_FIELDS)
		var data: Dictionary = profile.get("development",EMPTY_FIELDS)
		var attrs: Dictionary = data.get("attributes",EMPTY_FIELDS)
		if attrs.is_empty(): continue
		row["expression"] = Vector4(_pose_skill(attrs.get("aim")),_pose_skill(attrs.get("reaction")),
			_pose_skill(attrs.get("crosshair")),_pose_skill(attrs.get("spray")))
		if not attrs.has("aim") or not attrs.has("crosshair") or not attrs.has("reaction"): continue
		var precision := float(attrs.aim)*0.45+float(attrs.crosshair)*0.35+float(attrs.reaction)*0.2
		row["dexterity"] = clampf((precision-30.0)/60.0,0.0,1.0)
		row["footwork"] = clampf((float(attrs.get("movement",60))-30.0)/60.0,0.0,1.0)

static func reserve(active: Dictionary, rows: Array, stamp: int, minutes: int, path: Trail) -> Receipt:
	if _receiver == null: return null
	var receiver = _receiver.get_ref()
	if receiver == null or not is_same(active,receiver._session): return null
	var n := path.codes.size()
	if rows.size() > 32 or n > MAX_CONTACTS:
		receiver._discard(n)
		return null
	var receipt := Receipt.new()
	receipt.observer_id = receiver.get_instance_id()
	receipt.roster = snapshot(rows)
	receipt.stamp = stamp
	receipt.minutes = minutes
	receipt.path = path
	receipt.codes = path.codes
	return receipt

static func publish(active: Dictionary, receipt: Receipt, rows: Array) -> void:
	if _receiver == null: return
	var receiver = _receiver.get_ref()
	if receiver == null or not is_same(active,receiver._session) or receiver.get_instance_id() != receipt.observer_id:
		return
	if receipt.path.sequence <= receiver._last_stamp or receipt.path.first < receiver._next:
		# Even an empty slice advances the server stamp, not the ordinal.
		# Never replay its stale positions after the roster changed.
		return
	receiver._last_stamp = receipt.path.sequence
	# Bind the final packed buffer only after the kernel has filled its codes.
	receipt.codes = receipt.path.codes
	if _matches(receipt,rows,active):
		receiver._enqueue(receipt)
	else:
		receiver._discard(receipt.path.first-receiver._next+receipt.codes.size())

# Validate every participant, not just 'you'. On a missing/misordered slice we
# resync to the scoreboard, never infer an opponent or a headshot from totals.
static func _matches(receipt: Receipt, rows: Array, active: Dictionary) -> bool:
	var n := rows.size()
	if receipt.roster.size() != n: return false
	var path := receipt.path
	if path.frames.size()<2 or path.frames.size()>Trail.WINDOW+1 or path.profiles.size()!=n: return false
	if path.at.size()!=receipt.codes.size() or path.pairs.size()!=path.at.size(): return false
	if path.return_at.size()!=path.at.size(): return false
	for f: Trail.Frame in path.frames:
		if f.pose.size()!=n or f.states.size()!=n or f.attention.size()!=n: return false
	var tick := 0
	var claimed := 0
	for i in path.at.size():
		if path.at[i]<maxi(1,tick) or path.at[i]>=path.frames.size(): return false
		tick = path.at[i]
		var first := path.pairs[i]>>5
		var second := path.pairs[i]&31
		if first>=n or second>=n or first<0 or first==second: return false
		var mask := (1<<first)|(1<<second)
		if (mask&claimed)!=0: return false
		claimed |= mask
		var winner := receipt.codes[i]>>6
		var loser := (receipt.codes[i]>>1)&31
		if not ((first==winner and second==loser) or (first==loser and second==winner)): return false
	var change := PackedVector3Array()
	change.resize(n)
	change.fill(Vector3.ZERO)
	for code in receipt.codes:
		var a := code >> 6
		var b := (code >> 1) & 31
		if code < 0 or a >= n or b >= n or a == b: return false
		change[a] += Vector3(1,0,code & 1)
		change[b] += Vector3(0,1,0)
	var ids := {}
	for i in range(n):
		var before: Dictionary = receipt.roster[i]
		var after: Dictionary = rows[i]
		var who := str(after["id"])
		if who != before.id or ids.has(who) or int(after.get("joined_at",-1))!=before.joined: return false
		ids[who] = true
		for j in range(3):
			var key: String = SCORE_FIELDS[j]
			if int(before[key]) + int(change[i][j]) != int(after[key]): return false
			if who == "you" and int(active.get(key,-1)) != int(after[key]): return false
	return ids.has("you")

func _discard(n: int) -> void:
	_gap = true
	_skipped += _size + n
	_next += n
	_pending.clear()
	_size = 0

func _enqueue(receipt: Receipt) -> void:
	while _pending.size() >= MAX_SLICES or _size + receipt.codes.size() > MAX_CONTACTS:
		var older: Receipt = _pending.pop_front()
		_size -= older.codes.size()
		_skipped += older.codes.size()
		_gap = true
	# A reopened viewport cannot recreate facts from the previous screen.
	# Count the missing prefix, preserve the server ordinal, use the actual
	# totals in this receipt as the new baseline.
	if receipt.path.first>_next:
		_skipped += receipt.path.first-_next
		_gap = true
	receipt.first = receipt.path.first
	_next = receipt.first+receipt.codes.size()
	_size += receipt.codes.size()
	_pending.append(receipt)
	_voice_tick = receipt.path.sequence
	_voice_event = receipt.first + receipt.local_voice_index if receipt.local_voice_index>=0 else 0

func confirmed_through() -> int:
	return _next-1

# Only the accepted receipt for the actual end tick can authorize an outro.
func terminal_voice(elapsed_ticks: int) -> int:
	return _voice_event if _voice_tick==elapsed_ticks else 0

func read() -> Dictionary:
	var delivery := {"slices":_pending, "gap":_gap, "skipped":_skipped}
	_pending = []
	_size = 0
	_skipped = 0
	_gap = false
	return delivery
