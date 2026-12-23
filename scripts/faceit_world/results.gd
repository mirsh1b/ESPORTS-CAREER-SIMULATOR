extends "res://scripts/faceit_world/common.gd"

const Background = preload("res://scripts/faceit_world/background.gd")

static func _allocate(team: Array, total: int, cap: int, rng: RandomNumberGenerator, weighted: bool) -> Array:
	var amounts: Array = [0, 0, 0, 0, 0]
	var weights: Array[int] = []
	var sum := 0
	for p in team:
		var weight := maxi(1, roundi(Form.effective_ovr(float(p["skill"]),Form.ensure(p)) / 12.0)) if weighted else 1
		weights.append(weight)
		sum += weight
	for k in range(mini(total, cap * 5)):
		if sum <= 0:
			break
		var pick := rng.randi_range(1, sum)
		for n in range(5):
			pick -= weights[n]
			if pick <= 0:
				amounts[n] += 1
				if int(amounts[n]) >= cap:
					sum -= weights[n]
					weights[n] = 0
				break
	return amounts

static func match_stats(lobby: Dictionary, result: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var rounds: int = result["rounds"].size()
	for is_ours in [true, false]:
		var team: Array = lobby["ours"] if is_ours else lobby["theirs"]
		var kills: int = int(result["our_kills"] if is_ours else result["enemy_kills"])
		var deaths: int = int(result["enemy_kills"] if is_ours else result["our_kills"])
		var individual_kills := _allocate(team, kills, rounds * 5, rng, true)
		var individual_deaths := _allocate(team, deaths, rounds, rng, false)
		for i in range(5):
			out[team[i]["id"]] = {"won": bool(result["won"]) == is_ours, "kills": individual_kills[i], "deaths": individual_deaths[i], "headshots": Headshots.aggregate_headshots(team[i],int(individual_kills[i]),rng)}
	return out

# Legacy aggregate helper; current background matches use the full round engine.
static func _background_entry(rng: RandomNumberGenerator, won: bool, kills: int, deaths: int, rounds: int, profile: Dictionary = {}) -> Dictionary:
	var assists := roundi(float(rounds) * rng.randf_range(0.12, 0.35))
	var damage := roundi(float(kills) * rng.randf_range(75.0, 100.0) + float(assists) * rng.randf_range(12.0, 30.0) + float(rounds) * rng.randf_range(2.0, 10.0))
	var survival := clampf(1.0 - float(deaths) / maxf(1.0, rounds), 0.0, 1.0)
	var impact := 1.0 - exp(-float(kills + assists) / maxf(1.0, rounds))
	var kas := survival + (1.0 - survival) * impact
	var rating := RatingModel.calculate(kills,deaths,assists,kas,rounds)
	return {"won": won, "kills": kills, "deaths": deaths, "headshots": Headshots.aggregate_headshots(profile,kills,rng), "rounds": rounds, "damage": damage, "rating": rating}

# One preflight for interactive, scheduled and direct ranked settlement.
# Reject malformed/foreign scoreboards before any counters or archive mutate.
static func ranked_result_matches_lobby(lobby: Dictionary,result: Dictionary) -> bool:
	if not Batch._valid_result(result): return false
	var expected := {}
	var owners := {}
	var human_count := 0
	for side in range(2):
		var team: Variant = lobby.get("ours" if side==0 else "theirs")
		if not team is Array or team.size()!=5: return false
		for member in team:
			if not member is Dictionary: return false
			var id := str(member.get("id",""))
			var owner := Accounts.owner_id(id)
			if id.is_empty() or owner.is_empty() or expected.has(id) or owners.has(owner): return false
			expected[id]=side
			owners[owner]=true
			if id=="you":
				if side!=0: return false
				human_count+=1
	if human_count!=1 or result["scoreboard"][0].get("id")!="you": return false
	if str(result.get("map",""))!=str(lobby.get("map","")): return false
	var played_lobby: Variant = result.get("lobby",{})
	if not played_lobby is Dictionary: return false
	if lobby.has(MatchIdentity.KEY) and played_lobby.get(MatchIdentity.KEY)!=lobby[MatchIdentity.KEY]: return false
	if lobby.has("match_start") and played_lobby.get("match_start")!=lobby["match_start"]: return false
	for row in result["scoreboard"]:
		var id: String = row["id"]
		if not expected.has(id) or int(row["team"])!=int(expected[id]): return false
		expected.erase(id)
	return expected.is_empty() and not NewsSnapshot.match_card(result).is_empty()

static func apply_match(career: Dictionary, lobby: Dictionary, result: Dictionary, simulate_background: bool = true) -> bool:
	if not str(result.get("profile_match_id","")).is_empty() or not ranked_result_matches_lobby(lobby,result): return false
	if not Accounts.matches_session(career,lobby) or not matches_npc_sessions(career,lobby): return false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var details := {}
	var board: Array = result.get("scoreboard", [])
	if lobby.has("match_start") and result.get("lobby") is Dictionary and not result["lobby"].has("match_start"): result["lobby"]["match_start"]=lobby["match_start"]
	var result_lobby: Variant=result.get("lobby",{})
	var started_at: Variant=lobby.get("match_start",result_lobby.get("match_start",-1) if result_lobby is Dictionary else -1)
	var party_evidence:=MatchParties.capture(lobby,board)
	if not party_evidence.is_empty(): result.merge(party_evidence,true)
	var match_id := MatchArchive.record(career,result,int(career.get("day",1)),int(career.get("calendar",{}).get("minute",-1)))
	if match_id.is_empty(): return false
	result["profile_match_id"] = match_id
	var news_card := NewsSnapshot.match_card(result) if board.any(func(p): return int(p.get("kills",0))>=35) else {}
	var recorded_times:=MatchDate.stamps(career.get("profile_match_archive",{}).get("maps",{}).get(match_id,{}))
	if not news_card.is_empty(): news_card.merge(recorded_times,true)
	if board.size() == 10:
		for p in board:
			var entry: Dictionary = p.duplicate(true)
			entry["won"] = bool(result["won"]) == (int(p["team"]) == 0)
			entry["rounds"] = result["rounds"].size()
			entry["overtime_rules_version"] = int(result.get("overtime_rules_version",2))
			entry["day"] = int(career.get("day",1))
			if MatchDate.valid_stamp(started_at): entry["started_at"]=int(started_at)
			entry.merge(recorded_times,true)
			entry["map"] = str(result.get("map",""))
			entry["profile_match_id"] = match_id
			entry["score"] = "%d:%d" % [result["our_score"],result["enemy_score"]] if int(p["team"])==0 else "%d:%d" % [result["enemy_score"],result["our_score"]]
			if int(entry.get("kills",0))>=35 and not news_card.is_empty(): entry["news_match"]=news_card
			details[p["id"]] = entry
	else:
		details = match_stats(lobby, result, rng)
	result["player_stats"] = details
	var history: Array = career.get("faceit_history", [])
	history.append(details["you"])
	while history.size() > 20:
		history.pop_front()
	career["faceit_history"] = history
	var by_id := {}
	for p in career["faceit_players"]:
		by_id[p["id"]] = p
	var delta := int(result["elo_delta"])
	var teams := [[], []]
	for side in range(2):
		for p in lobby["ours" if side == 0 else "theirs"]:
			var id := str(p["id"])
			if id == "you":
				teams[side].append({"id": "you", "elo": int(career["elo"])})
			else:
				var owner := Accounts.owner_id(id)
				if by_id.has(owner):
					var record: Dictionary = Accounts.alias_record(career, id) if id != owner else by_id[owner]
					if not record.is_empty():
						teams[side].append(record)
	var deltas := {}
	if teams[0].size() == 5 and teams[1].size() == 5:
		deltas = Balance.npc_deltas(teams[0], teams[1], delta)
		result["elo_delta"] = int(deltas.get("you", delta))
	for is_ours in [true, false]:
		for p in (lobby["ours"] if is_ours else lobby["theirs"]):
			var id: String = p["id"]
			var owner := Accounts.owner_id(id)
			if id != "you" and by_id.has(owner):
				var person: Dictionary = by_id[owner]
				var record: Dictionary = Accounts.alias_record(career, id) if id != owner else person
				if record.is_empty():
					continue
				var before_elo:=int(record["elo"])
				_append(record, details[id], int(deltas.get(id, delta if is_ours else -delta)))
				Accounts.record_alt_usage(person,record,details[id],lobby,false,career)
				MatchArchive.record_elo(career,match_id,details[id])
				Moderation.record_npc_loss(career,record,details[id],result,int(career["day"]))
				if bool(record.get("darknet_contract",false)):
					var services = load("res://scripts/darknet_service.gd")
					details[id]["elo_delta"]=int(record["elo"])-before_elo
					services.record_npc_match(career,record,str(match_id),int(record["elo"])-before_elo,int(career["day"]),result)
				TrainingPlan.observe(person,details[id],int(career["day"]))
				if not bool(record.get("darknet_contract",false)):
					MonthlyLadder.record(career,person,id,bool(details[id]["won"]),int(career["day"]),match_id)
				var end_at:=Activity.LifeTime.stamp(int(career["day"]),int(career.get("calendar",{}).get("minute",0)))
				Activity.LifeTime.record_elapsed(person,int(lobby.get("match_start",Activity.LifeTime.NONE)),end_at,"IN MATCH")
				Activity.record(person,int(career["day"]),int(career.get("calendar",{}).get("minute",0)))
				Roles.experience(person, str(details[id].get("role", person["preferred_role"])), 0.45 if bool(details[id]["won"]) else 0.30)
				Attributes.practice(person, str(result["map"]), str(details[id].get("role", "RIFLER")), float(details[id].get("rating", 1.0)), true,"FACEIT",result["rounds"].size(),int(career["day"]))
				Form.update(person,"MATCH",int(career["day"]),float(details[id].get("rating",1.0)),bool(details[id]["won"]),result["rounds"].size(),true)
				NPCParties.record_ranked(person,1 if bool(details[id]["won"]) else -1,int(career["day"]))
	Chemistry.record(career,result)
	RankedContacts.record(career,result,int(career.get("day",1)))
	_record_party_social(career,lobby,bool(result["won"]),rng,by_id,result.get("scoreboard",[]))
	LinkChannels.observe(career,str(match_id),result,by_id,int(career["day"]),int(career.get("calendar",{}).get("minute",0)))
	if simulate_background:
		Background.advance_world(career, details.keys(), int(career.get("day", 1)) + 1)
	return true
