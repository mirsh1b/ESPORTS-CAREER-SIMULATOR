extends RefCounted
const SimBatch = preload("res://scripts/simulation_batches.gd")

# Shared ranked policy: no human/NPC flag, no fabricated queue entrants.
const POLL_MINUTES := 3
const MAX_WAIT_MINUTES := 60
const INITIAL_BAND_MINUTES := 15
const WIDEN_MINUTES := 9

# Search stages depend only on elapsed game time, never on controller,
# frame rate, number of failed attempts or the size of the current pool.
static func stage_radius(bands: Array, waited: int) -> int:
	if bands.is_empty(): return -1
	return int(bands[mini(_stage(waited),bands.size()-1)])

static func _stage(waited: int) -> int:
	return 0 if waited<INITIAL_BAND_MINUTES else 1+floori(float(waited-INITIAL_BAND_MINUTES)/WIDEN_MINUTES)

# The dispatcher asks for a single band for every anchor/candidate pair.
# Use the same rule as ranges(), without building its full UI array here.
static func _band(base: int, night: bool, stage: int) -> int:
	if night:
		var first := maxi(2000,base+1000)
		if stage==0: return first
		return maxi(3500,first+1000) if stage==1 else 999999
	match stage:
		0: return base
		1: return maxi(400,base+300)
		2: return maxi(1000,base+700)
		3: return maxi(2000,base+1200)
		4: return maxi(3500,base+2000)
	return 999999

static func radius_at(elo: float, since: int, now: int) -> int:
	if now-since<POLL_MINUTES or now-since>=MAX_WAIT_MINUTES: return -1
	var hour := floori(float(posmod(since,1440))/60.0)
	return _band(base_radius(elo),hour>=22 or hour<8,_stage(now-since))

# Stable rotating tie-breaker, independent of Elo and whether the searcher
# is the human. Older searches always precede newer searches.
static func precedes(a_since: int, a_id: String, b_since: int, b_id: String, now: int) -> bool:
	if a_since!=b_since: return a_since<b_since
	var a_key := priority_key(a_id,now)
	var b_key := priority_key(b_id,now)
	return a_id<b_id if a_key==b_key else a_key<b_key

static func priority_key(id: String, now: int) -> int:
	var tick := floori(float(now)/15.0)
	return ("%d/%s" % [tick,id]).hash()

# Canonical candidate ordering, including ties. All ranked controllers use
# the same order before the shared seeded party/role selection.
static func order_candidates(candidates: Array, center: float) -> void:
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var da := absf(float(a["elo"])-center)
		var db := absf(float(b["elo"])-center)
		return str(a["id"])<str(b["id"]) if da==db else da<db)

static func base_radius(elo: float) -> int:
	return mini(2000, 100 + maxi(0, floori((elo - 1000.0) / 500.0)) * 250)

static func ranges(elo: float, hour: int) -> Array:
	var base := base_radius(elo)
	var night := hour>=22 or hour<8
	var bands: Array=[]
	for stage in range(3 if night else 6):
		bands.append(_band(base,night,stage))
	return bands

static func within(candidates: Array, center: float, radius: int) -> Array:
	return candidates.filter(func(p: Dictionary) -> bool: return absf(float(p["elo"])-center)<=float(radius))

# Compatibility helper for isolated callers. Production searches use radius_at;
# never fast-forward through bands to create a match.
static func first_viable(candidates: Array, center: float, hour: int, needed: int) -> Dictionary:
	if needed>candidates.size(): return {}
	var stages := ranges(center,hour)
	var first := float(stages[0])
	var pool: Array = []
	var distances := PackedFloat64Array()
	for person in candidates:
		var distance := absf(float(person["elo"])-center)
		distances.append(distance)
		if distance<=first: pool.append(person)
	if pool.size()>=needed: return {"radius":stages[0],"pool":pool}
	# Reuse the exact Elo distances if the search must widen. Rebuild in
	# original roster order: changing that order would change seeded picks.
	for stage in range(1,stages.size()):
		pool.clear()
		var radius := float(stages[stage])
		for i in range(distances.size()):
			if distances[i]<=radius: pool.append(candidates[i])
		if pool.size()>=needed: return {"radius":stages[stage],"pool":pool}
	return {}

static func _pick_from_indices(indices: Array, pool: Array, rng: RandomNumberGenerator, waiting: Callable) -> int:
	# Empty indices select the contiguous pool, formerly range(pool.size()).
	var contiguous := indices.is_empty()
	var last := (pool.size() if contiguous else indices.size())-1
	var pick := rng.randi_range(0,last)
	if not contiguous: pick=int(indices[pick])
	if waiting.is_valid():
		for sample in range(2):
			var other := rng.randi_range(0,last)
			if not contiguous: other=int(indices[other])
			if int(waiting.call(str(pool[other]["id"])))>int(waiting.call(str(pool[pick]["id"]))):
				pick = other
	return pick

# The caller owns a synchronous pick sequence. Once neither side contains
# rival targets, moving a row from the pool to the selection cannot add one.
# Do not assume this on older/malformed rows; they take the ordinary path.
static func has_no_rival_inputs(pool: Array,selected: Array) -> bool:
	for rows in [pool,selected]:
		for row in rows:
			if not row is Dictionary or not row.get("id") is String or row["id"].is_empty(): return false
			var targets: Variant=row.get("rival_targets")
			if targets!=null and (not targets is Array or not targets.is_empty()): return false
	return true

# A rare, soft preference: when a queued player has a declared rival in this
# same search, give the pair a better chance to enter one lobby. Availability,
# Elo radius, queue waiting and party commitments remain authoritative.
static func pick_index(pool: Array, rng: RandomNumberGenerator, waiting: Callable = Callable(), selected: Array = [], no_rival_inputs: bool=false) -> int:
	if no_rival_inputs: return _pick_from_indices([],pool,rng,waiting)
	var selected_ids := {}
	var selected_targets := {}
	for selected_person in selected:
		if not selected_person is Dictionary: continue
		var selected_id := str(selected_person.get("id",""))
		if not selected_id.is_empty(): selected_ids[selected_id]=true
		var selected_targets_raw: Variant=selected_person.get("rival_targets")
		if selected_targets_raw is Array:
			for target in selected_targets_raw: selected_targets[str(target)]=true
	var linked: Array=[]
	var has_pool_targets := false
	for i in range(pool.size()):
		var pool_person: Dictionary=pool[i]
		var matched := not selected_targets.is_empty() and selected_targets.has(str(pool_person.get("id","")))
		var pool_targets: Variant=pool_person.get("rival_targets")
		if pool_targets is Array and not pool_targets.is_empty():
			has_pool_targets=true
			for target in pool_targets:
				if selected_ids.has(str(target)): matched=true
		if matched: linked.append(i)
	if not linked.is_empty() and rng.randf()<0.82:
		return _pick_from_indices(linked,pool,rng,waiting)
	# No possible pair: avoid two more full scans on each pick. The branch
	# with no pair never consumed a random draw in the original algorithm.
	if linked.is_empty() and has_pool_targets:
		var indices_by_id := {}
		for i in range(pool.size()): indices_by_id[str(pool[i].get("id",""))]=i
		var pair_members: Array=[]
		var pair_seen := {}
		for i in range(pool.size()):
			var pair_targets: Variant=pool[i].get("rival_targets")
			if not pair_targets is Array: continue
			for target in pair_targets:
				var other := int(indices_by_id.get(str(target),-1))
				if other<0 or other==i: continue
				if not pair_seen.has(i): pair_seen[i]=true; pair_members.append(i)
				if not pair_seen.has(other): pair_seen[other]=true; pair_members.append(other)
		if not pair_members.is_empty() and rng.randf()<0.55:
			return _pick_from_indices(pair_members,pool,rng,waiting)
	return _pick_from_indices([],pool,rng,waiting)

static func _average(players: Array) -> float:
	var total := 0.0
	for p in players: total += float(p["elo"])
	return total/float(maxi(1,players.size()))

static func _coverage(team: Array) -> int:
	var seen := {}
	for p in team: seen[str(p.get("preferred_role","ENTRY"))] = true
	return seen.size()

# Preserve the existing manual search cost and random spread, for every anchor.
# Fixed allies and enemies represent actual accepted parties, not an advantage
# granted to a particular identity. The remaining candidates are interchangeable.
static func partition(fixed_allies: Array, fixed_enemies: Array, picked: Array, rng: RandomNumberGenerator, wide: bool, role_weight: float = 22.0) -> Array:
	if fixed_allies.size()>5 or fixed_enemies.size()>5 or fixed_allies.size()+fixed_enemies.size()+picked.size()!=10:
		return []
	# A lobby has only ten positions. Resolve ratings and role names once,
	# then score exactly the same ordered random partitions using indices.
	var players: Array = fixed_allies + picked + fixed_enemies
	var ratings := PackedFloat64Array()
	var roles := PackedInt32Array()
	var role_bits := {}
	var player_indices := {}
	for i in range(players.size()):
		var p: Dictionary=players[i]
		ratings.append(float(p["elo"]))
		var role := str(p.get("preferred_role","ENTRY"))
		if not role_bits.has(role): role_bits[role] = 1 << role_bits.size()
		roles.append(int(role_bits[role]))
		player_indices[str(p.get("id",""))]=i
	var rival_pairs: Array=[]
	var rival_pairs_seen := {}
	for i in range(players.size()):
		var targets: Variant=players[i].get("rival_targets")
		if not targets is Array: continue
		for target in targets:
			var other := int(player_indices.get(str(target),-1))
			if other<0 or other==i: continue
			var low := mini(i,other)
			var high := maxi(i,other)
			var key := "%d:%d"%[low,high]
			if not rival_pairs_seen.has(key):
				rival_pairs_seen[key]=true
				rival_pairs.append(Vector2i(low,high))
	var allies := range(fixed_allies.size())
	var pool := range(fixed_allies.size(),fixed_allies.size()+picked.size())
	var enemies := range(fixed_allies.size()+picked.size(),10)
	var best_a: Array = []
	var best_b: Array = []
	var best_cost := INF
	var target_gap := rng.randf_range(-240.0,240.0) if wide else rng.randf_range(-95.0,95.0)
	if SimBatch.enabled:
		var order:=SimBatch.partition(ratings,roles,rival_pairs,allies.size(),enemies.size(),target_gap,role_weight,rng)
		if order.size()==10:
			var first: Array=[]
			var second: Array=[]
			for i in 5:
				first.append(players[int(order[i])])
				second.append(players[int(order[i+5])])
			return [first,second]
	# The fixed allies are the exact prefix of each team A. Fold just that
	# prefix once, preserving floating-point addition order on both sides.
	var prefix_rating:=0.0
	var prefix_roles:=0
	var prefix_coverage:=0
	for i in allies:
		prefix_rating+=ratings[i]
		var bit:=roles[i]
		if (prefix_roles & bit)==0:
			prefix_coverage+=1
			prefix_roles|=bit
	# Alternate two scratch arrays with the incumbent pair. Never mutate
	# the best partition and never omit a draw, including all-fixed teams.
	var remaining: Array=[]
	var a: Array=[]
	for attempt in range(36):
		remaining.assign(pool)
		a.assign(allies)
		var total_a:=prefix_rating
		var mask_a:=prefix_roles
		var coverage_a:=prefix_coverage
		while a.size()<5:
			var index:=int(remaining.pop_at(rng.randi_range(0,remaining.size()-1)))
			a.append(index)
			total_a+=ratings[index]
			var bit:=roles[index]
			if (mask_a & bit)==0:
				coverage_a+=1
				mask_a|=bit
		remaining.append_array(enemies)
		var total_b:=0.0
		var mask_b:=0
		var coverage_b:=0
		for i in remaining:
			total_b += ratings[i]
			var bit := roles[i]
			if (mask_b & bit)==0:
				coverage_b += 1
				mask_b |= bit
		# Retain the original rating/role score; only explicit rival pairs
		# receive a modest preference to land on opposing teams.
		var rivalry_bonus := 0.0
		if not rival_pairs.is_empty():
			# A and B partition the same ten positions, including fixed parties.
			var side_a := 0
			for i in a: side_a |= 1 << int(i)
			for pair in rival_pairs:
				if ((side_a >> int(pair.x)) & 1)!=((side_a >> int(pair.y)) & 1):
					rivalry_bonus+=180.0
		var cost := absf(total_a/5.0-total_b/5.0-target_gap)+role_weight*float(10-coverage_a-coverage_b)-rivalry_bonus
		if cost<best_cost:
			best_cost = cost
			var swap_a:=best_a
			var swap_b:=best_b
			best_a=a
			best_b=remaining
			a=swap_a
			remaining=swap_b
	return [best_a.map(func(i): return players[i]),best_b.map(func(i): return players[i])]
