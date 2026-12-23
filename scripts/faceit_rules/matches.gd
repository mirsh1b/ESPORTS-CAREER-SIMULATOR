extends "res://scripts/faceit_rules/common.gd"

const Community = preload("res://scripts/faceit_rules/community.gd")
const DialogueModule = preload("res://scripts/faceit_rules/dialogue.gd")
const Friends = preload("res://scripts/faceit_rules/friends.gd")
const Invites = preload("res://scripts/faceit_rules/invites.gd")
const Social = preload("res://scripts/faceit_rules/social.gd")

static func vote(lobby: Dictionary, map_vote: String, server_vote: String, rng: RandomNumberGenerator) -> void:
	var maps := {}
	var servers := {}
	for m in MAPS:
		maps[m] = 0
	for s in SERVERS:
		servers[s] = 0
	var preferred_map: String = map_vote if map_vote in MAPS else MAPS[0]
	var preferred_server: String = server_vote if server_vote in SERVERS else SERVERS[0]
	maps[preferred_map] += 1
	servers[preferred_server] += 1
	for p in lobby["ours"] + lobby["theirs"]:
		if p["id"] == "you":
			continue
		var m: String = MAPS[absi(str(p["id"]).hash()) % MAPS.size()] if rng.randf() < 0.65 else MAPS[rng.randi_range(0, MAPS.size()-1)]
		var server: String = SERVERS[0]
		if rng.randf() < 0.25:
			server = SERVERS[rng.randi_range(0, SERVERS.size()-1)]
		maps[m] += 1
		servers[server] += 1
	lobby["map"] = _winner(maps, preferred_map)
	lobby["server"] = _winner(servers, preferred_server)
	lobby["map_votes"] = maps
	lobby["server_votes"] = servers

static func _winner(votes: Dictionary, preferred: String) -> String:
	var winner := preferred
	for option in votes:
		if int(votes[option]) > int(votes[winner]):
			winner = str(option)
	return winner

static func _legacy_scouting_progress(career: Dictionary, id: String) -> float:
	var social_state: Variant = career.get("faceit_social", {})
	if not social_state is Dictionary: return 0.0
	var together := int(social_state.get("shared_matches", {}).get(id, {}).get("played", 0))
	var against := int(social_state.get("rivals", {}).get(id, {}).get("played", 0))
	return minf(100.0, SCOUTING_BASE_GAIN * (float(together) * 2.0 + float(against) * 1.5))

static func scouting_progress(career: Dictionary, id: String) -> float:
	if id.is_empty() or id == "you": return 0.0
	var root: Variant = career.get(SCOUTING_FIELD, {})
	if not root is Dictionary: return _legacy_scouting_progress(career, id)
	var row: Variant = root.get(id, {})
	if not row is Dictionary: return _legacy_scouting_progress(career, id)
	var stored := clampf(float(row.get("progress", 0.0)), 0.0, 100.0)
	var age := maxi(0, int(career.get("day", 1)) - int(row.get("last_day", career.get("day", 1))))
	return clampf(stored * pow(SCOUTING_DAILY_RETENTION, float(age)), 0.0, 100.0)

static func _record_scouting_match(career: Dictionary, lobby: Dictionary) -> void:
	var root: Variant = career.get(SCOUTING_FIELD, {})
	if not root is Dictionary or root.is_read_only(): root = {}
	var day := maxi(1, int(career.get("day", 1)))
	var party: Array = lobby.get("party_ids", []) if lobby.get("party_ids", []) is Array else []
	for side in ["ours", "theirs"]:
		var participants: Variant = lobby.get(side, [])
		if not participants is Array: continue
		for raw in participants:
			if not raw is Dictionary: continue
			var id := str(raw.get("id", "")).strip_edges()
			if id.is_empty() or id == "you": continue
			var multiplier := 1.5
			if side == "ours":
				multiplier = 3.0 if id in party else 2.0
			var previous: Variant = root.get(id, {})
			var row: Dictionary = previous.duplicate(true) if previous is Dictionary else {}
			var progress := clampf(float(row.get("progress", _legacy_scouting_progress(career, id))), 0.0, 100.0)
			var age := maxi(0, day - int(row.get("last_day", day)))
			progress *= pow(SCOUTING_DAILY_RETENTION, float(age))
			row["progress"] = minf(100.0, progress + SCOUTING_BASE_GAIN * multiplier)
			row["last_day"] = day
			row["encounters"] = maxi(0, int(row.get("encounters", 0))) + 1
			row["side"] = "ALLY" if side == "ours" else "ENEMY"
			row["party_matches"] = maxi(0, int(row.get("party_matches", 0))) + int(side == "ours" and id in party)
			root[id] = row
	career[SCOUTING_FIELD] = root

static func after_match(career: Dictionary, result: Dictionary) -> void:
	var s := Social.social(career)
	var relations: Dictionary = s["relationships"]
	var lobby: Dictionary = result.get("lobby", {})
	if lobby.is_empty():
		return
	_record_scouting_match(career, lobby)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var chat: Array = []
	var chat_ru: Array = []
	var prior_invites: Array = s["invites"].duplicate()
	var prior_requests: Dictionary = s["friend_requests"].duplicate(true)
	var impression := Friends.match_impression(career,result)
	var opponent_offer := DialogueModule.maybe_special_match_message(career,result,impression,rng)
	if opponent_offer.is_empty(): opponent_offer=DialogueModule.maybe_opponent_reaction(career,result,impression,rng)
	for p in lobby["ours"]:
		var id: String = p["id"]
		if id == "you":
			continue
		var kind := personality(id)
		var records: Dictionary = s["shared_matches"]
		var record: Dictionary = records.get(id, {"played": 0, "wins": 0, "recent": []})
		record["played"] = int(record["played"]) + 1
		record["wins"] = int(record["wins"]) + int(bool(result["won"]))
		var recent: Array = record["recent"]
		var reaction: Dictionary = lobby.get("role_plan_ours", {}).get("reactions", {}).get(id, {})
		var player_stats: Dictionary = result.get("player_stats", {}).get(id, {})
		record["conflicts"] = int(record.get("conflicts", 0)) + int(bool(reaction.get("role_conflict", false)) and float(reaction.get("stress", 0.0)) > 2.0)
		record["rating_sum"] = float(record.get("rating_sum", 0.0)) + float(player_stats.get("rating", 0.0))
		record["our_rating_sum"] = float(record.get("our_rating_sum",0.0)) + float(result.get("player_rating",1.0))
		record["our_rated"] = int(record.get("our_rated",0)) + 1
		record["rated"] = int(record.get("rated", 0)) + int(player_stats.has("rating"))
		recent.append({"day": int(career["day"]), "map": str(result.get("map", "")), "won": bool(result["won"]), "score": "%d:%d" % [int(result.get("our_score", 0)), int(result.get("enemy_score", 0))], "role": str(p.get("role", p.get("preferred_role", ""))), "reaction": str(reaction.get("state", "")), "rating": float(player_stats.get("rating", -1.0))})
		if recent.size() > 20:
			recent.pop_front()
		records[id] = record
		var affinity := int(relations.get(id, 0))
		var change := 2 if kind == "FRIENDLY" else (-2 if kind == "TOXIC" else 1)
		if bool(result["won"]):
			change += 1
		change += int(reaction.get("relationship_delta", 0))
		relations[id] = clampi(affinity+change, -10, 10)
		if Social.is_blocked(career, id):
			continue
		var msg := Dialogue.on_match(career, s, id, result, reaction, p)
		Friends._remember(career,s,id,impression,reaction)
		if id in lobby.get("party_ids",[]):
			if id in s["friends"] and not id in s["muted"]:
				Reciprocity.record(s,id,"played",int(career["day"]))
		else:
			Invites.remember_teammate(career,s,id,lobby.get("_identity_at_start",{}).get(id,{}))
			Invites.maybe_invite(career,id,bool(result["won"]),rng)
		if not msg.is_empty():
			chat.append("%s: %s" % [p["name"], Dialogue.message_text(msg,"en")])
			chat_ru.append("%s: %s" % [p["name"], Dialogue.message_text(msg,"ru")])
	var rival_personalities := {}
	for p in lobby.get("theirs", []):
		rival_personalities[str(p["id"])] = personality(str(p["id"]))
	Memories.rivals(s,result,int(career["day"]),rival_personalities)
	for note in result.get("rival_notes",[]):
		var kind := str(note["kind"])
		if kind == "RESPECT" or kind == "REVENGE":
			Dialogue.adjust(s,str(note["id"]),3,1,-1)
		elif kind == "TEASE":
			Dialogue.adjust(s,str(note["id"]),-1,0,2)
	for p in lobby.get("theirs", []):
		var id := str(p["id"])
		if not _blocked(s,id) and not id in s["muted"]:
			Friends._remember(career,s,id,impression,{},true)
			if id!=str(opponent_offer.get("id","")) and float(impression["impact"]) >= 0.65 and int(impression["duel_wins"].get(id,0)) >= 2:
				Invites.maybe_invite(career,id,bool(result["won"]),rng,true)
	var club := str(s["community"])
	if not club.is_empty():
		var progress: Dictionary = s["community_stats"].get(club, {"played": 0, "wins": 0, "points": 0})
		progress["played"] = int(progress["played"]) + 1
		progress["wins"] = int(progress["wins"]) + int(bool(result["won"]))
		var allies := 0
		for p in lobby["ours"]:
			if p["id"] != "you" and Community.community_for(str(p["id"])) == club:
				allies += 1
		progress["points"] = int(progress["points"]) + (3 if result["won"] else 1) + allies
		s["community_stats"][club] = progress
	var offers: Array = []
	if opponent_offer.get("type","") in ["DUEL","MESSAGE"]: offers.append(opponent_offer)
	for id in s["invites"]:
		if not id in prior_invites:
			offers.append({"id":str(id),"type":"PARTY","reason":"RESPECTS YOU AS AN OPPONENT" if s["opponent_party_offers"].has(id) else Friends.impression_label(career,str(id))})
	for id in s["friend_requests"]:
		var request: Dictionary = s["friend_requests"][id]
		if request.get("status","") == "INCOMING" and prior_requests.get(id,{}).get("status","") != "INCOMING":
			offers.append({"id":str(id),"type":"FRIEND","reason":request.get("reason",Friends.impression_label(career,str(id)))})
	result["new_followers"] = Followers.observe(career,result,Followers.ranks(career),int(career["day"]))
	result["social_offers"] = offers
	result["team_chat"] = chat
	result["team_chat_ru"] = chat_ru
	Community.advance_qualification(career, bool(result["won"]),result)

static func set_restriction(career: Dictionary, id: String, kind: String, enabled: bool) -> void:
	if id == "you" or not kind in ["muted", "blocked"]:
		return
	var s := Social.social(career)
	var entries: Array = s[kind]
	if enabled and not entries.has(id):
		entries.append(id)
	elif not enabled:
		entries.erase(id)
	if kind == "blocked" and enabled:
		var affected: Array = [id]
		# Blocking a known main account also blocks its aliases internally.
		for candidate in s["friends"] + s["invites"] + s["friend_requests"].keys():
			if Accounts.owner_id(str(candidate)) == id and not affected.has(candidate):
				affected.append(candidate)
		for target in affected:
			s["friends"].erase(target)
			if s["team_friends"].has(target):
				s["team_friends"].erase(target)
				Social._remove_reciprocal_team_friend(career,str(target))
			s["friend_links"].erase(target)
			s["party_reciprocity"].erase(target)
			s.get(Invites.FOLLOW_UP,{}).erase(target)
			s["reciprocal_offers"].erase(target)
			s["invites"].erase(target)
			s["invite_expiry"].erase(target)
			s["friend_requests"].erase(target)
			s["requeue_offers"].erase(target)
			s["requeue_until"].erase(target)
		var threads: Dictionary = s["dm_threads"]
		for target in threads.keys():
			if str(target) in affected or Accounts.owner_id(str(target))==id:
				threads.erase(target)
		var feed: Array = s["dialogue_feed"]
		for msg in feed.duplicate():
			if str(msg.get("id","")) in affected or Accounts.owner_id(str(msg.get("id",""))) == id:
				feed.erase(msg)

static func reputation(career: Dictionary, id: String) -> int:
	var base := 38 if personality(id) == "TOXIC" else (80 if personality(id) == "FRIENDLY" else 60)
	var s := Social.social(career)
	var votes: Dictionary = s["commendations"].get(id, {})
	var history: Dictionary = s["shared_matches"].get(id, {})
	return clampi(base + int(s["relationships"].get(id, 0))*2 + clampi(int(votes.get("positive", 0))-int(votes.get("negative", 0)), -10, 10)*2 - mini(10, int(history.get("conflicts", 0))), 0, 100)
