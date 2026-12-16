extends RefCounted
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const Special = preload("res://scripts/special_npc.gd")

const Batch = preload("res://scripts/npc_match_batch.gd")
const Balance = preload("res://scripts/elo_balance.gd")
const Roles = preload("res://scripts/role_system.gd")
const Form = preload("res://scripts/player_form.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Life = preload("res://scripts/living_world.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const NPCParties = preload("res://scripts/npc_parties.gd")
const MAPS := ["MIRAGE", "INFERNO", "ANCIENT", "NUKE", "ANUBIS"]
const MAIN_WAVES := 20
const ALIAS_WAVES := 10
const VERSION := 2

static func _total(records: Dictionary) -> int:
	var total := 0
	for p in records.values():
		total += int(p["elo"])
	return total

static func _mix(group: Array, rng: RandomNumberGenerator) -> void:
	for i in range(group.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Dictionary = group[i]
		group[i] = group[j]
		group[j] = tmp

static func _sort_rating(a: Dictionary, b: Dictionary) -> bool:
	return int(a["elo"]) < int(b["elo"]) if int(a["elo"]) != int(b["elo"]) else str(a["id"]) < str(b["id"])

# Select exactly the same nine opponents as sorting the entire remaining pool,
# preserving the Elo-distance / ID tie-break, with only nine ranked entries.
static func nearest_nine(pool: Array, target: int) -> Array:
	var picked: Array = []
	var gaps: Array[int] = []
	for p in pool:
		var gap := absi(int(p["elo"])-target)
		var n := picked.size()
		if n==9 and gap>gaps[8]:
			continue
		var pos := n
		while pos>0 and (gap<gaps[pos-1] or (gap==gaps[pos-1] and str(p["id"])<str(picked[pos-1]["id"]))):
			pos -= 1
		if pos>=9:
			continue
		picked.insert(pos,p)
		gaps.insert(pos,gap)
		if picked.size()>9:
			picked.pop_back()
			gaps.pop_back()
	return picked

static func _wave(groups: Array, records: Dictionary, people: Dictionary, archive: Dictionary, day: int, rng: RandomNumberGenerator) -> bool:
	var jobs: Array = []
	for group_index in range(groups.size()):
		var group: Array = groups[group_index]
		if group.size()!=10:
			push_error("Invalid prehistory group size.")
			return false
		_mix(group, rng)
		# Randomly shuffling ten players is not team balancing. Keep the
		# generated lobby competitive by minimizing the average Elo gap.
		var balanced := NPCParties.balance(group, [])
		if balanced.size()!=2 or balanced[0].size()!=5 or balanced[1].size()!=5:
			push_error("Could not balance prehistory lobby.")
			return false
		group = balanced[0] + balanced[1]
		groups[group_index] = group
		var map_name: String = MAPS[rng.randi_range(0, MAPS.size() - 1)]
		var job:=Batch.job(group.slice(0, 5), group.slice(5, 10), map_name, int(rng.randi()))
		# Prehistory balances individual queue entries, not premade parties.
		job["lobby"]["party_groups"]=[]
		jobs.append(job)
	var results: Array = Batch.new().run(jobs)
	if results.size()!=jobs.size():
		push_error("Prehistory batch incomplete; no partial history will be saved.")
		return false
	for n in range(results.size()):
		var result: Dictionary = results[n]
		var group: Array = groups[n]
		var a: Array = group.slice(0, 5)
		var b: Array = group.slice(5, 10)
		var won := bool(result["won"])
		var deltas := Balance.npc_deltas(a, b, int(result["elo_delta"]))
		var rounds := int(result["round_count"])
		var match_id := "pre_%06d" % (archive["maps"].size() + 1)
		var rows: Array = []
		for row in result["scoreboard"]:
			var id := str(row["id"])
			var p: Dictionary = records[id]
			var person: Dictionary = people[Accounts.owner_id(id)]
			var side := int(row["team"])
			var change := int(deltas[id])
			var before := int(p["elo"])
			p["elo"] = before + change
			Accounts.record_result(p,won == (side == 0))
			p["matches"] = int(p["matches"]) + 1
			if p.has("career_life"):
				p["career_life"]["peak_elo"] = maxi(int(p["career_life"]["peak_elo"]), int(p["elo"]))
			if p.has("peak_elo"):
				p["peak_elo"] = maxi(int(p["peak_elo"]), int(p["elo"]))
			var entry := {"id": id, "team": side, "role": row["role"], "kills": row["kills"], "deaths": row["deaths"], "assists": row["assists"], "damage": row["damage"], "headshots": row["headshots"], "kas": row["kas"], "multi": row["multi"], "rating": row["rating"], "rounds": rounds, "won": won == (side == 0), "map": result["map"], "score": "%d:%d" % [int(result["our_score"]), int(result["enemy_score"])] if side == 0 else "%d:%d" % [int(result["enemy_score"]), int(result["our_score"])], "elo_before": before, "elo_delta": change, "elo_after": p["elo"], "engine_version": result["engine_version"], "prehistory_id": match_id, "day": day}
			entry["overtime_rules_version"] = int(result.get("overtime_rules_version",2))
			RatingV2.copy_evidence(entry,row)
			Accounts.DetailStats.record_match(p,entry,change)
			p["history"].append(entry)
			while p["history"].size() > 20:
				p["history"].pop_front()
			rows.append(entry)
			Roles.experience(person, str(row["role"]), 0.45 if bool(entry["won"]) else 0.30)
			Attributes.practice(person,str(result["map"]),str(row["role"]),float(row["rating"]),true,"FACEIT",rounds,day)
			Form.update(person, "MATCH", day, float(row["rating"]), bool(entry["won"]), rounds, true)
		var aa: Array = a.map(func(p: Dictionary) -> Dictionary: return people[Accounts.owner_id(str(p["id"]))])
		var bb: Array = b.map(func(p: Dictionary) -> Dictionary: return people[Accounts.owner_id(str(p["id"]))])
		Life.social_match(aa, bb, won, rng)
		archive["maps"].append({"id": match_id, "day": day, "seed": result["seed"], "map": result["map"], "a": result["our_score"], "b": result["enemy_score"], "rounds": rounds, "round_order":result.get("round_order",""), "overtime_rules_version":int(result.get("overtime_rules_version",2)), "rating_model_version":int(result.get("rating_model_version",1)), "mvp_id":str(rows[int(result["mvp_index"])]["id"]) if result.has("mvp_index") else "", "rows": rows,"party_groups":[]})
		archive["rounds"] = int(archive["rounds"]) + rounds
	return true

# Same historical ordering and malformed-row validation for the old roster.
# Only this opt-in creator set is not a historical ranked entrant.
static func ranked_history_person(p: Variant) -> bool:
	return not p is Dictionary or (not Special.is_identity(str(p.get("id",""))) and not bool(p.get("cs2_media_guest_v1",false)))

static func expected_match_count(players: Array, aliases: Dictionary) -> int:
	var eligible := 0
	for p in players:
		if ranked_history_person(p): eligible+=1
	return MAIN_WAVES*floori(float(eligible)/10.0)+ALIAS_WAVES*aliases.size()

# Rotate bye slots across the stable catalog order, then sort by Elo.
static func _main_groups(players: Array,wave: int) -> Array:
	var remainder := players.size()%10
	var remaining: Array = []
	if remainder>0:
		# Build the eligible array directly rather than copying all players
		# before throwing that copy away. Keep the original bye rotation.
		var omitted := {}
		for i in range(remainder):
			omitted[posmod(wave*remainder+i,players.size())]=true
		for i in range(players.size()):
			if not omitted.has(i): remaining.append(players[i])
	else:
		remaining=players.duplicate()
	remaining.sort_custom(_sort_rating)
	var groups: Array=[]
	for i in range(0,remaining.size(),10):
		groups.append(remaining.slice(i,i+10))
	return groups

# Reject incomplete generation before saving a slot.
static func complete(archive: Dictionary, players: Array, aliases: Dictionary) -> bool:
	var count: Variant = archive.get("match_count")
	var maps: Variant = archive.get("maps")
	var initial: Variant = archive.get("initial_total_elo")
	var final: Variant = archive.get("final_total_elo")
	var eligible := players.filter(ranked_history_person)
	var expected := MAIN_WAVES*floori(float(eligible.size())/10.0)+ALIAS_WAVES*aliases.size()
	if eligible.size()<10: return false
	var minimum_matches := MAIN_WAVES-ceili(float(MAIN_WAVES*(eligible.size()%10))/float(eligible.size()))
	if not (count is int or count is float) or count != expected:
		return false
	if not maps is Array or maps.size() != expected:
		return false
	if not (initial is int or initial is float) or not (final is int or final is float) or initial != final:
		return false
	var seen := {}
	for p in eligible:
		if not p is Dictionary:
			return false
		var id := str(p.get("id",""))
		if id.is_empty() or seen.has(id): return false
		seen[id]=true
		var matches: Variant = p.get("matches")
		var history: Variant = p.get("history")
		if not (matches is int or matches is float) or not is_finite(float(matches)) or matches < minimum_matches or not history is Array or history.size() != mini(20,int(matches)):
			return false
	for p in aliases.values():
		if not p is Dictionary:
			return false
		var matches: Variant = p.get("matches")
		var history: Variant = p.get("history")
		if not (matches is int or matches is float) or matches != ALIAS_WAVES or not history is Array or history.size() != ALIAS_WAVES:
			return false
	return true

static func generate(c: Dictionary, progress: Callable = Callable()) -> void:
	if not c.get("world_prehistory", {}).is_empty():
		return
	var players: Array=c["faceit_players"].filter(ranked_history_person)
	var state := Accounts.state(c)
	var aliases: Dictionary = state["npc"]
	# players is already filtered to the exact eligible population.
	var total := MAIN_WAVES*floori(float(players.size())/10.0)+ALIAS_WAVES*aliases.size()
	var started := Time.get_ticks_msec()
	var people := {}
	var records := {}
	var seed_ratings := {}
	for p in players:
		people[p["id"]] = p
		records[p["id"]] = p
	for p in aliases.values():
		records[p["id"]] = p
	for id in records:
		seed_ratings[id] = int(records[id]["elo"])
	var archive := {"version": VERSION, "maps": [], "rounds": 0, "seed_ratings": seed_ratings, "initial_total_elo": _total(records), "seed_bands": Balance.snapshot(players)["bands"]}
	var rng := RandomNumberGenerator.new()
	# Every new career simulates a distinct history; never load another slot or a bundled template.
	rng.randomize()
	# Store as text so JSON saves preserve all 64 bits of the seed.
	archive["generation_seed"] = str(rng.seed)
	# Load at runtime: AIM HUB also uses the world lookup script.
	var aim: Script = load("res://scripts/aim_hub.gd")
	var aim_archive: Dictionary = aim.begin_prehistory(c,int(rng.seed & 0x7fffffff))
	if not aim_archive.is_empty():
		var early_days := int(aim.PREHISTORY_DAYS)-MAIN_WAVES-ALIAS_WAVES
		for i in range(early_days):
			var day := i+int(aim_archive["first_day"])
			aim.prehistory_day(c,day,aim_archive)
			for p in players: Form.npc_sleep(p,day)
			if progress.is_valid(): progress.call("aim_history",i+1,early_days,int(aim_archive["rounds"]))
	if progress.is_valid():
		progress.call("main_matches", 0, total, 0)
	for wave in range(MAIN_WAVES):
		var groups := _main_groups(players,wave)
		if not _wave(groups, records, people, archive, wave - MAIN_WAVES - ALIAS_WAVES + 1, rng):
			return
		aim.prehistory_day(c,wave-MAIN_WAVES-ALIAS_WAVES+1,aim_archive)
		for p in players:
			Form.update(p, "REST", wave - MAIN_WAVES - ALIAS_WAVES + 1, 1.0, false, 0, true,480,240)
			Form.npc_sleep(p,wave - MAIN_WAVES - ALIAS_WAVES + 1)
		if progress.is_valid():
			progress.call("main_matches", archive["maps"].size(), total, int(archive["rounds"]))
	# Additional accounts play real matches against nine real NPC opponents.
	# Exclude every alias owner from the pool to prevent duplicate identities.
	var owners := {}
	for p in aliases.values():
		owners[Accounts.owner_id(str(p["id"]))] = true
	if progress.is_valid():
		progress.call("aliases", archive["maps"].size(), total, int(archive["rounds"]))
	for wave in range(ALIAS_WAVES):
		var pool: Array = players.filter(func(p: Dictionary) -> bool: return not owners.has(p["id"]))
		var groups: Array = []
		for record in aliases.values():
			var alias := Accounts.npc_profile(c, str(record["id"]))
			if alias.is_empty() or pool.size()<9:
				push_error("Not enough distinct NPCs for initial alias match.")
				return
			var group: Array = [alias]
			for opponent in nearest_nine(pool,int(alias["elo"])):
				group.append(opponent)
				pool.erase(opponent)
			groups.append(group)
		if not _wave(groups, records, people, archive, wave - ALIAS_WAVES + 1, rng):
			return
		aim.prehistory_day(c,wave-ALIAS_WAVES+1,aim_archive)
		for p in players:
			Form.update(p, "REST", wave - ALIAS_WAVES + 1, 1.0, false, 0, true,480,240)
			Form.npc_sleep(p,wave - ALIAS_WAVES + 1)
		if progress.is_valid():
			progress.call("aliases", archive["maps"].size(), total, int(archive["rounds"]))
	if progress.is_valid():
		progress.call("validate", archive["maps"].size(), total, int(archive["rounds"]))
	# Steps is the live-career condition counter, not a lifetime match count.
	for p in players:
		p["condition"]["steps"] = 0
		p["career_life"]["form"] = float(p["condition"]["form"]) - 55.0
	archive["final_total_elo"] = _total(records)
	archive["final_bands"] = Balance.snapshot(players)["bands"]
	archive["match_count"] = archive["maps"].size()
	if not complete(archive, players, aliases):
		push_error("Initial world simulation did not finish; refusing to save partial history.")
		return
	aim.finish_prehistory(c,aim_archive)
	if not aim_archive.is_empty(): archive["aim"] = aim_archive
	c["world_prehistory"] = archive
	print("WORLD PREHISTORY: ", archive["match_count"], " real maps / ", archive["rounds"], " rounds in ", Time.get_ticks_msec() - started, " ms.")
