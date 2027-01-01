extends RefCounted

const Data = preload("res://scripts/game_data.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Schedule = preload("res://scripts/pro_cup_schedule.gd")
const TIERS := ["T3","T2","T1"]

# Legacy 16-edition form compares clubs with three completed draws.
# Keep the old cup-form route for teams behind on lifetime world points.
const ROUNDS := 16
const PLACES := 2

# Index 0 is T3 ↔ T2, index 1 is T2 ↔ T1. Different entry/exit bands
# protect incumbents and prevent bouncing around the same rank line.
const UP_MAX := [24,12]
const DOWN_AFTER := [32,18]
const TOP_PATH := 9
const TOP_GAP := 8
const MIN_CUPS := 2
const MIN_SERIES := 4
const REVERSE_LOCK := 3
const REVIEW_VERSION := 1
const PLAYOFF_FORM_ROUNDS := 4

static func cup_points(event: Dictionary,tag: String) -> int:
	if tag==event.champion: return 100
	if tag==event.runner_up: return 60
	if Schedule.is_playoff(event): return 12 if tag in Schedule.semifinal_losers(event) else 0
	return 25

static func _form_row() -> Dictionary:
	return {"cups":0,"points":0,"wins":0,"maps":0,"rounds":0}

# Old archives store every settled series. Use actual non-forfeit
# completed series as evidence, not the points merely awarded for entry.
# To score the live edition, also verify its original seeded entrants.
static func _collect(events: Variant,edition: int,known: Dictionary,slots: Dictionary = {}) -> Dictionary:
	if not events is Array or events.size()!=TIERS.size(): return {}
	if events[0] is Dictionary and Schedule.Circuit.active(events[0]): return _collect_circuit(events,edition,known)
	if events[0] is Dictionary and Schedule.is_playoff(events[0]): return _collect_playoffs(events,edition,known,slots)
	var seen := {}
	var board := {}
	var played := {}
	var start_day: Variant = null
	for raw in events:
		if not raw is Dictionary: return {}
		var event: Dictionary = raw
		var tier := str(event.get("tier",""))
		var start: Variant = event.get("start")
		if tier not in TIERS or seen.has(tier) or int(event.get("edition",-1))!=edition: return {}
		if not bool(event.get("finished",false)) or bool(event.get("recovery_blocked",false)): return {}
		if not (start is int or start is float) or (start_day!=null and int(start)!=int(start_day)): return {}
		start_day = start
		seen[tier] = true
		var teams: Variant = event.get("teams")
		var matches: Variant = event.get("matches")
		if not teams is Array or teams.size()!=3 or not matches is Array or matches.size()!=4: return {}
		if not slots.is_empty() and teams!=Activity.entrants(slots[tier],edition): return {}
		if not event.has_all(["champion","runner_up"]): return {}
		var champion := str(event.champion)
		var runner := str(event.runner_up)
		if champion.is_empty():
			if not runner.is_empty(): return {}
		elif champion not in teams or runner not in teams or runner==champion: return {}
		for tag in teams:
			if not tag is String or not known.has(tag) or board.has(tag): return {}
			var row := _form_row()
			row.cups = 1
			row.points = cup_points(event,tag)
			board[tag] = row
		var groups := {}
		var final_count := 0
		for series in matches:
			if not series is Dictionary or bool(series.get("settlement_rejected",false)): return {}
			if not series.has_all(["a","b","a_maps","b_maps","winner","round_diff"]): return {}
			var a := str(series.a)
			var b := str(series.b)
			var winner := str(series.winner)
			if a==b or a not in teams or b not in teams or (winner!="" and winner!=a and winner!=b): return {}
			if bool(series.get("final",false)):
				final_count += 1
				if winner!=champion or (winner!="" and runner!=(b if winner==a else a)): return {}
			else:
				var pair := [a,b] if a<b else [b,a]
				if groups.has(pair): return {}
				groups[pair] = true
			var a_maps := int(series.a_maps)
			var b_maps := int(series.b_maps)
			if a_maps<0 or b_maps<0: return {}
			var maps: Variant = series.get("maps")
			var real: bool = (not bool(series.get("forfeit",false)) and maps is Array and not maps.is_empty()
				and maps.size()==a_maps+b_maps and a_maps!=b_maps and winner==(a if a_maps>b_maps else b))
			for tag: String in [a,b]:
				var row: Dictionary = board[tag]
				var side := 1 if tag==a else -1
				row.wins = int(row.wins)+int(tag==winner)
				row.maps = int(row.maps)+side*(a_maps-b_maps)
				row.rounds = int(row.rounds)+side*int(series.round_diff)
				if real: played[tag] = int(played.get(tag,0))+1
		if groups.size()!=3 or final_count!=1: return {}
	return {"form":board,"played":played}

static func _playoff_row() -> Dictionary:
	var row := _form_row()
	row.qualifiers = 0
	row.qualifier_wins = 0
	row.sport_titles = 0
	return row

# Three tiers share a closing checkpoint, not a calendar date. Compare
# this block's receipts, actual series and immutable seeded positions.
static func _collect_playoffs(events: Array,edition: int,known: Dictionary,slots: Dictionary) -> Dictionary:
	var first := int(events[0].get("calendar_cycle",0))
	if first<=0: return {}
	var seen_tiers := {}
	var admitted := {}
	var board := {}
	var played := {}
	var map_ids := {}
	var blocked := {}
	for event in events:
		if not event is Dictionary or not Schedule.is_playoff(event) or not bool(event.get("finished",false)): return {}
		var tier := str(event.get("tier",""))
		var canonical_days := Schedule.days_for(first,tier)
		if canonical_days.is_empty() or seen_tiers.has(tier) or int(event.get("edition",-1))!=edition: return {}
		if int(event.get("calendar_cycle",0))!=first or int(event.get("qualifier_day",0))!=first-1 or str(event.get("id",""))!=Schedule.event_id(first,tier): return {}
		if int(event.get("start",0))!=int(canonical_days[0]): return {}
		seen_tiers[tier] = true
		if str(event.get("status",""))=="CANCELLED":
			blocked[tier] = true
			continue
		if str(event.get("status",""))!="COMPLETE" or bool(event.get("recovery_blocked",false)): return {}
		var days: Variant = event.get("days")
		if not days is Array or days.size()!=3: return {}
		# Delays may only extend each published interval. Earlier draws
		# always reserved the rest day between the semi and final.
		var gap:=int(canonical_days[1])-int(canonical_days[0]) if event.has("start_minutes") else 1
		if int(days[0])<int(canonical_days[0]) or int(days[1])<int(days[0])+gap or int(days[2])<int(days[1])+3-gap: return {}
		if int(event.get("end",0))!=int(days[2]): return {}
		var qualifiers: Variant = event.get("qualifiers")
		var matches: Variant = event.get("matches")
		if not qualifiers is Array or qualifiers.size()!=8 or not matches is Array or matches.size()!=7: return {}
		var winners: Array = []
		var participants := {}
		for q in qualifiers:
			if not q is Dictionary or not q.has_all(["id","day","a","b","winner","status","map_id"]): return {}
			var a := str(q.a)
			var b := str(q.b)
			var winner := str(q.winner)
			var map_id := int(q.map_id)
			if a>=b or not known.has(a) or not known.has(b) or admitted.has(a) or admitted.has(b): return {}
			if not slots.is_empty() and (a not in slots[tier] or b not in slots[tier]): return {}
			if q.id!="%s/qualifier/%s/%s" % [event.id,a,b] or int(q.day)!=first-1 or winner not in [a,b]: return {}
			var real: bool = q.status=="PLAYED" and map_id>0
			if not real and (q.status!="WALKOVER" or map_id!=0): return {}
			if real:
				if map_ids.has(map_id): return {}
				map_ids[map_id] = true
			for tag: String in [a,b]:
				participants[tag] = true
				admitted[tag] = true
				var row := _playoff_row()
				if real:
					row.qualifiers = 1
					row.qualifier_wins = int(tag==winner)
					played[tag] = 1
				board[tag] = row
			winners.append(winner)
		winners = Schedule.seeded_field(event,winners,participants)
		if winners.size()!=8 or event.get("teams")!=winners or str(event.get("champion","")) not in winners or (str(event.get("runner_up","")) not in winners and event.get("runner_up")!=""): return {}
		if str(event.champion)==str(event.runner_up): return {}
		for tag in winners:
			board[tag].cups = 1
			board[tag].points = cup_points(event,tag)
		var frames := {}
		for slot in Schedule.bracket(event): frames[slot.id] = slot
		var seen := {}
		for m in matches:
			if not m is Dictionary or not m.has_all(["id","stage","slot","day","a","b","a_maps","b_maps","winner","round_diff","maps"]) or not m.maps is Array: return {}
			var id := str(m.id)
			if not frames.has(id) or seen.has(id): return {}
			seen[id] = true
			var slot: Dictionary = frames[id]
			var a := str(m.a)
			var b := str(m.b)
			var winner := str(m.winner)
			var target := 2 if slot.stage=="FINAL" else 1
			var a_maps := int(m.a_maps)
			var b_maps := int(m.b_maps)
			if m.get("bye",false):
				if not Schedule.Circuit.Outcomes.valid_bye(m,slot): return {}
			elif a==b or a not in winners or b not in winners or (winner not in [a,b] and not Schedule.Circuit.Outcomes.double_forfeit(m)): return {}
			if not ((a==slot.a and b==slot.b) or (a==slot.b and b==slot.a)): return {}
			if m.stage!=slot.stage or int(m.slot)!=int(slot.slot) or int(m.day)!=int(slot.day) or bool(m.get("final",false))!=(target==2): return {}
			if a_maps<0 or b_maps<0 or mini(a_maps,b_maps)>=target or maxi(a_maps,b_maps)>target or m.maps.size()!=a_maps+b_maps: return {}
			var real := not bool(m.get("forfeit",false))
			if real and (maxi(a_maps,b_maps)!=target or winner!=(a if a_maps>b_maps else b)): return {}
			for map in m.maps:
				if not map is Dictionary or int(map.get("map_id",0))<=0 or map_ids.has(int(map.map_id)): return {}
				map_ids[int(map.map_id)] = true
			if target==2:
				if winner!=event.champion or str(event.runner_up)!=(b if winner==a else a): return {}
				if real: board[winner].sport_titles = 1
			if not real: continue
			for tag: String in [a,b]:
				var row: Dictionary = board[tag]
				var sign := 1 if tag==a else -1
				row.wins = int(row.wins)+int(tag==winner)
				row.maps = int(row.maps)+sign*(a_maps-b_maps)
				row.rounds = int(row.rounds)+sign*int(m.round_diff)
				played[tag] = int(played.get(tag,0))+1
	if board.is_empty(): return {}
	return {"form":board,"played":played,"format":Schedule.FORMAT,"blocked_tiers":blocked}

static func _collect_circuit(events:Array,edition:int,known:Dictionary)->Dictionary:
	var board:={}
	var played:={}
	var seen:={}
	var map_ids:={}
	var blocked:={}
	var transfers:={}
	var feeds:={}
	var entrants:={}
	var first:=int(events[0].get("calendar_cycle",0))
	for e in events:
		if not e is Dictionary or not Schedule.Circuit.active(e) or int(e.get("edition",0))!=edition: return {}
		if e.get("tier") not in TIERS or seen.has(e.tier) or int(e.get("calendar_cycle",0))!=first: return {}
		seen[e.tier]=true
		if e.get("status")=="CANCELLED" and e.get("finished",false):
			blocked[e.tier]=true
			continue
		if not Schedule.Circuit.valid(e,map_ids): return {}
		for tag in e.direct:
			if not known.has(tag) or entrants.has(tag): return {}
			entrants[tag]=true
		for q in e.qualifiers:
			for tag in [q.a,q.b]:
				if not known.has(tag) or entrants.has(tag): return {}
				entrants[tag]=true
			transfers[q.id]={"tier":e.tier,"loser":q.b if q.winner==q.a else q.a}
		for id in e.feeds:
			if feeds.has(id): return {}
			feeds[id]={"tier":e.tier,"tag":e.lower_seeds[id]}
		for tag in e.teams:
			if not known.has(tag) or board.has(tag): return {}
			var row:=_playoff_row()
			row.cups=1
			row.points=cup_points(e,tag)
			board[tag]=row
		for m in e.matches:
			if m.get("forfeit",false): continue
			for tag in [m.a,m.b]:
				var row:Dictionary=board[tag]
				var sign:=1 if tag==m.a else -1
				row.qualifiers=1
				if m.winner==tag:
					row.wins+=1
					if m.stage=="OPEN": row.qualifier_wins=1
					if m.final: row.sport_titles=1
				row.maps+=sign*int(m.a_maps-m.b_maps)
				row.rounds+=sign*int(m.round_diff)
				# Four series already meet the existing evidence threshold.
				played[tag]=mini(4,int(played.get(tag,0))+1)
	if blocked.is_empty():
		if entrants.size()!=known.size() or feeds.size()!=4 or board.size()!=48: return {}
		for id in feeds:
			if not transfers.has(id) or transfers[id].loser!=feeds[id].tag: return {}
			if Schedule.Circuit.TIERS.find(feeds[id].tier)!=Schedule.Circuit.TIERS.find(transfers[id].tier)+1: return {}
	return {"form":board,"played":played,"format":Schedule.Circuit.FORMAT,"blocked_tiers":blocked}

static func _archive_evidence(s: Dictionary,edition: int,known: Dictionary) -> Array:
	var by_edition := {}
	for event in s.get("archive",[]):
		if not event is Dictionary: continue
		var n := int(event.get("edition",0))
		if n>=edition or n<=maxi(0,edition-ROUNDS): continue
		if not by_edition.has(n): by_edition[n]=[]
		by_edition[n].append(event)
	var result: Array = []
	# A gap or replayed division ends the trusted contiguous window.
	for n in range(edition-1,maxi(0,edition-ROUNDS),-1):
		var sample := _collect(by_edition.get(n,[]),n,known)
		if sample.is_empty(): break
		result.push_front({"edition":n,"played":sample.played})
	return result

static func _evidence(recent: Array,edition: int,known: Dictionary) -> Dictionary:
	var proof := {}
	var expected := edition
	for i in range(recent.size()-1,-1,-1):
		var sample: Variant = recent[i]
		if not sample is Dictionary or int(sample.get("edition",0))!=expected: break
		var played: Variant = sample.get("played")
		if not played is Dictionary: break
		for tag in played:
			var count := int(played[tag])
			# A finalist in PLAYOFF_8 can have a qualifier plus three
			# knockout series. Count at most one appearance per checkpoint.
			if not known.has(tag) or count<1 or count>4: continue
			var row: Dictionary = proof.get(tag,{"cups":0,"series":0})
			row.cups = int(row.cups)+1
			row.series = int(row.series)+count
			proof[tag] = row
		expected -= 1
	return proof

static func _mature(proof: Dictionary,tag: String) -> bool:
	var row: Dictionary = proof.get(tag,{})
	return int(row.get("cups",0))>=MIN_CUPS and int(row.get("series",0))>=MIN_SERIES

# Use the same ordered table as the HLTV directory. A lightweight snapshot
# keeps the two latest checkpoints self-contained, no live roster or archives.
static func _ranks(rows: Variant,known: Dictionary) -> Dictionary:
	if not rows is Array or rows.size()!=known.size(): return {}
	var ranked := {}
	for i in rows.size():
		var row: Variant = rows[i]
		if not row is Dictionary or not row.has_all(["tag","rank","points","titles"]): return {}
		var tag := str(row.tag)
		if ranked.has(tag) or not known.has(tag) or int(row.rank)!=i+1: return {}
		ranked[tag] = {"rank":i+1,"points":int(row.points),"titles":int(row.titles)}
	return ranked

# A converted old save may retain a partial or stale review. Never
# interpret a missing/duplicated slot as evidence for one specific club.
static func _valid_saved_ranks(table: Variant,known: Dictionary) -> bool:
	if not table is Dictionary or table.size()!=known.size(): return false
	var seen := {}
	for tag in table:
		if not known.has(tag): return false
		var row: Variant = table[tag]
		if not row is Dictionary or not row.has_all(["rank","points","titles"]): return false
		for field in ["rank","points","titles"]:
			var n: Variant = row[field]
			if not (n is int or n is float) or not is_finite(float(n)) or int(n)<0 or float(n)!=floorf(float(n)): return false
		var rank := int(row.rank)
		if rank<1 or rank>known.size() or seen.has(rank): return false
		seen[rank] = true
	return true

static func _rank(table: Dictionary,tag: String) -> int:
	var row: Dictionary = table.get(tag,{})
	return int(row.get("rank",0))

static func _better(table: Dictionary,up: String,down: String) -> bool:
	var a: Dictionary = table.get(up,{})
	var b: Dictionary = table.get(down,{})
	if a.is_empty() or b.is_empty() or int(a.points)<=0: return false
	# No exchange just because roster strength or ID broke a sporting tie.
	return int(a.points)>int(b.points) or (int(a.points)==int(b.points) and int(a.titles)>int(b.titles))

static func _top_nine(before: Dictionary,after: Dictionary,tag: String) -> bool:
	return _rank(before,tag) in range(1,TOP_PATH+1) and _rank(after,tag) in range(1,TOP_PATH+1)

static func _rank_pair(before: Dictionary,after: Dictionary,up: String,down: String,boundary: int) -> bool:
	if not _better(before,up,down) or not _better(after,up,down): return false
	var a := _rank(before,up)
	var b := _rank(after,up)
	var x := _rank(before,down)
	var y := _rank(after,down)
	if a<1 or b<1: return false
	if maxi(a,b)<=int(UP_MAX[boundary]) and mini(x,y)>int(DOWN_AFTER[boundary]): return true
	# A sustained top-nine club can still progress in a crowded upper
	# division, but only with a clear advantage at both checkpoints.
	return _top_nine(before,after,up) and mini(x-a,y-b)>=TOP_GAP

static func _available(tag: String,direction: int,edition: int,history: Dictionary,busy: Dictionary,moved: Dictionary) -> bool:
	if busy.has(tag) or moved.has(tag): return false
	var last: Variant = history.get(tag,{})
	if not last is Dictionary or int(last.get("direction",0))!=-direction: return true
	return edition-int(last.get("edition",0))>=REVERSE_LOCK

static func _swap(slots: Dictionary,lower: String,upper: String,up: String,down: String,moved: Dictionary) -> void:
	var from_slot: int = slots[lower].find(up)
	var to_slot: int = slots[upper].find(down)
	if from_slot<0 or to_slot<0 or moved.has(up) or moved.has(down): return
	slots[lower][from_slot] = down
	slots[upper][to_slot] = up
	moved[up] = lower
	moved[down] = upper

static func _fast_moves(slots: Dictionary,before: Dictionary,after: Dictionary,proof: Dictionary,edition: int,history: Dictionary,busy: Dictionary) -> Dictionary:
	var moved := {}
	if before.is_empty() or after.is_empty(): return moved
	# Freeze rosters for both comparisons before replacing a single slot.
	var orders := slots.duplicate(true)
	for i in range(TIERS.size()-2,-1,-1):
		var lower: String = TIERS[i]
		var upper: String = TIERS[i+1]
		var leaders: Array = orders[lower]
		var trailing: Array = orders[upper]
		leaders.sort_custom(func(a: String,b: String) -> bool: return _rank(after,a)<_rank(after,b))
		trailing.sort_custom(func(a: String,b: String) -> bool: return _rank(after,a)>_rank(after,b))
		var found := false
		for up: String in leaders:
			if not _mature(proof,up) or not _available(up,1,edition,history,busy,moved): continue
			for down: String in trailing:
				if not _mature(proof,down) or not _available(down,-1,edition,history,busy,moved): continue
				if not _rank_pair(before,after,up,down,i): continue
				_swap(slots,lower,upper,up,down,moved)
				found = true
				break
			if found: break
	return moved

static func _cycle_moves(c: Dictionary,slots: Dictionary,board: Dictionary,before: Dictionary,after: Dictionary,proof: Dictionary,edition: int,history: Dictionary,busy: Dictionary) -> Dictionary:
	var orders := {}
	var draw_key := [str(c.get("world_seed",0)),edition]
	for tier in TIERS:
		var ranked: Array = slots[tier].duplicate()
		if ranked.size()>ROUNDS:
			# Legacy three-team cups rotate over 17 clubs in T2. Only
			# compare clubs with a full three-draw sample.
			ranked=ranked.filter(func(tag):return int(board.get(tag,{}).get("cups",0))==3)
			if ranked.size()<14: return {}
		var wins := 0
		for tag in ranked:
			var row: Variant = board.get(tag,{})
			if not row is Dictionary or int(row.get("cups",0))!=3: return {}
			wins += int(row.wins)
		if wins==0: return {}
		ranked.sort_custom(func(a: String,b: String) -> bool:
			for key in ["points","wins","maps","rounds"]:
				if board[a][key]!=board[b][key]: return int(board[a][key])>int(board[b][key])
			# Preserve the old deterministic sporting tiebreak, no RNG draw.
			var x := hash([draw_key,a])
			var y := hash([draw_key,b])
			return x<y if x!=y else a<b)
		orders[tier] = ranked
	var moved := {}
	for i in range(TIERS.size()-1):
		var lower: String = TIERS[i]
		var upper: String = TIERS[i+1]
		for j in PLACES:
			var up: String = orders[lower][j]
			var down: String = orders[upper][-1-j]
			if not _available(up,1,edition,history,busy,moved) or not _available(down,-1,edition,history,busy,moved): continue
			if not _mature(proof,up) or not _mature(proof,down) or _top_nine(before,after,down): continue
			_swap(slots,lower,upper,up,down,moved)
	return moved

# Four staggered blocks give every current club four qualifying
# opportunities. Multiple actual championships can drive movement even
# before lifetime HLTV points catch up. Sporting ties are not broken by IDs.
static func _form_compare(a: Dictionary,b: Dictionary) -> int:
	for key in ["sport_titles","qualifier_wins","points","wins","maps","rounds"]:
		var x := int(a.get(key,0))
		var y := int(b.get(key,0))
		if x!=y: return 1 if x>y else -1
	return 0

static func _playoff_form_moves(slots: Dictionary,board: Dictionary,before: Dictionary,after: Dictionary,proof: Dictionary,edition: int,history: Dictionary,busy: Dictionary) -> Dictionary:
	var orders := {}
	for tier in TIERS:
		var tags: Array = slots[tier].filter(func(tag):return int(board.get(tag,{}).get("qualifiers",0))>=3)
		if tags.size()<12: return {}
		tags.sort_custom(func(a,b):return _form_compare(board[a],board[b])>0)
		orders[tier] = tags
	var moved := {}
	for i in range(TIERS.size()-2,-1,-1):
		var lower: String = TIERS[i]
		var upper: String = TIERS[i+1]
		var up: String = orders[lower][0]
		var down: String = orders[upper][-1]
		if _form_compare(board[up],board[orders[lower][1]])<=0 or _form_compare(board[orders[upper][-2]],board[down])<=0: continue
		var a: Dictionary = board[up]
		var b: Dictionary = board[down]
		if int(a.sport_titles)<2 or int(b.sport_titles)>0 or int(b.qualifier_wins)>1: continue
		if not _mature(proof,up) or not _mature(proof,down) or _top_nine(before,after,down): continue
		if not _available(up,1,edition,history,busy,moved) or not _available(down,-1,edition,history,busy,moved): continue
		_swap(slots,lower,upper,up,down,moved)
	return moved

# Only a complete, uniquely numbered world table can replace the old slots.
# Keep fixture rotation stable when two clubs trade places within a tier.
static func apply_ranking(c: Dictionary,s: Dictionary,rows: Array) -> void:
	var known:={}
	for tag in Data.club_tags(): known[tag]=true
	var ranks:=_ranks(rows,known)
	if ranks.is_empty(): return
	var previous:=Data.tier_cycle(c)
	var tiers:={}
	var slots:={"T1":[],"T2":[],"T3":[]}
	var moved:={}
	for tag in known:
		var tier:=Data.tier_for_rank(int(ranks[tag].rank))
		tiers[tag]=tier
		slots[tier].append(tag)
		var old:=Data.current_tier(c,tag) if previous.has("tiers") else ""
		if old in TIERS and old!=tier: moved[tag]=old
	if previous.get("ranked",false) and previous.get("tiers")==tiers and previous.get("slots")==slots:
		return
	s[Data.TIER_CYCLE_KEY]={"ranked":true,"tiers":tiers,"slots":slots,"moved":moved}
	_apply_current_tiers(c,tiers)

# Legacy cup-cycle policy for historical draws with 16/17/16 slots.
# One review only after the whole edition settles. Nothing on load, on UI
# reads, mid-cup, or on observing a partially recovered or repeated edition.
static func settle(c: Dictionary,s: Dictionary,world_table: Callable = Callable(),points_policy: int = 1) -> void:
	var edition := int(s.get("edition",0))
	var saved := Data.tier_cycle(c)
	var previous := int(saved.get("last_edition",0))
	if edition<1 or edition<=previous: return
	var events: Variant = s.get("events")
	if not events is Array or events.size()!=TIERS.size(): return
	for event in events:
		if not event is Dictionary or not bool(event.get("finished",false)): return
	var slots := {}
	var known := {}
	for division in Data.scene_rosters(c):
		var pool: Array = []
		for team in division.teams:
			var tag := str(team.tag)
			if known.has(tag): return
			known[tag] = true
			pool.append(tag)
		if pool.size()!=ROUNDS+int(division.tier=="T2"): return
		slots[str(division.tier)] = pool
	if slots.size()!=TIERS.size(): return
	if saved.has("slots"):
		for tier in TIERS:
			if Data.division_slots(c,tier,[])!=slots[tier]: return
	var sample := _collect(events,edition,known,slots)
	if sample.is_empty(): return

	var cycle := saved.duplicate(true)
	var consecutive := previous+1==edition
	var style := str(sample.get("format","LEGACY"))
	var matching_form := consecutive and str(cycle.get("form_style","LEGACY"))==style
	var clean_block: bool = sample.get("blocked_tiers",{}).is_empty()
	var board: Dictionary = cycle.get("board",{}) if matching_form and clean_block and cycle.get("board") is Dictionary else {}
	var played := int(cycle.get("played",0)) if matching_form and clean_block else 0
	var form_rounds := PLAYOFF_FORM_ROUNDS if style in [Schedule.FORMAT,Schedule.Circuit.FORMAT] else ROUNDS
	if played<0 or played>=form_rounds:
		played = 0
		board = {}
	for tag in sample.form:
		var result: Dictionary = sample.form[tag]
		var row: Variant = board.get(tag,{})
		if not row is Dictionary: row = {}
		for key in result: row[key]=int(row.get(key,0))+int(result[key])
		board[tag] = row

	var review: Dictionary = cycle.get("rank_review",{}) if cycle.get("rank_review") is Dictionary else {}
	var has_review := int(review.get("version",0))==REVIEW_VERSION
	var recent: Array = []
	var before: Dictionary = {}
	var changed_policy := false
	if has_review and consecutive and int(review.get("edition",0))==previous:
		var tail: Variant = review.get("recent")
		if tail is Array: recent = tail.slice(maxi(0,tail.size()-(ROUNDS-1)))
		var stored: Variant = review.get("points_policy",1)
		changed_policy = not ((stored is int or stored is float) and float(stored)==float(points_policy))
		if not changed_policy and _valid_saved_ranks(review.get("ranks"),known): before = review.ranks
	elif not has_review:
		# Bootstrap only playing evidence. The archived tables do not
		# contain historical world ranks, so never synthesize a streak.
		recent = _archive_evidence(s,edition,known)
	recent.append({"edition":edition,"played":sample.played})
	var proof := _evidence(recent,edition,known)
	var after := _ranks(world_table.call(),known) if world_table.is_valid() else {}
	var changes := {}
	if has_review and review.get("changes") is Dictionary:
		for tag in review.changes:
			var movement: Variant = review.changes[tag]
			if not known.has(tag) or not movement is Dictionary: continue
			var stamp := int(movement.get("edition",0))
			var direction := int(movement.get("direction",0))
			if stamp>=1 and stamp<=previous and direction in [-1,1]:
				changes[tag] = {"edition":stamp,"direction":direction}
	if not has_review:
		var last: Variant = cycle.get("moved",{})
		if last is Dictionary:
			var old_tiers: Variant = cycle.get("tiers",{})
			if old_tiers is Dictionary:
				for tag in last:
					var was := TIERS.find(last[tag])
					var now := TIERS.find(old_tiers.get(tag,""))
					var stamp := int(cycle.get("moved_edition",0))
					if known.has(tag) and was>=0 and now>=0 and absi(now-was)==1 and stamp>=1 and stamp<=previous:
						changes[tag] = {"direction":now-was,"edition":stamp}
	var busy := {}
	for job in s.get("pending_series",[]):
		if not job is Dictionary: continue
		for key in ["a","b"]: busy[str(job.get(key,""))] = true

	for tier in sample.get("blocked_tiers",{}):
		for tag in slots[tier]: busy[tag] = true
	var moved := _fast_moves(slots,before,after,proof,edition,changes,busy)
	var complete_cycle := played+1>=form_rounds
	# Never apply both rules at one checkpoint. A changed slot invalidates
	# the equal-access cycle but not the independent real playing evidence.
	if moved.is_empty() and complete_cycle and clean_block and (not world_table.is_valid() or not after.is_empty()):
		# Do not count the old points as one of two equal-policy ranks.
		# Still protect current world top-nine clubs from a first-review drop.
		var protection := after if changed_policy else before
		if style in [Schedule.FORMAT,Schedule.Circuit.FORMAT]:
			moved = _playoff_form_moves(slots,board,protection,after,proof,edition,changes,busy)
		else:
			moved = _cycle_moves(c,slots,board,protection,after,proof,edition,changes,busy)
	cycle.last_edition = edition
	cycle.form_style = style
	cycle.played = 0 if complete_cycle or not clean_block or not moved.is_empty() else played+1
	cycle.board = {} if complete_cycle or not clean_block or not moved.is_empty() else board
	cycle.rank_review = {"version":REVIEW_VERSION,"edition":edition,"ranks":after,"recent":recent,"changes":changes,"points_policy":points_policy}
	if moved.is_empty():
		s[Data.TIER_CYCLE_KEY] = cycle
		return

	var tiers := {}
	for tier in TIERS:
		for tag in slots[tier]:
			if tiers.has(tag) or not known.has(tag): return
			tiers[tag] = tier
	if tiers.size()!=known.size(): return
	var moved_tiers := {}
	for tag in moved:
		changes[tag]={"direction":TIERS.find(tiers[tag])-TIERS.find(moved[tag]),"edition":edition}
		moved_tiers[tag] = tiers[tag]
	cycle.slots = slots
	cycle.tiers = tiers
	cycle.moved = moved
	cycle.moved_edition = edition
	s[Data.TIER_CYCLE_KEY] = cycle
	_apply_current_tiers(c,moved_tiers)

# Only refresh derived labels for the clubs that moved. Published fixtures
# and results, signed sums/buyouts/durations, roster IDs and prizes stay put.
static func _apply_current_tiers(c: Dictionary,tiers: Dictionary) -> void:
	var market: Dictionary = c.get("club_market",{}).get("clubs",{})
	var clubs: Dictionary = c.get("living_world",{}).get("clubs",{})
	for tag in tiers:
		if market.has(tag): market[tag].tier = TIERS.find(tiers[tag])
		if clubs.has(tag): clubs[tag].tier = tiers[tag]
	for person in c.get("faceit_players",[]):
		var life: Dictionary = person.get("career_life",{})
		var tag := str(life.get("club",""))
		if tiers.has(tag): life.club_tier = tiers[tag]
	var pro: Dictionary = c.get("pro_career",{})
	var current: Dictionary = pro.get("contract",{})
	var parent: Dictionary = pro.get("loan",{}).get("parent",{})
	for deal in [current,parent,pro.get("trial",{})]+pro.get("offers",[])+pro.get("invitations",[]):
		if deal is Dictionary and deal.has("tier") and tiers.has(deal.get("tag","")):
			deal.tier = tiers[deal.tag]
	if tiers.has(current.get("tag","")) and int(current.get("end",0))>int(c.get("day",1)):
		pro.highest_tier = maxi(int(pro.get("highest_tier",-1)),TIERS.find(tiers[current.tag]))
