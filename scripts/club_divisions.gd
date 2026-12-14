extends RefCounted

# Every edition draws three clubs from each group of 16, shifting three
# slots each time. Any 16 consecutive draws give every club three entries.
# Only complete editions count; the rolling archive holds fewer than 16.
const Data = preload("res://scripts/game_data.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const TIERS := ["T3","T2","T1"]
const ROUNDS := 16
const PLACES := 2

static func cup_points(event: Dictionary,tag: String) -> int:
	if tag==event.champion: return 100
	return 60 if tag==event.runner_up else 25

# Called after final settlement, never by the UI or a load/migration pass.
# A partial/rejected edition cannot move a club or enter the cycle twice.
static func settle(c: Dictionary,s: Dictionary) -> void:
	var edition := int(s.get("edition",0))
	var saved := Data.tier_cycle(c)
	var previous := int(saved.get("last_edition",0))
	if edition<=previous or s.events.size()!=TIERS.size(): return
	var events := {}
	for event in s.events:
		if not event is Dictionary or not bool(event.get("finished",false)): return
		if int(event.get("edition",-1))!=edition or bool(event.get("recovery_blocked",false)): return
		if event.get("matches",[]).size()!=4 or event.get("tier","") not in TIERS: return
		if int(event.get("start",-1))!=int(s.events[0].get("start",-2)): return
		if event.get("teams",[]).size()!=3 or not event.has("champion") or not event.has("runner_up"): return
		events[event.tier] = event
	if events.size()!=TIERS.size(): return

	# Never join results from opposite sides of a missing edition. Start a
	# clean, equally sampled cycle with the current division assignments.
	var cycle := saved.duplicate(true)
	var consecutive := previous+1==edition
	var played := int(cycle.get("played",0)) if consecutive else 0
	var board: Dictionary = cycle.get("board",{}) if consecutive else {}
	var slots := {}
	for division in Data.scene_rosters(c):
		var tier: String = division.tier
		var event: Dictionary = events[tier]
		var pool: Array = []
		for team in division.teams: pool.append(str(team.tag))
		if pool.size()!=ROUNDS or event.teams!=Activity.entrants(pool,edition): return
		slots[tier] = pool
		for tag in event.teams:
			var row: Dictionary = board.get(tag,{"cups":0,"points":0,"wins":0,"maps":0,"rounds":0})
			row.cups = int(row.cups)+1
			row.points = int(row.points)+cup_points(event,tag)
			board[tag] = row
		for series in event.matches:
			if not series is Dictionary or bool(series.get("settlement_rejected",false)): return
			if not series.has_all(["a","b","a_maps","b_maps","winner","round_diff"]): return
			if series.a not in event.teams or series.b not in event.teams or series.a==series.b: return
			for tag in [series.a,series.b]:
				var row: Dictionary = board[tag]
				var side := 1 if tag==series.a else -1
				row.wins = int(row.wins)+int(tag==series.winner)
				row.maps = int(row.maps)+side*(int(series.a_maps)-int(series.b_maps))
				row.rounds = int(row.rounds)+side*int(series.round_diff)

	cycle.last_edition = edition
	cycle.played = played+1
	cycle.board = board
	if cycle.played<ROUNDS:
		s[Data.TIER_CYCLE_KEY] = cycle
		return

	# Freeze all three tables before any exchange. No T2 club can move
	# twice and no promoted team takes another club's identity or payroll.
	var order := {}
	var draw_key := [str(c.get("world_seed",0)),edition]
	for tier in TIERS:
		var ranked: Array = slots[tier].duplicate()
		var wins := 0
		for tag in ranked:
			if int(board.get(tag,{}).get("cups",0))!=3: return
			wins += int(board[tag].wins)
		if wins==0:
			# Do not promote by lottery in an entirely unplayed division.
			cycle.played = 0
			cycle.board = {}
			s[Data.TIER_CYCLE_KEY] = cycle
			return
		ranked.sort_custom(func(a: String,b: String) -> bool:
			for key in ["points","wins","maps","rounds"]:
				if board[a][key]!=board[b][key]: return int(board[a][key])>int(board[b][key])
			# Reproducible draw after exact sporting ties; no RNG consumption.
			var x := hash([draw_key,a])
			var y := hash([draw_key,b])
			return x<y if x!=y else a<b)
		order[tier] = ranked

	var moved := {}
	for i in range(TIERS.size()-1):
		var lower: String = TIERS[i]
		var upper: String = TIERS[i+1]
		for j in PLACES:
			var up: String = order[lower][j]
			var down: String = order[upper][-1-j]
			moved[up] = lower
			moved[down] = upper
			slots[lower][slots[lower].find(up)] = down
			slots[upper][slots[upper].find(down)] = up
	var tiers := {}
	for tier in TIERS:
		for tag in slots[tier]:
			if tiers.has(tag): return
			tiers[tag] = tier
	if tiers.size()!=Data.club_tags().size(): return
	s[Data.TIER_CYCLE_KEY] = {"last_edition":edition,"played":0,"board":{},
		"slots":slots,"tiers":tiers,"moved":moved,"moved_edition":edition}
	_apply_current_tiers(c,tiers)

# Update derived fields only. Past games, archived brackets, salaries,
# buyouts, remaining terms, squad IDs and all-time points are untouched.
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
